//
//  EnergyAnalysis.swift
//  WattSpiritiOS
//

import Foundation

enum EnergyAnalysis {
    /// The `p1m` endpoint returns one reading per minute.
    private static let kWhPerWattSample = 1.0 / 60.0 / 1000.0

    static func samples(from chunks: [ConsumptionData]) -> [PowerSample] {
        chunks
            .flatMap(\.consumption)
            .map { PowerSample(time: Date(timeIntervalSince1970: $0.time / 1000), watts: $0.value) }
    }

    /// Sorts readings and drops the duplicates that adjoining downloads share.
    static func normalized(_ samples: [PowerSample]) -> [PowerSample] {
        var result: [PowerSample] = []
        result.reserveCapacity(samples.count)
        for sample in samples.sorted(by: { $0.time < $1.time }) where result.last?.time != sample.time {
            result.append(sample)
        }
        return result
    }

    // MARK: - Days

    static func dayRecords(
        samples: [PowerSample],
        tariff: TariffSettings,
        calendar: Calendar = .current
    ) -> [DayRecord] {
        var records: [DayRecord] = []
        var index = 0
        while index < samples.count {
            let start = calendar.startOfDay(for: samples[index].time)
            let next = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
            var end = index
            while end < samples.count, samples[end].time < next { end += 1 }
            records.append(record(samples[index..<end], start: start, next: next, tariff: tariff, calendar: calendar))
            index = max(end, index + 1)
        }
        return records
    }

    private static func record(
        _ samples: ArraySlice<PowerSample>,
        start: Date,
        next: Date,
        tariff: TariffSettings,
        calendar: Calendar
    ) -> DayRecord {
        let length = next.timeIntervalSince(start)
        let changesClock = abs(length - 86_400) > 1
        var hourly = Array(repeating: 0.0, count: 24)
        var peak = 0.0
        var offPeak = 0.0

        for sample in samples {
            let minute: Int
            if changesClock {
                let parts = calendar.dateComponents([.hour, .minute], from: sample.time)
                minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            } else {
                minute = min(1_439, Int(sample.time.timeIntervalSince(start) / 60))
            }
            let energy = Double(sample.watts) * kWhPerWattSample
            hourly[minute / 60] += energy
            if tariff.isOffPeak(minuteOfDay: minute) { offPeak += energy } else { peak += energy }
        }

        let watts = samples.map { Double($0.watts) }.sorted()
        return DayRecord(
            day: start,
            peakKWh: peak,
            offPeakKWh: offPeak,
            peakWatts: Int(watts.last ?? 0),
            alwaysOnWatts: percentile(watts, 0.05),
            hourlyKWh: hourly,
            coverage: Double(samples.count) / (length / 60)
        )
    }

    /// Mean power in fixed steps, so a day's curve stays light to draw.
    static func curve(samples: [PowerSample], from start: Date, stepMinutes: Int = 10) -> [PowerPoint] {
        let step = Double(stepMinutes * 60)
        let grouped = Dictionary(grouping: samples.drop { $0.time < start }) {
            Int($0.time.timeIntervalSince(start) / step)
        }
        return grouped.keys.sorted().map { key in
            let values = grouped[key] ?? []
            let mean = values.reduce(0.0) { $0 + Double($1.watts) } / Double(values.count)
            return PowerPoint(time: start.addingTimeInterval(Double(key) * step), watts: mean)
        }
    }

    // MARK: - Report

    static func report(
        days allDays: [DayRecord],
        temperatures: [Date: Double],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> TrendsReport? {
        let today = calendar.startOfDay(for: now)
        let days = allDays.filter { $0.isComplete && $0.day < today }
        guard days.count >= 7 else { return nil }

        let totals = days.map(\.totalKWh)
        let average = mean(totals)
        let weekdays = days.filter { !calendar.isDateInWeekend($0.day) }
        let weekends = days.filter { calendar.isDateInWeekend($0.day) }
        let recentChange = days.count >= 14
            ? mean(totals.suffix(7)) / max(mean(totals.dropLast(7).suffix(7)), 0.01) - 1
            : nil
        let alwaysOn = percentile(days.suffix(14).map(\.alwaysOnWatts).sorted(), 0.5)
        let alwaysOnShare = min(1, alwaysOn * 24 / 1000 / max(mean(totals.suffix(14)), 0.01))
        let split = EnergyTotals(days)
        let fit = temperatureFit(days: days, temperatures: temperatures)
        let unusual = unusualDays(days: days, fit: fit)
        let weekdayProfile = profile(weekdays)

        return TrendsReport(
            days: days,
            rollingAverage: days.indices.dropFirst(6).map {
                DayValue(day: days[$0].day, value: mean(totals[($0 - 6)...$0]))
            },
            weekdayProfile: weekdayProfile,
            weekendProfile: profile(weekends),
            weeks: weeks(days, calendar: calendar),
            unusualDays: unusual,
            temperatureFit: fit,
            forecast: forecast(days: days, temperatures: temperatures, today: today, calendar: calendar),
            averageKWh: average,
            recentChange: recentChange,
            alwaysOnWatts: alwaysOn,
            alwaysOnShare: alwaysOnShare,
            offPeakShare: split.offPeakKWh / max(split.totalKWh, 0.01),
            findings: findings(
                days: days, weekdays: weekdays, weekends: weekends,
                recentChange: recentChange, fit: fit, unusual: unusual, calendar: calendar
            )
        )
    }

    private static func profile(_ days: [DayRecord]) -> [HourBand] {
        guard !days.isEmpty else { return [] }
        return (0..<24).map { hour in
            let watts = days.map { $0.hourlyKWh[hour] * 1000 }.sorted()
            return HourBand(
                hour: hour,
                lowWatts: percentile(watts, 0.1),
                medianWatts: percentile(watts, 0.5),
                highWatts: percentile(watts, 0.9)
            )
        }
    }

    private static func weeks(_ days: [DayRecord], calendar: Calendar) -> [WeekSplit] {
        let grouped = Dictionary(grouping: days) {
            calendar.dateInterval(of: .weekOfYear, for: $0.day)?.start ?? $0.day
        }
        // Partial weeks would read as a drop in use.
        return grouped.filter { $0.value.count == 7 }.keys.sorted().map { start in
            let totals = EnergyTotals(grouped[start] ?? [])
            return WeekSplit(weekStart: start, peakKWh: totals.peakKWh, offPeakKWh: totals.offPeakKWh)
        }
    }

    private static func temperatureFit(days: [DayRecord], temperatures: [Date: Double]) -> TemperatureFit? {
        let points = days.compactMap { day in
            temperatures[day.day].map { TemperaturePoint(day: day.day, celsius: $0, kWh: day.totalKWh) }
        }
        guard points.count >= 14 else { return nil }
        let meanX = mean(points.map(\.celsius))
        let meanY = mean(points.map(\.kWh))
        let xx = points.reduce(0) { $0 + pow($1.celsius - meanX, 2) }
        let yy = points.reduce(0) { $0 + pow($1.kWh - meanY, 2) }
        let xy = points.reduce(0) { $0 + ($1.celsius - meanX) * ($1.kWh - meanY) }
        guard xx > 0, yy > 0 else { return nil }
        let slope = xy / xx
        return TemperatureFit(
            points: points,
            slope: slope,
            intercept: meanY - slope * meanX,
            correlation: xy / (xx * yy).squareRoot()
        )
    }

    /// Days far from what temperature (or, without it, the median day) would suggest.
    private static func unusualDays(days: [DayRecord], fit: TemperatureFit?) -> [UnusualDay] {
        let median = percentile(days.map(\.totalKWh).sorted(), 0.5)
        let temperatures = Dictionary(uniqueKeysWithValues: (fit?.points ?? []).map { ($0.day, $0.celsius) })
        let candidates = days.map { day in
            let expected = temperatures[day.day].flatMap { celsius in fit?.kWh(at: celsius) } ?? median
            return UnusualDay(day: day.day, totalKWh: day.totalKWh, expectedKWh: expected)
        }
        let gaps = candidates.map { abs($0.totalKWh - $0.expectedKWh) }.sorted()
        let threshold = max(3 * 1.4826 * percentile(gaps, 0.5), 0.2 * median)
        return candidates
            .filter { abs($0.totalKWh - $0.expectedKWh) > threshold }
            .sorted { abs($0.totalKWh - $0.expectedKWh) > abs($1.totalKWh - $1.expectedKWh) }
            .prefix(5)
            .sorted { $0.day > $1.day }
    }

    private static func findings(
        days: [DayRecord], weekdays: [DayRecord], weekends: [DayRecord], recentChange: Double?,
        fit: TemperatureFit?, unusual: [UnusualDay], calendar: Calendar
    ) -> [String] {
        var result: [String] = []
        if let recentChange, abs(recentChange) >= 0.05 {
            let amount = EnergyFormatters.percent(abs(recentChange))
            result.append(recentChange > 0
                ? String(localized: "The last 7 days used \(amount) more than the 7 before.")
                : String(localized: "The last 7 days used \(amount) less than the 7 before."))
        }
        if let fit, fit.correlation < -0.4 {
            result.append(String(localized: "Each degree colder adds about \(EnergyFormatters.kWh(-fit.slope)) a day."))
        }
        if !weekdays.isEmpty, !weekends.isEmpty {
            let ratio = mean(weekends.map(\.totalKWh)) / max(mean(weekdays.map(\.totalKWh)), 0.01) - 1
            let amount = EnergyFormatters.percent(abs(ratio))
            if abs(ratio) >= 0.05 {
                result.append(ratio > 0
                    ? String(localized: "Weekend days use \(amount) more than weekdays.")
                    : String(localized: "Weekend days use \(amount) less than weekdays."))
            }
        }
        if let latest = unusual.first {
            let gap = latest.totalKWh - latest.expectedKWh
            let amount = EnergyFormatters.kWh(abs(gap))
            let date = latest.day.formatted(.dateTime.day().month(.wide))
            result.append(gap > 0
                ? String(localized: "\(date) used \(amount) more than expected.")
                : String(localized: "\(date) used \(amount) less than expected."))
        }
        let averages = Dictionary(grouping: days) { calendar.component(.weekday, from: $0.day) }
            .mapValues { mean($0.map(\.totalKWh)) }
        if let heaviest = averages.max(by: { $0.value < $1.value }),
           heaviest.value > mean(days.map(\.totalKWh)) * 1.08 {
            let name = calendar.standaloneWeekdaySymbols[heaviest.key - 1].localizedCapitalized
            result.append(String(localized: "\(name) is usually the heaviest day, at \(EnergyFormatters.kWh(heaviest.value))."))
        }
        let evening = days.reduce(0) { $0 + $1.hourlyKWh[18..<23].reduce(0, +) } / max(EnergyTotals(days).totalKWh, 0.01)
        if evening > 0.25 {
            let hours = "\(EnergyFormatters.hour(18))–\(EnergyFormatters.hour(23))"
            result.append(String(localized: "\(hours) accounts for \(EnergyFormatters.percent(evening)) of use."))
        }
        return result
    }

    // MARK: - Forecast

    private enum Method: CaseIterable { case regression, sameWeekday, lastDay, lastThreeDays }

    /// Replays up to five weeks with a small regression and three simple guesses,
    /// then uses whichever came closest. Shorter replays pick by luck.
    static func forecast(
        days: [DayRecord],
        temperatures: [Date: Double],
        today: Date,
        calendar: Calendar = .current
    ) -> Forecast? {
        guard days.count >= 28,
              let last = days.last,
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: today),
              calendar.dateComponents([.day], from: last.day, to: tomorrow).day ?? 99 <= 3 else { return nil }

        let usesWeather = temperatures[tomorrow] != nil
            && days.filter { temperatures[$0.day] != nil }.count >= days.count * 9 / 10

        // Today is still incomplete when tomorrow is predicted, so every
        // replayed day also leaves out the day just before it.
        func history(_ index: Int) -> ArraySlice<DayRecord> { days[..<max(0, index - 1)] }
        func inputs(_ history: ArraySlice<DayRecord>, _ target: Date) -> [Double]? {
            features(history, target: target, temperatures: usesWeather ? temperatures : nil, calendar: calendar)
        }
        let rows: [(index: Int, x: [Double], y: Double)] = days.indices.compactMap { index in
            inputs(history(index), days[index].day).map { (index, $0, days[index].totalKWh) }
        }

        func predict(_ method: Method, target: Date, history: ArraySlice<DayRecord>, rowsBefore limit: Int) -> Double? {
            switch method {
            case .regression:
                let training = rows.prefix { $0.index < limit }
                guard training.count >= 14, let x = inputs(history, target),
                      let weights = solve(training.map(\.x), training.map(\.y)) else { return nil }
                return dot(weights, x)
            case .sameWeekday:
                let weekday = calendar.component(.weekday, from: target)
                let matches = history.filter { calendar.component(.weekday, from: $0.day) == weekday }.suffix(4)
                return matches.isEmpty ? nil : mean(matches.map(\.totalKWh))
            case .lastDay:
                return history.last?.totalKWh
            case .lastThreeDays:
                return history.isEmpty ? nil : mean(history.suffix(3).map(\.totalKWh))
            }
        }

        // Earlier days don't leave the regression enough to learn from.
        let replayed = rows.map(\.index).filter { $0 >= max(days.count - 35, 24) }
        let tested = Method.allCases.compactMap { method -> (method: Method, errors: [Double])? in
            let errors = replayed.compactMap { index in
                predict(method, target: days[index].day, history: history(index), rowsBefore: index - 1)
                    .map { abs($0 - days[index].totalKWh) }
            }
            return errors.count == replayed.count && errors.count >= 7 ? (method, errors.sorted()) : nil
        }
        guard let best = tested.min(by: { mean($0.errors) < mean($1.errors) }),
              let expected = predict(best.method, target: tomorrow, history: days[...], rowsBefore: days.count),
              expected.isFinite else { return nil }

        let margin = percentile(best.errors, 0.8)
        return Forecast(
            day: tomorrow,
            expectedKWh: max(0, expected),
            lowKWh: max(0, expected - margin),
            highKWh: max(0, expected) + margin,
            typicalErrorKWh: mean(best.errors),
            testedDays: best.errors.count,
            celsius: best.method == .regression && usesWeather ? temperatures[tomorrow] : nil
        )
    }

    private static func features(
        _ history: ArraySlice<DayRecord>,
        target: Date,
        temperatures: [Date: Double]?,
        calendar: Calendar
    ) -> [Double]? {
        guard history.count >= 7, let last = history.last else { return nil }
        var x = [
            1,
            calendar.isDateInWeekend(target) ? 1 : 0,
            mean(history.suffix(7).map(\.totalKWh)),
            last.totalKWh
        ]
        if let temperatures {
            guard let celsius = temperatures[target] else { return nil }
            x += [max(0, 17 - celsius), max(0, celsius - 24)]
        }
        return x
    }

    /// Ridge least squares through the normal equations.
    private static func solve(_ rows: [[Double]], _ targets: [Double]) -> [Double]? {
        guard let width = rows.first?.count else { return nil }
        var matrix = Array(repeating: Array(repeating: 0.0, count: width + 1), count: width)
        for (row, target) in zip(rows, targets) {
            for i in 0..<width {
                for j in 0..<width { matrix[i][j] += row[i] * row[j] }
                matrix[i][width] += row[i] * target
            }
        }
        for i in 0..<width { matrix[i][i] += 0.5 }

        for column in 0..<width {
            guard let pivot = (column..<width).max(by: { abs(matrix[$0][column]) < abs(matrix[$1][column]) }),
                  abs(matrix[pivot][column]) > 1e-9 else { return nil }
            matrix.swapAt(column, pivot)
            for row in 0..<width where row != column {
                let factor = matrix[row][column] / matrix[column][column]
                for k in column...width { matrix[row][k] -= factor * matrix[column][k] }
            }
        }
        return (0..<width).map { matrix[$0][width] / matrix[$0][$0] }
    }

    // MARK: - Helpers

    private static func dot(_ a: [Double], _ b: [Double]) -> Double {
        zip(a, b).reduce(0) { $0 + $1.0 * $1.1 }
    }

    static func mean(_ values: some Collection<Double>) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    static func percentile(_ sorted: [Double], _ fraction: Double) -> Double {
        guard let last = sorted.last else { return 0 }
        let position = fraction * Double(sorted.count - 1)
        let lower = Int(position)
        guard lower + 1 < sorted.count else { return last }
        return sorted[lower] + (sorted[lower + 1] - sorted[lower]) * (position - Double(lower))
    }
}
