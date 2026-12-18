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

    @Test func migrationPreservesNewestFile() async throws {
        let shared = directory.appending(path: "shared")
        let data = Data(#"{"time":100,"values":{"temperature":0}}"#.utf8)
        _ = try await store(returning: data).refresh()
        let migrated = WeatherStore(directory: shared, legacyDirectory: directory)
        #expect(try await migrated.cachedWeather()?.temperature == 0)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
        #expect(try Data(contentsOf: shared.appending(path: "now.json")) == data)
        try Data(#"{"time":90,"values":{}}"#.utf8).write(to: fileURL)
        #expect(try await migrated.cachedWeather()?.temperature == 0)
    }

    @Test func widgetTimelineReadsAppGroupFile() async throws {
        let group = try #require(FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.ee.priitlatt.TartuWeather"
        ))
        let folder = group.appending(path: "Library/Caches/Tests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let bundle = Bundle(for: WeatherStoreTests.self)
        let fixture = try #require(bundle.url(forResource: "now", withExtension: "json"))
        let data = try Data(contentsOf: fixture)
        let client = WeatherClient { url in
            let response = try #require(HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: nil, headerFields: nil
            ))
            return (data, response)
        }
        let app = WeatherStore(client: client, directory: folder)
        let saved = try await app.refresh()
        #expect(try Data(contentsOf: folder.appending(path: "now.json")) == data)

        let offline = WeatherClient { _ in throw URLError(.notConnectedToInternet) }
        let widget = WeatherStore(client: offline, directory: folder)
        let entries = await WeatherTimeline.load(store: widget, now: saved.time)
        #expect(entries.first?.weather?.time == saved.time)
        #expect(entries.first?.weather?.temperature == 0.91)
        #expect(entries.map(\.stale) == [false, true])
    }

    @Test func widgetReadsAppRefreshAndExpiresOffline() async throws {
        let offline = WeatherClient { _ in throw URLError(.notConnectedToInternet) }
        let widget = WeatherStore(client: offline, directory: directory)
        let now = Date(timeIntervalSince1970: 100)
        let empty = await WeatherTimeline.load(store: widget, now: now)
        #expect(empty.count == 1)
        #expect(empty.first?.weather == nil)
        let app = store(returning: Data(#"{"time":100,"max_age":60,"values":{"baro":1013,"wind":0}}"#.utf8))
        _ = try await app.refresh()
        let fresh = await WeatherTimeline.load(store: widget, now: now)
        #expect(fresh.map(\.stale) == [false, true])
        #expect(fresh.last?.date == now.addingTimeInterval(61))
        #expect(fresh.first?.weather?.windSpeed == 0)
        let old = await WeatherTimeline.load(store: widget, now: now.addingTimeInterval(80))
        #expect(old.map(\.stale) == [true])
        #expect(old.first?.weather?.pressure == 1013)
        let newer = store(returning: Data(#"{"time":180,"values":{"temperature":5}}"#.utf8))
        let updated = await WeatherTimeline.load(store: newer, now: now.addingTimeInterval(80))
        #expect(updated.first?.weather?.temperature == 5)
        #expect(try await widget.cachedWeather()?.temperature == 5)
    }
}
