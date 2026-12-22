import Vapor

// MARK: - Neighborhoods

struct NeighborhoodResponse: Content {
    let id: UUID
    let name: String
    let city: String
    let description: String?
    let latitude: Double
    let longitude: Double
    let studentRating: Double?
    let averageRent: Double?
    let universityDistance: Double?
    let transportScore: Int?
    let safetyRating: Double?
    let amenities: [String]
    let tags: [String]
    /// Only present on proximity queries: distance from the requested point, in km.
    let distanceKm: Double?
    let createdAt: Date?
    let updatedAt: Date?

    init(_ model: Neighborhood, distanceKm: Double? = nil) throws {
        self.id = try model.requireID()
        self.name = model.name
        self.city = model.city
        self.description = model.details
        self.latitude = model.latitude
        self.longitude = model.longitude
        self.studentRating = model.studentRating
        self.averageRent = model.averageRent
        self.universityDistance = model.universityDistance
        self.transportScore = model.transportScore
        self.safetyRating = model.safetyRating
        self.amenities = model.amenities
        self.tags = model.tags
        self.distanceKm = distanceKm.map { ($0 * 10).rounded() / 10 }
        self.createdAt = model.createdAt
        self.updatedAt = model.updatedAt
    }
}

/// Body for both `POST` and `PUT` (full replacement).
struct NeighborhoodInput: Content, Validatable {
    var name: String
    var city: String
    var description: String?
    var latitude: Double
    var longitude: Double
    var studentRating: Double?
    var averageRent: Double?
    var universityDistance: Double?
    var transportScore: Int?
    var safetyRating: Double?
    var amenities: [String]?
    var tags: [String]?

    static func validations(_ validations: inout Validations) {
        validations.add("name", as: String.self, is: .count(1...100))
        validations.add("city", as: String.self, is: .count(1...100))
        validations.add("description", as: String?.self, is: .nil || .count(...2000), required: false)
        validations.add("latitude", as: Double.self, is: .range(-90...90))
        validations.add("longitude", as: Double.self, is: .range(-180...180))
        validations.add("studentRating", as: Double?.self, is: .nil || .range(0...5), required: false)
        validations.add("averageRent", as: Double?.self, is: .nil || .range(0...100_000), required: false)
        validations.add("universityDistance", as: Double?.self, is: .nil || .range(0...1_000), required: false)
        validations.add("transportScore", as: Int?.self, is: .nil || .range(0...5), required: false)
        validations.add("safetyRating", as: Double?.self, is: .nil || .range(0...5), required: false)
    }

    func apply(to model: Neighborhood) throws {
        model.name = try name.requiredText("name", maxLength: 100)
        model.city = try city.requiredText("city", maxLength: 100)
        model.details = try description.optionalText("description", maxLength: 2000)
        model.latitude = latitude
        model.longitude = longitude
        model.studentRating = studentRating
        model.averageRent = averageRent
        model.universityDistance = universityDistance
        model.transportScore = transportScore
        model.safetyRating = safetyRating
        model.amenities = try (amenities ?? []).sanitizedList("amenities")
        model.tags = try (tags ?? []).sanitizedList("tags")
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
    let serviceAreas: [String]
    let servicesOffered: [String]
    let languagesSpoken: [String]
    let startingPrice: Double?
    let averageRating: Double?
    let reviewCount: Int
    let createdAt: Date?
    let updatedAt: Date?

    init(_ model: Company) throws {
        self.id = try model.requireID()
        self.name = model.name
        self.description = model.details
        self.email = model.email
        self.phone = model.phone
        self.website = model.website
        self.address = model.address
        self.serviceAreas = model.serviceAreas
        self.servicesOffered = model.servicesOffered
        self.languagesSpoken = model.languagesSpoken
        self.startingPrice = model.startingPrice
        self.averageRating = model.averageRating
        self.reviewCount = model.reviewCount
        self.createdAt = model.createdAt
        self.updatedAt = model.updatedAt
    }
}

struct CompanyInput: Content, Validatable {
    var name: String
    var description: String?
    var email: String?
    var phone: String?
    var website: String?
    var address: String?
    var serviceAreas: [String]?
    var servicesOffered: [String]?
    var languagesSpoken: [String]?
    var startingPrice: Double?

    static func validations(_ validations: inout Validations) {
        validations.add("name", as: String.self, is: .count(1...120))
        validations.add("description", as: String?.self, is: .nil || .count(...2000), required: false)
        validations.add("email", as: String?.self, is: .nil || .email, required: false)
        validations.add("phone", as: String?.self, is: .nil || .count(...32), required: false)
        validations.add("website", as: String?.self, is: .nil || .url, required: false)
        validations.add("address", as: String?.self, is: .nil || .count(...255), required: false)
        validations.add("startingPrice", as: Double?.self, is: .nil || .range(0...100_000), required: false)
    }

    func apply(to model: Company) throws {
        model.name = try name.requiredText("name", maxLength: 120)
        model.details = try description.optionalText("description", maxLength: 2000)
        model.email = try email.optionalText("email", maxLength: 254)?.lowercased()
        model.phone = try phone.optionalText("phone", maxLength: 32)
        model.website = try website.optionalText("website", maxLength: 255)
        model.address = try address.optionalText("address", maxLength: 255)
        model.serviceAreas = try (serviceAreas ?? []).sanitizedList("serviceAreas")
        model.servicesOffered = try (servicesOffered ?? []).sanitizedList("servicesOffered")
        model.languagesSpoken = try (languagesSpoken ?? []).sanitizedList("languagesSpoken")
        model.startingPrice = startingPrice

        // Only http(s) links may be rendered as clickable URLs in the client.
        if let site = model.website, !(site.lowercased().hasPrefix("https://") || site.lowercased().hasPrefix("http://")) {
            throw Abort(.unprocessableEntity, reason: "website must start with http:// or https://.")
        }
    }
}

// MARK: - Reviews

struct ReviewResponse: Content {
    let id: UUID
    let rating: Int
    let comment: String?
    let authorName: String
    let isMine: Bool
    let createdAt: Date?
    let updatedAt: Date?

    init(_ review: CompanyReview, currentUserID: UUID?) throws {
        self.id = try review.requireID()
        self.rating = review.rating
        self.comment = review.comment
        // Only the first name is shown publicly.
        self.authorName = review.user.name.split(separator: " ").first.map(String.init) ?? "Student"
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
