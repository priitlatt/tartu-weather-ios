import Charts
import SwiftUI

enum ChartExtra {
    case wind, solar
}

struct WeatherChartDetail<Plot: View>: View {
    let title: LocalizedStringKey
    let unit: String
    let series: WeatherSeries
    let data: WeatherChartData
    let extra: ChartExtra?
    let axis: WeatherChartAxis
    let plot: (Date) -> Plot

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var selection: Date?

    var body: some View {
        let timeline = ChartTimeline(axis: axis, step: series.step, hourly: data.band == nil)
        let index = selection.map(timeline.index) ?? timeline.lastIndex
        let date = timeline.date(at: index)
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        Button("Previous reading", systemImage: "chevron.backward") {
                            selection = timeline.date(at: index - 1)
                        }
                        .disabled(index == 0)
                        .accessibilityIdentifier("previousReading")
                        Spacer()
                        VStack {
                            Text(date, format: .dateTime.day().month().hour().minute())
                                .font(.subheadline)
                            Text(reading(data.value(at: date)))
                                .font(.title2.bold().monospacedDigit())
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("selectedReading")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: selection = timeline.date(at: index + 1)
                            case .decrement: selection = timeline.date(at: index - 1)
                            @unknown default: break
                            }
                        }
                        Spacer()
                        Button("Next reading", systemImage: "chevron.forward") {
                            selection = timeline.date(at: index + 1)
                        }
                        .disabled(index == timeline.lastIndex)
                        .accessibilityIdentifier("nextReading")
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    plot(date)
                        .frame(height: 240)
                        .chartOverlay { proxy in
                            GeometryReader { geometry in
                                if let frame = proxy.plotFrame {
                                    let bounds = geometry[frame]
                                    Color.clear
                                        .contentShape(Rectangle())
                                        .gesture(DragGesture(minimumDistance: 0).onChanged { touch in
                                            let x = min(bounds.width, max(0, touch.location.x - bounds.minX))
                                            selection = proxy.value(atX: x, as: Date.self)
                                        })
                                }
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(title))
                        .accessibilityValue(Text(reading(data.value(at: date))))
                        .accessibilityIdentifier("detailPlot")

                    VStack(spacing: 12) {
                        Text("Last 24 hours").font(.headline)
                        if let band = data.band {
                            statistic("Minimum", point: band.lowest)
                            statistic("Maximum", point: band.highest)
                            LabeledContent("Average", value: reading(band.average))
                            switch extra {
                            case .wind:
                                LabeledContent("Gust (10 min)", value: reading(series.gust()))
                            case .solar:
                                LabeledContent("Solar energy", value: reading(series.solarEnergyMJPerSquareMeter, unit: "MJ/m²"))
                            case nil:
                                EmptyView()
                            }
                        } else {
                            LabeledContent("Total precipitation", value: reading(series.precipitationTotal))
                            LabeledContent("Last hour", value: reading(
                                series.hasLastHourPrecipitation ? series.precipitationLastHour : nil
                            ))
                            statistic("Wettest hour", point: series.wettestHour)
                        }
                    }
                    .padding()
                    .background(.background, in: .rect(cornerRadius: 20))
                }
                .padding()
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                        .accessibilityIdentifier("closeChart")
                }
            }
        }
        .environment(\.timeZone, SunTimes.stationZone)
    }

    private func statistic(_ label: LocalizedStringKey, point: WeatherSeries.Point?) -> some View {
        LabeledContent {
            VStack(alignment: .trailing) {
                Text(reading(point?.value))
                if let point, data.band != nil || point.value > 0 {
                    Text(point.time, format: .dateTime.day().month().hour().minute())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } label: {
            Text(label)
        }
    }

    private func reading(_ value: Double?, unit override: String? = nil) -> String {
        guard let value else { return "–" }
        return value.formatted(.number.locale(locale).precision(.fractionLength(0...3)))
            + "\u{00a0}" + (override ?? unit)
    }
}
