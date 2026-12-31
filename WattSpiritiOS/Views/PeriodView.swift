//
//  PeriodView.swift
//  WattSpiritiOS
//

import Charts
import SwiftUI

struct PeriodView: View {
    enum Scope: CaseIterable, Identifiable {
        case day, week

        var id: Self { self }
        var title: LocalizedStringKey { self == .day ? "Day" : "Week" }
    }

    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @EnvironmentObject private var store: ConsumptionStore
    @EnvironmentObject private var weather: WeatherStore

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scope = Scope.week
    @State private var selectedDate: Date?

    private let calendar = Calendar.current

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Period", selection: $scope) {
                        ForEach(Scope.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if !scopedDays.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 16) {
                            headline
                            chart.frame(height: 200).dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        }
                        .padding(.vertical, 4)
                    } footer: {
                        RefreshProblem()
                    }
                    Section {
                        NavigationLink {
                            CostDetailView(totals: totals)
                        } label: {
                            LabeledContent("Estimated Cost") {
                                Text(EnergyFormatters.currency(totals.cost(tariffStore.settings), code: tariffStore.settings.currencyCode))
                            }
                        }
                        LabeledContent("Highest Power", value: EnergyFormatters.power(Double(totals.peakWatts)))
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
            .onChange(of: scope) { selectedDate = nil }
            .sensoryFeedback(.selection, trigger: selectedDay?.day ?? selectedPoint?.time) { _, new in new != nil }
        }
    }

    private var headline: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(headlineValue)
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
            Text(headlineCaption)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var headlineValue: String {
        if let selectedDay { return EnergyFormatters.kWh(selectedDay.totalKWh) }
        if let selectedPoint { return EnergyFormatters.power(selectedPoint.watts) }
        return EnergyFormatters.kWh(totals.totalKWh)
    }

    private var headlineCaption: String {
        if let selectedDay {
            let date = EnergyFormatters.longDate(selectedDay.day)
            return calendar.isDateInToday(selectedDay.day) ? String(localized: "\(date), so far") : date
        }
        if let selectedPoint { return selectedPoint.time.formatted(date: .omitted, time: .shortened) }
        let period = scope == .day ? String(localized: "Today") : String(localized: "Last 7 Days")
        return session.usesSampleData ? String(localized: "\(period) · Sample Data") : period
    }

    @ViewBuilder
    private var chart: some View {
        switch scope {
        case .day:
            Chart {
                ForEach(store.todayCurve) { point in
                    AreaMark(x: .value("Time", point.time), y: .value("Power", point.watts / 1000))
                        .foregroundStyle(Color.energy.opacity(0.15))
                    LineMark(x: .value("Time", point.time), y: .value("Power", point.watts / 1000))
                        .foregroundStyle(Color.energy)
                }
                if let selectedPoint {
                    RuleMark(x: .value("Time", selectedPoint.time))
                        .foregroundStyle(Color.secondary.opacity(0.5))
                    PointMark(x: .value("Time", selectedPoint.time), y: .value("Power", selectedPoint.watts / 1000))
                        .foregroundStyle(Color.energy)
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartXScale(domain: dayDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 6)) { value in
                    AxisGridLine()
                    AxisValueLabel { value.as(Date.self).map { Text(EnergyFormatters.hour(of: $0)) } }
                }
            }
            .chartYAxisLabel("kW")
        case .week:
            Chart(scopedDays) { day in
                BarMark(x: .value("Day", day.day, unit: .day), y: .value("Energy", day.totalKWh), width: .ratio(0.6))
                    .foregroundStyle(Color.energy.opacity(barOpacity(day)))
                    .cornerRadius(4)
            }
            .chartXSelection(value: $selectedDate)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) {
                    AxisValueLabel(format: .dateTime.weekday(typeSize > .xLarge ? .narrow : .abbreviated), centered: true)
                }
            }
            .chartYAxisLabel("kWh")
        }
    }

    /// An unfinished day is faded so it doesn't read as a drop in use.
    private func barOpacity(_ day: DayRecord) -> Double {
        if let selectedDay { return day == selectedDay ? 1 : 0.35 }
        return day.isComplete ? 1 : 0.35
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

    // MARK: - Data

    private var selectedDay: DayRecord? {
        guard scope == .week, let selectedDate else { return nil }
        return scopedDays.first { calendar.isDate($0.day, inSameDayAs: selectedDate) }
    }

    private var selectedPoint: PowerPoint? {
        guard scope == .day, let selectedDate else { return nil }
        return store.todayCurve.min {
            abs($0.time.timeIntervalSince(selectedDate)) < abs($1.time.timeIntervalSince(selectedDate))
        }
    }

    private var dayDomain: ClosedRange<Date> {
        let start = calendar.startOfDay(for: .now)
        return start...(calendar.date(byAdding: .day, value: 1, to: start) ?? .now)
    }

    private var scopedDays: [DayRecord] {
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

/// Says when the readings on screen are older than the last attempt to refresh them.
struct RefreshProblem: View {
    @EnvironmentObject private var store: ConsumptionStore

    var body: some View {
        if store.errorMessage != nil, let loadedAt = store.loadedAt {
            Text("Couldn’t update. Last updated \(loadedAt.formatted(date: .omitted, time: .shortened)).")
        }
    }
}

#Preview {
    PeriodView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
        .environmentObject(ConsumptionStore())
        .environmentObject(WeatherStore())
}
