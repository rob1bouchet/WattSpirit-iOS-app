//
//  MainTabView.swift
//  WattSpiritiOS
//

import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            PeriodView()
                .tabItem {
                    Label("Summary", systemImage: "gauge.with.needle")
                }

            TrendsView()
                .tabItem {
                    Label("Trends", systemImage: "square.grid.3x3")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
        .environmentObject(ConsumptionStore())
}