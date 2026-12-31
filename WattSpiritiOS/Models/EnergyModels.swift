//
//  EnergyModels.swift
//  WattSpiritiOS
//

import Foundation

struct PowerSample: Hashable, Sendable {
    let time: Date
    let watts: Int
}

struct PowerPoint: Identifiable, Hashable, Sendable {
    let time: Date
    let watts: Double
    var id: Date { time }
}

struct DayRecord: Identifiable, Hashable, Sendable {
    let day: Date
    let peakKWh: Double
    let offPeakKWh: Double
    let peakWatts: Int
    /// Fifth percentile of the day's readings: what never switches off.
    let alwaysOnWatts: Double
    /// Energy per clock hour, 24 values.
    let hourlyKWh: [Double]
    /// Share of the day's minutes that have a reading.
    let coverage: Double

    var id: Date { day }
    var totalKWh: Double { peakKWh + offPeakKWh }
    var isComplete: Bool { coverage >= 0.9 }
}

struct EnergyTotals: Hashable, Sendable {
    var peakKWh = 0.0
    var offPeakKWh = 0.0
    var peakWatts = 0

    init(_ days: some Sequence<DayRecord>) {
        for day in days {
            peakKWh += day.peakKWh
            offPeakKWh += day.offPeakKWh
            peakWatts = max(peakWatts, day.peakWatts)
        }
    }

    var totalKWh: Double { peakKWh + offPeakKWh }

    func cost(_ tariff: TariffSettings) -> Double {
        peakKWh * tariff.peakRatePerKWh + offPeakKWh * tariff.offPeakRatePerKWh
    }
}

struct DayValue: Identifiable, Hashable, Sendable {
    let day: Date
    let value: Double
    var id: Date { day }
}

struct HourBand: Identifiable, Hashable, Sendable {
    let hour: Int
    let lowWatts: Double
    let medianWatts: Double
    let highWatts: Double
    var id: Int { hour }
}

struct WeekSplit: Identifiable, Hashable, Sendable {
    let weekStart: Date
    let peakKWh: Double
    let offPeakKWh: Double
    var id: Date { weekStart }
}

struct UnusualDay: Identifiable, Hashable, Sendable {
    let day: Date
    let totalKWh: Double
    let expectedKWh: Double
    var id: Date { day }
}

struct TemperaturePoint: Identifiable, Hashable, Sendable {
    let day: Date
    let celsius: Double
    let kWh: Double
    var id: Date { day }
}

struct TemperatureFit: Hashable, Sendable {
    let points: [TemperaturePoint]
    let slope: Double
    let intercept: Double
    let correlation: Double

    func kWh(at celsius: Double) -> Double { intercept + slope * celsius }
}

struct Forecast: Hashable, Sendable {
    let day: Date
    let expectedKWh: Double
    let lowKWh: Double
    let highKWh: Double
    /// Mean absolute error when replayed over recent days it had not seen.
    let typicalErrorKWh: Double
    let testedDays: Int
    let celsius: Double?
}

struct TrendsReport: Hashable, Sendable {
    let days: [DayRecord]
    let rollingAverage: [DayValue]
    let weekdayProfile: [HourBand]
    let weekendProfile: [HourBand]
    let weeks: [WeekSplit]
    let unusualDays: [UnusualDay]
    let temperatureFit: TemperatureFit?
    let forecast: Forecast?
    let averageKWh: Double
    let recentChange: Double?
    let alwaysOnWatts: Double
    let alwaysOnShare: Double
    let offPeakShare: Double
    /// Shown as written. Leaves out what the analysis rows already say.
    let findings: [String]
    /// Everything measured, for the on-device model to connect.
    let modelFacts: [String]
}
