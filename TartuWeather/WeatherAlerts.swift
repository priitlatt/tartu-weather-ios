import BackgroundTasks
import Foundation
import Observation
import OSLog
import UserNotifications

@MainActor
protocol AlertDelivery {
    func allowed(request: Bool) async -> Bool
    func send(_ alert: WeatherAlert, locale: Locale) async throws
    func schedule(_ enabled: Bool)
}

@MainActor
@Observable
final class WeatherAlerts {
    static let taskID = "ee.priitlatt.TartuWeather.alerts"
    static let shared: WeatherAlerts = {
        var defaults = UserDefaults.standard
        var file = URL.applicationSupportDirectory.appending(path: "WeatherAlerts.json")
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["WEATHER_SETTINGS_SUITE"],
           let store = UserDefaults(suiteName: suite) {
            defaults = store
            file = URL.temporaryDirectory.appending(path: "WeatherAlerts-\(suite).json")
        }
        #endif
        return WeatherAlerts(file: file, defaults: defaults, delivery: SystemAlertDelivery())
    }()

    private let file: URL
    private let defaults: UserDefaults
    private let delivery: any AlertDelivery
    private var state: AlertState
    private(set) var blocked = false
    private var requesting = false
    var settings: AlertSettings {
        didSet {
            guard settings != oldValue else { return }
            if settings.coldThreshold != oldValue.coldThreshold { state.cold = nil }
            if settings.windThreshold != oldValue.windThreshold { state.wind = nil }
            state = AlertRules.evaluate(nil, settings: settings, state: state).state
            save()
            if settings.anyEnabled != oldValue.anyEnabled {
                if settings.anyEnabled {
                    Task { await checkPermission(request: true) }
                } else {
                    blocked = false
                    delivery.schedule(false)
                }
            }
        }
    }

    private struct Snapshot: Codable {
        let settings: AlertSettings
        let state: AlertState
    }

    init(file: URL, defaults: UserDefaults = .standard, delivery: any AlertDelivery) {
        self.file = file
        self.defaults = defaults
        self.delivery = delivery
        let saved = (try? Data(contentsOf: file)).flatMap {
            try? JSONDecoder().decode(Snapshot.self, from: $0)
        }
        settings = saved?.settings.clamped() ?? AlertSettings()
        state = saved?.state ?? AlertState()
    }

    private func save() {
        let snapshot = Snapshot(settings: settings, state: state)
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
        } catch {
            Logger().error("Could not save weather alerts: \(error.localizedDescription)")
        }
    }

    func start() {
        if let system = delivery as? SystemAlertDelivery {
            UNUserNotificationCenter.current().delegate = system
        }
    }

    func checkPermission(request: Bool = false) async {
        guard settings.anyEnabled, !requesting else { return }
        requesting = request
        let allowed = await delivery.allowed(request: request)
        if request { requesting = false }
        guard settings.anyEnabled, !requesting else { return }
        blocked = !allowed
        delivery.schedule(allowed)
    }

    func evaluate(_ weather: WeatherData, at now: Date) async {
        guard settings.anyEnabled else { return }
        let result = AlertRules.evaluate(AlertRules.input(from: weather, at: now), settings: settings, state: state)
        guard result.state != state else { return }
        // Commit before suspending so overlapping foreground and background refreshes cannot repeat a crossing.
        state = result.state
        save()
        let current = settings
        guard !result.alerts.isEmpty, await delivery.allowed(request: false) else { return }
        let language = AppLanguage(rawValue: defaults.string(forKey: "language") ?? "") ?? .system
        for alert in result.alerts {
            guard !Task.isCancelled, settings == current else { return }
            try? await delivery.send(alert, locale: language.locale(system: .current))
        }
    }

    func backgroundRefresh(source: any WeatherSource, now: () -> Date = { .now }) async {
        guard settings.anyEnabled else { return }
        await checkPermission()
        guard settings.anyEnabled, !blocked, !Task.isCancelled,
              let weather = try? await source.refresh(), !Task.isCancelled else { return }
        await evaluate(weather, at: now())
    }
}

private final class SystemAlertDelivery: NSObject, AlertDelivery, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    func allowed(request: Bool) async -> Bool {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined where request:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) == true
        default: return false
        }
    }

    func schedule(_ enabled: Bool) {
        guard enabled else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: WeatherAlerts.taskID)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: WeatherAlerts.taskID)
        request.earliestBeginDate = Date.now.addingTimeInterval(15 * 60)
        BGTaskScheduler.shared.submitTaskRequest(request) { error in
            if let error {
                Logger().error("Weather background refresh unavailable: \(error.localizedDescription)")
            }
        }
    }

    func send(_ alert: WeatherAlert, locale: Locale) async throws {
        let content = UNMutableNotificationContent()
        let title: LocalizedStringResource
        let unit: String
        switch alert.kind {
        case .cold:
            title = LocalizedStringResource("Cold alert", locale: locale)
            unit = "°C"
        case .wind:
            title = LocalizedStringResource("Wind gust alert", locale: locale)
            unit = "m/s"
        case .rain:
            title = LocalizedStringResource("Rain alert", locale: locale)
            unit = "mm"
        }
        content.title = String(localized: title)
        let value = alert.value.formatted(.number.precision(.fractionLength(0...3)).locale(locale))
        content.body = "\(value) \(unit)"
        content.sound = .default
        try await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
