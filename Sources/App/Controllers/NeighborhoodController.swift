import Fluent
import Vapor

/// Public, read-only catalogue of Dutch districts backed by official CBS statistics.
/// Statistics are owned by the import job; administrators may only add editorial text.
struct NeighborhoodController: RouteCollection {
    func boot(routes: any RoutesBuilder) throws {
        let neighborhoods = routes.grouped("neighborhoods")
        neighborhoods.get(use: index)
        neighborhoods.get("municipalities", use: municipalities)
        neighborhoods.get("nearby", use: nearby)
        neighborhoods.get(":neighborhoodID", use: show)

        let admin = neighborhoods.grouped(UserBearerAuthenticator(), User.guardMiddleware(), RequireAdminMiddleware())
        admin.patch(":neighborhoodID", use: updateEditorial)
    }

    /// GET /neighborhoods?q=&municipality=&maxHomeValue=&maxStationKm=&sort=name|population|homeValue|station&page=&per=
    @Sendable
    func index(req: Request) async throws -> PageResponse<NeighborhoodResponse> {
        let query = Neighborhood.query(on: req.db)

        if let term = req.query[String.self, at: "q"]?.trimmed, !term.isEmpty {
            let pattern = likePattern(containing: String(term.prefix(100)))
            query.group(.or) { group in
                group.filter(\.$name, .custom("ILIKE"), pattern)
                group.filter(\.$municipality, .custom("ILIKE"), pattern)
                group.filter(\.$code, .custom("ILIKE"), pattern)
            }
        }
        if let municipality = req.query[String.self, at: "municipality"]?.trimmed, !municipality.isEmpty {
            query.filter(\.$municipality == municipality)
        }
        if let maxHomeValue = req.query[Int.self, at: "maxHomeValue"] {
            query.filter(\.$averageHomeValue <= maxHomeValue)
        }
        if let maxStationKm = req.query[Double.self, at: "maxStationKm"] {
            query.filter(\.$trainStationKm <= maxStationKm)
        }

        switch req.query[String.self, at: "sort"] ?? "name" {
        case "population":
            query.sort(\.$population, .descending)
        case "homeValue":
            query.sort(\.$averageHomeValue, .ascending)
        case "station":
            query.sort(\.$trainStationKm, .ascending)
        default:
            break
        }
        // Deterministic order across pages.
        query.sort(\.$name, .ascending).sort(\.$municipality, .ascending).sort(\.$id, .ascending)

        return try await query.paginated(req.pageRequest(defaultPer: 12, maxPer: 50)) { try NeighborhoodResponse($0) }
    }

    /// GET /neighborhoods/municipalities: distinct municipalities, for filter dropdowns.
    @Sendable
    func municipalities(req: Request) async throws -> [String] {
        let names = try await Neighborhood.query(on: req.db).unique().all(\.$municipality)
        return Array(Set(names)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// GET /neighborhoods/nearby?lat=&lon=&radius=&excludeID=
    ///
    /// A bounding box narrows candidates in SQL (indexed), then exact haversine distances
    /// are computed in Swift and results are returned closest first.
    @Sendable
    func nearby(req: Request) async throws -> [NeighborhoodResponse] {
        guard let lat = req.query[Double.self, at: "lat"], (-90...90).contains(lat),
              let lon = req.query[Double.self, at: "lon"], (-180...180).contains(lon)
        else {
            throw Abort(.badRequest, reason: "Query parameters 'lat' (-90...90) and 'lon' (-180...180) are required.")
        }
        let radius = min(max(req.query[Double.self, at: "radius"] ?? 3, 0.1), 50)
        let excludeID = req.query[String.self, at: "excludeID"].flatMap(UUID.init(uuidString:))
        let box = Geo.boundingBox(lat: lat, lon: lon, radiusKm: radius)

        let query = Neighborhood.query(on: req.db)
            .filter(\.$latitude >= box.minLat).filter(\.$latitude <= box.maxLat)
            .filter(\.$longitude >= box.minLon).filter(\.$longitude <= box.maxLon)
            .limit(2_000)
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

    /// PATCH /neighborhoods/:id (admin): editorial description only.
    @Sendable
    func updateEditorial(req: Request) async throws -> NeighborhoodResponse {
        let neighborhood = try await find(req)
        try NeighborhoodEditorialInput.validate(content: req)
        let input = try req.content.decode(NeighborhoodEditorialInput.self)
        neighborhood.details = try input.description.optionalText("description", maxLength: 2000)
        try await neighborhood.save(on: req.db)
        return try NeighborhoodResponse(neighborhood)
    }

    private func find(_ req: Request) async throws -> Neighborhood {
        guard let neighborhood = try await Neighborhood.find(req.uuidParameter("neighborhoodID"), on: req.db) else {
            throw Abort(.notFound, reason: "Neighborhood not found.")
        }
        return neighborhood
    }
}
