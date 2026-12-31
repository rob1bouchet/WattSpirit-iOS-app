//
//  EnergyFormatters.swift
//  WattSpiritiOS
//

import Foundation

enum EnergyFormatters {
    static func kWh(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1))))\u{A0}kWh"
    }

    static func power(_ watts: Double) -> String {
        watts < 1000
            ? "\(watts.formatted(.number.precision(.fractionLength(0))))\u{A0}W"
            : "\((watts / 1000).formatted(.number.precision(.fractionLength(1))))\u{A0}kW"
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

    /// Capitalized for use as a title, which matters in French.
    static func longDate(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        style.capitalizationContext = .beginningOfSentence
        return date.formatted(style)
    }

    static func month(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.month(.wide).year()
        style.capitalizationContext = .beginningOfSentence
        return date.formatted(style)
    }

    static func hour(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return self.hour(of: date)
    }

    static func hour(of date: Date) -> String {
        let text = date.formatted(.dateTime.hour())
        // English with a 24-hour clock gives a bare "19", which doesn't read as a time.
        return text.allSatisfy(\.isNumber) ? date.formatted(date: .omitted, time: .shortened) : text
    }
}
