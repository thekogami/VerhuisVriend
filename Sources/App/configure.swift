import Fluent
import FluentPostgresDriver
import NIOSSL
import Vapor

enum ConfigurationError: Error, CustomStringConvertible {
    case missingDatabaseCredentials

    var description: String {
        switch self {
        case .missingDatabaseCredentials:
            return "DATABASE_URL or DATABASE_PASSWORD must be set in production."
        }
    }
}

/// Configures the application: JSON coding, middleware, database, migrations and routes.
public func configure(_ app: Application) async throws {
    let config = app.appConfig

    // MARK: JSON — ISO-8601 dates in and out, so every client gets the same format.
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    ContentConfiguration.global.use(encoder: encoder, for: .json)
    ContentConfiguration.global.use(decoder: decoder, for: .json)

    // Small JSON API: reject oversized bodies early.
    app.routes.defaultMaxBodySize = "256kb"

    // MARK: Middleware (order matters: CORS and security headers wrap the error middleware
    // so that error responses carry them too).
    let cors = CORSMiddleware.Configuration(
        allowedOrigin: .any(config.allowedOrigins),
        allowedMethods: [.GET, .POST, .PUT, .PATCH, .DELETE, .OPTIONS],
        allowedHeaders: [.accept, .authorization, .contentType, .origin],
        allowCredentials: false,
        cacheExpiration: 600,
        exposedHeaders: [HTTPHeaders.Name("Retry-After"), HTTPHeaders.Name("X-RateLimit-Limit"), HTTPHeaders.Name("X-RateLimit-Remaining")]
    )
    app.middleware = .init()
    app.middleware.use(CORSMiddleware(configuration: cors))
    app.middleware.use(SecurityHeadersMiddleware(isProduction: app.environment == .production))
    app.middleware.use(RouteLoggingMiddleware(logLevel: .info))
    app.middleware.use(ErrorMiddleware.default(environment: app.environment))

    // MARK: Database
    app.databases.use(.postgres(configuration: try databaseConfiguration(for: app.environment)), as: .psql)

    // Outbound HTTP (data imports): bounded timeouts so a stalled upstream cannot hang a job.
    app.http.client.configuration.timeout = .init(connect: .seconds(15), read: .seconds(180))

    // MARK: Commands: `swift run App import-neighborhoods` / `import-companies --file ...`
    app.asyncCommands.use(ImportNeighborhoodsCommand(), as: "import-neighborhoods")
    app.asyncCommands.use(ImportCompaniesCommand(), as: "import-companies")

    // MARK: Migrations
    app.migrations.add(CreateUser())
    app.migrations.add(CreateUserToken())
    app.migrations.add(CreateNeighborhood())
    app.migrations.add(CreateCompany())
    app.migrations.add(CreateCompanyReview())
    app.migrations.add(CreateCompanyClaim())
    app.migrations.add(CreateReviewReport())
    app.migrations.add(CreateMove())
    app.migrations.add(CreateMoveTask())
    app.migrations.add(CreateNote())
    app.migrations.add(CreateIndexes())
    // No seed data: neighborhoods and companies come from the official import commands.

    if config.autoMigrate, app.environment != .testing {
        try await app.autoMigrate()
    }

    // MARK: Routes
    try routes(app)

    if app.environment != .testing, !CommandLine.arguments.contains(where: { ["migrate", "import-neighborhoods", "import-companies"].contains($0) }) {
        await AdminBootstrap.run(app)
    }
}

private func databaseConfiguration(for environment: Environment) throws -> SQLPostgresConfiguration {
    if let url = Environment.get("DATABASE_URL") {
        return try SQLPostgresConfiguration(url: url)
    }

    if environment == .production, Environment.get("DATABASE_PASSWORD") == nil {
        throw ConfigurationError.missingDatabaseCredentials
    }

    // Development defaults match docker-compose.yml.
    var configuration = SQLPostgresConfiguration(
        hostname: Environment.get("DATABASE_HOST") ?? "127.0.0.1",
        port: Environment.get("DATABASE_PORT").flatMap(Int.init(_:)) ?? SQLPostgresConfiguration.ianaPortNumber,
        username: Environment.get("DATABASE_USERNAME") ?? "vapor_username",
        password: Environment.get("DATABASE_PASSWORD") ?? "vapor_password",
        database: Environment.get("DATABASE_NAME") ?? (environment == .testing ? "vapor_test_database" : "vapor_database"),
        tls: .prefer(try NIOSSLContext(configuration: .clientDefault))
    )

    switch Environment.get("DATABASE_TLS")?.lowercased() {
    case "disable":
        configuration.coreConfiguration.tls = .disable
    case "require":
        configuration.coreConfiguration.tls = .require(try NIOSSLContext(configuration: .clientDefault))
    default:
        break // .prefer: use TLS when the server offers it
    }
    return configuration
}

/// Creates (or promotes) an administrator from `ADMIN_EMAIL` / `ADMIN_PASSWORD`.
/// An existing account keeps its password; it is only promoted to admin.
enum AdminBootstrap {
    static func run(_ app: Application) async {
        let config = app.appConfig
        guard let rawEmail = config.adminEmail, let password = config.adminPassword else { return }
        let email = User.normalize(email: rawEmail)

        do {
            if let existing = try await User.query(on: app.db).filter(\.$email == email).first() {
                if existing.role != .admin {
                    existing.role = .admin
                    try await existing.save(on: app.db)
                    app.logger.notice("Promoted existing user to admin", metadata: ["email": .string(email)])
                }
                return
            }

            try PasswordPolicy.validate(password)
            let admin = User(name: "Administrator", email: email, passwordHash: try Bcrypt.hash(password), role: .admin)
            try await admin.save(on: app.db)
            app.logger.notice("Created bootstrap admin", metadata: ["email": .string(email)])
        } catch {
            app.logger.warning("Admin bootstrap skipped: \(error). Run migrations first?")
        }
    }
}
