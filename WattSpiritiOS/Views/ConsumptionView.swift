//
//  ConsumptionView.swift
//  WattSpiritiOS
//

import SwiftUI

struct ConsumptionView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @StateObject private var viewModel = ConsumptionViewModel()

    var body: some View {
        NavigationStack {
            List {
                periodSection
                if viewModel.isLoading {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .accessibilityLabel("Loading consumption data")
                    }
                }
                if let error = viewModel.errorMessage {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.subheadline)
                    }
                }
                if !viewModel.samples.isEmpty {
                    summarySection
                    chartSection
                    costSection
                } else if !viewModel.isLoading && viewModel.errorMessage == nil {
                    Section {
                        ContentUnavailableView(
                            "No Data",
                            systemImage: "chart.line.uptrend.xyaxis",
                            description: Text("Choose a period and load your consumption history.")
                        )
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Consumption")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await viewModel.load(session: session, tariff: tariffStore.settings) }
                    } label: {
                        Label("Load", systemImage: "arrow.clockwise")
                    }
                    .disabled(viewModel.isLoading)
                }
            }
            .refreshable {
                await viewModel.load(session: session, tariff: tariffStore.settings)
            }
            .onChange(of: viewModel.period) { _, _ in
                viewModel.applyPeriodDefaults()
            }
            .onAppear {
                viewModel.applyPeriodDefaults()
            }
            .onChange(of: tariffStore.settings) { _, newValue in
                viewModel.refreshEstimates(tariff: newValue)
            }
        }
    }

    private var periodSection: some View {
        Section {
            Picker("Period", selection: $viewModel.period) {
                ForEach(AnalysisPeriod.allCases) { period in
                    Text(period.rawValue).tag(period)
                }
            }
            .pickerStyle(.menu)

            if viewModel.period == .custom {
                DatePicker("Start", selection: $viewModel.customStart, displayedComponents: .date)
                DatePicker("End", selection: $viewModel.customEnd, in: viewModel.customStart..., displayedComponents: .date)
            } else {
                LabeledContent("Range") {
                    Text(rangeLabel)
                        .foregroundStyle(.secondary)
                }
            }

            Picker("Chart", selection: $viewModel.chartMode) {
                ForEach(availableChartModes) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Analysis")
        } footer: {
            Text("Longer periods use daily or monthly stacks to keep charts readable. Costs use your HP/HC rates from Settings.")
        }
    }

    private var availableChartModes: [ChartDisplayMode] {
        switch viewModel.period {
        case .last7Days, .custom:
            return [.timeline, .dayOverlay, .dailyTotals]
        case .last30Days, .last90Days:
            return [.dailyTotals, .timeline, .dayOverlay]
        case .lastYear:
            return [.monthlyTotals, .dailyTotals]
        }
    }

    private var rangeLabel: String {
        let interval = viewModel.resolvedInterval()
        let formatter = DateIntervalFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: interval) ?? ""
    }

    private var summarySection: some View {
        Section("Overview") {
            LabeledContent("Total energy") {
                Text(formattedKWh(viewModel.summary.totalKWh))
            }
            LabeledContent("Heures creuses (HC)") {
                Text(formattedKWh(viewModel.summary.offPeakKWh))
            }
            LabeledContent("Heures pleines (HP)") {
                Text(formattedKWh(viewModel.summary.peakKWh))
            }
            LabeledContent("Average power") {
                Text("\(EnergyFormatters.watts.string(from: NSNumber(value: viewModel.summary.averageWatts)) ?? "0") W")
            }
            LabeledContent("Peak power") {
                Text("\(EnergyFormatters.watts.string(from: NSNumber(value: viewModel.summary.peakWatts)) ?? "0") W")
            }
        }
    }

    private var chartSection: some View {
        Section("Chart") {
            ConsumptionChartSection(
                mode: viewModel.chartMode,
                samples: viewModel.samples,
                dailyBuckets: viewModel.dailyBuckets,
                monthlyBuckets: viewModel.monthlyBuckets,
                tariff: tariffStore.settings
            )
            .padding(.vertical, 4)
        }
    }

    private var costSection: some View {
        Section("Estimated cost") {
            LabeledContent("HP") {
                Text(EnergyFormatters.currency(viewModel.summary.estimatedPeakCost, code: tariffStore.settings.currencyCode))
            }
            LabeledContent("HC") {
                Text(EnergyFormatters.currency(viewModel.summary.estimatedOffPeakCost, code: tariffStore.settings.currencyCode))
            }
            LabeledContent("Total") {
                Text(EnergyFormatters.currency(viewModel.summary.estimatedTotalCost, code: tariffStore.settings.currencyCode))
                    .fontWeight(.semibold)
            }
        }
    }

    private func formattedKWh(_ value: Double) -> String {
        let number = EnergyFormatters.kWh.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        return "\(number) kWh"
    }
}

#Preview {
    ConsumptionView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
}