import Foundation

struct City: Identifiable, Codable, Equatable, Hashable {
    let id: Int
    let name: String
    let admin1: String?
    let country: String?
    let latitude: Double
    let longitude: Double

    var displayName: String {
        guard let region = cleaned(admin1) else { return normalizedName }
        let normalizedRegion = normalizeRegion(region)
        guard normalizedRegion != normalizedName else { return normalizedName }
        return "\(normalizedName) · \(normalizedRegion)"
    }

    var regionText: String {
        var parts: [String] = []
        if let region = cleaned(admin1), normalizeRegion(region) != normalizedName {
            parts.append(region)
        }
        if let country = cleaned(country), country != "中国" {
            parts.append(country)
        }
        return parts.joined(separator: " · ")
    }

    private var normalizedName: String {
        name.replacingOccurrences(of: "市", with: "")
    }

    private func normalizeRegion(_ region: String) -> String {
        region
            .replacingOccurrences(of: "市", with: "")
            .replacingOccurrences(of: "省", with: "")
    }

    private func cleaned(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static let quickPicks: [City] = [
        City(id: -1, name: "上海", admin1: "静安", country: "中国", latitude: 31.2304, longitude: 121.4737),
        City(id: -2, name: "北京", admin1: "东城", country: "中国", latitude: 39.9042, longitude: 116.4074),
        City(id: -3, name: "杭州", admin1: "西湖", country: "中国", latitude: 30.2741, longitude: 120.1551),
        City(id: -4, name: "成都", admin1: "锦江", country: "中国", latitude: 30.5728, longitude: 104.0668),
        City(id: -5, name: "广州", admin1: "越秀", country: "中国", latitude: 23.1291, longitude: 113.2644),
        City(id: -6, name: "深圳", admin1: "福田", country: "中国", latitude: 22.5431, longitude: 114.0579)
    ]

    static let fallback = quickPicks[0]
}
