import Foundation

struct BackendClient {
    enum ClientError: Error {
        case badURL
        case badResponse
        case http(status: Int, detail: String?)
        case transport
    }

    private let baseURL: URL
    private let deviceID: String
    private let session: URLSession

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let override = arguments
            .first(where: { $0.hasPrefix("--backend-url=") })
            .map { String($0.dropFirst("--backend-url=".count)) }
        let configured = Bundle.main.object(forInfoDictionaryKey: "TodayAPIBaseURL") as? String

        self.baseURL = URL(string: override ?? configured ?? "http://localhost:8000")
            ?? URL(string: "http://localhost:8000")!
        self.deviceID = Self.loadOrCreateDeviceID()

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 4
        configuration.timeoutIntervalForResource = 8
        self.session = URLSession(configuration: configuration)
    }

    func fetchToday(day: String) async throws -> DailyPayload {
        let data = try await send("/api/v1/today?day=\(day)", method: "GET")
        return try Self.decoder.decode(DailyPayload.self, from: data)
    }

    func review(wordID: String, day: String) async throws {
        let escapedID = wordID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? wordID
        _ = try await send("/api/v1/words/\(escapedID)/review?day=\(day)", method: "POST")
    }

    func learnSentence(sentenceID: String, day: String) async throws {
        let escapedID = sentenceID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sentenceID
        _ = try await send("/api/v1/sentences/\(escapedID)/learn?day=\(day)", method: "POST")
    }

    func fetchLearnedToday(day: String) async throws -> LearnedTodayPayload {
        let data = try await send("/api/v1/today/learned?day=\(day)", method: "GET")
        return try Self.decoder.decode(LearnedTodayPayload.self, from: data)
    }

    func fetchStudyPlan() async throws -> StudyPlan {
        let data = try await send("/api/v1/study-plan", method: "GET")
        return try Self.decoder.decode(StudyPlan.self, from: data)
    }

    func updateStudyPlan(wordGoal: Int, sentenceGoal: Int) async throws -> StudyPlan {
        let body = try JSONEncoder().encode([
            "word_goal": wordGoal,
            "sentence_goal": sentenceGoal
        ])
        let data = try await send(
            "/api/v1/study-plan",
            method: "PATCH",
            body: body
        )
        return try Self.decoder.decode(StudyPlan.self, from: data)
    }

    func completeWorkout(planID: String, day: String, minutes: Int) async throws {
        let escapedID = planID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? planID
        let body = try JSONEncoder().encode(["minutes": max(0, minutes)])
        _ = try await send(
            "/api/v1/workouts/\(escapedID)/complete?day=\(day)",
            method: "POST",
            body: body
        )
    }

    func fetchWorkoutHistory(limit: Int = 21) async throws -> WorkoutHistoryPayload {
        let data = try await send("/api/v1/workouts?limit=\(limit)", method: "GET")
        return try Self.decoder.decode(WorkoutHistoryPayload.self, from: data)
    }

    func checkIn(day: String) async throws {
        _ = try await send("/api/v1/checkins?day=\(day)", method: "POST")
    }

    func fetchMe() async throws -> MeInfo {
        let data = try await send("/api/v1/me", method: "GET")
        return try Self.decoder.decode(MeInfo.self, from: data)
    }

    func updateMe(displayName: String) async throws -> MeInfo {
        let body = try JSONEncoder().encode(["display_name": displayName])
        let data = try await send("/api/v1/me", method: "PATCH", body: body)
        return try Self.decoder.decode(MeInfo.self, from: data)
    }

    private func send(_ path: String, method: String, body: Data? = nil) async throws -> Data {
        let root = baseURL.absoluteString.hasSuffix("/")
            ? String(baseURL.absoluteString.dropLast())
            : baseURL.absoluteString

        guard let url = URL(string: root + path) else {
            throw ClientError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(deviceID, forHTTPHeaderField: "X-Device-ID")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ClientError.transport
        }

        guard let http = response as? HTTPURLResponse else {
            throw ClientError.badResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? Self.decoder.decode(ErrorBody.self, from: data))?.detail
            throw ClientError.http(status: http.statusCode, detail: detail)
        }

        return data
    }

    private struct ErrorBody: Decodable {
        let detail: String?
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    private static func loadOrCreateDeviceID() -> String {
        let key = "dailyBloomDeviceID"
        if let existing = UserDefaults.standard.string(forKey: key) {
            return existing
        }

        let identifier = UUID().uuidString
        UserDefaults.standard.set(identifier, forKey: key)
        return identifier
    }
}
