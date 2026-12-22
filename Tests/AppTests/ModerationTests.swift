@testable import App
import Fluent
import Testing
import XCTVapor

extension APITests {
    @Suite("Submissions, claims & moderation")
    struct ModerationTests {
        @Test("User submissions stay hidden until an admin approves them")
        func submissionWorkflow() async throws {
            try await withApp { app in
                let user = try await app.registerUser()
                let admin = try await app.adminToken()
                let input = CompanyInput(name: "Van Dijk Verhuizingen", city: "Leiden", kvkNumber: "1234 5678",
                                         serviceAreas: ["Leiden"], languagesSpoken: ["Dutch"])

                let created = try await app.send(.POST, "api/v1/companies", token: user.token, body: input)
                #expect(created.status == .created)
                let company = try created.content.decode(CompanyResponse.self)
                #expect(company.status == .pending)
                #expect(company.source == .submission)
                #expect(company.kvkNumber == "12345678")

                // Invisible to the public, visible to the submitter.
                let publicList = try await app.send(.GET, "api/v1/companies").content.decode(PageResponse<CompanyResponse>.self)
                #expect(publicList.items.isEmpty)
                let ownView = try await app.send(.GET, "api/v1/companies/\(company.id)", token: user.token).status
                #expect(ownView == .ok)

                let pending = try await app.send(.GET, "api/v1/admin/companies?status=pending", token: admin)
                    .content.decode(PageResponse<CompanyResponse>.self)
                #expect(pending.items.map(\.id) == [company.id])

                let approved = try await app.send(.PATCH, "api/v1/admin/companies/\(company.id)", token: admin,
                                                  body: AdminCompanyStatusInput(status: .approved)).status
                #expect(approved == .ok)
                let afterApproval = try await app.send(.GET, "api/v1/companies").content.decode(PageResponse<CompanyResponse>.self)
                #expect(afterApproval.items.map(\.id) == [company.id])
                #expect(afterApproval.items.first?.isVerified == false)
            }
        }

        @Test("Invalid KvK numbers are rejected")
        func kvkValidation() async throws {
            try await withApp { app in
                let user = try await app.registerUser()
                let input = CompanyInput(name: "Bad KvK BV", kvkNumber: "12AB")
                let status = try await app.send(.POST, "api/v1/companies", token: user.token, body: input).status
                #expect(status == .unprocessableEntity)
            }
        }

        @Test("An approved claim makes the claimant the verified owner who can edit the listing")
        func claimWorkflow() async throws {
            try await withApp { app in
                let company = try await Fixtures.company("De Verhuizers", city: "Delft", on: app.db)
                let companyPath = "api/v1/companies/\(try company.requireID())"
                let owner = try await app.registerUser()
                let rival = try await app.registerUser()
                let admin = try await app.adminToken()

                // Nobody can edit before the claim is approved.
                let edit = CompanyInput(name: "De Verhuizers", description: "Family business since 1985.", city: "Delft")
                let early = try await app.send(.PUT, companyPath, token: owner.token, body: edit).status
                #expect(early == .forbidden)

                let claimBody = CompanyClaimInput(kvkNumber: "87654321", jobTitle: "Owner", message: nil)
                let claim = try await app.send(.POST, "\(companyPath)/claims", token: owner.token, body: claimBody)
                #expect(claim.status == .created)
                let claimID = try claim.content.decode(CompanyClaimResponse.self).id
                let rivalClaim = try await app.send(.POST, "\(companyPath)/claims", token: rival.token, body: claimBody).status
                #expect(rivalClaim == .created)
                let duplicate = try await app.send(.POST, "\(companyPath)/claims", token: owner.token, body: claimBody).status
                #expect(duplicate == .conflict)

                let claims = try await app.send(.GET, "api/v1/admin/claims?status=pending", token: admin)
                    .content.decode(PageResponse<CompanyClaimResponse>.self)
                #expect(claims.items.count == 2)
                #expect(claims.items.allSatisfy { $0.claimantEmail != nil })

                let decision = try await app.send(.PATCH, "api/v1/admin/claims/\(claimID)", token: admin,
                                                  body: AdminClaimDecisionInput(status: .approved)).status
                #expect(decision == .ok)

                let listing = try await app.send(.GET, companyPath, token: owner.token).content.decode(CompanyResponse.self)
                #expect(listing.isVerified)
                #expect(listing.isMine)
                #expect(listing.kvkNumber == "87654321")

                // The competing claim was rejected automatically.
                let remaining = try await app.send(.GET, "api/v1/admin/claims?status=pending", token: admin)
                    .content.decode(PageResponse<CompanyClaimResponse>.self)
                #expect(remaining.items.isEmpty)

                let edited = try await app.send(.PUT, companyPath, token: owner.token, body: edit)
                #expect(edited.status == .ok)
                let editedListing = try edited.content.decode(CompanyResponse.self)
                #expect(editedListing.description == "Family business since 1985.")
                // The KvK number checked during the claim cannot be changed (or cleared) by the owner.
                #expect(editedListing.kvkNumber == "87654321")
                let rivalEdit = try await app.send(.PUT, companyPath, token: rival.token, body: edit).status
                #expect(rivalEdit == .forbidden)

                // Owners may not review their own business.
                let selfReview = try await app.send(.PUT, "\(companyPath)/reviews/mine", token: owner.token,
                                                    body: ReviewInput(rating: 5, comment: nil)).status
                #expect(selfReview == .forbidden)

                let mine = try await app.send(.GET, "api/v1/companies/mine", token: owner.token)
                    .content.decode([CompanyResponse].self)
                #expect(mine.map(\.name) == ["De Verhuizers"])
            }
        }

        @Test("Reported reviews can be hidden, which removes them from the rating")
        func reviewReports() async throws {
            try await withApp { app in
                let company = try await Fixtures.company("Snel Verhuizen", on: app.db)
                let companyPath = "api/v1/companies/\(try company.requireID())"
                let author = try await app.registerUser()
                let reporter = try await app.registerUser()
                let admin = try await app.adminToken()

                let review = try await app.send(.PUT, "\(companyPath)/reviews/mine", token: author.token,
                                                body: ReviewInput(rating: 1, comment: "Call 06-12345678 for the real story"))
                    .content.decode(ReviewResponse.self)
                let reportPath = "\(companyPath)/reviews/\(review.id)/reports"
                let report = ReviewReportInput(reason: .personalData, details: "Contains a phone number")

                let own = try await app.send(.POST, reportPath, token: author.token, body: report).status
                #expect(own == .unprocessableEntity)
                let first = try await app.send(.POST, reportPath, token: reporter.token, body: report).status
                #expect(first == .created)
                let again = try await app.send(.POST, reportPath, token: reporter.token, body: report).status
                #expect(again == .conflict)

                let open = try await app.send(.GET, "api/v1/admin/review-reports?status=open", token: admin)
                    .content.decode(PageResponse<ReviewReportResponse>.self)
                #expect(open.items.count == 1)
                let reportID = try #require(open.items.first?.id)

                let decided = try await app.send(.PATCH, "api/v1/admin/review-reports/\(reportID)", token: admin,
                                                 body: AdminReportDecisionInput(action: .hideReview))
                #expect(decided.status == .ok)
                let resolved = try decided.content.decode(ReviewReportResponse.self)
                #expect(resolved.status == .actioned)

                let listing = try await app.send(.GET, companyPath).content.decode(CompanyResponse.self)
                #expect(listing.reviewCount == 0)
                #expect(listing.averageRating == nil)
                let reviews = try await app.send(.GET, "\(companyPath)/reviews").content.decode(PageResponse<ReviewResponse>.self)
                #expect(reviews.items.isEmpty)
            }
        }

        @Test("Moderation endpoints are admin-only")
        func moderationRequiresAdmin() async throws {
            try await withApp { app in
                let user = try await app.registerUser()
                for path in ["api/v1/admin/companies", "api/v1/admin/claims", "api/v1/admin/review-reports"] {
                    let status = try await app.send(.GET, path, token: user.token).status
                    #expect(status == .forbidden, "\(path) must be admin-only")
                }
            }
        }
    }
}
