import Charts
import SwiftUI
import WidgetKit

extension WeatherTimeline: TimelineEntry {}

struct WeatherProvider: TimelineProvider {
    static var sample: WeatherTimeline {
        let now = Date.now
        let data = Data(#"{"time":\#(Int(now.timeIntervalSince1970)),"values":{"temperature":12.5,"wind":3,"relhum":72,"baro":1012},"step":10800,"series":{"time":[0,10800,21600,32400,43200,54000,64800,75600,86400],"temperature.mean":[8,6,5,7,10,14,15,13,12.5]}}"#.utf8)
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
            let thumbnail = context.family == .systemLarge ? WidgetThumbnail.read(from: WidgetThumbnail.sharedFile) : nil
            completion(WeatherTimeline(date: .now, weather: weather, thumbnail: thumbnail, metric: .selected()))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeatherTimeline>) -> Void) {
        Task {
            let now = Date.now
            var entries = await WeatherTimeline.load(store: WeatherStore(), now: now)
            let metric = WidgetMetric.selected()
            for index in entries.indices { entries[index].metric = metric }
            if context.family == .systemLarge {
                let thumbnail = WidgetThumbnail.read(from: WidgetThumbnail.sharedFile)
                for index in entries.indices { entries[index].thumbnail = thumbnail }
            }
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

    private func trend(_ chart: WeatherChartData) -> some View {
        let unit = entry.metric.unit
        let low = reading(chart.band?.lowest?.value ?? chart.bars.map(\.value).min(), unit)
        let high = reading(chart.band?.highest?.value ?? chart.bars.map(\.value).max(), unit)
        let title = Text("\(Text(entry.metric.title)) · 24 h")
        return VStack(alignment: .leading, spacing: 2) {
            if family == .systemLarge {
                HStack {
                    title
                    Spacer()
                    Text(verbatim: "\(low) – \(high)")
                }
                .font(.caption)
            }
            Chart {
                ForEach(chart.bars, id: \.time) { point in
                    BarMark(x: .value("Time", point.time, unit: .hour), y: .value(unit, point.value))
                }
                ForEach(chart.samples, id: \.time) { point in
                    if point.isolated {
                        PointMark(x: .value("Time", point.time), y: .value(unit, point.mean))
                    } else {
                        LineMark(x: .value("Time", point.time), y: .value(unit, point.mean),
                                 series: .value("Segment", point.segment))
                    }
                }
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartYScale(domain: .automatic(includesZero: !chart.bars.isEmpty))
            .foregroundStyle(.blue)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("Minimum \(low), maximum \(high)")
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
                    .layoutPriority(1)
                    if family != .systemSmall {
                        Divider().frame(height: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Label(reading(weather.pressure, "hPa"), systemImage: "gauge.medium")
                            Label {
                                Text(weather.time, format: .dateTime.day().month(.twoDigits).hour().minute())
                                    .environment(\.timeZone, SunTimes.stationZone)
                            } icon: {
                                Image(systemName: "clock")
                            }
                            if family == .systemMedium, let chart = entry.chart {
                                HStack(spacing: 5) {
                                    Text(verbatim: entry.metric.unit)
                                        .font(.caption.bold())
                                        .accessibilityHidden(true)
                                    trend(chart)
                                }
                                .frame(height: 24)
                            }
                        }
                    }
                }
                .font(.subheadline)
            } else {
                Text("No readings available").font(.subheadline).lineLimit(2)
            }
            if family == .systemLarge {
                if let chart = entry.chart {
                    trend(chart).frame(height: entry.thumbnail == nil ? 90 : 42)
                }
                if let thumbnail = entry.thumbnail {
                    GeometryReader { proxy in
                        Image(decorative: thumbnail.image, scale: 1)
                            .resizable()
                            .scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .clipShape(.rect(cornerRadius: 10))
                    }
                    Label {
                        Text(thumbnail.time, format: .dateTime.day().month(.twoDigits).hour().minute())
                    } icon: {
                        Image(systemName: "camera")
                    }
                    .font(.caption)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Webcam capture time")
                    .accessibilityValue(Text(thumbnail.time, format: .dateTime.day().month().hour().minute()))
                    .environment(\.timeZone, SunTimes.stationZone)
                }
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
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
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

#Preview(as: .systemLarge) {
    WeatherWidget()
} timeline: {
    WeatherProvider.sample
}
