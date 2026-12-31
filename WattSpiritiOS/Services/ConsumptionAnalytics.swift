//
//  ConsumptionAnalytics.swift
//  WattSpiritiOS
//

import Foundation

enum ChartDisplayMode: String, CaseIterable, Identifiable {
    case timeline = "Timeline"
    case dayOverlay = "Day overlay"
    case dailyTotals = "Daily"
    case monthlyTotals = "Monthly"

    var id: String { rawValue }
}

enum AnalysisPeriod: String, CaseIterable, Identifiable {
    case last7Days = "7 days"
    case last30Days = "30 days"
    case last90Days = "90 days"
    case lastYear = "1 year"
    case custom = "Custom"

    var id: String { rawValue }

    func dateInterval(reference: Date = .now, calendar: Calendar = .current) -> DateInterval? {
        switch self {
        case .custom:
            return nil
        case .last7Days:
            guard let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: reference)) else { return nil }
            return DateInterval(start: start, end: reference)
        case .last30Days:
            guard let start = calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: reference)) else { return nil }
            return DateInterval(start: start, end: reference)
        case .last90Days:
            guard let start = calendar.date(byAdding: .day, value: -89, to: calendar.startOfDay(for: reference)) else { return nil }
            return DateInterval(start: start, end: reference)
        case .lastYear:
            guard let start = calendar.date(byAdding: .day, value: -364, to: calendar.startOfDay(for: reference)) else { return nil }
            return DateInterval(start: start, end: reference)
        }
    }

    var suggestedChartMode: ChartDisplayMode {
        switch self {
        case .last7Days, .custom:
            return .timeline
        case .last30Days, .last90Days:
            return .dailyTotals
        case .lastYear:
            return .monthlyTotals
        }
    }
}

struct PowerSample: Identifiable, Hashable {
    let time: Date
    let watts: Int
    var id: TimeInterval { time.timeIntervalSince1970 }
}

struct DailyEnergyBucket: Identifiable, Hashable {
    let day: Date
    let totalKWh: Double
    let peakWatts: Int
    let offPeakKWh: Double
    let peakKWh: Double
    var id: Date { day }
}

struct MonthlyEnergyBucket: Identifiable, Hashable {
    let month: Date
    let totalKWh: Double
    let peakWatts: Int
    let offPeakKWh: Double
    let peakKWh: Double
    var id: Date { month }
}

struct ConsumptionSummary {
    let sampleCount: Int
    let totalKWh: Double
    let offPeakKWh: Double
    let peakKWh: Double
    let averageWatts: Double
    let peakWatts: Int
    let estimatedPeakCost: Double
    let estimatedOffPeakCost: Double

    var estimatedTotalCost: Double { estimatedPeakCost + estimatedOffPeakCost }
}

enum ConsumptionAnalytics {
    /// Assumes one P1 minute sample per point (API `p1m`).
    private static let minutesPerSample = 1.0

    static func flatten(_ chunks: [ConsumptionData], calendar: Calendar = .current) -> [PowerSample] {
        chunks
            .flatMap(\.consumption)
            .map { PowerSample(time: Date(timeIntervalSince1970: $0.time / 1000), watts: $0.value) }
            .sorted { $0.time < $1.time }
    }

    static func kWhPerSample(watts: Int) -> Double {
        Double(watts) * minutesPerSample / 60.0 / 1000.0
    }

    static func summary(
        samples: [PowerSample],
        tariff: TariffSettings,
        calendar: Calendar = .current
    ) -> ConsumptionSummary {
        guard !samples.isEmpty else {
            return ConsumptionSummary(
                sampleCount: 0, totalKWh: 0, offPeakKWh: 0, peakKWh: 0,
                averageWatts: 0, peakWatts: 0, estimatedPeakCost: 0, estimatedOffPeakCost: 0
            )
        }

        var offPeakKWh = 0.0
        var peakKWh = 0.0
        var peakWatts = 0
        var wattSum = 0.0

        for sample in samples {
            let slice = kWhPerSample(watts: sample.watts)
            wattSum += Double(sample.watts)
            peakWatts = max(peakWatts, sample.watts)
            if tariff.isOffPeak(at: sample.time, calendar: calendar) {
                offPeakKWh += slice
            } else {
                peakKWh += slice
            }
        }

        return ConsumptionSummary(
            sampleCount: samples.count,
            totalKWh: offPeakKWh + peakKWh,
            offPeakKWh: offPeakKWh,
            peakKWh: peakKWh,
            averageWatts: wattSum / Double(samples.count),
            peakWatts: peakWatts,
            estimatedPeakCost: peakKWh * tariff.peakRatePerKWh,
            estimatedOffPeakCost: offPeakKWh * tariff.offPeakRatePerKWh
        )
    }

    static func dailyBuckets(
        samples: [PowerSample],
        tariff: TariffSettings,
        calendar: Calendar = .current
    ) -> [DailyEnergyBucket] {
        let grouped = Dictionary(grouping: samples) { sample in
            calendar.startOfDay(for: sample.time)
        }

        return grouped.keys.sorted().map { day in
            let daySamples = grouped[day] ?? []
            let partial = summary(samples: daySamples, tariff: tariff, calendar: calendar)
            return DailyEnergyBucket(
                day: day,
                totalKWh: partial.totalKWh,
                peakWatts: partial.peakWatts,
                offPeakKWh: partial.offPeakKWh,
                peakKWh: partial.peakKWh
            )
        }
    }

    static func monthlyBuckets(
        samples: [PowerSample],
        tariff: TariffSettings,
        calendar: Calendar = .current
    ) -> [MonthlyEnergyBucket] {
        let grouped = Dictionary(grouping: samples) { sample -> Date in
            let comps = calendar.dateComponents([.year, .month], from: sample.time)
            return calendar.date(from: comps) ?? calendar.startOfDay(for: sample.time)
        }

        return grouped.keys.sorted().map { month in
            let monthSamples = grouped[month] ?? []
            let partial = summary(samples: monthSamples, tariff: tariff, calendar: calendar)
            return MonthlyEnergyBucket(
                month: month,
                totalKWh: partial.totalKWh,
                peakWatts: partial.peakWatts,
                offPeakKWh: partial.offPeakKWh,
                peakKWh: partial.peakKWh
            )
        }
    }

    static func timeOfDayDate(from sample: PowerSample, calendar: Calendar = .current) -> Date {
        let components = calendar.dateComponents([.hour, .minute, .second], from: sample.time)
        return calendar.date(from: components) ?? sample.time
    }
}