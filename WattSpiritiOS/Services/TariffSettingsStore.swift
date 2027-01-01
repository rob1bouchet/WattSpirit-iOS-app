//
//  TariffSettingsStore.swift
//  WattSpiritiOS
//

import Foundation

@MainActor
final class TariffSettingsStore: ObservableObject {
    @Published var settings: TariffSettings {
        didSet { persist() }
    }

    private let storageKey = "tariff_settings_v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(TariffSettings.self, from: data) {
            settings = decoded
        } else {
            settings = .default
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}