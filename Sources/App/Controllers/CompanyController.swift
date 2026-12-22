import Fluent
import Vapor

/// Moving companies (public catalogue, admin-managed) and their user reviews.
struct CompanyController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let companies = routes.grouped("companies")
        companies.get(use: index)
        companies.get(":companyID", use: show)

        // Optional auth: anonymous visitors can read reviews, signed-in users see which one is theirs.
        companies.grouped(UserBearerAuthenticator()).get(":companyID", "reviews", use: reviews)

        let signedIn = companies.grouped(UserBearerAuthenticator(), User.guardMiddleware())
        signedIn.put(":companyID", "reviews", "mine", use: upsertMyReview)
        signedIn.delete(":companyID", "reviews", "mine", use: deleteMyReview)

        let admin = signedIn.grouped(RequireAdminMiddleware())
        admin.post(use: create)
        admin.put(":companyID", use: update)
        admin.delete(":companyID", use: delete)
    }

    /// GET /companies?q=&city=&language=&sort=rating|price|name
    ///
    /// The catalogue is small (tens of rows), so array-membership filters run in Swift
    /// rather than with Postgres-specific `ANY()` SQL.
    @Sendable
    func index(req: Request) async throws -> [CompanyResponse] {
        var companies = try await Company.query(on: req.db).sort(\.$name).all()

        if let term = req.query[String.self, at: "q"]?.trimmed.lowercased(), !term.isEmpty {
            companies = companies.filter {
                $0.name.lowercased().contains(term)
                    || $0.servicesOffered.contains { $0.lowercased().contains(term) }
            }
        }
        if let city = req.query[String.self, at: "city"]?.trimmed.lowercased(), !city.isEmpty {
            companies = companies.filter { $0.serviceAreas.contains { $0.lowercased() == city } }
        }
        if let language = req.query[String.self, at: "language"]?.trimmed.lowercased(), !language.isEmpty {
            companies = companies.filter { $0.languagesSpoken.contains { $0.lowercased() == language } }
        }

        switch req.query[String.self, at: "sort"] ?? "rating" {
        case "price":
            companies.sort { ($0.startingPrice ?? .infinity) < ($1.startingPrice ?? .infinity) }
        case "name":
            break // already sorted by name
        default:
            companies.sort { ($0.averageRating ?? 0, $0.reviewCount) > ($1.averageRating ?? 0, $1.reviewCount) }
        }

        return try companies.map { try CompanyResponse($0) }
    }

    @Sendable
    func show(req: Request) async throws -> CompanyResponse {
        try await CompanyResponse(find(req))
    }

    @Sendable
    func create(req: Request) async throws -> Response {
        try CompanyInput.validate(content: req)
        let company = Company()
        try req.content.decode(CompanyInput.self).apply(to: company)
        try await save(company, on: req)
        return try await CompanyResponse(company).encodeResponse(status: .created, for: req)
    }

    @Sendable
    func update(req: Request) async throws -> CompanyResponse {
        let company = try await find(req)
        try CompanyInput.validate(content: req)
        try req.content.decode(CompanyInput.self).apply(to: company)
        try await save(company, on: req)
        return try CompanyResponse(company)
    }

    @Sendable
    func delete(req: Request) async throws -> HTTPStatus {
        try await find(req).delete(on: req.db)
        return .noContent
    }

    // MARK: - Reviews

    /// GET /companies/:companyID/reviews?page=&per=
    @Sendable
    func reviews(req: Request) async throws -> PageResponse<ReviewResponse> {
        let company = try await find(req)
        let currentUserID = req.auth.get(User.self)?.id
        return try await CompanyReview.query(on: req.db)
            .filter(\.$company.$id == company.requireID())
            .with(\.$user)
            .sort(\.$createdAt, .descending)
            .paginated(req.pageRequest(defaultPer: 10, maxPer: 50)) { try ReviewResponse($0, currentUserID: currentUserID) }
    }

    /// PUT /companies/:companyID/reviews/mine: creates or replaces the caller's review.
    @Sendable
    func upsertMyReview(req: Request) async throws -> ReviewResponse {
        let user = try req.auth.require(User.self)
        let userID = try user.requireID()
        let companyID = try await find(req).requireID()
        try ReviewInput.validate(content: req)
        let input = try req.content.decode(ReviewInput.self)
        let comment = try input.comment.optionalText("comment", maxLength: 1000)

        let review: CompanyReview
        do {
            review = try await req.db.transaction { db in
                let review = try await CompanyReview.query(on: db)
                    .filter(\.$company.$id == companyID)
                    .filter(\.$user.$id == userID)
                    .first()
                    ?? CompanyReview(companyID: companyID, userID: userID, rating: input.rating, comment: comment)
                review.rating = input.rating
                review.comment = comment
                try await review.save(on: db)
                try await ReviewAggregator.refresh(companyID: companyID, on: db)
                return review
            }
        } catch let error as any DatabaseError where error.isConstraintFailure {
            throw Abort(.conflict, reason: "Your review is already being saved. Please retry.")
        }

        review.$user.value = user
        return try ReviewResponse(review, currentUserID: userID)
    }

    /// DELETE /companies/:companyID/reviews/mine
    @Sendable
    func deleteMyReview(req: Request) async throws -> HTTPStatus {
        let userID = try req.auth.require(User.self).requireID()
        let companyID = try await find(req).requireID()

        try await req.db.transaction { db in
            guard let review = try await CompanyReview.query(on: db)
                .filter(\.$company.$id == companyID)
                .filter(\.$user.$id == userID)
                .first()
            else {
                throw Abort(.notFound, reason: "You have not reviewed this company.")
            }
            try await review.delete(on: db)
            try await ReviewAggregator.refresh(companyID: companyID, on: db)
        }
        return .noContent
    }

    // MARK: - Helpers

    private func find(_ req: Request) async throws -> Company {
        guard let company = try await Company.find(req.uuidParameter("companyID"), on: req.db) else {
            throw Abort(.notFound, reason: "Company not found.")
        }
        return company
    }

    private func save(_ company: Company, on req: Request) async throws {
        do {
            try await company.save(on: req.db)
        } catch let error as any DatabaseError where error.isConstraintFailure {
            throw Abort(.conflict, reason: "A company with this name already exists.")
        }
    }
}

/// Keeps `companies.average_rating` / `review_count` consistent with `company_reviews`.
/// Always called inside the same transaction as the review write.
enum ReviewAggregator {
    static func refresh(companyID: UUID, on db: any Database) async throws {
        guard let company = try await Company.find(companyID, on: db) else { return }
        let ratings = try await CompanyReview.query(on: db)
            .filter(\.$company.$id == companyID)
            .all(\.$rating)

        company.reviewCount = ratings.count
        company.averageRating = ratings.isEmpty
            ? nil
            : (Double(ratings.reduce(0, +)) / Double(ratings.count) * 100).rounded() / 100
        try await company.save(on: db)
    }
}
