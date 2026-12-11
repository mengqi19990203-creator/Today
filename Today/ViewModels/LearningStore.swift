import Combine
import Foundation

struct LearningFootprintDay: Identifiable, Equatable {
    let day: String
    let date: Date
    let count: Int

    var id: String { day }
}

@MainActor
final class LearningStore: ObservableObject {
    @Published private(set) var plan: LearnPlan?
    @Published private(set) var learnedIDs: Set<String> = []
    @Published private(set) var requeuedIDs: [String] = []
    @Published private(set) var exhaustedIDs: Set<String> = []
    @Published private(set) var pending: [PendingReview] = []
    @Published private(set) var extraWords: [WordEntry] = []
    @Published private(set) var extraLearnedIDs: Set<String> = []
    @Published private(set) var serverLearnedTotal = 0
    @Published private(set) var sentencePlan: SentencePlan?
    @Published private(set) var learnedSentenceIDs: Set<String> = []
    @Published private(set) var pendingSentences: [PendingReview] = []
    @Published private(set) var learnedTodayWords: [WordEntry] = []
    @Published private(set) var learnedTodaySentences: [SentenceItem] = []
    @Published private(set) var isLoadingLearnedToday = false
    @Published private(set) var isLoading = false
    @Published private(set) var isOffline = false
    @Published private(set) var loadFailed = false
    @Published private(set) var toast: String?

    private let engine = LocalLearningEngine.shared
    private let defaults = UserDefaults.standard
    private var didLoadLocal = false
    private static let cacheKey = "dailyBloomLearnSession"

    init() {
        restore()
    }

    // MARK: - 派生状态

    var today: String { Self.dayString() }

    var goal: Int { plan?.goal ?? 15 }

    var learnedCount: Int {
        guard let plan else { return 0 }
        return min(plan.learnedCount(in: learnedIDs), goal)
    }

    var newCount: Int { plan?.newCount ?? 0 }

    var reviewCount: Int { plan?.reviewCount ?? 0 }

    /// 今天学过的单词总数，包含词单之外“继续学习”的部分。
    var todayLearnedCount: Int {
        max(serverLearnedTotal, learnedCount + extraLearnedIDs.count)
    }

    var hasMoreExtraWords: Bool {
        extraWords.contains {
            !learnedIDs.contains($0.id) && !exhaustedIDs.contains($0.id)
        }
    }

    var availableExtraCount: Int {
        extraWords.filter {
            !learnedIDs.contains($0.id) && !exhaustedIDs.contains($0.id)
        }.count
    }

    var isComplete: Bool { plan != nil && learnedCount >= goal }

    var hasTodayPlan: Bool { plan?.day == today }

    var sentenceGoal: Int { sentencePlan?.goal ?? 5 }

    var sentenceLearnedCount: Int {
        guard let sentencePlan else { return 0 }
        return sentencePlan.items.filter {
            learnedSentenceIDs.contains($0.id)
        }.count
    }

    var sentenceProgress: Double {
        guard sentenceGoal > 0 else { return 0 }
        return min(1, Double(sentenceLearnedCount) / Double(sentenceGoal))
    }

    var nextSentence: SentenceItem? {
        sentencePlan?.items.first {
            !learnedSentenceIDs.contains($0.id)
        }
    }

    var sentenceCards: [SentenceItem] {
        sentencePlan?.items.filter {
            !learnedSentenceIDs.contains($0.id)
        } ?? []
    }

    var reviewSentenceCards: [SentenceItem] {
        sentencePlan?.items ?? []
    }

    var pendingCount: Int { pending.count + pendingSentences.count }

    /// 今日词单 + 今天额外学过的词，用于学习页网格展示。
    var gridWords: [WordEntry] {
        guard let plan else { return [] }
        var words = plan.words
        let planIDs = Set(words.map(\.id))
        words += extraWords.filter {
            learnedIDs.contains($0.id) && !planIDs.contains($0.id)
        }
        return words
    }

    var learnedWordsTodayLocal: [WordEntry] {
        var result: [WordEntry] = []
        var seen: Set<String> = []
        for word in gridWords
            where learnedIDs.contains(word.id)
                && seen.insert(word.id).inserted {
            var copy = word
            copy.isReviewed = true
            result.append(copy)
        }
        return result
    }

    var learnedSentencesTodayLocal: [SentenceItem] {
        (sentencePlan?.items ?? []).filter {
            learnedSentenceIDs.contains($0.id)
        }
    }

    var compositionText: String {
        var parts: [String] = []
        if newCount > 0 { parts.append("新词 \(newCount)") }
        if reviewCount > 0 { parts.append("巩固 \(reviewCount)") }
        return parts.joined(separator: " · ")
    }

    var currentWord: WordEntry? {
        guard let plan else { return nil }
        return plan.words.first {
            !learnedIDs.contains($0.id) && !exhaustedIDs.contains($0.id)
        } ?? plan.words.first {
            !learnedIDs.contains($0.id)
        }
    }

    var queueWords: [WordEntry] {
        guard let plan, let current = currentWord else { return [] }
        guard let index = plan.words.firstIndex(where: { $0.id == current.id }) else {
            return []
        }
        return plan.words[(index + 1)...]
            .filter { !learnedIDs.contains($0.id) }
            .prefix(4)
            .map { $0 }
    }

    var availableUnlearnedCount: Int {
        guard let plan else { return 0 }
        return plan.words.filter {
            !learnedIDs.contains($0.id) && !exhaustedIDs.contains($0.id)
        }.count
    }

    // MARK: - 加载本地词单

    func load(force: Bool = false) async {
        guard !isLoading else { return }
        if !force, didLoadLocal, plan?.day == today {
            return
        }
        isLoading = true
        defer { isLoading = false }
        reloadLocal()
    }

    private func reloadLocal() {
        let day = today
        let snapshot = engine.snapshot(day: day)

        if plan?.day != day {
            requeuedIDs = []
            exhaustedIDs = []
            pending = []
            pendingSentences = []
            learnedTodayWords = []
            learnedTodaySentences = []
        }

        let newPlan = LearnPlan(day: day, goal: snapshot.goal, words: snapshot.words)
        plan = newPlan
        learnedIDs = snapshot.learnedIDs
        extraWords = snapshot.extraWords
        extraLearnedIDs = snapshot.extraLearnedIDs
        serverLearnedTotal = snapshot.learnedTotal
        sentencePlan = snapshot.sentences
        learnedSentenceIDs = snapshot.learnedSentenceIDs

        let validIDs = snapshot.validIDs
        requeuedIDs = requeuedIDs.filter {
            validIDs.contains($0) && !learnedIDs.contains($0)
        }
        exhaustedIDs = exhaustedIDs.filter {
            validIDs.contains($0) && !learnedIDs.contains($0)
        }

        isOffline = false
        loadFailed = newPlan.words.isEmpty
        if !loadFailed {
            didLoadLocal = true
        }
        save()
    }

    // MARK: - 会话动作

    func markKnown(wordID: String, day: String, isExtra: Bool = false) {
        guard !learnedIDs.contains(wordID) else { return }

        learnedIDs.insert(wordID)
        if isExtra {
            extraLearnedIDs.insert(wordID)
        }
        requeuedIDs.removeAll { $0 == wordID }
        exhaustedIDs.remove(wordID)

        engine.markReviewed(wordID: wordID, day: day)
        serverLearnedTotal = max(serverLearnedTotal, engine.learnedCount(on: day))
        save()
    }

    /// 第一次还不熟返回 false（排到队尾），第二次返回 true（本轮放弃）。
    @discardableResult
    func markUnknown(wordID: String) -> Bool {
        if requeuedIDs.contains(wordID) {
            requeuedIDs.removeAll { $0 == wordID }
            exhaustedIDs.insert(wordID)
            save()
            return true
        }

        if !requeuedIDs.contains(wordID) {
            requeuedIDs.append(wordID)
        }
        save()
        return false
    }

    func prepareRetry() {
        exhaustedIDs.removeAll()
        requeuedIDs.removeAll()
        save()
    }

    // MARK: - 句子学习

    func markSentenceKnown(sentenceID: String, day: String) {
        guard !learnedSentenceIDs.contains(sentenceID) else { return }
        learnedSentenceIDs.insert(sentenceID)
        engine.markSentenceLearned(sentenceID: sentenceID, day: day)
        save()
    }

    // MARK: - 学习计划设置

    func fetchStudyPlan() async throws -> StudyPlan {
        engine.studyPlan
    }

    func saveStudyPlan(wordGoal: Int, sentenceGoal: Int) async throws {
        let learnedInPlan = plan?.learnedCount(in: learnedIDs) ?? 0
        engine.updateGoals(
            wordGoal: wordGoal,
            sentenceGoal: sentenceGoal,
            day: today,
            learnedInPlan: learnedInPlan
        )
        reloadLocal()

        var notes: [String] = []
        if goal > wordGoal {
            notes.append("今天已学 \(learnedCount) 个词，今天仍按 \(goal) 个")
        }
        if sentenceGoal < (sentencePlan?.items.count ?? sentenceGoal) {
            notes.append("今天已读 \(sentenceLearnedCount) 句")
        }

        if notes.isEmpty {
            flash("学习计划已更新，今天按新目标学习。")
        } else {
            flash("\(notes.joined(separator: "，"))，新目标从明天开始。")
        }
    }

    /// 今天有学习的日期，用于首页连续天数统计。
    func learnedCount(on day: String) -> Int {
        engine.learnedCount(on: day)
    }

    var learnedDayKeys: Set<String> {
        engine.learnedDayKeys
    }

    var reviewCountsByDay: [String: Int] {
        engine.reviewCountsByDay
    }

    var totalLearnedWordCount: Int {
        engine.totalLearnedWordCount
    }

    var learningDayCount: Int {
        learnedDayKeys.count
    }

    /// 连续学习天数。今天还没学时从昨天起算，避免一打开页面就归零。
    var learningStreak: Int {
        let calendar = Calendar.current
        var cursor = calendar.startOfDay(for: Date())
        let learnedDays = learnedDayKeys

        func qualifies(_ date: Date) -> Bool {
            learnedDays.contains(Self.dayString(for: date))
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

    /// 最近五周（周一到周日）的学习足迹，共 35 天。
    var footprintDays: [LearningFootprintDay] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today)
        let mondayOffset = -((weekday + 5) % 7)

        guard
            let monday = calendar.date(byAdding: .day, value: mondayOffset, to: today),
            let start = calendar.date(byAdding: .day, value: -28, to: monday)
        else {
            return []
        }

        let counts = reviewCountsByDay
        return (0..<35).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else {
                return nil
            }
            let key = Self.dayString(for: date)
            return LearningFootprintDay(
                day: key,
                date: date,
                count: counts[key] ?? 0
            )
        }
    }

    // MARK: - 今日已学清单

    func loadLearnedToday() async {
        guard !isLoadingLearnedToday else { return }
        isLoadingLearnedToday = true
        defer { isLoadingLearnedToday = false }

        learnedTodayWords = engine.learnedWordsToday(day: today)
        learnedTodaySentences = engine.learnedSentencesToday(day: today)
    }

    func sessionCards() -> [LearnSessionCard] {
        guard let plan else { return [] }

        let base = plan.words
            .filter {
                !learnedIDs.contains($0.id)
                    && !exhaustedIDs.contains($0.id)
                    && !requeuedIDs.contains($0.id)
            }
            .map {
                LearnSessionCard(
                    word: $0,
                    kind: $0.isNewWord ? .new : .review,
                    isSecondChance: false
                )
            }

        let requeued = requeuedIDs.compactMap { id in
            plan.words.first { $0.id == id }
        }
        .filter {
            !learnedIDs.contains($0.id) && !exhaustedIDs.contains($0.id)
        }
        .map {
            LearnSessionCard(
                word: $0,
                kind: $0.isNewWord ? .new : .review,
                isSecondChance: true
            )
        }

        return base + requeued
    }

    func reviewCards() -> [LearnSessionCard] {
        guard let plan else { return [] }
        return plan.words.map {
            LearnSessionCard(
                word: $0,
                kind: .review,
                isSecondChance: false
            )
        }
    }

    /// 词单之外的一小组词，学完目标后“继续学习”使用。
    func extraCards(limit: Int = 10) -> [LearnSessionCard] {
        guard !extraWords.isEmpty else { return [] }

        let base = extraWords
            .filter {
                !learnedIDs.contains($0.id)
                    && !exhaustedIDs.contains($0.id)
                    && !requeuedIDs.contains($0.id)
            }
            .prefix(limit)
            .map {
                LearnSessionCard(
                    word: $0,
                    kind: $0.isNewWord ? .new : .review,
                    isSecondChance: false
                )
            }

        let requeued = requeuedIDs
            .compactMap { id in
                extraWords.first { $0.id == id }
            }
            .filter {
                !learnedIDs.contains($0.id) && !exhaustedIDs.contains($0.id)
            }
            .map {
                LearnSessionCard(
                    word: $0,
                    kind: $0.isNewWord ? .new : .review,
                    isSecondChance: true
                )
            }

        return base + requeued
    }

    // MARK: - 本地持久化

    private func restore() {
        guard
            let data = defaults.data(forKey: Self.cacheKey),
            let cache = try? JSONDecoder().decode(LearnSessionCache.self, from: data)
        else {
            return
        }

        if cache.day == today, cache.plan?.day == cache.day {
            plan = cache.plan
            learnedIDs = Set(cache.learnedIDs)
            requeuedIDs = cache.requeuedIDs
            exhaustedIDs = Set(cache.exhaustedIDs)
            extraLearnedIDs = Set(cache.extraLearnedIDs ?? [])
            serverLearnedTotal = cache.serverLearnedTotal ?? 0
            sentencePlan = cache.sentencePlan
            learnedSentenceIDs = Set(cache.learnedSentenceIDs ?? [])
        } else {
            // 旧会话的进度丢弃；词单和进度以本地引擎为准。
            plan = nil
            learnedIDs = []
            requeuedIDs = []
            exhaustedIDs = []
            extraWords = []
            extraLearnedIDs = []
            serverLearnedTotal = 0
            sentencePlan = nil
            learnedSentenceIDs = []
            save()
        }
    }

    private func save() {
        let cache = LearnSessionCache(
            day: today,
            plan: plan,
            learnedIDs: Array(learnedIDs),
            requeuedIDs: requeuedIDs,
            exhaustedIDs: Array(exhaustedIDs),
            pending: pending,
            updatedAt: Date(),
            // 词库很大，今天额外可学的词不再写进 UserDefaults，
            // 每次启动由本地引擎重新生成。
            extraWords: nil,
            extraLearnedIDs: Array(extraLearnedIDs),
            serverLearnedTotal: serverLearnedTotal,
            sentencePlan: sentencePlan,
            learnedSentenceIDs: Array(learnedSentenceIDs),
            pendingSentences: pendingSentences
        )

        guard let data = try? JSONEncoder().encode(cache) else { return }
        defaults.set(data, forKey: Self.cacheKey)
    }

    private func flash(_ message: String) {
        toast = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toast == message {
                toast = nil
            }
        }
    }

    private static func dayString() -> String {
        dayString(for: Date())
    }

    private static func dayString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
