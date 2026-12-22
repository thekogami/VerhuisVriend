import Vapor

// MARK: - Requests

struct RegisterRequest: Content, Validatable {
    var name: String
    var email: String
    var password: String
    var phone: String?
    var preferredLocale: String?
    /// Explicit acceptance of the Terms of Service and acknowledgement of the Privacy Policy.
    var acceptTerms: Bool

    static func validations(_ validations: inout Validations) {
        validations.add("name", as: String.self, is: .count(1...100))
        validations.add("email", as: String.self, is: .email && .count(...254))
        validations.add("acceptTerms", as: Bool.self, is: .valid)
        validations.add("password", as: String.self, is: .count(PasswordPolicy.minLength...))
        validations.add("phone", as: String?.self, is: .nil || .count(...32), required: false)
        validations.add("preferredLocale", as: String?.self, is: .nil || .in(SupportedLocale.codes), required: false)
    }
}

struct LoginRequest: Content, Validatable {
    var email: String
    var password: String

    static func validations(_ validations: inout Validations) {
        validations.add("email", as: String.self, is: !.empty && .count(...254))
        validations.add("password", as: String.self, is: !.empty && .count(...256))
    }
}

struct UpdateProfileRequest: Content, Validatable {
    var name: String?
    var phone: String?
    var preferredLocale: String?

    static func validations(_ validations: inout Validations) {
        validations.add("name", as: String?.self, is: .nil || .count(1...100), required: false)
        validations.add("phone", as: String?.self, is: .nil || .count(...32), required: false)
        validations.add("preferredLocale", as: String?.self, is: .nil || .in(SupportedLocale.codes), required: false)
    }
}

struct ChangePasswordRequest: Content {
    var currentPassword: String
    var newPassword: String
}

struct DeleteAccountRequest: Content {
    var password: String
}

struct AdminUpdateUserRequest: Content {
    var role: User.Role?
    var isActive: Bool?
}

enum SupportedLocale {
    static let codes = ["en", "nl", "pt", "es", "de", "fr"]
}

// MARK: - Responses

struct UserResponse: Content {
    let id: UUID
    let name: String
    let email: String
    let role: User.Role
    let phone: String?
    let preferredLocale: String?
    let createdAt: Date?

    init(_ user: User) throws {
        self.id = try user.requireID()
        self.name = user.name
        self.email = user.email
        self.role = user.role
        self.phone = user.phone
        self.preferredLocale = user.preferredLocale
        self.createdAt = user.createdAt
    }
}

struct AdminUserResponse: Content {
    let id: UUID
    let name: String
    let email: String
    let role: User.Role
    let isActive: Bool
    let lastLoginAt: Date?
    let createdAt: Date?

    init(_ user: User) throws {
        self.id = try user.requireID()
        self.name = user.name
        self.email = user.email
        self.role = user.role
        self.isActive = user.isActive
        self.lastLoginAt = user.lastLoginAt
        self.createdAt = user.createdAt
    }
}

struct AuthResponse: Content {
    let user: UserResponse
    let token: String
    let expiresAt: Date
}

// MARK: - GDPR data export (Art. 15 right of access / Art. 20 portability)

struct DataExportResponse: Content {
    struct Profile: Content {
        let id: UUID
        let name: String
        let email: String
        let phone: String?
        let role: User.Role
        let preferredLocale: String?
        let termsVersion: String?
        let termsAcceptedAt: Date?
        let lastLoginAt: Date?
        let createdAt: Date?
    }

    struct Session: Content {
        let createdAt: Date?
        let expiresAt: Date
        let userAgent: String?
    }

    struct Review: Content {
        let companyID: UUID
        let rating: Int
        let comment: String?
        let isVerifiedMove: Bool
        let isHidden: Bool
        let createdAt: Date?
    }

    struct Claim: Content {
        let companyID: UUID
        let kvkNumber: String
        let jobTitle: String
        let message: String?
        let status: CompanyClaim.Status
        let createdAt: Date?
    }

    struct Report: Content {
        let reviewID: UUID
        let reason: ReviewReport.Reason
        let details: String?
        let status: ReviewReport.Status
        let createdAt: Date?
    }

    let exportedAt: Date
    let profile: Profile
    let sessions: [Session]
    let moves: [MoveDetailResponse]
    let notes: [NoteResponse]
    let reviews: [Review]
    let companyClaims: [Claim]
    let reviewReports: [Report]
    let submittedCompanyIDs: [UUID]
}
