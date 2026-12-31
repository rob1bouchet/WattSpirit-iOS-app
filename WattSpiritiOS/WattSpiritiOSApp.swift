//
//  WattSpiritiOSApp.swift
//  WattSpiritiOS
//

import SwiftUI

@main
struct WattSpiritiOSApp: App {
    @StateObject private var session = SessionStore()
    @StateObject private var tariffStore = TariffSettingsStore()
    @StateObject private var consumptionStore = ConsumptionStore()
    @StateObject private var weatherStore = WeatherStore()

    var body: some Scene {
        WindowGroup {
            Group {
                if session.isAuthenticated {
                    MainTabView()
                } else {
                    LoginView()
                }
            }
            .environmentObject(session)
            .environmentObject(tariffStore)
            .environmentObject(consumptionStore)
            .environmentObject(weatherStore)
            .onChange(of: session.isAuthenticated) { _, isAuthenticated in
                guard !isAuthenticated else { return }
                consumptionStore.reset()
                weatherStore.reset()
            }
        }
    }
}
