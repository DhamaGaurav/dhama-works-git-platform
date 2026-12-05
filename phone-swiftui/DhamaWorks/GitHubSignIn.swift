import SwiftUI

// Sign in with GitHub (device flow). The user approves a short code on github.com; the token goes
// to the Keychain. Polling restarts when the app returns to the front, because iOS pauses background
// work while Safari is open.
struct GitHubSignIn: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var code: GitHubAPI.DeviceCode?
    @State private var status = ""
    @State private var error: String?
    @State private var busy = false
    @State private var poller: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sign in to GitHub")
                        .font(Type.text(28, .heavy))
                        .tracking(-0.8)
                        .foregroundStyle(Pal.ink)
                    Text("Read-only access to the repos you pick")
                        .font(Type.text(14))
                        .foregroundStyle(Pal.muted)
                }
                Spacer()
                IconCircle(systemName: "xmark", label: "Close") { dismiss() }
            }

            if let code {
                SectionLabel(text: "1 · Enter this code on GitHub")
                    .padding(.top, 24)
                VStack(alignment: .leading, spacing: 12) {
                    Text(code.user_code)
                        .font(Type.mono(28, .heavy))
                        .foregroundStyle(Pal.ink)
                        .textSelection(.enabled)
                    Button("Open github.com/login/device") {
                        if let url = URL(string: code.verification_uri) { openURL(url) }
                    }
                    .font(Type.text(14, .bold))
                    .foregroundStyle(Pal.accent)
                    Text(status)
                        .font(Type.text(13))
                        .foregroundStyle(Pal.muted)
                    Button("I've approved it: check now") { poll(code) }
                        .font(Type.text(14, .bold))
                        .foregroundStyle(Pal.accent)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: 16)
                .padding(.top, 8)
            }

            if let error {
                Text(error)
                    .font(Type.text(13))
                    .foregroundStyle(Pal.warn)
                    .padding(.top, 16)
            }

            Spacer()

            if code == nil {
                PillButton(title: busy ? "Starting…" : "Sign in with GitHub", enabled: !busy) {
                    start()
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 36)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Pal.ground.ignoresSafeArea())
        .presentationDragIndicator(.visible)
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
                app.saveToken(.github, token)
                dismiss()
            } catch is CancellationError {
                // Replaced by a newer check.
            } catch {
                self.error = messageOf(error)
            }
        }
    }
}
