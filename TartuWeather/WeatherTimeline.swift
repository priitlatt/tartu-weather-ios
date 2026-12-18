import Foundation

nonisolated struct WeatherTimeline: Sendable {
    static let kind = "TartuWeather"
    let date: Date
    let weather: WeatherData?

    var thumbnail: WidgetThumbnail?

    var temperatureChart: WeatherChartData? {
        guard let series = weather?.series else { return nil }
        let chart = WeatherChartData(band: series.temperature, step: series.step)
        return chart.samples.isEmpty ? nil : chart
    }

    var stale: Bool { weather?.isStale(at: date) == true }

    static func load(store: WeatherStore, now: Date) async -> [Self] {
        var weather = try? await store.cachedWeather()
        if weather?.isStale(at: now) != false, let latest = try? await store.refresh() {
            weather = latest
        }
        return entries(weather: weather, now: now)
    }

    static func entries(weather: WeatherData?, now: Date) -> [Self] {
        let first = Self(date: now, weather: weather)
        guard let weather, !first.stale else { return [first] }
        // The API considers a reading valid through the final second of max_age.
        let expiry = weather.time.addingTimeInterval(weather.maxAge + 1)
        return [first, Self(date: expiry, weather: weather)]
    }
}
