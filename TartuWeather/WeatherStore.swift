import Darwin
import Foundation

actor WeatherStore {
    private let client: WeatherClient
    private let fileURL: URL
    private let legacyFile: URL?

    init(client: WeatherClient = WeatherClient(), directory: URL? = nil, legacyDirectory: URL? = nil) {
        self.client = client
        let shared = directory ?? FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: "group.ee.priitlatt.TartuWeather"
        )?.appending(path: "Library/Caches")
        fileURL = (shared ?? .cachesDirectory).appending(path: "now.json")
        let old = legacyDirectory ?? (directory == nil ? URL.cachesDirectory : nil)
        legacyFile = old == shared || shared == nil ? nil : old?.appending(path: "now.json")
    }

    private func read(_ url: URL) throws -> (weather: WeatherData, data: Data)? {
        do {
            let data = try Data(contentsOf: url)
            return (try JSONDecoder().decode(WeatherData.self, from: data), data)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        } catch is DecodingError {
            return nil
        }
    }

    // Actors serialize one process only. Lock a stable sibling while replacing now.json atomically.
    private func update(_ incoming: (weather: WeatherData, data: Data)?) throws -> WeatherData? {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let lock = open(directory.appending(path: "now.lock").path, O_CREAT | O_RDWR, 0o600)
        guard lock >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(lock) }
        guard flock(lock, LOCK_EX) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }

        var current = try read(fileURL)
        if let legacyFile, let old = try read(legacyFile) {
            if old.weather.time > (current?.weather.time ?? .distantPast) {
                try old.data.write(to: fileURL, options: .atomic)
                current = old
            }
            try? FileManager.default.removeItem(at: legacyFile)
        }
        if let incoming, incoming.weather.time >= (current?.weather.time ?? .distantPast) {
            try incoming.data.write(to: fileURL, options: .atomic)
            return incoming.weather
        }
        return current?.weather
    }

    func cachedWeather() throws -> WeatherData? {
        try update(nil)
    }

    func refresh() async throws -> WeatherData {
        let result = try await client.fetch()
        try Task.checkCancellation()
        return try update(result) ?? result.weather
    }
}
