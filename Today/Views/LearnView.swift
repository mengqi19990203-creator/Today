import SwiftUI
import UIKit

struct LearnView: View {
    @ObservedObject var store: LearningStore

    @State private var sessionRequest: SessionRequest?
    @State private var selectedWord: WordEntry?
    @State private var selectedSentence: SentenceItem?
    @State private var sentenceRequest: SentenceRequest?
    @State private var showLearnedToday = false
    @State private var showStudyPlan = false

    /// 用 item 驱动全屏，避免 mode 和 isPresented 两个状态先后更新时
    /// 弹层拿到旧的 mode（例如“继续学习”却打开词单总结）。
    private struct SessionRequest: Identifiable {
        let id = UUID()
        let mode: LearnSessionView.SessionMode
    }

    private struct SentenceRequest: Identifiable {
        let id = UUID()
        let review: Bool
    }

    private enum CardState {
        case loading
        case unavailable
        case notStarted
        case inProgress
        case completed
        case partial
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                header
                progressCard
                footprintCard
                sentenceSection

                if store.plan != nil, !store.gridWords.isEmpty {
                    wordGrid
                }

                Text("每天一点点，就会开花。")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
        }
        .refreshable {
            await store.load(force: true)
        }
        .task {
            await store.load()
            await autoOpenSessionIfNeeded()
        }
        .sheet(item: $selectedWord) { word in
            WordDetailSheet(
                word: word,
                onSpeak: {
                    SpeechService.shared.speak(word.spelling)
                }
            )
        }
        .sheet(item: $selectedSentence) { item in
            SentenceDetailSheet(
                item: item,
                isLearned: store.learnedSentenceIDs.contains(item.id)
                    || item.isLearnedToday,
                onSpeak: {
                    SpeechService.shared.speak(item.sentence)
                }
            )
        }
        .fullScreenCover(item: $sessionRequest) { request in
            LearnSessionView(store: store, mode: request.mode)
        }
        .fullScreenCover(item: $sentenceRequest) { request in
            SentenceSessionView(store: store, review: request.review)
        }
        .sheet(isPresented: $showLearnedToday) {
            TodayLearnedSheet(store: store)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showStudyPlan) {
            StudyPlanSheet(store: store)
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                Text(toast)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(AppTheme.ink.opacity(0.92))
                    .clipShape(Capsule())
                    .shadow(color: AppTheme.ink.opacity(0.16), radius: 12, x: 0, y: 5)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: store.toast)
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("LEARN")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(AppTheme.tertiaryInk)

                Text("学习")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                Text("每天 \(store.goal) 个词起步，想学多少都可以。")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 0)

            Button {
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                showStudyPlan = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10, weight: .bold))
                    Text("学习计划")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .foregroundStyle(AppTheme.coralDeep)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(AppTheme.peachSoft)
                .clipShape(Capsule())
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel("打开学习计划设置")
            .padding(.bottom, 2)
        }
    }

    private var cardState: CardState {
        guard store.plan != nil else {
            return store.isLoading ? .loading : .unavailable
        }
        if store.learnedCount >= store.goal {
            return .completed
        }
        if store.availableUnlearnedCount == 0 {
            return .partial
        }
        if store.learnedCount == 0 {
            return .notStarted
        }
        return .inProgress
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    ProgressRing(
                        progress: store.goal > 0
                            ? min(1, Double(store.learnedCount) / Double(store.goal))
                            : 0,
                        lineWidth: 6
                    )
                    .frame(width: 54, height: 54)

                    VStack(spacing: 0) {
                        Text("\(store.learnedCount)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.ink)
                        Text("/\(store.goal)")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(AppTheme.secondaryInk)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(cardTitle)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(cardDescription)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(AppTheme.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)

                    if store.pendingCount > 0 {
                        Text("待同步")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.coralDeep)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(AppTheme.peachSoft)
                            .clipShape(Capsule())
                            .padding(.top, 2)
                    }
                }

                Spacer(minLength: 0)
            }

            if store.plan != nil {
                HStack(spacing: 6) {
                    Image(systemName: "text.book.closed.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AppTheme.coralDeep)

                    Text("今天已学 \(store.todayLearnedCount) 个单词")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)

                    if store.isComplete, store.hasMoreExtraWords {
                        Text("· 还能继续 \(store.availableExtraCount) 个")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AppTheme.tertiaryInk)
                    }

                    Spacer(minLength: 0)
                }
            }

            primaryButton

            if cardState == .completed, store.hasMoreExtraWords {
                Button {
                    openSession(.review)
                } label: {
                    Text("再复习一遍")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .softCard(padding: 18, radius: 24)
    }

    // MARK: - 学习足迹

    private var footprintCard: some View {
        let columns = footprintColumns
        let todayCount = store.reviewCountsByDay[store.today] ?? 0
        let hasHistory = store.totalLearnedWordCount > 0

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("学习足迹")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)
                    Text("最近五周 · 一格一天")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("连续 \(store.learningStreak) 天")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                }
                .foregroundStyle(AppTheme.coralDeep)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(AppTheme.peachSoft)
                .clipShape(Capsule())
            }

            HStack(alignment: .center, spacing: 14) {
                HStack(spacing: 5) {
                    VStack(spacing: 5) {
                        ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { label in
                            Text(label)
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(AppTheme.tertiaryInk)
                                .frame(width: 10, height: 16)
                        }
                    }

                    HStack(spacing: 5) {
                        ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                            VStack(spacing: 5) {
                                ForEach(column) { day in
                                    footprintCell(day)
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: 5) {
                    Text("每天学习量")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(AppTheme.tertiaryInk)

                    footprintLegendRow(color: AppTheme.background, label: "0")
                    footprintLegendRow(color: Color(hex: 0xDCEBE1), label: "1–4")
                    footprintLegendRow(color: AppTheme.sage.opacity(0.55), label: "5–9")
                    footprintLegendRow(color: AppTheme.sage, label: "10–19")
                    footprintLegendRow(color: AppTheme.sageDeep, label: "20+")
                }
            }

            if hasHistory {
                HStack(spacing: 0) {
                    footprintStat(
                        value: "\(store.totalLearnedWordCount)",
                        label: "累计词数",
                        tint: AppTheme.coralDeep
                    )
                    footprintDivider
                    footprintStat(
                        value: "\(store.learningDayCount)",
                        label: "学习天数",
                        tint: AppTheme.sageDeep
                    )
                    footprintDivider
                    footprintStat(
                        value: "\(todayCount)",
                        label: "今日词数",
                        tint: AppTheme.sky
                    )
                }
                .padding(.top, 2)
            } else {
                Text("今天学第一个词，这里就会亮起来。")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }
        }
        .softCard(padding: 16, radius: 22)
        .accessibilityElement(children: .contain)
    }

    private var footprintColumns: [[LearningFootprintDay]] {
        let days = store.footprintDays
        return stride(from: 0, to: days.count, by: 7).map { start in
            Array(days[start..<min(start + 7, days.count)])
        }
    }

    private func footprintCell(_ day: LearningFootprintDay) -> some View {
        let isToday = day.day == store.today

        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(footprintColor(for: day.count))
            .frame(width: 16, height: 16)
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(AppTheme.coral, lineWidth: 1.5)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(
                "\(monthDayText(day.date))，学习 \(day.count) 个词"
            )
    }

    private func footprintColor(for count: Int) -> Color {
        switch count {
        case 0: return AppTheme.background
        case 1...4: return Color(hex: 0xDCEBE1)
        case 5...9: return AppTheme.sage.opacity(0.55)
        case 10...19: return AppTheme.sage
        default: return AppTheme.sageDeep
        }
    }

    private func footprintLegendRow(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 9, height: 9)
                .overlay(
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .stroke(AppTheme.stroke, lineWidth: 0.8)
                )
            Text(label)
                .font(.system(size: 8, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.tertiaryInk)
        }
    }

    private func footprintStat(value: String, label: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(AppTheme.secondaryInk)
        }
        .frame(maxWidth: .infinity)
    }

    private var footprintDivider: some View {
        Rectangle()
            .fill(AppTheme.stroke)
            .frame(width: 1, height: 24)
    }

    private func monthDayText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    // MARK: - 句子学习

    @ViewBuilder
    private var sentenceSection: some View {
        if let plan = store.sentencePlan, !plan.items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("英文句子")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.ink)

                        Text("每天 \(store.sentenceGoal) 句 · 点一句看翻译")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.secondaryInk)
                    }

                    Spacer(minLength: 4)

                    Text("已读 \(store.sentenceLearnedCount)/\(store.sentenceGoal)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 0) {
                        ForEach(
                            Array(plan.items.enumerated()),
                            id: \.element.id
                        ) { index, item in
                            sentenceRow(item)

                            if index < plan.items.count - 1 {
                                Rectangle()
                                    .fill(AppTheme.stroke)
                                    .frame(height: 1)
                            }
                        }
                    }

                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(AppTheme.sageSoft)
                            Capsule()
                                .fill(AppTheme.sage)
                                .frame(
                                    width: geometry.size.width * store.sentenceProgress
                                )
                                .animation(
                                    .easeOut(duration: 0.45),
                                    value: store.sentenceProgress
                                )
                        }
                    }
                    .frame(height: 5)

                    Button {
                        openSentenceSession(
                            review: store.nextSentence == nil
                        )
                    } label: {
                        Text(sentenceButtonTitle)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(AppTheme.sageDeep)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(AppTheme.sageSoft)
                            .clipShape(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
                .softCard(padding: 18, radius: 22)
            }
        }
    }

    private func sentenceRow(_ item: SentenceItem) -> some View {
        let learned = store.learnedSentenceIDs.contains(item.id)
            || item.isLearnedToday

        return Button {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            selectedSentence = item
        } label: {
            HStack(spacing: 10) {
                Image(systemName: learned ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(
                        learned ? AppTheme.sage : AppTheme.tertiaryInk
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.sentence)
                        .font(.system(size: 14, weight: .medium, design: .serif))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Text(item.word)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.coralDeep)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(AppTheme.peachSoft)
                        .clipShape(Capsule())
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(AppTheme.tertiaryInk)
            }
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel(
            "\(item.sentence)，\(learned ? "已读" : "未读")"
        )
    }

    private var sentenceButtonTitle: String {
        if store.nextSentence == nil {
            return "再读一遍"
        }
        if store.sentenceLearnedCount == 0 {
            return "开始读句子"
        }
        return "继续读句子"
    }

    private func openSentenceSession(review: Bool) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        sentenceRequest = SentenceRequest(review: review)
    }

    @ViewBuilder
    private var primaryButton: some View {
        switch cardState {
        case .loading:
            EmptyView()

        case .unavailable:
            Button {
                Task { await store.load(force: true) }
            } label: {
                Text("再试一次")
            }
            .buttonStyle(PrimaryButtonStyle())

        case .notStarted:
            Button {
                openSession(.learn)
            } label: {
                Text("开始今天的学习")
            }
            .buttonStyle(PrimaryButtonStyle())

        case .inProgress:
            Button {
                openSession(.learn)
            } label: {
                Text("继续学习")
            }
            .buttonStyle(PrimaryButtonStyle())

        case .completed:
            if store.hasMoreExtraWords {
                Button {
                    openSession(.extra)
                } label: {
                    Text("继续学习")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button {
                    openSession(.review)
                } label: {
                    Text("再复习一遍")
                }
                .buttonStyle(PrimaryButtonStyle())
            }

        case .partial:
            Button {
                store.prepareRetry()
                openSession(.learn)
            } label: {
                Text("再试一次")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var cardTitle: String {
        switch cardState {
        case .loading:
            return "正在准备今天的词单…"
        case .unavailable:
            return "今天的词单还没准备好"
        case .notStarted:
            return "今天还没有开始"
        case .inProgress:
            return "继续今天的学习"
        case .completed:
            return "今天的词都学完啦"
        case .partial:
            return "今天先到这里"
        }
    }

    private var cardDescription: String {
        switch cardState {
        case .loading:
            return "稍等一下"
        case .unavailable:
            return "稍后再试试。"
        case .notStarted:
            return "\(store.compositionText) · 约 7 分钟"
        case .inProgress:
            return "已学 \(store.learnedCount)/\(store.goal) · 还差 \(max(0, store.goal - store.learnedCount)) 个"
        case .completed:
            return "今天的 \(store.goal) 个目标完成 · 今天已学 \(store.todayLearnedCount) 个词"
        case .partial:
            return "已学 \(store.learnedCount)/\(store.goal) · 还有 \(max(0, store.goal - store.learnedCount)) 个没记住"
        }
    }

    private var wordGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("今日词单")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.ink)

                    Text("\(store.compositionText) · 共 \(store.gridWords.count) 个")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 4)

                Button {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                    showLearnedToday = true
                } label: {
                    HStack(spacing: 3) {
                        Text("更多")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.coralDeep)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppTheme.peachSoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(ScaleButtonStyle())
                .accessibilityLabel("查看今天学过的全部单词和句子")
            }

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: 8),
                    count: 3
                ),
                spacing: 8
            ) {
                ForEach(Array(store.gridWords.prefix(9))) { word in
                    wordTile(word)
                }
            }
        }
    }

    private func wordTile(_ word: WordEntry) -> some View {
        let learned = store.learnedIDs.contains(word.id)

        return Button {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            selectedWord = word
        } label: {
            HStack(spacing: 5) {
                Image(systemName: learned ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(learned ? AppTheme.sage : AppTheme.tertiaryInk)

                Text(word.spelling)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 7)
            .padding(.vertical, 11)
            .background(learned ? AppTheme.sageSoft : AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(AppTheme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(ScaleButtonStyle())
        .accessibilityLabel(
            "\(word.spelling)，\(learned ? "已学" : "未学")"
        )
    }

    private func openSession(_ mode: LearnSessionView.SessionMode) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        sessionRequest = SessionRequest(mode: mode)
    }

    private func autoOpenSessionIfNeeded() async {
        let arguments = ProcessInfo.processInfo.arguments

        // 截图 / 回归用：把今天词单的前 N 个词直接标记为已学。
        if let raw = arguments.first(where: { $0.hasPrefix("--learn-demo-progress=") }),
           let count = Int(raw.dropFirst("--learn-demo-progress=".count)),
           count > 0 {
            for word in (store.plan?.words.prefix(count) ?? []) {
                store.markKnown(wordID: word.id, day: store.today)
            }
        }

        if let raw = arguments.first(where: { $0.hasPrefix("--learn-demo-sentences=") }),
           let count = Int(raw.dropFirst("--learn-demo-sentences=".count)),
           count > 0 {
            for item in (store.sentencePlan?.items.prefix(count) ?? []) {
                store.markSentenceKnown(sentenceID: item.id, day: store.today)
            }
        }

        if arguments.contains("--show-learned-sheet") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            showLearnedToday = true
        } else if arguments.contains("--show-study-plan") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            showStudyPlan = true
        } else if arguments.contains("--show-sentence-detail") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            selectedSentence = store.sentencePlan?.items.first
        } else if arguments.contains("--show-sentence-session") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            sentenceRequest = SentenceRequest(
                review: store.nextSentence == nil
            )
        } else if arguments.contains("--learn-extra-session") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            sessionRequest = SessionRequest(mode: .extra)
        } else if arguments.contains("--learn-review-session") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            sessionRequest = SessionRequest(mode: .review)
        } else if arguments.contains("--show-learn-session") {
            try? await Task.sleep(nanoseconds: 700_000_000)
            sessionRequest = SessionRequest(mode: .learn)
        }
    }
}
