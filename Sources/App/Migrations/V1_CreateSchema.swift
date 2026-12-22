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
            .field("name", .string, .required)
            .field("city", .string, .required)
            .field("description", .string)
            .field("latitude", .double, .required)
            .field("longitude", .double, .required)
            .field("student_rating", .double)
            .field("average_rent", .double)
            .field("university_distance", .double)
            .field("transport_score", .int)
            .field("safety_rating", .double)
            .field("amenities", .array(of: .string), .required)
            .field("tags", .array(of: .string), .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "name", "city")
            .create()

        if let sql = database.sql() {
            try await sql.check(table: Neighborhood.schema, name: "chk_neighborhoods_coordinates",
                                "latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180")
            try await sql.check(table: Neighborhood.schema, name: "chk_neighborhoods_ratings",
                                "(student_rating IS NULL OR student_rating BETWEEN 0 AND 5) AND (safety_rating IS NULL OR safety_rating BETWEEN 0 AND 5) AND (transport_score IS NULL OR transport_score BETWEEN 0 AND 5)")
            try await sql.check(table: Neighborhood.schema, name: "chk_neighborhoods_non_negative",
                                "(average_rent IS NULL OR average_rent >= 0) AND (university_distance IS NULL OR university_distance >= 0)")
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
            .field("service_areas", .array(of: .string), .required)
            .field("services_offered", .array(of: .string), .required)
            .field("languages_spoken", .array(of: .string), .required)
            .field("starting_price", .double)
            .field("average_rating", .double)
            .field("review_count", .int, .required)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "name")
            .create()

        try await database.sql()?.check(table: Company.schema, name: "chk_companies_rating",
                                        "(average_rating IS NULL OR average_rating BETWEEN 1 AND 5) AND review_count >= 0")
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
        ("idx_neighborhoods_city", Neighborhood.schema, ["city"]),
        ("idx_neighborhoods_student_rating", Neighborhood.schema, ["student_rating"]),
        ("idx_company_reviews_company_id", CompanyReview.schema, ["company_id"]),
        ("idx_company_reviews_user_id", CompanyReview.schema, ["user_id"]),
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
