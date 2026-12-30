import SwiftUI

struct EdgeVoiceOnboardingView: View {
    @EnvironmentObject private var api: APIClient

    @State private var step = 1
    @State private var appear = false

    @State private var extensionInput = ""
    @State private var availabilityState: AvailabilityState = .idle
    @State private var checkTask: Task<Void, Never>?

    @State private var isProvisioning = false
    @State private var provisionError: String?
    @State private var provisionedExtension = ""
    @State private var celebrateScale: CGFloat = 0.6

    private enum AvailabilityState: Equatable {
        case idle
        case invalid(String)
        case checking
        case available(String)
        case unavailable(String)
    }

    private var canSubmitExtension: Bool {
        if case .available(let ext) = availabilityState {
            return ext == extensionInput && !isProvisioning
        }
        return false
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            RadialGradient(
                colors: [
                    AppConfig.accentCyan.opacity(0.18),
                    AppConfig.accentBlue.opacity(0.08),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 440
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                Spacer()

                Group {
                    switch step {
                    case 1:
                        stepOneGetReady
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.96)),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                    case 2:
                        stepTwoPickNumber
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                    default:
                        stepThreeDone
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.92).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) {
                appear = true
            }
        }
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(1...3, id: \.self) { idx in
                    Capsule()
                        .fill(idx <= step ? AppConfig.accentCyan : Color.white.opacity(0.16))
                        .frame(width: idx == step ? 28 : 10, height: 6)
                        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: step)
                }
            }

            Spacer()

            Button("Sign Out") {
                api.logout()
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.gray)
        }
        .padding(.top, 12)
    }

    // MARK: - Step 1: Get Ready

    private var stepOneGetReady: some View {
        VStack(spacing: 28) {
            EdgeLogoView(size: 88)
                .shadow(color: AppConfig.accentCyan.opacity(0.35), radius: 22, y: 6)
                .scaleEffect(appear ? 1 : 0.85)
                .opacity(appear ? 1 : 0)

            VStack(spacing: 10) {
                Text("Get Ready")
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .textCase(.uppercase)
                    .foregroundStyle(AppConfig.accentCyan)

                Text("Create Your Edge Voice")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                Text("Pick your personal 4-digit 1XXX extension on Edge Networx. We'll automatically provision your line so you can call right away.")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            VStack(spacing: 12) {
                featureRow(icon: "number.circle.fill", text: "Choose any available 1000–1999 extension")
                featureRow(icon: "bolt.shield.fill", text: "Instant automatic background provisioning")
                featureRow(icon: "phone.fill", text: "HD voice calls with CallKit integration")
            }
            .padding(18)
            .edgeCard(cornerRadius: 18)

            Button {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.84)) {
                    step = 2
                }
            } label: {
                Text("Get Started")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [AppConfig.accentBlue, AppConfig.accentCyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .shadow(color: AppConfig.accentCyan.opacity(0.32), radius: 14, y: 6)
            }
            .buttonStyle(ScalePressButtonStyle())
        }
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(AppConfig.accentCyan)
                .frame(width: 24)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
            Spacer()
        }
    }

    // MARK: - Step 2: Pick Your 1XXX Number

    private var stepTwoPickNumber: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Text("Step 2 of 3")
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .textCase(.uppercase)
                    .foregroundStyle(AppConfig.accentCyan)

                Text("Pick Your 1XXX Number")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                Text("Enter a 4-digit extension from 1000 to 1999.")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
            }

            VStack(spacing: 14) {
                TextField("1XXX", text: $extensionInput)
                    .keyboardType(.numberPad)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .padding(.vertical, 18)
                    .padding(.horizontal, 20)
                    .liquidGlassCapsule()
                    .onChange(of: extensionInput) { _, newValue in
                        handleExtensionChange(newValue)
                    }

                availabilityBadge
            }

            if let provisionError {
                Text(provisionError)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            VStack(spacing: 12) {
                Button {
                    Task { await provisionExtension() }
                } label: {
                    HStack(spacing: 10) {
                        if isProvisioning {
                            ProgressView().tint(.white)
                            Text("Provisioning your Edge Voice...")
                                .font(.subheadline.weight(.semibold))
                        } else {
                            Text("Claim Extension")
                                .font(.headline.weight(.semibold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: canSubmitExtension
                                ? [AppConfig.accentBlue, AppConfig.accentCyan]
                                : [Color.gray.opacity(0.35), Color.gray.opacity(0.25)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .shadow(color: canSubmitExtension ? AppConfig.accentCyan.opacity(0.32) : .clear, radius: 14, y: 6)
                }
                .buttonStyle(ScalePressButtonStyle())
                .disabled(!canSubmitExtension)

                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        step = 1
                    }
                } label: {
                    Text("Back")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.gray)
                        .padding(.vertical, 8)
                }
                .disabled(isProvisioning)
            }
        }
    }

    @ViewBuilder
    private var availabilityBadge: some View {
        switch availabilityState {
        case .idle:
            Text("Type 4 digits starting with 1 (e.g. 1205)")
                .font(.caption)
                .foregroundStyle(.gray)
        case .invalid(let msg):
            StatusBadge(text: msg, color: .red)
        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                    .tint(AppConfig.accentCyan)
                Text("Checking availability...")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppConfig.accentCyan)
            }
        case .available(let ext):
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(AppConfig.callGreen)
                Text("Extension \(ext) is available")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppConfig.callGreen)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(AppConfig.callGreen.opacity(0.15))
            .clipShape(Capsule())
        case .unavailable(let msg):
            HStack(spacing: 6) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.red)
                Text(msg)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.red.opacity(0.15))
            .clipShape(Capsule())
        }
    }

    private func handleExtensionChange(_ raw: String) {
        let filtered = String(raw.filter(\.isNumber).prefix(4))
        if filtered != extensionInput {
            extensionInput = filtered
            return
        }

        provisionError = nil
        checkTask?.cancel()

        if filtered.isEmpty {
            availabilityState = .idle
            return
        }

        if !filtered.hasPrefix("1") {
            availabilityState = .invalid("Must start with 1 (1000–1999)")
            return
        }

        if filtered.count < 4 {
            availabilityState = .idle
            return
        }

        availabilityState = .checking
        let targetExt = filtered
        checkTask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }

            do {
                let res = try await api.checkEdgeVoiceAvailability(extensionNumber: targetExt)
                guard !Task.isCancelled, extensionInput == targetExt else { return }
                if res.available {
                    availabilityState = .available(targetExt)
                } else {
                    availabilityState = .unavailable(res.message ?? "Extension \(targetExt) is taken.")
                }
            } catch {
                guard !Task.isCancelled, extensionInput == targetExt else { return }
                availabilityState = .unavailable(error.localizedDescription)
            }
        }
    }

    private func provisionExtension() async {
        isProvisioning = true
        provisionError = nil
        defer { isProvisioning = false }

        do {
            let created = try await api.createEdgeVoice(extensionNumber: extensionInput)
            provisionedExtension = created.extensionNumber
            celebrateScale = 0.6
            withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) {
                step = 3
                celebrateScale = 1.0
            }
        } catch {
            provisionError = error.localizedDescription
            availabilityState = .unavailable(error.localizedDescription)
        }
    }

    // MARK: - Step 3: You're All Done

    private var stepThreeDone: some View {
        VStack(spacing: 26) {
            ZStack {
                Circle()
                    .fill(AppConfig.callGreen.opacity(0.18))
                    .frame(width: 108, height: 108)
                Circle()
                    .stroke(AppConfig.callGreen.opacity(0.45), lineWidth: 2)
                    .frame(width: 108, height: 108)
                Image(systemName: "checkmark")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(AppConfig.callGreen)
            }
            .scaleEffect(celebrateScale)
            .shadow(color: AppConfig.callGreen.opacity(0.35), radius: 22, y: 6)

            VStack(spacing: 8) {
                Text("You're all done!")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text("Your Edge Voice extension \(provisionedExtension) is active and ready to make and receive calls.")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            HStack(spacing: 10) {
                Circle()
                    .fill(AppConfig.callGreen)
                    .frame(width: 10, height: 10)
                Text("Extension \(provisionedExtension)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .liquidGlassCapsule()

            Button {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                    api.completeEdgeVoiceSetup()
                }
            } label: {
                Text("Open Edge Voice")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [AppConfig.accentBlue, AppConfig.accentCyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .shadow(color: AppConfig.accentCyan.opacity(0.32), radius: 14, y: 6)
            }
            .buttonStyle(ScalePressButtonStyle())
        }
    }
}
