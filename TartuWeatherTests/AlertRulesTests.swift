import Foundation
import Testing
@testable import TartuWeather

struct AlertRulesTests {
    private final class BundleToken {}
    private let enabled = AlertSettings(cold: true, wind: true, rain: true)

    private func reading(_ seconds: Double, _ temperature: Double?, _ gust: Double?,
                         _ rain: Double?, dry: Bool = false) -> AlertRules.Input {
        .init(time: Date(timeIntervalSince1970: seconds), temperature: temperature,
              gust: gust, precipitationLastHour: rain, dryHour: dry)
    }

    @Test func fixtureAndFreshness() throws {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "now", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let weather = try JSONDecoder().decode(WeatherData.self, from: data)
        let input = try #require(AlertRules.input(from: weather, at: weather.time.addingTimeInterval(600)))
        #expect(input.time == Date(timeIntervalSince1970: 1_797_433_860))
        #expect(input.temperature == 0.91)
        #expect(input.gust == 7.15)
        #expect(input.precipitationLastHour == 0)
        #expect(input.dryHour)
        #expect(AlertRules.input(from: weather, at: weather.time.addingTimeInterval(601)) == nil)

        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["time"] = weather.time.timeIntervalSince1970 + 5000
        let older = try JSONDecoder().decode(WeatherData.self, from: JSONSerialization.data(withJSONObject: json))
        let partial = try #require(AlertRules.input(from: older, at: older.time))
        #expect(partial.gust == nil)
        #expect(partial.precipitationLastHour == nil)
        #expect(!partial.dryHour)
    }

    @Test func crossingsAndRecovery() {
        var state = AlertState()
        func advance(_ input: AlertRules.Input) -> [WeatherAlert] {
            let result = AlertRules.evaluate(input, settings: enabled, state: state)
            state = result.state
            return result.alerts
        }
        let expected = [
            WeatherAlert(kind: .cold, value: -1, threshold: 0),
            WeatherAlert(kind: .wind, value: 15, threshold: 15),
            WeatherAlert(kind: .rain, value: 0.1, threshold: 0)
        ]
        #expect(advance(reading(1, 0, 14, 0.05)).isEmpty)
        #expect(advance(reading(2, -1, 15, 0.1)) == expected)
        #expect(advance(reading(3, 0.99, 12, 0)).isEmpty)
        #expect(advance(reading(4, -1, 15, 0.1)).isEmpty)
        #expect(advance(reading(5, 1, 11.99, 0, dry: true)).isEmpty)
        #expect(advance(reading(6, -1, 15, 0.1)) == expected)
    }

    @Test func firstReadingAndChangedLimitsAreSilent() {
        let first = AlertRules.evaluate(reading(1, -1, 15, 1), settings: enabled, state: AlertState())
        #expect(first.alerts.isEmpty)
        #expect(first.state.cold?.triggered == true)
        #expect(first.state.wind?.triggered == true)
        #expect(first.state.rain?.triggered == true)
        let normal = AlertRules.evaluate(reading(2, 2, 10, 0, dry: true), settings: enabled, state: first.state)
        let changed = AlertSettings(cold: true, coldThreshold: 3, wind: true, windThreshold: 10)
        let result = AlertRules.evaluate(reading(3, 2, 10, 0), settings: changed, state: normal.state)
        #expect(result.alerts.isEmpty)
        #expect(result.state.cold == AlertState.Rule(triggered: true, threshold: 3))
        #expect(result.state.wind == AlertState.Rule(triggered: true, threshold: 10))
        #expect(result.state.rain == nil)
    }

    @Test func ignoredReadingsAndDisabledRules() {
        let state = AlertRules.evaluate(reading(2, 1, 10, 0), settings: enabled, state: AlertState()).state
        for input in [nil, reading(1, -1, 20, 1), reading(2, -1, 20, 1)] {
            let result = AlertRules.evaluate(input, settings: enabled, state: state)
            #expect(result.alerts.isEmpty)
            #expect(result.state == state)
        }
        let missing = reading(3, nil, nil, nil)
        var expected = state
        expected.readingTime = missing.time
        #expect(AlertRules.evaluate(missing, settings: enabled, state: state).state == expected)
        let cleared = AlertRules.evaluate(nil, settings: AlertSettings(), state: state)
        #expect(cleared.state == AlertState(readingTime: state.readingTime))
    }

    @Test func defaultsAndLimits() {
        #expect(!AlertSettings().anyEnabled)
        #expect(enabled.anyEnabled)
        let low = AlertSettings(coldThreshold: -40, windThreshold: 1).clamped()
        #expect(low.coldThreshold == -30)
        #expect(low.windThreshold == 8)
        let high = AlertSettings(coldThreshold: 9, windThreshold: 50).clamped()
        #expect(high.coldThreshold == 5)
        #expect(high.windThreshold == 30)
    }

    @Test func stateRoundTrip() throws {
        let state = AlertRules.evaluate(reading(10, -2, nil, 0), settings: enabled, state: AlertState()).state
        let data = try JSONEncoder().encode(state)
        #expect(AlertState.restored(from: data) == state)
        #expect(AlertState.restored(from: nil) == AlertState())
        #expect(AlertState.restored(from: Data("{x".utf8)) == AlertState())
    }
}
