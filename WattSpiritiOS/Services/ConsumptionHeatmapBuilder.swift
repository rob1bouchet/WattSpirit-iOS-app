//
//  ConsumptionHeatmapBuilder.swift
//  WattSpiritiOS
//

import Foundation

enum HeatmapLayout: String, CaseIterable, Identifiable {
    case day = "Day"
    case week = "Week"
    case month = "Month"

    var id: String { rawValue }
}

struct HeatmapCell: Identifiable, Hashable {
    let row: Int
    let column: Int
    let valueKWh: Double
    let normalizedIntensity: Double
    let accessibilityLabel: String

    var id: String { "\(row)-\(column)" }
}

struct HeatmapModel {
    let rowLabels: [String]
    let columnLabels: [String]
    let cells: [HeatmapCell]
    let caption: String
}

enum ConsumptionHeatmapBuilder {
    static func build(samples: [PowerSample], layout: HeatmapLayout, calendar: Calendar = .current) -> HeatmapModel? {
        guard !samples.isEmpty else { return nil }

        switch layout {
        case .day:
            return dayHourGrid(samples: samples, calendar: calendar)
        case .week:
            return weekByDayGrid(samples: samples, calendar: calendar)
        case .month:
            return monthCalendarGrid(samples: samples, calendar: calendar)
        }
    }

    /// Rows = weekdays (Mon–Sun), columns = hours 0–23.
    private static func dayHourGrid(samples: [PowerSample], calendar: Calendar) -> HeatmapModel {
        var sums = Array(repeating: Array(repeating: 0.0, count: 24), count: 7)
        var counts = Array(repeating: Array(repeating: 0, count: 24), count: 7)

        for sample in samples {
            let weekday = (calendar.component(.weekday, from: sample.time) + 5) % 7
            let hour = calendar.component(.hour, from: sample.time)
            sums[weekday][hour] += ConsumptionAnalytics.kWhPerSample(watts: sample.watts)
            counts[weekday][hour] += 1
        }

        let maxValue = sums.flatMap { $0 }.max() ?? 0

        let rowLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let columnLabels = (0..<24).map { String(format: "%02d", $0) }

        var cells: [HeatmapCell] = []
        for row in 0..<7 {
            for col in 0..<24 {
                let kWh = sums[row][col]
                let intensity = maxValue > 0 ? kWh / maxValue : 0
                cells.append(
                    HeatmapCell(
                        row: row,
                        column: col,
                        valueKWh: kWh,
                        normalizedIntensity: intensity,
                        accessibilityLabel: "\(rowLabels[row]) \(col):00, \(String(format: "%.2f", kWh)) kilowatt-hours"
                    )
                )
            }
        }

        return HeatmapModel(
            rowLabels: rowLabels,
            columnLabels: columnLabels,
            cells: cells,
            caption: "Average usage shape by weekday and hour (kWh per cell)."
        )
    }

    /// Rows = weeks, columns = weekday index.
    private static func weekByDayGrid(samples: [PowerSample], calendar: Calendar) -> HeatmapModel {
        let grouped = Dictionary(grouping: samples) { calendar.startOfDay(for: $0.time) }
        let days = grouped.keys.sorted()

        struct WeekKey: Hashable { let year: Int; let week: Int }
        var weekBuckets: [WeekKey: [Date: Double]] = [:]

        for day in days {
            let daySamples = grouped[day] ?? []
            let kWh = daySamples.reduce(0.0) { $0 + ConsumptionAnalytics.kWhPerSample(watts: $1.watts) }
            let week = calendar.component(.weekOfYear, from: day)
            let year = calendar.component(.yearForWeekOfYear, from: day)
            let key = WeekKey(year: year, week: week)
            weekBuckets[key, default: [:]][day] = kWh
        }

        let sortedWeeks = weekBuckets.keys.sorted {
            if $0.year == $1.year { return $0.week < $1.week }
            return $0.year < $1.year
        }

        let rowLabels = sortedWeeks.map { "W\($0.week)" }
        let columnLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

        var cells: [HeatmapCell] = []
        var maxValue = 0.0

        for (row, key) in sortedWeeks.enumerated() {
            let daysInWeek = weekBuckets[key] ?? [:]
            for col in 0..<7 {
                let match = daysInWeek.first { date, _ in
                    let weekday = (calendar.component(.weekday, from: date) + 5) % 7
                    return weekday == col
                }
                let kWh = match?.value ?? 0
                maxValue = max(maxValue, kWh)
            }
        }

        for (row, key) in sortedWeeks.enumerated() {
            let daysInWeek = weekBuckets[key] ?? [:]
            for col in 0..<7 {
                let match = daysInWeek.first { date, _ in
                    (calendar.component(.weekday, from: date) + 5) % 7 == col
                }
                let kWh = match?.value ?? 0
                let intensity = maxValue > 0 ? kWh / maxValue : 0
                cells.append(
                    HeatmapCell(
                        row: row,
                        column: col,
                        valueKWh: kWh,
                        normalizedIntensity: intensity,
                        accessibilityLabel: "Week \(key.week) \(columnLabels[col]), \(String(format: "%.1f", kWh)) kilowatt-hours"
                    )
                )
            }
        }

        return HeatmapModel(
            rowLabels: rowLabels,
            columnLabels: columnLabels,
            cells: cells,
            caption: "Daily totals arranged by calendar week."
        )
    }

    /// Month grid: rows x 7 resembling a calendar.
    private static func monthCalendarGrid(samples: [PowerSample], calendar: Calendar) -> HeatmapModel {
        let grouped = Dictionary(grouping: samples) { calendar.startOfDay(for: $0.time) }
        let reference = samples.last?.time ?? .now
        var comps = calendar.dateComponents([.year, .month], from: reference)
        comps.day = 1
        let monthStart = calendar.date(from: comps) ?? calendar.startOfDay(for: reference)
        let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let firstWeekday = (calendar.component(.weekday, from: monthStart) + 5) % 7

        var rowLabels: [String] = []
        var columnLabels = ["M", "T", "W", "T", "F", "S", "S"]
        var cells: [HeatmapCell] = []
        var maxValue = 0.0
        var dailyValues: [Int: Double] = [:]

        for dayIndex in 0..<dayCount {
            guard let date = calendar.date(byAdding: .day, value: dayIndex, to: monthStart) else { continue }
            let daySamples = grouped[date] ?? []
            let kWh = daySamples.reduce(0.0) { $0 + ConsumptionAnalytics.kWhPerSample(watts: $1.watts) }
            dailyValues[dayIndex] = kWh
            maxValue = max(maxValue, kWh)
        }

        let totalCells = firstWeekday + dayCount
        let rows = Int(ceil(Double(totalCells) / 7.0))
        rowLabels = (1...rows).map { "R\($0)" }

        for row in 0..<rows {
            for col in 0..<7 {
                let index = row * 7 + col - firstWeekday
                let kWh = dailyValues[index] ?? 0
                let intensity = maxValue > 0 ? kWh / maxValue : 0
                let dayNumber = index + 1
                cells.append(
                    HeatmapCell(
                        row: row,
                        column: col,
                        valueKWh: kWh,
                        normalizedIntensity: intensity,
                        accessibilityLabel: index >= 0 && index < dayCount
                            ? "Day \(dayNumber), \(String(format: "%.1f", kWh)) kilowatt-hours"
                            : "Empty"
                    )
                )
            }
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return HeatmapModel(
            rowLabels: rowLabels,
            columnLabels: columnLabels,
            cells: cells,
            caption: formatter.string(from: monthStart)
        )
    }
}