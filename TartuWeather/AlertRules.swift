import Foundation

nonisolated struct AlertSettings: Codable, Equatable, Sendable {
    var cold = false
    var coldThreshold = 0
    var wind = false
    var windThreshold = 15
    var rain = false

    var anyEnabled: Bool { cold || wind || rain }

    func clamped() -> Self {
        var settings = self
        settings.coldThreshold = min(5, max(-30, coldThreshold))
        settings.windThreshold = min(30, max(8, windThreshold))
        return settings
    }
}

nonisolated struct AlertState: Codable, Equatable, Sendable {
    struct Rule: Codable, Equatable, Sendable {
        let triggered: Bool
        let threshold: Int
    }

    var readingTime = Date(timeIntervalSince1970: 0)
    var cold: Rule?
    var wind: Rule?
    var rain: Rule?

    static func restored(from data: Data?) -> Self {
        data.flatMap { try? JSONDecoder().decode(Self.self, from: $0) } ?? Self()
    }
}

nonisolated struct WeatherAlert: Equatable, Sendable {
    enum Kind: Sendable { case cold, wind, rain }

    let kind: Kind
    let value: Double
    let threshold: Int
}

nonisolated enum AlertRules {
    struct Input: Sendable {
        let time: Date
        let temperature: Double?
        let gust: Double?
        let precipitationLastHour: Double?
        let dryHour: Bool
    }

    struct Evaluation: Sendable {
        let alerts: [WeatherAlert]
        let state: AlertState
    }

    static func input(from data: WeatherData, at now: Date) -> Input? {
        guard !data.isStale(at: now) else { return nil }
        let series = data.series.flatMap { history -> WeatherSeries? in
            guard let end = history.time.last, data.time.timeIntervalSince(end) <= data.maxAge else {
                return nil
            }
            return history
        }
        return Input(
            time: data.time,
            temperature: data.temperature,
            gust: series?.gust(windowSeconds: 1800),
            precipitationLastHour: series?.hasLastHourPrecipitation == true ? series?.precipitationLastHour : nil,
            dryHour: series?.isLastHourDry ?? false
        )
    }

    static func evaluate(_ input: Input?, settings: AlertSettings, state: AlertState) -> Evaluation {
        var next = state
        if !settings.cold { next.cold = nil }
        if !settings.wind { next.wind = nil }
        if !settings.rain { next.rain = nil }
        guard let input, input.time > state.readingTime else {
            return Evaluation(alerts: [], state: next)
        }

        next.readingTime = input.time
        var alerts: [WeatherAlert] = []

        func step(
            _ kind: WeatherAlert.Kind, previous: AlertState.Rule?, threshold: Int, value: Double?,
            holds: (Double) -> Bool, recovered: (Double) -> Bool
        ) -> AlertState.Rule? {
            guard let value else { return previous }
            // A new or changed limit establishes a baseline without sending an alert.
            guard let previous, previous.threshold == threshold else {
                return AlertState.Rule(triggered: holds(value), threshold: threshold)
            }
            if previous.triggered {
                return recovered(value) ? AlertState.Rule(triggered: false, threshold: threshold) : previous
            }
            guard holds(value) else { return previous }
            alerts.append(WeatherAlert(kind: kind, value: value, threshold: threshold))
            return AlertState.Rule(triggered: true, threshold: threshold)
        }

        if settings.cold {
            let limit = Double(settings.coldThreshold)
            next.cold = step(
                .cold, previous: state.cold, threshold: settings.coldThreshold, value: input.temperature,
                holds: { $0 < limit }, recovered: { $0 >= limit + 1 }
            )
        }
        if settings.wind {
            let limit = Double(settings.windThreshold)
            next.wind = step(
                .wind, previous: state.wind, threshold: settings.windThreshold, value: input.gust,
                holds: { $0 >= limit }, recovered: { $0 < limit - 3 }
            )
        }
        if settings.rain {
            // Rain has no configurable limit. Only a full dry hour resets the rule.
            next.rain = step(
                .rain, previous: state.rain, threshold: 0, value: input.precipitationLastHour,
                holds: { $0 >= 0.1 }, recovered: { _ in input.dryHour }
            )
        }
        return Evaluation(alerts: alerts, state: next)
    }
}
