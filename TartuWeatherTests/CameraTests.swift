import Foundation
import CoreTransferable
import UniformTypeIdentifiers
import Testing
import UIKit
@testable import TartuWeather

final class CameraTests {
    private let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func fixture() throws -> Data {
        let bundle = Bundle(for: CameraTests.self)
        let url = try #require(bundle.url(forResource: "camera", withExtension: "json"))
        return try Data(contentsOf: url)
    }

    @MainActor
    @Test func widgetThumbnailWithoutHistory() throws {
        let file = directory.appending(path: "thumbnail.plist")
        let time = Date(timeIntervalSince1970: 100)
        let bounds = CGRect(x: 0, y: 0, width: 800, height: 400)
        let jpeg = UIGraphicsImageRenderer(bounds: bounds).jpegData(withCompressionQuality: 1) {
            UIColor.blue.setFill()
            $0.fill(bounds)
        }
        #expect(WidgetThumbnail.read(from: file) == nil)
        #expect(try WidgetThumbnail.save(jpeg: jpeg, time: time, to: file))
        #expect(try !WidgetThumbnail.save(jpeg: jpeg, time: time.addingTimeInterval(-1), to: file))
        #expect(throws: URLError.self) {
            try WidgetThumbnail.save(jpeg: Data(), time: time.addingTimeInterval(1), to: file)
        }
        let thumbnail = try #require(WidgetThumbnail.read(from: file))
        #expect(thumbnail.time == time)
        #expect(thumbnail.image.width == 720)
        #expect(thumbnail.image.height == 360)
        let data = Data(#"{"time":120,"values":{"temperature":0}}"#.utf8)
        let weather = try JSONDecoder().decode(WeatherData.self, from: data)
        let entry = WeatherTimeline(date: weather.time, weather: weather, thumbnail: thumbnail)
        #expect(entry.chart == nil)
        #expect(entry.thumbnail?.time != entry.weather?.time)
        #expect(entry.weather?.temperature == 0)
    }

    @Test func widgetHistoryWithoutThumbnail() throws {
        let file = directory.appending(path: "thumbnail.plist")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: file)
        let data = Data("""
        {"time":180,"values":{"temperature":-2},"step":60,
         "series":{"time":[0,60,120,180],"temperature.mean":[0,1,null,-2]}}
        """.utf8)
        let weather = try JSONDecoder().decode(WeatherData.self, from: data)
        let entry = WeatherTimeline(date: weather.time, weather: weather, thumbnail: WidgetThumbnail.read(from: file))
        #expect(entry.thumbnail == nil)
        #expect(entry.chart?.samples.map(\.mean) == [0, 1, -2])
        #expect(entry.chart?.samples.map(\.segment) == [1, 1, 2])
        #expect(entry.weather?.temperature == -2)
    }

    @Test func widgetChartSelection() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(WidgetMetric.selected(in: defaults) == .temperature)
        defaults.set("unknown", forKey: WidgetMetric.key)
        #expect(WidgetMetric.selected(in: defaults) == .temperature)
        let data = Data("""
        {"time":60,"values":{},"step":60,"series":{"time":[0,60],
         "temperature.mean":[-2,0],"baro.mean":[1000,1001],"precip.sum":[0.25,0.5],
         "wind.mean":[2,3],"relhum.mean":[70,72],"irradiance.mean":[100,110]}}
        """.utf8)
        let weather = try JSONDecoder().decode(WeatherData.self, from: data)
        var entry = WeatherTimeline(date: weather.time, weather: weather)
        #expect(entry.chart?.samples.map(\.mean) == [-2, 0])
        for (metric, expected) in [(WidgetMetric.pressure, 1001.0), (.humidity, 72), (.wind, 3), (.irradiance, 110)] {
            defaults.set(metric.rawValue, forKey: WidgetMetric.key)
            entry.metric = WidgetMetric.selected(in: UserDefaults(suiteName: suite))
            #expect(entry.chart?.samples.last?.mean == expected)
        }
        entry.metric = .precipitation
        #expect(entry.chart?.bars.map(\.value) == [0.75])
    }

    @Test func dayVideoMatchesAndroid() async throws {
        let bundle = Bundle(for: CameraTests.self)
        let file = try #require(bundle.url(forResource: "day", withExtension: "json"))
        let data = try Data(contentsOf: file)
        let video = try await DayVideo.fetch { url in
            #expect(url.absoluteString == "https://meteo.physic.ut.ee/webcam/uus/day.json")
            let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            return (data, response)
        }
        #expect(video.url.absoluteString == "https://meteo.physic.ut.ee/webcam/uus/day-1797505200.webm")
    }

    @Test(arguments: ["", "../day-1.webm", "https://example.org/day-1.webm", "day-1.webm?x"])
    func invalidDayVideo(_ name: String) throws {
        let data = try JSONEncoder().encode(["video": name])
        #expect(throws: URLError.self) { try JSONDecoder().decode(DayVideo.self, from: data) }
    }

    @Test func missingDayVideo() async throws {
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(DayVideo.self, from: Data("{}".utf8)) }
        await #expect(throws: URLError.self) {
            try await DayVideo.fetch { url in
                let response = try #require(HTTPURLResponse(url: url, statusCode: 404, httpVersion: nil, headerFields: nil))
                return (Data(), response)
            }
        }
    }

    @Test func stationFrameMatchesAndroid() throws {
        let frame = try JSONDecoder().decode(CameraFrame.self, from: fixture())
        #expect(frame.id == "20261217111510-a92aa0f6c6")
        #expect(frame.time.timeIntervalSince1970 == 1_797_506_110)
        #expect(frame.imageURL.absoluteString == "https://meteo.physic.ut.ee/webcam/uus/live/20261217111510-a92aa0f6c6-pisike.jpg")
        #expect(!frame.isStale(at: frame.time.addingTimeInterval(600)))
        #expect(frame.isStale(at: frame.time.addingTimeInterval(601)))
    }

    @Test(arguments: ["", "latest", "20261317111510-x", "20260230111510", "2026121711151x", "20261217111510/../x"])
    func invalidFrame(_ id: String) throws {
        let data = try JSONEncoder().encode(["frame": id])
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(CameraFrame.self, from: data)
        }
    }

    private func store(metadata: Data, image: Data? = nil) -> CameraStore {
        CameraStore(directory: directory) { url in
            let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            if url.absoluteString == "https://meteo.physic.ut.ee/api/v1/camera" {
                return (metadata, response)
            }
            // A metadata-only stub fails the test on any unexpected image request.
            return (try #require(image), response)
        }
    }

    @MainActor
    @Test func cacheSurvivesRestartAndFailedUpdates() async throws {
        let metadata = try fixture()
        let jpeg = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 6)).jpegData(withCompressionQuality: 1) {
            UIColor.blue.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 8, height: 6))
        }
        let initial = store(metadata: metadata, image: jpeg)
        #expect(await initial.cachedPicture() == nil)
        let saved = try await initial.refresh()
        let restarted = store(metadata: metadata)
        let reused = try await restarted.refresh()
        #expect(reused.frame.id == saved.frame.id)
        #expect(reused.image.width == saved.image.width)

        let newer = Data(#"{"frame":"20261217111610-next"}"#.utf8)
        let broken = store(metadata: newer, image: Data("not an image".utf8))
        await #expect(throws: URLError.self) { try await broken.refresh() }
        let offline = CameraStore(directory: directory) { _ in throw URLError(.notConnectedToInternet) }
        await #expect(throws: URLError.self) { try await offline.refresh() }
        let restored = await offline.cachedPicture()
        #expect(restored?.frame.time == saved.frame.time)
        #expect(restored?.image.height == saved.image.height)
    }

    @MainActor
    @Test func sharingKeepsOpenedFrameAfterRefresh() async throws {
        func jpeg(_ color: UIColor) -> Data {
            UIGraphicsImageRenderer(size: CGSize(width: 8, height: 6)).jpegData(withCompressionQuality: 1) {
                color.setFill()
                $0.fill(CGRect(x: 0, y: 0, width: 8, height: 6))
            }
        }
        let original = jpeg(.blue)
        let first = store(metadata: try fixture(), image: original)
        var latest = try await first.refresh()
        let viewer = CameraViewer(picture: latest)
        let updated = store(metadata: Data(#"{"frame":"20261217111610-next"}"#.utf8), image: jpeg(.red))
        latest = try await updated.refresh()
        #expect(latest.id != viewer.picture.id)
        #expect(latest.jpeg != original)
        let shared = try await viewer.picture.exported(as: .jpeg)
        #expect(shared == original)
    }
}
