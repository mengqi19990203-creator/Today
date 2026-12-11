import SwiftUI

struct WeatherHeroCard: View {
    let weather: WeatherSnapshot
    let isRefreshing: Bool
    let onRefresh: () -> Void
    let onSelectCity: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button(action: onSelectCity) {
                    HStack(spacing: 5) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text(weather.city)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7, weight: .bold))
                            .opacity(0.7)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Button(action: onRefresh) {
                    HStack(spacing: 5) {
                        if isRefreshing {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.white)
                                .scaleEffect(0.55)
                                .frame(width: 10, height: 10)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 9, weight: .bold))
                        }
                        Text("更新 \(weather.updatedTimeText)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.14))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.white.opacity(0.9))

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(Int(weather.temperature.rounded()))°")
                        .font(.system(size: 62, weight: .light, design: .rounded))
                        .foregroundStyle(.white)
                    Text("\(weather.conditionText) · 体感 \(Int(weather.apparentTemperature.rounded()))°")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.86))
                    Text("最高 \(Int(weather.high.rounded()))° · 最低 \(Int(weather.low.rounded()))°")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.72))
                }

                Spacer(minLength: 8)

                Image(systemName: weather.symbolName)
                    .font(.system(size: 58, weight: .light))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.12), radius: 10, x: 0, y: 6)
                    .opacity(isRefreshing ? 0.55 : 1)
                    .animation(.easeInOut(duration: 0.25), value: isRefreshing)
            }

            HStack(spacing: 8) {
                WeatherMetric(
                    icon: "drop.fill",
                    title: "降水",
                    value: "\(weather.precipitationProbability)%"
                )
                WeatherMetric(
                    icon: "leaf.fill",
                    title: "空气",
                    value: weather.aqiText
                )
                WeatherMetric(
                    icon: "wind",
                    title: "风速",
                    value: "\(Int(weather.windSpeed.rounded())) km/h"
                )
            }

            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                Text(weather.dailyAdvice)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.white.opacity(0.13))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .padding(18)
        .background(
            ZStack {
                LinearGradient(
                    colors: weather.gradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(.white.opacity(0.09))
                    .frame(width: 210, height: 210)
                    .offset(x: 120, y: -80)
                Circle()
                    .fill(.white.opacity(0.06))
                    .frame(width: 160, height: 160)
                    .offset(x: -130, y: 100)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(
            color: (weather.gradientColors.first ?? AppTheme.sky).opacity(0.32),
            radius: 22,
            x: 0,
            y: 12
        )
    }
}

private struct WeatherMetric: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .semibold))
                .opacity(0.8)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 8, weight: .medium))
                    .opacity(0.65)
                Text(value)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
