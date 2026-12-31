//
//  SettingsView.swift
//  WattSpiritiOS
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore

    @FocusState private var isEditingRate: Bool
    @State private var confirmsSignOut = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    rateRow("Peak (HP)", value: $tariffStore.settings.peakRatePerKWh)
                    rateRow("Off-Peak (HC)", value: $tariffStore.settings.offPeakRatePerKWh)
                } header: {
                    Text("Rates")
                } footer: {
                    Text("Prices per kWh, as shown on your electricity bill.")
                }

                Section("Off-Peak Hours") {
                    DatePicker("From", selection: time($tariffStore.settings.offPeakStartMinutes), displayedComponents: .hourAndMinute)
                    DatePicker("To", selection: time($tariffStore.settings.offPeakEndMinutes), displayedComponents: .hourAndMinute)
                }

                Section {
                    if session.usesSampleData {
                        Button("Leave Sample Data") { session.signOut() }
                    } else {
                        Button("Sign Out", role: .destructive) { confirmsSignOut = true }
                    }
                }
            }
            .navigationTitle("Settings")
            .toolbarTitleDisplayMode(.inlineLarge)
            .contentMargins(.top, 8, for: .scrollContent)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isEditingRate = false }
                }
            }
            .alert("Sign Out?", isPresented: $confirmsSignOut) {
                Button("Sign Out", role: .destructive) { session.signOut() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your rates stay on this device.")
            }
        }
    }

    private func rateRow(_ title: String, value: Binding<Double>) -> some View {
        LabeledContent(title) {
            TextField(
                title,
                value: Binding(get: { value.wrappedValue }, set: { value.wrappedValue = max(0, $0) }),
                format: .currency(code: tariffStore.settings.currencyCode).precision(.fractionLength(2...4))
            )
            .keyboardType(.decimalPad)
            .multilineTextAlignment(.trailing)
            .focused($isEditingRate)
        }
    }

    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding {
            calendar.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
}
