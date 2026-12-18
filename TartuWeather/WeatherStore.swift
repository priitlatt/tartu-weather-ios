import Foundation

actor WeatherStore {
    private let client: WeatherClient
    private let fileURL: URL

    init(client: WeatherClient = WeatherClient(), directory: URL = .cachesDirectory) {
        self.client = client
        fileURL = directory.appending(path: "now.json")
    }

    func cachedWeather() throws -> WeatherData? {
        do {
            let data = try Data(contentsOf: fileURL)
            return try JSONDecoder().decode(WeatherData.self, from: data)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch is DecodingError {
            return nil
        }
    }

    func refresh() async throws -> WeatherData {
        let result = try await client.fetch()

        // Another refresh may have finished while the network request was pending.
        // Keep the timestamp check and the write in one uninterrupted actor operation.
        if let cached = try cachedWeather(), cached.time > result.weather.time {
            return cached
        }

        try Task.checkCancellation()
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try result.data.write(to: fileURL, options: .atomic)
        return result.weather
    }
}
