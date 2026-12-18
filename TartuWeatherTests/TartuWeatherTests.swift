import Foundation
import Testing
@testable import TartuWeather

struct WeatherDataTests {
    private final class BundleToken {}

    @Test func stationResponseMatchesAndroidFixture() throws {
        let bundle = Bundle(for: BundleToken.self)
        let url = try #require(bundle.url(forResource: "now", withExtension: "json"))
        let weather = try JSONDecoder().decode(WeatherData.self, from: Data(contentsOf: url))

        #expect(weather.time == Date(timeIntervalSince1970: 1_797_433_860))
        #expect(weather.maxAge == 600)
        #expect(weather.temperature == 0.91)
        #expect(weather.relativeHumidity == 99.79)
        #expect(weather.pressure == 1009.76)
        #expect(weather.windSpeed == 3.92)
        #expect(weather.windDirection == 221)
        #expect(weather.irradiance == 1.5)
    }

    @Test func missingAndNullReadingsWithoutHistory() throws {
        let weather = try decode(#"{"time":10000,"values":{"temperature":null,"wind":0}}"#)
        #expect(weather.temperature == nil)
        #expect(weather.pressure == nil)
        #expect(weather.windSpeed == 0)
        #expect(!weather.isStale(at: weather.time.addingTimeInterval(600)))
        #expect(weather.isStale(at: weather.time.addingTimeInterval(601)))
    }

    @Test func sensorAndStationAgeLimitsAreIndependent() throws {
        let weather = try decode("""
        {"time":10000,"value_age":120,"max_age":30,
         "values":{"temperature":5,"relhum":80,"wind":1,"baro":1000},
         "times":{"temperature":9879,"relhum":9880,"wind":null}}
        """)
        #expect(weather.temperature == nil)
        #expect(weather.relativeHumidity == 80)
        #expect(weather.windSpeed == 1)
        #expect(weather.pressure == 1000)
        #expect(!weather.isStale(at: weather.time.addingTimeInterval(30)))
        #expect(weather.isStale(at: weather.time.addingTimeInterval(31)))
    }

    @Test func defaultSensorAgeLimit() throws {
        let weather = try decode("""
        {"time":10000,"values":{"temperature":5,"relhum":80},
         "times":{"temperature":6399,"relhum":6400}}
        """)
        #expect(weather.temperature == nil)
        #expect(weather.relativeHumidity == 80)
    }

    @Test(arguments: [
        "invalid", #"{"values":{}}"#, #"{"time":10000}"#,
        #"{"time":10000,"values":{"temperature":"invalid"}}"#
    ])
    func invalidResponse(_ json: String) {
        #expect(throws: DecodingError.self) {
            try decode(json)
        }
    }

    private func decode(_ json: String) throws -> WeatherData {
        try JSONDecoder().decode(WeatherData.self, from: Data(json.utf8))
    }
}
