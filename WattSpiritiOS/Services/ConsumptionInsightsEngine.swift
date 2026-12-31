//
//  ConsumptionInsightsEngine.swift
//  WattSpiritiOS
//

import Foundation

struct ConsumptionInsight: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let detail: String
}

struct ConsumptionForecast {
    let date: Date
    let expectedKWh: Double
    let lowerKWh: Double
    let upperKWh: Double
    let rationale: String
}

enum ConsumptionInsightsEngine {
    static func insights(from dailyBuckets: [DailyEnergyBucket], calendar: Calendar = .current) -> [ConsumptionInsight] {
        guard dailyBuckets.count >= 5 else {
            return [ConsumptionInsight(title: "", detail: "More history is needed before patterns are reliable.")]
        }

        var sentences: [String] = []

        let weekend = dailyBuckets.filter {
            let w = calendar.component(.weekday, from: $0.day)
            return w == 1 || w == 7
        }
        let weekdays = dailyBuckets.filter {
            let w = calendar.component(.weekday, from: $0.day)
            return w > 1 && w < 7
        }

        if !weekend.isEmpty, !weekdays.isEmpty {
            let weekendAvg = weekend.map(\.totalKWh).reduce(0, +) / Double(weekend.count)
            let weekdayAvg = weekdays.map(\.totalKWh).reduce(0, +) / Double(weekdays.count)
            let delta = weekendAvg - weekdayAvg
            if abs(delta) > 0.4 {
                sentences.append(
                    String(
                        format: "Weekends average %.1f kWh; weekdays %.1f kWh.",
                        weekendAvg,
                        weekdayAvg
                    )
                )
            }
        }

        if let peakDay = dailyBuckets.max(by: { $0.totalKWh < $1.totalKWh }) {
            sentences.append(
                String(
                    format: "Highest day: %@ at %.1f kWh.",
                    EnergyFormatters.dayLabel(peakDay.day),
                    peakDay.totalKWh
                )
            )
        }

        return sentences.prefix(2).map { ConsumptionInsight(title: "", detail: $0) }
    }

    static func forecastNextDay(
        from dailyBuckets: [DailyEnergyBucket],
        weatherNudge: Double = 1.0,
        calendar: Calendar = .current
    ) -> ConsumptionForecast? {
        guard dailyBuckets.count >= 5 else { return nil }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) else {
            return nil
        }

        let targetWeekday = calendar.component(.weekday, from: tomorrow)
        let sameWeekday = dailyBuckets.filter { calendar.component(.weekday, from: $0.day) == targetWeekday }
        let basis = sameWeekday.isEmpty ? dailyBuckets : sameWeekday
        let recent = Array(basis.suffix(4))
        let mean = recent.map(\.totalKWh).reduce(0, +) / Double(recent.count)
        let variance = recent.map { pow($0.totalKWh - mean, 2) }.reduce(0, +) / Double(recent.count)
        let adjusted = mean * weatherNudge

        return ConsumptionForecast(
            date: tomorrow,
            expectedKWh: adjusted,
            lowerKWh: max(0, adjusted - sqrt(variance)),
            upperKWh: adjusted + sqrt(variance),
            rationale: "Weekday history and local weather."
        )
    }
}