import Foundation
import Testing
@testable import TartuWeather

@MainActor
struct WeatherAlertsTests {
    private final class Delivery: AlertDelivery {
        var granted = true
        var requests = 0
        var scheduled = false
        var sent: [WeatherAlert] = []
        var onRequest: (() -> Void)?

        func allowed(request: Bool) async -> Bool {
            if request {
                requests += 1
                onRequest?()
            }
            return granted
        }

        func send(_ alert: WeatherAlert, locale: Locale) async throws {
            sent.append(alert)
        }

        func schedule(_ enabled: Bool) {
            scheduled = enabled
        }
    }

    private struct Source: WeatherSource {
        let reading: WeatherData
        func cachedWeather() async throws -> WeatherData? { nil }
        func refresh() async throws -> WeatherData { reading }
    }

    private func reading(_ time: Int, _ temperature: Double) throws -> WeatherData {
        let json = #"{"time":\#(time),"values":{"temperature":\#(temperature)}}"#
        return try JSONDecoder().decode(WeatherData.self, from: Data(json.utf8))
    }

    private func enable(_ alerts: WeatherAlerts, delivery: Delivery) async {
        await withCheckedContinuation { continuation in
            delivery.onRequest = {
                delivery.onRequest = nil
                continuation.resume()
            }
            alerts.settings.cold = true
        }
    }

    @Test func foregroundBackgroundAndRelaunch() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let delivery = Delivery()
        let alerts = WeatherAlerts(file: file, delivery: delivery)
        let now = Date(timeIntervalSince1970: 1000)
        await alerts.checkPermission()
        #expect(delivery.requests == 0)
        await enable(alerts, delivery: delivery)
        alerts.settings.wind = true
        alerts.settings.coldThreshold = -2
        #expect(delivery.requests == 1)
        #expect(delivery.scheduled)
        await alerts.evaluate(try reading(900, 0), at: now)
        let crossing = Source(reading: try reading(910, -3))
        await alerts.backgroundRefresh(source: crossing, now: { now })
        #expect(delivery.sent == [WeatherAlert(kind: .cold, value: -3, threshold: -2)])
        let restored = WeatherAlerts(file: file, delivery: delivery)
        #expect(restored.settings == alerts.settings)
        await restored.evaluate(crossing.reading, at: now)
        await restored.evaluate(try reading(920, -4), at: now)
        #expect(delivery.sent.count == 1)
        await restored.evaluate(try reading(930, 1), at: now)
        await restored.evaluate(try reading(940, -4), at: now)
        #expect(delivery.sent.count == 2)
        restored.settings = AlertSettings()
        #expect(!delivery.scheduled)
        await restored.backgroundRefresh(source: Source(reading: try reading(950, 1)), now: { now })
        #expect(!WeatherAlerts(file: file, delivery: delivery).settings.anyEnabled)
        await enable(restored, delivery: delivery)
        await restored.evaluate(try reading(960, -5), at: now)
        #expect(delivery.sent.count == 2)
    }

    @Test func deniedThenAllowed() async throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let delivery = Delivery()
        delivery.granted = false
        let alerts = WeatherAlerts(file: file, delivery: delivery)
        await enable(alerts, delivery: delivery)
        #expect(alerts.blocked)
        #expect(!delivery.scheduled)
        let now = Date(timeIntervalSince1970: 1000)
        await alerts.evaluate(try reading(900, 1), at: now)
        await alerts.evaluate(try reading(910, -1), at: now)
        #expect(delivery.sent.isEmpty)
        delivery.granted = true
        await alerts.checkPermission()
        #expect(!alerts.blocked)
        #expect(delivery.scheduled)
        #expect(delivery.requests == 1)
        await alerts.evaluate(try reading(920, 1), at: now)
        await alerts.evaluate(try reading(930, -1), at: now)
        #expect(delivery.sent.count == 1)
    }
}
