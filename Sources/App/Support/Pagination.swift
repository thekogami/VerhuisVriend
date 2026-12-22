import Fluent
import Vapor

struct PageMetadataResponse: Content {
    let page: Int
    let per: Int
    let total: Int
    let pageCount: Int
}

struct PageResponse<Item: Content>: Content {
    let items: [Item]
    let metadata: PageMetadataResponse
}

extension Request {
    /// `?page=&per=` with sane bounds (page ≥ 1, 1 ≤ per ≤ `maxPer`).
    func pageRequest(defaultPer: Int = 20, maxPer: Int = 100) -> PageRequest {
        let page = max(query[Int.self, at: "page"] ?? 1, 1)
        let per = min(max(query[Int.self, at: "per"] ?? defaultPer, 1), maxPer)
        return PageRequest(page: page, per: per)
    }
}

extension QueryBuilder {
    func paginated<Item: Content>(_ request: PageRequest, map transform: (Model) throws -> Item) async throws -> PageResponse<Item> {
        let page = try await paginate(request)
        let total = page.metadata.total
        return PageResponse(
            items: try page.items.map(transform),
            metadata: PageMetadataResponse(
                page: request.page,
                per: request.per,
                total: total,
                pageCount: total == 0 ? 0 : Int((Double(total) / Double(request.per)).rounded(.up))
            )
        )
    }
}
