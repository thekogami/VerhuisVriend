import Fluent

/// Seeds popular student neighbourhoods in the Netherlands.
/// Figures are indicative demo values, not authoritative housing data.
struct SeedNeighborhoods: AsyncMigration {
    var name: String { "v1.SeedNeighborhoods" }

    func prepare(on database: any Database) async throws {
        let neighborhoods: [Neighborhood] = [
            .init(name: "De Pijp", city: "Amsterdam",
                  details: "Vibrant multicultural neighbourhood around the Albert Cuyp market, with a great food scene and quick tram and metro links to the universities.",
                  latitude: 52.3547, longitude: 4.8918, studentRating: 4.5, averageRent: 950, universityDistance: 3.2,
                  transportScore: 5, safetyRating: 4.3,
                  amenities: ["Supermarkets", "Street market", "Restaurants", "Cafés", "Sarphatipark"],
                  tags: ["student-friendly", "vibrant", "multicultural", "trendy"]),
            .init(name: "Oud-West", city: "Amsterdam",
                  details: "Lively, central neighbourhood close to the Vondelpark with excellent cycling and tram connections.",
                  latitude: 52.3676, longitude: 4.8732, studentRating: 4.4, averageRent: 980, universityDistance: 2.5,
                  transportScore: 5, safetyRating: 4.2,
                  amenities: ["Supermarkets", "Cafés", "Vondelpark", "Cinemas", "Food hall"],
                  tags: ["student-friendly", "lively", "central"]),
            .init(name: "Amsterdam Noord", city: "Amsterdam",
                  details: "Creative, up-and-coming area across the IJ with more affordable rents and free ferries to Centraal Station.",
                  latitude: 52.3936, longitude: 4.9091, studentRating: 4.1, averageRent: 820, universityDistance: 4.5,
                  transportScore: 4, safetyRating: 4.4,
                  amenities: ["Supermarkets", "Creative hubs", "Restaurants", "Parks", "Free ferry"],
                  tags: ["affordable", "upcoming", "creative"]),
            .init(name: "Utrecht Centrum", city: "Utrecht",
                  details: "Historic canal-side city centre with excellent student facilities and some of the best bike infrastructure in the world.",
                  latitude: 52.0907, longitude: 5.1214, studentRating: 4.6, averageRent: 780, universityDistance: 1.5,
                  transportScore: 5, safetyRating: 4.6,
                  amenities: ["Supermarkets", "Libraries", "Cafés", "Restaurants", "Bike shops"],
                  tags: ["student-friendly", "historic", "bike-friendly", "vibrant"]),
            .init(name: "Utrecht Science Park", city: "Utrecht",
                  details: "Campus area (De Uithof) with purpose-built student housing right next to Utrecht University and the UMC.",
                  latitude: 52.0858, longitude: 5.1720, studentRating: 4.2, averageRent: 620, universityDistance: 0.5,
                  transportScore: 4, safetyRating: 4.7,
                  amenities: ["Campus facilities", "Supermarket", "Sports centre"],
                  tags: ["campus-life", "quiet", "affordable"]),
            .init(name: "Kralingen", city: "Rotterdam",
                  details: "Green and safe neighbourhood around the Kralingse Plas lake, a short walk from Erasmus University.",
                  latitude: 51.9283, longitude: 4.5308, studentRating: 4.3, averageRent: 700, universityDistance: 1.0,
                  transportScore: 5, safetyRating: 4.4,
                  amenities: ["Parks", "Lake", "Supermarkets", "Cafés", "Sports facilities"],
                  tags: ["student-friendly", "green", "safe"]),
            .init(name: "Rotterdam Centrum", city: "Rotterdam",
                  details: "Modern city centre with striking architecture, a big cultural scene and great nightlife.",
                  latitude: 51.9225, longitude: 4.4792, studentRating: 4.4, averageRent: 760, universityDistance: 3.5,
                  transportScore: 5, safetyRating: 4.0,
                  amenities: ["Shopping", "Restaurants", "Bars", "Museums", "Markthal"],
                  tags: ["vibrant", "modern", "nightlife"]),
            .init(name: "Groningen Centrum", city: "Groningen",
                  details: "One of the youngest city centres in Europe: affordable, compact and almost entirely bike-friendly.",
                  latitude: 53.2194, longitude: 6.5665, studentRating: 4.7, averageRent: 520, universityDistance: 1.0,
                  transportScore: 5, safetyRating: 4.8,
                  amenities: ["Supermarkets", "Cafés", "Bars", "Bike shops", "Libraries"],
                  tags: ["student-friendly", "bike-friendly", "affordable", "young"]),
            .init(name: "Paddepoel", city: "Groningen",
                  details: "Residential area in the north of Groningen, close to the Zernike Campus with plenty of student rooms.",
                  latitude: 53.2356, longitude: 6.5469, studentRating: 4.1, averageRent: 470, universityDistance: 1.5,
                  transportScore: 4, safetyRating: 4.5,
                  amenities: ["Shopping centre", "Supermarkets", "Parks"],
                  tags: ["affordable", "quiet", "campus-nearby"]),
            .init(name: "Leiden Centrum", city: "Leiden",
                  details: "Historic university town with beautiful canals, a cosy atmosphere and quick trains to The Hague and Amsterdam.",
                  latitude: 52.1601, longitude: 4.4970, studentRating: 4.5, averageRent: 720, universityDistance: 1.2,
                  transportScore: 5, safetyRating: 4.7,
                  amenities: ["Supermarkets", "Cafés", "Libraries", "Museums", "Canals"],
                  tags: ["student-friendly", "historic", "cozy"]),
            .init(name: "Delft Centrum", city: "Delft",
                  details: "Charming historic centre of a leading tech university city, with excellent bike infrastructure.",
                  latitude: 52.0116, longitude: 4.3571, studentRating: 4.4, averageRent: 680, universityDistance: 1.5,
                  transportScore: 5, safetyRating: 4.6,
                  amenities: ["Supermarkets", "Cafés", "Tech hubs", "Bike shops"],
                  tags: ["student-friendly", "tech-hub", "historic"]),
            .init(name: "Eindhoven Centrum", city: "Eindhoven",
                  details: "Modern design and technology city with relatively affordable student housing near the TU/e campus.",
                  latitude: 51.4416, longitude: 5.4697, studentRating: 4.3, averageRent: 640, universityDistance: 2.0,
                  transportScore: 5, safetyRating: 4.3,
                  amenities: ["Tech facilities", "Supermarkets", "Cafés", "Design shops"],
                  tags: ["tech-city", "modern", "design"]),
            .init(name: "Maastricht Centrum", city: "Maastricht",
                  details: "International, historic city near the Belgian and German borders with a large international student community.",
                  latitude: 50.8514, longitude: 5.6910, studentRating: 4.5, averageRent: 650, universityDistance: 1.8,
                  transportScore: 4, safetyRating: 4.5,
                  amenities: ["Supermarkets", "International restaurants", "Cafés", "Museums"],
                  tags: ["international", "historic", "border-city"]),
        ]
        try await neighborhoods.create(on: database)
    }

    func revert(on database: any Database) async throws {
        try await Neighborhood.query(on: database).delete()
    }
}

/// Seeds fictional demo moving companies. Names and contact details are made up.
struct SeedCompanies: AsyncMigration {
    var name: String { "v1.SeedCompanies" }

    func prepare(on database: any Database) async throws {
        let companies: [Company] = [
            .init(name: "StudentMove Pro (demo)",
                  details: "Full-service student moves with packing materials included.",
                  email: "info@studentmove.example", phone: "+31 20 000 0001", website: "https://studentmove.example",
                  serviceAreas: ["Amsterdam", "Utrecht", "Rotterdam"],
                  servicesOffered: ["Full-service moving", "Packing", "Storage"],
                  languagesSpoken: ["Dutch", "English", "Spanish"], startingPrice: 149),
            .init(name: "Quick Relocate (demo)",
                  details: "Fast, small-volume moves for rooms and studios.",
                  email: "contact@quickrelocate.example", phone: "+31 50 000 0002",
                  serviceAreas: ["Groningen", "Leiden", "Delft"],
                  servicesOffered: ["Moving", "Furniture assembly"],
                  languagesSpoken: ["Dutch", "English"], startingPrice: 99),
            .init(name: "Campus Movers (demo)",
                  details: "Nationwide coverage, including international relocations into the Netherlands.",
                  email: "hello@campusmovers.example", phone: "+31 30 000 0003",
                  serviceAreas: ["Amsterdam", "Utrecht", "Rotterdam", "Groningen", "Leiden", "Delft", "Eindhoven", "Maastricht"],
                  servicesOffered: ["Student moves", "International relocation", "Storage"],
                  languagesSpoken: ["Dutch", "English", "German", "French"], startingPrice: 179),
            .init(name: "EasyMove NL (demo)",
                  details: "Budget moves with shared transport between cities.",
                  email: "support@easymove.example", phone: "+31 40 000 0004",
                  serviceAreas: ["Amsterdam", "Eindhoven", "Maastricht"],
                  servicesOffered: ["Budget moves", "Shared transport"],
                  languagesSpoken: ["Dutch", "English"], startingPrice: 69),
            .init(name: "Bakfiets Brigade (demo)",
                  details: "Zero-emission cargo-bike moves inside the city centre.",
                  email: "ride@bakfiets.example", phone: "+31 30 000 0005",
                  serviceAreas: ["Utrecht", "Groningen", "Delft"],
                  servicesOffered: ["Cargo-bike moving", "Small deliveries"],
                  languagesSpoken: ["Dutch", "English", "Portuguese"], startingPrice: 49),
        ]
        try await companies.create(on: database)
    }

    func revert(on database: any Database) async throws {
        try await Company.query(on: database).delete()
    }
}
