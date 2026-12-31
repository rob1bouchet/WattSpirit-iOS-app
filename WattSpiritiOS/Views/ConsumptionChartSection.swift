//
//  ConsumptionChartSection.swift
//  WattSpiritiOS
//

import Charts
import SwiftUI

struct ConsumptionChartSection: View {
    let mode: ChartDisplayMode
    let samples: [PowerSample]
    let dailyBuckets: [DailyEnergyBucket]
    let monthlyBuckets: [MonthlyEnergyBucket]
    let tariff: TariffSettings

    private let calendar = Calendar.current

    var body: some View {
        Group {
            switch mode {
            case .timeline:
                timelineChart
            case .dayOverlay:
                overlayChart
            case .dailyTotals:
                dailyChart
            case .monthlyTotals:
                monthlyChart
            }
        }
        .frame(minHeight: 240)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: mode == .monthlyTotals ? 6 : 5)) { _ in
                AxisGridLine()
                AxisTick()
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                AxisTick()
                AxisValueLabel()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Consumption chart")
    }

    private var timelineChart: some View {
        Chart(samples) { sample in
            LineMark(
                x: .value("Time", sample.time),
                y: .value("Power (W)", sample.watts)
            )
            .interpolationMethod(.catmullRom)
            .foregroundStyle(.tint)
        }
        .chartYScale(domain: .automatic(includesZero: true))
        .chartXAxisLabel("Time")
        .chartYAxisLabel("Power (W)")
    }

    private var overlayChart: some View {
        let grouped = Dictionary(grouping: samples) { calendar.startOfDay(for: $0.time) }
        return Chart {
            ForEach(grouped.keys.sorted(), id: \.self) { day in
                let dayLabel = EnergyFormatters.dayLabel(day)
                let entries = grouped[day] ?? []
                ForEach(entries) { sample in
                    LineMark(
                        x: .value("Time of day", ConsumptionAnalytics.timeOfDayDate(from: sample, calendar: calendar)),
                        y: .value("Power (W)", sample.watts)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(by: .value("Day", dayLabel))
                }
            }
        }
        .chartForegroundStyleScale(range: ChartColorPalette.semantic)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().minute())
            }
        }
        .chartYAxisLabel("Power (W)")
    }

    private var dailyChart: some View {
        Chart(dailyBuckets) { bucket in
            BarMark(
                x: .value("Day", bucket.day, unit: .day),
                y: .value("HC (kWh)", bucket.offPeakKWh)
            )
            .foregroundStyle(by: .value("Tariff", "HC"))
            BarMark(
                x: .value("Day", bucket.day, unit: .day),
                y: .value("HP (kWh)", bucket.peakKWh)
            )
            .foregroundStyle(by: .value("Tariff", "HP"))
        }
        .chartForegroundStyleScale([
            "HC": Color.teal,
            "HP": Color.orange
        ])
        .chartYAxisLabel("Energy (kWh)")
    }

    private var monthlyChart: some View {
        Chart(monthlyBuckets) { bucket in
            BarMark(
                x: .value("Month", bucket.month, unit: .month),
                y: .value("HC (kWh)", bucket.offPeakKWh)
            )
            .foregroundStyle(by: .value("Tariff", "HC"))
            BarMark(
                x: .value("Month", bucket.month, unit: .month),
                y: .value("HP (kWh)", bucket.peakKWh)
            )
            .foregroundStyle(by: .value("Tariff", "HP"))
        }
        .chartForegroundStyleScale([
            "HC": Color.teal,
            "HP": Color.orange
        ])
        .chartYAxisLabel("Energy (kWh)")
    }
}

private enum ChartColorPalette {
    static let semantic: [Color] = [.blue, .green, .orange, .purple, .pink, .mint, .indigo]
}