import Combine
import Foundation

struct MoodCount: Identifiable, Equatable {
    let mood: String
    let count: Int

    var id: String { mood }
}

struct CalendarMonthSummary: Equatable {
    var recordedDays = 0
    var stampedDays = 0
    var moodCounts: [MoodCount] = []

    var totalMoods: Int {
        moodCounts.reduce(0) { $0 + $1.count }
    }

    var hasAnyMood: Bool {
        totalMoods > 0
    }
}

@MainActor
final class CalendarStore: ObservableObject {
    @Published private(set) var records: [String: CalendarDayRecord]
    @Published private(set) var selectedDate: Date
    @Published private(set) var displayedMonth: Date
    @Published private(set) var favoritePlayIDs: Set<String>

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let storageKey = "dailyBloomCalendarRecordsV1"
    private static let favoriteKey = "dailyBloomCalendarFavoritePlaysV1"

    init(
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        now: Date = Date()
    ) {
        self.defaults = defaults
        self.calendar = calendar

        let today = calendar.startOfDay(for: now)
        let month = calendar.date(
            from: calendar.dateComponents([.year, .month], from: today)
        ) ?? today

        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(
               [String: CalendarDayRecord].self,
               from: data
           ) {
            records = decoded
        } else {
            records = [:]
        }

        favoritePlayIDs = Set(
            defaults.stringArray(forKey: Self.favoriteKey) ?? []
        )

        selectedDate = today
        displayedMonth = month

        if ProcessInfo.processInfo.arguments.contains("--calendar-demo-month") {
            seedDemoMonth(now: now)
        }
    }

    /// 仅用于截图 / 回归：给当月铺一些心情和盖章记录。
    private func seedDemoMonth(now: Date) {
        let start = monthStart(for: now)
        let dayCount = calendar.range(of: .day, in: .month, for: start)?.count
            ?? 28
        let moods = ["😊", "😌", "🥲", "😤", "😴", "🤯"]

        var seeded = records
        for (index, day) in [2, 4, 6, 8, 10, 12, 14, 16, 18]
            .filter({ $0 <= dayCount })
            .enumerated() {
            guard let date = calendar.date(
                byAdding: .day,
                value: day - 1,
                to: start
            ) else { continue }

            let key = CalendarDayKey.key(for: date, calendar: calendar)
            var record = seeded[key] ?? .empty
            record.mood = moods[index % moods.count]
            record.isDone = index % 2 == 0
            if index % 3 == 0 {
                record.note = "今天也有一点小开心"
            }
            record.updatedAt = now
            seeded[key] = record
        }

        let todayKey = CalendarDayKey.key(for: now, calendar: calendar)
        var todayRecord = seeded[todayKey] ?? .empty
        todayRecord.mood = todayRecord.mood ?? "😊"
        todayRecord.isDone = true
        todayRecord.updatedAt = now
        seeded[todayKey] = todayRecord

        records = seeded
        persist()
    }

    var today: Date {
        calendar.startOfDay(for: Date())
    }

    var isViewingCurrentMonth: Bool {
        calendar.isDate(displayedMonth, equalTo: today, toGranularity: .month)
    }

    var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter.string(from: displayedMonth)
    }

    var selectedPlay: CalendarPlay {
        play(for: selectedDate)
    }

    var favoritePlays: [CalendarPlay] {
        CalendarPlaybook.plays.filter { favoritePlayIDs.contains($0.id) }
    }

    func play(for date: Date) -> CalendarPlay {
        if let playID = record(for: date).playID,
           let play = CalendarPlaybook.play(id: playID) {
            return play
        }
        return CalendarPlaybook.play(for: date)
    }

    func setPlayID(_ playID: String, for date: Date) {
        update(for: date) { record in
            record.playID = playID
        }
    }

    func isFavorite(_ play: CalendarPlay) -> Bool {
        favoritePlayIDs.contains(play.id)
    }

    func toggleFavorite(_ play: CalendarPlay) {
        if favoritePlayIDs.contains(play.id) {
            favoritePlayIDs.remove(play.id)
        } else {
            favoritePlayIDs.insert(play.id)
        }
        defaults.set(
            Array(favoritePlayIDs).sorted(),
            forKey: Self.favoriteKey
        )
    }

    var daysInDisplayedMonth: [Date] {
        guard let range = calendar.range(
            of: .day,
            in: .month,
            for: displayedMonth
        ) else { return [] }
        return range.compactMap { offset in
            calendar.date(byAdding: .day, value: offset - 1, to: displayedMonth)
        }
    }

    var monthSummary: CalendarMonthSummary {
        var summary = CalendarMonthSummary()
        var counts: [String: Int] = [:]

        for day in daysInDisplayedMonth {
            let record = record(for: day)
            if record.hasContent {
                summary.recordedDays += 1
            }
            if record.isDone {
                summary.stampedDays += 1
            }
            if let mood = record.mood, !mood.isEmpty {
                counts[mood, default: 0] += 1
            }
        }

        summary.moodCounts = Self.moodOrder.compactMap { mood in
            guard let count = counts[mood], count > 0 else { return nil }
            return MoodCount(mood: mood, count: count)
        }
        return summary
    }

    /// 有任意记录就算连续；今天还没记时，从昨天开始算，
    /// 和首页/运动的温和连续逻辑保持一致。
    var currentStreak: Int {
        var cursor = calendar.startOfDay(for: Date())

        func qualifies(_ date: Date) -> Bool {
            record(for: date).hasContent
        }

        if !qualifies(cursor) {
            guard let yesterday = calendar.date(
                byAdding: .day,
                value: -1,
                to: cursor
            ) else { return 0 }
            cursor = yesterday
        }

        var streak = 0
        while streak < 3650, qualifies(cursor) {
            streak += 1
            guard let previous = calendar.date(
                byAdding: .day,
                value: -1,
                to: cursor
            ) else { break }
            cursor = previous
        }
        return streak
    }

    private static let moodOrder = ["😊", "😌", "🥲", "😤", "😴", "🤯"]

    func record(for date: Date) -> CalendarDayRecord {
        records[CalendarDayKey.key(for: date, calendar: calendar)] ?? .empty
    }

    func hasRecord(for date: Date) -> Bool {
        record(for: date).hasContent
    }

    func select(_ date: Date) {
        let day = calendar.startOfDay(for: date)
        selectedDate = day
        if !calendar.isDate(day, equalTo: displayedMonth, toGranularity: .month) {
            displayedMonth = monthStart(for: day)
        }
    }

    func moveMonth(by value: Int) {
        guard let target = calendar.date(
            byAdding: .month,
            value: value,
            to: displayedMonth
        ) else { return }
        displayedMonth = monthStart(for: target)

        if calendar.isDate(target, equalTo: today, toGranularity: .month) {
            selectedDate = today
        } else {
            selectedDate = displayedMonth
        }
    }

    func goToToday() {
        selectedDate = today
        displayedMonth = monthStart(for: today)
    }

    func update(
        for date: Date,
        _ change: (inout CalendarDayRecord) -> Void
    ) {
        let key = CalendarDayKey.key(for: date, calendar: calendar)
        var record = records[key] ?? .empty
        change(&record)
        record.updatedAt = Date()

        if record.hasContent {
            records[key] = record
        } else {
            records.removeValue(forKey: key)
        }
        persist()
    }

    func toggleMood(_ mood: String, for date: Date) {
        update(for: date) { record in
            record.mood = record.mood == mood ? nil : mood
        }
    }

    func setMood(_ mood: String?, for date: Date) {
        update(for: date) { record in
            record.mood = mood
        }
    }

    func toggleDone(for date: Date) {
        update(for: date) { record in
            record.isDone.toggle()
        }
    }

    func setDone(_ isDone: Bool, for date: Date) {
        update(for: date) { record in
            record.isDone = isDone
        }
    }

    func setNote(_ note: String, for date: Date) {
        let clipped = String(note.prefix(80))
        update(for: date) { record in
            record.note = clipped
        }
    }

    func setDoodle(_ strokes: [DoodleStroke], for date: Date) {
        update(for: date) { record in
            record.doodle = strokes
        }
    }

    func monthStart(for date: Date) -> Date {
        calendar.date(
            from: calendar.dateComponents([.year, .month], from: date)
        ) ?? date
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
