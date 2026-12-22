import Foundation

/// A reusable template of what has to happen around a move in the Netherlands.
///
/// Each item is scheduled relative to the move date (`daysFromMove` < 0 means before the move).
/// Pure value logic, no I/O, so it is trivially unit-testable.
enum MoveChecklist {
    struct Item: Sendable, Equatable {
        let title: String
        let details: String
        let category: MoveTask.Category
        let priority: MoveTask.Priority
        let daysFromMove: Int
    }

    static let template: [Item] = [
        Item(title: "Give notice on your current rental contract",
             details: "Most Dutch rental contracts require one calendar month of notice. Send it in writing and keep the confirmation.",
             category: .housing, priority: .high, daysFromMove: -45),
        Item(title: "Compare and book a moving company",
             details: "Request at least two quotes. Student moves are cheaper on weekdays.",
             category: .transport, priority: .high, daysFromMove: -30),
        Item(title: "Make an appointment to register at your new municipality (gemeente)",
             details: "You must register your new address in the BRP within 5 days of moving. Appointments can fill up weeks in advance.",
             category: .administration, priority: .high, daysFromMove: -21),
        Item(title: "Arrange energy, water and internet for the new address",
             details: "Transfer or start contracts so everything works on day one. Internet installation can take two weeks.",
             category: .utilities, priority: .medium, daysFromMove: -21),
        Item(title: "Collect boxes and packing materials",
             details: "Check local marketplaces for free boxes before buying new ones.",
             category: .packing, priority: .low, daysFromMove: -14),
        Item(title: "Set up mail forwarding",
             details: "A forwarding service catches letters sent to your old address while you update your contacts.",
             category: .administration, priority: .medium, daysFromMove: -10),
        Item(title: "Schedule the inspection (oplevering) of your current home",
             details: "Agree on a date with your landlord so you can get your deposit (borg) back.",
             category: .housing, priority: .medium, daysFromMove: -7),
        Item(title: "Pack non-essentials",
             details: "Label each box with its destination room.",
             category: .packing, priority: .medium, daysFromMove: -7),
        Item(title: "Read the meters at your old address",
             details: "Take dated photos of the gas, electricity and water meters.",
             category: .utilities, priority: .medium, daysFromMove: 0),
        Item(title: "Register your new address at the municipality",
             details: "Required by law within 5 days of moving. Your BSN record and tax office details update automatically.",
             category: .administration, priority: .high, daysFromMove: 3),
        Item(title: "Update your address with your health insurer, bank and DUO",
             details: "Also update your address for benefits (toeslagen) if you receive any.",
             category: .finance, priority: .medium, daysFromMove: 5),
        Item(title: "Request your deposit back",
             details: "Follow up with your former landlord if the deposit has not been returned within the agreed period.",
             category: .finance, priority: .low, daysFromMove: 14),
    ]

    /// Instantiates the template for a concrete move. Due dates that would fall in the past
    /// are clamped to today so the plan stays actionable for last-minute moves.
    static func tasks(for moveID: UUID, moveDate: Date, today: Date = Date(), calendar: Calendar = .utc) -> [MoveTask] {
        let startOfToday = calendar.startOfDay(for: today)
        return template.map { item in
            let scheduled = calendar.date(byAdding: .day, value: item.daysFromMove, to: moveDate) ?? moveDate
            let dueDate = max(scheduled, startOfToday)
            return MoveTask(
                moveID: moveID,
                title: item.title,
                details: item.details,
                category: item.category,
                priority: item.priority,
                dueDate: dueDate
            )
        }
    }
}

extension Calendar {
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
}
