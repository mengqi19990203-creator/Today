import CryptoKit
import Foundation

struct StoredLearningPlan: Codable, Equatable {
    var day: String
    var wordIDs: [String]
    var isNewFlags: [Bool]
}

struct LocalLearningSnapshot {
    let day: String
    let goal: Int
    let words: [WordEntry]
    let extraWords: [WordEntry]
    let learnedIDs: Set<String>
    let extraLearnedIDs: Set<String>
    let learnedTotal: Int
    let sentences: SentencePlan
    let learnedSentenceIDs: Set<String>
    let validIDs: Set<String>
}

/// 纯本地的学习计划引擎。
///
/// 把原先后端 `db.py` 里的“稳定排序出词单 / 新旧词交错 / 继续学习 /
/// 例句计划”逻辑搬到手机上，词库随 App 打包，进度写在 Application
/// Support 的 JSON 文件里，不再依赖任何服务器。
final class LocalLearningEngine {
    static let shared = LocalLearningEngine()

    private(set) var wordGoal: Int
    private(set) var sentenceGoal: Int

    private var state: LocalLearningState
    private let entries: [WordbookEntry]
    private let entriesByID: [String: WordbookEntry]
    private let allIDs: [String]
    private let remoteIDs: Set<String>
    private let priorityByID: [String: Int]
    private let deviceID: String
    private var cachedRankDay: String?
    private var cachedRanks: [String: UInt64] = [:]

    private static let newWordsTarget = 5

    private init() {
        let loaded = Wordbook.shared
        entries = loaded.isEmpty ? Self.fallbackEntries() : loaded
        entriesByID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        allIDs = entries.map(\.id)
        remoteIDs = Set(entries.filter(\.isRemote).map(\.id))
        priorityByID = Dictionary(uniqueKeysWithValues: entries.map {
            ($0.id, Self.levelPriority(for: $0.tag))
        })
        deviceID = Self.loadDeviceID()

        if let data = try? Data(contentsOf: Self.stateURL),
           var decoded = try? JSONDecoder().decode(LocalLearningState.self, from: data) {
            decoded.wordGoal = max(1, decoded.wordGoal)
            decoded.sentenceGoal = max(1, decoded.sentenceGoal)
            state = decoded
        } else {
            state = LocalLearningState()
        }

        wordGoal = state.wordGoal
        sentenceGoal = state.sentenceGoal
    }

    // MARK: - 快照

    func snapshot(day: String) -> LocalLearningSnapshot {
        let ranks = rankMap(day: day)
        let plan = ensurePlan(day: day, ranks: ranks)
        let reviewedToday = Set(state.reviewsByDay[day] ?? [])
        let history = historyBefore(day)
        let planIDs = Set(plan.wordIDs)

        let words = plan.wordIDs.enumerated().compactMap { index, id -> WordEntry? in
            guard let entry = entriesByID[id] else { return nil }
            let isNew = index < plan.isNewFlags.count
                ? plan.isNewFlags[index]
                : history[id] == nil
            return entry.wordEntry(
                isReviewed: reviewedToday.contains(id),
                isNew: isNew,
                isReviewedToday: reviewedToday.contains(id)
            )
        }

        let extras = extraWords(
            planIDs: planIDs,
            reviewedToday: reviewedToday,
            history: history,
            ranks: ranks
        )
        let sentences = makeSentencePlan(day: day, ranks: ranks)
        let learnedSentences = Set(state.sentencesByDay[day] ?? [])
        let validIDs = planIDs.union(Set(extras.map(\.id)))

        return LocalLearningSnapshot(
            day: day,
            goal: words.count,
            words: words,
            extraWords: extras,
            learnedIDs: reviewedToday,
            extraLearnedIDs: reviewedToday.subtracting(planIDs),
            learnedTotal: reviewedToday.count,
            sentences: sentences,
            learnedSentenceIDs: learnedSentences,
            validIDs: validIDs
        )
    }

    func learnedWordsToday(day: String) -> [WordEntry] {
        let history = historyBefore(day)
        return (state.reviewsByDay[day] ?? []).compactMap { id in
            entriesByID[id]?.wordEntry(
                isReviewed: true,
                isNew: history[id] == nil,
                isReviewedToday: true
            )
        }
    }

    func learnedSentencesToday(day: String) -> [SentenceItem] {
        (state.sentencesByDay[day] ?? []).compactMap { id in
            entriesByID[id]?.sentenceItem(isLearnedToday: true)
        }
    }

    func learnedCount(on day: String) -> Int {
        state.reviewsByDay[day]?.count ?? 0
    }

    var learnedDayKeys: Set<String> {
        Set(state.reviewsByDay.compactMap { $0.value.isEmpty ? nil : $0.key })
    }

    /// 每天学过的词数，用于学习足迹热力图。
    var reviewCountsByDay: [String: Int] {
        state.reviewsByDay.mapValues { $0.count }
    }

    /// 去重后的累计学词数。
    var totalLearnedWordCount: Int {
        var ids = Set<String>()
        for list in state.reviewsByDay.values {
            ids.formUnion(list)
        }
        return ids.count
    }

    var studyPlan: StudyPlan {
        StudyPlan(wordGoal: wordGoal, sentenceGoal: sentenceGoal)
    }

    // MARK: - 写入进度

    func markReviewed(wordID: String, day: String) {
        guard entriesByID[wordID] != nil else { return }
        var ids = state.reviewsByDay[day] ?? []
        guard !ids.contains(wordID) else { return }
        ids.append(wordID)
        state.reviewsByDay[day] = ids
        state.updatedAt = Date()
        save()
    }

    func markSentenceLearned(sentenceID: String, day: String) {
        guard entriesByID[sentenceID] != nil else { return }
        var ids = state.sentencesByDay[day] ?? []
        guard !ids.contains(sentenceID) else { return }
        ids.append(sentenceID)
        state.sentencesByDay[day] = ids
        state.updatedAt = Date()
        save()
    }

    func updateGoals(
        wordGoal: Int,
        sentenceGoal: Int,
        day: String,
        learnedInPlan: Int
    ) {
        self.wordGoal = max(1, wordGoal)
        self.sentenceGoal = max(1, sentenceGoal)
        state.wordGoal = self.wordGoal
        state.sentenceGoal = self.sentenceGoal

        if let current = state.plan, current.day == day {
            let target = max(self.wordGoal, learnedInPlan)
            if current.wordIDs.count != target,
               let replacement = generatePlan(
                   day: day,
                   goal: target,
                   ranks: rankMap(day: day)
               ) {
                state.plan = replacement
            }
        } else {
            state.plan = nil
        }

        state.updatedAt = Date()
        save()
    }

    // MARK: - 出词单

    private func ensurePlan(day: String, ranks: [String: UInt64]) -> StoredLearningPlan {
        if let plan = state.plan, plan.day == day, !plan.wordIDs.isEmpty {
            return plan
        }

        let plan = generatePlan(day: day, goal: max(1, wordGoal), ranks: ranks)
            ?? StoredLearningPlan(day: day, wordIDs: [], isNewFlags: [])
        state.plan = plan
        state.updatedAt = Date()
        save()
        return plan
    }

    private func generatePlan(
        day: String,
        goal: Int,
        ranks: [String: UInt64]
    ) -> StoredLearningPlan? {
        guard !allIDs.isEmpty else { return nil }

        let target = max(1, min(goal, allIDs.count))
        let preferRemote = remoteIDs.count >= target
        let newTarget = min(Self.newWordsTarget, target)
        let reviewTarget = max(0, target - newTarget)

        let history = historyBefore(day)
        let todayIDs = (state.reviewsByDay[day] ?? []).filter {
            entriesByID[$0] != nil
        }
        let todaySet = Set(todayIDs)

        var newPool = allIDs.filter { id in
            history[id] == nil
                && !todaySet.contains(id)
                && (!preferRemote || remoteIDs.contains(id))
        }
        var reviewPool = allIDs.filter { id in
            history[id] != nil
                && !todaySet.contains(id)
                && (!preferRemote || remoteIDs.contains(id))
        }

        // 先出 CET-6 / 雅思 / CET-4 的词，再出托福 / 考研，最后才是 GRE。
        // 这样词库扩大后，前面一年多的新词难度仍保持在目标级别。
        newPool.sort { first, second in
            let firstPriority = priorityByID[first] ?? 0
            let secondPriority = priorityByID[second] ?? 0
            if firstPriority != secondPriority {
                return firstPriority < secondPriority
            }
            return (ranks[first] ?? 0) < (ranks[second] ?? 0)
        }
        reviewPool.sort { first, second in
            let firstDay = history[first] ?? ""
            let secondDay = history[second] ?? ""
            if firstDay != secondDay {
                return firstDay < secondDay
            }
            let firstPriority = priorityByID[first] ?? 0
            let secondPriority = priorityByID[second] ?? 0
            if firstPriority != secondPriority {
                return firstPriority < secondPriority
            }
            return (ranks[first] ?? 0) < (ranks[second] ?? 0)
        }

        var selected: [(String, Bool)] = todayIDs.prefix(target).map {
            ($0, history[$0] == nil)
        }

        if selected.count < target {
            let newDone = selected.filter { $0.1 }.count
            let reviewDone = selected.count - newDone
            var slots = target - selected.count

            let needNew = min(slots, max(0, newTarget - newDone))
            let takeNew = Array(newPool.prefix(needNew))
            newPool.removeFirst(takeNew.count)
            slots -= takeNew.count

            let needReview = min(slots, max(0, reviewTarget - reviewDone))
            let takeReview = Array(reviewPool.prefix(needReview))
            reviewPool.removeFirst(takeReview.count)

            selected.append(contentsOf: takeNew.map { ($0, true) })
            selected.append(contentsOf: takeReview.map { ($0, false) })
        }

        if selected.count < target {
            let remaining = target - selected.count
            let fillReview = Array(reviewPool.prefix(remaining))
            reviewPool.removeFirst(fillReview.count)
            selected.append(contentsOf: fillReview.map { ($0, false) })
        }

        if selected.count < target {
            let remaining = target - selected.count
            let fillNew = Array(newPool.prefix(remaining))
            selected.append(contentsOf: fillNew.map { ($0, true) })
        }

        guard selected.count >= target else { return nil }

        let newIDs = selected.filter { $0.1 }.map(\.0)
        let reviewIDs = selected.filter { !$0.1 }.map(\.0)
        let ordered = interleave(newIDs: newIDs, reviewIDs: reviewIDs)
        let flags = ordered.map { history[$0] == nil }
        return StoredLearningPlan(day: day, wordIDs: ordered, isNewFlags: flags)
    }

    /// 交错新词与巩固词，除不可避免外不出现连续 3 个同类型。
    private func interleave(newIDs: [String], reviewIDs: [String]) -> [String] {
        var news = newIDs
        var reviews = reviewIDs
        var result: [String] = []
        var lastIsNew: Bool?
        var runLength = 0

        while !news.isEmpty || !reviews.isEmpty {
            let pickReview: Bool
            if news.isEmpty {
                pickReview = true
            } else if reviews.isEmpty {
                pickReview = false
            } else if lastIsNew == nil {
                pickReview = true
            } else if runLength >= 2 {
                pickReview = lastIsNew == true
            } else {
                pickReview = reviews.count >= news.count
            }

            let isNew: Bool
            if pickReview {
                result.append(reviews.removeFirst())
                isNew = false
            } else {
                result.append(news.removeFirst())
                isNew = true
            }

            if lastIsNew == isNew {
                runLength += 1
            } else {
                runLength = 1
                lastIsNew = isNew
            }
        }

        return result
    }

    private func extraWords(
        planIDs: Set<String>,
        reviewedToday: Set<String>,
        history: [String: String],
        ranks: [String: UInt64]
    ) -> [WordEntry] {
        var pool = entries.filter { !planIDs.contains($0.id) }
        pool.sort { first, second in
            if first.isRemote != second.isRemote {
                return first.isRemote
            }
            let firstPriority = priorityByID[first.id] ?? 0
            let secondPriority = priorityByID[second.id] ?? 0
            if firstPriority != secondPriority {
                return firstPriority < secondPriority
            }
            return (ranks[first.id] ?? 0) < (ranks[second.id] ?? 0)
        }

        return pool.map {
            $0.wordEntry(
                isReviewed: reviewedToday.contains($0.id),
                isNew: history[$0.id] == nil,
                isReviewedToday: reviewedToday.contains($0.id)
            )
        }
    }

    private func makeSentencePlan(
        day: String,
        ranks: [String: UInt64]
    ) -> SentencePlan {
        let goal = max(1, sentenceGoal)
        let learned = Set(state.sentencesByDay[day] ?? [])
        let remoteEntries = entries.filter(\.isRemote)
        let pool = remoteEntries.count >= goal ? remoteEntries : entries

        var selected = pool
            .sorted { first, second in
                let firstPriority = priorityByID[first.id] ?? 0
                let secondPriority = priorityByID[second.id] ?? 0
                if firstPriority != secondPriority {
                    return firstPriority < secondPriority
                }
                return (ranks[first.id] ?? 0) < (ranks[second.id] ?? 0)
            }
            .prefix(goal)
            .map { $0 }

        let selectedIDs = Set(selected.map(\.id))
        // 调低目标时保留今天已经读过的句子，避免进度从页面上消失。
        let learnedExtras = entries
            .filter { learned.contains($0.id) && !selectedIDs.contains($0.id) }
            .sorted { (ranks[$0.id] ?? 0) < (ranks[$1.id] ?? 0) }
        selected.append(contentsOf: learnedExtras)

        let items = selected.map {
            $0.sentenceItem(isLearnedToday: learned.contains($0.id))
        }
        return SentencePlan(
            goal: items.count,
            items: items,
            learnedCount: items.filter(\.isLearnedToday).count
        )
    }

    // MARK: - 历史与排序

    private func historyBefore(_ day: String) -> [String: String] {
        var history: [String: String] = [:]
        for (otherDay, ids) in state.reviewsByDay where otherDay < day {
            for id in ids {
                if let existing = history[id] {
                    if otherDay > existing {
                        history[id] = otherDay
                    }
                } else {
                    history[id] = otherDay
                }
            }
        }
        return history
    }

    private func rankMap(day: String) -> [String: UInt64] {
        if cachedRankDay == day {
            return cachedRanks
        }

        var ranks: [String: UInt64] = [:]
        ranks.reserveCapacity(allIDs.count)
        for id in allIDs {
            ranks[id] = stableRank(day: day, id: id)
        }
        cachedRankDay = day
        cachedRanks = ranks
        return ranks
    }

    private static func levelPriority(for tag: String) -> Int {
        if tag.contains("GRE") { return 2 }
        if tag.contains("托福") || tag.contains("考研") { return 1 }
        return 0
    }

    private func stableRank(day: String, id: String) -> UInt64 {
        let digest = SHA256.hash(data: Data("\(deviceID):\(day):\(id)".utf8))
        var value: UInt64 = 0
        for byte in digest.prefix(8) {
            value = (value << 8) | UInt64(byte)
        }
        return value
    }

    // MARK: - 持久化

    private func save() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? FileManager.default.createDirectory(
            at: Self.directoryURL,
            withIntermediateDirectories: true
        )
        try? data.write(to: Self.stateURL, options: .atomic)
    }

    private static var directoryURL: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Today", isDirectory: true)
    }

    private static var stateURL: URL {
        if let override = ProcessInfo.processInfo.environment["TODAY_LEARNING_STATE_PATH"],
           !override.isEmpty {
            return URL(fileURLWithPath: override)
        }
        return directoryURL.appendingPathComponent("learning-state.json")
    }

    private static func loadDeviceID() -> String {
        let key = "dailyBloomDeviceID"
        let defaults = UserDefaults.standard
        if let existing = defaults.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let value = UUID().uuidString.lowercased()
        defaults.set(value, forKey: key)
        return value
    }

    private static func fallbackEntries() -> [WordbookEntry] {
        ([WordEntry.today] + WordEntry.queue).enumerated().map { index, word in
            WordbookEntry(
                id: word.id,
                spelling: word.spelling,
                phonetic: word.phonetic,
                partOfSpeech: word.partOfSpeech,
                meaning: word.meaning,
                example: word.example,
                exampleTranslation: word.exampleTranslation,
                tag: word.tag,
                sortOrder: index,
                source: "local"
            )
        }
    }
}

private struct LocalLearningState: Codable {
    var version = 1
    var wordGoal = 15
    var sentenceGoal = 5
    var reviewsByDay: [String: [String]] = [:]
    var sentencesByDay: [String: [String]] = [:]
    var plan: StoredLearningPlan?
    var updatedAt: Date?
}
