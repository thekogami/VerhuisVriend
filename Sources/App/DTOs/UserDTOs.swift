import Vapor

// MARK: - Requests

struct RegisterRequest: Content, Validatable {
    var name: String
    var email: String
    var password: String
    var phone: String?
    var preferredLocale: String?

    static func validations(_ validations: inout Validations) {
        validations.add("name", as: String.self, is: .count(1...100))
        validations.add("email", as: String.self, is: .email && .count(...254))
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
