import SwiftUI
import BackgroundTasks

@main
struct TartuWeatherApp: App {
    init() {
        WeatherAlerts.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                #if DEBUG
                .defaultAppStorage(settingsStore)
                #endif
        }
        .backgroundTask(.appRefresh(WeatherAlerts.taskID)) {
            await WeatherAlerts.shared.backgroundRefresh(source: WeatherStore())
        }
    }

    #if DEBUG
    private var settingsStore: UserDefaults {
        guard let suite = ProcessInfo.processInfo.environment["WEATHER_SETTINGS_SUITE"],
              let store = UserDefaults(suiteName: suite) else { return .standard }
        return store
    }
    #endif
}
