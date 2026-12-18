import Foundation

nonisolated struct WeatherChartData {
    enum Summary {
        case range(minimum: Double, average: Double, maximum: Double)
        case precipitation(total: Double, peak: Double)
    }

    let summary: Summary?
    struct Sample {
        let time: Date
        let mean: Double
        let low: Double
        let high: Double
        let segment: Int
        let isolated: Bool
    }

    let samples: [Sample]
    let bars: [WeatherSeries.Point]
    let arrows: [WeatherSeries.Point]
    let ticks: [Double]

    init(band: WeatherSeries.Band, step: Int, includeZero: Bool = false,
         arrows: [WeatherSeries.Point] = []) {
        func connected(_ index: Int) -> Bool {
            guard index > 0, index < band.time.count,
                  band.mean[index - 1] != nil, band.mean[index] != nil else { return false }
            return band.time[index].timeIntervalSince(band.time[index - 1]) <= Double(step)
        }

        // Separate series prevent Charts from joining points across gaps.
        var segment = 0
        let points: [Sample] = band.time.indices.compactMap { index in
            guard let mean = band.mean[index] else { return nil }
            let starts = !connected(index)
            if starts { segment += 1 }
            return Sample(time: band.time[index], mean: mean, low: band.minimum[index] ?? mean,
                          high: band.maximum[index] ?? mean, segment: segment,
                          isolated: starts && !connected(index + 1))
        }
        samples = points
        if let minimum = band.lowest, let average = band.average, let maximum = band.highest {
            summary = .range(minimum: minimum.value, average: average, maximum: maximum.value)
        } else {
            summary = nil
        }
        bars = []
        self.arrows = arrows
        ticks = Self.scale(points.flatMap { [$0.low, $0.mean, $0.high] }, includeZero: includeZero)
    }

    init(precipitation: [WeatherSeries.Point]) {
        samples = []
        arrows = []
        bars = precipitation
        summary = precipitation.map(\.value).max().map { peak in
            .precipitation(total: precipitation.reduce(0) { $0 + $1.value }, peak: peak)
        }
        ticks = Self.scale(precipitation.map(\.value), includeZero: true)
    }

    // Round the interval up to a readable multiple of a power of ten.
    static func scale(_ values: [Double], includeZero: Bool = false) -> [Double] {
        guard var low = values.min(), let high = values.max() else { return [] }
        if includeZero { low = min(low, 0) }
        let span = high - low
        let raw = (span < 1e-9 ? 1 : span) / 3
        let magnitude = pow(10, floor(log10(raw)))
        guard let factor = [1.0, 2, 2.5, 5, 10].first(where: { $0 * magnitude >= raw - 1e-12 })
        else { return [] }
        let step = factor * magnitude
        let first = floor(low / step + 1e-9)
        let last = ceil((low + raw * 3) / step - 1e-9)
        guard last > first, last - first < 10 else { return [] }
        return (0...Int((last - first).rounded())).map {
            ((first + Double($0)) * step * 1e9).rounded() / 1e9
        }
    }
}

nonisolated extension WeatherSeries {
    var windArrows: [Point] {
        let window = 3.0 * 3600
        var vectors: [Double: (x: Double, y: Double)] = [:]
        for index in time.indices {
            guard let x = windX[index], let y = windY[index] else { continue }
            let start = floor(time[index].timeIntervalSince1970 / window) * window
            vectors[start, default: (0, 0)].x += x
            vectors[start, default: (0, 0)].y += y
        }
        return vectors.compactMap { start, vector -> Point? in
            guard hypot(vector.x, vector.y) >= 1e-6 else { return nil }
            // Station vectors point upwind. Rotate the bearing to point downwind.
            let bearing = atan2(vector.x, vector.y) * 180 / .pi + 180
            return Point(time: Date(timeIntervalSince1970: start + window / 2),
                         value: bearing.truncatingRemainder(dividingBy: 360))
        }.sorted { $0.time < $1.time }
    }
}

nonisolated struct WeatherChartAxis {
    let domain: ClosedRange<Date>
    let hours: [Date]
    let nights: [DateInterval]

    init?(_ series: WeatherSeries) {
        guard let start = series.time.first, let last = series.time.last else { return nil }
        let end = last.addingTimeInterval(Double(series.step))
        guard end > start, end.timeIntervalSince(start) <= 48 * 3600 else { return nil }
        domain = start...end
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = SunTimes.stationZone
        guard var hour = calendar.dateInterval(of: .hour, for: start)?.start else { return nil }
        var marks: [Date] = []
        var shading: [DateInterval] = []
        while hour < end {
            if hour >= start, calendar.component(.hour, from: hour).isMultiple(of: 6) {
                marks.append(hour)
            }
            let next = hour.addingTimeInterval(3600)
            if let sun = SunTimes(observation: hour) {
                let left = max(start, hour)
                let right = min(end, next)
                if left < sun.sunrise {
                    shading.append(DateInterval(start: left, end: min(right, sun.sunrise)))
                } else if right > sun.sunset {
                    shading.append(DateInterval(start: max(left, sun.sunset), end: right))
                }
            }
            hour = next
        }
        hours = marks
        nights = shading
    }
}
