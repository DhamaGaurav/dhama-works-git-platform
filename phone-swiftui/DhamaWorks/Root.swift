import SwiftUI
import UIKit

// First run goes Briefing → Connect → Continue. After that the app opens on Repos.
struct RootView: View {
    @EnvironmentObject private var app: AppState
    @AppStorage("onboarded") private var onboarded = false

    // Each side gets its own stack, so finishing first-run replaces the whole flow (including the
    // Connect screen that was pushed on top of Briefing).
    var body: some View {
        if onboarded {
            NavigationStack { ReposHomeView() }
        } else {
            NavigationStack { BriefingView(onContinue: { onboarded = true }) }
        }
    }
}

// The spider mark, drawn from the canvas: ink body, accent chevrons, ground-coloured eyes.
struct SpiderMark: View {
    var size: CGFloat = 34

    var body: some View {
        Canvas { ctx, canvasSize in
            let s = canvasSize.width / 34
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            let ink = Pal.ink
            let accent = Pal.accent
            let ground = Pal.ground

            // Eight legs, four on each side.
            for (x1, y1, x2, y2) in [(12.0, 17.0, 3.0, 12.0), (12.0, 19.0, 3.0, 19.0), (12.0, 21.0, 4.0, 27.0), (12.0, 23.0, 8.0, 31.0),
                                     (22.0, 17.0, 31.0, 12.0), (22.0, 19.0, 31.0, 19.0), (22.0, 21.0, 30.0, 27.0), (22.0, 23.0, 26.0, 31.0)] {
                var leg = Path()
                leg.move(to: pt(CGFloat(x1), CGFloat(y1)))
                leg.addLine(to: pt(CGFloat(x2), CGFloat(y2)))
                ctx.stroke(leg, with: .color(ink), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round))
            }
            // Body.
            let body = Path(ellipseIn: CGRect(x: 11 * s, y: 13 * s, width: 12 * s, height: 14 * s))
            ctx.fill(body, with: .color(ink))
            // Accent chevrons (the hourglass mark).
            for dy in [0.0, 3.5] as [CGFloat] {
                var chevron = Path()
                chevron.move(to: pt(14, 16 + dy))
                chevron.addLine(to: pt(17, 19 + dy))
                chevron.addLine(to: pt(20, 16 + dy))
                ctx.stroke(chevron, with: .color(accent), style: StrokeStyle(lineWidth: 1.6 * s, lineCap: .round, lineJoin: .round))
            }
            // Eyes, ground-coloured so they show in dark mode.
            for x in [15.0, 19.0] {
                let eye = Path(ellipseIn: CGRect(x: (CGFloat(x) - 1) * s, y: 11.5 * s, width: 2 * s, height: 2.4 * s))
                ctx.fill(eye, with: .color(ground))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct BriefingView: View {
    let onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            SpiderMark(size: 96)
            Text("Your branches, on the go.")
                .font(Type.text(30, .heavy))
                .tracking(-0.9)
                .foregroundStyle(Pal.ink)
            Text("See each repo's branches and commits as a lane graph. Read-only, and your tokens stay on this phone.")
                .font(Type.text(14))
                .foregroundStyle(Pal.muted)
            Spacer()
            NavigationLink {
                ConnectView(onContinue: onContinue)
            } label: {
                Text("Get started")
                    .font(Type.text(16, .bold))
                    .foregroundStyle(Pal.accentInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Pal.accent, in: Capsule())
            }
            .padding(.bottom, 36)
        }
        .padding(.horizontal, Metrics.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Pal.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct ConnectView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    let onContinue: () -> Void
    @State private var sheetFor: Provider?
    @State private var signInGitHub = false

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            SpiderMark(size: 44)
                .padding(.top, 86)

            Text("Connect your git")
                .font(Type.text(28, .heavy))
                .tracking(-0.8)
                .foregroundStyle(Pal.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            Text("Sign in once, then pick the repos you want to track")
                .font(Type.text(14))
                .foregroundStyle(Pal.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            VStack(spacing: 12) {
                ForEach(Provider.allCases) { provider in
                    providerCard(provider)
                }
            }
            .padding(.top, 22)

            Text("Connect one or both. You can add the other later.")
                .font(Type.text(13))
                .foregroundStyle(Pal.muted)
                .padding(.top, 16)
            Text("Tokens stay on this device.")
                .font(Type.text(13))
                .foregroundStyle(Pal.faint)
                .padding(.top, 4)

            Spacer()
        }
        .padding(.horizontal, Metrics.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Pal.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            FooterCapsule {
                Text(app.githubConnected || app.azureConnected ? "" : "Connect one to continue")
                    .font(Type.text(13))
                    .foregroundStyle(Pal.muted)
                Spacer()
                PillButton(title: "Continue", enabled: app.githubConnected || app.azureConnected) {
                    onContinue()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $sheetFor) { provider in
            TokenSheet(provider: provider)
        }
        .sheet(isPresented: $signInGitHub) {
            GitHubSignIn()
        }
    }

    private func providerCard(_ provider: Provider) -> some View {
        let connected = app.connected(provider)
        return HStack(spacing: 14) {
            Text(provider.chip)
                .font(Type.mono(14, .bold))
                .foregroundStyle(Pal.ink)
                .frame(width: 44, height: 44)
                .background(Pal.seg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(provider.rawValue)
                    .font(Type.text(15, .heavy))
                    .foregroundStyle(Pal.ink)
                Text(connected ? "Connected" : "Read-only, repos you pick")
                    .font(Type.text(12))
                    .foregroundStyle(connected ? Pal.good : Pal.muted)
                if provider == .github && !connected {
                    Button("Use a token") { sheetFor = provider }
                        .font(Type.text(12, .bold))
                        .foregroundStyle(Pal.accent)
                }
            }
            Spacer()
            if !connected {
                PillButton(title: provider == .github ? "Sign in" : "Connect") {
                    if provider == .github { signInGitHub = true } else { sheetFor = provider }
                }
            }
        }
        .padding(16)
        .card()
    }
}

// Sheet for pasting a read-only token. Stored in the Keychain only.
struct TokenSheet: View {
    let provider: Provider
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var token = ""

    private var valid: Bool {
        provider == .github ? TokenFormat.looksRight(token) : token.trimmingCharacters(in: .whitespacesAndNewlines).count >= 20
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Connect \(provider.rawValue)")
                        .font(Type.text(28, .heavy))
                        .tracking(-0.8)
                        .foregroundStyle(Pal.ink)
                    Text("Paste a read-only token")
                        .font(Type.text(14))
                        .foregroundStyle(Pal.muted)
                }
                Spacer()
                IconCircle(systemName: "xmark", label: "Close") { dismiss() }
            }

            SectionLabel(text: "1 · Create the token")
                .padding(.top, 22)
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(provider == .github ? "Open GitHub token page" : "Open Azure DevOps token page")
                        .font(Type.text(15, .bold))
                        .foregroundStyle(Pal.ink)
                    Text(provider == .github ? "Fine-grained, Contents: Read-only" : "Scope: Code (Read)")
                        .font(Type.text(12))
                        .foregroundStyle(Pal.muted)
                }
                Spacer()
                SwiftUI.Link("Open", destination: tokenPage)
                    .font(Type.text(14, .bold))
                    .foregroundStyle(Pal.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Pal.seg, in: Capsule())
            }
            .padding(16)
            .card(radius: 16)
            .padding(.top, 8)

            SectionLabel(text: "2 · Paste it")
                .padding(.top, 20)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    SecureField(provider == .github ? "github_pat_…" : "Personal access token", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(Type.mono(15))
                        .foregroundStyle(Pal.ink)
                    Button("Paste") {
                        token = UIPasteboard.general.string ?? token
                    }
                    .font(Type.text(13, .bold))
                    .foregroundStyle(Pal.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Pal.seg, in: Capsule())
                }
                .padding(14)
                .background(Pal.seg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                if !token.isEmpty {
                    Text(valid ? "Looks right · ends in \(TokenFormat.lastFour(token))" : "Doesn't look like a token yet")
                        .font(Type.text(12, .semibold))
                        .foregroundStyle(valid ? Pal.good : Pal.muted)
                }
            }
            .padding(.top, 8)

            SectionLabel(text: "This token can")
                .padding(.top, 20)
            VStack(spacing: 0) {
                capability("Read code and commits", yes: true)
                Divider().background(Pal.line)
                capability("Write anything", yes: false)
                Divider().background(Pal.line)
                capability("Send it anywhere but \(provider.rawValue)", yes: false)
            }
            .padding(.horizontal, 16)
            .card(radius: 16)
            .padding(.top, 8)

            Spacer()

            FooterCapsule {
                Button("Cancel") { dismiss() }
                    .font(Type.text(15, .bold))
                    .foregroundStyle(Pal.muted)
                Spacer()
                PillButton(title: "Save token", enabled: valid) {
                    app.saveToken(provider, token)
                    dismiss()
                }
            }
            .padding(.horizontal, 0)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Pal.ground.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }

    private var tokenPage: URL {
        provider == .github
            ? URL(string: "https://github.com/settings/personal-access-tokens/new")!
            : URL(string: "https://dev.azure.com")!
    }

    private func capability(_ text: String, yes: Bool) -> some View {
        HStack {
            Text(text)
                .font(Type.text(14))
                .foregroundStyle(Pal.ink)
            Spacer()
            Text(yes ? "Yes" : "No")
                .font(Type.text(13, .bold))
                .foregroundStyle(yes ? Pal.good : Pal.muted)
        }
        .padding(.vertical, 13)
    }
}
