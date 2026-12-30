import Foundation

struct UserProfile: Codable, Identifiable {
    let id: Int
    let username: String
    let email: String
    let cucmUserid: String?
    let presenceStatus: String?
    let avatarUrl: String?

    enum CodingKeys: String, CodingKey {
        case id, username, email
        case cucmUserid = "cucm_userid"
        case presenceStatus = "presence_status"
        case avatarUrl = "avatar_url"
    }
}

struct SipLine: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let status: String?
    let host: String
    let port: String
    let transport: String
    let extensionNumber: String
    let password: String

    enum CodingKeys: String, CodingKey {
        case id, name, status, host, port, transport, password
        case extensionNumber = "extension"
    }
}

struct EdgeVoiceLine: Codable, Identifiable {
    let id: Int
    let extensionNumber: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case id, status
        case extensionNumber = "extension"
    }
}

struct EdgeVoiceCheckResponse: Codable {
    let available: Bool
    let message: String?
}

struct CucmDevice: Codable, Identifiable {
    let id: Int
    let name: String
    let model: String?
    let status: String?
    let extensionNumber: String?
    let cucmUserid: String?
    let jabberPassword: String?
    let mac: String?
    let ipAddress: String?

    enum CodingKeys: String, CodingKey {
        case id, name, model, status, mac
        case extensionNumber = "extension"
        case cucmUserid = "cucm_userid"
        case jabberPassword = "jabber_password"
        case ipAddress = "ip_address"
    }
}

struct IaxBlock: Codable, Identifiable {
    let id: Int
    let prefix: String
    let label: String
    let host: String?
    let enabled: Bool
    let isSip: Bool

    enum CodingKeys: String, CodingKey {
        case id, prefix, label, host, enabled
        case isSip = "is_sip"
    }
}

struct DirectoryEntry: Codable, Identifiable {
    let id: Int
    let displayName: String
    let extensionNumber: String
    let phoneNumber: String?
    let mobileNumber: String?
    let email: String?
    let department: String?
    let jobTitle: String?
    let organization: String?

    enum CodingKeys: String, CodingKey {
        case id, email, department, organization
        case displayName = "display_name"
        case extensionNumber = "extension"
        case phoneNumber = "phone_number"
        case mobileNumber = "mobile_number"
        case jobTitle = "job_title"
    }
}

struct SupportTicket: Codable, Identifiable {
    let id: Int
    let ticketUid: String?
    let subject: String
    let description: String
    let status: String
    let statusColor: String?
    let department: String
    let priority: String
    let createdAt: String?
    let lastActivityAt: String?

    enum CodingKeys: String, CodingKey {
        case id, subject, description, status, department, priority
        case ticketUid = "ticket_uid"
        case statusColor = "status_color"
        case createdAt = "created_at"
        case lastActivityAt = "last_activity_at"
    }
}

enum CallDirection: String, Codable {
    case incoming
    case outgoing
    case missed
}

struct CallRecord: Codable, Identifiable {
    let id: UUID
    let handle: String
    let displayName: String?
    let direction: CallDirection
    let timestamp: Date
    let durationSeconds: Int

    init(
        id: UUID = UUID(),
        handle: String,
        displayName: String? = nil,
        direction: CallDirection,
        timestamp: Date = Date(),
        durationSeconds: Int = 0
    ) {
        self.id = id
        self.handle = handle
        self.displayName = displayName
        self.direction = direction
        self.timestamp = timestamp
        self.durationSeconds = durationSeconds
    }
}
