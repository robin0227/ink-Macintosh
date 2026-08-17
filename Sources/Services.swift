import Foundation
import AppKit
import EventKit

enum ServiceError: LocalizedError {
    case invalidURL
    case invalidResponse
    case server(String)
    case mqtt(String)
    case usageNotFound
    case codexUnavailable
    case codex(String)
    case reminders(String)
    case homeAssistant(String)
    case http(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "地址无效"
        case .invalidResponse: return "服务器返回无效响应"
        case .server(let message): return "AirPage：\(message)"
        case .mqtt(let message): return "MQTT：\(message)"
        case .usageNotFound: return "官方 Codex 没有返回可用的额度窗口"
        case .codexUnavailable: return "找不到官方 Codex 可执行文件，请先安装 ChatGPT 桌面版或 Codex CLI"
        case .codex(let message): return "Codex：\(message)"
        case .reminders(let message): return "提醒事项：\(message)"
        case .homeAssistant(let message): return "Home Assistant：\(message)"
        case .http(let status, let message): return "AirPage HTTP \(status)：\(message)"
        }
    }
}

final class WeatherService {
    static let shared = WeatherService()

    private struct GeocodingResponse: Decodable {
        struct Result: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
            let country: String?
            let admin1: String?
        }
        let results: [Result]?
    }

    private struct ForecastResponse: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double?
            let apparent_temperature: Double?
            let weather_code: Int?
        }
        struct Daily: Decodable {
            let temperature_2m_max: [Double]?
            let temperature_2m_min: [Double]?
        }
        let current: Current?
        let daily: Daily?
    }

    func fetch(query: String) async throws -> WeatherSnapshot {
        var geocoder = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        geocoder.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "zh"),
            URLQueryItem(name: "format", value: "json")
        ]
        let (geoData, geoResponse) = try await URLSession.shared.data(from: geocoder.url!)
        try validate(geoResponse)
        let geocoded = try JSONDecoder().decode(GeocodingResponse.self, from: geoData)
        guard let place = geocoded.results?.first else {
            throw ServiceError.server("找不到“\(query)”")
        }

        var forecast = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        forecast.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)),
            URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "1")
        ]
        let (weatherData, weatherResponse) = try await URLSession.shared.data(from: forecast.url!)
        try validate(weatherResponse)
        let weather = try JSONDecoder().decode(ForecastResponse.self, from: weatherData)
        let current = weather.current
        let daily = weather.daily
        let displayName = [place.admin1, place.name].compactMap { $0 }.joined(separator: " · ")
        return WeatherSnapshot(
            locationName: displayName.isEmpty ? place.name : displayName,
            temperature: current?.temperature_2m,
            apparentTemperature: current?.apparent_temperature,
            high: daily?.temperature_2m_max?.first,
            low: daily?.temperature_2m_min?.first,
            weatherCode: current?.weather_code,
            condition: Self.condition(for: current?.weather_code),
            fetchedAt: .now
        )
    }

    private func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ServiceError.invalidResponse
        }
    }

    static func condition(for code: Int?) -> String {
        guard let code else { return "天气" }
        switch code {
        case 0: return "晴"
        case 1, 2: return "少云"
        case 3: return "阴"
        case 45, 48: return "雾"
        case 51...57: return "毛毛雨"
        case 61...67: return "雨"
        case 71...77: return "雪"
        case 80...82: return "阵雨"
        case 85, 86: return "阵雪"
        case 95: return "雷雨"
        case 96, 99: return "雷暴"
        default: return "天气"
        }
    }
}

struct ReminderListOption: Identifiable, Equatable {
    let id: String
    let title: String
}

struct ReminderFetchResult {
    let lists: [ReminderListOption]
    let titles: [String]

    var text: String {
        titles.isEmpty ? "暂无未完成提醒" : titles.joined(separator: "\n")
    }
}

@MainActor
final class AppleRemindersService {
    static let shared = AppleRemindersService()

    private let eventStore = EKEventStore()

    func fetch(listID: String) async -> Result<ReminderFetchResult, Error> {
        await withCheckedContinuation { continuation in
            requestAccess { [weak self] accessResult in
                guard let self else {
                    continuation.resume(returning: .failure(ServiceError.reminders("读取服务不可用")))
                    return
                }
                switch accessResult {
                case .failure(let error):
                    continuation.resume(returning: .failure(error))
                case .success:
                    self.loadReminders(listID: listID) { result in
                        continuation.resume(returning: result)
                    }
                }
            }
        }
    }

    private func requestAccess(completion: @escaping (Result<Void, Error>) -> Void) {
        let status = EKEventStore.authorizationStatus(for: .reminder)
        if #available(macOS 14.0, *) {
            if status == .fullAccess {
                completion(.success(()))
            } else if status == .notDetermined {
                eventStore.requestFullAccessToReminders { [weak self] granted, error in
                    DispatchQueue.main.async {
                        guard self != nil else { return }
                        if let error {
                            completion(.failure(error))
                        } else if granted {
                            completion(.success(()))
                        } else {
                            completion(.failure(ServiceError.reminders("没有获得访问权限，请在系统设置中允许访问")))
                        }
                    }
                }
            } else {
                completion(.failure(Self.permissionError))
            }
        } else if status == .authorized {
            completion(.success(()))
        } else if status == .notDetermined {
            eventStore.requestAccess(to: .reminder) { [weak self] granted, error in
                DispatchQueue.main.async {
                    guard self != nil else { return }
                    if let error {
                        completion(.failure(error))
                    } else if granted {
                        completion(.success(()))
                    } else {
                        completion(.failure(Self.permissionError))
                    }
                }
            }
        } else {
            completion(.failure(Self.permissionError))
        }
    }

    private func loadReminders(
        listID: String,
        completion: @escaping (Result<ReminderFetchResult, Error>) -> Void
    ) {
        let calendars = eventStore
            .calendars(for: .reminder)
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let lists = calendars.map { ReminderListOption(id: $0.calendarIdentifier, title: $0.title) }
        let selectedCalendars: [EKCalendar]
        if listID.isEmpty {
            selectedCalendars = calendars
        } else {
            let matching = calendars.filter { $0.calendarIdentifier == listID }
            selectedCalendars = matching.isEmpty ? calendars : matching
        }

        let predicate = eventStore.predicateForReminders(in: selectedCalendars)
        eventStore.fetchReminders(matching: predicate) { reminders in
            let titles = (reminders ?? [])
                .filter { !$0.isCompleted }
                .sorted { lhs, rhs in
                    let lhsDue = Self.dueDate(for: lhs)
                    let rhsDue = Self.dueDate(for: rhs)
                    if lhsDue == rhsDue {
                        return (lhs.title ?? "").localizedStandardCompare(rhs.title ?? "") == .orderedAscending
                    }
                    return lhsDue < rhsDue
                }
                .compactMap { reminder in
                    let title = (reminder.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    return title.isEmpty ? nil : title
                }
            DispatchQueue.main.async {
                completion(.success(ReminderFetchResult(lists: lists, titles: titles)))
            }
        }
    }

    private static func dueDate(for reminder: EKReminder) -> Date {
        guard let components = reminder.dueDateComponents else { return .distantFuture }
        return Calendar.current.date(from: components) ?? .distantFuture
    }

    private static var permissionError: ServiceError {
        .reminders("请到系统设置 > 隐私与安全性 > 提醒事项，允许 ink Macintosh 访问")
    }
}

final class AirPageService {
    static let shared = AirPageService()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    func uploadAndPush(_ imageData: Data, config: DeviceConfig) async throws {
        try await uploadImage(imageData, config: config)
        try await notifyRefresh(config: config)
    }

    func uploadImage(_ imageData: Data, config: DeviceConfig) async throws {
        guard config.id.count == 16 else { throw ServiceError.server("设备 ID 必须是 16 位") }
        guard imageData.count >= 70, imageData[0] == 0x42, imageData[1] == 0x4D else {
            throw ServiceError.server("待推送图片不是有效 BMP")
        }
        let base = config.airPageBaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(base)/api/device/\(config.id)/image") else { throw ServiceError.invalidURL }

        let boundary = "CodexBoard-\(UUID().uuidString)"
        let body = multipartBody(imageData: imageData, boundary: boundary)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(String(body.count), forHTTPHeaderField: "Content-Length")
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        let (responseData, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ServiceError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let responseText = String(data: responseData, encoding: .utf8) ?? ""
            let serverMessage = responseText
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .prefix(240)
            throw ServiceError.http(status: http.statusCode, message: serverMessage.isEmpty ? "服务器拒绝请求" : String(serverMessage))
        }
    }

    func notifyRefresh(config: DeviceConfig) async throws {
        guard config.id.count == 16 else { throw ServiceError.server("设备 ID 必须是 16 位") }
        let topic = "airpage/device/\(config.id)/refresh"
        let payload = "{\"ts\":\(Int(Date().timeIntervalSince1970 * 1000))}"
        try await MQTTWebSocketPublisher.publish(topic: topic, payload: payload, endpoint: config.mqttWebSocketURL)
    }

    func openPairingPage(config: DeviceConfig) {
        guard let url = URL(string: "\(config.airPageBaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/")))/?id=\(config.id)&type=\(config.model)") else { return }
        NSWorkspace.shared.open(url)
    }

    private func multipartBody(imageData: Data, boundary: String) -> Data {
        var body = Data()
        body.appendUTF8("--\(boundary)\r\n")
        body.appendUTF8("Content-Disposition: form-data; name=\"image\"; filename=\"codex-board.bmp\"\r\n")
        body.appendUTF8("Content-Type: image/bmp\r\n\r\n")
        body.append(imageData)
        body.appendUTF8("\r\n--\(boundary)--\r\n")
        return body
    }
}

private enum MQTTWebSocketPublisher {
    private static let responseTimeoutNanoseconds: UInt64 = 8_000_000_000

    static func publish(topic: String, payload: String, endpoint: String) async throws {
        guard let url = URL(string: endpoint) else { throw ServiceError.invalidURL }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 12
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration)
        let socket = session.webSocketTask(with: url, protocols: ["mqtt"])
        socket.resume()
        defer {
            socket.cancel(with: .goingAway, reason: nil)
            session.invalidateAndCancel()
        }

        let clientID = "airpage-web-\(UUID().uuidString.prefix(8))"
        try await socket.send(.data(Data(connectPacket(clientID: String(clientID)))))
        let connack = try await receive(socket)
        try validateConnack(connack)

        let packetIdentifier: UInt16 = 1
        try await socket.send(.data(Data(publishPacket(topic: topic, payload: payload, packetIdentifier: packetIdentifier))))
        let puback = try await receive(socket)
        try validatePuback(puback, packetIdentifier: packetIdentifier)
        try? await socket.send(.data(Data([0xE0, 0x00]))) // DISCONNECT
    }

    private static func receive(_ socket: URLSessionWebSocketTask) async throws -> URLSessionWebSocketTask.Message {
        try await withThrowingTaskGroup(of: URLSessionWebSocketTask.Message.self) { group in
            group.addTask {
                try await socket.receive()
            }
            group.addTask {
                try await Task.sleep(nanoseconds: responseTimeoutNanoseconds)
                throw ServiceError.mqtt("MQTT 响应超时")
            }
            defer { group.cancelAll() }
            guard let message = try await group.next() else {
                throw ServiceError.mqtt("MQTT 没有返回响应")
            }
            return message
        }
    }

    private static func data(from message: URLSessionWebSocketTask.Message) throws -> Data {
        guard case .data(let data) = message else {
            throw ServiceError.mqtt("MQTT 返回了无法识别的消息")
        }
        return data
    }

    private static func validateConnack(_ message: URLSessionWebSocketTask.Message) throws {
        let data = try data(from: message)
        guard data.count >= 4, data[0] == 0x20, data[1] >= 0x02 else {
            throw ServiceError.mqtt("MQTT CONNACK 格式无效")
        }
        guard data[3] == 0x00 else {
            throw ServiceError.mqtt("MQTT 连接被拒绝（代码 \(data[3])）")
        }
    }

    private static func validatePuback(_ message: URLSessionWebSocketTask.Message, packetIdentifier: UInt16) throws {
        let data = try data(from: message)
        guard data.count >= 4, data[0] & 0xF0 == 0x40,
              data[2] == UInt8(packetIdentifier >> 8),
              data[3] == UInt8(packetIdentifier & 0xFF) else {
            throw ServiceError.mqtt("MQTT 没有确认刷新通知")
        }
    }

    private static func connectPacket(clientID: String) -> [UInt8] {
        var variableAndPayload = mqttString("MQTT")
        variableAndPayload.append(0x04) // MQTT 3.1.1
        variableAndPayload.append(0x02) // clean session
        variableAndPayload.append(0x00)
        variableAndPayload.append(0x1e) // keep alive: 30 s
        variableAndPayload.append(contentsOf: mqttString(clientID))
        return packet(header: 0x10, body: variableAndPayload)
    }

    private static func publishPacket(topic: String, payload: String, packetIdentifier: UInt16) -> [UInt8] {
        var body = mqttString(topic)
        body.append(UInt8(packetIdentifier >> 8))
        body.append(UInt8(packetIdentifier & 0xFF))
        body.append(contentsOf: payload.utf8)
        return packet(header: 0x32, body: body) // QoS 1, wait for PUBACK.
    }

    private static func mqttString(_ value: String) -> [UInt8] {
        let bytes = Array(value.utf8)
        return [UInt8((bytes.count >> 8) & 0xff), UInt8(bytes.count & 0xff)] + bytes
    }

    private static func packet(header: UInt8, body: [UInt8]) -> [UInt8] {
        var packet = [header]
        var length = body.count
        repeat {
            var encoded = UInt8(length % 128)
            length /= 128
            if length > 0 { encoded |= 0x80 }
            packet.append(encoded)
        } while length > 0
        packet.append(contentsOf: body)
        return packet
    }
}

enum CodexRateLimitsParser {
    static func parse(data: Data) throws -> UsageSnapshot {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ServiceError.codex("额度响应不是 JSON 对象")
        }
        return try parse(object: object)
    }

    static func parse(object: [String: Any]) throws -> UsageSnapshot {
        let rateLimits = findRateLimits(in: object)
        guard let rateLimits else { throw ServiceError.usageNotFound }

        let primary = window(rateLimits["primary"])
        let secondary = window(rateLimits["secondary"])
        guard primary != nil || secondary != nil else { throw ServiceError.usageNotFound }

        let primaryUsed = primary?.usedPercent
        let secondaryUsed = secondary?.usedPercent
        let creditsObject = rateLimits["credits"] as? [String: Any]
        let balance = number(creditsObject?["balance"])
        let primaryReset = primary.flatMap { window in window.resetsAt.map { Date(timeIntervalSince1970: $0) } }
        let secondaryReset = secondary.flatMap { window in window.resetsAt.map { Date(timeIntervalSince1970: $0) } }
        let resetText = primaryReset.map { "RESET \(DateFormatter.codexReset.string(from: $0))" } ?? "RESET SOON"

        return UsageSnapshot(
            usedPercent: primaryUsed,
            remainingPercent: primaryUsed.map { max(0, 100 - $0) },
            resetText: resetText,
            credits: balance,
            capturedAt: .now,
            source: "Codex app-server",
            primaryWindowMinutes: primary?.windowDurationMins,
            secondaryUsedPercent: secondaryUsed,
            secondaryRemainingPercent: secondaryUsed.map { max(0, 100 - $0) },
            secondaryWindowMinutes: secondary?.windowDurationMins,
            primaryResetAt: primaryReset,
            secondaryResetAt: secondaryReset,
            planType: rateLimits["planType"] as? String,
            hasCredits: creditsObject?["hasCredits"] as? Bool,
            creditsUnlimited: creditsObject?["unlimited"] as? Bool,
            rateLimitReachedType: rateLimits["rateLimitReachedType"] as? String
        )
    }

    private struct Window {
        let usedPercent: Int?
        let windowDurationMins: Int?
        let resetsAt: TimeInterval?
    }

    private static func findRateLimits(in object: [String: Any]) -> [String: Any]? {
        if let direct = object["rateLimits"] as? [String: Any] { return direct }
        guard let grouped = object["rateLimitsByLimitId"] as? [String: Any] else { return nil }
        if let codex = grouped["codex"] as? [String: Any] { return codex }
        return grouped.values.compactMap { $0 as? [String: Any] }.first
    }

    private static func window(_ value: Any?) -> Window? {
        guard let object = value as? [String: Any] else { return nil }
        return Window(
            usedPercent: number(object["usedPercent"]).map { max(0, min(100, Int($0.rounded()))) },
            windowDurationMins: number(object["windowDurationMins"]).map { Int($0.rounded()) },
            resetsAt: number(object["resetsAt"])
        )
    }

    private static func number(_ value: Any?) -> Double? {
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String { return Double(value) }
        return nil
    }
}

@MainActor
final class CodexAppServerClient {
    typealias ResponseCompletion = (Result<[String: Any], Error>) -> Void
    typealias ReadyCompletion = (Result<Void, Error>) -> Void

    private var process: Process?
    private var inputPipe: Pipe?
    private var outputPipe: Pipe?
    private var errorPipe: Pipe?
    private var outputBuffer = Data()
    private var nextRequestID = 1
    private var pending: [Int: ResponseCompletion] = [:]
    private var readyWaiters: [ReadyCompletion] = []
    private var isInitializing = false
    private var isReady = false

    var resolvedExecutablePath: String?
    var onNotification: ((String, [String: Any]) -> Void)?

    func ensureReady(_ completion: @escaping ReadyCompletion) {
        if isReady {
            completion(.success(()))
            return
        }
        readyWaiters.append(completion)
        if isInitializing { return }
        isInitializing = true

        do {
            try launchProcess()
            request(
                method: "initialize",
                params: [
                    "clientInfo": [
                        "name": "ink_macintosh",
                        "title": "ink Macintosh",
                        "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.13"
                    ],
                    "capabilities": ["experimentalApi": true]
                ]
            ) { [weak self] result in
                guard let self else { return }
                switch result {
                case .success:
                    self.sendNotification(method: "initialized", params: [:])
                    self.isReady = true
                    self.isInitializing = false
                    let waiters = self.readyWaiters
                    self.readyWaiters.removeAll()
                    waiters.forEach { $0(.success(())) }
                case .failure(let error):
                    self.finishInitialization(.failure(error))
                }
            }
        } catch {
            finishInitialization(.failure(error))
        }
    }

    func request(method: String, params: [String: Any] = [:], completion: @escaping ResponseCompletion) {
        guard let input = inputPipe?.fileHandleForWriting, process?.isRunning == true else {
            completion(.failure(ServiceError.codex("官方 app-server 未运行")))
            return
        }

        let requestID = nextRequestID
        nextRequestID += 1
        pending[requestID] = completion
        var request: [String: Any] = ["method": method, "id": requestID]
        if !params.isEmpty { request["params"] = params }

        do {
            try write(request, to: input)
        } catch {
            pending.removeValue(forKey: requestID)
            completion(.failure(error))
        }
    }

    func stop() {
        outputPipe?.fileHandleForReading.readabilityHandler = nil
        errorPipe?.fileHandleForReading.readabilityHandler = nil
        inputPipe?.fileHandleForWriting.closeFile()
        if process?.isRunning == true { process?.terminate() }
        process = nil
        inputPipe = nil
        outputPipe = nil
        errorPipe = nil
        outputBuffer.removeAll()
        pending.removeAll()
        readyWaiters.removeAll()
        isInitializing = false
        isReady = false
    }

    private func launchProcess() throws {
        guard let executable = findExecutable() else { throw ServiceError.codexUnavailable }
        let process = Process()
        let input = Pipe()
        let output = Pipe()
        let errors = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["app-server", "--stdio"]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            Task { @MainActor [weak self] in self?.consume(data) }
        }
        errors.fileHandleForReading.readabilityHandler = { handle in _ = handle.availableData }
        process.terminationHandler = { [weak self] _ in
            Task { @MainActor [weak self] in self?.handleTermination() }
        }
        try process.run()
        self.process = process
        self.inputPipe = input
        self.outputPipe = output
        self.errorPipe = errors
        self.resolvedExecutablePath = executable
    }

    private func findExecutable() -> String? {
        var candidates: [String] = []
        if let override = ProcessInfo.processInfo.environment["CODEX_BIN"], !override.isEmpty {
            candidates.append(override)
        }
        if let chatGPT = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.openai.chat") {
            candidates.append(chatGPT.appendingPathComponent("Contents/Resources/codex").path)
        }
        candidates.append(contentsOf: [
            "/Applications/ChatGPT.app/Contents/Resources/codex",
            "/Applications/Codex.app/Contents/Resources/codex",
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex"
        ])
        let pathEntries = ProcessInfo.processInfo.environment["PATH"]?.split(separator: ":").map(String.init) ?? []
        candidates.append(contentsOf: pathEntries.map { "\($0)/codex" })
        return candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) })
    }

    private func write(_ object: [String: Any], to input: FileHandle) throws {
        let data = try JSONSerialization.data(withJSONObject: object, options: [])
        try input.write(contentsOf: data)
        try input.write(contentsOf: Data([0x0a]))
    }

    private func sendNotification(method: String, params: [String: Any]) {
        guard let input = inputPipe?.fileHandleForWriting else { return }
        try? write(["method": method, "params": params], to: input)
    }

    private func consume(_ data: Data) {
        outputBuffer.append(data)
        while let newline = outputBuffer.firstIndex(of: 0x0a) {
            let line = outputBuffer.subdata(in: 0..<newline)
            outputBuffer.removeSubrange(0...newline)
            guard !line.isEmpty, let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            handle(object)
        }
    }

    private func handle(_ object: [String: Any]) {
        if let id = object["id"] as? NSNumber {
            let requestID = id.intValue
            guard let completion = pending.removeValue(forKey: requestID) else { return }
            if let error = object["error"] as? [String: Any] {
                let message = error["message"] as? String ?? "未知 RPC 错误"
                completion(.failure(ServiceError.codex(message)))
            } else {
                completion(.success(object["result"] as? [String: Any] ?? [:]))
            }
            return
        }

        if let method = object["method"] as? String {
            onNotification?(method, object["params"] as? [String: Any] ?? [:])
        }
    }

    private func finishInitialization(_ result: Result<Void, Error>) {
        isInitializing = false
        let waiters = readyWaiters
        readyWaiters.removeAll()
        waiters.forEach { $0(result) }
    }

    private func handleTermination() {
        guard process != nil else { return }
        let error = ServiceError.codex("官方 app-server 已退出")
        let callbacks = pending.values
        pending.removeAll()
        callbacks.forEach { $0(.failure(error)) }
        if isInitializing { finishInitialization(.failure(error)) }
        process = nil
        inputPipe = nil
        outputPipe = nil
        errorPipe = nil
        isReady = false
        isInitializing = false
    }
}

@MainActor
final class CodexAppServerController: ObservableObject {
    @Published var isLoading = false
    @Published var lastMessage = "官方 Codex app-server 尚未连接"
    @Published var accountEmail = ""
    @Published var planType = ""
    @Published var executablePath = ""

    private let client = CodexAppServerClient()
    private var loginCompletion: ((Result<UsageSnapshot, Error>) -> Void)?

    init() {
        client.onNotification = { [weak self] method, params in
            self?.handleNotification(method: method, params: params)
        }
    }

    func startLogin(completion: @escaping (Result<UsageSnapshot, Error>) -> Void) {
        loginCompletion = completion
        isLoading = true
        lastMessage = "正在启动官方 Codex 登录…"
        client.ensureReady { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                self.finishLogin(.failure(error))
            case .success:
                self.executablePath = self.client.resolvedExecutablePath ?? ""
                self.client.request(method: "account/login/start", params: ["type": "chatgpt"]) { [weak self] response in
                    guard let self else { return }
                    switch response {
                    case .failure(let error):
                        self.finishLogin(.failure(error))
                    case .success(let result):
                        guard let authURLString = result["authUrl"] as? String,
                              let authURL = URL(string: authURLString) else {
                            self.finishLogin(.failure(ServiceError.codex("官方登录没有返回授权地址")))
                            return
                        }
                        self.isLoading = false
                        self.lastMessage = "已打开官方浏览器，请完成 ChatGPT 登录；完成后会自动读取额度。"
                        NSWorkspace.shared.open(authURL)
                    }
                }
            }
        }
    }

    func refreshUsage(completion: @escaping (Result<UsageSnapshot, Error>) -> Void) {
        isLoading = true
        lastMessage = "正在读取官方 Codex 用量…"
        client.ensureReady { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error): self.finishRefresh(.failure(error), completion: completion)
            case .success:
                self.executablePath = self.client.resolvedExecutablePath ?? ""
                self.client.request(method: "account/read", params: ["refreshToken": true]) { [weak self] accountResult in
                    guard let self else { return }
                    switch accountResult {
                    case .failure(let error):
                        self.finishRefresh(.failure(error), completion: completion)
                    case .success(let account):
                        self.updateAccount(account)
                        self.client.request(method: "account/rateLimits/read") { [weak self] rateResult in
                            guard let self else { return }
                            switch rateResult {
                            case .failure(let error):
                                self.finishRefresh(.failure(error), completion: completion)
                            case .success(let object):
                                do {
                                    let snapshot = try CodexRateLimitsParser.parse(object: object)
                                    self.isLoading = false
                                    self.lastMessage = "已读取官方额度 · \(snapshot.windowSummary)"
                                    completion(.success(snapshot))
                                } catch {
                                    self.finishRefresh(.failure(error), completion: completion)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func stop() {
        client.stop()
    }

    private func updateAccount(_ object: [String: Any]) {
        guard let account = object["account"] as? [String: Any] else { return }
        accountEmail = account["email"] as? String ?? ""
        planType = account["planType"] as? String ?? ""
    }

    private func handleNotification(method: String, params: [String: Any]) {
        switch method {
        case "account/updated":
            if let plan = params["planType"] as? String { planType = plan }
        case "account/login/completed":
            let success = params["success"] as? Bool ?? false
            if success {
                lastMessage = "登录成功，正在读取官方额度…"
                if let completion = loginCompletion {
                    loginCompletion = nil
                    refreshUsage(completion: completion)
                } else {
                    refreshUsage { _ in }
                }
            } else {
                let message = params["error"] as? String ?? "官方登录未完成"
                finishLogin(.failure(ServiceError.codex(message)))
            }
        default:
            break
        }
    }

    private func finishLogin(_ result: Result<UsageSnapshot, Error>) {
        isLoading = false
        switch result {
        case .success: lastMessage = "官方登录完成"
        case .failure(let error): lastMessage = error.localizedDescription
        }
        let completion = loginCompletion
        loginCompletion = nil
        completion?(result)
    }

    private func finishRefresh(_ result: Result<UsageSnapshot, Error>, completion: @escaping (Result<UsageSnapshot, Error>) -> Void) {
        isLoading = false
        if case .failure(let error) = result { lastMessage = error.localizedDescription }
        completion(result)
    }
}

private extension DateFormatter {
    static let codexReset: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
}

private extension Data {
    mutating func appendUTF8(_ string: String) {
        append(contentsOf: string.utf8)
    }
}

struct HAEntityState: Decodable {
    let entity_id: String
    let state: String
    let attributes: [String: AnyDecodable]?
    let last_changed: String?
    let last_updated: String?
}

struct AnyDecodable: Decodable {
    let value: Any

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            value = string
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let dict = try? container.decode([String: AnyDecodable].self) {
            value = dict
        } else if let array = try? container.decode([AnyDecodable].self) {
            value = array
        } else {
            value = ""
        }
    }
}

final class HomeAssistantService {
    static let shared = HomeAssistantService()

    func testConnection(url: String, token: String) async throws -> String {
        let cleanURL = sanitizeURL(url)
        let data = try await httpGet(url: "\(cleanURL)/api/", token: token, timeout: 8)
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = json["message"] as? String {
            return message
        }
        return "API 运行正常"
    }

    func fetchEntities(url: String, token: String) async throws -> [HAEntityItem] {
        let cleanURL = sanitizeURL(url)
        let data = try await httpGet(url: "\(cleanURL)/api/states", token: token, timeout: 10)
        let rawEntities = try JSONDecoder().decode([HAEntityState].self, from: data)
        return rawEntities.map { entity in
            let friendlyName = (entity.attributes?["friendly_name"]?.value as? String) ?? entity.entity_id
            let unit = entity.attributes?["unit_of_measurement"]?.value as? String
            let devClass = entity.attributes?["device_class"]?.value as? String
            return HAEntityItem(
                id: entity.entity_id,
                name: friendlyName,
                state: entity.state,
                unit: unit,
                deviceClass: devClass
            )
        }
    }

    private func httpGet(url: String, token: String, timeout: Int = 10) async throws -> Data {
        guard let requestURL = URL(string: url) else {
            throw ServiceError.invalidURL
        }
        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = TimeInterval(timeout)
        if !token.isEmpty {
            request.setValue("Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw ServiceError.invalidResponse
            }
            guard httpResponse.statusCode == 200 else {
                if httpResponse.statusCode == 401 {
                    throw ServiceError.homeAssistant("401 未授权，请检查 Long-Lived Access Token")
                }
                throw ServiceError.homeAssistant("HTTP 状态码 \(httpResponse.statusCode)")
            }
            return data
        } catch let err as ServiceError {
            throw err
        } catch {
            return try await executeCurl(url: url, token: token, timeout: timeout)
        }
    }

    private func executeCurl(url: String, token: String, timeout: Int) async throws -> Data {
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                var args = [
                    "-s",
                    "-m", "\(timeout)",
                    "-w", "\n%{http_code}",
                    url
                ]
                if !token.isEmpty {
                    args.append(contentsOf: ["-H", "Authorization: Bearer \(token.trimmingCharacters(in: .whitespacesAndNewlines))"])
                }
                args.append(contentsOf: ["-H", "Content-Type: application/json"])
                process.arguments = args

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                    process.waitUntilExit()

                    let outputData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    guard let outputStr = String(data: outputData, encoding: .utf8) else {
                        continuation.resume(throwing: ServiceError.invalidResponse)
                        return
                    }

                    let components = outputStr.components(separatedBy: "\n")
                    guard let statusCodeStr = components.last?.trimmingCharacters(in: .whitespacesAndNewlines),
                          let statusCode = Int(statusCodeStr) else {
                        continuation.resume(throwing: ServiceError.homeAssistant("无法连接到 \(url)，请检查 IP/端口是否开放"))
                        return
                    }

                    if statusCode == 200 {
                        let jsonText = components.dropLast().joined(separator: "\n")
                        continuation.resume(returning: Data(jsonText.utf8))
                    } else if statusCode == 401 {
                        continuation.resume(throwing: ServiceError.homeAssistant("401 未授权，请检查 Long-Lived Access Token"))
                    } else if statusCode == 0 {
                        continuation.resume(throwing: ServiceError.homeAssistant("无法连接到 \(url)，请检查 IP/端口是否开放"))
                    } else {
                        continuation.resume(throwing: ServiceError.homeAssistant("HTTP 状态码 \(statusCode)"))
                    }
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func fetchSnapshot(config: HomeAssistantConfig) async throws -> HomeAssistantSnapshot {
        guard !config.baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .mock(isConfigured: false)
        }

        let entities = try await fetchEntities(url: config.baseURL, token: config.token)

        func parseDouble(_ text: String) -> Double? {
            let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return Double(clean)
        }

        // Temperature Smart Matching
        var tempValue: Double? = nil
        var tempEntityName: String = "室内温度"
        if !config.temperatureEntityID.isEmpty,
           let entity = entities.first(where: { $0.id == config.temperatureEntityID }),
           let d = parseDouble(entity.state) {
            tempValue = d
            tempEntityName = entity.name
        } else {
            let candidates = entities.compactMap { entity -> (item: HAEntityItem, val: Double, score: Int)? in
                guard entity.id.hasPrefix("sensor."), let val = parseDouble(entity.state) else {
                    return nil
                }
                let idLower = entity.id.lowercased()
                let nameLower = entity.name.lowercased()
                let unit = entity.unit?.lowercased() ?? ""
                let devClass = entity.deviceClass?.lowercased() ?? ""

                var score = 0
                if devClass == "temperature" { score += 60 }
                if unit.contains("°c") || unit.contains("℃") || unit.contains("°f") || unit.contains("°") || unit == "c" { score += 50 }
                if nameLower.contains("温度") || nameLower.contains("气温") { score += 60 }
                if idLower.contains("temperature") || idLower.contains("temp") || idLower.contains("wen_du") || idLower.contains("wendu") { score += 40 }

                if nameLower.contains("房") || nameLower.contains("室") || nameLower.contains("客") || nameLower.contains("卧") || nameLower.contains("家") || nameLower.contains("米家") || nameLower.contains("xiaomi") || nameLower.contains("room") || nameLower.contains("living") || nameLower.contains("indoor") {
                    score += 30
                }
                if idLower.contains("cpu") || idLower.contains("gpu") || idLower.contains("battery") || idLower.contains("disk") || idLower.contains("soc") || idLower.contains("core") || nameLower.contains("电池") || nameLower.contains("cpu") || nameLower.contains("电量") || nameLower.contains("芯片") {
                    score -= 100
                }
                if score > 0 {
                    return (entity, val, score)
                }
                return nil
            }
            if let best = candidates.max(by: { $0.score < $1.score }) {
                tempValue = best.val
                tempEntityName = best.item.name
            }
        }

        // Humidity Smart Matching
        var humValue: Double? = nil
        var humEntityName: String = "相对湿度"
        if !config.humidityEntityID.isEmpty,
           let entity = entities.first(where: { $0.id == config.humidityEntityID }),
           let d = parseDouble(entity.state) {
            humValue = d
            humEntityName = entity.name
        } else {
            let candidates = entities.compactMap { entity -> (item: HAEntityItem, val: Double, score: Int)? in
                guard entity.id.hasPrefix("sensor."), let val = parseDouble(entity.state) else {
                    return nil
                }
                let idLower = entity.id.lowercased()
                let nameLower = entity.name.lowercased()
                let unit = entity.unit?.lowercased() ?? ""
                let devClass = entity.deviceClass?.lowercased() ?? ""

                var score = 0
                if devClass == "humidity" { score += 60 }
                if unit == "%" { score += 40 }
                if nameLower.contains("湿度") { score += 60 }
                if idLower.contains("humidity") || idLower.contains("hum") || idLower.contains("shi_du") || idLower.contains("shidu") { score += 40 }

                if nameLower.contains("房") || nameLower.contains("室") || nameLower.contains("客") || nameLower.contains("卧") || nameLower.contains("家") || nameLower.contains("米家") || nameLower.contains("xiaomi") || nameLower.contains("room") || nameLower.contains("living") || nameLower.contains("indoor") {
                    score += 30
                }
                if idLower.contains("battery") || idLower.contains("power") || nameLower.contains("电量") || nameLower.contains("电池") || nameLower.contains("剩余") {
                    score -= 100
                }
                if score > 0 {
                    return (entity, val, score)
                }
                return nil
            }
            if let best = candidates.max(by: { $0.score < $1.score }) {
                humValue = best.val
                humEntityName = best.item.name
            }
        }

        // Lights
        let lights = entities.filter { $0.id.hasPrefix("light.") }
        let lightsOnCount = lights.filter { $0.state.lowercased() == "on" }.count
        let totalLights = lights.count

        // Custom device items (only populated if user explicitly selected monitored items)
        var items: [HADeviceStatusItem] = []
        if !config.monitoredEntityIDs.isEmpty {
            for id in config.monitoredEntityIDs {
                if let entity = entities.first(where: { $0.id == id }) {
                    items.append(HADeviceStatusItem(
                        name: entity.name,
                        state: entity.displayState,
                        iconType: Self.iconType(for: entity.id)
                    ))
                }
            }
        }

        return HomeAssistantSnapshot(
            temperature: tempValue,
            temperatureName: tempEntityName,
            humidity: humValue,
            humidityName: humEntityName,
            lightsOnCount: lightsOnCount,
            totalLightsCount: totalLights,
            items: items,
            isOnline: true,
            isConfigured: true,
            fetchedAt: .now
        )
    }

    private static func iconType(for entityID: String) -> HADeviceIconType {
        if entityID.hasPrefix("light.") { return .light }
        if entityID.hasPrefix("switch.") { return .switchToggle }
        if entityID.hasPrefix("climate.") { return .climate }
        if entityID.contains("door") || entityID.contains("window") { return .door }
        if entityID.contains("power") || entityID.contains("energy") || entityID.contains("watt") { return .power }
        return .sensor
    }

    private func sanitizeURL(_ raw: String) -> String {
        var url = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if url.hasSuffix("/") {
            url.removeLast()
        }
        if !url.hasPrefix("http://") && !url.hasPrefix("https://") {
            url = "http://\(url)"
        }
        return url
    }
}
