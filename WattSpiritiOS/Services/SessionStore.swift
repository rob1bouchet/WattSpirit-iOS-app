//
//  SessionStore.swift
//  WattSpiritiOS
//

import Foundation

@MainActor
final class SessionStore: ObservableObject {
    @Published private(set) var isAuthenticated: Bool

    private let tokenKey = "token"

    init() {
        isAuthenticated = UserDefaults.standard.string(forKey: tokenKey) != nil
    }

    var token: String? {
        UserDefaults.standard.string(forKey: tokenKey)
    }

    func setToken(_ token: String) {
        UserDefaults.standard.set(token, forKey: tokenKey)
        isAuthenticated = true
    }

    func signOut() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        isAuthenticated = false
    }
}