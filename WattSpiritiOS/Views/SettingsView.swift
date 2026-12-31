//
//  SettingsView.swift
//  WattSpiritiOS
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore

  @State private var peakRateText = ""
    @State private var offPeakRateText = ""
    @State private var offPeakStart = Date()
    @State private var offPeakEnd = Date()
    @State private var showSignOutConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("HP — €/kWh", text: $peakRateText)
                        .keyboardType(.decimalPad)
                        .textInputAutocapitalization(.never)
                    TextField("HC — €/kWh", text: $offPeakRateText)
                        .keyboardType(.decimalPad)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Tariff rates")
                } footer: {
                    Text("Enter the unit prices from your energy contract. The app estimates costs by assigning each minute sample to HP or HC using the window below.")
                }

                Section {
                    DatePicker("HC starts", selection: $offPeakStart, displayedComponents: .hourAndMinute)
                    DatePicker("HC ends", selection: $offPeakEnd, displayedComponents: .hourAndMinute)
                } header: {
                    Text("Heures creuses window")
                } footer: {
                    Text("Typical French contracts use overnight HC (for example 22:00–06:00). Intervals that cross midnight are supported.")
                }

                Section {
                    Button("Save tariff") {
                        saveTariff()
                    }
                    .disabled(!canSave)

                    LabeledContent("Preview (100 kWh HP)") {
                        Text(EnergyFormatters.currency(previewPeakCost, code: tariffStore.settings.currencyCode))
                            .foregroundStyle(.secondary)
                    }
                    LabeledContent("Preview (100 kWh HC)") {
                        Text(EnergyFormatters.currency(previewOffPeakCost, code: tariffStore.settings.currencyCode))
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Account") {
                    Button("Sign Out", role: .destructive) {
                        showSignOutConfirm = true
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear(perform: loadFieldsFromStore)
            .alert("Sign out?", isPresented: $showSignOutConfirm) {
                Button("Sign Out", role: .destructive) { session.signOut() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You will need to sign in again to load consumption data.")
            }
        }
    }

    private var canSave: Bool {
        Double(peakRateText.replacingOccurrences(of: ",", with: ".")) != nil
            && Double(offPeakRateText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    private var previewPeakCost: Double {
        (Double(peakRateText.replacingOccurrences(of: ",", with: ".")) ?? 0) * 100
    }

    private var previewOffPeakCost: Double {
        (Double(offPeakRateText.replacingOccurrences(of: ",", with: ".")) ?? 0) * 100
    }

    private func loadFieldsFromStore() {
        let settings = tariffStore.settings
        peakRateText = String(format: "%.4f", settings.peakRatePerKWh)
        offPeakRateText = String(format: "%.4f", settings.offPeakRatePerKWh)
        offPeakStart = dateFromMinutes(settings.offPeakStartMinutes)
        offPeakEnd = dateFromMinutes(settings.offPeakEndMinutes)
    }

    private func saveTariff() {
        guard let peak = Double(peakRateText.replacingOccurrences(of: ",", with: ".")),
              let offPeak = Double(offPeakRateText.replacingOccurrences(of: ",", with: ".")) else { return }

        tariffStore.settings = TariffSettings(
            peakRatePerKWh: peak,
            offPeakRatePerKWh: offPeak,
            offPeakStartMinutes: minutesFromDate(offPeakStart),
            offPeakEndMinutes: minutesFromDate(offPeakEnd),
            currencyCode: tariffStore.settings.currencyCode
        )
    }

    private func minutesFromDate(_ date: Date) -> Int {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    private func dateFromMinutes(_ minutes: Int) -> Date {
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        return Calendar.current.date(from: components) ?? .now
    }
}

#Preview {
    SettingsView()
        .environmentObject(SessionStore())
        .environmentObject(TariffSettingsStore())
}