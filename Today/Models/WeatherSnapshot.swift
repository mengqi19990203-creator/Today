import SwiftUI

struct HourlyWeather: Equatable, Identifiable {
    let time: Date
    let temperature: Double
    let precipitationProbability: Int
    let weatherCode: Int

    var id: Date { time }

    var conditionText: String {
        WeatherSnapshot.conditionText(for: weatherCode)
    }

    var symbolName: String {
        WeatherSnapshot.symbolName(for: weatherCode)
    }
}

struct WeatherSnapshot: Equatable {
    var city: String
    var temperature: Double
    var apparentTemperature: Double
    var humidity: Int
    var precipitationProbability: Int
    var weatherCode: Int
    var windSpeed: Double
    var uvIndex: Double
    var high: Double
    var low: Double
    var pm25: Double
    var aqi: Int
    var updatedAt: Date
    var hourly: [HourlyWeather] = []
    var sunrise: Date?
    var sunset: Date?
    var tomorrowSunrise: Date?
    var timeZoneIdentifier: String?

    static let mock = WeatherSnapshot(
        city: "上海 · 静安",
        temperature: 11,
        apparentTemperature: 7,
        humidity: 74,
        precipitationProbability: 6,
        weatherCode: 3,
        windSpeed: 21,
        uvIndex: 1,
        high: 15,
        low: 9,
        pm25: 12,
        aqi: 84,
        updatedAt: Date()
    )

    var conditionText: String {
        Self.conditionText(for: weatherCode)
    }

    var symbolName: String {
        Self.symbolName(for: weatherCode)
    }

    static func conditionText(for code: Int) -> String {
        switch code {
        case 0: return "晴"
        case 1, 2: return "多云"
        case 3: return "阴"
        case 45, 48: return "有雾"
        case 51, 53, 55, 56, 57: return "毛毛雨"
        case 61, 63, 65, 66, 67: return "下雨"
        case 71, 73, 75, 77: return "下雪"
        case 80, 81, 82: return "阵雨"
        case 85, 86: return "阵雪"
        case 95, 96, 99: return "雷阵雨"
        default: return "阴"
        }
    }

    static func symbolName(for code: Int) -> String {
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57: return "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67: return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 80, 81, 82: return "cloud.heavyrain.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    var gradientColors: [Color] {
        switch weatherCode {
        case 0, 1:
            return [Color(hex: 0xE4A15F), Color(hex: 0xF3C58E)]
        case 2:
            return [Color(hex: 0x7F9DB0), Color(hex: 0xC3D6E0)]
        case 3, 45, 48:
            return [Color(hex: 0x5F8199), Color(hex: 0xA8C3D4)]
        case 51, 53, 55, 61, 63, 65, 80, 81, 82:
            return [Color(hex: 0x4E7188), Color(hex: 0x8DA9BA)]
        case 71, 73, 75, 77, 85, 86:
            return [Color(hex: 0x7D9BAE), Color(hex: 0xC9DCE5)]
        case 95, 96, 99:
            return [Color(hex: 0x4B5D7A), Color(hex: 0x8395AC)]
        default:
            return [Color(hex: 0x5F8199), Color(hex: 0xA8C3D4)]
        }
    }

    var aqiText: String {
        guard aqi > 0 else { return "—" }
        if aqi <= 50 { return "优" }
        if aqi <= 100 { return "良" }
        if aqi <= 150 { return "轻度" }
        if aqi <= 200 { return "中度" }
        return "较差"
    }

    var isIndoorRecommended: Bool {
        precipitationProbability >= 50
            || pm25 >= 75
            || apparentTemperature < 8
            || apparentTemperature > 30
            || windSpeed >= 30
    }

    var recommendationReason: String {
        if precipitationProbability >= 50 { return "有降水可能" }
        if pm25 >= 75 { return "空气质量一般" }
        if apparentTemperature < 8 { return "体感偏凉" }
        if apparentTemperature > 30 { return "体感偏热" }
        if windSpeed >= 30 { return "风有点大" }
        return "天气不错"
    }

    var dailyAdvice: String {
        if [71, 73, 75, 77, 85, 86].contains(weatherCode) {
            return "有雪，路上慢一点，注意防滑"
        }
        if precipitationProbability >= 50
            || [61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99].contains(weatherCode) {
            return "可能会下雨，出门记得带伞"
        }
        if pm25 >= 75 {
            return "空气一般，今天少在外面久留"
        }
        if apparentTemperature < 8 {
            return "体感偏凉，出门多穿一件"
        }
        if apparentTemperature > 30 {
            return "有点热，记得多喝水"
        }
        if windSpeed >= 30 {
            return "风有点大，路上慢一点"
        }
        if uvIndex >= 6 {
            return "紫外线有点强，记得防晒"
        }
        return "天气不错，适合慢慢走一段"
    }

    var weatherNote: String {
        "体感 \(Int(apparentTemperature.rounded()))° · 风速 \(Int(windSpeed.rounded())) km/h"
    }

    var updatedTimeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: updatedAt)
    }
}
