import Foundation

nonisolated struct WeatherData: Decodable, Sendable {
    let time: Date
    let maxAge: TimeInterval
    let temperature: Double?
    let relativeHumidity: Double?
    let pressure: Double?
    let windSpeed: Double?
    let windDirection: Double?
    let irradiance: Double?
    let series: WeatherSeries?

    func isStale(at date: Date) -> Bool {
        date.timeIntervalSince(time) > maxAge
    }

    private enum CodingKeys: String, CodingKey {
        case time, values, times, step, series
        case maxAge = "max_age"
        case valueAge = "value_age"
    }

    private enum Sensor: String, CodingKey {
        case temperature, irradiance
        case relativeHumidity = "relhum"
        case pressure = "baro"
        case windSpeed = "wind"
        case windDirection = "wind_dir"
    }

    init(from decoder: Decoder) throws {
        let root = try decoder.container(keyedBy: CodingKeys.self)
        let timestamp = try root.decode(TimeInterval.self, forKey: .time)
        time = Date(timeIntervalSince1970: timestamp)
        maxAge = try root.decodeIfPresent(TimeInterval.self, forKey: .maxAge) ?? 600
        let valueAge = try root.decodeIfPresent(TimeInterval.self, forKey: .valueAge) ?? 3600
        let values = try root.nestedContainer(keyedBy: Sensor.self, forKey: .values)
        let times = try root.decodeIfPresent([String: TimeInterval?].self, forKey: .times) ?? [:]

        // Sensor age is relative to the station timestamp, independent of the device clock.
        func reading(_ sensor: Sensor) throws -> Double? {
            let measuredAt = times[sensor.rawValue] ?? nil
            guard timestamp - (measuredAt ?? timestamp) <= valueAge else { return nil }
            return try values.decodeIfPresent(Double.self, forKey: sensor)
        }

        temperature = try reading(.temperature)
        relativeHumidity = try reading(.relativeHumidity)
        pressure = try reading(.pressure)
        windSpeed = try reading(.windSpeed)
        windDirection = try reading(.windDirection)
        irradiance = try reading(.irradiance)

        // History is optional and must never invalidate current readings.
        if let step = try? root.decode(Int.self, forKey: .step), step > 0 {
            series = try? WeatherSeries(step: step, decoder: root.superDecoder(forKey: .series))
        } else {
            series = nil
        }
    }
}
