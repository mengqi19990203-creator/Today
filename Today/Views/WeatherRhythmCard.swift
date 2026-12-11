import SwiftUI

struct WeatherRhythmCard: View {
    let weather: WeatherSnapshot

    @ViewBuilder
    var body: some View {
        if !weather.hourly.isEmpty {
            content
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            hourlyStrip

            if hasDaylight {
                daylightSection
            }
        }
        .softCard(padding: 16, radius: 22)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text("接下来")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)
                Text("按小时看看今天怎么变")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AppTheme.secondaryInk)
            }

            Spacer(minLength: 4)

            PillLabel(
                text: "\(weather.hourly.count) 小时",
                icon: "clock.fill",
                tint: AppTheme.sky,
                background: AppTheme.skySoft
            )
        }
    }

    private var hourlyStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                ForEach(Array(weather.hourly.enumerated()), id: \.element.id) { index, hour in
                    hourCell(hour, isNow: index == 0)
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func hourCell(_ hour: HourlyWeather, isNow: Bool) -> some View {
        VStack(spacing: 5) {
            Text(isNow ? "现在" : hourText(hour.time))
                .font(.system(size: 9, weight: isNow ? .bold : .semibold, design: .rounded))
                .foregroundStyle(
                    isNow ? AppTheme.coralDeep : AppTheme.secondaryInk
                )

            Image(systemName: hour.symbolName)
                .font(.system(size: 16, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(hourTint(for: hour.weatherCode))
                .frame(height: 20)

            Text("\(Int(hour.temperature.rounded()))°")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.ink)

            HStack(spacing: 1) {
                if hour.precipitationProbability >= 30 {
                    Image(systemName: "drop.fill")
                        .font(.system(size: 6, weight: .bold))
                    Text("\(hour.precipitationProbability)%")
                        .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                }
            }
            .foregroundStyle(AppTheme.sky)
            .frame(height: 10)
        }
        .frame(width: 46)
        .padding(.vertical, 8)
        .background(isNow ? AppTheme.peachSoft : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(isNow ? "现在" : hourText(hour.time))，\(hour.conditionText)，\(Int(hour.temperature.rounded())) 度，降水 \(hour.precipitationProbability)%"
        )
    }

    // MARK: - 日出日落

    private var hasDaylight: Bool {
        guard let sunrise = weather.sunrise, let sunset = weather.sunset else {
            return false
        }
        return sunset > sunrise
    }

    private var daylightSection: some View {
        VStack(spacing: 7) {
            GeometryReader { geometry in
                let size = geometry.size

                ZStack {
                    arcPath(progress: 1, in: size)
                        .stroke(
                            AppTheme.peach.opacity(0.85),
                            style: StrokeStyle(
                                lineWidth: 2,
                                lineCap: .round,
                                dash: [3, 4]
                            )
                        )

                    arcPath(progress: daylightProgress, in: size)
                        .stroke(
                            LinearGradient(
                                colors: [AppTheme.butter, AppTheme.coral],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(
                                lineWidth: 3,
                                lineCap: .round
                            )
                        )

                    ZStack {
                        Circle()
                            .fill(isNight ? Color(hex: 0x8B7BB5) : AppTheme.butter)
                            .frame(width: 12, height: 12)
                            .shadow(
                                color: (isNight ? Color(hex: 0x8B7BB5) : AppTheme.butter)
                                    .opacity(0.35),
                                radius: 5
                            )

                        Image(systemName: isNight ? "moon.fill" : "sun.max.fill")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .position(arcPoint(in: size, progress: daylightProgress))
                }
            }
            .frame(height: 62)

            HStack(spacing: 6) {
                Label(
                    "日出 \(timeText(weather.sunrise))",
                    systemImage: "sunrise.fill"
                )
                .foregroundStyle(AppTheme.butter)

                Spacer(minLength: 4)

                Text(daylightSummary)
                    .foregroundStyle(AppTheme.tertiaryInk)

                Spacer(minLength: 4)

                Label(
                    "日落 \(timeText(weather.sunset))",
                    systemImage: "sunset.fill"
                )
                .foregroundStyle(AppTheme.coral)
            }
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.78)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "日出 \(timeText(weather.sunrise))，日落 \(timeText(weather.sunset))，\(daylightSummary)"
        )
    }

    private var daylightProgress: Double {
        guard let sunrise = weather.sunrise, let sunset = weather.sunset,
              sunset > sunrise else {
            return 0
        }
        let ratio = Date().timeIntervalSince(sunrise)
            / sunset.timeIntervalSince(sunrise)
        return min(max(ratio, 0), 1)
    }

    private var isNight: Bool {
        guard let sunset = weather.sunset else { return false }
        return Date() >= sunset
    }

    private var daylightSummary: String {
        guard let sunrise = weather.sunrise, let sunset = weather.sunset else {
            return ""
        }
        let seconds = max(0, Int(sunset.timeIntervalSince(sunrise)))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if isNight, let tomorrow = weather.tomorrowSunrise {
            return "日照 \(hours) 小时 \(minutes) 分 · 明天日出 \(timeText(tomorrow))"
        }
        return "日照 \(hours) 小时 \(minutes) 分"
    }

    private func arcPath(progress: Double, in size: CGSize) -> Path {
        var path = Path()
        let clamped = min(max(progress, 0), 1)
        guard clamped > 0 else { return path }

        let center = arcCenter(in: size)
        let radius = arcRadius(in: size)
        let steps = 60

        for index in 0...steps {
            let angle = Double.pi + Double.pi * clamped
                * Double(index) / Double(steps)
            let point = CGPoint(
                x: center.x + radius * cos(angle),
                y: center.y + radius * sin(angle)
            )
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }

    private func arcPoint(in size: CGSize, progress: Double) -> CGPoint {
        let clamped = min(max(progress, 0), 1)
        let center = arcCenter(in: size)
        let radius = arcRadius(in: size)
        let angle = Double.pi + Double.pi * clamped
        return CGPoint(
            x: center.x + radius * cos(angle),
            y: center.y + radius * sin(angle)
        )
    }

    private func arcCenter(in size: CGSize) -> CGPoint {
        CGPoint(x: size.width / 2, y: size.height - 8)
    }

    private func arcRadius(in size: CGSize) -> CGFloat {
        min(size.width / 2 - 26, size.height - 18)
    }

    // MARK: - 格式

    private var timeZone: TimeZone {
        guard let identifier = weather.timeZoneIdentifier,
              let zone = TimeZone(identifier: identifier) else {
            return .current
        }
        return zone
    }

    private func hourText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = timeZone
        formatter.dateFormat = "H时"
        return formatter.string(from: date)
    }

    private func timeText(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func hourTint(for code: Int) -> Color {
        switch code {
        case 0, 1:
            return Color(hex: 0xD99A3D)
        case 2, 3, 45, 48:
            return AppTheme.sky
        case 71, 73, 75, 77, 85, 86:
            return Color(hex: 0x86A9BE)
        case 95, 96, 99:
            return Color(hex: 0x7C6BA8)
        default:
            return AppTheme.sky
        }
    }
}
