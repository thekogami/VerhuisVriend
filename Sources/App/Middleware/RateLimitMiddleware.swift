import Vapor

/// In-memory fixed-window rate limiter keyed by client identifier.
///
/// Good enough for a single instance; a multi-instance deployment would back this
/// with Redis so that limits are shared across replicas.
actor RateLimiter {
    struct Decision: Sendable {
        let allowed: Bool
        let remaining: Int
        let retryAfter: Int
    }

    private struct Window {
        var start: Date
        var count: Int
    }

    let limit: Int
    let window: TimeInterval
    private var windows: [String: Window] = [:]
    private var lastSweep = Date()

    init(limit: Int, window: TimeInterval) {
        self.limit = limit
        self.window = window
    }

    func check(_ key: String, now: Date = Date()) -> Decision {
        sweepIfNeeded(now: now)

        var current = windows[key] ?? Window(start: now, count: 0)
        if now.timeIntervalSince(current.start) >= window {
            current = Window(start: now, count: 0)
        }

        let retryAfter = max(1, Int((window - now.timeIntervalSince(current.start)).rounded(.up)))
        guard current.count < limit else {
            windows[key] = current
            return Decision(allowed: false, remaining: 0, retryAfter: retryAfter)
        }

        current.count += 1
        windows[key] = current
        return Decision(allowed: true, remaining: limit - current.count, retryAfter: retryAfter)
    }

    /// Drops expired windows so memory stays bounded by the number of *active* clients.
    private func sweepIfNeeded(now: Date) {
        guard now.timeIntervalSince(lastSweep) >= window else { return }
        lastSweep = now
        windows = windows.filter { now.timeIntervalSince($0.value.start) < window }
    }
}

struct RateLimitMiddleware: AsyncMiddleware {
    let limiter: RateLimiter
    /// Namespaces the key so different limiters never share counters.
    let scope: String

    func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let decision = await limiter.check("\(scope):\(request.clientIdentifier)")

        guard decision.allowed else {
            request.logger.warning("Rate limit exceeded", metadata: ["scope": .string(scope), "client": .string(request.clientIdentifier)])
            throw Abort(
                .tooManyRequests,
                headers: ["Retry-After": String(decision.retryAfter)],
                reason: "Too many requests. Please try again in \(decision.retryAfter) seconds."
            )
        }

        let response = try await next.respond(to: request)
        response.headers.replaceOrAdd(name: "X-RateLimit-Limit", value: String(limiter.limit))
        response.headers.replaceOrAdd(name: "X-RateLimit-Remaining", value: String(decision.remaining))
        return response
    }
}

extension Request {
    /// The client's IP address. `X-Real-IP` is only honoured when `TRUST_PROXY=true`,
    /// i.e. when a reverse proxy we control overwrites it; otherwise it could be spoofed.
    var clientIdentifier: String {
        if Environment.get("TRUST_PROXY")?.lowercased() == "true",
           let forwarded = headers.first(name: "X-Real-IP"), !forwarded.isEmpty {
            return forwarded
        }
        return remoteAddress?.ipAddress ?? "unknown"
    }
}
