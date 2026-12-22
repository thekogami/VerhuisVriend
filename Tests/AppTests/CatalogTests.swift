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
                try await Fixtures.seedNeighborhoods(on: app.db)

                let page = try await app.send(.GET, "api/v1/neighborhoods?per=2")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(page.items.count == 2)
                #expect(page.metadata.total == 5)
                #expect(page.metadata.pageCount == 3)

                let utrecht = try await app.send(.GET, "api/v1/neighborhoods?municipality=Utrecht")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(utrecht.items.count == 3)
                #expect(utrecht.items.allSatisfy { $0.municipality == "Utrecht" })
                #expect(utrecht.items.first?.dataSource.contains("CBS") == true)

                let affordable = try await app.send(.GET, "api/v1/neighborhoods?maxHomeValue=400000&sort=homeValue")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(affordable.items.map(\.name) == ["Overvecht", "Stadsdriehoek"])

                let municipalities = try await app.send(.GET, "api/v1/neighborhoods/municipalities")
                    .content.decode([String].self)
                #expect(municipalities == ["Amsterdam", "Rotterdam", "Utrecht"])

                // `%` must be treated literally, not as a wildcard matching everything.
                let wildcard = try await app.send(.GET, "api/v1/neighborhoods?q=%25")
                    .content.decode(PageResponse<NeighborhoodResponse>.self)
                #expect(wildcard.items.isEmpty)
            }
        }

        @Test("Nearby search returns results sorted by distance")
        func nearby() async throws {
            try await withApp { app in
                try await Fixtures.seedNeighborhoods(on: app.db)
                let results = try await app.send(.GET, "api/v1/neighborhoods/nearby?lat=52.09&lon=5.12&radius=10")
                    .content.decode([NeighborhoodResponse].self)
                #expect(results.count == 3)
                #expect(results.allSatisfy { $0.municipality == "Utrecht" })
                let distances = results.compactMap(\.distanceKm)
                #expect(distances == distances.sorted())

                let invalid = try await app.send(.GET, "api/v1/neighborhoods/nearby?lat=999&lon=5").status
                #expect(invalid == .badRequest)
            }
        }

        @Test("Only administrators can edit neighborhood descriptions; statistics are read-only")
        func editorialRequiresAdmin() async throws {
            try await withApp { app in
                let district = try await Fixtures.neighborhood("WK0344AA", name: "Binnenstad", municipality: "Utrecht",
                                                               lat: 52.09, lon: 5.12, on: app.db)
                let path = "api/v1/neighborhoods/\(try district.requireID())"
                let user = try await app.registerUser()
                let admin = try await app.adminToken()
                let body = NeighborhoodEditorialInput(description: "Historic centre with canals.")

                let anonymous = try await app.send(.PATCH, path, token: nil, body: body).status
                #expect(anonymous == .unauthorized)
                let regular = try await app.send(.PATCH, path, token: user.token, body: body).status
                #expect(regular == .forbidden)

                let updated = try await app.send(.PATCH, path, token: admin, body: body)
                #expect(updated.status == .ok)
                let description = try updated.content.decode(NeighborhoodResponse.self).description
                #expect(description == "Historic centre with canals.")

                let removedCreate = try await app.send(.POST, "api/v1/neighborhoods", token: admin, body: body).status
                #expect(removedCreate == .notFound)
            }
        }

        @Test("Company ratings are aggregated from reviews, one review per user")
        func reviewAggregation() async throws {
            try await withApp { app in
                let company = try await Fixtures.company("Verhuisbedrijf Utrecht", city: "Utrecht", on: app.db)
                let companyID = try company.requireID()
                let path = "api/v1/companies/\(companyID)/reviews/mine"

                let alice = try await app.registerUser()
                let bob = try await app.registerUser()

                let first = try await app.send(.PUT, path, token: alice.token, body: ReviewInput(rating: 5, comment: "Great")).status
                #expect(first == .ok)
                let second = try await app.send(.PUT, path, token: bob.token, body: ReviewInput(rating: 3, comment: nil)).status
                #expect(second == .ok)
                // Alice edits her review instead of adding a second one.
                let edited = try await app.send(.PUT, path, token: alice.token, body: ReviewInput(rating: 4, comment: "Good")).status
                #expect(edited == .ok)

                var refreshed = try await app.send(.GET, "api/v1/companies/\(companyID)").content.decode(CompanyResponse.self)
                #expect(refreshed.reviewCount == 2)
                #expect(refreshed.averageRating == 3.5)

                let deleted = try await app.send(.DELETE, path, token: bob.token).status
                #expect(deleted == .noContent)
                refreshed = try await app.send(.GET, "api/v1/companies/\(companyID)").content.decode(CompanyResponse.self)
                #expect(refreshed.reviewCount == 1)
                #expect(refreshed.averageRating == 4)

                let reviews = try await app.send(.GET, "api/v1/companies/\(companyID)/reviews", token: alice.token)
                    .content.decode(PageResponse<ReviewResponse>.self)
                #expect(reviews.items.count == 1)
                #expect(reviews.items.first?.isMine == true)
                #expect(reviews.items.first?.isVerifiedMove == false)

                let invalid = try await app.send(.PUT, path, token: alice.token, body: ReviewInput(rating: 9, comment: nil)).status
                #expect(invalid == .badRequest)
            }
        }

        @Test("A completed move with the company marks the review as a verified move")
        func verifiedMoveReview() async throws {
            try await withApp { app in
                let company = try await Fixtures.company("Movers BV", on: app.db)
                let companyID = try company.requireID()
                let session = try await app.registerUser()

                let move = MoveInput(title: "Move", moveDate: futureMoveDate(), fromLocation: "A", toLocation: "B",
                                     status: .completed, companyID: companyID)
                let created = try await app.send(.POST, "api/v1/moves", token: session.token, body: move).status
                #expect(created == .created)

                let review = try await app.send(.PUT, "api/v1/companies/\(companyID)/reviews/mine", token: session.token,
                                                body: ReviewInput(rating: 5, comment: "On time"))
                    .content.decode(ReviewResponse.self)
                #expect(review.isVerifiedMove)
            }
        }

        @Test("Companies can be filtered by city and language; only approved listings are public")
        func companyFilters() async throws {
            try await withApp { app in
                try await Fixtures.company("Groningen Verhuizingen", city: "Groningen", languages: ["Dutch", "German"], on: app.db)
                try await Fixtures.company("Noord Movers", areas: ["Groningen", "Assen"], languages: ["Dutch", "English"], on: app.db)
                try await Fixtures.company("Utrecht Moves", city: "Utrecht", languages: ["English"], on: app.db)
                let hidden = try await Fixtures.company("Pending Movers", city: "Groningen", status: .pending, on: app.db)

                let inGroningen = try await app.send(.GET, "api/v1/companies?city=groningen")
                    .content.decode(PageResponse<CompanyResponse>.self)
                #expect(Set(inGroningen.items.map(\.name)) == ["Groningen Verhuizingen", "Noord Movers"])

                let german = try await app.send(.GET, "api/v1/companies?language=German")
                    .content.decode(PageResponse<CompanyResponse>.self)
                #expect(german.items.map(\.name) == ["Groningen Verhuizingen"])

                let pendingStatus = try await app.send(.GET, "api/v1/companies/\(try hidden.requireID())").status
                #expect(pendingStatus == .notFound)
            }
        }
    }
}
