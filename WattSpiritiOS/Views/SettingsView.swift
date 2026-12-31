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
                Section("Rates") {
                    TextField("HP (€/kWh)", text: $peakRateText)
                        .keyboardType(.decimalPad)
                    TextField("HC (€/kWh)", text: $offPeakRateText)
                        .keyboardType(.decimalPad)
                }

                Section("Off-peak hours") {
                    DatePicker("From", selection: $offPeakStart, displayedComponents: .hourAndMinute)
                    DatePicker("To", selection: $offPeakEnd, displayedComponents: .hourAndMinute)
                }

                Section {
                    Button("Save") { saveTariff() }
                        .disabled(!canSave)
                }

                Section {
                    Button("Sign Out", role: .destructive) {
                        showSignOutConfirm = true
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear(perform: loadFieldsFromStore)
            .onDisappear(perform: saveTariffIfValid)
            .alert("Sign out?", isPresented: $showSignOutConfirm) {
                Button("Sign Out", role: .destructive) { session.signOut() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private var canSave: Bool {
        Double(peakRateText.replacingOccurrences(of: ",", with: ".")) != nil
            && Double(offPeakRateText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    private func loadFieldsFromStore() {
        let settings = tariffStore.settings
        peakRateText = String(format: "%.4f", settings.peakRatePerKWh)
        offPeakRateText = String(format: "%.4f", settings.offPeakRatePerKWh)
        offPeakStart = dateFromMinutes(settings.offPeakStartMinutes)
        offPeakEnd = dateFromMinutes(settings.offPeakEndMinutes)
    }

    private func saveTariffIfValid() {
        if canSave { saveTariff() }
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