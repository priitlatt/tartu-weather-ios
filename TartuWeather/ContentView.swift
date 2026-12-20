import WidgetKit
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var systemLocale
    @AppStorage("appearance") private var appearance = AppAppearance.system
    @AppStorage("language") private var language = AppLanguage.system
    @State private var showingSettings = false
    @State private var weather: WeatherData?
    @State private var isLoading = false
    @State private var refreshFailed = false
    @State private var cameraRefreshID = 0
    private let source: any WeatherSource

    init(source: any WeatherSource = WeatherStore()) {
        #if DEBUG
        if let scenario = ProcessInfo.processInfo.environment["WEATHER_UI_SCENARIO"] {
            self.source = PreviewWeatherSource(scenario)
            return
        }
        #endif
        self.source = source
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Text("Tartu Weather")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button {
                        showingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                            .labelStyle(.iconOnly)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("openSettings")
                }

                if let weather {
                    WeatherReadings(weather: weather)
                        .environment(\.timeZone, SunTimes.stationZone)
                    if let series = weather.series {
                        WeatherCharts(series: series)
                            .environment(\.timeZone, SunTimes.stationZone)
                    }
                } else if !refreshFailed {
                    ProgressView("Loading weather…")
                }

                if refreshFailed {
                    VStack(spacing: 12) {
                        if weather == nil {
                            Text("Couldn’t load the weather.")
                        } else {
                            Text("Refresh failed. Showing the last available readings.")
                        }
                        Button("Try again") {
                            Task { await refresh() }
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("retry")
                    }
                    .multilineTextAlignment(.center)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("refreshError")
                }

                CameraView(refreshID: cameraRefreshID)

                if let stationURL = URL(string: "https://meteo.physic.ut.ee/") {
                    Link(destination: stationURL) {
                        Label("University of Tartu Weather Station", systemImage: "arrow.up.right.square")
                    }
                    .accessibilityIdentifier("weatherStationLink")
                }
            }
            .padding()
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $showingSettings) {
            SettingsView(appearance: $appearance, language: $language)
                .environment(\.locale, language.locale(system: systemLocale))
        }
        .environment(\.locale, language.locale(system: systemLocale))
        .preferredColorScheme(appearance.colorScheme)
        .refreshable {
            cameraRefreshID += 1
            await refresh()
        }
        .task(id: scenePhase) {
            if scenePhase == .active {
                await refresh()
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active {
                await WeatherAlerts.shared.checkPermission()
            }
        }
    }

    private func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        refreshFailed = false
        defer { isLoading = false }

        if weather == nil {
            weather = try? await source.cachedWeather()
        }
        do {
            try Task.checkCancellation()
            let observation = try await source.refresh()
            weather = observation
            WidgetCenter.shared.reloadTimelines(ofKind: WeatherTimeline.kind)
            await WeatherAlerts.shared.evaluate(observation, at: .now)
        } catch is CancellationError {
            return
        } catch {
            refreshFailed = true
        }
    }
}

private struct WeatherReadings: View {
    let weather: WeatherData
    @Environment(\.locale) private var locale
    @State private var now = Date.now

    private var expiry: Date {
        weather.time.addingTimeInterval(weather.maxAge)
    }

    var body: some View {
        VStack(spacing: 10) {
            Text(value(weather.temperature, "°C", digits: 1))
                .font(.largeTitle.bold())
                .foregroundStyle(.tint)
                .accessibilityIdentifier("temperature")

            LabeledContent("Feels like", value: value(weather.feelsLike, "°C", digits: 1))

            LabeledContent("Observed") {
                Text(weather.time, format: .dateTime.day().month().hour().minute())
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if weather.isStale(at: now) {
                Label("These readings are out of date.", systemImage: "exclamationmark.triangle")
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("staleWarning")
            }
        }
        .task(id: expiry) {
            now = .now
            while !weather.isStale(at: now) {
                do {
                    try await Task.sleep(for: .seconds(expiry.timeIntervalSince(now) + 0.1))
                } catch {
                    return
                }
                now = .now
            }
        }
        .padding()
        .background(.background, in: .rect(cornerRadius: 20))

        VStack(spacing: 14) {
            LabeledContent("Humidity", value: value(weather.relativeHumidity, "%"))
            Divider()
            LabeledContent("Dew point", value: value(weather.dewPoint, "°C", digits: 1))
            Divider()
            LabeledContent("Pressure", value: value(weather.pressure, "hPa"))
            Divider()
            LabeledContent("Wind speed", value: value(weather.windSpeed, "m/s", digits: 1))
            Divider()
            LabeledContent("Wind direction") {
                HStack {
                    if let direction = weather.windDirection {
                        Image(systemName: "arrow.up")
                            .rotationEffect(.degrees(direction + 180))
                            .accessibilityHidden(true)
                    }
                    Text(value(weather.windDirection, "°"))
                }
            }
            Divider()
            LabeledContent("Solar irradiance", value: value(weather.irradiance, "W/m²", digits: 1))
            if let sun = SunTimes(observation: weather.time) {
                Divider()
                LabeledContent("Sunrise") {
                    Text(sun.sunrise, format: .dateTime.hour().minute())
                }
                Divider()
                LabeledContent("Sunset") {
                    Text(sun.sunset, format: .dateTime.hour().minute())
                }
            }
        }
        .padding()
        .background(.background, in: .rect(cornerRadius: 20))
    }

    private func value(_ reading: Double?, _ unit: String, digits: Int = 0) -> String {
        guard let reading else { return "–" }
        let number = reading.formatted(.number.locale(locale).precision(.fractionLength(digits)))
        return number + (unit == "°" ? "" : "\u{00a0}") + unit
    }
}

#if DEBUG
#Preview {
    ContentView(source: PreviewWeatherSource("fresh"))
}
#endif
