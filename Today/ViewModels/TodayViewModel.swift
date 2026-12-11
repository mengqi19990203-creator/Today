import Combine
import CoreLocation
import Foundation

@MainActor
final class TodayViewModel: ObservableObject {
    @Published var weather: WeatherSnapshot = .mock
    @Published var isWorkoutDone: Bool = false
    @Published var checkedIn: Bool = false
    @Published var streak: Int = 0
    @Published var isRefreshing: Bool = false
    @Published var hasLoaded: Bool = false
    @Published var toast: String?
    @Published private(set) var locationState: LocationService.State = .idle
    @Published private(set) var selectedCity: City?
    @Published private(set) var workoutRecords: [WorkoutRecord] = []

    private let weatherService = WeatherService()
    private let geocodingService = GeocodingService()
    private let locationService = LocationService()
    private let learning: LearningStore?
    private let defaults = UserDefaults.standard
    private var currentCoordinate: CLLocationCoordinate2D?
    private var lastLocationName: String?
    private var learningObserver: AnyCancellable?

    private let selectedCityKey = "dailyBloomSelectedCity"
    private static let workoutCacheKey = "dailyBloomWorkoutHistory"

    init(learning: LearningStore? = nil) {
        self.learning = learning
        if let data = defaults.data(forKey: selectedCityKey),
           let city = try? JSONDecoder().decode(City.self, from: data) {
            selectedCity = city
            weather.city = city.displayName
        }
        restoreWorkoutCache()

        if ProcessInfo.processInfo.arguments.contains("--workout-demo-history") {
            seedDemoWorkoutHistory()
        }

        refreshLocalProgress()

        learningObserver = learning?.objectWillChange.sink { [weak self] _ in
            Task { @MainActor in
                self?.refreshLocalProgress()
            }
        }
    }

    var todayKey: String { Self.dayString() }

    var learnedToday: Int { learning?.learnedCount ?? 0 }

    var dailyGoal: Int { learning?.goal ?? 15 }

    var wordProgress: Double {
        guard dailyGoal > 0 else { return 0 }
        return min(1, Double(learnedToday) / Double(dailyGoal))
    }

    var completionText: String {
        let learned = learnedToday >= dailyGoal ? "单词完成" : "单词 \(learnedToday)/\(dailyGoal)"
        let workout = isWorkoutDone ? "运动完成" : "运动待完成"
        return "\(learned) · \(workout)"
    }

    var completionCount: Int {
        if checkedIn { return 3 }
        var count = 0
        if learnedToday > 0 { count += 1 }
        if isWorkoutDone { count += 1 }
        return min(count, 3)
    }

    var streakText: String {
        streak > 0 ? "连续 \(streak) 天" : "今天开始"
    }

    var todayWorkoutRecord: WorkoutRecord? {
        workoutRecord(for: todayKey)
    }

    var weekWorkoutStatuses: [WorkoutDayStatus] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        return (0..<7).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else {
                return nil
            }
            let day = Self.dayString(for: date)
            return WorkoutDayStatus(
                day: day,
                date: date,
                record: workoutRecord(for: day)
            )
        }
    }

    var weekWorkoutDays: Int {
        weekWorkoutStatuses.filter { $0.record != nil }.count
    }

    var weekWorkoutMinutes: Int {
        weekWorkoutStatuses.compactMap { $0.record?.minutes }.reduce(0, +)
    }

    var workoutStreak: Int {
        let calendar = Calendar.current
        var cursor = calendar.startOfDay(for: Date())

        if workoutRecord(for: Self.dayString(for: cursor)) == nil {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                return 0
            }
            cursor = yesterday
        }

        var streak = 0
        while streak < 366, workoutRecord(for: Self.dayString(for: cursor)) != nil {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previous
        }
        return streak
    }

    func workoutRecord(for day: String) -> WorkoutRecord? {
        workoutRecords.first { $0.day == day }
    }

    var needsManualCity: Bool {
        guard selectedCity == nil else { return false }
        switch locationState {
        case .denied, .failed:
            return true
        default:
            return false
        }
    }

    func refresh(force: Bool = false) async {
        guard !isRefreshing else { return }
        guard force || !hasLoaded else { return }

        isRefreshing = true
        defer { isRefreshing = false }

        await updateWeather()
        await learning?.load()
        refreshLocalProgress()
        hasLoaded = true
    }

    func selectCity(_ city: City) {
        selectedCity = city
        currentCoordinate = nil
        lastLocationName = nil
        weather.city = city.displayName

        if let data = try? JSONEncoder().encode(city) {
            defaults.set(data, forKey: selectedCityKey)
        }

        Task { await refresh(force: true) }
    }

    @discardableResult
    func useCurrentLocation() async -> Bool {
        selectedCity = nil
        defaults.removeObject(forKey: selectedCityKey)
        currentCoordinate = nil
        lastLocationName = nil
        locationState = .requesting

        guard let coordinate = await locationService.requestLocation() else {
            switch locationService.state {
            case .denied, .failed:
                locationState = locationService.state
            default:
                locationState = .failed("没有拿到定位")
            }
            return false
        }

        currentCoordinate = coordinate
        locationState = .authorized
        let name = await locationService.displayName(for: coordinate)
        lastLocationName = name

        isRefreshing = true
        await fetchWeather(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            cityName: name
        )
        isRefreshing = false
        return true
    }

    func searchCities(_ query: String) async throws -> [City] {
        try await geocodingService.search(query)
    }

    func markWorkoutDone(plan: WorkoutPlan, minutes: Int) {
        let day = Self.dayString()
        let firstTimeToday = workoutRecord(for: day) == nil
        let record = WorkoutRecord(
            day: day,
            planID: plan.id,
            title: plan.title,
            minutes: max(1, minutes)
        )

        workoutRecords.removeAll { $0.day == day }
        workoutRecords.insert(record, at: 0)
        workoutRecords.sort { $0.day > $1.day }
        saveWorkoutCache()

        refreshLocalProgress()
        flash(firstTimeToday ? "运动打卡完成，今天也很棒" : "又完成一组，好厉害")
    }

    /// 全部在本地结算：学了至少一个词 + 完成运动 = 今天打卡。
    private func refreshLocalProgress() {
        isWorkoutDone = workoutRecord(for: todayKey) != nil

        let learnedDays = learning?.learnedDayKeys ?? []
        checkedIn = learnedDays.contains(todayKey) && isWorkoutDone
        streak = localStreak(learnedDays: learnedDays)
    }

    private func localStreak(learnedDays: Set<String>) -> Int {
        let calendar = Calendar.current
        var cursor = calendar.startOfDay(for: Date())

        func qualifies(_ date: Date) -> Bool {
            let key = Self.dayString(for: date)
            return learnedDays.contains(key) && workoutRecord(for: key) != nil
        }

        if !qualifies(cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                return 0
            }
            cursor = yesterday
        }

        var streak = 0
        while streak < 366, qualifies(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previous
        }
        return streak
    }

    private func updateWeather() async {
        if let city = selectedCity {
            await fetchWeather(
                latitude: city.latitude,
                longitude: city.longitude,
                cityName: city.displayName
            )
            return
        }

        locationState = .requesting

        if let coordinate = await locationService.requestLocation() {
            currentCoordinate = coordinate
            locationState = .authorized
            let name = await locationService.displayName(for: coordinate)
            lastLocationName = name
            await fetchWeather(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                cityName: name
            )
            return
        }

        switch locationService.state {
        case .denied, .failed:
            locationState = locationService.state
        default:
            locationState = .failed("没有拿到定位")
        }

        // 没有定位权限时先用默认城市兜底；用户仍可通过城市选择器手动切换。
        await fetchWeather(
            latitude: City.fallback.latitude,
            longitude: City.fallback.longitude,
            cityName: City.fallback.displayName
        )
    }

    private func fetchWeather(latitude: Double, longitude: Double, cityName: String) async {
        do {
            weather = try await weatherService.fetch(
                latitude: latitude,
                longitude: longitude,
                city: cityName
            )
        } catch {
            flash("天气更新失败，先显示本地缓存")
        }
    }

    private func restoreWorkoutCache() {
        guard
            let data = defaults.data(forKey: Self.workoutCacheKey),
            let cache = try? JSONDecoder().decode(WorkoutCache.self, from: data)
        else {
            return
        }

        workoutRecords = cache.records.sorted { $0.day > $1.day }

        if todayWorkoutRecord != nil {
            isWorkoutDone = true
        }
    }

    /// 仅用于截图 / 回归：铺一批过去几周的训练记录。
    private func seedDemoWorkoutHistory() {
        let calendar = Calendar.current
        let plans = WorkoutPlan.all
        let offsets = [
            0, 1, 3, 5, 8, 10, 12, 15, 18, 20, 23,
            26, 28, 31, 34, 37, 40, 43, 46, 49, 52, 55
        ]

        var seeded: [WorkoutRecord] = []
        for (index, offset) in offsets.enumerated() {
            guard let date = calendar.date(
                byAdding: .day,
                value: -offset,
                to: Date()
            ) else { continue }

            let plan = plans[index % plans.count]
            seeded.append(
                WorkoutRecord(
                    day: Self.dayString(for: date),
                    planID: plan.id,
                    title: plan.title,
                    minutes: max(5, plan.minutes - (index % 4) * 2)
                )
            )
        }

        workoutRecords = seeded.sorted { $0.day > $1.day }
        saveWorkoutCache()
    }

    private func saveWorkoutCache() {
        let cache = WorkoutCache(
            records: workoutRecords,
            pending: [],
            updatedAt: Date()
        )

        guard let data = try? JSONEncoder().encode(cache) else { return }
        defaults.set(data, forKey: Self.workoutCacheKey)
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

    private static func dayString() -> String {
        dayString(for: Date())
    }

    private static func dayString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private struct WorkoutCache: Codable {
        var records: [WorkoutRecord]
        var pending: [WorkoutRecord]
        var updatedAt: Date
    }
}
