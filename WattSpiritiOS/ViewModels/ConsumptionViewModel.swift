//
//  ConsumptionViewModel.swift
//  WattSpiritiOS
//

import Foundation

@MainActor
final class ConsumptionViewModel: ObservableObject {
    @Published var period: AnalysisPeriod = .last30Days
    @Published var customStart = Calendar.current.date(byAdding: .day, value: -29, to: .now) ?? .now
    @Published var customEnd = Date.now
    @Published var chartMode: ChartDisplayMode = .dailyTotals

    @Published private(set) var samples: [PowerSample] = []
    @Published private(set) var summary = ConsumptionSummary(
        sampleCount: 0, totalKWh: 0, offPeakKWh: 0, peakKWh: 0,
        averageWatts: 0, peakWatts: 0, estimatedPeakCost: 0, estimatedOffPeakCost: 0
    )
    @Published private(set) var dailyBuckets: [DailyEnergyBucket] = []
    @Published private(set) var monthlyBuckets: [MonthlyEnergyBucket] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private let networking = NetworkingManager()

    func applyPeriodDefaults() {
        chartMode = period.suggestedChartMode
        if let interval = period.dateInterval() {
            customStart = interval.start
            customEnd = interval.end
        }
    }

    func load(session: SessionStore, tariff: TariffSettings) async {
        guard let token = session.token else {
            errorMessage = NetworkingError.missingToken.localizedDescription
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let interval = resolvedInterval()
        do {
            let chunks = try await networking.fetchConsumption(from: interval.start, to: interval.end, token: token)
            let flattened = ConsumptionAnalytics.flatten(chunks)
            samples = flattened
            summary = ConsumptionAnalytics.summary(samples: flattened, tariff: tariff)
            dailyBuckets = ConsumptionAnalytics.dailyBuckets(samples: flattened, tariff: tariff)
            monthlyBuckets = ConsumptionAnalytics.monthlyBuckets(samples: flattened, tariff: tariff)
        } catch NetworkingError.missingToken {
            session.signOut()
            errorMessage = NetworkingError.missingToken.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshEstimates(tariff: TariffSettings) {
        guard !samples.isEmpty else { return }
        summary = ConsumptionAnalytics.summary(samples: samples, tariff: tariff)
        dailyBuckets = ConsumptionAnalytics.dailyBuckets(samples: samples, tariff: tariff)
        monthlyBuckets = ConsumptionAnalytics.monthlyBuckets(samples: samples, tariff: tariff)
    }

    func resolvedInterval(calendar: Calendar = .current) -> DateInterval {
        if let preset = period.dateInterval() {
            return preset
        }
        let start = calendar.startOfDay(for: customStart)
        let end = customEnd
        return DateInterval(start: start, end: max(end, start))
    }
}