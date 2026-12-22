import Vapor

// MARK: - Neighborhoods

struct NeighborhoodResponse: Content {
    let id: UUID
    let code: String
    let name: String
    let municipality: String
    let municipalityCode: String
    let description: String?
    let latitude: Double
    let longitude: Double
    let population: Int?
    let populationDensity: Int?
    let averageHomeValue: Int?
    let rentalHomesPercentage: Int?
    let ownerOccupiedPercentage: Int?
    let singlePersonHouseholdsPercentage: Int?
    let age15To24Percentage: Int?
    let age25To44Percentage: Int?
    let trainStationKm: Double?
    let supermarketKm: Double?
    let generalPractitionerKm: Double?
    let primarySchoolKm: Double?
    let daycareKm: Double?
    let dataYear: Int
    /// Human-readable attribution required by the CC BY 4.0 licence of the source data.
    let dataSource: String
    /// Only present on proximity queries: distance from the requested point, in km.
    let distanceKm: Double?
    let updatedAt: Date?

    init(_ model: Neighborhood, distanceKm: Double? = nil) throws {
        self.id = try model.requireID()
        self.code = model.code
        self.name = model.name
        self.municipality = model.municipality
        self.municipalityCode = model.municipalityCode
        self.description = model.details
        self.latitude = model.latitude
        self.longitude = model.longitude
        self.population = model.population
        self.populationDensity = model.populationDensity
        self.averageHomeValue = model.averageHomeValue
        self.rentalHomesPercentage = model.rentalHomesPercentage
        self.ownerOccupiedPercentage = model.ownerOccupiedPercentage
        self.singlePersonHouseholdsPercentage = model.singlePersonHouseholdsPercentage
        self.age15To24Percentage = model.age15To24Percentage
        self.age25To44Percentage = model.age25To44Percentage
        self.trainStationKm = model.trainStationKm
        self.supermarketKm = model.supermarketKm
        self.generalPractitionerKm = model.generalPractitionerKm
        self.primarySchoolKm = model.primarySchoolKm
        self.daycareKm = model.daycareKm
        self.dataYear = model.dataYear
        self.dataSource = "CBS Kerncijfers wijken en buurten \(model.dataYear), via PDOK (CC BY 4.0)"
        self.distanceKm = distanceKm.map { ($0 * 10).rounded() / 10 }
        self.updatedAt = model.updatedAt
    }
}

/// Admins may only add editorial text; statistics are owned by the CBS import.
struct NeighborhoodEditorialInput: Content, Validatable {
    var description: String?

    static func validations(_ validations: inout Validations) {
        validations.add("description", as: String?.self, is: .nil || .count(...2000), required: false)
    }
}

// MARK: - Companies

struct CompanyResponse: Content {
    let id: UUID
    let name: String
    let description: String?
    let email: String?
    let phone: String?
    let website: String?
    let address: String?
    let postcode: String?
    let city: String?
    let latitude: Double?
    let longitude: Double?
    let kvkNumber: String?
    let serviceAreas: [String]
    let servicesOffered: [String]
    let languagesSpoken: [String]
    let startingPrice: Double?
    let status: Company.Status
    let source: Company.Source
    /// A representative's claim was approved by an administrator.
    let isVerified: Bool
    /// The signed-in user manages this listing.
    let isMine: Bool
    let averageRating: Double?
    let reviewCount: Int
    let updatedAt: Date?

    init(_ model: Company, currentUserID: UUID? = nil) throws {
        self.id = try model.requireID()
        self.name = model.name
        self.description = model.details
        self.email = model.email
        self.phone = model.phone
        self.website = model.website
        self.address = model.address
        self.postcode = model.postcode
        self.city = model.city
        self.latitude = model.latitude
        self.longitude = model.longitude
        self.kvkNumber = model.kvkNumber
        self.serviceAreas = model.serviceAreas
        self.servicesOffered = model.servicesOffered
        self.languagesSpoken = model.languagesSpoken
        self.startingPrice = model.startingPrice
        self.status = model.status
        self.source = model.source
        self.isVerified = model.isVerified
        self.isMine = currentUserID != nil && model.$owner.id == currentUserID
        self.averageRating = model.averageRating
        self.reviewCount = model.reviewCount
        self.updatedAt = model.updatedAt
    }
}

/// Body for submitting (POST) and editing (PUT) a listing.
struct CompanyInput: Content, Validatable {
    var name: String
    var description: String?
    var email: String?
    var phone: String?
    var website: String?
    var address: String?
    var postcode: String?
    var city: String?
    var kvkNumber: String?
    var serviceAreas: [String]?
    var servicesOffered: [String]?
    var languagesSpoken: [String]?
    var startingPrice: Double?

    static func validations(_ validations: inout Validations) {
        validations.add("name", as: String.self, is: .count(1...120))
        validations.add("description", as: String?.self, is: .nil || .count(...2000), required: false)
        validations.add("email", as: String?.self, is: .nil || .empty || .email, required: false)
        validations.add("phone", as: String?.self, is: .nil || .count(...32), required: false)
        validations.add("website", as: String?.self, is: .nil || .empty || .url, required: false)
        validations.add("address", as: String?.self, is: .nil || .count(...255), required: false)
        validations.add("postcode", as: String?.self, is: .nil || .count(...10), required: false)
        validations.add("city", as: String?.self, is: .nil || .count(...100), required: false)
        validations.add("startingPrice", as: Double?.self, is: .nil || .range(0...100_000), required: false)
    }

    func apply(to model: Company) throws {
        model.name = try name.requiredText("name", maxLength: 120)
        model.details = try description.optionalText("description", maxLength: 2000)
        model.email = try email.optionalText("email", maxLength: 254)?.lowercased()
        model.phone = try phone.optionalText("phone", maxLength: 32)
        model.address = try address.optionalText("address", maxLength: 255)
        model.postcode = try postcode.optionalText("postcode", maxLength: 10)?.uppercased()
        model.city = try city.optionalText("city", maxLength: 100)
        model.kvkNumber = try BusinessIdentifiers.kvkNumber(kvkNumber)
        model.serviceAreas = try (serviceAreas ?? []).sanitizedList("serviceAreas")
        model.servicesOffered = try (servicesOffered ?? []).sanitizedList("servicesOffered")
        model.languagesSpoken = try (languagesSpoken ?? []).sanitizedList("languagesSpoken")
        model.startingPrice = startingPrice

        let site = try website.optionalText("website", maxLength: 255)
        if site != nil, BusinessIdentifiers.website(site) == nil {
            throw Abort(.unprocessableEntity, reason: "website must be an http:// or https:// URL.")
        }
        model.website = site
    }
}

struct CompanyClaimInput: Content, Validatable {
    var kvkNumber: String
    var jobTitle: String
    var message: String?

    static func validations(_ validations: inout Validations) {
        validations.add("kvkNumber", as: String.self, is: .count(8...12))
        validations.add("jobTitle", as: String.self, is: .count(2...100))
        validations.add("message", as: String?.self, is: .nil || .count(...1000), required: false)
    }
}

struct CompanyClaimResponse: Content {
    let id: UUID
    let companyID: UUID
    let companyName: String?
    let kvkNumber: String
    let jobTitle: String
    let message: String?
    let status: CompanyClaim.Status
    /// Claimant details: only included for administrators.
    let claimantName: String?
    let claimantEmail: String?
    let createdAt: Date?
    let reviewedAt: Date?

    init(_ claim: CompanyClaim, includeClaimant: Bool) throws {
        self.id = try claim.requireID()
        self.companyID = claim.$company.id
        self.companyName = claim.$company.value?.name
        self.kvkNumber = claim.kvkNumber
        self.jobTitle = claim.jobTitle
        self.message = claim.message
        self.status = claim.status
        self.claimantName = includeClaimant ? claim.$user.value?.name : nil
        self.claimantEmail = includeClaimant ? claim.$user.value?.email : nil
        self.createdAt = claim.createdAt
        self.reviewedAt = claim.reviewedAt
    }
}

// MARK: - Reviews

struct ReviewResponse: Content {
    let id: UUID
    let rating: Int
    let comment: String?
    let authorName: String
    let isVerifiedMove: Bool
    let isMine: Bool
    let createdAt: Date?
    let updatedAt: Date?

    init(_ review: CompanyReview, currentUserID: UUID?) throws {
        self.id = try review.requireID()
        self.rating = review.rating
        self.comment = review.comment
        // Data minimisation: only the first name is shown publicly.
        self.authorName = review.user.name.split(separator: " ").first.map(String.init) ?? "User"
        self.isVerifiedMove = review.isVerifiedMove
        self.isMine = currentUserID != nil && review.$user.id == currentUserID
        self.createdAt = review.createdAt
        self.updatedAt = review.updatedAt
    }
}

struct ReviewInput: Content, Validatable {
    var rating: Int
    var comment: String?

    static func validations(_ validations: inout Validations) {
        validations.add("rating", as: Int.self, is: .range(1...5))
        validations.add("comment", as: String?.self, is: .nil || .count(...1000), required: false)
    }
}

struct ReviewReportInput: Content, Validatable {
    var reason: ReviewReport.Reason
    var details: String?

    static func validations(_ validations: inout Validations) {
        validations.add("reason", as: String.self, is: .in(ReviewReport.Reason.allCases.map(\.rawValue)))
        validations.add("details", as: String?.self, is: .nil || .count(...1000), required: false)
    }
}

struct ReviewReportResponse: Content {
    let id: UUID
    let reviewID: UUID
    let reason: ReviewReport.Reason
    let details: String?
    let status: ReviewReport.Status
    let reviewRating: Int?
    let reviewComment: String?
    let reviewIsHidden: Bool?
    let companyID: UUID?
    let createdAt: Date?
    let resolvedAt: Date?

    init(_ report: ReviewReport) throws {
        self.id = try report.requireID()
        self.reviewID = report.$review.id
        self.reason = report.reason
        self.details = report.details
        self.status = report.status
        let review = report.$review.value
        self.reviewRating = review?.rating
        self.reviewComment = review?.comment
        self.reviewIsHidden = review?.isHidden
        self.companyID = review?.$company.id
        self.createdAt = report.createdAt
        self.resolvedAt = report.resolvedAt
    }
}

// MARK: - Admin moderation

struct AdminCompanyStatusInput: Content {
    var status: Company.Status
}

struct AdminClaimDecisionInput: Content {
    var status: CompanyClaim.Status
}

struct AdminReportDecisionInput: Content {
    enum Action: String, Codable {
        /// The review stays visible.
        case dismiss
        /// The review is hidden and excluded from the rating.
        case hideReview = "hide_review"
    }
    var action: Action
}
