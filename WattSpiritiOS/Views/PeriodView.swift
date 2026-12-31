//
//  PeriodView.swift
//  WattSpiritiOS
//

import Charts
import SwiftUI

struct PeriodView: View {
    enum Scope: String, CaseIterable, Identifiable {
        case day = "Day"
        case week = "Week"
        var id: String { rawValue }
    }

    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @EnvironmentObject private var store: ConsumptionStore
    @EnvironmentObject private var weather: WeatherStore

    @State private var scope = Scope.week

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Period", selection: $scope) {
                        ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if !scopedDays.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 16) {
                            headline
                            chart.frame(height: 200)
                        }
                        .padding(.vertical, 4)
                    }
                    Section {
                        NavigationLink {
                            CostDetailView(totals: totals)
                        } label: {
                            LabeledContent("Estimated Cost") {
                                Text(EnergyFormatters.currency(totals.cost(tariffStore.settings), code: tariffStore.settings.currencyCode))
                            }
                        }
                        LabeledContent("Highest Power", value: EnergyFormatters.watts(Double(totals.peakWatts)))
                    }
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle("Summary")
            .toolbarTitleDisplayMode(.inlineLarge)
            .contentMargins(.top, 8, for: .scrollContent)
            .overlay { placeholder }
            .refreshable { await load(force: true) }
            .task { await load(force: false) }
        }
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(EnergyFormatters.kWh(totals.totalKWh))
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
            Text((scope == .day ? "Today" : "Last 7 Days") + (session.usesSampleData ? " · Sample Data" : ""))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var chart: some View {
        switch scope {
        case .day:
            Chart(store.todayCurve) { point in
                AreaMark(x: .value("Time", point.time), y: .value("Power", point.watts / 1000))
                    .foregroundStyle(Color.energy.opacity(0.15))
                LineMark(x: .value("Time", point.time), y: .value("Power", point.watts / 1000))
                    .foregroundStyle(Color.energy)
            }
            .chartXScale(domain: dayDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 6)) {
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.hour())
                }
            }
            .chartYAxisLabel("kW")
        case .week:
            Chart(scopedDays) { day in
                BarMark(x: .value("Day", day.day, unit: .day), y: .value("Energy", day.totalKWh), width: .ratio(0.6))
                    .foregroundStyle(Color.energy)
                    .cornerRadius(4)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) {
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                }
            }
            .chartYAxisLabel("kWh")
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        if scopedDays.isEmpty {
            if store.isLoading {
                ProgressView()
            } else if let message = store.errorMessage {
                ContentUnavailableView("Can’t Load Readings", systemImage: "wifi.exclamationmark", description: Text(message))
            } else {
                ContentUnavailableView("No Readings", systemImage: "bolt.slash", description: Text("Pull down to refresh."))
            }
        }
    }

    private var dayDomain: ClosedRange<Date> {
        let start = Calendar.current.startOfDay(for: .now)
        return start...(Calendar.current.date(byAdding: .day, value: 1, to: start) ?? .now)
    }

    private var scopedDays: [DayRecord] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let start = scope == .day ? today : calendar.date(byAdding: .day, value: -6, to: today) ?? today
        return store.days.filter { $0.day >= start }
    }

    private var totals: EnergyTotals { EnergyTotals(scopedDays) }

    private func load(force: Bool) async {
        await store.load(
            lastDays: 7,
            session: session,
            tariff: tariffStore.settings,
            temperatures: weather.temperatures,
            force: force
        )
    }
}
