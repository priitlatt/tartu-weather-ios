import Foundation

nonisolated struct WeatherSeries: Sendable {
    struct Point: Equatable, Sendable {
        let time: Date
        let value: Double
    }

    struct Band: Sendable {
        let time: [Date]
        let mean: [Double?]
        let minimum: [Double?]
        let maximum: [Double?]

        var average: Double? {
            let values = mean.compactMap { $0 }
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }

        var lowest: Point? { extreme(minimum, by: <) }
        var highest: Point? { extreme(maximum, by: >) }

        private func extreme(_ values: [Double?], by precedes: (Double, Double) -> Bool) -> Point? {
            time.indices.compactMap { index in
                (values[index] ?? mean[index]).map { Point(time: time[index], value: $0) }
            }.min { precedes($0.value, $1.value) }
        }
    }

    let step: Int
    let time: [Date]
    let temperature: Band
    let relativeHumidity: Band
    let pressure: Band
    let wind: Band
    let windX: [Double?]
    let windY: [Double?]
    let precipitation: [Double?]
    let irradiance: Band
    let irradianceSeconds: [Double?]

    private struct Key: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    init?(step: Int, decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: Key.self)
        let timestamps = try data.decode([Int].self, forKey: Key(stringValue: "time"))
        guard step > 0, !timestamps.isEmpty,
              zip(timestamps, timestamps.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }
        let dates = timestamps.map { Date(timeIntervalSince1970: Double($0)) }

        // Consume one element per timestamp, even when a value is malformed.
        func row(_ name: String) -> [Double?] {
            var values = try? data.nestedUnkeyedContainer(forKey: Key(stringValue: name))
            return dates.map { _ in
                guard values?.isAtEnd == false, let item = try? values?.superDecoder() else { return nil }
                return try? item.singleValueContainer().decode(Double.self)
            }
        }

        func band(_ name: String) -> Band {
            Band(time: dates, mean: row(name + ".mean"),
                 minimum: row(name + ".min"), maximum: row(name + ".max"))
        }

        self.step = step
        time = dates
        temperature = band("temperature")
        relativeHumidity = band("relhum")
        pressure = band("baro")
        wind = band("wind")
        windX = row("wind.x")
        windY = row("wind.y")
        precipitation = row("precip.sum")
        irradiance = band("irradiance")
        irradianceSeconds = row("irradiance.w")
    }

    func gust(windowSeconds: Int = 600) -> Double? {
        wind.maximum.suffix(max(1, windowSeconds / step)).compactMap { $0 }.max()
    }

    var precipitationTotal: Double { precipitation.compactMap { $0 }.reduce(0, +) }

    private var lastHour: ArraySlice<Double?> { precipitation.suffix(max(1, 3600 / step)) }

    var precipitationLastHour: Double { lastHour.compactMap { $0 }.reduce(0, +) }

    var hasLastHourPrecipitation: Bool { lastHour.contains { $0 != nil } }

    var isLastHourDry: Bool {
        lastHour.count == max(1, 3600 / step) && lastHour.allSatisfy { $0 == 0 }
    }

    var solarEnergyMJPerSquareMeter: Double {
        var joules = 0.0
        for index in time.indices {
            let seconds = irradianceSeconds[index] ?? Double(step)
            joules += (irradiance.mean[index] ?? 0) * seconds
        }
        return joules / 1_000_000
    }

    func hourlyPrecipitation(in zone: TimeZone) -> [Point] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var totals: [Date: Double] = [:]
        for (date, amount) in zip(time, precipitation) {
            guard let amount, let hour = calendar.dateInterval(of: .hour, for: date)?.start else { continue }
            totals[hour, default: 0] += amount
        }
        return totals.map { Point(time: $0.key, value: $0.value) }.sorted { $0.time < $1.time }
    }

    var wettestHour: Point? {
        guard let zone = TimeZone(identifier: "Europe/Tallinn") else { return nil }
        return hourlyPrecipitation(in: zone).max { $0.value < $1.value }
    }
}
