import SwiftUI

// What the app knows right now: which providers are connected, which repos are tracked, and the
// appearance override. Tokens live in the Keychain, never here.
@MainActor
final class AppState: ObservableObject {
    @Published private(set) var githubConnected: Bool
    @Published private(set) var azureConnected: Bool
    @Published private(set) var tracked: [Repo] = []

    init() {
        githubConnected = Keychain.read(AppState.key(.github)) != nil
        azureConnected = Keychain.read(AppState.key(.azure)) != nil
    }

    static func key(_ provider: Provider) -> String {
        provider == .github ? "github_pat" : "azure_pat"
    }

    func connected(_ provider: Provider) -> Bool {
        provider == .github ? githubConnected : azureConnected
    }

    // Stores a token in the Keychain and marks the provider connected.
    func saveToken(_ provider: Provider, _ token: String) {
        Keychain.write(AppState.key(provider), token.trimmingCharacters(in: .whitespacesAndNewlines))
        if provider == .github { githubConnected = true } else { azureConnected = true }
    }

    // Removes the token. Tracked repos stay listed, as on the Settings screen.
    func removeToken(_ provider: Provider) {
        Keychain.write(AppState.key(provider), nil)
        if provider == .github { githubConnected = false } else { azureConnected = false }
    }

    func isTracked(_ name: String, _ provider: Provider) -> Bool {
        tracked.contains { $0.fullName == name && $0.provider == provider }
    }

    // Tracks the picked repos. Sample data stands in for the provider until it is wired in.
    func track(_ picks: [(name: String, isPublic: Bool)], provider: Provider) {
        let template = SampleData.repos().first { $0.provider == provider } ?? SampleData.repos()[0]
        for pick in picks where !isTracked(pick.name, provider) {
            let parts = pick.name.split(separator: "/").map(String.init)
            let repo = Repo(
                id: "\(provider.rawValue)-\(pick.name)".lowercased().replacingOccurrences(of: " ", with: "-"),
                provider: provider,
                owner: parts.first ?? "",
                name: parts.last ?? pick.name,
                isPublic: pick.isPublic,
                defaultBranch: template.defaultBranch,
                openPRs: template.openPRs,
                branches: template.branches,
                needReview: template.needReview,
                readyToMerge: template.readyToMerge,
                pushed: template.pushed,
                sparkline: template.sparkline,
                preview: template.preview
            )
            tracked.append(repo)
        }
    }

    func repo(id: String) -> Repo? {
        tracked.first { $0.id == id }
    }
}
