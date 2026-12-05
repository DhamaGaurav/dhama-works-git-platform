import SwiftUI

// Sign in with GitHub (device flow). The user approves a short code on github.com; the token goes
// to the Keychain. Polling restarts when the app returns to the front, because iOS pauses background
// work while Safari is open. Everything is centred in the sheet.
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
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Text("Sign in to GitHub")
                    .font(Type.text(28, .heavy))
                    .tracking(-0.8)
                    .foregroundStyle(Pal.ink)
                Text("Read-only access to the repos you pick")
                    .font(Type.text(14))
                    .foregroundStyle(Pal.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 16)

            Spacer(minLength: 24)

            if let code {
                VStack(spacing: 14) {
                    SectionLabel(text: "Enter this code on GitHub")
                    Text(code.user_code)
                        .font(Type.mono(30, .heavy))
                        .foregroundStyle(Pal.ink)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(Pal.seg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button("Open github.com/login/device") {
                        if let url = URL(string: code.verification_uri) { openURL(url) }
                    }
                    .font(Type.text(14, .bold))
                    .foregroundStyle(Pal.accent)
                    Text(status)
                        .font(Type.text(13))
                        .foregroundStyle(Pal.muted)
                        .multilineTextAlignment(.center)
                    Button("I've approved it: check now") { poll(code) }
                        .font(Type.text(14, .bold))
                        .foregroundStyle(Pal.accent)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .card(radius: 18)
            }

            if let error {
                Text(error)
                    .font(Type.text(13))
                    .foregroundStyle(Pal.warn)
                    .multilineTextAlignment(.center)
                    .padding(.top, 16)
            }

            Spacer(minLength: 24)

            if code == nil {
                PillButton(title: busy ? "Starting…" : "Sign in with GitHub", enabled: !busy) {
                    start()
                }
                .padding(.bottom, 36)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        error = nil
        status = "Checking GitHub…"
        poller = Task {
            do {
                let token = try await GitHubAPI.pollForToken(dc) { text in status = text }
                NSLog("[signin] token received")
                app.saveToken(.github, token)
                dismiss()
            } catch is CancellationError {
                // Replaced by a newer check.
            } catch {
                NSLog("[signin] failed: \(error)")
                self.error = messageOf(error)
                status = ""
            }
        }
    }
}
