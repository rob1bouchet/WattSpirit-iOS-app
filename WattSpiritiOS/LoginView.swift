//
//  LoginView.swift
//  WattSpiritiOS
//

import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore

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
                            else { Text("Sign In") }
                            Spacer()
                        }
                    }
                    .disabled(username.isEmpty || password.isEmpty || isSigningIn)
                }

                Section {
                    Button("Explore Sample Data") { session.enterSampleMode() }
                } footer: {
                    Text("See the app with a made-up home. No account needed.")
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
}