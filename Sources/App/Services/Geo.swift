import Foundation

enum Geo {
    static let earthRadiusKm = 6_371.0

    /// Great-circle distance between two coordinates (haversine formula), in kilometres.
    static func distanceKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let dLat = (lat2 - lat1).radians
        let dLon = (lon2 - lon1).radians
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1.radians) * cos(lat2.radians) * sin(dLon / 2) * sin(dLon / 2)
        return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    /// A latitude/longitude box that fully contains the circle of `radiusKm` around a point.
    /// Used to pre-filter rows in SQL (index friendly) before computing exact distances.
    static func boundingBox(lat: Double, lon: Double, radiusKm: Double) -> (minLat: Double, maxLat: Double, minLon: Double, maxLon: Double) {
        let latDelta = (radiusKm / earthRadiusKm).degrees
        let lonDelta = (radiusKm / (earthRadiusKm * max(cos(lat.radians), 0.000_001))).degrees
        return (lat - latDelta, lat + latDelta, lon - lonDelta, lon + lonDelta)
    }

    /// Representative point of a GeoJSON geometry (lon/lat order, WGS84).
    /// Polygons use the area-weighted centroid of their outer rings; a planar approximation is
    /// accurate to a few metres at the scale of a city district.
    static func centroid(of geometry: GeoJSONGeometry) -> (lat: Double, lon: Double)? {
        let result: (lat: Double, lon: Double)?
        switch geometry {
        case .point(let p):
            result = p.count >= 2 ? (p[1], p[0]) : nil
        case .lineString(let line):
            result = mean(of: line)
        case .multiLineString(let lines):
            result = mean(of: lines.flatMap { $0 })
        case .polygon(let rings):
            result = areaWeightedCentroid(outerRings: rings.first.map { [$0] } ?? [])
        case .multiPolygon(let polygons):
            result = areaWeightedCentroid(outerRings: polygons.compactMap(\.first))
        }
        guard let result, (-90...90).contains(result.lat), (-180...180).contains(result.lon) else { return nil }
        return result
    }

    private static func mean(of points: [[Double]]) -> (lat: Double, lon: Double)? {
        let valid = points.filter { $0.count >= 2 }
        guard !valid.isEmpty else { return nil }
        let lon = valid.reduce(0) { $0 + $1[0] } / Double(valid.count)
        let lat = valid.reduce(0) { $0 + $1[1] } / Double(valid.count)
        return (lat, lon)
    }

    private static func areaWeightedCentroid(outerRings: [[[Double]]]) -> (lat: Double, lon: Double)? {
        var totalArea = 0.0, cx = 0.0, cy = 0.0
        for ring in outerRings {
            let pts = ring.filter { $0.count >= 2 }
            guard pts.count >= 3 else { continue }
            var area = 0.0, rx = 0.0, ry = 0.0
            for i in 0..<pts.count {
                let (x0, y0) = (pts[i][0], pts[i][1])
                let (x1, y1) = (pts[(i + 1) % pts.count][0], pts[(i + 1) % pts.count][1])
                let cross = x0 * y1 - x1 * y0
                area += cross
                rx += (x0 + x1) * cross
                ry += (y0 + y1) * cross
            }
            area /= 2
            guard abs(area) > 1e-12 else { continue }
            totalArea += area
            cx += rx / 6
            cy += ry / 6
        }
        guard abs(totalArea) > 1e-12 else {
            return mean(of: outerRings.flatMap { $0 })
        }
        return (cy / totalArea, cx / totalArea)
    }
}

/// The subset of GeoJSON geometries produced by PDOK and `osmium export`.
enum GeoJSONGeometry: Decodable, Sendable {
    case point([Double])
    case lineString([[Double]])
    case multiLineString([[[Double]]])
    case polygon([[[Double]]])
    case multiPolygon([[[[Double]]]])

    private enum CodingKeys: String, CodingKey { case type, coordinates }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "Point": self = .point(try container.decode([Double].self, forKey: .coordinates))
        case "LineString": self = .lineString(try container.decode([[Double]].self, forKey: .coordinates))
        case "MultiLineString": self = .multiLineString(try container.decode([[[Double]]].self, forKey: .coordinates))
        case "Polygon": self = .polygon(try container.decode([[[Double]]].self, forKey: .coordinates))
        case "MultiPolygon": self = .multiPolygon(try container.decode([[[[Double]]]].self, forKey: .coordinates))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container,
                                                   debugDescription: "Unsupported geometry type \(other)")
        }
    }
}

private extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}
