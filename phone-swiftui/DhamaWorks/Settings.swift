import SwiftUI

// Settings: accounts, tracked repos, appearance. Pushed from Repos home.
struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "system"
    @State private var showAdd = false
    @State private var sheetFor: Provider?
    @State private var signInGitHub = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Settings")
                    .font(Type.text(30, .heavy))
                    .tracking(-0.9)
                    .foregroundStyle(Pal.ink)
                    .padding(.top, 62)

                SectionLabel(text: "Accounts")
                VStack(spacing: 0) {
                    ForEach(Provider.allCases) { provider in
                        accountRow(provider)
                        if provider != Provider.allCases.last {
                            Divider().background(Pal.line)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .card(radius: 16)

                if app.githubConnected {
                    Button {
                        app.removeToken(.github)
                    } label: {
                        Text("Remove GitHub token")
                            .font(Type.text(15, .bold))
                            .foregroundStyle(Pal.crit)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .card(radius: 16)
                    }
                }

                SectionLabel(text: "Repos")
                Button {
                    showAdd = true
                } label: {
                    HStack {
                        Text("Tracked repos")
                            .font(Type.text(15, .bold))
                            .foregroundStyle(Pal.ink)
                        Spacer()
                        Text("\(app.tracked.count)")
                            .font(Type.mono(14, .bold))
                            .foregroundStyle(Pal.muted)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Pal.faint)
                    }
                    .padding(16)
                    .card(radius: 16)
                }

                SectionLabel(text: "Appearance")
                Segmented(
                    options: [("system", "System"), ("light", "Light"), ("dark", "Dark")],
                    selection: $appearance
                )
                .padding(6)
                .card(radius: 16)
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 130)
        }
        .background(Pal.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            FooterCapsule {
                Spacer()
                PillButton(title: "Done") { dismiss() }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) {
            AddRepoSheet()
        }
        .sheet(item: $sheetFor) { provider in
            TokenSheet(provider: provider)
        }
        .sheet(isPresented: $signInGitHub) {
            GitHubSignIn()
        }
    }

    private func accountRow(_ provider: Provider) -> some View {
        let connected = app.connected(provider)
        return HStack(spacing: 14) {
            Text(provider.chip)
                .font(Type.mono(13, .bold))
                .foregroundStyle(Pal.ink)
                .frame(width: 40, height: 40)
                .background(Pal.seg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(provider.rawValue)
                    .font(Type.text(15, .heavy))
                    .foregroundStyle(Pal.ink)
                Text(connected ? "Connected · read-only" : "Not connected")
                    .font(Type.text(12))
                    .foregroundStyle(connected ? Pal.good : Pal.muted)
            }
            Spacer()
            if !connected {
                VStack(alignment: .trailing, spacing: 6) {
                    PillButton(title: provider == .github ? "Sign in" : "Connect") {
                        if provider == .github { signInGitHub = true } else { sheetFor = provider }
                    }
                    if provider == .github {
                        Button("Use a token") { sheetFor = provider }
                            .font(Type.text(12, .bold))
                            .foregroundStyle(Pal.muted)
                    }
                }
            }
        }
        .padding(.vertical, 14)
    }
}
