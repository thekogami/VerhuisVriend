import Fluent
import SQLKit

// Schema v1.
//
// The early prototype accumulated ad-hoc migrations (a password column created and then
// dropped, JSON encoded as strings, no foreign-key cascades or indexes). They were squashed
// into this clean baseline. Migration names are prefixed with `v1.` so an old development
// database fails loudly instead of silently diverging; reset it with `docker compose down -v`.

struct CreateUser: AsyncMigration {
    var name: String { "v1.CreateUser" }

    func prepare(on database: any Database) async throws {
        try await database.schema(User.schema)
            .id()
            .field("name", .string, .required)
            .field("email", .string, .required)
            .field("password_hash", .string, .required)
            .field("role", .string, .required)
            .field("is_active", .bool, .required)
            .field("phone", .string)
            .field("preferred_locale", .string)
            .field("last_login_at", .datetime)
            .field("terms_version", .string)
            .field("terms_accepted_at", .datetime)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "email")
            .create()

        try await database.sql()?.check(table: User.schema, name: "chk_users_role", "role IN ('user', 'admin')")
    }

    func revert(on database: any Database) async throws {
        try await database.schema(User.schema).delete()
    }
}

struct CreateUserToken: AsyncMigration {
    var name: String { "v1.CreateUserToken" }

    func prepare(on database: any Database) async throws {
        try await database.schema(UserToken.schema)
            .id()
            .field("token_hash", .string, .required)
            .field("user_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("expires_at", .datetime, .required)
            .field("user_agent", .string)
            .field("created_at", .datetime)
            .unique(on: "token_hash")
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(UserToken.schema).delete()
    }
}

struct CreateNeighborhood: AsyncMigration {
    var name: String { "v1.CreateNeighborhood" }

    func prepare(on database: any Database) async throws {
        try await database.schema(Neighborhood.schema)
            .id()
            .field("code", .string, .required)
            .field("name", .string, .required)
            .field("municipality", .string, .required)
            .field("municipality_code", .string, .required)
            .field("description", .string)
            .field("latitude", .double, .required)
            .field("longitude", .double, .required)
            .field("population", .int)
            .field("population_density", .int)
            .field("average_home_value", .int)
            .field("rental_homes_pct", .int)
            .field("owner_occupied_pct", .int)
            .field("single_person_households_pct", .int)
            .field("age_15_24_pct", .int)
            .field("age_25_44_pct", .int)
            .field("train_station_km", .double)
            .field("supermarket_km", .double)
            .field("general_practitioner_km", .double)
            .field("primary_school_km", .double)
            .field("daycare_km", .double)
            .field("data_year", .int, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "code")
            .create()

        if let sql = database.sql() {
            try await sql.check(table: Neighborhood.schema, name: "chk_neighborhoods_coordinates",
                                "latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180")
            try await sql.check(table: Neighborhood.schema, name: "chk_neighborhoods_percentages",
                                """
                                (rental_homes_pct IS NULL OR rental_homes_pct BETWEEN 0 AND 100) \
                                AND (owner_occupied_pct IS NULL OR owner_occupied_pct BETWEEN 0 AND 100) \
                                AND (single_person_households_pct IS NULL OR single_person_households_pct BETWEEN 0 AND 100) \
                                AND (age_15_24_pct IS NULL OR age_15_24_pct BETWEEN 0 AND 100) \
                                AND (age_25_44_pct IS NULL OR age_25_44_pct BETWEEN 0 AND 100)
                                """)
            try await sql.check(table: Neighborhood.schema, name: "chk_neighborhoods_non_negative",
                                """
                                (population IS NULL OR population >= 0) AND (population_density IS NULL OR population_density >= 0) \
                                AND (average_home_value IS NULL OR average_home_value >= 0) \
                                AND (train_station_km IS NULL OR train_station_km >= 0) AND (supermarket_km IS NULL OR supermarket_km >= 0) \
                                AND (general_practitioner_km IS NULL OR general_practitioner_km >= 0) \
                                AND (primary_school_km IS NULL OR primary_school_km >= 0) AND (daycare_km IS NULL OR daycare_km >= 0)
                                """)
        }
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Neighborhood.schema).delete()
    }
}

struct CreateCompany: AsyncMigration {
    var name: String { "v1.CreateCompany" }

    func prepare(on database: any Database) async throws {
        try await database.schema(Company.schema)
            .id()
            .field("name", .string, .required)
            .field("description", .string)
            .field("email", .string)
            .field("phone", .string)
            .field("website", .string)
            .field("address", .string)
            .field("postcode", .string)
            .field("city", .string)
            .field("latitude", .double)
            .field("longitude", .double)
            .field("kvk_number", .string)
            .field("service_areas", .array(of: .string), .required)
            .field("services_offered", .array(of: .string), .required)
            .field("languages_spoken", .array(of: .string), .required)
            .field("starting_price", .double)
            .field("status", .string, .required)
            .field("source", .string, .required)
            .field("osm_ref", .string)
            .field("owner_id", .uuid, .references(User.schema, "id", onDelete: .setNull))
            .field("verified_at", .datetime)
            .field("submitted_by_id", .uuid, .references(User.schema, "id", onDelete: .setNull))
            .field("average_rating", .double)
            .field("review_count", .int, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            // Postgres treats NULLs as distinct, so only imported rows are constrained.
            .unique(on: "osm_ref")
            .create()

        if let sql = database.sql() {
            try await sql.check(table: Company.schema, name: "chk_companies_rating",
                                "(average_rating IS NULL OR average_rating BETWEEN 1 AND 5) AND review_count >= 0")
            try await sql.check(table: Company.schema, name: "chk_companies_status_source",
                                "status IN ('pending', 'approved', 'rejected') AND source IN ('osm', 'submission', 'admin')")
            try await sql.check(table: Company.schema, name: "chk_companies_kvk",
                                "kvk_number IS NULL OR kvk_number ~ '^[0-9]{8}$'")
        }
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Company.schema).delete()
    }
}

struct CreateCompanyReview: AsyncMigration {
    var name: String { "v1.CreateCompanyReview" }

    func prepare(on database: any Database) async throws {
        try await database.schema(CompanyReview.schema)
            .id()
            .field("company_id", .uuid, .required, .references(Company.schema, "id", onDelete: .cascade))
            .field("user_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("rating", .int, .required)
            .field("comment", .string)
            .field("is_verified_move", .bool, .required)
            .field("is_hidden", .bool, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "company_id", "user_id")
            .create()

        try await database.sql()?.check(table: CompanyReview.schema, name: "chk_company_reviews_rating", "rating BETWEEN 1 AND 5")
    }

    func revert(on database: any Database) async throws {
        try await database.schema(CompanyReview.schema).delete()
    }
}

struct CreateCompanyClaim: AsyncMigration {
    var name: String { "v1.CreateCompanyClaim" }

    func prepare(on database: any Database) async throws {
        try await database.schema(CompanyClaim.schema)
            .id()
            .field("company_id", .uuid, .required, .references(Company.schema, "id", onDelete: .cascade))
            .field("user_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("kvk_number", .string, .required)
            .field("job_title", .string, .required)
            .field("message", .string)
            .field("status", .string, .required)
            .field("reviewed_by_id", .uuid, .references(User.schema, "id", onDelete: .setNull))
            .field("reviewed_at", .datetime)
            .field("created_at", .datetime)
            .unique(on: "company_id", "user_id")
            .create()

        if let sql = database.sql() {
            try await sql.check(table: CompanyClaim.schema, name: "chk_company_claims_status",
                                "status IN ('pending', 'approved', 'rejected')")
            try await sql.check(table: CompanyClaim.schema, name: "chk_company_claims_kvk", "kvk_number ~ '^[0-9]{8}$'")
        }
    }

    func revert(on database: any Database) async throws {
        try await database.schema(CompanyClaim.schema).delete()
    }
}

struct CreateReviewReport: AsyncMigration {
    var name: String { "v1.CreateReviewReport" }

    func prepare(on database: any Database) async throws {
        try await database.schema(ReviewReport.schema)
            .id()
            .field("review_id", .uuid, .required, .references(CompanyReview.schema, "id", onDelete: .cascade))
            .field("reporter_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("reason", .string, .required)
            .field("details", .string)
            .field("status", .string, .required)
            .field("resolved_at", .datetime)
            .field("created_at", .datetime)
            .unique(on: "review_id", "reporter_id")
            .create()

        try await database.sql()?.check(table: ReviewReport.schema, name: "chk_review_reports_status",
                                        "status IN ('open', 'dismissed', 'actioned')")
    }

    func revert(on database: any Database) async throws {
        try await database.schema(ReviewReport.schema).delete()
    }
}

struct CreateMove: AsyncMigration {
    var name: String { "v1.CreateMove" }

    func prepare(on database: any Database) async throws {
        try await database.schema(Move.schema)
            .id()
            .field("user_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("title", .string, .required)
            .field("move_date", .datetime, .required)
            .field("from_location", .string, .required)
            .field("to_location", .string, .required)
            .field("status", .string, .required)
            .field("budget", .double)
            .field("company_id", .uuid, .references(Company.schema, "id", onDelete: .setNull))
            .field("neighborhood_id", .uuid, .references(Neighborhood.schema, "id", onDelete: .setNull))
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()

        try await database.sql()?.check(table: Move.schema, name: "chk_moves_status_budget",
                                        "status IN ('planning', 'in_progress', 'completed', 'cancelled') AND (budget IS NULL OR budget >= 0)")
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Move.schema).delete()
    }
}

struct CreateMoveTask: AsyncMigration {
    var name: String { "v1.CreateMoveTask" }

    func prepare(on database: any Database) async throws {
        try await database.schema(MoveTask.schema)
            .id()
            .field("move_id", .uuid, .required, .references(Move.schema, "id", onDelete: .cascade))
            .field("title", .string, .required)
            .field("description", .string)
            .field("category", .string, .required)
            .field("priority", .string, .required)
            .field("due_date", .datetime)
            .field("is_completed", .bool, .required)
            .field("completed_at", .datetime)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()

        try await database.sql()?.check(table: MoveTask.schema, name: "chk_move_tasks_priority", "priority IN ('low', 'medium', 'high')")
    }

    func revert(on database: any Database) async throws {
        try await database.schema(MoveTask.schema).delete()
    }
}

struct CreateNote: AsyncMigration {
    var name: String { "v1.CreateNote" }

    func prepare(on database: any Database) async throws {
        try await database.schema(Note.schema)
            .id()
            .field("user_id", .uuid, .required, .references(User.schema, "id", onDelete: .cascade))
            .field("move_id", .uuid, .references(Move.schema, "id", onDelete: .cascade))
            .field("title", .string, .required)
            .field("content", .string, .required)
            .field("category", .string, .required)
            .field("is_pinned", .bool, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()
    }

    func revert(on database: any Database) async throws {
        try await database.schema(Note.schema).delete()
    }
}

/// Indexes for the hot query paths (foreign keys are not indexed automatically by Postgres).
struct CreateIndexes: AsyncMigration {
    var name: String { "v1.CreateIndexes" }

    private static let indexes: [(name: String, table: String, columns: [String])] = [
        ("idx_user_tokens_user_id", UserToken.schema, ["user_id"]),
        ("idx_user_tokens_expires_at", UserToken.schema, ["expires_at"]),
        ("idx_neighborhoods_municipality", Neighborhood.schema, ["municipality"]),
        ("idx_neighborhoods_lat_lon", Neighborhood.schema, ["latitude", "longitude"]),
        ("idx_companies_status_name", Company.schema, ["status", "name"]),
        ("idx_companies_owner_id", Company.schema, ["owner_id"]),
        ("idx_company_reviews_company_id", CompanyReview.schema, ["company_id"]),
        ("idx_company_reviews_user_id", CompanyReview.schema, ["user_id"]),
        ("idx_company_claims_status", CompanyClaim.schema, ["status"]),
        ("idx_review_reports_status", ReviewReport.schema, ["status"]),
        ("idx_moves_user_id_move_date", Move.schema, ["user_id", "move_date"]),
        ("idx_move_tasks_move_id", MoveTask.schema, ["move_id"]),
        ("idx_notes_user_id_created_at", Note.schema, ["user_id", "created_at"]),
        ("idx_notes_move_id", Note.schema, ["move_id"]),
    ]

    func prepare(on database: any Database) async throws {
        guard let sql = database.sql() else { return }
        for index in Self.indexes {
            var builder = sql.create(index: index.name).on(index.table)
            for column in index.columns {
                builder = builder.column(column)
            }
            try await builder.run()
        }
    }

    func revert(on database: any Database) async throws {
        guard let sql = database.sql() else { return }
        for index in Self.indexes.reversed() {
            try await sql.drop(index: index.name).run()
        }
    }
}

extension Database {
    /// The SQL view of this database, or `nil` for non-SQL drivers.
    func sql() -> (any SQLDatabase)? {
        self as? any SQLDatabase
    }
}

extension SQLDatabase {
    /// Adds a named CHECK constraint. Identifiers come from code, never from user input.
    func check(table: String, name: String, _ condition: String) async throws {
        try await raw("ALTER TABLE \(ident: table) ADD CONSTRAINT \(ident: name) CHECK (\(unsafeRaw: condition))").run()
    }
}
