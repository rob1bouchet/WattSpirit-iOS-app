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
        }
    }
}