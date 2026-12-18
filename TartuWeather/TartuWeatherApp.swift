import SwiftUI

@main
struct TartuWeatherApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                #if DEBUG
                .defaultAppStorage(settingsStore)
                #endif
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
