import Vapor

/// Runtime configuration, resolved once from environment variables at boot.
///
/// Every value has a safe development default so `swift run` works out of the box,
/// while production deployments override them through the environment.
struct AppConfig: Sendable {
    /// Origins allowed to call the API from a browser (CORS).
    var allowedOrigins: [String]
    /// Lifetime of a bearer token issued at login/registration.
    var tokenLifetime: TimeInterval
    /// Maximum number of concurrent sessions (tokens) per user. Oldest are revoked first.
    var maxSessionsPerUser: Int
    /// Auth endpoints: max requests per IP within `authRateLimitWindow`.
    var authRateLimit: Int
    var authRateLimitWindow: TimeInterval
    /// General API: max requests per IP within `apiRateLimitWindow`.
    var apiRateLimit: Int
    var apiRateLimitWindow: TimeInterval
    /// Run pending migrations automatically on boot (handy for Docker / PaaS).
    var autoMigrate: Bool
    /// Optional bootstrap admin account, created or promoted on boot when both are set.
    var adminEmail: String?
    var adminPassword: String?
    /// Version of the Terms of Service / Privacy Policy that new users accept. Bump it (and
    /// the date shown in the web client) whenever the legal texts change materially.
    var termsVersion: String
    /// Company submissions, claims and review reports: max requests per IP per hour.
    var submissionRateLimit: Int

    static func load(for environment: Environment) -> AppConfig {
        let origins = Environment.get("CORS_ALLOWED_ORIGINS")?
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        return AppConfig(
            allowedOrigins: origins ?? ["http://localhost:5173", "http://127.0.0.1:5173", "http://localhost:4173"],
            tokenLifetime: Environment.get("TOKEN_LIFETIME_DAYS").flatMap(Double.init).map { $0 * 86_400 } ?? 30 * 86_400,
            maxSessionsPerUser: Environment.get("MAX_SESSIONS_PER_USER").flatMap(Int.init) ?? 5,
            authRateLimit: Environment.get("AUTH_RATE_LIMIT").flatMap(Int.init) ?? (environment == .testing ? 1_000 : 10),
            authRateLimitWindow: 60,
            apiRateLimit: Environment.get("API_RATE_LIMIT").flatMap(Int.init) ?? (environment == .testing ? 10_000 : 300),
            apiRateLimitWindow: 60,
            autoMigrate: Environment.get("AUTO_MIGRATE").map { ["1", "true", "yes"].contains($0.lowercased()) } ?? false,
            adminEmail: nonBlank(Environment.get("ADMIN_EMAIL")),
            adminPassword: nonBlank(Environment.get("ADMIN_PASSWORD")),
            termsVersion: nonBlank(Environment.get("TERMS_VERSION")) ?? "2026-12-22",
            submissionRateLimit: Environment.get("SUBMISSION_RATE_LIMIT").flatMap(Int.init) ?? (environment == .testing ? 1_000 : 20)
        )
    }

    /// docker compose passes unset variables as empty strings; treat those as absent.
    private static func nonBlank(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return value
    }
}

extension Application {
    private struct AppConfigKey: StorageKey {
        typealias Value = AppConfig
    }

    /// The resolved configuration. Tests may assign a custom value *before* calling `configure(_:)`.
    var appConfig: AppConfig {
        get {
            if let existing = storage[AppConfigKey.self] { return existing }
            let loaded = AppConfig.load(for: environment)
            storage[AppConfigKey.self] = loaded
            return loaded
        }
        set { storage[AppConfigKey.self] = newValue }
    }
}

extension Request {
    var appConfig: AppConfig { application.appConfig }
}
