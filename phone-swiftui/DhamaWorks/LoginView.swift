import SwiftUI

// Sign in with GitHub. The user approves a short code on github.com; the token stays in the Keychain.
struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var onSignedIn: () -> Void

    @State private var code: GitHubAPI.DeviceCode?
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Connect your GitHub account to see the repos you can access.")
                    .font(.system(size: 14))
                    .foregroundStyle(Pal.muted)

                if let code {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Enter this code on GitHub")
                            .font(.system(size: 13))
                            .foregroundStyle(Pal.muted)
                        Text(code.user_code)
                            .font(.system(size: 28, weight: .heavy, design: .monospaced))
                            .foregroundStyle(Pal.ink)
                            .textSelection(.enabled)
                        Button("Open github.com/login/device") {
                            if let url = URL(string: code.verification_uri) { openURL(url) }
                        }
                        .font(.system(size: 14, weight: .bold))
                        Text("Waiting for you to approve…")
                            .font(.system(size: 14))
                            .foregroundStyle(Pal.muted)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Pal.card, in: RoundedRectangle(cornerRadius: 18))
                }

                if let error {
                    Text(error)
                        .font(.system(size: 14))
                        .foregroundStyle(Pal.warn)
                }

                if code == nil {
                    Button {
                        Task { await start() }
                    } label: {
                        Text(busy ? "Starting…" : "Sign in with GitHub")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Pal.accentInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Pal.accent, in: Capsule())
                    }
                    .disabled(busy)
                }
                Spacer()
            }
            .padding(24)
            .background(Pal.ground.ignoresSafeArea())
            .navigationTitle("Sign in")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func start() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            let dc = try await GitHubAPI.requestDeviceCode()
            code = dc
            if let url = URL(string: dc.verification_uri) { openURL(url) }
            let token = try await GitHubAPI.pollForToken(dc)
            RepoStore.setGithubToken(token)
            onSignedIn()
            dismiss()
        } catch {
            self.error = messageOf(error)
        }
    }
}
