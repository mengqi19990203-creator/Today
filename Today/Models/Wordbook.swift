import Foundation

/// 随 App 打包的 CET-4 / CET-6 / 雅思 / 托福 / 考研 / GRE 词库。
/// 数据由 `backend` 的 `kajweb/dict` 词库预处理而来，运行时完全离线可用。
struct WordbookEntry: Codable, Identifiable, Equatable {
    let id: String
    let spelling: String
    let phonetic: String
    let partOfSpeech: String
    let meaning: String
    let example: String
    let exampleTranslation: String
    let tag: String
    let sortOrder: Int
    let source: String

    var isRemote: Bool { source == "remote" }

    func wordEntry(
        isReviewed: Bool,
        isNew: Bool?,
        isReviewedToday: Bool? = nil
    ) -> WordEntry {
        WordEntry(
            id: id,
            spelling: spelling,
            phonetic: phonetic,
            partOfSpeech: partOfSpeech,
            meaning: meaning,
            example: example,
            exampleTranslation: exampleTranslation,
            tag: tag,
            isReviewed: isReviewed,
            isNew: isNew,
            isReviewedToday: isReviewedToday
        )
    }

    func sentenceItem(isLearnedToday: Bool) -> SentenceItem {
        SentenceItem(
            id: id,
            word: spelling,
            phonetic: phonetic,
            meaning: meaning,
            sentence: example,
            translation: exampleTranslation,
            isLearnedToday: isLearnedToday
        )
    }
}

enum Wordbook {
    static let shared: [WordbookEntry] = load()

    private static func load() -> [WordbookEntry] {
        let override = ProcessInfo.processInfo.environment["TODAY_WORDBOOK_PATH"]
        let url = override.map(URL.init(fileURLWithPath:))
            ?? Bundle.main.url(forResource: "words", withExtension: "json")

        guard
            let url,
            let data = try? Data(contentsOf: url),
            let entries = try? JSONDecoder().decode([WordbookEntry].self, from: data)
        else {
            return []
        }
        return entries.sorted {
            if $0.sortOrder != $1.sortOrder {
                return $0.sortOrder < $1.sortOrder
            }
            return $0.id < $1.id
        }
    }
}
