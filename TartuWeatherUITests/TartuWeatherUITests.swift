import Foundation
import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct TartuWeatherUITests {
    private func launch(_ scenario: String, language: String = "en") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["WEATHER_SETTINGS_SUITE"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(\(language))",
                               "-AppleLocale", language == "et" ? "et_EE" : "en_US"]
        if ["charts", "camera"].contains(scenario), language == "et" {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        app.launchEnvironment["WEATHER_UI_SCENARIO"] = scenario
        app.launch()
        return app
    }

    @Test(arguments: ["en", "et"])
    func missingVideo(_ language: String) throws {
        let app = launch("camera", language: language)
        defer { app.terminate() }
        let open = app.buttons["openVideo"]
        for _ in 0..<6 where !open.isHittable { app.swipeUp() }
        try #require(open.isHittable)
        let error = app.descendants(matching: .any)["videoError"]
        #expect(!error.exists)
        open.tap()
        try #require(error.waitForExistence(timeout: 5))
        let fallback = app.descendants(matching: .any)["videoFallback"]
        #expect(fallback.isHittable)
        app.buttons["closeVideo"].tap()
        #expect(open.waitForExistence(timeout: 5))
    }

    @Test(arguments: ["en", "et"])
    func cameraViewer(_ language: String) throws {
        let app = launch("camera", language: language)
        defer { app.terminate() }
        let open = app.buttons["openCamera"]
        for _ in 0..<6 where !open.isHittable { app.swipeUp() }
        try #require(open.isHittable)
        open.tap()
        let reset = app.buttons["resetCamera"]
        try #require(reset.waitForExistence(timeout: 5))
        #expect(!reset.isEnabled)
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.doubleTap()
        try #require(reset.isEnabled)
        center.press(forDuration: 0.1, thenDragTo: center.withOffset(CGVector(dx: 80, dy: 0)))
        reset.tap()
        #expect(!reset.isEnabled)
        #expect(app.buttons["shareCamera"].isHittable)
        app.buttons["closeCamera"].tap()
        try #require(open.waitForExistence(timeout: 5))
        open.tap()
        let share = app.buttons["shareCamera"]
        try #require(share.waitForExistence(timeout: 5))
        share.tap()
        #expect(app.descendants(matching: .any)["ActivityListView"].waitForExistence(timeout: 5))
    }

    @Test func settingsPersistAcrossLaunches() throws {
        let app = XCUIApplication()
        app.launchEnvironment["WEATHER_UI_SCENARIO"] = "summer"
        app.launchEnvironment["WEATHER_SETTINGS_SUITE"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        let settings = app.buttons["openSettings"]
        let close = app.buttons["closeSettings"]
        let temperature = app.staticTexts["temperature"]
        try #require(settings.waitForExistence(timeout: 5))
        settings.tap()
        try #require(close.waitForExistence(timeout: 5))
        #expect(app.buttons["appearance.system"].isSelected)
        #expect(app.buttons["language.system"].isSelected)
        app.buttons["appearance.dark"].tap()
        app.buttons["language.et"].tap()
        #expect(app.navigationBars["Seaded"].waitForExistence(timeout: 5))
        close.tap()
        try #require(app.staticTexts["Tartu Ilm"].waitForExistence(timeout: 5))
        #expect(temperature.label.contains("12,5"))
        app.terminate()
        app.launch()
        try #require(app.staticTexts["Tartu Ilm"].waitForExistence(timeout: 5))
        try #require(temperature.waitForExistence(timeout: 5))
        #expect(temperature.label.contains("12,5"))
        let june = NSPredicate(format: "label CONTAINS[c] 'juun' OR value CONTAINS[c] 'juun'")
        #expect(app.descendants(matching: .any).matching(june).firstMatch.exists)
        settings.tap()
        try #require(close.waitForExistence(timeout: 5))
        #expect(app.buttons["appearance.dark"].isSelected)
        #expect(app.buttons["language.et"].isSelected)
        app.buttons["appearance.light"].tap()
        app.buttons["language.en"].tap()
        #expect(app.buttons["appearance.light"].isSelected)
        #expect(app.buttons["language.en"].isSelected)
        close.tap()
        try #require(app.staticTexts["Tartu Weather"].waitForExistence(timeout: 5))
        #expect(temperature.label.contains("12.5"))
        let englishJune = NSPredicate(format: "label CONTAINS 'Jun' OR value CONTAINS 'Jun'")
        #expect(app.descendants(matching: .any).matching(englishJune).firstMatch.exists)
        settings.tap()
        app.buttons["appearance.system"].tap()
        app.buttons["language.system"].tap()
        #expect(app.buttons["appearance.system"].isSelected)
        #expect(app.buttons["language.system"].isSelected)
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
        #expect(app.staticTexts["cameraError"].waitForExistence(timeout: 5))
        #expect(!app.descendants(matching: .any)["refreshError"].exists)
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
        app.launchEnvironment["WEATHER_SETTINGS_SUITE"] = UUID().uuidString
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

    @Test func chartSelectionAndReturn() throws {
        let app = launch("charts")
        defer { app.terminate() }
        let charts = app.buttons.matching(identifier: "historyChart")
        let chart = charts.element(boundBy: 0)
        try #require(chart.waitForExistence(timeout: 10))
        if !chart.isHittable { app.swipeUp() }
        let originalY = chart.frame.minY
        chart.tap()
        let previous = app.buttons["previousReading"]
        let next = app.buttons["nextReading"]
        try #require(previous.waitForExistence(timeout: 5))
        #expect(!next.isEnabled)
        let plot = app.descendants(matching: .any)["detailPlot"]
        plot.coordinate(withNormalizedOffset: CGVector(dx: 0.47, dy: 0.5)).tap()
        let reading = app.descendants(matching: .any)["selectedReading"]
        #expect(reading.label.contains("–"))
        for _ in 0..<3 { previous.tap() }
        #expect(!previous.isEnabled)
        #expect(reading.label.contains("°C"))
        next.tap()
        #expect(previous.isEnabled)
        app.buttons["closeChart"].tap()
        try #require(previous.waitForNonExistence(timeout: 5))
        #expect(abs(chart.frame.minY - originalY) < 2)
        let rain = charts.element(boundBy: 1)
        if !rain.isHittable { app.swipeUp() }
        rain.tap()
        try #require(app.buttons["closeChart"].waitForExistence(timeout: 5))
        for label in ["Total precipitation", "Last hour", "Wettest hour"] {
            let match = NSPredicate(format: "label CONTAINS %@", label)
            #expect(app.descendants(matching: .any).matching(match).firstMatch.exists)
        }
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
