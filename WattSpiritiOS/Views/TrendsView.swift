//
//  TrendsView.swift
//  WattSpiritiOS
//

import Charts
import SwiftUI

struct TrendsView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @EnvironmentObject private var store: ConsumptionStore
    @EnvironmentObject private var weather: WeatherStore

    @State private var layout = HeatmapLayout.week
    @State private var writtenSummary: String?

    var body: some View {
        NavigationStack {
            List {
                if let report = store.report {
                    Section {
                        Picker("Heat Map", selection: $layout) {
                            ForEach(HeatmapLayout.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    }
                    Section {
                        HeatmapView(days: store.days, layout: layout).padding(.vertical, 4)
                    }
                    if let forecast = report.forecast {
                        forecastSection(forecast, report: report)
                    }
                    patternsSection(report)
                    analysisSection(report)
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle("Trends")
            .toolbarTitleDisplayMode(.inlineLarge)
            .contentMargins(.top, 8, for: .scrollContent)
            .overlay { placeholder }
            .refreshable { await load(force: true) }
            .task { await load(force: false) }
            .onChange(of: weather.temperatures) { _, temperatures in
                Task { await store.recompute(tariff: tariffStore.settings, temperatures: temperatures) }
            }
            .task(id: store.report?.findings) {
                writtenSummary = nil
                guard let findings = store.report?.findings else { return }
                writtenSummary = await PatternWriter.summary(of: findings)
            }
        }
    }

    // MARK: - Sections

    private func forecastSection(_ forecast: Forecast, report: TrendsReport) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(EnergyFormatters.kWh(forecast.expectedKWh))
                        .font(.system(.title, design: .rounded, weight: .semibold))
                    Text("Likely \(forecast.lowKWh.formatted(.number.precision(.fractionLength(0))))–\(forecast.highKWh.formatted(.number.precision(.fractionLength(0)))) kWh")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                ForecastChart(days: report.days.suffix(13), forecast: forecast).frame(height: 120)
            }
            .padding(.vertical, 4)

            if let celsius = forecast.celsius {
                LabeledContent("Temperature", value: EnergyFormatters.celsius(celsius))
            }
            switch weather.state {
            case .off: Button("Use Local Weather") { Task { await weather.enable() } }
            case .loading: LabeledContent("Getting Weather") { ProgressView() }
            case .failed: Button("Try Local Weather Again") { Task { await weather.enable() } }
            case .ready: EmptyView()
            }
        } header: {
            Text("Tomorrow")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Over the last \(forecast.testedDays) days, this forecast was off by \(EnergyFormatters.kWh(forecast.typicalErrorKWh)) on average.")
                if weather.state == .failed {
                    Text("Weather isn’t available, so this uses past readings only.")
                }
                WeatherCredit()
            }
        }
    }

    private func patternsSection(_ report: TrendsReport) -> some View {
        Section {
            if let writtenSummary {
                Text(writtenSummary)
            } else {
                ForEach(report.findings.prefix(3), id: \.self) { Text($0) }
            }
        } header: {
            Text("Patterns")
        } footer: {
            if writtenSummary != nil {
                Text("Summarized on this device by Apple Intelligence.")
            }
        }
    }

    private func analysisSection(_ report: TrendsReport) -> some View {
        Section("Analysis") {
            NavigationLink { DailyUseView(report: report) } label: {
                LabeledContent("Daily Use", value: EnergyFormatters.kWh(report.averageKWh))
            }
            NavigationLink { TypicalDayView(report: report) } label: {
                LabeledContent("Typical Day", value: report.weekdayProfile.max { $0.medianWatts < $1.medianWatts }.map { EnergyFormatters.hour($0.hour) } ?? "")
            }
            NavigationLink { AlwaysOnView(report: report) } label: {
                LabeledContent("Always On", value: EnergyFormatters.watts(report.alwaysOnWatts))
            }
            NavigationLink { OffPeakView(report: report) } label: {
                LabeledContent("Off-Peak Use", value: EnergyFormatters.percent(report.offPeakShare))
            }
            if let fit = report.temperatureFit {
                NavigationLink { TemperatureView(fit: fit) } label: {
                    LabeledContent("Temperature", value: fit.correlation < -0.4 ? "Strong Link" : "Weak Link")
                }
            }
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        if store.report == nil {
            if store.isLoading {
                ProgressView()
            } else if let message = store.errorMessage {
                ContentUnavailableView("Can’t Load Readings", systemImage: "wifi.exclamationmark", description: Text(message))
            } else {
                ContentUnavailableView("Not Enough History", systemImage: "calendar", description: Text("Trends appear after a week of readings."))
            }
        }
    }

    private func load(force: Bool) async {
        await weather.loadIfEnabled(session: session)
        await store.load(
            lastDays: ConsumptionStore.trendDays,
            session: session,
            tariff: tariffStore.settings,
            temperatures: weather.temperatures,
            force: force
        )
    }
}

private struct ForecastChart: View {
    let days: ArraySlice<DayRecord>
    let forecast: Forecast

    var body: some View {
        Chart {
            ForEach(days) { day in
                BarMark(x: .value("Day", day.day, unit: .day), y: .value("Energy", day.totalKWh), width: .ratio(0.6))
                    .foregroundStyle(Color.energy.opacity(0.35))
                    .cornerRadius(3)
            }
            BarMark(x: .value("Day", forecast.day, unit: .day), y: .value("Energy", forecast.expectedKWh), width: .ratio(0.6))
                .foregroundStyle(Color.energy)
                .cornerRadius(3)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 7)) {
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        }
        .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
        .chartYAxisLabel("kWh")
        .accessibilityLabel("Last two weeks and tomorrow’s forecast")
    }
}

/// Apple requires its mark and legal link wherever its weather data appears.
struct WeatherCredit: View {
    @EnvironmentObject private var weather: WeatherStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let attribution = weather.attribution {
            Link(destination: attribution.legalPageURL) {
                AsyncImage(url: colorScheme == .dark ? attribution.combinedMarkDarkURL : attribution.combinedMarkLightURL) {
                    $0.resizable().scaledToFit()
                } placeholder: {
                    Text(attribution.serviceName)
                }
                .frame(height: 12)
            }
            .accessibilityLabel("Weather data sources")
        }
    }
}
