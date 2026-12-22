import Fluent
import Vapor

/// Public, read-only catalogue of neighbourhoods. Writes are restricted to administrators.
struct NeighborhoodController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let neighborhoods = routes.grouped("neighborhoods")
        neighborhoods.get(use: index)
        neighborhoods.get("cities", use: cities)
        neighborhoods.get("top-rated", use: topRated)
        neighborhoods.get("nearby", use: nearby)
        neighborhoods.get(":neighborhoodID", use: show)

        let admin = neighborhoods.grouped(UserBearerAuthenticator(), User.guardMiddleware(), RequireAdminMiddleware())
        admin.post(use: create)
        admin.put(":neighborhoodID", use: update)
        admin.delete(":neighborhoodID", use: delete)
    }

    /// GET /neighborhoods?q=&city=&maxRent=&minRating=&sort=rating|rent|name|distance&page=&per=
    @Sendable
    func index(req: Request) async throws -> PageResponse<NeighborhoodResponse> {
        let query = Neighborhood.query(on: req.db)

        if let term = req.query[String.self, at: "q"]?.trimmed, !term.isEmpty {
            let pattern = likePattern(containing: String(term.prefix(100)))
            query.group(.or) { group in
                group.filter(\.$name, .custom("ILIKE"), pattern)
                group.filter(\.$city, .custom("ILIKE"), pattern)
            }
        }
        if let city = req.query[String.self, at: "city"]?.trimmed, !city.isEmpty {
            query.filter(\.$city == city)
        }
        if let maxRent = req.query[Double.self, at: "maxRent"] {
            query.filter(\.$averageRent <= maxRent)
        }
        if let minRating = req.query[Double.self, at: "minRating"] {
            query.filter(\.$studentRating >= minRating)
        }

        switch req.query[String.self, at: "sort"] ?? "rating" {
        case "rent":
            query.sort(\.$averageRent, .ascending)
        case "name":
            query.sort(\.$name, .ascending)
        default:
            query.sort(\.$studentRating, .descending)
        }
        // Deterministic order across pages.
        query.sort(\.$name, .ascending).sort(\.$id, .ascending)

        return try await query.paginated(req.pageRequest(defaultPer: 12, maxPer: 50)) { try NeighborhoodResponse($0) }
    }

    /// GET /neighborhoods/cities: distinct cities, for filter dropdowns.
    @Sendable
    func cities(req: Request) async throws -> [String] {
        let cities = try await Neighborhood.query(on: req.db).unique().all(\.$city)
        return Array(Set(cities)).sorted()
    }

    /// GET /neighborhoods/top-rated?limit=
    @Sendable
    func topRated(req: Request) async throws -> [NeighborhoodResponse] {
        let limit = min(max(req.query[Int.self, at: "limit"] ?? 6, 1), 50)
        return try await Neighborhood.query(on: req.db)
            .filter(\.$studentRating != nil)
            .sort(\.$studentRating, .descending)
            .sort(\.$name, .ascending)
            .limit(limit)
            .all()
            .map { try NeighborhoodResponse($0) }
    }

    /// GET /neighborhoods/nearby?lat=&lon=&radius=&excludeID=
    ///
    /// A bounding box narrows candidates in SQL, then exact haversine distances
    /// are computed in Swift and results are returned closest first.
    @Sendable
    func nearby(req: Request) async throws -> [NeighborhoodResponse] {
        guard let lat = req.query[Double.self, at: "lat"], (-90...90).contains(lat),
              let lon = req.query[Double.self, at: "lon"], (-180...180).contains(lon)
        else {
            throw Abort(.badRequest, reason: "Query parameters 'lat' (-90...90) and 'lon' (-180...180) are required.")
        }
        let radius = min(max(req.query[Double.self, at: "radius"] ?? 5, 0.1), 200)
        let excludeID = req.query[String.self, at: "excludeID"].flatMap(UUID.init(uuidString:))
        let box = Geo.boundingBox(lat: lat, lon: lon, radiusKm: radius)

        let query = Neighborhood.query(on: req.db)
            .filter(\.$latitude >= box.minLat).filter(\.$latitude <= box.maxLat)
            .filter(\.$longitude >= box.minLon).filter(\.$longitude <= box.maxLon)
        if let excludeID {
            query.filter(\.$id != excludeID)
        }

        return try await query.all()
            .map { ($0, Geo.distanceKm(lat1: lat, lon1: lon, lat2: $0.latitude, lon2: $0.longitude)) }
            .filter { $0.1 <= radius }
            .sorted { $0.1 < $1.1 }
            .prefix(20)
            .map { try NeighborhoodResponse($0.0, distanceKm: $0.1) }
    }

    @Sendable
    func show(req: Request) async throws -> NeighborhoodResponse {
        try await NeighborhoodResponse(find(req))
    }

    @Sendable
    func create(req: Request) async throws -> Response {
        try NeighborhoodInput.validate(content: req)
        let input = try req.content.decode(NeighborhoodInput.self)
        let neighborhood = Neighborhood()
        try input.apply(to: neighborhood)
        try await save(neighborhood, on: req)
        return try await NeighborhoodResponse(neighborhood).encodeResponse(status: .created, for: req)
    }

    @Sendable
    func update(req: Request) async throws -> NeighborhoodResponse {
        let neighborhood = try await find(req)
        try NeighborhoodInput.validate(content: req)
        try req.content.decode(NeighborhoodInput.self).apply(to: neighborhood)
        try await save(neighborhood, on: req)
        return try NeighborhoodResponse(neighborhood)
    }

    @Sendable
    func delete(req: Request) async throws -> HTTPStatus {
        try await find(req).delete(on: req.db)
        return .noContent
    }

    // MARK: - Helpers

    private func find(_ req: Request) async throws -> Neighborhood {
        guard let neighborhood = try await Neighborhood.find(req.uuidParameter("neighborhoodID"), on: req.db) else {
            throw Abort(.notFound, reason: "Neighborhood not found.")
        }
        return neighborhood
    }

    private func save(_ neighborhood: Neighborhood, on req: Request) async throws {
        do {
            try await neighborhood.save(on: req.db)
        } catch let error as any DatabaseError where error.isConstraintFailure {
            throw Abort(.conflict, reason: "A neighborhood with this name already exists in \(neighborhood.city).")
        }
    }
}
