//
//  CostDetailView.swift
//  WattSpiritiOS
//

import SwiftUI

struct CostDetailView: View {
    let totals: EnergyTotals

    @EnvironmentObject private var tariffStore: TariffSettingsStore

    var body: some View {
        let tariff = tariffStore.settings
        List {
            Section {
                row("Peak (HP)", energy: totals.peakKWh, cost: totals.peakKWh * tariff.peakRatePerKWh)
                row("Off-Peak (HC)", energy: totals.offPeakKWh, cost: totals.offPeakKWh * tariff.offPeakRatePerKWh)
                LabeledContent("Total", value: EnergyFormatters.currency(totals.cost(tariff), code: tariff.currencyCode))
                    .fontWeight(.semibold)
            } footer: {
                Text("Uses the rates and off-peak hours in Settings. Standing charges aren’t included.")
            }
        }
        .navigationTitle("Estimated Cost")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ title: LocalizedStringKey, energy: Double, cost: Double) -> some View {
        LabeledContent {
            Text(EnergyFormatters.currency(cost, code: tariffStore.settings.currencyCode))
        } label: {
            Text(title)
            Text(EnergyFormatters.kWh(energy))
        }
    }
}
