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
}

private extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}
