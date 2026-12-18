import Foundation
import ImageIO
import CoreTransferable
import UniformTypeIdentifiers

nonisolated struct CameraFrame: Decodable, Sendable {
    let id: String
    let time: Date
    let imageURL: URL

    private enum CodingKeys: String, CodingKey { case frame }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decode(String.self, forKey: .frame)
        let stamp = String(id.prefix(14))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .gmt
        formatter.dateFormat = "yyyyMMddHHmmss"
        guard stamp.count == 14, stamp.allSatisfy(\.isNumber),
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }),
              let time = formatter.date(from: stamp), formatter.string(from: time) == stamp,
              let url = URL(string: "https://meteo.physic.ut.ee/webcam/uus/live/\(id)-pisike.jpg") else {
            throw DecodingError.dataCorruptedError(forKey: .frame, in: container,
                                                   debugDescription: "Invalid camera frame ID")
        }
        self.id = id
        self.time = time
        imageURL = url
    }

    var expiry: Date { time.addingTimeInterval(600) }

    func isStale(at date: Date) -> Bool { date > expiry }
}

nonisolated struct CameraPicture: Sendable, Identifiable, Transferable {
    var id: String { frame.id }
    let jpeg: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .jpeg) { $0.jpeg }
    }

    let frame: CameraFrame
    let image: CGImage

    init(frame: CameraFrame, bytes: Data) throws {
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, options),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete else {
            throw URLError(.cannotDecodeContentData)
        }
        self.frame = frame
        self.image = image
        jpeg = bytes
    }
}

actor CameraStore {
    private struct Cache: Codable {
        let frame: String
        let image: Data
    }

    private let file: URL
    private let load: WeatherClient.Transport
    private var current: CameraPicture?
    private var pending: Task<CameraPicture, Error>?

    init(directory: URL = .cachesDirectory,
         load: @escaping WeatherClient.Transport = { try await URLSession.shared.data(from: $0) }) {
        file = directory.appending(path: "camera.plist")
        self.load = load
    }

    func cachedPicture() -> CameraPicture? {
        if let current { return current }
        guard let bytes = try? Data(contentsOf: file) else { return nil }
        let decoder = PropertyListDecoder()
        guard let frame = try? decoder.decode(CameraFrame.self, from: bytes),
              let cache = try? decoder.decode(Cache.self, from: bytes) else { return nil }
        current = try? CameraPicture(frame: frame, bytes: cache.image)
        return current
    }

    func publishThumbnail(_ picture: CameraPicture) -> Bool {
        guard let file = WidgetThumbnail.sharedFile else { return false }
        return (try? WidgetThumbnail.save(jpeg: picture.jpeg, time: picture.frame.time, to: file)) == true
    }

    func refresh() async throws -> CameraPicture {
        if let pending { return try await pending.value }
        let task = Task { try await update() }
        pending = task
        defer { pending = nil }
        return try await task.value
    }

    private func update() async throws -> CameraPicture {
        guard let url = URL(string: "https://meteo.physic.ut.ee/api/v1/camera") else {
            throw URLError(.badURL)
        }
        let metadata = try await fetch(url)
        let frame = try JSONDecoder().decode(CameraFrame.self, from: metadata)
        if let saved = cachedPicture(), saved.frame.time >= frame.time { return saved }

        let bytes = try await fetch(frame.imageURL)
        let picture = try CameraPicture(frame: frame, bytes: bytes)
        // Atomically pair the validated image with the ID that encodes its capture time.
        let cache = try PropertyListEncoder().encode(Cache(frame: frame.id, image: bytes))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try cache.write(to: file, options: .atomic)
        current = picture
        return picture
    }

    private func fetch(_ url: URL) async throws -> Data {
        let (data, response) = try await load(url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
