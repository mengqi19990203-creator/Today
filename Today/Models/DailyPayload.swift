import Foundation

struct DailyPayload: Decodable {
    let day: String
    let word: WordEntry
    let queue: [WordEntry]
    let learn: LearnPayload
    let sentences: SentencePlan
    let progress: TodayProgress

    struct TodayProgress: Decodable {
        let learnedToday: Int
        let learnedTotalToday: Int
        let dailyGoal: Int
        let workoutDone: Bool
        let checkedIn: Bool
        let streak: Int
    }
}

struct LearnPayload: Decodable {
    let goal: Int
    let words: [WordEntry]
    let learnedCount: Int
    let newCount: Int
    let reviewCount: Int
    let extraWords: [WordEntry]
}
