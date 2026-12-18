import Foundation
import Testing
@testable import TartuWeather

final class WeatherStoreTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var fileURL: URL { directory.appending(path: "now.json") }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func store(returning data: Data) -> WeatherStore {
        let client = WeatherClient { url in
            let response = try #require(HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: nil, headerFields: nil
            ))
            return (data, response)
        }
        return WeatherStore(client: client, directory: directory)
    }

    @Test func firstLaunchAndOfflineRestart() async throws {
        let bundle = Bundle(for: WeatherStoreTests.self)
        let url = try #require(bundle.url(forResource: "now", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let store = store(returning: data)
        #expect(try await store.cachedWeather() == nil)
        let weather = try await store.refresh()
        #expect(weather.temperature == 0.91)
        #expect(try Data(contentsOf: fileURL) == data)

        let offline = WeatherClient { _ in throw URLError(.notConnectedToInternet) }
        let restarted = WeatherStore(client: offline, directory: directory)
        #expect(try await restarted.cachedWeather()?.time == weather.time)
        await #expect(throws: URLError(.notConnectedToInternet)) {
            try await restarted.refresh()
        }
        #expect(try await restarted.cachedWeather()?.temperature == 0.91)
        #expect(try Data(contentsOf: fileURL) == data)
    }

    @Test func repairsCorruptCacheOnRefresh() async throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: fileURL)
        let store = store(returning: Data(#"{"time":100,"values":{"wind":3}}"#.utf8))
        #expect(try await store.cachedWeather() == nil)
        _ = try await store.refresh()
        #expect(try await store.cachedWeather()?.windSpeed == 3)
    }

    @Test func invalidResponsePreservesCache() async throws {
        let valid = Data(#"{"time":100,"values":{"wind":3}}"#.utf8)
        _ = try await store(returning: valid).refresh()
        let invalid = store(returning: Data(#"{"time":101}"#.utf8))
        await #expect(throws: DecodingError.self) {
            try await invalid.refresh()
        }
        #expect(try Data(contentsOf: fileURL) == valid)
    }

    @Test func newestObservationWinsRegardlessOfArrivalOrder() async throws {
        let older = store(returning: Data(#"{"time":100,"values":{"wind":3}}"#.utf8))
        let latest = Data(#"{"time":200,"values":{"wind":4}}"#.utf8)
        _ = try await older.refresh()
        _ = try await store(returning: latest).refresh()
        let result = try await older.refresh()
        #expect(result.windSpeed == 4)
        #expect(try Data(contentsOf: fileURL) == latest)
    }
}
