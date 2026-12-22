import Fluent
import Vapor

struct APIInfo: Content {
    let name: String
    let version: String
    let basePath: String
}

func routes(_ app: Application) throws {
    let config = app.appConfig
    let apiLimiter = RateLimiter(limit: config.apiRateLimit, window: config.apiRateLimitWindow)
    let authLimiter = RateLimiter(limit: config.authRateLimit, window: config.authRateLimitWindow)
    let submissionLimiter = RateLimiter(limit: config.submissionRateLimit, window: 3_600)

    app.get { _ in
        APIInfo(name: "VerhuisVriend API", version: "v1", basePath: "/api/v1")
    }

    // Un-throttled probe for orchestrators: GET /health
    try app.register(collection: HealthController())

    // Versioned, rate-limited public API: /api/v1/...
    let api = app.grouped("api", "v1")
        .grouped(RateLimitMiddleware(limiter: apiLimiter, scope: "api"))

    try api.register(collection: HealthController())
    try api.register(collection: AuthController(authRateLimiter: authLimiter))
    try api.register(collection: NeighborhoodController())
    try api.register(collection: CompanyController(submissionRateLimiter: submissionLimiter))
    try api.register(collection: MoveController())
    try api.register(collection: NoteController())
    try api.register(collection: AdminController())
}
