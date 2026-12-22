import Crypto
import Fluent
import Vapor

/// An opaque bearer token representing one login session.
///
/// Only a SHA-256 digest of the token is persisted, so a database leak does not
/// expose usable credentials. The plaintext value is returned to the client exactly once.
final class UserToken: Model, Authenticatable, @unchecked Sendable {
    static let schema = "user_tokens"

    @ID(key: .id)
    var id: UUID?

    @Field(key: "token_hash")
    var tokenHash: String

    @Parent(key: "user_id")
    var user: User

    @Field(key: "expires_at")
    var expiresAt: Date

    @OptionalField(key: "user_agent")
    var userAgent: String?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    init() {}

    init(id: UUID? = nil, tokenHash: String, userID: User.IDValue, expiresAt: Date, userAgent: String? = nil) {
        self.id = id
        self.tokenHash = tokenHash
        self.$user.id = userID
        self.expiresAt = expiresAt
        self.userAgent = userAgent
    }

    var isExpired: Bool { expiresAt <= Date() }

    /// Creates a new session token. Returns the model to persist and the plaintext value for the client.
    static func generate(for user: User, lifetime: TimeInterval, userAgent: String?) throws -> (model: UserToken, plaintext: String) {
        let plaintext = [UInt8].random(count: 32).base64
        let model = try UserToken(
            tokenHash: hash(plaintext),
            userID: user.requireID(),
            expiresAt: Date().addingTimeInterval(lifetime),
            userAgent: userAgent.map { String($0.prefix(255)) }
        )
        return (model, plaintext)
    }

    static func hash(_ plaintext: String) -> String {
        SHA256.hash(data: Data(plaintext.utf8)).hexString
    }
}

extension Sequence where Element == UInt8 {
    /// Lower-case hexadecimal representation, e.g. for digests.
    var hexString: String {
        map { byte in
            let hex = String(byte, radix: 16)
            return byte < 0x10 ? "0" + hex : hex
        }.joined()
    }
}
