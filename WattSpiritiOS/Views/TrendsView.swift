//
//  TrendsView.swift
//  WattSpiritiOS
//

import SwiftUI

struct TrendsView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @EnvironmentObject private var store: ConsumptionStore

    @State private var heatmapLayout: HeatmapLayout = .week
    @State private var forecast: ConsumptionForecast?
    @State private var patternSummary: String?

    private let trendsInterval: DateInterval = {
        let calendar = Calendar.current
        let end = Date.now
        let start = calendar.date(byAdding: .day, value: -89, to: calendar.startOfDay(for: end)) ?? end
        return DateInterval(start: start, end: end)
    }()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Heat map", selection: $heatmapLayout) {
                        ForEach(HeatmapLayout.allCases) { layout in
                            Text(layout.rawValue).tag(layout)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                }

                if store.isLoading && store.samples.isEmpty {
                    Section { ProgressView().frame(maxWidth: .infinity) }
                } else if let model = heatmapModel {
                    Section {
                        ConsumptionHeatmapView(model: model)
                            .padding(.vertical, 6)
                    }
                }

                if let forecast {
                    Section("Tomorrow") {
                        LabeledContent("Expected use") {
                            Text(String(format: "%.1f kWh", forecast.expectedKWh))
                        }
                        Text(forecast.rationale)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if let patternSummary {
                    Section {
                        Text(patternSummary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Trends")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await reload(force: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(store.isLoading)
                }
            }
            .refreshable { await reload(force: true) }
            .task { await reload(force: false) }
            .onChange(of: store.dailyBuckets) { _, _ in
                refreshDerivedInsights()
            }
        }
    }

    private var heatmapModel: HeatmapModel? {
        ConsumptionHeatmapBuilder.build(samples: store.samples(in: trendsInterval), layout: heatmapLayout)
    }

    private func reload(force: Bool) async {
        await store.load(
            interval: trendsInterval,
            session: session,
            tariff: tariffStore.settings,
            force: force
        )
        await refreshForecast()
        refreshDerivedInsights()
    }

    private func refreshDerivedInsights() {
        let buckets = store.buckets(in: trendsInterval)
        let insights = ConsumptionInsightsEngine.insights(from: buckets)
        patternSummary = insights.map(\.detail).joined(separator: " ")
    }

    private func refreshForecast() async {
        let nudge = await WeatherAdjustmentService.shared.heatingCoolingNudge()
        forecast = ConsumptionInsightsEngine.forecastNextDay(
            from: store.dailyBuckets,
            weatherNudge: nudge
        )
    }
}

#Preview {
    TrendsView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
        .environmentObject(ConsumptionStore())
}