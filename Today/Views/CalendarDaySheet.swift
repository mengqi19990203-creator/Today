import SwiftUI
import UIKit

struct CalendarDaySheet: View {
    @ObservedObject var store: CalendarStore
    let date: Date

    @Environment(\.dismiss) private var dismiss
    @State private var mood = ""
    @State private var note = ""
    @State private var isDone = false
    @State private var strokes: [DoodleStroke] = []
    @State private var colorIndex = 0
    @State private var didLoad = false
    @State private var showPlayLibrary = false

    private let calendar = Calendar.current
    private let moods = ["😊", "😌", "🥲", "😤", "😴", "🤯"]

    private var play: CalendarPlay {
        store.play(for: date)
    }

    private var holiday: CalendarHolidayInfo {
        CalendarHolidayBook.info(for: date, calendar: calendar)
    }

    private var isToday: Bool {
        calendar.isDateInToday(date)
    }

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    topBar
                    dateHero
                    holidayBanner
                    promptCard
                    moodSection
                    noteSection
                    doodleSection
                    doneSection
                    shareFooter
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear {
            loadFromStore()

            if ProcessInfo.processInfo.arguments.contains("--show-play-library") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    showPlayLibrary = true
                }
            }
        }
        .onChange(of: mood) { newValue in
            guard didLoad else { return }
            store.setMood(newValue.isEmpty ? nil : newValue, for: date)
        }
        .onChange(of: note) { newValue in
            guard didLoad else { return }
            store.setNote(newValue, for: date)
        }
        .onChange(of: isDone) { newValue in
            guard didLoad else { return }
            store.setDone(newValue, for: date)
        }
        .onChange(of: strokes) { newValue in
            guard didLoad else { return }
            store.setDoodle(newValue, for: date)
        }
        .sheet(isPresented: $showPlayLibrary) {
            PlayLibrarySheet(store: store, date: date)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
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
            .accessibilityLabel("关闭")

            Spacer(minLength: 0)

            Text("玩坏日历")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.tertiaryInk)

            Spacer(minLength: 0)

            ShareLink(item: shareText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppTheme.coralDeep)
                    .frame(width: 34, height: 34)
                    .background(AppTheme.peachSoft)
                    .clipShape(Circle())
            }
            .accessibilityLabel("分享这一天")
        }
    }

    private var dateHero: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 58, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.coral)
                .frame(minWidth: 72, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text(monthYearText)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(AppTheme.tertiaryInk)
                Text(weekdayText)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Text(relativeText)
                    .font(.caption)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 4)

            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    isDone.toggle()
                }
            } label: {
                VStack(spacing: 3) {
                    Image(systemName: isDone ? "checkmark.seal.fill" : "seal")
                        .font(.system(size: 23, weight: .semibold))
                    Text(isDone ? "已盖章" : "盖章")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                }
                .foregroundStyle(isDone ? Color.white : AppTheme.sageDeep)
                .frame(width: 58, height: 58)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isDone ? AppTheme.sage : AppTheme.sageSoft)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(AppTheme.sage.opacity(0.22), lineWidth: 1)
                )
                .rotationEffect(.degrees(isDone ? -4 : 0))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isDone ? "取消盖章" : "给这一天盖章")
        }
    }

    @ViewBuilder
    private var holidayBanner: some View {
        if let summary = holiday.summary {
            HStack(spacing: 10) {
                Text(holiday.badge ?? "节")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle().fill(
                            holiday.isMakeupWorkday
                                ? AppTheme.secondaryInk
                                : AppTheme.coralDeep
                        )
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(summary)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text(holidaySubtitle)
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 0)

                Image(systemName: holiday.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(
                        holiday.isMakeupWorkday
                            ? AppTheme.secondaryInk
                            : AppTheme.coralDeep
                    )
                    .opacity(0.75)
            }
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        holiday.isMakeupWorkday
                            ? AppTheme.butterSoft
                            : AppTheme.peachSoft
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        holiday.isMakeupWorkday
                            ? AppTheme.butter.opacity(0.25)
                            : AppTheme.coral.opacity(0.13),
                        lineWidth: 1
                    )
            )
        }
    }

    private var holidaySubtitle: String {
        if holiday.isMakeupWorkday {
            return "周末调休，记得上班"
        }
        if holiday.isDayOff {
            return "法定假期，放心休息"
        }
        return isToday ? "今天是个小节日" : "是个小节日"
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                PillLabel(
                    text: play.kind.title,
                    icon: play.kind.symbol,
                    tint: play.kind.tint,
                    background: play.kind.soft
                )

                if store.record(for: date).playID != nil {
                    Text("换过")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.tertiaryInk)
                }

                Spacer(minLength: 0)
                Text("每日一玩")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(play.title)
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Text(play.detail)
                    .font(.subheadline)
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

            playActions

            HStack(spacing: 5) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 7, weight: .bold))
                Text("不用做得好，做了就算数。")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(play.kind.tint.opacity(0.8))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [play.kind.soft, Color.white],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(play.kind.tint.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: AppTheme.shadow, radius: 14, x: 0, y: 7)
    }

    private var playActions: some View {
        let favorite = store.isFavorite(play)

        return HStack(spacing: 8) {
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
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
            Text(text)
                .font(.system(size: 10, weight: .bold, design: .rounded))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(background)
        .clipShape(Capsule())
    }

    private var moodSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("今天的心情")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Spacer()
                if !mood.isEmpty {
                    Text("已记下 \(mood)")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.tertiaryInk)
                }
            }

            HStack(spacing: 7) {
                ForEach(moods, id: \.self) { item in
                    Button {
                        UISelectionFeedbackGenerator().selectionChanged()
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                            mood = mood == item ? "" : item
                        }
                    } label: {
                        Text(item)
                            .font(.system(size: 22))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(
                                        mood == item
                                            ? AppTheme.peach
                                            : Color.white.opacity(0.8)
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(
                                        mood == item
                                            ? AppTheme.coral.opacity(0.45)
                                            : AppTheme.stroke,
                                        lineWidth: 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("心情 \(item)")
                    .accessibilityAddTraits(mood == item ? .isSelected : [])
                }
            }
        }
        .softCard(padding: 15, radius: 20)
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("自定义节日 / 留一句话")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Spacer()
                Text("\(note.count)/80")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.tertiaryInk)
            }

            TextField(
                "比如：今天叫「什么都不想做日」",
                text: Binding(
                    get: { note },
                    set: { note = String($0.prefix(80)) }
                ),
                axis: .vertical
            )
            .font(.subheadline)
            .foregroundStyle(AppTheme.ink)
            .lineLimit(2...3)
            .padding(13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.butterSoft.opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AppTheme.butter.opacity(0.2), lineWidth: 1)
            )
            .textInputAutocapitalization(.sentences)
        }
        .softCard(padding: 15, radius: 20)
    }

    private var doodleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("涂鸦这一天")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Spacer()

                Button {
                    guard !strokes.isEmpty else { return }
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    strokes.removeLast()
                } label: {
                    Text("撤销")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            strokes.isEmpty
                                ? AppTheme.tertiaryInk
                                : AppTheme.secondaryInk
                        )
                }
                .buttonStyle(.plain)
                .disabled(strokes.isEmpty)

                Button {
                    guard !strokes.isEmpty else { return }
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    withAnimation(.easeOut(duration: 0.2)) {
                        strokes.removeAll()
                    }
                } label: {
                    Text("清空")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(
                            strokes.isEmpty
                                ? AppTheme.tertiaryInk
                                : AppTheme.coralDeep
                        )
                }
                .buttonStyle(.plain)
                .disabled(strokes.isEmpty)
            }

            DoodleCanvasView(strokes: $strokes, colorIndex: colorIndex)

            HStack(spacing: 8) {
                ForEach(DoodlePalette.colors.indices, id: \.self) { index in
                    Button {
                        colorIndex = index
                        UISelectionFeedbackGenerator().selectionChanged()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(
                                    colorIndex == index
                                        ? AppTheme.peachSoft
                                        : Color.clear
                                )
                            Circle()
                                .fill(DoodlePalette.color(for: index))
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle().stroke(Color.white, lineWidth: 2)
                                )
                        }
                        .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("第 \(index + 1) 种画笔颜色")
                    .accessibilityAddTraits(colorIndex == index ? .isSelected : [])
                }

                Spacer(minLength: 4)

                Text("用手指在框里画")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.tertiaryInk)
            }
        }
        .softCard(padding: 15, radius: 20)
    }

    private var doneSection: some View {
        Button {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                isDone.toggle()
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isDone ? "checkmark.seal.fill" : "seal")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isDone ? AppTheme.sageDeep : AppTheme.coralDeep)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isDone ? "这一天已经盖章" : "给今天盖个章")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text(isDone ? "再点一下可以取消" : "不用等做到完美，翻开就算")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 0)

                Image(systemName: isDone ? "arrow.uturn.backward" : "sparkles")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(isDone ? AppTheme.sageDeep : AppTheme.coral)
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isDone ? AppTheme.sageSoft : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        isDone
                            ? AppTheme.sage.opacity(0.25)
                            : AppTheme.stroke,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var shareFooter: some View {
        HStack {
            Spacer()
            ShareLink(item: shareText) {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .bold))
                    Text("分享这一页")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .foregroundStyle(AppTheme.secondaryInk)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.75))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(AppTheme.stroke, lineWidth: 1))
            }
            Spacer()
        }
    }

    private var shareText: String {
        var lines = [
            "\(dateText) · \(play.kind.title)"
        ]
        if let summary = holiday.summary {
            lines.append("节日 / 假期：\(summary)")
        }
        lines.append("今天的小任务：\(play.title)")
        lines.append(play.detail)
        if !mood.isEmpty {
            lines.append("心情：\(mood)")
        }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNote.isEmpty {
            lines.append("这一天的名字：\(trimmedNote)")
        }
        if isDone {
            lines.append("✓ 已盖章")
        }
        lines.append("—— Today · 玩坏日历")
        return lines.joined(separator: "\n")
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter.string(from: date)
    }

    private var monthYearText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月"
        return formatter.string(from: date)
    }

    private var weekdayText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }

    private var relativeText: String {
        let today = calendar.startOfDay(for: Date())
        let day = calendar.startOfDay(for: date)
        let difference = calendar.dateComponents([.day], from: today, to: day).day ?? 0

        switch difference {
        case 0: return "就是今天"
        case 1: return "明天，提前翻一页"
        case -1: return "昨天的这一页"
        case let value where value > 1: return "还有 \(value) 天"
        default: return "翻回去看看的这一天"
        }
    }

    private func loadFromStore() {
        let record = store.record(for: date)
        mood = record.mood ?? ""
        note = record.note
        isDone = record.isDone
        strokes = record.doodle
        didLoad = true
    }
}
