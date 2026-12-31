//
//  MainTabView.swift
//  WattSpiritiOS
//

import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            ConsumptionView()
                .tabItem {
                    Label("Consumption", systemImage: "chart.xyaxis.line")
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
}