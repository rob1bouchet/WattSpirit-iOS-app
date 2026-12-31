//
//  LoginView.swift
//  WattSpiritiOS
//

import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @EnvironmentObject private var consumptionStore: ConsumptionStore
    @EnvironmentObject private var tariffStore: TariffSettingsStore

    @State private var username = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isSigningIn = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Username", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Button {
                        Task { await signIn() }
                    } label: {
                        HStack {
                            Spacer()
                            if isSigningIn { ProgressView() }
                            else { Text("Continue") }
                            Spacer()
                        }
                    }
                    .disabled(username.isEmpty || password.isEmpty || isSigningIn)
                }

                Section {
                    Button("Explore sample data") {
                        session.enterSampleMode()
                        Task {
                            let end = Date.now
                            let start = Calendar.current.date(byAdding: .day, value: -89, to: Calendar.current.startOfDay(for: end)) ?? end
                            await consumptionStore.load(
                                interval: DateInterval(start: start, end: end),
                                session: session,
                                tariff: tariffStore.settings,
                                force: true
                            )
                        }
                    }
                } footer: {
                    Text("Sample data shows the interface with about 90 days of synthetic readings. No account is required.")
                }
            }
            .navigationTitle("WattSpirit")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func signIn() async {
        isSigningIn = true
        errorMessage = nil
        defer { isSigningIn = false }

        do {
            let token = try await NetworkingManager().login(username: username, password: password)
            session.setToken(token)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    LoginView()
        .environmentObject(SessionStore())
        .environmentObject(ConsumptionStore())
        .environmentObject(TariffSettingsStore())
}