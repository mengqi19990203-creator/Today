import Foundation

struct WeatherService {
    enum ServiceError: Error {
        case badURL
        case badResponse
    }

    func fetch(
        latitude: Double,
        longitude: Double,
        city: String
    ) async throws -> WeatherSnapshot {
        let weather = try await fetchWeather(latitude: latitude, longitude: longitude)
        let air = try? await fetchAirQuality(latitude: latitude, longitude: longitude)

        let offset = weather.utcOffsetSeconds
        let hourly = parsedHours(from: weather, offset: offset)
        let sunrise = weather.daily.sunrise.first.flatMap {
            parseDate($0, offset: offset)
        }
        let sunset = weather.daily.sunset.first.flatMap {
            parseDate($0, offset: offset)
        }
        let tomorrowSunrise: Date? = weather.daily.sunrise.count > 1
            ? parseDate(weather.daily.sunrise[1], offset: offset)
            : nil

        return WeatherSnapshot(
            city: city,
            temperature: weather.current.temperature,
            apparentTemperature: weather.current.apparentTemperature,
            humidity: weather.current.humidity,
            precipitationProbability: weather.current.precipitationProbability
                ?? weather.daily.precipitation.first
                ?? 0,
            weatherCode: weather.current.weatherCode,
            windSpeed: weather.current.windSpeed,
            uvIndex: weather.current.uvIndex ?? weather.daily.uv.first ?? 0,
            high: weather.daily.high.first ?? weather.current.temperature,
            low: weather.daily.low.first ?? weather.current.temperature,
            pm25: air?.current.pm25 ?? 0,
            aqi: air?.current.aqi ?? 0,
            updatedAt: Date(),
            hourly: hourly,
            sunrise: sunrise,
            sunset: sunset,
            tomorrowSunrise: tomorrowSunrise,
            timeZoneIdentifier: weather.timezone
        )
    }

    private func parsedHours(
        from weather: WeatherResponse,
        offset: Int
    ) -> [HourlyWeather] {
        let count = min(
            weather.hourly.time.count,
            min(
                weather.hourly.temperature.count,
                min(
                    weather.hourly.precipitationProbability.count,
                    weather.hourly.weatherCode.count
                )
            )
        )
        guard count > 0 else { return [] }

        let cutoff = Date().addingTimeInterval(-1_800)
        var result: [HourlyWeather] = []
        result.reserveCapacity(min(count, 12))

        for index in 0..<count {
            guard let time = parseDate(weather.hourly.time[index], offset: offset),
                  time >= cutoff else { continue }

            result.append(
                HourlyWeather(
                    time: time,
                    temperature: weather.hourly.temperature[index],
                    precipitationProbability: weather.hourly.precipitationProbability[index] ?? 0,
                    weatherCode: weather.hourly.weatherCode[index]
                )
            )

            if result.count == 12 { break }
        }
        return result
    }

    private func parseDate(_ raw: String, offset: Int) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm"
        formatter.timeZone = TimeZone(secondsFromGMT: offset)
        return formatter.date(from: raw)
    }

    private func fetchWeather(latitude: Double, longitude: Double) async throws -> WeatherResponse {
        let urlString = "https://api.open-meteo.com/v1/forecast"
            + "?latitude=\(latitude)&longitude=\(longitude)"
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,precipitation_probability,weather_code,wind_speed_10m,uv_index"
            + "&hourly=temperature_2m,precipitation_probability,weather_code"
            + "&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max,sunrise,sunset"
            + "&timezone=auto&forecast_days=2"

        guard let url = URL(string: urlString) else {
            throw ServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw ServiceError.badResponse
        }

        return try JSONDecoder().decode(WeatherResponse.self, from: data)
    }

    private func fetchAirQuality(latitude: Double, longitude: Double) async throws -> AirQualityResponse {
        let urlString = "https://air-quality-api.open-meteo.com/v1/air-quality"
            + "?latitude=\(latitude)&longitude=\(longitude)"
            + "&current=pm2_5,us_aqi&timezone=auto"

        guard let url = URL(string: urlString) else {
            throw ServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw ServiceError.badResponse
        }

        return try JSONDecoder().decode(AirQualityResponse.self, from: data)
    }
}

private struct WeatherResponse: Decodable {
    let current: Current
    let daily: Daily
    let hourly: Hourly
    let utcOffsetSeconds: Int
    let timezone: String?

    enum CodingKeys: String, CodingKey {
        case current
        case daily
        case hourly
        case utcOffsetSeconds = "utc_offset_seconds"
        case timezone
    }

    struct Current: Decodable {
        let temperature: Double
        let apparentTemperature: Double
        let humidity: Int
        let precipitationProbability: Int?
        let weatherCode: Int
        let windSpeed: Double
        let uvIndex: Double?

        enum CodingKeys: String, CodingKey {
            case temperature = "temperature_2m"
            case apparentTemperature = "apparent_temperature"
            case humidity = "relative_humidity_2m"
            case precipitationProbability = "precipitation_probability"
            case weatherCode = "weather_code"
            case windSpeed = "wind_speed_10m"
            case uvIndex = "uv_index"
        }
    }

    struct Daily: Decodable {
        let high: [Double]
        let low: [Double]
        let precipitation: [Int]
        let uv: [Double]
        let sunrise: [String]
        let sunset: [String]

        enum CodingKeys: String, CodingKey {
            case high = "temperature_2m_max"
            case low = "temperature_2m_min"
            case precipitation = "precipitation_probability_max"
            case uv = "uv_index_max"
            case sunrise
            case sunset
        }
    }

    struct Hourly: Decodable {
        let time: [String]
        let temperature: [Double]
        let precipitationProbability: [Int?]
        let weatherCode: [Int]

        enum CodingKeys: String, CodingKey {
            case time
            case temperature = "temperature_2m"
            case precipitationProbability = "precipitation_probability"
            case weatherCode = "weather_code"
        }
    }
}

private struct AirQualityResponse: Decodable {
    let current: Current

    struct Current: Decodable {
        let pm25: Double
        let aqi: Int?

        enum CodingKeys: String, CodingKey {
            case pm25 = "pm2_5"
            case aqi = "us_aqi"
        }
    }
}
