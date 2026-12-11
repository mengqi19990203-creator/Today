import CoreGraphics
import Foundation

struct CalendarDayRecord: Codable, Equatable {
    var mood: String?
    var note: String
    var isDone: Bool
    var doodle: [DoodleStroke]
    /// 当天换过的玩法；为空时按日期哈希取默认玩法。
    var playID: String?
    var updatedAt: Date

    init(
        mood: String? = nil,
        note: String = "",
        isDone: Bool = false,
        doodle: [DoodleStroke] = [],
        playID: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.mood = mood
        self.note = note
        self.isDone = isDone
        self.doodle = doodle
        self.playID = playID
        self.updatedAt = updatedAt
    }

    static let empty = CalendarDayRecord(updatedAt: .distantPast)

    var trimmedNote: String {
        note.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasContent: Bool {
        mood != nil
            || isDone
            || !trimmedNote.isEmpty
            || !doodle.isEmpty
            || playID != nil
    }
}

struct DoodleStroke: Codable, Equatable, Identifiable {
    var id: UUID
    var colorIndex: Int
    var points: [DoodlePoint]

    init(id: UUID = UUID(), colorIndex: Int, points: [DoodlePoint]) {
        self.id = id
        self.colorIndex = colorIndex
        self.points = points
    }
}

struct DoodlePoint: Codable, Equatable {
    var x: Double
    var y: Double

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    static func normalized(_ point: CGPoint, in size: CGSize) -> DoodlePoint {
        guard size.width > 0, size.height > 0 else {
            return DoodlePoint(x: 0, y: 0)
        }
        let x = min(max(point.x / size.width, 0), 1)
        let y = min(max(point.y / size.height, 0), 1)
        return DoodlePoint(x: Double(x), y: Double(y))
    }
}

enum CalendarDayKey {
    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            parts.year ?? 0,
            parts.month ?? 0,
            parts.day ?? 0
        )
    }
}
