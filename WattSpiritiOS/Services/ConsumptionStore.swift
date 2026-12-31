//
//  ConsumptionStore.swift
//  WattSpiritiOS
//

import Foundation

@MainActor
final class ConsumptionStore: ObservableObject {
    static let trendDays = 90

    @Published private(set) var days: [DayRecord] = []
    @Published private(set) var todayCurve: [PowerPoint] = []
    @Published private(set) var report: TrendsReport?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var loadedAt: Date?

    private var samples: [PowerSample] = []
    private var loadedStart: Date?
    private var generation = 0
    private var latestRecompute = 0
    private let networking = NetworkingManager()

    func load(
        lastDays: Int,
        session: SessionStore,
        tariff: TariffSettings,
        temperatures: [Date: Double],
        force: Bool = false
    ) async {
        let now = Date.now
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: 1 - lastDays, to: calendar.startOfDay(for: now)) ?? now
        if !force, let loadedStart, let loadedAt, loadedStart <= start, now.timeIntervalSince(loadedAt) < 900 { return }

        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let requested = generation
        do {
            let fetched: [PowerSample]
            if session.usesSampleData {
                fetched = await Task.detached { SampleData.samples(endingAt: now, dayCount: lastDays) }.value
            } else if let token = session.token {
                let chunks = try await networking.fetchConsumption(from: start, to: now, token: token)
                fetched = await Task.detached { EnergyAnalysis.samples(from: chunks) }.value
            } else {
                throw NetworkingError.missingToken
            }
            guard requested == generation else { return }

            let earlier = samples.filter { $0.time < start }
            samples = await Task.detached { EnergyAnalysis.normalized(earlier + fetched) }.value
            loadedStart = min(loadedStart ?? start, start)
            loadedAt = now
            await recompute(tariff: tariff, temperatures: temperatures)
        } catch NetworkingError.missingToken {
            session.signOut()
        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func recompute(tariff: TariffSettings, temperatures: [Date: Double]) async {
        guard !samples.isEmpty else { return }
        latestRecompute += 1
        let requested = latestRecompute
        let samples = samples
        let result = await Task.detached {
            let days = EnergyAnalysis.dayRecords(samples: samples, tariff: tariff)
            let curve = EnergyAnalysis.curve(samples: samples, from: Calendar.current.startOfDay(for: .now))
            return (days, curve, EnergyAnalysis.report(days: days, temperatures: temperatures))
        }.value
        guard requested == latestRecompute else { return }
        (days, todayCurve, report) = result
    }

    /// Clears one account's readings so the next one never sees them.
    func reset() {
        generation += 1
        latestRecompute += 1
        samples = []
        days = []
        todayCurve = []
        report = nil
        loadedStart = nil
        loadedAt = nil
        errorMessage = nil
    }
}
