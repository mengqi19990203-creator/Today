import SwiftUI
import UIKit

struct CalendarCard: View {
    @ObservedObject var store: CalendarStore
    var onOpenDay: (Date) -> Void

    @State private var showPlayLibrary = false

    private let calendar = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]
    private let moods = ["😊", "😌", "🥲", "😤", "😴", "🤯"]

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 3), count: 7)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            monthNavigator
            weekdayHeader
            monthGrid
            monthSummarySection
            Divider()
                .overlay(AppTheme.stroke)
                .padding(.vertical, 1)
            dayFocus
        }
        .softCard(padding: 16, radius: 26)
        .sheet(isPresented: $showPlayLibrary) {
            PlayLibrarySheet(store: store, date: store.selectedDate)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("玩坏日历")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Text("把普通的一天，翻出一点花样")
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 6)

            PillLabel(
                text: "每天一玩",
                icon: "sparkles",
                tint: AppTheme.coralDeep,
                background: AppTheme.peachSoft
            )
        }
    }

    private var monthNavigator: some View {
        HStack(spacing: 8) {
            monthArrow(symbol: "chevron.left") {
                store.moveMonth(by: -1)
            }

            Text(store.monthTitle)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)
                .frame(minWidth: 76)
                .contentTransition(.numericText())

            monthArrow(symbol: "chevron.right") {
                store.moveMonth(by: 1)
            }

            Spacer(minLength: 0)

            if !store.isViewingCurrentMonth {
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        store.goToToday()
                    }
                } label: {
                    Text("回到今天")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func monthArrow(symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                action()
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(AppTheme.coralDeep)
                .frame(width: 27, height: 27)
                .background(AppTheme.peachSoft)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symbol == "chevron.left" ? "上个月" : "下个月")
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(Array(weekdays.enumerated()), id: \.offset) { index, symbol in
                Text(symbol)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        index >= 5
                            ? AppTheme.coralDeep.opacity(0.7)
                            : AppTheme.tertiaryInk
                    )
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var monthGrid: some View {
        LazyVGrid(columns: columns, spacing: 3) {
            ForEach(Array(monthCells.enumerated()), id: \.offset) { _, date in
                if let date {
                    dayCell(date)
                } else {
                    Color.clear
                        .frame(height: 50)
                }
            }
        }
    }

    private var monthCells: [Date?] {
        let monthStart = store.monthStart(for: store.displayedMonth)
        guard
            let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count,
            let weekday = calendar.dateComponents([.weekday], from: monthStart).weekday
        else {
            return []
        }

        let leading = (weekday + 5) % 7
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for offset in 0..<dayCount {
            cells.append(calendar.date(byAdding: .day, value: offset, to: monthStart))
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    private func dayCell(_ date: Date) -> some View {
        let record = store.record(for: date)
        let holiday = CalendarHolidayBook.info(for: date, calendar: calendar)
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: store.selectedDate)
        let weekday = calendar.component(.weekday, from: date)
        let isWeekend = weekday == 1 || weekday == 7
        let dayNumber = calendar.component(.day, from: date)

        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                store.select(date)
            }
        } label: {
            VStack(spacing: 1) {
                Text("\(dayNumber)")
                    .font(.system(
                        size: 14,
                        weight: isToday || isSelected ? .bold : .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(
                        dayNumberColor(
                            isToday: isToday,
                            isSelected: isSelected,
                            isWeekend: isWeekend
                        )
                    )

                if let label = holiday.shortLabel {
                    Text(label)
                        .font(.system(size: 7.5, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            holiday.isMakeupWorkday
                                ? (isToday ? Color.white.opacity(0.9) : AppTheme.secondaryInk)
                                : (isToday ? Color.white.opacity(0.95) : AppTheme.coralDeep)
                        )
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                        .frame(height: 10)
                } else {
                    indicator(for: record, isToday: isToday)
                        .frame(height: 10)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background {
                if isToday {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [AppTheme.coral, AppTheme.coralDeep],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(
                            color: AppTheme.coral.opacity(0.28),
                            radius: 6,
                            x: 0,
                            y: 3
                        )
                } else if isSelected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppTheme.peachSoft)
                } else if holiday.isDayOff {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppTheme.peachSoft.opacity(0.62))
                } else if holiday.isMakeupWorkday {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppTheme.butterSoft.opacity(0.85))
                }
            }
            .overlay {
                if isSelected && !isToday {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(AppTheme.coral.opacity(0.52), lineWidth: 1)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let badge = holiday.badge {
                    Text(badge)
                        .font(.system(size: 6.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: 13, height: 13)
                        .background(
                            Circle().fill(
                                holiday.isDayOff
                                    ? AppTheme.coralDeep
                                    : AppTheme.secondaryInk
                            )
                        )
                        .overlay(
                            Circle().stroke(Color.white.opacity(0.85), lineWidth: 0.8)
                        )
                        .padding(.top, 2)
                        .padding(.trailing, 2)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: date, isToday: isToday))
    }

    private func dayNumberColor(
        isToday: Bool,
        isSelected: Bool,
        isWeekend: Bool
    ) -> Color {
        if isToday { return .white }
        if isSelected { return AppTheme.coralDeep }
        if isWeekend { return AppTheme.coralDeep.opacity(0.7) }
        return AppTheme.ink
    }

    @ViewBuilder
    private func indicator(for record: CalendarDayRecord, isToday: Bool) -> some View {
        if let mood = record.mood {
            Text(mood)
                .font(.system(size: 9))
        } else if record.isDone {
            Image(systemName: "checkmark")
                .font(.system(size: 7, weight: .black))
                .foregroundStyle(isToday ? Color.white : AppTheme.sageDeep)
        } else if !record.trimmedNote.isEmpty || !record.doodle.isEmpty {
            Circle()
                .fill(isToday ? Color.white.opacity(0.9) : AppTheme.coral)
                .frame(width: 4, height: 4)
        } else {
            Color.clear
                .frame(height: 9)
        }
    }

    // MARK: - 这个月

    private var monthSummarySection: some View {
        let summary = store.monthSummary

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text("这个月")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Spacer(minLength: 4)

                if summary.recordedDays > 0 {
                    Text("记录了 \(summary.recordedDays) 天")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .contentTransition(.numericText())
                }
            }

            if summary.recordedDays == 0 {
                Text("点一天开始，这个月就会有颜色。")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
            } else {
                HStack(spacing: 7) {
                    summaryStat(
                        value: summary.recordedDays,
                        label: "记录",
                        icon: "calendar",
                        tint: AppTheme.coralDeep,
                        background: AppTheme.peachSoft
                    )
                    summaryStat(
                        value: summary.stampedDays,
                        label: "盖章",
                        icon: "checkmark.seal.fill",
                        tint: AppTheme.sageDeep,
                        background: AppTheme.sageSoft
                    )
                    summaryStat(
                        value: store.currentStreak,
                        label: "连续",
                        icon: "flame.fill",
                        tint: Color(hex: 0xC98A2E),
                        background: AppTheme.butterSoft
                    )
                }

                if summary.hasAnyMood {
                    moodDistributionBar(summary)
                    moodLegend(summary)
                } else {
                    Text("还没有心情记录，点开一天选一个。")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(AppTheme.tertiaryInk)
                }
            }
        }
        .padding(.top, 2)
        .id("month-summary")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "本月记录 \(summary.recordedDays) 天，盖章 \(summary.stampedDays) 天，连续 \(store.currentStreak) 天"
        )
    }

    private func summaryStat(
        value: Int,
        label: String,
        icon: String,
        tint: Color,
        background: Color
    ) -> some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().fill(background)
                Image(systemName: icon)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(tint)
            }
            .frame(width: 21, height: 21)

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(value)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                        .contentTransition(.numericText())
                    Text("天")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
                Text(label)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.background.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private func moodDistributionBar(_ summary: CalendarMonthSummary) -> some View {
        GeometryReader { geometry in
            HStack(spacing: 2) {
                ForEach(summary.moodCounts) { item in
                    Capsule()
                        .fill(moodColor(item.mood))
                        .frame(
                            width: max(
                                5,
                                geometry.size.width
                                    * CGFloat(item.count)
                                    / CGFloat(max(1, summary.totalMoods))
                                    - 2
                            )
                        )
                }
            }
            .frame(height: 8)
        }
        .frame(height: 8)
        .background(Capsule().fill(AppTheme.background.opacity(0.9)))
        .clipShape(Capsule())
        .animation(.easeOut(duration: 0.35), value: summary)
    }

    private func moodLegend(_ summary: CalendarMonthSummary) -> some View {
        HStack(spacing: 9) {
            ForEach(summary.moodCounts) { item in
                HStack(spacing: 3) {
                    Text(item.mood)
                        .font(.system(size: 10))
                    Text("\(item.count)")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func moodColor(_ mood: String) -> Color {
        switch mood {
        case "😊": return AppTheme.coral
        case "😌": return AppTheme.sage
        case "🥲": return AppTheme.sky
        case "😤": return AppTheme.coralDeep
        case "😴": return Color(hex: 0x8B7BB5)
        case "🤯": return Color(hex: 0xE0A23E)
        default: return AppTheme.secondaryInk
        }
    }

    private var dayFocus: some View {
        let date = store.selectedDate
        let record = store.record(for: date)
        let holiday = CalendarHolidayBook.info(for: date, calendar: calendar)
        let play = store.play(for: date)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(focusDateText(for: date))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Text(relativeText(for: date))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.coralDeep)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(AppTheme.peachSoft)
                    .clipShape(Capsule())

                Spacer(minLength: 4)

                if !record.doodle.isEmpty {
                    DoodleThumbnail(strokes: record.doodle)
                        .frame(width: 46, height: 34)
                }
            }

            if let summary = holiday.summary {
                HStack(spacing: 5) {
                    Image(systemName: holiday.icon)
                        .font(.system(size: 8, weight: .bold))
                    Text(summary)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(
                    holiday.isMakeupWorkday
                        ? AppTheme.secondaryInk
                        : AppTheme.coralDeep
                )
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    holiday.isMakeupWorkday
                        ? AppTheme.butterSoft
                        : AppTheme.peachSoft
                )
                .clipShape(Capsule())
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    PillLabel(
                        text: play.kind.title,
                        icon: play.kind.symbol,
                        tint: play.kind.tint,
                        background: play.kind.soft
                    )

                    if record.playID != nil {
                        Text("换过")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.tertiaryInk)
                    }

                    Spacer(minLength: 0)
                }
                Text(play.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(play.detail)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .id(play.id)
            .transition(
                .asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                )
            )

            playActions(for: date, play: play)

            moodRow(for: date, record: record)

            if !record.trimmedNote.isEmpty {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "quote.opening")
                        .font(.system(size: 8, weight: .bold))
                        .padding(.top, 2)
                    Text(record.trimmedNote)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryInk)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppTheme.butterSoft.opacity(0.78))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            HStack(spacing: 8) {
                Button {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                        store.toggleDone(for: date)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: record.isDone ? "checkmark.seal.fill" : "seal")
                            .font(.system(size: 10, weight: .bold))
                        Text(record.isDone ? "已盖章" : "盖章完成")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(record.isDone ? Color.white : AppTheme.sageDeep)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(record.isDone ? AppTheme.sage : AppTheme.sageSoft)
                    )
                    .overlay(
                        Capsule()
                            .stroke(AppTheme.sage.opacity(0.22), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Spacer(minLength: 0)

                Button {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    onOpenDay(date)
                } label: {
                    HStack(spacing: 5) {
                        Text("翻开这一天")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [AppTheme.coral, AppTheme.coralDeep],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [play.kind.soft.opacity(0.8), Color.white],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.stroke, lineWidth: 1)
        )
    }

    private func playActions(for date: Date, play: CalendarPlay) -> some View {
        let favorite = store.isFavorite(play)

        return HStack(spacing: 7) {
            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                withAnimation(.easeInOut(duration: 0.22)) {
                    store.setPlayID(
                        CalendarPlaybook.randomAlternative(to: play).id,
                        for: date
                    )
                }
            } label: {
                playActionChip(
                    icon: "dice.fill",
                    text: "换一个",
                    tint: AppTheme.coralDeep,
                    background: AppTheme.peachSoft
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("换一个玩法")

            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                withAnimation(.spring(response: 0.24, dampingFraction: 0.7)) {
                    store.toggleFavorite(play)
                }
            } label: {
                playActionChip(
                    icon: favorite ? "heart.fill" : "heart",
                    text: favorite ? "已收藏" : "收藏",
                    tint: favorite ? AppTheme.coralDeep : AppTheme.secondaryInk,
                    background: favorite ? AppTheme.peachSoft : AppTheme.background
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favorite ? "取消收藏这个玩法" : "收藏这个玩法")

            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                showPlayLibrary = true
            } label: {
                playActionChip(
                    icon: "square.grid.2x2",
                    text: "玩法库",
                    tint: AppTheme.sky,
                    background: AppTheme.skySoft
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("打开玩法库")

            Spacer(minLength: 0)
        }
    }

    private func playActionChip(
        icon: String,
        text: String,
        tint: Color,
        background: Color
    ) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8, weight: .bold))
            Text(text)
                .font(.system(size: 9, weight: .bold, design: .rounded))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(background)
        .clipShape(Capsule())
    }

    private func moodRow(for date: Date, record: CalendarDayRecord) -> some View {
        HStack(spacing: 4) {
            Text("心情")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.tertiaryInk)

            ForEach(moods, id: \.self) { mood in
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                        store.toggleMood(mood, for: date)
                    }
                } label: {
                    Text(mood)
                        .font(.system(size: 16))
                        .frame(width: 28, height: 28)
                        .background(
                            Circle()
                                .fill(
                                    record.mood == mood
                                        ? AppTheme.peach
                                        : Color.clear
                                )
                        )
                        .overlay(
                            Circle()
                                .stroke(
                                    record.mood == mood
                                        ? AppTheme.coral.opacity(0.35)
                                        : Color.clear,
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("心情 \(mood)")
                .accessibilityAddTraits(record.mood == mood ? .isSelected : [])
            }

            Spacer(minLength: 0)
        }
    }

    private func focusDateText(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 · EEEE"
        return formatter.string(from: date)
    }

    private func relativeText(for date: Date) -> String {
        let today = calendar.startOfDay(for: Date())
        let day = calendar.startOfDay(for: date)
        let difference = calendar.dateComponents([.day], from: today, to: day).day ?? 0

        switch difference {
        case 0: return "今天"
        case 1: return "明天"
        case -1: return "昨天"
        case let value where value > 1: return "还有 \(value) 天"
        default: return "翻回去看看"
        }
    }

    private func accessibilityLabel(for date: Date, isToday: Bool) -> String {
        let record = store.record(for: date)
        let holiday = CalendarHolidayBook.info(for: date, calendar: calendar)
        var parts = ["\(calendar.component(.month, from: date))月\(calendar.component(.day, from: date))日"]
        if isToday {
            parts.append("今天")
        }
        if let summary = holiday.summary {
            parts.append(summary)
        }
        if let mood = record.mood {
            parts.append("心情\(mood)")
        }
        if record.isDone {
            parts.append("已盖章")
        }
        return parts.joined(separator: "，")
    }
}
