import Foundation

struct LearnPlan: Codable, Equatable {
    var day: String
    var goal: Int
    var words: [WordEntry]

    var newCount: Int {
        words.filter { $0.isNewWord }.count
    }

    var reviewCount: Int {
        words.count - newCount
    }

    func learnedCount(in learnedIDs: Set<String>) -> Int {
        words.filter { learnedIDs.contains($0.id) }.count
    }
}

struct PendingReview: Codable, Equatable {
    let wordID: String
    let day: String
}

struct LearnSessionCache: Codable {
    var day: String
    var plan: LearnPlan?
    var learnedIDs: [String]
    var requeuedIDs: [String]
    var exhaustedIDs: [String]
    var pending: [PendingReview]
    var updatedAt: Date
    // 旧缓存里没有这些字段，用可选值保证能继续解码。
    var extraWords: [WordEntry]? = nil
    var extraLearnedIDs: [String]? = nil
    var serverLearnedTotal: Int? = nil
    var sentencePlan: SentencePlan? = nil
    var learnedSentenceIDs: [String]? = nil
    var pendingSentences: [PendingReview]? = nil
}

struct LearnSessionCard: Identifiable, Equatable {
    enum Kind: Equatable {
        case new
        case review
    }

    let word: WordEntry
    let kind: Kind
    let isSecondChance: Bool

    var id: String { word.id }
}
