import Testing
import XCUIAutomation

@MainActor
@Suite(.serialized)
struct TartuWeatherUITests {
    @Test(arguments: [
        ("et", "Tartu Ilm", "Tartu Ülikooli ilmajaam"),
        ("en", "Tartu Weather", "University of Tartu Weather Station")
    ])
    func homeScreen(language: String, title: String, station: String) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))"]
        app.launch()
        defer { app.terminate() }

        try #require(app.staticTexts[title].waitForExistence(timeout: 5))
        let link = app.descendants(matching: .any)["weatherStationLink"]
        try #require(link.exists)
        #expect(link.label == station)
        #expect(link.isHittable)
        #expect(!app.buttons["Add Item"].exists)
    }
}
