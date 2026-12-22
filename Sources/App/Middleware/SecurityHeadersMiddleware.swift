import Vapor

/// Adds defensive HTTP headers to every API response.
struct SecurityHeadersMiddleware: AsyncMiddleware {
    let isProduction: Bool

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let response = try await next.respond(to: request)
        let headers: [(String, String)] = [
            ("X-Content-Type-Options", "nosniff"),
            ("X-Frame-Options", "DENY"),
            ("Referrer-Policy", "no-referrer"),
            // The API only ever returns JSON, so nothing may be loaded or executed from it.
            ("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'"),
            ("Cross-Origin-Resource-Policy", "same-site"),
            ("Permissions-Policy", "geolocation=(), camera=(), microphone=()"),
        ]
        for (name, value) in headers {
            response.headers.replaceOrAdd(name: name, value: value)
        }
        if isProduction {
            response.headers.replaceOrAdd(name: "Strict-Transport-Security", value: "max-age=63072000; includeSubDomains")
        }
        // Authenticated responses must never be cached by shared caches.
        if request.headers.bearerAuthorization != nil {
            response.headers.replaceOrAdd(name: .cacheControl, value: "no-store")
        }
        return response
    }
}
