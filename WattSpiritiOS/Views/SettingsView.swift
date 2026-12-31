//
//  SettingsView.swift
//  WattSpiritiOS
//

import SwiftUI

struct SettingsView: View {
    enum Rate { case peak, offPeak }

    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore

    @FocusState private var editedRate: Rate?
    @State private var confirmsSignOut = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    RateRow(title: "Peak (HP)", rate: .peak, value: $tariffStore.settings.peakRatePerKWh, editedRate: $editedRate)
                    RateRow(title: "Off-Peak (HC)", rate: .offPeak, value: $tariffStore.settings.offPeakRatePerKWh, editedRate: $editedRate)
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
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                // The decimal pad has no return key.
                if editedRate != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { editedRate = nil }
                    }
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

/// Saves when editing ends, and accepts a comma or a point whatever the region.
private struct RateRow: View {
    let title: LocalizedStringKey
    let rate: SettingsView.Rate
    @Binding var value: Double
    @FocusState.Binding var editedRate: SettingsView.Rate?

    @State private var text = ""

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                TextField(title, text: $text, prompt: Text(verbatim: "0"))
                    .keyboardType(.decimalPad)
                    .foregroundStyle(.primary)
                    .focused($editedRate, equals: rate)
                    .fixedSize()
                Text(verbatim: "€/kWh")
            }
        }
        .contentShape(.rect)
        .onTapGesture { editedRate = rate }
        .onAppear(perform: showValue)
        .onDisappear(perform: save)
        .onChange(of: editedRate) { old, new in
            if old == rate, new != rate { save() }
        }
    }

    private func save() {
        if let entered = Double(text.replacingOccurrences(of: ",", with: ".")), entered >= 0, entered != value {
            value = entered
        }
        showValue()
    }

    private func showValue() {
        text = value.formatted(.number.grouping(.never).precision(.fractionLength(2...4)))
    }
}

#Preview {
    SettingsView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
}
