import Foundation
import Combine

enum APIError: LocalizedError {
    case unauthorized
    case serverMessage(String)
    case invalidResponse(Int? = nil)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Invalid username or password."
        case .serverMessage(let message):
            return message
        case .invalidResponse(let code):
            if let code {
                return "Unexpected server response (HTTP \(code))."
            }
            return "Unexpected server response."
        }
    }
}

private struct ServerErrorPayload: Decodable {
    let message: String?
}

@MainActor
final class APIClient: ObservableObject {
    static let shared = APIClient()

    @Published var isAuthenticated = false
    @Published var isCheckingAccount = false
    @Published var needsEdgeVoiceSetup = false
    @Published var currentUser: UserProfile?
    @Published var sipLines: [SipLine] = []
    @Published var edgeVoices: [EdgeVoiceLine] = []
    @Published var cucmDevices: [CucmDevice] = []
    @Published var blocks: [IaxBlock] = []
    @Published var directory: [DirectoryEntry] = []
    @Published var tickets: [SupportTicket] = []
    @Published var selectedSipLineId: Int?

    private let tokenAccount = "auth_token"
    private let userAccount = "user_profile"
    private var pendingVoipToken: String?

    private var token: String?

    var activeSipLine: SipLine? {
        if let selectedSipLineId, let match = sipLines.first(where: { $0.id == selectedSipLineId }) {
            return match
        }
        return sipLines.first
    }

    private init() {
        if let savedToken = KeychainHelper.read(account: tokenAccount), !savedToken.isEmpty {
            self.token = savedToken
            self.isCheckingAccount = true
            self.isAuthenticated = true
            if let userJson = KeychainHelper.read(account: userAccount),
               let data = userJson.data(using: .utf8),
               let cachedUser = try? JSONDecoder().decode(UserProfile.self, from: data) {
                self.currentUser = cachedUser
            }

            Task {
                defer { self.isCheckingAccount = false }
                try? await fetchServices()
                try? await fetchDirectory()
            }
        }
    }

    func register(username: String, email: String, password: String, passwordConfirmation: String) async throws {
        let url = AppConfig.baseURL.appendingPathComponent("register")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode([
            "username": username,
            "email": email,
            "password": password,
            "password_confirmation": passwordConfirmation,
            "device_name": "Edge Voice iOS"
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse()
        }

        guard (200...299).contains(http.statusCode) else {
            if let err = try? JSONDecoder().decode(ServerErrorPayload.self, from: data),
               let msg = err.message {
                throw APIError.serverMessage(msg)
            }
            throw APIError.invalidResponse(http.statusCode)
        }

        struct RegisterResponse: Codable {
            let token: String
            let user: UserProfile
        }

        let decoded = try JSONDecoder().decode(RegisterResponse.self, from: data)
        self.token = decoded.token
        self.currentUser = decoded.user
        KeychainHelper.save(decoded.token, account: tokenAccount)
        if let userData = try? JSONEncoder().encode(decoded.user),
           let userJson = String(data: userData, encoding: .utf8) {
            KeychainHelper.save(userJson, account: userAccount)
        }

        try await fetchServices()
        self.isAuthenticated = true
        try? await fetchDirectory()

        if let pendingVoipToken {
            await uploadVoipToken(pendingVoipToken)
        }
    }

    func login(username: String, password: String) async throws {
        let url = AppConfig.baseURL.appendingPathComponent("login")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode([
            "username": username,
            "password": password,
            "device_name": "Edge Voice iOS"
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse()
        }

        guard (200...299).contains(http.statusCode) else {
            if let err = try? JSONDecoder().decode(ServerErrorPayload.self, from: data),
               let msg = err.message {
                throw APIError.serverMessage(msg)
            }
            if http.statusCode == 401 {
                throw APIError.unauthorized
            }
            throw APIError.invalidResponse(http.statusCode)
        }

        struct LoginResponse: Codable {
            let token: String
            let user: UserProfile
        }

        let decoded = try JSONDecoder().decode(LoginResponse.self, from: data)
        self.token = decoded.token
        self.currentUser = decoded.user
        KeychainHelper.save(decoded.token, account: tokenAccount)
        if let userData = try? JSONEncoder().encode(decoded.user),
           let userJson = String(data: userData, encoding: .utf8) {
            KeychainHelper.save(userJson, account: userAccount)
        }

        try await fetchServices()
        self.isAuthenticated = true
        try? await fetchDirectory()
        try? await fetchTickets()

        if let pendingVoipToken {
            await uploadVoipToken(pendingVoipToken)
        }
    }

    func fetchServices() async throws {
        let data = try await authorizedRequest(path: "services")

        struct ServicesResponse: Codable {
            let sipLines: [SipLine]
            let edgeVoices: [EdgeVoiceLine]?
            let cucmDevices: [CucmDevice]
            let blocks: [IaxBlock]

            enum CodingKeys: String, CodingKey {
                case blocks
                case sipLines = "sip_lines"
                case edgeVoices = "edge_voices"
                case cucmDevices = "cucm_devices"
            }
        }

        let decoded = try JSONDecoder().decode(ServicesResponse.self, from: data)
        self.sipLines = decoded.sipLines
        self.edgeVoices = decoded.edgeVoices ?? []
        self.cucmDevices = decoded.cucmDevices
        self.blocks = decoded.blocks

        let hasActiveEdgeVoice = self.edgeVoices.contains { $0.status.lowercased() == "active" }
        self.needsEdgeVoiceSetup = !hasActiveEdgeVoice

        if selectedSipLineId == nil || !sipLines.contains(where: { $0.id == selectedSipLineId }) {
            selectedSipLineId = sipLines.first?.id
        }

        if let line = activeSipLine {
            CallManager.shared.configureSIPAccount(line: line)
        }
    }

    func checkEdgeVoiceAvailability(extensionNumber: String) async throws -> EdgeVoiceCheckResponse {
        var components = URLComponents(
            url: AppConfig.baseURL.appendingPathComponent("edge-voice/check"),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = [URLQueryItem(name: "extension", value: extensionNumber)]
        let data = try await authorizedRequest(url: components.url!)
        return try JSONDecoder().decode(EdgeVoiceCheckResponse.self, from: data)
    }

    func createEdgeVoice(extensionNumber: String) async throws -> EdgeVoiceLine {
        let body = try JSONEncoder().encode(["extension": extensionNumber])
        let data = try await authorizedRequest(path: "edge-voice", method: "POST", body: body)

        struct CreateEdgeVoiceResponse: Codable {
            let ok: Bool
            let message: String?
            let edgeVoice: EdgeVoiceLine?
            let sipLine: SipLine?

            enum CodingKeys: String, CodingKey {
                case ok, message
                case edgeVoice = "edge_voice"
                case sipLine = "sip_line"
            }
        }

        let decoded = try JSONDecoder().decode(CreateEdgeVoiceResponse.self, from: data)
        guard let voice = decoded.edgeVoice else {
            throw APIError.serverMessage(decoded.message ?? "Unable to provision Edge Voice.")
        }

        self.edgeVoices.insert(voice, at: 0)
        if let line = decoded.sipLine {
            self.sipLines.insert(line, at: 0)
            self.selectedSipLineId = line.id
            CallManager.shared.configureSIPAccount(line: line)
        } else {
            try? await fetchServices()
        }

        return voice
    }

    func completeEdgeVoiceSetup() {
        needsEdgeVoiceSetup = false
        if !CallManager.shared.isRegistered, let line = activeSipLine {
            CallManager.shared.configureSIPAccount(line: line)
        }
    }

    func fetchDirectory(query: String = "") async throws {
        var components = URLComponents(url: AppConfig.baseURL.appendingPathComponent("directory"), resolvingAgainstBaseURL: false)!
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        }

        let data = try await authorizedRequest(url: components.url!)
        struct DirectoryResponse: Codable {
            let contacts: [DirectoryEntry]
        }

        let decoded = try JSONDecoder().decode(DirectoryResponse.self, from: data)
        self.directory = decoded.contacts
    }

    func fetchTickets() async throws {
        let data = try await authorizedRequest(path: "tickets")
        struct TicketsResponse: Codable {
            let tickets: [SupportTicket]
        }

        let decoded = try JSONDecoder().decode(TicketsResponse.self, from: data)
        self.tickets = decoded.tickets
    }

    func createTicket(subject: String, description: String) async throws -> SupportTicket {
        let body = try JSONEncoder().encode([
            "subject": subject,
            "description": description
        ])
        let data = try await authorizedRequest(path: "tickets", method: "POST", body: body)

        struct CreateTicketResponse: Codable {
            let ok: Bool
            let ticket: SupportTicket
        }

        let decoded = try JSONDecoder().decode(CreateTicketResponse.self, from: data)
        self.tickets.insert(decoded.ticket, at: 0)
        return decoded.ticket
    }

    func uploadVoipToken(_ voipToken: String) async {
        self.pendingVoipToken = voipToken
        guard token != nil else { return }

        let payload: [String: String] = [
            "voip_token": voipToken,
            "platform": "ios",
            "device_name": "Edge Voice iOS"
        ]

        guard let body = try? JSONEncoder().encode(payload) else { return }
        _ = try? await authorizedRequest(path: "voip-token", method: "POST", body: body)
    }

    func logout() {
        let currentToken = token
        token = nil
        isAuthenticated = false
        isCheckingAccount = false
        needsEdgeVoiceSetup = false
        currentUser = nil
        sipLines = []
        edgeVoices = []
        cucmDevices = []
        blocks = []
        directory = []
        tickets = []
        selectedSipLineId = nil
        KeychainHelper.delete(account: tokenAccount)
        KeychainHelper.delete(account: userAccount)
        CallManager.shared.unregisterSIP()

        if let currentToken {
            Task {
                var request = URLRequest(url: AppConfig.baseURL.appendingPathComponent("logout"))
                request.httpMethod = "POST"
                request.setValue("Bearer \(currentToken)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                _ = try? await URLSession.shared.data(for: request)
            }
        }
    }

    private func authorizedRequest(path: String, method: String = "GET", body: Data? = nil) async throws -> Data {
        try await authorizedRequest(url: AppConfig.baseURL.appendingPathComponent(path), method: method, body: body)
    }

    private func authorizedRequest(url: URL, method: String = "GET", body: Data? = nil) async throws -> Data {
        guard let token else { throw APIError.unauthorized }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.invalidResponse()
        }

        if http.statusCode == 401 {
            logout()
            throw APIError.unauthorized
        }

        guard (200...299).contains(http.statusCode) else {
            if let err = try? JSONDecoder().decode(ServerErrorPayload.self, from: data),
               let msg = err.message {
                throw APIError.serverMessage(msg)
            }
            throw APIError.invalidResponse(http.statusCode)
        }

        return data
    }
}
