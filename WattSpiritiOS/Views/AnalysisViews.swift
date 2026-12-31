//
//  AnalysisViews.swift
//  WattSpiritiOS
//

import Charts
import SwiftUI

/// One question, one chart, a few supporting figures.
private struct AnalysisPage<ChartContent: View, Rows: View>: View {
    let title: String
    let value: String
    let caption: String
    let note: String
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

struct DailyUseView: View {
    let report: TrendsReport

    var body: some View {
        AnalysisPage(
            title: "Daily Use",
            value: EnergyFormatters.kWh(report.averageKWh),
            caption: "Average over \(report.days.count) days",
            note: "Bars show each day. The line is the 7-day average."
        ) {
            Chart {
                ForEach(report.days) { day in
                    BarMark(x: .value("Day", day.day, unit: .day), y: .value("Energy", day.totalKWh))
                        .foregroundStyle(Color.energy.opacity(0.3))
                }
                ForEach(report.rollingAverage) { point in
                    LineMark(x: .value("Day", point.day, unit: .day), y: .value("7-Day Average", point.value))
                        .foregroundStyle(Color.energy)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                }
            }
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
                            Text(day.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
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

    private var profile: [HourBand] { showsWeekend ? report.weekendProfile : report.weekdayProfile }
    private var busiest: HourBand? { profile.max { $0.medianWatts < $1.medianWatts } }
    private var quietest: HourBand? { profile.min { $0.medianWatts < $1.medianWatts } }

    var body: some View {
        AnalysisPage(
            title: "Typical Day",
            value: busiest.map { EnergyFormatters.hour($0.hour) } ?? "–",
            caption: showsWeekend ? "Busiest weekend hour" : "Busiest weekday hour",
            note: "The line is the middle day. The shaded area covers 8 days out of 10."
        ) {
            Chart(profile) { hour in
                AreaMark(
                    x: .value("Hour", hour.hour),
                    yStart: .value("Low", hour.lowWatts / 1000),
                    yEnd: .value("High", hour.highWatts / 1000)
                )
                .foregroundStyle(Color.energy.opacity(0.15))
                LineMark(x: .value("Hour", hour.hour), y: .value("Typical", hour.medianWatts / 1000))
                    .foregroundStyle(Color.energy)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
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
                if let busiest { LabeledContent("Busiest Hour", value: EnergyFormatters.watts(busiest.medianWatts)) }
                if let quietest { LabeledContent("Quietest Hour", value: EnergyFormatters.watts(quietest.medianWatts)) }
            }
        }
    }
}

struct AlwaysOnView: View {
    let report: TrendsReport
    @EnvironmentObject private var tariffStore: TariffSettingsStore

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
            value: EnergyFormatters.watts(report.alwaysOnWatts),
            caption: "Last 14 days",
            note: "The power your home rarely drops below, such as the fridge, router and devices on standby. Electric heating can raise it in winter."
        ) {
            Chart(report.days) { day in
                LineMark(x: .value("Day", day.day, unit: .day), y: .value("Power", day.alwaysOnWatts))
                    .foregroundStyle(Color.energy)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .chartYScale(domain: .automatic(includesZero: true))
            .monthAxis()
            .chartYAxisLabel("W")
        } rows: {
            Section {
                LabeledContent("Share of Recent Use", value: EnergyFormatters.percent(report.alwaysOnShare))
                LabeledContent("Cost per Year", value: EnergyFormatters.currency(yearlyCost, code: tariffStore.settings.currencyCode))
            }
        }
    }
}

struct OffPeakView: View {
    let report: TrendsReport
    @EnvironmentObject private var tariffStore: TariffSettingsStore

    var body: some View {
        let tariff = tariffStore.settings
        AnalysisPage(
            title: "Off-Peak Use",
            value: EnergyFormatters.percent(report.offPeakShare),
            caption: "Of energy used off-peak",
            note: "Complete weeks only, using the off-peak hours in Settings."
        ) {
            Chart(report.weeks) { week in
                BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear), y: .value("Energy", week.offPeakKWh), width: .ratio(0.65))
                    .foregroundStyle(by: .value("Rate", "Off-Peak (HC)"))
                BarMark(x: .value("Week", week.weekStart, unit: .weekOfYear), y: .value("Energy", week.peakKWh), width: .ratio(0.65))
                    .foregroundStyle(by: .value("Rate", "Peak (HP)"))
            }
            .chartForegroundStyleScale(["Off-Peak (HC)": Color.energy, "Peak (HP)": Color.energy.opacity(0.3)])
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
            caption: fit.slope < 0 ? "More per day for each degree colder" : "More per day for each degree warmer",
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
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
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
