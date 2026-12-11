import SwiftUI
import UIKit

struct TodayView: View {
    @ObservedObject var viewModel: TodayViewModel
    @ObservedObject var calendar: CalendarStore
    var onOpenTab: (AppTab) -> Void = { _ in }

    @State private var activeSheet: TodaySheet?
    @State private var didAutoScroll = false
    @State private var isScrolled = false

    private enum TodaySheet: Identifiable {
        case city
        case calendarDay(Date)

        var id: String {
            switch self {
            case .city:
                return "city"
            case .calendarDay(let date):
                return "calendar-\(CalendarDayKey.key(for: date))"
            }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    header
                    if viewModel.needsManualCity {
                        locationBanner
                    }
                    TodayThreeThingsCard(
                        learnedToday: viewModel.learnedToday,
                        dailyGoal: viewModel.dailyGoal,
                        learningProgress: viewModel.wordProgress,
                        learningDone: viewModel.dailyGoal > 0
                            && viewModel.learnedToday >= viewModel.dailyGoal,
                        workoutDone: viewModel.isWorkoutDone,
                        workoutMinutes: viewModel.todayWorkoutRecord?.minutes,
                        calendarRecord: todayCalendarRecord,
                        calendarDone: todayCalendarRecord.isDone,
                        onOpenLearn: {
                            onOpenTab(.learn)
                        },
                        onOpenMove: {
                            onOpenTab(.move)
                        },
                        onOpenCalendar: {
                            activeSheet = .calendarDay(Date())
                        }
                    )
                    WeatherHeroCard(
                        weather: viewModel.weather,
                        isRefreshing: viewModel.isRefreshing,
                        onRefresh: {
                            Task { await viewModel.refresh(force: true) }
                        },
                        onSelectCity: {
                            activeSheet = .city
                        }
                    )
                    WeatherRhythmCard(weather: viewModel.weather)
                        .id("rhythm")
                    CalendarCard(store: calendar) { date in
                        activeSheet = .calendarDay(date)
                    }
                    .id("calendar")
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
            .trackScroll($isScrolled)
            .overlay(alignment: .top) {
                LinearGradient(
                    stops: [
                        .init(color: AppTheme.background, location: 0),
                        .init(color: AppTheme.background, location: 0.52),
                        .init(color: AppTheme.background.opacity(0), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 112)
                .ignoresSafeArea(edges: .top)
                .opacity(isScrolled ? 1 : 0)
                .allowsHitTesting(false)
            }
            .refreshable {
                await viewModel.refresh(force: true)
            }
            .task {
                await viewModel.refresh()
            }
            .onAppear {
                handleLaunchArguments(proxy: proxy)
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .city:
                    CityPickerSheet(viewModel: viewModel)
                case .calendarDay(let date):
                    CalendarDaySheet(store: calendar, date: date)
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = viewModel.toast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(toast)
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.ink.opacity(0.93))
                .clipShape(Capsule())
                .shadow(color: AppTheme.ink.opacity(0.18), radius: 14, x: 0, y: 6)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: viewModel.toast)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(dateLine)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(AppTheme.tertiaryInk)

                Text("早安")
                    .font(.system(size: 31, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.ink)

                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppTheme.coral)
                    Text(viewModel.streakText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.coralDeep)
                    Text("·")
                        .foregroundStyle(AppTheme.tertiaryInk)
                    Text("今天也在慢慢变好")
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryInk)
                }
            }

            Spacer(minLength: 8)

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.coral, AppTheme.butter],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Text("晴")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .frame(width: 48, height: 48)
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: AppTheme.coral.opacity(0.25), radius: 12, x: 0, y: 6)
        }
    }

    private var locationBanner: some View {
        Button {
            activeSheet = .city
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "location.slash.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.coralDeep)
                    .frame(width: 30, height: 30)
                    .background(AppTheme.peach)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("定位未开启")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.ink)
                    Text("手动选一个城市，天气照样能用")
                        .font(.caption2)
                        .foregroundStyle(AppTheme.secondaryInk)
                }

                Spacer(minLength: 4)

                Text("去选择")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.coralDeep)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(AppTheme.coralDeep)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(AppTheme.peachSoft)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(ScaleButtonStyle())
    }

    private var todayCalendarRecord: CalendarDayRecord {
        calendar.record(for: Date())
    }

    private var dateLine: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 · EEEE"
        return formatter.string(from: Date())
    }

    private func handleLaunchArguments(proxy: ScrollViewProxy) {
        guard !didAutoScroll else { return }
        didAutoScroll = true

        let arguments = ProcessInfo.processInfo.arguments

        if let date = calendarDateArgument(arguments) {
            calendar.select(date)
        }

        if arguments.contains("--show-calendar") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.easeInOut(duration: 0.55)) {
                    proxy.scrollTo("calendar", anchor: .top)
                }
            }
        }

        if arguments.contains("--show-weather-rhythm") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                withAnimation(.easeInOut(duration: 0.55)) {
                    proxy.scrollTo("rhythm", anchor: .center)
                }
            }
        }

        if arguments.contains("--show-month-summary") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.easeInOut(duration: 0.55)) {
                    proxy.scrollTo("month-summary", anchor: .center)
                }
            }
        }

        if arguments.contains("--show-calendar-day") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                activeSheet = .calendarDay(calendar.selectedDate)
            }
        }

        if arguments.contains("--city-picker") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                activeSheet = .city
            }
        }
    }

    private func calendarDateArgument(_ arguments: [String]) -> Date? {
        guard let raw = arguments.first(where: { $0.hasPrefix("--calendar-date=") }) else {
            return nil
        }
        let value = String(raw.dropFirst("--calendar-date=".count))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: value)
    }
}

private extension View {
    @ViewBuilder
    func trackScroll(_ isScrolled: Binding<Bool>) -> some View {
        if #available(iOS 18.0, *) {
            onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 14
            } action: { _, scrolled in
                guard scrolled != isScrolled.wrappedValue else { return }
                withAnimation(.easeInOut(duration: 0.18)) {
                    isScrolled.wrappedValue = scrolled
                }
            }
        } else {
            self
        }
    }
}
