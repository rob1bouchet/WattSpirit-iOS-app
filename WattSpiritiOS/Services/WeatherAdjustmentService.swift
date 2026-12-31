//
//  WeatherAdjustmentService.swift
//  WattSpiritiOS
//

import CoreLocation
import Foundation

#if canImport(WeatherKit)
import WeatherKit
#endif

/// Optional WeatherKit integration. Falls back to neutral multiplier when unavailable.
actor WeatherAdjustmentService {
    static let shared = WeatherAdjustmentService()

    #if canImport(WeatherKit)
    private let weatherService = WeatherService.shared
    #endif

    /// Returns a small multiplier around 1.0 (e.g. colder tomorrow → slightly higher use).
    func heatingCoolingNudge(referenceDate: Date = .now) async -> Double {
        #if canImport(WeatherKit)
        do {
            let location = CLLocation(latitude: 48.8566, longitude: 2.3522)
            let current = try await weatherService.weather(for: location)
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: referenceDate) ?? referenceDate
            let daily = current.dailyForecast.forecast
            guard let today = daily.first(where: { Calendar.current.isDate($0.date, inSameDayAs: referenceDate) }),
                  let next = daily.first(where: { Calendar.current.isDate($0.date, inSameDayAs: tomorrow) }) else {
                return 1.0
            }
            let delta = next.highTemperature.converted(to: .celsius).value - today.highTemperature.converted(to: .celsius).value
            if delta <= -3 { return 1.04 }
            if delta <= -1 { return 1.02 }
            if delta >= 3 { return 0.97 }
            if delta >= 1 { return 0.99 }
            return 1.0
        } catch {
            return 1.0
        }
        #else
        return 1.0
        #endif
    }
}