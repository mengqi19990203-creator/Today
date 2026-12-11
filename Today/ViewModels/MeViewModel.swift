import Combine
import Foundation

@MainActor
final class MeViewModel: ObservableObject {
    @Published private(set) var displayName: String
    @Published private(set) var isSavingName = false
    @Published private(set) var nameError: String?
    @Published private(set) var toast: String?

    private let defaults = UserDefaults.standard

    private let nameKey = "dailyBloomDisplayName"
    private static let defaultName = "小晴"

    init() {
        let cachedName = UserDefaults.standard.string(forKey: "dailyBloomDisplayName")
        // 兼容旧版本缓存的默认昵称，下一次保存后就会被替换。
        let name = cachedName == "宝贝" ? nil : cachedName
        self.displayName = (name?.isEmpty == false ? name : nil) ?? Self.defaultName
    }

    var avatarLetter: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "晴" }
        return String(first).uppercased()
    }

    func load() async {
        if let cached = defaults.string(forKey: nameKey), !cached.isEmpty {
            displayName = cached == "宝贝" ? Self.defaultName : cached
        }
    }

    @discardableResult
    func updateName(_ raw: String) async -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            nameError = "昵称不能为空"
            return false
        }
        guard !isSavingName else { return false }

        isSavingName = true
        nameError = nil
        defer { isSavingName = false }

        displayName = trimmed
        defaults.set(trimmed, forKey: nameKey)
        flash("改好啦")
        return true
    }

    func clearNameError() {
        nameError = nil
    }

    private func flash(_ message: String) {
        toast = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if toast == message {
                toast = nil
            }
        }
    }
}
