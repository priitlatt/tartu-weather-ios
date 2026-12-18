import Foundation
import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct TartuWeatherUITests {
    private func launch(_ scenario: String, language: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))"]
        if scenario == "charts", language == "et" {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        app.launchEnvironment["WEATHER_UI_SCENARIO"] = scenario
        app.launch()
        return app
    }

    @Test(arguments: [
        ("et", "Tartu Ilm", "Tartu Ülikooli ilmajaam"),
        ("en", "Tartu Weather", "University of Tartu Weather Station")
    ])
    func homeScreen(language: String, title: String, station: String) throws {
        let app = launch("fresh", language: language)
        defer { app.terminate() }
        try #require(app.staticTexts[title].waitForExistence(timeout: 5))
        let temperature = app.staticTexts["temperature"]
        try #require(temperature.waitForExistence(timeout: 5))
        #expect(temperature.label.contains("°C"))
        #expect(!app.descendants(matching: .any)["historyChart"].exists)
        #expect(!app.descendants(matching: .any)["staleWarning"].exists)
        let link = app.descendants(matching: .any)["weatherStationLink"]
        try #require(link.exists)
        #expect(link.label == station)
        if !link.isHittable { app.swipeUp() }
        #expect(link.isHittable)
        #expect(!app.buttons["Add Item"].exists)
    }

    @Test(arguments: [("summer", "04:05", "22:23"), ("winter", "09:00", "15:21")])
    func tartuTimesInLosAngeles(scenario: String, rise: String, set: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(et)", "-AppleLocale", "et_EE",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launchEnvironment["TZ"] = "America/Los_Angeles"
        app.launchEnvironment["WEATHER_UI_SCENARIO"] = scenario
        app.launch()
        defer { app.terminate() }
        try #require(app.staticTexts["temperature"].waitForExistence(timeout: 5))
        for text in ["Tajutav temperatuur", "Kastepunkt", "Päikesetõus", "Päikeseloojang", rise, set] {
            let match = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
            let element = app.descendants(matching: .any).matching(match).firstMatch
            #expect(element.exists, "Missing \(text)")
        }
    }

    @Test(arguments: ["en", "et"])
    func accessibleCharts(language: String) throws {
        let app = launch("charts", language: language)
        defer { app.terminate() }
        let charts = app.descendants(matching: .any).matching(identifier: "historyChart")
        try #require(charts.firstMatch.waitForExistence(timeout: 10))
        #expect(charts.count == 6)
        let temperature = charts.element(boundBy: 0)
        for _ in 0..<6 where !temperature.isHittable { app.swipeUp() }
        #expect(temperature.isHittable)
        #expect(temperature.frame.width <= app.frame.width)
        #expect(temperature.label == (language == "et" ? "Temperatuur" : "Temperature"))
        #expect((temperature.value as? String)?.contains("3") == true)
        let rain = charts.element(boundBy: 1)
        #expect(rain.label == (language == "et" ? "Tunnisademed" : "Hourly precipitation"))
        #expect((rain.value as? String)?.contains("0") == true)
    }

    @Test(arguments: ["stale", "offline"])
    func oldReadingsRemainVisible(scenario: String) throws {
        let app = launch(scenario)
        defer { app.terminate() }
        try #require(app.descendants(matching: .any)["staleWarning"].waitForExistence(timeout: 5))
        #expect(app.staticTexts["temperature"].exists)
        #expect(app.buttons["retry"].exists == (scenario == "offline"))
        if scenario == "offline" {
            #expect(app.staticTexts["Refresh failed. Showing the last available readings."].exists)
        }
    }

    @Test func retryAfterInitialFailure() throws {
        let app = launch("retry")
        defer { app.terminate() }
        let retry = app.buttons["retry"]
        try #require(retry.waitForExistence(timeout: 5))
        #expect(app.staticTexts["Couldn’t load the weather."].exists)
        #expect(!app.staticTexts["temperature"].exists)
        retry.tap()
        #expect(app.staticTexts["temperature"].waitForExistence(timeout: 5))
        #expect(!retry.exists)
    }

    @Test func readingsExpireWhileOpen() throws {
        let app = launch("expiring")
        defer { app.terminate() }
        try #require(app.staticTexts["temperature"].waitForExistence(timeout: 5))
        let warning = app.descendants(matching: .any)["staleWarning"]
        #expect(!warning.exists)
        #expect(warning.waitForExistence(timeout: 8))
    }
}
