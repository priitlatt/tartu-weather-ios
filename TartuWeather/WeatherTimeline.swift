import Foundation

nonisolated enum WidgetMetric: String, CaseIterable, Sendable {
    case temperature, precipitation, wind, humidity, pressure, irradiance

    static let key = "widgetMetric"
    static var store: UserDefaults? {
        UserDefaults(suiteName: "group.ee.priitlatt.TartuWeather")
    }

    static func selected(in defaults: UserDefaults? = store) -> Self {
        defaults?.string(forKey: key).flatMap(Self.init(rawValue:)) ?? .temperature
    }

    var title: LocalizedStringResource {
        switch self {
        case .temperature: "Temperature"
        case .precipitation: "Hourly precipitation"
        case .wind: "Wind speed"
        case .humidity: "Humidity"
        case .pressure: "Pressure"
        case .irradiance: "Solar irradiance"
        }
    }

    var unit: String {
        switch self {
        case .temperature: "°C"
        case .precipitation: "mm"
        case .wind: "m/s"
        case .humidity: "%"
        case .pressure: "hPa"
        case .irradiance: "W/m²"
        }
    }

    func chart(for series: WeatherSeries) -> WeatherChartData {
        let band: WeatherSeries.Band
        switch self {
        case .temperature: band = series.temperature
        case .precipitation:
            return WeatherChartData(precipitation: series.hourlyPrecipitation(in: SunTimes.stationZone))
        case .wind: band = series.wind
        case .humidity: band = series.relativeHumidity
        case .pressure: band = series.pressure
        case .irradiance: band = series.irradiance
        }
        return WeatherChartData(band: band, step: series.step)
    }
}

nonisolated struct WeatherTimeline: Sendable {
    static let kind = "TartuWeather"
    let date: Date
    let weather: WeatherData?

    var thumbnail: WidgetThumbnail?

    var metric: WidgetMetric = .temperature

    var chart: WeatherChartData? {
        guard let series = weather?.series else { return nil }
        let chart = metric.chart(for: series)
        return chart.samples.isEmpty && chart.bars.isEmpty ? nil : chart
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
