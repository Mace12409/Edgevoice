import Foundation
import AVFoundation
import CallKit
import Combine
import PushKit

#if canImport(linphonesw)
import linphonesw
#endif

@MainActor
final class CallManager: NSObject, ObservableObject, CXProviderDelegate {
    static let shared = CallManager()

    @Published var isRegistered = false
    @Published var registrationStatus = "Not Provisioned"
    @Published var activeCallUUID: UUID?
    @Published var activeCallHandle: String?
    @Published var isRingingIncoming = false
    @Published var isMuted = false
    @Published var isSpeakerOn = false
    @Published var isOnHold = false
    @Published var callDurationSeconds = 0
    @Published var recents: [CallRecord] = []

    private let provider: CXProvider
    private let callController = CXCallController()
    private let pushRegistry = PKPushRegistry(queue: .main)
    private let recentsKey = "edgephone_call_recents"
    private var callTimer: Timer?
    private var currentCallStart: Date?
    private var currentCallDirection: CallDirection = .outgoing
    private var fastRegisterTask: Task<Void, Never>?

    #if canImport(linphonesw)
    private var linphoneCore: Core?
    private var linphoneDelegate: CoreDelegateStub?
    private var linphoneIterateTimer: Timer?
    private var activeLinphoneCall: Call?
    #endif

    private override init() {
        let config = CXProviderConfiguration()
        config.supportsVideo = false
        config.maximumCallsPerCallGroup = 1
        config.supportedHandleTypes = [.generic, .phoneNumber]
        config.includesCallsInRecents = true
        self.provider = CXProvider(configuration: config)
        super.init()
        self.provider.setDelegate(self, queue: nil)
        loadRecents()
        registerForVoIPPush()
    }

    // MARK: - PushKit (VoIP Push)

    func registerForVoIPPush() {
        pushRegistry.delegate = self
        pushRegistry.desiredPushTypes = [.voIP]
    }

    // MARK: - SIP Provisioning

    func configureSIPAccount(line: SipLine) {
        guard !line.host.isEmpty, !line.extensionNumber.isEmpty else {
            registrationStatus = "Incomplete SIP Config"
            isRegistered = false
            return
        }

        registrationStatus = "Registering \(line.extensionNumber)..."

        #if canImport(linphonesw)
        do {
            if linphoneCore == nil {
                let core = try Factory.Instance.createCore(configPath: "", factoryConfigPath: "", systemContext: nil)
                core.callkitEnabled = true
                core.useRfc2833ForDtmf = true
                core.networkReachable = true
                core.ipv6Enabled = false
                core.keepAliveEnabled = true

                if let transports = core.transports {
                    transports.udpPort = -1
                    transports.tcpPort = -1
                    transports.tlsPort = -1
                    try? core.setTransports(newValue: transports)
                }

                let delegate = CoreDelegateStub(
                    onCallStateChanged: { [weak self] _, call, state, _ in
                        Task { @MainActor in
                            guard let self else { return }
                            switch state {
                            case .IncomingReceived:
                                self.activeLinphoneCall = call
                                let remote = call.remoteAddress
                                let handle = remote?.username ?? remote?.asStringUriOnly() ?? "Unknown"
                                let display = remote?.displayName?.isEmpty == false ? remote?.displayName : handle
                                self.reportIncomingCall(handle: handle, displayName: display)
                            case .StreamsRunning:
                                if let uuid = self.activeCallUUID, self.currentCallDirection == .outgoing {
                                    self.provider.reportOutgoingCall(with: uuid, connectedAt: Date())
                                }
                            case .End, .Released, .Error:
                                if self.activeLinphoneCall === call {
                                    self.activeLinphoneCall = nil
                                    if let uuid = self.activeCallUUID {
                                        let endAction = CXEndCallAction(call: uuid)
                                        self.callController.request(CXTransaction(action: endAction)) { _ in }
                                    }
                                }
                            default:
                                break
                            }
                        }
                    },
                    onAccountRegistrationStateChanged: { [weak self] _, _, state, message in
                        Task { @MainActor in
                            guard let self else { return }
                            switch state {
                            case .Ok:
                                self.fastRegisterTask?.cancel()
                                self.fastRegisterTask = nil
                                self.isRegistered = true
                                self.registrationStatus = "Registered"
                            case .Progress:
                                self.isRegistered = false
                                self.registrationStatus = "Connecting..."
                            case .Failed:
                                self.isRegistered = false
                                self.registrationStatus = "Failed: \(message)"
                                // Retry once after 2s in case FreePBX is still reloading a newly created extension
                                Task {
                                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                                    if !self.isRegistered {
                                        self.linphoneCore?.refreshRegisters()
                                    }
                                }
                            case .Cleared:
                                self.isRegistered = false
                                self.registrationStatus = "Signed Out"
                            default:
                                break
                            }
                        }
                    }
                )
                core.addDelegate(delegate: delegate)
                self.linphoneDelegate = delegate

                try core.start()
                self.linphoneCore = core
                startLinphoneIterateTimer()
            }

            guard let core = linphoneCore else { return }

            core.clearAllAuthInfo()
            let authInfo = try Factory.Instance.createAuthInfo(
                username: line.extensionNumber,
                userid: line.extensionNumber,
                passwd: line.password,
                ha1: nil,
                realm: nil,
                domain: nil
            )
            core.addAuthInfo(info: authInfo)

            let accountParams = try core.createAccountParams()
            let identity = try Factory.Instance.createAddress(addr: "sip:\(line.extensionNumber)@\(line.host)")
            try accountParams.setIdentityaddress(newValue: identity)

            let serverAddr = try Factory.Instance.createAddress(addr: "sip:\(line.host):\(line.port)")
            let effectiveTransport = (line.host == "pbx.edgenetworx.org" && line.transport.lowercased() == "udp")
                ? "tcp"
                : line.transport.lowercased()
            switch effectiveTransport {
            case "tcp":
                try serverAddr.setTransport(newValue: .Tcp)
            case "tls":
                try serverAddr.setTransport(newValue: .Tls)
            default:
                try serverAddr.setTransport(newValue: .Udp)
            }
            try accountParams.setServeraddress(newValue: serverAddr)
            accountParams.registerEnabled = true
            accountParams.expires = 120
            accountParams.pushNotificationAllowed = false
            accountParams.outboundProxyEnabled = true
            accountParams.avpfMode = .Disabled

            if let natPolicy = try? core.createNatPolicy() {
                natPolicy.stunEnabled = false
                natPolicy.iceEnabled = false
                natPolicy.turnEnabled = false
                accountParams.natPolicy = natPolicy
            }

            let account = try core.createAccount(params: accountParams)
            core.clearAccounts()
            try core.addAccount(account: account)
            core.defaultAccount = account
            core.refreshRegisters()
            self.registrationStatus = "Connecting..."
            startFastRegistrationRetry()
        } catch {
            self.isRegistered = false
            self.registrationStatus = "SIP Error: \(error.localizedDescription)"
        }
        #else
        // Ready for liblinphone / linphonesw Swift Package integration
        self.isRegistered = true
        self.registrationStatus = "Provisioned • \(line.extensionNumber)@\(line.host)"
        #endif
    }

    func unregisterSIP() {
        fastRegisterTask?.cancel()
        fastRegisterTask = nil
        #if canImport(linphonesw)
        linphoneIterateTimer?.invalidate()
        linphoneIterateTimer = nil
        linphoneCore?.clearAccounts()
        linphoneCore?.stop()
        linphoneCore = nil
        #endif
        isRegistered = false
        registrationStatus = "Signed Out"
    }

    private func startFastRegistrationRetry() {
        fastRegisterTask?.cancel()
        fastRegisterTask = Task {
            for _ in 0..<15 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, !self.isRegistered else { return }
                #if canImport(linphonesw)
                self.linphoneCore?.refreshRegisters()
                #endif
            }
        }
    }

    #if canImport(linphonesw)
    private func startLinphoneIterateTimer() {
        linphoneIterateTimer?.invalidate()
        let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.linphoneCore?.iterate()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        linphoneIterateTimer = timer
    }
    #endif

    // MARK: - Outgoing & Incoming Calls

    func startOutgoingCall(to handle: String, displayName: String? = nil) {
        let cleanHandle = handle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanHandle.isEmpty else { return }

        let uuid = UUID()
        let cxHandle = CXHandle(type: .phoneNumber, value: cleanHandle)
        let action = CXStartCallAction(call: uuid, handle: cxHandle)
        action.contactIdentifier = displayName ?? cleanHandle
        let transaction = CXTransaction(action: action)

        currentCallDirection = .outgoing
        activeCallHandle = displayName ?? cleanHandle

        callController.request(transaction) { error in
            if let error {
                print("CallKit start error: \(error.localizedDescription)")
            }
        }
    }

    func reportIncomingCall(uuid: UUID = UUID(), handle: String, displayName: String? = nil) {
        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: .phoneNumber, value: handle)
        update.localizedCallerName = displayName ?? handle
        update.hasVideo = false
        update.supportsHolding = true
        update.supportsDTMF = true
        update.supportsGrouping = false
        update.supportsUngrouping = false

        currentCallDirection = .incoming
        isRingingIncoming = true
        activeCallUUID = uuid
        activeCallHandle = displayName ?? handle

        provider.reportNewIncomingCall(with: uuid, update: update) { error in
            if let error {
                print("CallKit incoming error: \(error.localizedDescription)")
                Task { @MainActor in
                    self.cleanupCallState()
                }
            }
        }
    }

    func endActiveCall() {
        guard let uuid = activeCallUUID else { return }
        let action = CXEndCallAction(call: uuid)
        callController.request(CXTransaction(action: action)) { _ in }
    }

    func toggleMute() {
        guard let uuid = activeCallUUID else { return }
        let nextMuted = !isMuted
        let action = CXSetMutedCallAction(call: uuid, muted: nextMuted)
        callController.request(CXTransaction(action: action)) { _ in }
    }

    func toggleHold() {
        guard let uuid = activeCallUUID else { return }
        let nextHold = !isOnHold
        let action = CXSetHeldCallAction(call: uuid, onHold: nextHold)
        callController.request(CXTransaction(action: action)) { _ in }
    }

    func toggleSpeaker() {
        let session = AVAudioSession.sharedInstance()
        do {
            if isSpeakerOn {
                try session.overrideOutputAudioPort(.none)
                isSpeakerOn = false
            } else {
                try session.overrideOutputAudioPort(.speaker)
                isSpeakerOn = true
            }
        } catch {
            print("Speaker toggle error: \(error.localizedDescription)")
        }
    }

    func sendDTMF(_ digit: String) {
        #if canImport(linphonesw)
        if let call = activeLinphoneCall, let char = digit.utf8.first {
            try? call.sendDtmf(dtmf: CChar(char))
        }
        #endif
        guard let uuid = activeCallUUID else { return }
        let action = CXPlayDTMFCallAction(call: uuid, digits: digit, type: .singleTone)
        callController.request(CXTransaction(action: action)) { _ in }
    }

    // MARK: - CXProviderDelegate

    nonisolated func providerDidReset(_ provider: CXProvider) {
        Task { @MainActor in
            self.cleanupCallState()
        }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
        provider.reportOutgoingCall(with: action.callUUID, startedConnectingAt: Date())
        Task { @MainActor in
            self.configureAudioSession()
            self.activeCallUUID = action.callUUID
            self.activeCallHandle = action.handle.value
            self.startCallTimer()

            #if canImport(linphonesw)
            if let core = self.linphoneCore,
               let domain = core.defaultAccount?.params?.domain,
               let addr = try? Factory.Instance.createAddress(addr: "sip:\(action.handle.value)@\(domain)") {
                self.activeLinphoneCall = core.inviteAddress(addr: addr)
            }
            #endif
        }
        provider.reportOutgoingCall(with: action.callUUID, connectedAt: Date())
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        Task { @MainActor in
            self.configureAudioSession()
            self.isRingingIncoming = false
            self.activeCallUUID = action.callUUID
            self.startCallTimer()

            #if canImport(linphonesw)
            if let call = self.activeLinphoneCall {
                try? call.accept()
            }
            #endif
        }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        Task { @MainActor in
            #if canImport(linphonesw)
            if let call = self.activeLinphoneCall {
                try? call.terminate()
                self.activeLinphoneCall = nil
            }
            #endif
            self.recordCompletedCall()
            self.cleanupCallState()
        }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        Task { @MainActor in
            self.isMuted = action.isMuted
            #if canImport(linphonesw)
            self.linphoneCore?.micEnabled = !action.isMuted
            #endif
        }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXSetHeldCallAction) {
        Task { @MainActor in
            self.isOnHold = action.isOnHold
            #if canImport(linphonesw)
            if let call = self.activeLinphoneCall {
                if action.isOnHold {
                    try? call.pause()
                } else {
                    try? call.resume()
                }
            }
            #endif
        }
        action.fulfill()
    }

    nonisolated func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        Task { @MainActor in
            #if canImport(linphonesw)
            self.linphoneCore?.activateAudioSession(activated: true)
            #endif
        }
    }

    nonisolated func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        Task { @MainActor in
            #if canImport(linphonesw)
            self.linphoneCore?.activateAudioSession(activated: false)
            #endif
        }
    }

    nonisolated func provider(_ provider: CXProvider, perform action: CXPlayDTMFCallAction) {
        action.fulfill()
    }

    // MARK: - Helpers & Recents

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth, .allowBluetoothA2DP])
    }

    private func startCallTimer() {
        callTimer?.invalidate()
        callDurationSeconds = 0
        currentCallStart = Date()
        callTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.callDurationSeconds += 1
            }
        }
    }

    private func recordCompletedCall() {
        guard let handle = activeCallHandle else { return }
        let record = CallRecord(
            handle: handle,
            displayName: handle,
            direction: currentCallDirection,
            timestamp: currentCallStart ?? Date(),
            durationSeconds: callDurationSeconds
        )
        recents.insert(record, at: 0)
        if recents.count > 100 {
            recents = Array(recents.prefix(100))
        }
        saveRecents()
    }

    private func cleanupCallState() {
        callTimer?.invalidate()
        callTimer = nil
        activeCallUUID = nil
        activeCallHandle = nil
        isRingingIncoming = false
        isMuted = false
        isSpeakerOn = false
        isOnHold = false
        callDurationSeconds = 0
        currentCallStart = nil
    }

    func clearRecents() {
        recents = []
        saveRecents()
    }

    private func saveRecents() {
        if let data = try? JSONEncoder().encode(recents) {
            UserDefaults.standard.set(data, forKey: recentsKey)
        }
    }

    private func loadRecents() {
        if let data = UserDefaults.standard.data(forKey: recentsKey),
           let decoded = try? JSONDecoder().decode([CallRecord].self, from: data) {
            recents = decoded
        }
    }
}

// MARK: - PKPushRegistryDelegate

extension CallManager: PKPushRegistryDelegate {
    nonisolated func pushRegistry(
        _ registry: PKPushRegistry,
        didUpdate pushCredentials: PKPushCredentials,
        for type: PKPushType
    ) {
        guard type == .voIP else { return }
        let token = pushCredentials.token.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor in
            await APIClient.shared.uploadVoipToken(token)
        }
    }

    nonisolated func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingPushWith payload: PKPushPayload,
        for type: PKPushType,
        completion: @escaping () -> Void
    ) {
        guard type == .voIP else {
            completion()
            return
        }

        let dict = payload.dictionaryPayload
        let handle = (dict["caller_number"] as? String)
            ?? (dict["handle"] as? String)
            ?? "Unknown"
        let callerName = dict["caller_name"] as? String

        Task { @MainActor in
            self.reportIncomingCall(handle: handle, displayName: callerName)
            completion()
        }
    }
}
