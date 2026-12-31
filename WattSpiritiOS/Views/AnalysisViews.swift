//
//  AnalysisViews.swift
//  WattSpiritiOS
//

import Charts
import SwiftUI

/// One question, one chart, a few supporting figures.
private struct AnalysisPage<ChartContent: View, Rows: View>: View {
    let title: LocalizedStringKey
    let value: String
    let caption: String
    let note: LocalizedStringKey
    @ViewBuilder let chart: ChartContent
    @ViewBuilder let rows: Rows

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(value).font(.system(.title, design: .rounded, weight: .semibold))
                        Text(caption).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    chart.frame(height: 240)
                }
                .padding(.vertical, 4)
            } footer: {
                Text(note)
            }
            rows
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: caption)
    }
}

private extension View {
    func monthAxis() -> some View {
        chartXAxis {
            AxisMarks(values: .stride(by: .month)) {
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated))
            }
        }
    }
}

private extension [DayRecord] {
    func day(at date: Date?) -> DayRecord? {
        date.flatMap { date in first { Calendar.current.isDate($0.day, inSameDayAs: date) } }
    }
}

private func longDate(_ date: Date) -> String {
    date.formatted(.dateTime.weekday(.wide).day().month(.wide))
}

private let trendStroke = StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)

struct DailyUseView: View {
    let report: TrendsReport
    @State private var selectedDate: Date?

    private var selected: DayRecord? { report.days.day(at: selectedDate) }

    var body: some View {
        AnalysisPage(
            title: "Daily Use",
            value: EnergyFormatters.kWh(selected?.totalKWh ?? report.averageKWh),
            caption: selected.map { longDate($0.day) } ?? String(localized: "Average over \(report.days.count) days"),
            note: "Bars show each day. The line is the 7-day average."
        ) {
            Chart {
                ForEach(report.days) { day in
                    BarMark(x: .value("Day", day.day, unit: .day), y: .value("Energy", day.totalKWh))
                        .foregroundStyle(Color.energy.opacity(day == selected ? 1 : 0.3))
                }
                ForEach(report.rollingAverage) { point in
                    LineMark(x: .value("Day", point.day, unit: .day), y: .value("7-Day Average", point.value))
                        .foregroundStyle(Color.energy)
                        .lineStyle(trendStroke)
                }
            }
            .chartXSelection(value: $selectedDate)
            .monthAxis()
            .chartYAxisLabel("kWh")
        } rows: {
            if let change = report.recentChange {
                Section {
                    LabeledContent("Last 7 Days", value: change.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())))
                } footer: {
                    Text("Compared with the 7 days before.")
                }
            }
            if !report.unusualDays.isEmpty {
                Section("Unusual Days") {
                    ForEach(report.unusualDays) { day in
                        LabeledContent {
                            Text(EnergyFormatters.kWh(day.totalKWh))
                        } label: {
                            Text(longDate(day.day))
                            Text("Expected \(EnergyFormatters.kWh(day.expectedKWh))")
                        }
                    }
                }
            }
        }
    }
}

struct TypicalDayView: View {
    let report: TrendsReport
    @State private var showsWeekend = false
    @State private var selectedHour: Int?

    private var profile: [HourBand] { showsWeekend ? report.weekendProfile : report.weekdayProfile }
    private var busiest: HourBand? { profile.max { $0.medianWatts < $1.medianWatts } }
    private var quietest: HourBand? { profile.min { $0.medianWatts < $1.medianWatts } }
    private var selected: HourBand? { selectedHour.flatMap { hour in profile.first { $0.hour == hour } } }

    private var caption: String {
        if let selected { return EnergyFormatters.hour(selected.hour) }
        return showsWeekend ? String(localized: "Busiest weekend hour") : String(localized: "Busiest weekday hour")
    }

    var body: some View {
        AnalysisPage(
            title: "Typical Day",
            value: selected.map { EnergyFormatters.power($0.medianWatts) } ?? busiest.map { EnergyFormatters.hour($0.hour) } ?? "–",
            caption: caption,
            note: "The line is the middle day. The shaded area covers 8 days out of 10."
        ) {
            Chart {
                ForEach(profile) { hour in
                    AreaMark(
                        x: .value("Hour", hour.hour),
                        yStart: .value("Low", hour.lowWatts / 1000),
                        yEnd: .value("High", hour.highWatts / 1000)
                    )
                    .foregroundStyle(Color.energy.opacity(0.15))
                    LineMark(x: .value("Hour", hour.hour), y: .value("Typical", hour.medianWatts / 1000))
                        .foregroundStyle(Color.energy)
                        .lineStyle(trendStroke)
                }
                if let selected {
                    RuleMark(x: .value("Hour", selected.hour)).foregroundStyle(Color.secondary.opacity(0.5))
                    PointMark(x: .value("Hour", selected.hour), y: .value("Typical", selected.medianWatts / 1000))
                        .foregroundStyle(Color.energy)
                }
            }
            .chartXSelection(value: $selectedHour)
            .chartXScale(domain: 0...23)
            .chartXAxis {
                AxisMarks(values: [0, 6, 12, 18]) { value in
                    AxisGridLine()
                    AxisValueLabel { Text(EnergyFormatters.hour(value.as(Int.self) ?? 0)) }
                }
            }
            .chartYAxisLabel("kW")
        } rows: {
            Section {
                Picker("Days", selection: $showsWeekend) {
                    Text("Weekdays").tag(false)
                    Text("Weekends").tag(true)
                }
                if let busiest { LabeledContent("Busiest Hour", value: EnergyFormatters.power(busiest.medianWatts)) }
                if let quietest { LabeledContent("Quietest Hour", value: EnergyFormatters.power(quietest.medianWatts)) }
            }
        }
    }
}

struct AlwaysOnView: View {
    let report: TrendsReport
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @State private var selectedDate: Date?

    private var selected: DayRecord? { report.days.day(at: selectedDate) }

    private var yearlyCost: Double {
        let tariff = tariffStore.settings
        let minutes = (tariff.offPeakEndMinutes - tariff.offPeakStartMinutes + 1_440) % 1_440
        let offPeak = Double(minutes) / 1_440
        let rate = offPeak * tariff.offPeakRatePerKWh + (1 - offPeak) * tariff.peakRatePerKWh
        return report.alwaysOnWatts * 24 * 365 / 1000 * rate
    }

    var body: some View {
        AnalysisPage(
            title: "Always On",
            value: EnergyFormatters.power(selected?.alwaysOnWatts ?? report.alwaysOnWatts),
            caption: selected.map { longDate($0.day) } ?? String(localized: "Typical over the last 14 days"),
            note: "The power your home rarely drops below, such as the fridge, router and devices on standby. Electric heating can raise it in winter."
        ) {
            Chart {
                // The two stretches share a day so the line stays joined.
                ForEach(report.days.dropLast(13)) { line($0, series: "Earlier").foregroundStyle(Color.energy.opacity(0.3)) }
                ForEach(report.days.suffix(14)) { line($0, series: "Recent").foregroundStyle(Color.energy) }
                if let selected {
                    PointMark(x: .value("Day", selected.day, unit: .day), y: .value("Power", selected.alwaysOnWatts))
                        .foregroundStyle(Color.energy)
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYScale(domain: .automatic(includesZero: true))
            .monthAxis()
            .chartYAxisLabel("W")
        } rows: {
            Section {
                LabeledContent("Share of Recent Use", value: EnergyFormatters.percent(report.alwaysOnShare))
                LabeledContent("Cost per Year") {
                    Text("About \(EnergyFormatters.roughCurrency(yearlyCost, code: tariffStore.settings.currencyCode))")
                }
            } footer: {
                Text("If it stayed at this level all year.")
            }
        }
    }

    private func line(_ day: DayRecord, series: String) -> some ChartContent {
        LineMark(
            x: .value("Day", day.day, unit: .day),
            y: .value("Power", day.alwaysOnWatts),
            series: .value("Period", series)
        )
        .lineStyle(trendStroke)
    }
}

struct OffPeakView: View {
    let report: TrendsReport
    @EnvironmentObject private var tariffStore: TariffSettingsStore

    var body: some View {
        let tariff = tariffStore.settings
        let offPeak = String(localized: "Off-Peak (HC)")
        let peak = String(localized: "Peak (HP)")
        AnalysisPage(
            title: "Off-Peak Use",
            value: EnergyFormatters.percent(report.offPeakShare),
            caption: String(localized: "Of energy used off-peak"),
            note: "Complete weeks only, using the off-peak hours in Settings."
        ) {
            Chart(report.weeks) { week in
                BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear), y: .value("Energy", week.offPeakKWh), width: .ratio(0.65))
                    .foregroundStyle(by: .value("Rate", offPeak))
                BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear), y: .value("Energy", week.peakKWh), width: .ratio(0.65))
                    .foregroundStyle(by: .value("Rate", peak))
            }
            .chartForegroundStyleScale([offPeak: Color.energy, peak: Color.energy.opacity(0.3)])
            .monthAxis()
            .chartYAxisLabel("kWh")
        } rows: {
            Section {
                LabeledContent(
                    "Saved per kWh Moved",
                    value: EnergyFormatters.currency(tariff.peakRatePerKWh - tariff.offPeakRatePerKWh, code: tariff.currencyCode)
                )
            } footer: {
                Text("The difference between your peak and off-peak rates.")
            }
        }
    }
}

struct TemperatureView: View {
    let fit: TemperatureFit

    private var range: [Double] {
        [fit.points.map(\.celsius).min() ?? 0, fit.points.map(\.celsius).max() ?? 0]
    }

    var body: some View {
        AnalysisPage(
            title: "Temperature",
            value: EnergyFormatters.kWh(abs(fit.slope)),
            caption: fit.slope < 0
                ? String(localized: "More per day for each degree colder")
                : String(localized: "More per day for each degree warmer"),
            note: "Each dot is a day. The line shows how use changes with the average outdoor temperature."
        ) {
            Chart {
                ForEach(fit.points) { point in
                    PointMark(x: .value("Temperature", point.celsius), y: .value("Energy", point.kWh))
                        .foregroundStyle(Color.energy.opacity(0.45))
                        .symbolSize(30)
                }
                ForEach(range, id: \.self) { celsius in
                    LineMark(x: .value("Temperature", celsius), y: .value("Trend", fit.kWh(at: celsius)))
                        .foregroundStyle(Color.energy)
                        .lineStyle(trendStroke)
                }
            }
            .chartXScale(domain: .automatic(includesZero: false))
            .chartXAxisLabel("°C")
            .chartYAxisLabel("kWh")
        } rows: {
            Section {
                LabeledContent("Explained by Temperature", value: EnergyFormatters.percent(fit.correlation * fit.correlation))
            } footer: {
                WeatherCredit()
            }
        }
    }
}
