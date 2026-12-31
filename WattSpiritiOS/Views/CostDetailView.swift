//
//  CostDetailView.swift
//  WattSpiritiOS
//

import SwiftUI

struct CostDetailView: View {
    let summary: ConsumptionSummary
    let currency: String

    var body: some View {
        List {
            Section {
                LabeledContent("HP") {
                    Text(EnergyFormatters.currency(summary.estimatedPeakCost, code: currency))
                }
                LabeledContent("HC") {
                    Text(EnergyFormatters.currency(summary.estimatedOffPeakCost, code: currency))
                }
                LabeledContent("Total") {
                    Text(EnergyFormatters.currency(summary.estimatedTotalCost, code: currency))
                        .fontWeight(.medium)
                }
            } footer: {
                Text("Estimates use the rates in Settings.")
            }

            Section {
                LabeledContent("HP energy") {
                    Text(String(format: "%.1f kWh", summary.peakKWh))
                }
                LabeledContent("HC energy") {
                    Text(String(format: "%.1f kWh", summary.offPeakKWh))
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Cost")
        .navigationBarTitleDisplayMode(.inline)
    }
}