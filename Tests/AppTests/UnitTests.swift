@testable import App
import Foundation
import Testing

/// Pure logic tests: no database or HTTP server required.
@Suite("Unit")
struct UnitTests {
    // MARK: Geo

    @Test("Haversine distance Amsterdam → Utrecht is ~35 km")
    func haversineDistance() {
        let km = Geo.distanceKm(lat1: 52.3676, lon1: 4.9041, lat2: 52.0907, lon2: 5.1214)
        #expect(abs(km - 34.4) < 1.5)
    }

    @Test("Distance to the same point is zero")
    func zeroDistance() {
        #expect(Geo.distanceKm(lat1: 52, lon1: 5, lat2: 52, lon2: 5) == 0)
    }

    @Test("Bounding box contains every point within the radius")
    func boundingBoxContainsRadius() {
        let box = Geo.boundingBox(lat: 52.09, lon: 5.12, radiusKm: 10)
        #expect(box.minLat < 52.09 && box.maxLat > 52.09)
        #expect(box.minLon < 5.12 && box.maxLon > 5.12)
        // ~10 km north stays inside, ~20 km north falls outside.
        #expect(52.09 + 0.089 < box.maxLat)
        #expect(52.09 + 0.18 > box.maxLat)
    }

    // MARK: Checklist

    @Test("Checklist creates one task per template item, all open")
    func checklistInstantiation() throws {
        let moveDate = try #require(Calendar.utc.date(from: DateComponents(year: 2031, month: 6, day: 1, hour: 12)))
        let today = try #require(Calendar.utc.date(from: DateComponents(year: 2031, month: 1, day: 1)))
        let tasks = MoveChecklist.tasks(for: UUID(), moveDate: moveDate, today: today)

        #expect(tasks.count == MoveChecklist.template.count)
        #expect(tasks.allSatisfy { !$0.isCompleted })
        #expect(tasks.contains { $0.category == .administration && $0.priority == .high })
    }

    @Test("Due dates already in the past are clamped to today")
    func checklistClampsPastDueDates() throws {
        let today = try #require(Calendar.utc.date(from: DateComponents(year: 2031, month: 6, day: 1, hour: 15)))
        let moveDate = try #require(Calendar.utc.date(byAdding: .day, value: 2, to: today))
        let startOfToday = Calendar.utc.startOfDay(for: today)

        let tasks = MoveChecklist.tasks(for: UUID(), moveDate: moveDate, today: today)
        #expect(tasks.allSatisfy { ($0.dueDate ?? .distantPast) >= startOfToday })
    }

    // MARK: Rate limiter

    @Test("Rate limiter blocks after the limit and resets after the window")
    func rateLimiter() async {
        let limiter = RateLimiter(limit: 3, window: 60)
        let start = Date()

        for _ in 0..<3 {
            let decision = await limiter.check("ip", now: start)
            #expect(decision.allowed)
        }
        let blocked = await limiter.check("ip", now: start.addingTimeInterval(1))
        #expect(!blocked.allowed)
        #expect(blocked.retryAfter > 0)

        // Different clients have independent budgets.
        let otherClient = await limiter.check("other-ip", now: start)
        #expect(otherClient.allowed)
        // A new window starts after 60 s.
        let nextWindow = await limiter.check("ip", now: start.addingTimeInterval(61))
        #expect(nextWindow.allowed)
    }

    // MARK: Password policy

    @Test("Password policy", arguments: [
        ("short1", false),
        ("onlyletters", false),
        ("1234567890", false),
        ("Password123", true),
        (String(repeating: "a1", count: 37), false), // 74 bytes > bcrypt limit
    ])
    func passwordPolicy(password: String, isValid: Bool) {
        let passed = (try? PasswordPolicy.validate(password)) != nil
        #expect(passed == isValid)
    }

    // MARK: Input sanitising

    @Test("List sanitising trims, removes blanks and case-insensitive duplicates")
    func sanitizedList() throws {
        let result = try [" Cafés ", "", "cafés", "Parks", "  "].sanitizedList("amenities")
        #expect(result == ["Cafés", "Parks"])
    }

    @Test("List sanitising rejects too many entries")
    func sanitizedListLimit() {
        #expect(throws: (any Error).self) {
            try (0..<31).map { "tag\($0)" }.sanitizedList("tags")
        }
    }

    @Test("LIKE wildcards in user input are escaped")
    func likeEscaping() {
        #expect(likePattern(containing: "50%_off") == "%50\\%\\_off%")
    }

    @Test("Emails are normalised")
    func emailNormalisation() {
        #expect(User.normalize(email: "  Jane.Doe@Example.COM ") == "jane.doe@example.com")
    }

    @Test("Token hashing is deterministic hex SHA-256")
    func tokenHashing() {
        let hash = UserToken.hash("abc")
        #expect(hash == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }
}
