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
        let series = try #require(weather.series)
        #expect(series.step == 300)
        #expect(series.time.count == 289)
        #expect(series.time.first == Date(timeIntervalSince1970: 1_797_347_400))
        #expect(series.temperature.mean.last == 0.9)
        #expect(series.pressure.minimum.last == 1009.72)
        #expect(series.windX.count == 289)
        #expect(series.temperature.lowest?.value == -3.3)
        #expect(series.temperature.highest?.value == 1.12)
        let average = try #require(series.temperature.average)
        #expect(abs(average + 1.1803806228373703) < 1e-9)
        #expect(series.gust() == 6.82)
        #expect(series.gust(windowSeconds: 1800) == 7.15)
        #expect(abs(series.solarEnergyMJPerSquareMeter - 0.88764) < 1e-9)
        #expect(abs(series.precipitationTotal - 3.487) < 1e-9)
        #expect(series.precipitationLastHour == 0)
        #expect(series.isLastHourDry)
        #expect(series.hourlyPrecipitation(in: .gmt).count == 25)
        let wettest = try #require(series.wettestHour)
        #expect(abs(wettest.value - 1.24) < 1e-9)
        let zone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let hours = series.hourlyPrecipitation(in: zone)
        #expect(hours.allSatisfy { Int($0.time.timeIntervalSince1970) % 3600 == 1800 })
        #expect(abs(hours.map(\.value).reduce(0, +) - series.precipitationTotal) < 1e-9)
    }

    @Test func gapsAndUnequalRowsKeepTheirTimeSlots() throws {
        let weather = try decode("""
        {"time":1200,"values":{},"step":300,"series":{
            "time":[0,300,600,900],"temperature.mean":[0,null,"bad",9.5,100],
            "wind.max":[7],"relhum.mean":[],"irradiance.mean":[100,200],"irradiance.w":[30]}}
        """)
        let series = try #require(weather.series)
        #expect(series.temperature.mean == [0, nil, nil, 9.5])
        #expect(series.temperature.average == 4.75)
        #expect(series.temperature.lowest?.value == 0)
        #expect(series.temperature.highest == WeatherSeries.Point(time: Date(timeIntervalSince1970: 900), value: 9.5))
        #expect(series.wind.maximum == [7, nil, nil, nil])
        #expect(series.gust() == nil)
        #expect(series.relativeHumidity.average == nil)
        #expect(series.pressure.lowest == nil)
        #expect(series.pressure.highest == nil)
        #expect(series.wettestHour == nil)
        #expect(series.solarEnergyMJPerSquareMeter == 0.063)
    }

    @Test func precipitationAcrossTallinnMidnight() throws {
        let weather = try decode("""
        {"time":1704063600,"values":{},"step":1800,"series":{
            "time":[1704056400,1704058200,1704060000,1704061800],"precip.sum":[0.5,0.5,2,null]}}
        """)
        let series = try #require(weather.series)
        let zone = try #require(TimeZone(identifier: "Europe/Tallinn"))
        #expect(series.hourlyPrecipitation(in: zone).map(\.value) == [1, 2])
        #expect(series.wettestHour?.time == Date(timeIntervalSince1970: 1704060000))
        #expect(!series.isLastHourDry)
    }

    @Test(arguments: [
        #""step":0,"series":{"time":[0]}"#,
        #""step":300,"series":{"time":[]}"#,
        #""step":300,"series":{"time":[0,null]}"#,
        #""step":300,"series":false"#,
        #""step":"bad","series":{"time":[0]}"#
    ])
    func invalidHistoryPreservesWeather(_ fields: String) throws {
        let weather = try decode(#"{"time":600,"values":{"temperature":3},\#(fields)}"#)
        #expect(weather.temperature == 3)
        #expect(weather.series == nil)
    }

    @Test func missingAndNullReadingsWithoutHistory() throws {
        let weather = try decode(#"{"time":10000,"values":{"temperature":null,"wind":0}}"#)
        #expect(weather.temperature == nil)
        #expect(weather.pressure == nil)
        #expect(weather.windSpeed == 0)
        #expect(weather.series == nil)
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
