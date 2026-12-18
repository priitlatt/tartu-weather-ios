import Foundation

nonisolated extension WeatherData {
    var feelsLike: Double? {
        guard let temperature, let windSpeed, windSpeed >= 0 else { return nil }

        // Wind chill uses km/h. In light winds the station temperature applies.
        if temperature <= 10 {
            guard windSpeed > 1.3 else { return temperature }
            let factor = pow(windSpeed * 3.6, 0.16)
            return 13.12 + 0.6215 * temperature + (0.3965 * temperature - 11.37) * factor
        }

        // Australian Bureau of Meteorology apparent temperature in the shade.
        guard let relativeHumidity, (0...100).contains(relativeHumidity) else { return nil }
        let vapourPressure = relativeHumidity / 100 * 6.105 * exp(17.27 * temperature / (237.7 + temperature))
        return temperature + 0.33 * vapourPressure - 0.70 * windSpeed - 4
    }

    var dewPoint: Double? {
        guard let temperature, let relativeHumidity, relativeHumidity > 0, relativeHumidity <= 100 else {
            return nil
        }
        // Magnus approximation over liquid water.
        let gamma = log(relativeHumidity / 100) + 17.62 * temperature / (243.12 + temperature)
        let result = 243.12 * gamma / (17.62 - gamma)
        return result.isFinite ? result : nil
    }
}

nonisolated struct SunTimes {
    static let stationZone = TimeZone(identifier: "Europe/Tallinn") ?? .gmt
    let sunrise: Date
    let sunset: Date

    init?(observation: Date) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.stationZone
        let date = calendar.dateComponents([.year, .month, .day], from: observation)
        guard let day = calendar.ordinality(of: .day, in: .year, for: observation),
              let days = calendar.range(of: .day, in: .year, for: observation)?.count else { return nil }

        // NOAA gives minutes from UTC midnight for the station's local calendar date.
        calendar.timeZone = .gmt
        guard let midnight = calendar.date(from: date) else { return nil }
        let angle = 2 * Double.pi * Double(day - 1) / Double(days)
        let equation = 229.18 * (0.000075 + 0.001868 * cos(angle) - 0.032077 * sin(angle)
            - 0.014615 * cos(2 * angle) - 0.040849 * sin(2 * angle))
        let declination = 0.006918 - 0.399912 * cos(angle) + 0.070257 * sin(angle)
            - 0.006758 * cos(2 * angle) + 0.000907 * sin(2 * angle)
            - 0.002697 * cos(3 * angle) + 0.00148 * sin(3 * angle)
        let latitude = 58.37 * Double.pi / 180
        let zenith = 90.833 * Double.pi / 180
        let hourAngle = acos((cos(zenith) - sin(latitude) * sin(declination))
            / (cos(latitude) * cos(declination)))
        let noon = 720 - 4 * 26.72 - equation
        let halfDay = 4 * hourAngle * 180 / Double.pi
        sunrise = midnight.addingTimeInterval(((noon - halfDay) * 60).rounded())
        sunset = midnight.addingTimeInterval(((noon + halfDay) * 60).rounded())
    }
}
