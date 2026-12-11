import Foundation

struct WorkoutRecord: Codable, Identifiable, Equatable {
    let day: String
    var planID: String
    var title: String
    var minutes: Int

    var id: String { day }
}

struct WorkoutDayStatus: Identifiable {
    let day: String
    let date: Date
    let record: WorkoutRecord?

    var id: String { day }
    var isToday: Bool { Calendar.current.isDateInToday(date) }
}

struct WorkoutHistoryPayload: Decodable {
    let items: [WorkoutHistoryItem]
}

struct WorkoutHistoryItem: Decodable {
    let day: String
    let planID: String
    let title: String
    let minutes: Int
}

extension WorkoutRecord {
    init(item: WorkoutHistoryItem) {
        self.init(
            day: item.day,
            planID: item.planID,
            title: item.title,
            minutes: item.minutes
        )
    }
}
