import Fluent
import SQLKit
import Vapor

/// Liveness/readiness probe for load balancers, Docker and uptime monitors.
struct HealthController: RouteCollection {
    struct HealthResponse: Content {
        let status: String
        let database: String
        let version: String
    }

    func boot(routes: any RoutesBuilder) throws {
        routes.get("health", use: check)
    }

    @Sendable
    func check(req: Request) async throws -> Response {
        var databaseStatus = "ok"
        do {
            try await req.db.sql()?.raw("SELECT 1").run()
        } catch {
            req.logger.error("Health check: database unreachable", metadata: ["error": .string(String(describing: error))])
            databaseStatus = "unavailable"
        }

        let body = HealthResponse(
            status: databaseStatus == "ok" ? "ok" : "degraded",
            database: databaseStatus,
            version: Environment.get("APP_VERSION") ?? "dev"
        )
        return try await body.encodeResponse(status: databaseStatus == "ok" ? .ok : .serviceUnavailable, for: req)
    }
}
