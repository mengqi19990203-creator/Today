import Foundation

struct WordEntry: Identifiable, Equatable, Codable {
    let id: String
    let spelling: String
    let phonetic: String
    let partOfSpeech: String
    let meaning: String
    let example: String
    let exampleTranslation: String
    let tag: String
    var isReviewed: Bool
    var isNew: Bool? = nil
    /// 后端在“继续学习”词表里额外返回的字段。
    var isReviewedToday: Bool? = nil

    var isNewWord: Bool { isNew ?? false }

    var reviewedToday: Bool { isReviewedToday ?? isReviewed }

    static let today = WordEntry(
        id: "bloom",
        spelling: "bloom",
        phonetic: "/bluːm/",
        partOfSpeech: "v.",
        meaning: "开花；绽放；变得开朗",
        example: "Small habits bloom into big changes.",
        exampleTranslation: "小小的习惯，也会长成巨大的改变。",
        tag: "CET-4 · 高频",
        isReviewed: false
    )

    static let queue: [WordEntry] = [
        WordEntry(
            id: "cozy",
            spelling: "cozy",
            phonetic: "/ˈkoʊzi/",
            partOfSpeech: "adj.",
            meaning: "温暖舒适的",
            example: "A cozy corner makes rainy days feel gentle.",
            exampleTranslation: "一个温暖的角落，让雨天也变得温柔。",
            tag: "日常",
            isReviewed: true
        ),
        WordEntry(
            id: "gentle",
            spelling: "gentle",
            phonetic: "/ˈdʒentl/",
            partOfSpeech: "adj.",
            meaning: "温柔的；温和的",
            example: "Be gentle with yourself today.",
            exampleTranslation: "今天也对自己温柔一点。",
            tag: "CET-4",
            isReviewed: true
        ),
        WordEntry(
            id: "breeze",
            spelling: "breeze",
            phonetic: "/briːz/",
            partOfSpeech: "n.",
            meaning: "微风；轻而易举的事",
            example: "The morning breeze smells like autumn.",
            exampleTranslation: "清晨的微风里有秋天的味道。",
            tag: "CET-4",
            isReviewed: false
        ),
        WordEntry(
            id: "stroll",
            spelling: "stroll",
            phonetic: "/stroʊl/",
            partOfSpeech: "v.",
            meaning: "散步；闲逛",
            example: "Let's take a slow stroll after dinner.",
            exampleTranslation: "晚饭后一起去慢慢走走吧。",
            tag: "日常",
            isReviewed: false
        )
    ]
}
