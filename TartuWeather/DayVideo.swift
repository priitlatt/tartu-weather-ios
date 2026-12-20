import Foundation

nonisolated struct DayVideo: Decodable, Sendable {
    let url: URL

    private enum CodingKeys: String, CodingKey { case video }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let name = try values.decode(String.self, forKey: .video)
        guard name.wholeMatch(of: /day-[0-9]+\.webm/) != nil,
              let url = URL(string: "https://meteo.physic.ut.ee/webcam/uus/\(name)") else {
            throw URLError(.badURL)
        }
        self.url = url
    }

    // The decoder restricts the interpolated filename to day-<digits>.webm.
    var playerHTML: String {
        """
        <!doctype html>
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
        body { margin: 0; background: black }
        video { display: block; width: 100%; height: 100dvh; object-fit: contain }
        </style>
        <video controls autoplay muted playsinline onerror="document.title='media-error'"
               src="\(url.absoluteString)"></video>
        """
    }

    static func loadForPlayback() async throws -> DayVideo {
        #if DEBUG
        if ProcessInfo.processInfo.environment["WEATHER_UI_SCENARIO"] != nil {
            return try await fetch { url in
                guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
                else { throw URLError(.badServerResponse) }
                return (Data("{}".utf8), response)
            }
        }
        #endif
        return try await fetch()
    }

    static func fetch(load: WeatherClient.Transport = { try await URLSession.shared.data(from: $0) }) async throws -> DayVideo {
        guard let url = URL(string: "https://meteo.physic.ut.ee/webcam/uus/day.json") else {
            throw URLError(.badURL)
        }
        let (data, response) = try await load(url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Self.self, from: data)
    }
}
