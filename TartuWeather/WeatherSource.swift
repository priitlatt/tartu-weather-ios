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
        if scenario == "charts" {
            let json = """
            {"time":1797807600,"values":{"temperature":-3},"step":10800,"series":{
              "time":[1797721200,1797732000,1797742800,1797753600,1797764400,1797775200,1797786000,1797796800],
              "temperature.mean":[-3,-3,-3,null,-3,-3,-3,-3],
              "temperature.min":[-4,-5,-4,null,-4,-4,-5,-4],
              "temperature.max":[-2,-1,-2,null,-1,-2,-1,-2],
              "precip.sum":[0,0,0,0,0,0,0,0],"wind.mean":[1,2,3,2,4,3,2,1],
              "wind.x":[1,1,0,0,-1,-1,0,1],"wind.y":[0,1,1,0,0,-1,-1,-1],
              "relhum.mean":[90,91,92,93,94,95,96,97],"baro.mean":[1000,1001,1002,1004,1005,1003,1001,1000],
              "irradiance.mean":[0,0,0,5,40,2,0,0]}}
            """
            return try JSONDecoder().decode(WeatherData.self, from: Data(json.utf8))
        }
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
