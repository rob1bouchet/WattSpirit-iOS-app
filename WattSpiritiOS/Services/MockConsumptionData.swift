//
//  MockConsumptionData.swift
//  WattSpiritiOS
//

import Foundation

enum MockConsumptionData {
    /// ~90 days of one-minute samples with weekday/weekend and day/night variation.
    static func samples(
        endingAt end: Date = .now,
        dayCount: Int = 90,
        calendar: Calendar = .current
    ) -> [PowerSample] {
        guard let start = calendar.date(byAdding: .day, value: -(dayCount - 1), to: calendar.startOfDay(for: end)) else {
            return []
        }

        var output: [PowerSample] = []
        var day = start

        while day <= end {
            let weekday = calendar.component(.weekday, from: day)
            let isWeekend = weekday == 1 || weekday == 7
            let dayBase = isWeekend ? 210.0 : 175.0

            for minute in stride(from: 0, to: 1440, by: 5) {
                guard let timestamp = calendar.date(byAdding: .minute, value: minute, to: day), timestamp <= end else {
                    break
                }
                let hour = minute / 60
                var watts = dayBase
                watts += sin(Double(minute) / 180.0) * 35.0

                if (7...9).contains(hour) || (18...22).contains(hour) {
                    watts += isWeekend ? 420 : 620
                }
                if hour == 19 && minute % 60 == 15 {
                    watts += 2200
                }

                output.append(PowerSample(time: timestamp, watts: max(120, Int(watts))))
            }

            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }

        return output
    }
}