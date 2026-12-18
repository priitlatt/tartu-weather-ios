import Charts
import SwiftUI

struct WeatherCharts: View {
    let series: WeatherSeries

    var body: some View {
        if let axis = WeatherChartAxis(series) {
            let rain = series.hourlyPrecipitation(in: SunTimes.stationZone)
            VStack(spacing: 16) {
                WeatherChart(title: "Temperature", unit: "°C", axis: axis, series: series,
                             data: WeatherChartData(band: series.temperature, step: series.step))
                WeatherChart(title: "Hourly precipitation", unit: "mm", axis: axis, series: series,
                             data: WeatherChartData(precipitation: rain))
                WeatherChart(title: "Wind speed", unit: "m/s", axis: axis, series: series, extra: .wind,
                             data: WeatherChartData(band: series.wind, step: series.step,
                                                    includeZero: true, arrows: series.windArrows))
                WeatherChart(title: "Humidity", unit: "%", axis: axis, series: series,
                             data: WeatherChartData(band: series.relativeHumidity, step: series.step))
                WeatherChart(title: "Pressure", unit: "hPa", axis: axis, series: series,
                             data: WeatherChartData(band: series.pressure, step: series.step))
                WeatherChart(title: "Solar irradiance", unit: "W/m²", axis: axis, series: series, extra: .solar,
                             data: WeatherChartData(band: series.irradiance, step: series.step, includeZero: true))
            }
        }
    }
}

private struct WeatherChart: View {
    let title: LocalizedStringKey
    let unit: String
    let axis: WeatherChartAxis
    let series: WeatherSeries
    var extra: ChartExtra? = nil
    let data: WeatherChartData
    @State private var showingDetail = false
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .caption) private var height = 126.0

    var body: some View {
        if let low = data.ticks.first, let high = data.ticks.last, let statistics = data.summary {
            let summary = description(for: statistics)
            Button {
                showingDetail = true
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(title).font(.headline)
                        Spacer()
                        Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                    }
                    summary.font(.subheadline).foregroundStyle(.secondary)
                    plot(low: low, high: high)
                        .frame(height: height)
                        .accessibilityHidden(true)
                }
                .padding()
                .background(.background, in: .rect(cornerRadius: 20))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showingDetail) {
                WeatherChartDetail(title: title, unit: unit, series: series, data: data, extra: extra,
                                   axis: axis) { selection in
                    plot(low: low, high: high, selection: selection)
                }
            }
            .accessibilityLabel(Text(title))
            .accessibilityValue(summary)
            .accessibilityIdentifier("historyChart")
        }
    }

    private func reading(_ value: Double) -> String {
        value.formatted(.number.locale(locale).precision(.fractionLength(0...2))) + "\u{00a0}" + unit
    }

    private func description(for statistics: WeatherChartData.Summary) -> Text {
        switch statistics {
        case let .precipitation(total, peak):
            Text("24 h total \(reading(total)), hourly maximum \(reading(peak))")
        case let .range(minimum, average, maximum):
            Text("24 h minimum \(reading(minimum)), average \(reading(average)), maximum \(reading(maximum))")
        }
    }

    private func plot(low: Double, high: Double, selection: Date? = nil) -> some View {
        Chart {
            ForEach(axis.nights, id: \.start) { night in
                RectangleMark(xStart: .value("Time", night.start), xEnd: .value("Time", night.end),
                              yStart: .value("Value", low), yEnd: .value("Value", high))
                    .foregroundStyle(.secondary.opacity(0.09))
            }
            ForEach(data.samples, id: \.time) { point in
                AreaMark(x: .value("Time", point.time), yStart: .value("Value", point.low),
                         yEnd: .value("Value", point.high), series: .value("Segment", point.segment))
                    .foregroundStyle(Color.accentColor.opacity(0.2))
                LineMark(x: .value("Time", point.time), y: .value("Value", point.mean),
                         series: .value("Segment", point.segment))
                    .foregroundStyle(Color.accentColor)
                if point.isolated || point.time == data.samples.last?.time {
                    PointMark(x: .value("Time", point.time), y: .value("Value", point.mean))
                        .symbolSize(24)
                }
            }
            ForEach(data.bars, id: \.time) { bar in
                let start = max(axis.domain.lowerBound, bar.time)
                let end = min(axis.domain.upperBound, bar.time.addingTimeInterval(3600))
                let inset = end.timeIntervalSince(start) * 0.06
                RectangleMark(xStart: .value("Time", start.addingTimeInterval(inset)),
                              xEnd: .value("Time", end.addingTimeInterval(-inset)),
                              yStart: .value("Value", 0.0), yEnd: .value("Value", bar.value))
                    .foregroundStyle(Color.accentColor)
            }
            ForEach(data.arrows, id: \.time) { arrow in
                if axis.domain.contains(arrow.time) {
                    PointMark(x: .value("Time", arrow.time), y: .value("Value", high))
                        .symbol {
                            Image(systemName: "arrow.up").font(.caption.bold())
                                .rotationEffect(.degrees(arrow.value))
                        }
                }
            }
            if let selection {
                RuleMark(x: .value("Time", max(axis.domain.lowerBound, selection)))
                    .foregroundStyle(.primary)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
        }
        .chartXScale(domain: axis.domain)
        .chartYScale(domain: low...high, range: .plotDimension(startPadding: 3, endPadding: 12))
        .chartYAxis {
            AxisMarks(position: .leading, values: data.ticks) {
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartXAxis {
            AxisMarks(values: axis.hours) {
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().minute())
            }
        }
    }
}
