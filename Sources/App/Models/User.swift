import Fluent
import Vapor

final class User: Model, Authenticatable, @unchecked Sendable {
    static let schema = "users"

    enum Role: String, Codable, Sendable, CaseIterable {
        case user
        case admin
    }

    @ID(key: .id)
    var id: UUID?

    @Field(key: "name")
    var name: String

    /// Always stored lower-cased and trimmed (see `User.normalize(email:)`), backed by a unique index.
    @Field(key: "email")
    var email: String

    @Field(key: "password_hash")
    var passwordHash: String

    @Field(key: "role")
    var role: Role

    @Field(key: "is_active")
    var isActive: Bool

    @OptionalField(key: "phone")
    var phone: String?

    @OptionalField(key: "preferred_locale")
    var preferredLocale: String?

    @OptionalField(key: "last_login_at")
    var lastLoginAt: Date?

    /// GDPR accountability: which version of the terms/privacy policy the user accepted, and when.
    @OptionalField(key: "terms_version")
    var termsVersion: String?

    @OptionalField(key: "terms_accepted_at")
    var termsAcceptedAt: Date?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    @Children(for: \.$user)
    var moves: [Move]

    @Children(for: \.$user)
    var notes: [Note]

    init() {}

    init(
        id: UUID? = nil,
        name: String,
        email: String,
        passwordHash: String,
        role: Role = .user,
        isActive: Bool = true,
        phone: String? = nil,
        preferredLocale: String? = nil
    ) {
        self.id = id
        self.name = name
        self.email = User.normalize(email: email)
        self.passwordHash = passwordHash
        self.role = role
        self.isActive = isActive
        self.phone = phone
        self.preferredLocale = preferredLocale
    }

    var isAdmin: Bool { role == .admin }

    static func normalize(email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
