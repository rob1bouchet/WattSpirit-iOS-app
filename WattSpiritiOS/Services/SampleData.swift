//
//  SampleData.swift
//  WattSpiritiOS
//

import Foundation

/// A made-up electrically heated home. The same day always gives the same readings.
enum SampleData {
    static func samples(endingAt end: Date = .now, dayCount: Int, calendar: Calendar = .current) -> [PowerSample] {
        let today = calendar.startOfDay(for: end)
        return (0..<dayCount).reversed().flatMap { offset -> [PowerSample] in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: day) else { return [] }
            return readings(day: day, until: min(next, end), calendar: calendar)
        }
    }

    static func temperatures(around now: Date = .now, dayCount: Int, calendar: Calendar = .current) -> [Date: Double] {
        let today = calendar.startOfDay(for: now)
        let days = (-dayCount...1).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        return Dictionary(uniqueKeysWithValues: days.map { ($0, celsius(on: $0, calendar: calendar)) })
    }

    private static func celsius(on day: Date, calendar: Calendar) -> Double {
        let dayOfYear = Double(calendar.component(.dayOfYear, from: day))
        let season = 12 - 8 * cos((dayOfYear - 20) / 365 * 2 * .pi)
        let index = Double(dayIndex(day))
        var random = SeededGenerator(seed: UInt64(bitPattern: Int64(dayIndex(day))) &+ 99)
        return season + 3 * sin(index / 4.3) + 1.5 * sin(index / 1.7) + .random(in: -1...1, using: &random)
    }

    private static func readings(day: Date, until end: Date, calendar: Calendar) -> [PowerSample] {
        let index = dayIndex(day)
        var random = SeededGenerator(seed: UInt64(bitPattern: Int64(index)))
        let weekend = calendar.isDateInWeekend(day)
        let away = (20...22).contains(index % 47)
        let guests = index % 31 == 7
        let heating = 38 * max(0, 17 - celsius(on: day, calendar: calendar)) * (away ? 0.3 : 1)

        var load = Array(repeating: 0.0, count: 1_501)
        func run(_ start: Int, _ minutes: Int, _ watts: Double) {
            let shifted = max(0, start + Int.random(in: -20...20, using: &random))
            for minute in shifted..<min(load.count, shifted + minutes) { load[minute] += watts }
        }
        run(1_350, 75, away ? 300 : 2_000)
        if !away {
            run(weekend ? 540 : 420, 25, 1_300)
            run(weekend ? 540 : 420, 90, 250)
            run(750, weekend ? 45 : 15, 1_200)
            run(1_140, 45, 1_900)
            run(1_080, 270, 280)
            if weekend || index % 3 == 0 { run(630, 80, 900) }
            if guests { run(1_020, 180, 2_600) }
        }

        let count = max(0, Int(end.timeIntervalSince(day) / 60))
        return (0..<count).map { minute in
            let night = minute < 360 || minute > 1_380
            let watts = 135 + heating * (night ? 0.7 : 1.15) + load[min(minute, load.count - 1)]
            return PowerSample(
                time: day.addingTimeInterval(Double(minute) * 60),
                watts: Int(watts * .random(in: 0.94...1.06, using: &random))
            )
        }
    }

    private static func dayIndex(_ day: Date) -> Int {
        Int((day.timeIntervalSinceReferenceDate / 86_400).rounded())
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
