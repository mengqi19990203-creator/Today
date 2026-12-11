import SwiftUI
import UIKit

struct WorkoutHistorySheet: View {
    let records: [WorkoutRecord]

    @Environment(\.dismiss) private var dismiss
    @State private var displayedMonth = WorkoutHistorySheet.monthStart(for: Date())
    @State private var selectedDay = WorkoutHistorySheet.dayString(for: Date())

    private let calendar = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    private let dayColumns = Array(
        repeating: GridItem(.flexible(), spacing: 4),
        count: 7
    )

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    overviewCard
                    trendCard
                    monthCalendarCard
                    historyList
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - 头部

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("训练记录")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Text("每一次动一动，都算数")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.secondaryInk)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.92))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(AppTheme.stroke, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭训练记录")
        }
    }

    // MARK: - 概览

    private var overviewCard: some View {
        HStack(spacing: 10) {
            overviewStat(
                value: "\(monthlyDayCount)",
                unit: "天",
                label: "本月运动",
                icon: "figure.walk.motion",
                tint: AppTheme.sageDeep,
                background: AppTheme.sageSoft
            )
            overviewStat(
                value: "\(monthlyMinutes)",
                unit: "分钟",
                label: "本月时长",
                icon: "clock.fill",
                tint: AppTheme.coralDeep,
                background: AppTheme.peachSoft
            )
            overviewStat(
                value: "\(currentStreak)",
                unit: "天",
                label: "连续运动",
                icon: "flame.fill",
                tint: Color(hex: 0xC98A2E),
                background: AppTheme.butterSoft
            )
        }
        .softCard(padding: 12, radius: 20)
    }

    private func overviewStat(
        value: String,
        unit: String,
        label: String,
        icon: String,
        tint: Color,
        background: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Circle().fill(background)
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(width: 26, height: 26)

            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .contentTransition(.numericText())
                Text(unit)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 11)
        .background(AppTheme.background.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    // MARK: - 八周趋势

    private var trendCard: some View {
        let buckets = weekBuckets
        let maxMinutes = max(1, buckets.map(\.minutes).max() ?? 0)

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("最近八周")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("本周用珊瑚色标出来")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
                Spacer(minLength: 0)
                if buckets.allSatisfy({ $0.minutes == 0 }) {
                    PillLabel(
                        text: "还没开始",
                        icon: "sparkles",
                        tint: AppTheme.secondaryInk,
                        background: AppTheme.background
                    )
                }
            }

            HStack(alignment: .bottom, spacing: 7) {
                ForEach(buckets) { bucket in
                    VStack(spacing: 5) {
                        Text(bucket.minutes > 0 ? "\(bucket.minutes)" : " ")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(
                                bucket.isCurrent
                                    ? AppTheme.coralDeep
                                    : AppTheme.tertiaryInk
                            )
                            .frame(height: 10)

                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(
                                bucket.minutes == 0
                                    ? AppTheme.background
                                    : (bucket.isCurrent
                                        ? AppTheme.coral
                                        : AppTheme.sage.opacity(0.72))
                            )
                            .frame(
                                height: bucket.minutes == 0
                                    ? 4
                                    : max(
                                        8,
                                        62 * CGFloat(bucket.minutes)
                                            / CGFloat(maxMinutes)
                                    )
                            )

                        Text(bucket.label)
                            .font(.system(size: 8, weight: .semibold, design: .rounded))
                            .foregroundStyle(
                                bucket.isCurrent
                                    ? AppTheme.coralDeep
                                    : AppTheme.tertiaryInk
                            )
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        "\(bucket.label) 那一周，\(bucket.minutes) 分钟"
                    )
                }
            }
            .frame(height: 88, alignment: .bottom)
        }
        .softCard(padding: 16, radius: 22)
    }

    // MARK: - 月历

    private var monthCalendarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                monthArrow(symbol: "chevron.left") {
                    moveMonth(by: -1)
                }

                Text(monthTitle)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .frame(minWidth: 76)
                    .contentTransition(.numericText())

                monthArrow(symbol: "chevron.right") {
                    moveMonth(by: 1)
                }

                Spacer(minLength: 0)

                Text("\(monthlyDayCount) 天 · \(monthlyMinutes) 分钟")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            HStack(spacing: 0) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { index, symbol in
                    Text(symbol)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            index >= 5
                                ? AppTheme.coralDeep.opacity(0.65)
                                : AppTheme.tertiaryInk
                        )
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: dayColumns, spacing: 4) {
                ForEach(Array(monthCells.enumerated()), id: \.offset) { _, date in
                    if let date {
                        calendarDayCell(date)
                    } else {
                        Color.clear
                            .frame(height: 38)
                    }
                }
            }

            HStack(spacing: 7) {
                Image(
                    systemName: selectedRecord == nil
                        ? "calendar"
                        : "checkmark.seal.fill"
                )
                .font(.system(size: 10, weight: .bold))

                Text(selectedDayText)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)
            }
            .foregroundStyle(
                selectedRecord == nil
                    ? AppTheme.secondaryInk
                    : AppTheme.sageDeep
            )
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                selectedRecord == nil
                    ? AppTheme.background.opacity(0.7)
                    : AppTheme.sageSoft
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .softCard(padding: 16, radius: 22)
    }

    private func calendarDayCell(_ date: Date) -> some View {
        let key = Self.dayString(for: date)
        let record = records.first { $0.day == key }
        let isToday = calendar.isDateInToday(date)
        let isSelected = key == selectedDay
        let day = calendar.component(.day, from: date)

        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                selectedDay = key
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(record == nil ? Color.clear : AppTheme.sage)

                if record != nil {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .black))
                        .foregroundStyle(.white)
                } else {
                    Text("\(day)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(
                            isToday ? AppTheme.coralDeep : AppTheme.secondaryInk
                        )
                }
            }
            .frame(height: 38)
            .overlay {
                if isToday || isSelected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            isToday ? AppTheme.coral : AppTheme.coral.opacity(0.45),
                            lineWidth: isToday ? 1.5 : 1
                        )
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: date, record: record))
    }

    // MARK: - 记录列表

    @ViewBuilder
    private var historyList: some View {
        if sortedRecords.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "figure.walk")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(AppTheme.tertiaryInk)
                Text("还没有训练记录")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.secondaryInk)
                Text("今天动 5 分钟，这里就会留下第一行。")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .softCard(padding: 16, radius: 22)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                Text("全部记录")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                ForEach(historyGroups) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(group.title)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.secondaryInk)
                            Spacer(minLength: 4)
                            Text("\(group.records.count) 天 · \(group.minutes) 分钟")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(AppTheme.tertiaryInk)
                        }

                        VStack(spacing: 0) {
                            ForEach(Array(group.records.enumerated()), id: \.element.id) { index, record in
                                historyRow(record)

                                if index < group.records.count - 1 {
                                    Divider()
                                        .overlay(AppTheme.stroke)
                                        .padding(.leading, 46)
                                }
                            }
                        }
                        .softCard(padding: 8, radius: 18)
                    }
                }
            }
        }
    }

    private func historyRow(_ record: WorkoutRecord) -> some View {
        let date = Self.date(from: record.day)

        return HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(AppTheme.sageSoft)
                Text(date.map { "\(calendar.component(.day, from: $0))" } ?? "·")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.sageDeep)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(record.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(date.map { Self.weekdayText(for: $0) } ?? record.day)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 4)

            HStack(spacing: 3) {
                Text("\(record.minutes)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Text("分钟")
                    .font(.system(size: 8, weight: .semibold))
            }
            .foregroundStyle(AppTheme.coralDeep)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(AppTheme.peachSoft)
            .clipShape(Capsule())
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 6)
    }

    // MARK: - 数据

    private var sortedRecords: [WorkoutRecord] {
        records.sorted { $0.day > $1.day }
    }

    private var monthKey: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.dateFormat = "yyyy-MM"
        return formatter.string(from: displayedMonth)
    }

    private var monthlyRecords: [WorkoutRecord] {
        records.filter { $0.day.hasPrefix(monthKey) }
    }

    private var monthlyDayCount: Int {
        monthlyRecords.count
    }

    private var monthlyMinutes: Int {
        monthlyRecords.reduce(0) { $0 + $1.minutes }
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter.string(from: displayedMonth)
    }

    private var currentStreak: Int {
        var cursor = calendar.startOfDay(for: Date())
        let days = Set(records.map(\.day))

        func qualifies(_ date: Date) -> Bool {
            days.contains(Self.dayString(for: date))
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

    private var selectedRecord: WorkoutRecord? {
        records.first { $0.day == selectedDay }
    }

    private var selectedDayText: String {
        guard let date = Self.date(from: selectedDay) else { return selectedDay }
        let dayText = Self.monthDayText(for: date)
        guard let record = selectedRecord else {
            return "\(dayText) · 这天没有记录"
        }
        return "\(dayText) · \(record.title) · \(record.minutes) 分钟"
    }

    private var monthCells: [Date?] {
        guard
            let dayCount = calendar.range(
                of: .day,
                in: .month,
                for: displayedMonth
            )?.count,
            let weekday = calendar.dateComponents(
                [.weekday],
                from: displayedMonth
            ).weekday
        else {
            return []
        }

        let leading = (weekday + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<dayCount {
            cells.append(
                calendar.date(byAdding: .day, value: offset, to: displayedMonth)
            )
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    private var weekBuckets: [WeekBucket] {
        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today)
        let mondayOffset = -((weekday + 5) % 7)
        guard let thisMonday = calendar.date(
            byAdding: .day,
            value: mondayOffset,
            to: today
        ) else { return [] }

        let lookup = Dictionary(
            records.map { ($0.day, $0.minutes) },
            uniquingKeysWith: +
        )
        let labelFormatter = DateFormatter()
        labelFormatter.locale = Locale(identifier: "zh_CN")
        labelFormatter.dateFormat = "M/d"

        return (0..<8).reversed().compactMap { weekOffset in
            guard let start = calendar.date(
                byAdding: .day,
                value: -7 * weekOffset,
                to: thisMonday
            ) else { return nil }

            let minutes = (0..<7).reduce(0) { total, dayOffset in
                guard let date = calendar.date(
                    byAdding: .day,
                    value: dayOffset,
                    to: start
                ) else { return total }
                return total + (lookup[Self.dayString(for: date)] ?? 0)
            }

            return WeekBucket(
                start: start,
                minutes: minutes,
                isCurrent: weekOffset == 0,
                label: labelFormatter.string(from: start)
            )
        }
    }

    private var historyGroups: [HistoryGroup] {
        let grouped = Dictionary(grouping: sortedRecords) {
            String($0.day.prefix(7))
        }

        return grouped.keys.sorted(by: >).compactMap { key in
            guard let list = grouped[key], !list.isEmpty else { return nil }
            return HistoryGroup(
                key: key,
                title: Self.monthTitle(for: key),
                records: list.sorted { $0.day > $1.day }
            )
        }
    }

    // MARK: - 工具

    private func monthArrow(symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                action()
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(AppTheme.coralDeep)
                .frame(width: 26, height: 26)
                .background(AppTheme.peachSoft)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symbol == "chevron.left" ? "上个月" : "下个月")
    }

    private func moveMonth(by value: Int) {
        guard let target = calendar.date(
            byAdding: .month,
            value: value,
            to: displayedMonth
        ) else { return }
        let month = Self.monthStart(for: target)
        displayedMonth = month

        // 切换月份时把选中日带到该月，避免详情行还停在原来的日期。
        if calendar.isDate(month, equalTo: Date(), toGranularity: .month) {
            selectedDay = Self.dayString(for: Date())
        } else {
            selectedDay = Self.dayString(for: month)
        }
    }

    private func accessibilityLabel(
        for date: Date,
        record: WorkoutRecord?
    ) -> String {
        let day = Self.monthDayText(for: date)
        guard let record else { return "\(day)，没有记录" }
        return "\(day)，\(record.title)，\(record.minutes) 分钟"
    }

    private static func monthStart(for date: Date) -> Date {
        let calendar = Calendar.current
        return calendar.date(
            from: calendar.dateComponents([.year, .month], from: date)
        ) ?? date
    }

    private static func dayString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func date(from day: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: day)
    }

    private static func monthDayText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    private static func weekdayText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 · EEEE"
        return formatter.string(from: date)
    }

    private static func monthTitle(for key: String) -> String {
        guard let date = date(from: key + "-01") else { return key }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter.string(from: date)
    }
}

private struct WeekBucket: Identifiable {
    let start: Date
    let minutes: Int
    let isCurrent: Bool
    let label: String

    var id: Date { start }
}

private struct HistoryGroup: Identifiable {
    let key: String
    let title: String
    let records: [WorkoutRecord]

    var id: String { key }
    var minutes: Int {
        records.reduce(0) { $0 + $1.minutes }
    }
}
