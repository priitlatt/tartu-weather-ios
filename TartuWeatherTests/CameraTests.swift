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
