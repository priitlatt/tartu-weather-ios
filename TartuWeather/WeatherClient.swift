import Foundation

nonisolated struct WeatherClient: Sendable {
    enum ResponseError: Error, Equatable {
        case nonHTTP
        case httpStatus(Int)
    }

    typealias Transport = @Sendable (URL) async throws -> (Data, URLResponse)
    private let load: Transport

    init(load: @escaping Transport = { try await URLSession.shared.data(from: $0) }) {
        self.load = load
    }

    // Keep the original payload so caching can preserve fields the model doesn't decode yet.
    func fetch() async throws -> (weather: WeatherData, data: Data) {
        try Task.checkCancellation()
        guard let url = URL(string: "https://meteo.physic.ut.ee/api/v1/now") else {
            throw URLError(.badURL)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await load(url)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        }

        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else {
            throw ResponseError.nonHTTP
        }
        guard (200..<300).contains(http.statusCode) else {
            throw ResponseError.httpStatus(http.statusCode)
        }

        let weather = try JSONDecoder().decode(WeatherData.self, from: data)
        try Task.checkCancellation()
        return (weather, data)
    }
}
