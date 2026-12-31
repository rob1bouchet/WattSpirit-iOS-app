//
//  SessionStore.swift
//  WattSpiritiOS
//

import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var isAuthenticated: Bool
    @Published private(set) var usesSampleData = false

    private let tokenKey = "token"
    private let sampleModeKey = "uses_sample_data"

    init() {
        let sample = UserDefaults.standard.bool(forKey: sampleModeKey)
        usesSampleData = sample
        isAuthenticated = sample || UserDefaults.standard.string(forKey: tokenKey) != nil
    }

    var token: String? {
        guard !usesSampleData else { return nil }
        return UserDefaults.standard.string(forKey: tokenKey)
    }

    func setToken(_ token: String) {
        UserDefaults.standard.set(false, forKey: sampleModeKey)
        UserDefaults.standard.set(token, forKey: tokenKey)
        usesSampleData = false
        isAuthenticated = true
    }

    func enterSampleMode() {
        UserDefaults.standard.set(true, forKey: sampleModeKey)
        UserDefaults.standard.removeObject(forKey: tokenKey)
        usesSampleData = true
        isAuthenticated = true
    }

    func signOut() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.set(false, forKey: sampleModeKey)
        usesSampleData = false
        isAuthenticated = false
    }
}