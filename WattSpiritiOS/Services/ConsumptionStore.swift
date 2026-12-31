//
//  ConsumptionStore.swift
//  WattSpiritiOS
//

import Foundation

@MainActor
final class ConsumptionStore: ObservableObject {
    @Published private(set) var samples: [PowerSample] = []
    @Published private(set) var summary = ConsumptionSummary.empty
    @Published private(set) var dailyBuckets: [DailyEnergyBucket] = []
    @Published private(set) var monthlyBuckets: [MonthlyEnergyBucket] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var loadedInterval: DateInterval?

    private let networking = NetworkingManager()

    func load(
        interval: DateInterval,
        session: SessionStore,
        tariff: TariffSettings,
        force: Bool = false
    ) async {
        if session.usesSampleData {
            await loadSampleData(tariff: tariff, force: force)
            return
        }

        if !force, let loadedInterval, loadedInterval.contains(interval.start), loadedInterval.contains(interval.end), !samples.isEmpty {
            recompute(tariff: tariff)
            return
        }

        guard let token = session.token else {
            errorMessage = NetworkingError.missingToken.localizedDescription
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let chunks = try await networking.fetchConsumption(from: interval.start, to: interval.end, token: token)
            samples = ConsumptionAnalytics.flatten(chunks)
            loadedInterval = interval
            recompute(tariff: tariff)
        } catch NetworkingError.missingToken {
            session.signOut()
            errorMessage = NetworkingError.missingToken.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func recompute(tariff: TariffSettings) {
        summary = ConsumptionAnalytics.summary(samples: samples, tariff: tariff)
        dailyBuckets = ConsumptionAnalytics.dailyBuckets(samples: samples, tariff: tariff)
        monthlyBuckets = ConsumptionAnalytics.monthlyBuckets(samples: samples, tariff: tariff)
    }

    func samples(in interval: DateInterval) -> [PowerSample] {
        samples.filter { interval.contains($0.time) }
    }

    func buckets(in interval: DateInterval) -> [DailyEnergyBucket] {
        dailyBuckets.filter { interval.contains($0.day) }
    }

    private func loadSampleData(tariff: TariffSettings, force: Bool) async {
        if !force, !samples.isEmpty {
            recompute(tariff: tariff)
            return
        }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        samples = MockConsumptionData.samples(dayCount: 90)
        if let first = samples.first, let last = samples.last {
            loadedInterval = DateInterval(start: first.time, end: last.time)
        }
        recompute(tariff: tariff)
    }
}

private extension DateInterval {
    func contains(_ date: Date) -> Bool {
        date >= start && date <= end
    }
}

extension ConsumptionSummary {
    static let empty = ConsumptionSummary(
        sampleCount: 0, totalKWh: 0, offPeakKWh: 0, peakKWh: 0,
        averageWatts: 0, peakWatts: 0, estimatedPeakCost: 0, estimatedOffPeakCost: 0
    )
}