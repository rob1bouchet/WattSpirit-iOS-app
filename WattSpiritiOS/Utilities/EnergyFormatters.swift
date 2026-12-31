//
//  EnergyFormatters.swift
//  WattSpiritiOS
//

import Foundation

enum EnergyFormatters {
    static func kWh(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1)))) kWh"
    }

    static func power(_ watts: Double) -> String {
        watts < 1000
            ? "\(watts.formatted(.number.precision(.fractionLength(0)))) W"
            : "\((watts / 1000).formatted(.number.precision(.fractionLength(1)))) kW"
    }

    static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    static func celsius(_ value: Double) -> String {
        Measurement(value: value, unit: UnitTemperature.celsius)
            .formatted(.measurement(width: .abbreviated, usage: .weather, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    static func currency(_ value: Double, code: String) -> String {
        value.formatted(.currency(code: code))
    }

    /// For estimates that aren't accurate to the cent.
    static func roughCurrency(_ value: Double, code: String) -> String {
        ((value / 10).rounded() * 10).formatted(.currency(code: code).precision(.fractionLength(0)))
    }

    static func hour(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return date.formatted(.dateTime.hour())
    }
}
