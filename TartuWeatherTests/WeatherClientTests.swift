import Foundation
import Testing
@testable import TartuWeather

struct WeatherClientTests {
    private final class BundleToken {}

    private func client(status: Int, data: Data) -> WeatherClient {
        WeatherClient { url in
            #expect(url.absoluteString == "https://meteo.physic.ut.ee/api/v1/now")
            let response = try #require(HTTPURLResponse(
                url: url, statusCode: status, httpVersion: nil, headerFields: nil
            ))
            return (data, response)
        }
    }

    @Test func loadsStationResponse() async throws {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "now", withExtension: "json"))
        let data = try Data(contentsOf: url)
        let result = try await client(status: 200, data: data).fetch()
        #expect(result.weather.temperature == 0.91)
        #expect(result.data == data)
    }

    @Test func rejectsServerErrorBeforeDecoding() async {
        await #expect(throws: WeatherClient.ResponseError.httpStatus(500)) {
            try await client(status: 500, data: Data()).fetch()
        }
    }

    @Test func rejectsNonHTTPResponse() async {
        let client = WeatherClient { url in
            (Data(), URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil))
        }
        await #expect(throws: WeatherClient.ResponseError.nonHTTP) {
            try await client.fetch()
        }
    }

    @Test func preservesTimeout() async {
        let client = WeatherClient { _ in throw URLError(.timedOut) }
        await #expect(throws: URLError(.timedOut)) {
            try await client.fetch()
        }
    }

    @Test func convertsSessionCancellation() async {
        let client = WeatherClient { _ in throw URLError(.cancelled) }
        await #expect(throws: CancellationError.self) {
            try await client.fetch()
        }
    }

    @Test func cancelledTaskDiscardsResponse() async {
        let client = WeatherClient { url in
            withUnsafeCurrentTask { $0?.cancel() }
            return (Data(), URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil))
        }
        let task = Task { try await client.fetch() }
        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }

    @Test func reportsInvalidJSON() async {
        await #expect(throws: DecodingError.self) {
            try await client(status: 200, data: Data("invalid".utf8)).fetch()
        }
    }
}
