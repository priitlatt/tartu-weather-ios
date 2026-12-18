import SwiftUI
import WidgetKit

extension WeatherTimeline: TimelineEntry {}

struct WeatherProvider: TimelineProvider {
    static var sample: WeatherTimeline {
        let now = Date.now
        let data = Data(#"{"time":\#(Int(now.timeIntervalSince1970)),"values":{"temperature":12.5,"wind":3,"relhum":72,"baro":1012}}"#.utf8)
        return WeatherTimeline(date: now,
                               weather: try? JSONDecoder().decode(WeatherData.self, from: data))
    }

    func placeholder(in context: Context) -> WeatherTimeline { Self.sample }

    func getSnapshot(in context: Context, completion: @escaping (WeatherTimeline) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            let weather = try? await WeatherStore().cachedWeather()
            completion(WeatherTimeline(date: .now, weather: weather))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeatherTimeline>) -> Void) {
        Task {
            let now = Date.now
            let entries = await WeatherTimeline.load(store: WeatherStore(), now: now)
            completion(Timeline(entries: entries,
                                policy: .after(now.addingTimeInterval(900))))
        }
    }
}

struct WeatherWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.locale) private var locale
    let entry: WeatherTimeline

    private func reading(_ value: Double?, _ unit: String) -> String {
        guard let value else { return "–" }
        return value.formatted(.number.locale(locale).precision(.fractionLength(0...1))) + " " + unit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Tartu").font(.headline)
                if entry.stale {
                    Spacer()
                    Label("Outdated", systemImage: "exclamationmark.triangle")
                        .font(.caption.bold())
                }
            }
            if let weather = entry.weather {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(reading(weather.temperature, "°C")).font(.title.bold())
                        Label(reading(weather.relativeHumidity, "%"), systemImage: "humidity")
                        Label(reading(weather.windSpeed, "m/s"), systemImage: "wind")
                    }
                    if family == .systemMedium {
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Label(reading(weather.pressure, "hPa"), systemImage: "gauge.medium")
                            Label {
                                Text(weather.time, format: .dateTime.day().month(.twoDigits).hour().minute())
                                    .environment(\.timeZone, TimeZone(identifier: "Europe/Tallinn") ?? .gmt)
                            } icon: {
                                Image(systemName: "clock")
                            }
                        }
                    }
                }
                .font(.subheadline)
            } else {
                Text("No readings available").font(.subheadline).lineLimit(2)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct WeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WeatherTimeline.kind, provider: WeatherProvider()) { entry in
            WeatherWidgetView(entry: entry)
        }
        .configurationDisplayName("Tartu Weather")
        .description("Current readings from the Tartu weather station.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

#Preview(as: .systemSmall) {
    WeatherWidget()
} timeline: {
    WeatherProvider.sample
    WeatherTimeline(date: .now, weather: nil)
}

#Preview(as: .systemMedium) {
    WeatherWidget()
} timeline: {
    WeatherProvider.sample
    WeatherTimeline(date: .now.addingTimeInterval(601), weather: WeatherProvider.sample.weather)
}
