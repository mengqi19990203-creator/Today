import Foundation

struct SentenceItem: Identifiable, Codable, Equatable {
    let id: String
    let word: String
    let phonetic: String
    let meaning: String
    let sentence: String
    let translation: String
    var isLearnedToday: Bool
}

struct SentencePlan: Codable, Equatable {
    var goal: Int
    var items: [SentenceItem]
    var learnedCount: Int
}

struct LearnedTodayPayload: Decodable {
    let day: String
    let words: [WordEntry]
    let sentences: [SentenceItem]
}
