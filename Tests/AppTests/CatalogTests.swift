@testable import App
import Fluent
import Testing
import XCTVapor

extension APITests {
    @Suite("Neighborhoods & companies")
    struct CatalogTests {
        @Test("Neighborhoods are public, paginated and filterable")
        func listNeighborhoods() async throws {
            try await withApp { app in
                let page = try await app.send(.GET, "api/v1/neighborhoods?per=5")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(page.items.count == 5)
                #expect(page.metadata.total >= 13)
                #expect(page.metadata.pageCount == Int((Double(page.metadata.total) / 5).rounded(.up)))

                let utrecht = try await app.send(.GET, "api/v1/neighborhoods?city=Utrecht")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(!utrecht.items.isEmpty)
                #expect(utrecht.items.allSatisfy { $0.city == "Utrecht" })

                let cheap = try await app.send(.GET, "api/v1/neighborhoods?maxRent=600")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(cheap.items.allSatisfy { ($0.averageRent ?? .infinity) <= 600 })

                // `%` must be treated literally, not as a wildcard matching everything.
                let wildcard = try await app.send(.GET, "api/v1/neighborhoods?q=%25")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(wildcard.items.isEmpty)
            }
        }

        @Test("Nearby search returns results sorted by distance")
        func nearby() async throws {
            try await withApp { app in
                let results = try await app.send(.GET, "api/v1/neighborhoods/nearby?lat=52.09&lon=5.12&radius=10")
                    .content.decode([NeighborhoodResponse].self)
                #expect(!results.isEmpty)
                #expect(results.allSatisfy { $0.city == "Utrecht" })
                let distances = results.compactMap(\.distanceKm)
                #expect(distances == distances.sorted())

                let result1 = try await app.send(.GET, "api/v1/neighborhoods/nearby?lat=999&lon=5").status
                #expect(result1 == .badRequest)
            }
        }

        @Test("Only administrators can modify the catalogue")
        func catalogueWritesRequireAdmin() async throws {
            try await withApp { app in
                let user = try await app.registerUser()
                let admin = try await app.adminToken()
                let input = NeighborhoodInput(name: "Lombok", city: "Utrecht", description: nil,
                                              latitude: 52.0907, longitude: 5.0987, studentRating: 4.2,
                                              averageRent: 650, universityDistance: 3, transportScore: 4,
                                              safetyRating: 4.1, amenities: ["Market", " market "], tags: ["multicultural"])

                let result2 = try await app.send(.POST, "api/v1/neighborhoods", token: nil, body: input).status
                #expect(result2 == .unauthorized)
                let result3 = try await app.send(.POST, "api/v1/neighborhoods", token: user.token, body: input).status
                #expect(result3 == .forbidden)

                let created = try await app.send(.POST, "api/v1/neighborhoods", token: admin, body: input)
                #expect(created.status == .created)
                let result4 = try created.content.decode(NeighborhoodResponse.self).amenities
                #expect(result4 == ["Market"])

                // Same name in the same city violates the unique constraint → 409.
                let result5 = try await app.send(.POST, "api/v1/neighborhoods", token: admin, body: input).status
                #expect(result5 == .conflict)

                var invalid = input
                invalid.name = "Elsewhere"
                invalid.latitude = 123
                let result6 = try await app.send(.POST, "api/v1/neighborhoods", token: admin, body: invalid).status
                #expect(result6 == .badRequest)
            }
        }

        @Test("Company ratings are aggregated from reviews, one review per user")
        func reviewAggregation() async throws {
            try await withApp { app in
                let companyLookup = try await Company.query(on: app.db).first()
                let company = try #require(companyLookup)
                let companyID = try company.requireID()
                let path = "api/v1/companies/\(companyID)/reviews/mine"

                let alice = try await app.registerUser()
                let bob = try await app.registerUser()

                let result7 = try await app.send(.PUT, path, token: alice.token, body: ReviewInput(rating: 5, comment: "Great")).status
                #expect(result7 == .ok)
                let result8 = try await app.send(.PUT, path, token: bob.token, body: ReviewInput(rating: 3, comment: nil)).status
                #expect(result8 == .ok)
                // Alice edits her review instead of adding a second one.
                let result9 = try await app.send(.PUT, path, token: alice.token, body: ReviewInput(rating: 4, comment: "Good")).status
                #expect(result9 == .ok)

                var refreshed = try await app.send(.GET, "api/v1/companies/\(companyID)").content.decode(CompanyResponse.self)
                #expect(refreshed.reviewCount == 2)
                #expect(refreshed.averageRating == 3.5)

                let result10 = try await app.send(.DELETE, path, token: bob.token).status
                #expect(result10 == .noContent)
                refreshed = try await app.send(.GET, "api/v1/companies/\(companyID)").content.decode(CompanyResponse.self)
                #expect(refreshed.reviewCount == 1)
                #expect(refreshed.averageRating == 4)

                let reviews = try await app.send(.GET, "api/v1/companies/\(companyID)/reviews", token: alice.token)
                    .content.decode(PageResponse<ReviewResponse>.self)
                #expect(reviews.items.count == 1)
                #expect(reviews.items.first?.isMine == true)

                let result11 = try await app.send(.PUT, path, token: alice.token, body: ReviewInput(rating: 9, comment: nil)).status
                #expect(result11 == .badRequest)
            }
        }

        @Test("Companies can be filtered by city and language")
        func companyFilters() async throws {
            try await withApp { app in
                let inGroningen = try await app.send(.GET, "api/v1/companies?city=groningen")
                    .content.decode([CompanyResponse].self)
                #expect(!inGroningen.isEmpty)
                #expect(inGroningen.allSatisfy { $0.serviceAreas.contains("Groningen") })

                let german = try await app.send(.GET, "api/v1/companies?language=German")
                    .content.decode([CompanyResponse].self)
                #expect(german.allSatisfy { $0.languagesSpoken.contains("German") })
            }
        }
    }
}
