import Foundation

struct CalendarFestival: Equatable {
    let name: String
    let shortName: String

    init(_ name: String) {
        self.name = name
        if name.count > 2, name.hasSuffix("节") {
            shortName = String(name.dropLast())
        } else {
            shortName = name
        }
    }
}

struct CalendarHolidayInfo: Equatable {
    var festivals: [CalendarFestival] = []
    var holidayName: String?
    var holidayShortName: String?
    var isDayOff = false
    var isMakeupWorkday = false

    static let none = CalendarHolidayInfo()

    var shortLabel: String? {
        if let festival = festivals.first {
            return festival.shortName
        }
        return holidayShortName
    }

    var badge: String? {
        if isDayOff { return "休" }
        if isMakeupWorkday { return "班" }
        return nil
    }

    var summary: String? {
        if isMakeupWorkday {
            if let holidayName {
                return "\(holidayName)调休上班"
            }
            return "调休上班"
        }

        if isDayOff, let holidayName {
            let extra = festivals.filter { !holidayName.contains($0.name) }
            if extra.isEmpty {
                return "\(holidayName)假期"
            }
            return "\(extra.map(\.name).joined(separator: "、")) · \(holidayName)假期"
        }

        if !festivals.isEmpty {
            return festivals.map(\.name).joined(separator: "、")
        }
        return nil
    }

    var icon: String {
        if isMakeupWorkday { return "briefcase.fill" }
        if isDayOff { return "flag.fill" }
        if !festivals.isEmpty { return "sparkles" }
        return "calendar"
    }
}

enum CalendarHolidayBook {
    static func info(
        for date: Date,
        calendar: Calendar = .current
    ) -> CalendarHolidayInfo {
        let day = dayNumber(for: date, calendar: calendar)
        let offPeriod = periods.first { day >= $0.start && day <= $0.end }
        let workdayPeriod = periods.first { $0.workdays.contains(day) }
        let dayFestivals = festivals(for: date, calendar: calendar)

        guard offPeriod != nil || workdayPeriod != nil || !dayFestivals.isEmpty else {
            return .none
        }

        return CalendarHolidayInfo(
            festivals: dayFestivals,
            holidayName: offPeriod?.name ?? workdayPeriod?.name,
            holidayShortName: offPeriod?.shortName ?? workdayPeriod?.shortName,
            isDayOff: offPeriod != nil,
            isMakeupWorkday: workdayPeriod != nil
        )
    }

    static func festivals(
        for date: Date,
        calendar: Calendar = .current
    ) -> [CalendarFestival] {
        let day = calendar.startOfDay(for: date)
        let parts = calendar.dateComponents(
            [.year, .month, .day],
            from: day
        )
        guard let year = parts.year, let month = parts.month, let dayOfMonth = parts.day else {
            return []
        }

        var names: [String] = []

        if let fixed = fixedFestivals[month * 100 + dayOfMonth] {
            names.append(fixed)
        }

        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = calendar.timeZone
        let lunarParts = lunar.dateComponents(
            [.month, .day],
            from: day
        )
        if lunarParts.isLeapMonth != true,
           let lunarMonth = lunarParts.month,
           let lunarDay = lunarParts.day,
           let name = lunarFestivals[lunarMonth * 100 + lunarDay] {
            names.append(name)
        }

        // 除夕是农历年的最后一天，也就是正月初一的前一天。
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) {
            let nextLunar = lunar.dateComponents(
                [.month, .day],
                from: tomorrow
            )
            if nextLunar.isLeapMonth != true,
               nextLunar.month == 1,
               nextLunar.day == 1 {
                names.append("除夕")
            }
        }

        if month == 4, dayOfMonth == qingmingDay(for: year) {
            names.append("清明节")
        }

        if month == 5,
           let motherDay = nthWeekday(
               year: year,
               month: 5,
               weekday: 1,
               nth: 2,
               calendar: calendar
           ),
           dayOfMonth == motherDay {
            names.append("母亲节")
        }

        if month == 6,
           let fatherDay = nthWeekday(
               year: year,
               month: 6,
               weekday: 1,
               nth: 3,
               calendar: calendar
           ),
           dayOfMonth == fatherDay {
            names.append("父亲节")
        }

        if month == 11,
           let thanksgiving = nthWeekday(
               year: year,
               month: 11,
               weekday: 5,
               nth: 4,
               calendar: calendar
           ),
           dayOfMonth == thanksgiving {
            names.append("感恩节")
        }

        var seen = Set<String>()
        return names
            .filter { seen.insert($0).inserted }
            .map { CalendarFestival($0) }
    }

    private static func dayNumber(for date: Date, calendar: Calendar) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000
            + (parts.month ?? 0) * 100
            + (parts.day ?? 0)
    }

    private static func nthWeekday(
        year: Int,
        month: Int,
        weekday: Int,
        nth: Int,
        calendar: Calendar
    ) -> Int? {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = 1
        guard let first = calendar.date(from: components),
              let range = calendar.range(of: .day, in: .month, for: first) else {
            return nil
        }

        let firstWeekday = calendar.component(.weekday, from: first)
        let day = 1 + (weekday - firstWeekday + 7) % 7 + (nth - 1) * 7
        return range.contains(day) ? day : nil
    }

    private static func qingmingDay(for year: Int) -> Int {
        guard year >= 2000, year <= 2099 else { return 5 }
        let shortYear = Double(year % 100)
        return Int(shortYear * 0.2422 + 4.81) - Int(shortYear / 4)
    }

    private static let fixedFestivals: [Int: String] = [
        101: "元旦",
        214: "情人节",
        308: "妇女节",
        312: "植树节",
        401: "愚人节",
        501: "劳动节",
        504: "青年节",
        601: "儿童节",
        701: "建党节",
        801: "建军节",
        910: "教师节",
        1001: "国庆节",
        1111: "光棍节",
        1224: "平安夜",
        1225: "圣诞节"
    ]

    private static let lunarFestivals: [Int: String] = [
        101: "春节",
        115: "元宵节",
        505: "端午节",
        707: "七夕",
        815: "中秋节",
        909: "重阳节",
        1208: "腊八节"
    ]

    // 国务院办公厅公布的 2025–2027 年放假调休安排。
    // 2028 年及以后尚未公布，只显示节日，不标“休 / 班”。
    private static let periods: [HolidayPeriod] = [
        // 2025
        HolidayPeriod(name: "元旦", shortName: "元旦", start: 20250101, end: 20250101, workdays: []),
        HolidayPeriod(name: "春节", shortName: "春节", start: 20250128, end: 20250204, workdays: [20250126, 20250208]),
        HolidayPeriod(name: "清明节", shortName: "清明", start: 20250404, end: 20250406, workdays: []),
        HolidayPeriod(name: "劳动节", shortName: "劳动", start: 20250501, end: 20250505, workdays: [20250427]),
        HolidayPeriod(name: "端午节", shortName: "端午", start: 20250531, end: 20250602, workdays: []),
        HolidayPeriod(name: "国庆节·中秋节", shortName: "国庆", start: 20251001, end: 20251008, workdays: [20250928, 20251011]),

        // 2026
        HolidayPeriod(name: "元旦", shortName: "元旦", start: 20260101, end: 20260103, workdays: [20260104]),
        HolidayPeriod(name: "春节", shortName: "春节", start: 20260215, end: 20260223, workdays: [20260214, 20260228]),
        HolidayPeriod(name: "清明节", shortName: "清明", start: 20260404, end: 20260406, workdays: []),
        HolidayPeriod(name: "劳动节", shortName: "劳动", start: 20260501, end: 20260505, workdays: [20260509]),
        HolidayPeriod(name: "端午节", shortName: "端午", start: 20260619, end: 20260621, workdays: []),
        HolidayPeriod(name: "中秋节", shortName: "中秋", start: 20260925, end: 20260927, workdays: []),
        HolidayPeriod(name: "国庆节", shortName: "国庆", start: 20261001, end: 20261007, workdays: [20260920, 20261010]),

        // 2027
        HolidayPeriod(name: "元旦", shortName: "元旦", start: 20270101, end: 20270103, workdays: []),
        HolidayPeriod(name: "春节", shortName: "春节", start: 20270205, end: 20270213, workdays: [20270131, 20270214]),
        HolidayPeriod(name: "清明节", shortName: "清明", start: 20270403, end: 20270405, workdays: []),
        HolidayPeriod(name: "劳动节", shortName: "劳动", start: 20270501, end: 20270505, workdays: [20270508]),
        HolidayPeriod(name: "端午节", shortName: "端午", start: 20270609, end: 20270609, workdays: []),
        HolidayPeriod(name: "中秋节", shortName: "中秋", start: 20270915, end: 20270915, workdays: []),
        HolidayPeriod(name: "国庆节", shortName: "国庆", start: 20271001, end: 20271007, workdays: [20270926, 20271009])
    ]
}

private struct HolidayPeriod {
    let name: String
    let shortName: String
    let start: Int
    let end: Int
    let workdays: [Int]
}
