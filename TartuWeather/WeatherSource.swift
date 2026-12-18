import Foundation

protocol WeatherSource: Sendable {
    func cachedWeather() async throws -> WeatherData?
    func refresh() async throws -> WeatherData
}

extension WeatherStore: WeatherSource {}

#if DEBUG
actor PreviewWeatherSource: WeatherSource {
    let scenario: String
    private var attempts = 0

    init(_ scenario: String) {
        self.scenario = scenario
    }

    func cachedWeather() throws -> WeatherData? {
        scenario == "offline" ? try sample(age: 1200) : nil
    }

    func refresh() throws -> WeatherData {
        attempts += 1
        if scenario == "offline" || (scenario == "retry" && attempts == 1) {
            throw URLError(.notConnectedToInternet)
        }
        return try sample(age: scenario == "stale" ? 1200 : 0)
    }

    private func sample(age: TimeInterval) throws -> WeatherData {
        let time: TimeInterval = switch scenario {
        case "summer": 1_781_996_400
        case "winter": 1_797_807_600
        default: Date.now.timeIntervalSince1970 - age
        }
        let json = """
        {"time":\(time),"max_age":\(scenario == "expiring" ? 4 : 600),
         "values":{"temperature":12.5,"wind":3,"wind_dir":221,"relhum":80,"baro":1012,"irradiance":0}}
        """
        return try JSONDecoder().decode(WeatherData.self, from: Data(json.utf8))
    }
}
#endif
