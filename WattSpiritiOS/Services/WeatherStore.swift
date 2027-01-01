//
//  WeatherStore.swift
//  WattSpiritiOS
//

import CoreLocation
import Foundation
import WeatherKit

/// Daily mean temperatures from Apple Weather, only after the person asks for them.
@MainActor
final class WeatherStore: ObservableObject {
    enum State { case off, loading, ready, failed }

    @Published private(set) var temperatures: [Date: Double] = [:]
    @Published private(set) var state = State.off
    @Published private(set) var attribution: WeatherAttribution?

    private let enabledKey = "uses_weather"
    private var isSample = false

    func loadIfEnabled(session: SessionStore) async {
        if session.usesSampleData {
            guard !isSample else { return }
            isSample = true
            temperatures = SampleData.temperatures(dayCount: ConsumptionStore.trendDays)
            state = .ready
        } else if UserDefaults.standard.bool(forKey: enabledKey), state == .off {
            await enable()
        }
    }

    func enable() async {
        state = .loading
        do {
            let location = try await currentLocation()
            temperatures = try await dailyMeans(at: location)
            attribution = try await WeatherService.shared.attribution
            UserDefaults.standard.set(true, forKey: enabledKey)
            state = .ready
        } catch {
            temperatures = [:]
            state = .failed
        }
    }

    func reset() {
        temperatures = [:]
        attribution = nil
        isSample = false
        state = .off
    }

    private func currentLocation() async throws -> CLLocation {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        for try await update in CLLocationUpdate.liveUpdates() {
            if let location = update.location { return location }
            if update.authorizationDenied || update.authorizationDeniedGlobally { throw CLError(.denied) }
        }
        throw CLError(.locationUnknown)
    }

    private func dailyMeans(at location: CLLocation) async throws -> [Date: Double] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard var start = calendar.date(byAdding: .day, value: -ConsumptionStore.trendDays, to: today),
              let end = calendar.date(byAdding: .day, value: 2, to: today) else { return [:] }

        var result: [Date: Double] = [:]
        while start < end, let next = calendar.date(byAdding: .day, value: 10, to: start) {
            let forecast = try await WeatherService.shared.weather(
                for: location,
                including: .daily(startDate: start, endDate: min(next, end))
            )
            for day in forecast {
                let high = day.highTemperature.converted(to: .celsius).value
                let low = day.lowTemperature.converted(to: .celsius).value
                result[calendar.startOfDay(for: day.date)] = (high + low) / 2
            }
            start = next
        }
        return result
    }
}
