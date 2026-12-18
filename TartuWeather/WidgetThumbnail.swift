import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated struct WidgetThumbnail: Sendable {
    let time: Date
    let image: CGImage

    private struct Record: Codable {
        let time: Date
        let jpeg: Data
    }

    static var sharedFile: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.ee.priitlatt.TartuWeather")?
            .appending(path: "Library/Caches/widget-camera.plist")
    }

    static func read(from file: URL?) -> Self? {
        guard let file, let bytes = try? Data(contentsOf: file),
              let record = try? PropertyListDecoder().decode(Record.self, from: bytes),
              let source = CGImageSourceCreateWithData(record.jpeg as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return Self(time: record.time, image: image)
    }

    // Only the app writes this file. Keep the capture time and reduced image together.
    static func save(jpeg: Data, time: Date, to file: URL) throws -> Bool {
        if let existing = read(from: file), existing.time >= time { return false }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 720
        ]
        let buffer = NSMutableData()
        guard let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let output = CGImageDestinationCreateWithData(buffer, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw URLError(.cannotDecodeContentData) }
        CGImageDestinationAddImage(output, image, nil)
        guard CGImageDestinationFinalize(output) else { throw URLError(.cannotCreateFile) }
        let data = try PropertyListEncoder().encode(Record(time: time, jpeg: buffer as Data))
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        return true
    }
}
