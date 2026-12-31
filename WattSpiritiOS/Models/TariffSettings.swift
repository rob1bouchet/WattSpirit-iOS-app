//
//  TariffSettings.swift
//  WattSpiritiOS
//

import Foundation

/// French dual-rate tariff (Heures Pleines / Heures Creuses), persisted for cost estimates.
struct TariffSettings: Codable, Equatable {
    var peakRatePerKWh: Double
    var offPeakRatePerKWh: Double
    /// Off-peak window start (minutes from midnight, 0…1439).
    var offPeakStartMinutes: Int
    /// Off-peak window end (minutes from midnight). When start > end, the window crosses midnight.
    var offPeakEndMinutes: Int
    var currencyCode: String

    static let defaultHCStart = 22 * 60
    static let defaultHCEnd = 6 * 60

    static let `default` = TariffSettings(
        peakRatePerKWh: 0.2516,
        offPeakRatePerKWh: 0.2068,
        offPeakStartMinutes: defaultHCStart,
        offPeakEndMinutes: defaultHCEnd,
        currencyCode: "EUR"
    )

    func isOffPeak(at date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        if offPeakStartMinutes > offPeakEndMinutes {
            return minutes >= offPeakStartMinutes || minutes < offPeakEndMinutes
        }
        return minutes >= offPeakStartMinutes && minutes < offPeakEndMinutes
    }
}