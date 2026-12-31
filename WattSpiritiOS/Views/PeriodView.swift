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

    @State private var scope: Scope = .week

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Scope", selection: $scope) {
                        ForEach(Scope.allCases) { scope in
                            Text(scope.rawValue).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                if store.isLoading && store.samples.isEmpty {
                    Section {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    }
                } else if let error = store.errorMessage {
                    Section {
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else if scopedSamples.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label("No Data", systemImage: "bolt.slash")
                        } description: {
                            Text("Pull to refresh when you are connected.")
                        }
                    }
                } else {
                    heroSection
                    chartSection
                    if scopedSummary.totalKWh > 0 {
                        Section {
                            NavigationLink {
                                CostDetailView(summary: scopedSummary, currency: tariffStore.settings.currencyCode)
                            } label: {
                                LabeledContent("Estimated cost") {
                                    Text(EnergyFormatters.currency(scopedSummary.estimatedTotalCost, code: tariffStore.settings.currencyCode))
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Summary")
            .navigationBarTitleDisplayMode(.large)
            .safeAreaInset(edge: .top, spacing: 0) {
                if session.usesSampleData {
                    Text("Sample data")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(.bar)
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await reload(force: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(store.isLoading)
                    .accessibilityLabel("Refresh")
                }
            }
            .refreshable { await reload(force: true) }
            .task(id: scope) { await reload(force: false) }
            .onChange(of: tariffStore.settings) { _, _ in
                store.recompute(tariff: tariffStore.settings)
            }
        }
    }

    private var heroSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(formattedKWh(scopedSummary.totalKWh))
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .accessibilityLabel("\(formattedKWh(scopedSummary.totalKWh)) used")

                Text(scope == .day ? "Today" : "Past 7 days")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if scopedSummary.peakWatts > 0 {
                    Text("Peak \(EnergyFormatters.watts.string(from: NSNumber(value: scopedSummary.peakWatts)) ?? "0") W")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var chartSection: some View {
        Section {
            Chart(scopedSamples) { sample in
                LineMark(
                    x: .value("Time", sample.time),
                    y: .value("Watts", sample.watts)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Color.accentColor.opacity(0.9))
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 4)) {
                    AxisValueLabel(format: scope == .day ? .dateTime.hour() : .dateTime.month().day())
                }
            }
            .frame(height: 200)
        }
    }

    private var scopedInterval: DateInterval {
        let calendar = Calendar.current
        let end = Date.now
        switch scope {
        case .day:
            let start = calendar.startOfDay(for: end)
            return DateInterval(start: start, end: end)
        case .week:
            let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: end)) ?? end
            return DateInterval(start: start, end: end)
        }
    }

    private var scopedSamples: [PowerSample] {
        store.samples(in: scopedInterval)
    }

    private var scopedSummary: ConsumptionSummary {
        ConsumptionAnalytics.summary(samples: scopedSamples, tariff: tariffStore.settings)
    }

    private func reload(force: Bool) async {
        await store.load(
            interval: scopedInterval,
            session: session,
            tariff: tariffStore.settings,
            force: force
        )
    }

    private func formattedKWh(_ value: Double) -> String {
        let number = EnergyFormatters.kWh.string(from: NSNumber(value: value)) ?? "0"
        return "\(number) kWh"
    }
}

#Preview {
    PeriodView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
        .environmentObject(ConsumptionStore())
}