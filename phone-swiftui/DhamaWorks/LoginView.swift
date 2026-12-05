import SwiftUI

// Sign in with GitHub, as in the Expo login screen. The user approves a short code on github.com;
// the token stays in the Keychain. Polling restarts whenever the app comes back to the front,
// because iOS pauses background tasks while Safari is open.
struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    var onSignedIn: () -> Void

    @State private var code: GitHubAPI.DeviceCode?
    @State private var status = ""
    @State private var error: String?
    @State private var busy = false
    @State private var poller: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                BackCircle { dismiss() }
                Spacer()
            }
            .padding(.top, 8)

            Text("Sign in")
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(Pal.ink)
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
                    .foregroundStyle(Pal.accent)
                    Text(status)
                        .font(.system(size: 14))
                        .foregroundStyle(Pal.muted)
                    Button("I've approved it: check now") { poll(code) }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Pal.accent)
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
                    start()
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Pal.ground.ignoresSafeArea())
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, let code { poll(code) }
        }
        .onDisappear { poller?.cancel() }
    }

    private func start() {
        Task {
            busy = true
            error = nil
            defer { busy = false }
            do {
                let dc = try await GitHubAPI.requestDeviceCode()
                code = dc
                status = "Waiting for you to approve on GitHub…"
                if let url = URL(string: dc.verification_uri) { openURL(url) }
                poll(dc)
            } catch {
                self.error = messageOf(error)
            }
        }
    }

    private func poll(_ dc: GitHubAPI.DeviceCode) {
        poller?.cancel()
        poller = Task {
            do {
                let token = try await GitHubAPI.pollForToken(dc) { text in status = text }
                RepoStore.setGithubToken(token)
                onSignedIn()
                dismiss()
            } catch is CancellationError {
                // Replaced by a newer check.
            } catch {
                self.error = messageOf(error)
            }
        }
    }
}
