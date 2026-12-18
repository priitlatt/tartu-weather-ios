import Foundation
import SwiftUI
import Testing
@testable import TartuWeather

struct WeatherDataTests {
    private final class BundleToken {}

    @Test func appearanceAndLanguageDefaults() {
        #expect(AppAppearance.system.colorScheme == nil)
        #expect(AppAppearance.light.colorScheme == .light)
        #expect(AppAppearance.dark.colorScheme == .dark)
        let system = Locale(identifier: "fi_FI")
        #expect(AppLanguage.system.locale(system: system) == system)
        #expect(12.5.formatted(.number.locale(AppLanguage.et.locale(system: system))) == "12,5")
        #expect(12.5.formatted(.number.locale(AppLanguage.en.locale(system: system))) == "12.5")
    }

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
        let axis = try #require(WeatherChartAxis(series))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = SunTimes.stationZone
        #expect(axis.hours.map { calendar.component(.hour, from: $0) } == [18, 0, 6, 12])
        #expect(!axis.nights.isEmpty)
        let arrows = series.windArrows
        #expect(arrows.count == 9)
        let first = try #require(arrows.first)
        #expect(first.time.timeIntervalSince1970 == 1_797_352_200)
        #expect(abs(first.value - 20.63) < 0.01)
        let chart = WeatherChartData(band: series.temperature, step: series.step)
        #expect(chart.ticks == [-4, -2, 0, 2])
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

    @Test func apparentTemperatureMatchesAndroid() throws {
        let cold = try readings(#""temperature":-10,"wind":5"#)
        let hot = try readings(#""temperature":30,"wind":2,"relhum":56"#)
        let calm = try readings(#""temperature":10,"wind":1.3"#)
        let chill = try #require(cold.feelsLike)
        let heat = try #require(hot.feelsLike)
        #expect(abs(chill + 17.4) < 0.1)
        #expect(abs(heat - 32.4) < 0.2)
        #expect(calm.feelsLike == 10)
        #expect(cold.dewPoint == nil)
    }

    @Test func dewPointMatchesAndroid() throws {
        let mild = try readings(#""temperature":20,"relhum":50"#)
        let saturated = try readings(#""temperature":-5,"relhum":100"#)
        let dew = try #require(mild.dewPoint)
        let frost = try #require(saturated.dewPoint)
        #expect(abs(dew - 9.26) < 0.02)
        #expect(abs(frost + 5) < 0.001)
        #expect(mild.feelsLike == nil)
        #expect(try readings(#""temperature":10,"relhum":0"#).dewPoint == nil)
        #expect(try readings(#""temperature":0,"wind":-1"#).feelsLike == nil)
    }

    @Test(arguments: [
        #""temperature":20,"wind":2"#,
        #""wind":2,"relhum":80"#,
        #""temperature":20,"wind":2,"relhum":101"#
    ])
    func missingOrInvalidInputs(_ values: String) throws {
        let weather = try readings(values)
        #expect(weather.dewPoint == nil)
        #expect(weather.feelsLike == nil)
    }

    @Test(arguments: [
        (1_781_996_400.0, "2026-06-21T04:03:00+03:00", "2026-06-21T22:25:00+03:00"),
        (1_797_807_600.0, "2026-12-21T09:00:00+02:00", "2026-12-21T15:22:00+02:00")
    ])
    func stationDateAfterUTCMidnightOffset(time: Double, rise: String, set: String) throws {
        // Both observations are still on the previous day in UTC.
        let sun = try #require(SunTimes(observation: Date(timeIntervalSince1970: time)))
        let sunrise = try Date(rise, strategy: .iso8601)
        let sunset = try Date(set, strategy: .iso8601)
        #expect(abs(sun.sunrise.timeIntervalSince(sunrise)) < 600)
        #expect(abs(sun.sunset.timeIntervalSince(sunset)) < 600)
    }

    private func readings(_ values: String) throws -> WeatherData {
        try decode(#"{"time":600,"values":{\#(values)}}"#)
    }

    @Test func chartScalesAndGaps() throws {
        let weather = try decode("""
        {"time":1800,"values":{},"step":300,"series":{
          "time":[0,300,600,900,1500],"temperature.mean":[-3,-3,null,-3,-3],
          "precip.sum":[0,0,null,0,0],"wind.x":[1,-1],"wind.y":[0,0]}}
        """)
        let series = try #require(weather.series)
        let chart = WeatherChartData(band: series.temperature, step: series.step)
        #expect(chart.ticks == [-3, -2.5, -2])
        #expect(chart.samples.map(\.segment) == [1, 1, 2, 3])
        #expect(chart.samples.map(\.isolated) == [false, false, true, true])
        #expect(series.windArrows.isEmpty)
        let rain = WeatherChartData(precipitation: series.hourlyPrecipitation(in: .gmt))
        #expect(rain.bars.map(\.value) == [0])
        #expect(rain.ticks == [0, 0.5, 1])
        #expect(WeatherChartData.scale([0.2, 1.24], includeZero: true) == [0, 0.5, 1, 1.5])
        #expect(WeatherChartData(band: series.pressure, step: series.step).ticks.isEmpty)
    }

    @Test func detailSelectionPreservesGapsAndClampsEdges() throws {
        let weather = try decode("""
        {"time":1500,"values":{},"step":300,"series":{
          "time":[0,300,900,1200],"temperature.mean":[-2,null,0,3]}}
        """)
        let series = try #require(weather.series)
        let axis = try #require(WeatherChartAxis(series))
        let timeline = ChartTimeline(axis: axis, step: series.step, hourly: false)
        let data = WeatherChartData(band: series.temperature, step: series.step)
        #expect(timeline.index(at: axis.domain.lowerBound) == 0)
        #expect(timeline.index(at: axis.domain.upperBound) == 4)
        #expect(data.value(at: timeline.date(at: -1)) == -2)
        #expect(data.value(at: timeline.date(at: 1)) == nil)
        #expect(data.value(at: timeline.date(at: 2)) == nil)
        #expect(data.value(at: timeline.date(at: 3)) == 0)
        #expect(data.value(at: timeline.date(at: 5)) == 3)
    }

    @Test func hourlySelectionAndTotals() throws {
        let weather = try decode("""
        {"time":10800,"values":{},"step":1800,"series":{
          "time":[1800,3600,5400,7200,9000],"precip.sum":[0,null,null,1.25,0.5]}}
        """)
        let series = try #require(weather.series)
        let axis = try #require(WeatherChartAxis(series))
        let timeline = ChartTimeline(axis: axis, step: series.step, hourly: true)
        let data = WeatherChartData(precipitation: series.hourlyPrecipitation(in: SunTimes.stationZone))
        #expect(timeline.lastIndex == 2)
        #expect(data.value(at: timeline.date(at: 0)) == 0)
        #expect(data.value(at: timeline.date(at: 1)) == nil)
        #expect(data.value(at: timeline.date(at: 2)) == 1.75)
        #expect(series.precipitationTotal == 1.75)
        #expect(series.precipitationLastHour == 1.75)
        #expect(series.hasLastHourPrecipitation)
        #expect(series.wettestHour?.time == timeline.date(at: 2))
        let missing = try decode("""
        {"time":7200,"values":{},"step":3600,"series":{"time":[0,3600],"precip.sum":[0,null]}}
        """)
        #expect(missing.series?.hasLastHourPrecipitation == false)
    }

    private func decode(_ json: String) throws -> WeatherData {
        try JSONDecoder().decode(WeatherData.self, from: Data(json.utf8))
    }
}
