//
//  MainTabView.swift
//  WattSpiritiOS
//

import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var tariffStore: TariffSettingsStore
    @EnvironmentObject private var store: ConsumptionStore
    @EnvironmentObject private var weather: WeatherStore

    var body: some View {
        TabView {
            PeriodView()
                .tabItem {
                    Label("Summary", systemImage: "bolt.fill")
                }

            TrendsView()
                .tabItem {
                    Label("Trends", systemImage: "chart.bar.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
        .onChange(of: tariffStore.settings) { _, tariff in
            Task { await store.recompute(tariff: tariff, temperatures: weather.temperatures) }
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
        .environmentObject(ConsumptionStore())
        .environmentObject(WeatherStore())
}