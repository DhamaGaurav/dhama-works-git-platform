import SwiftUI

// What the app knows: which providers are connected, which repos the user tracks, and the real
// data for them (summaries and timelines from GitHub). Tokens live in the Keychain, never here.
@MainActor
final class AppState: ObservableObject {
    @Published private(set) var githubConnected: Bool
    @Published private(set) var azureConnected: Bool
    @Published private(set) var tracked: [Repo] = []
    @Published private(set) var remote: [RemoteRepo] = []
    @Published private(set) var remoteLoading = false
    @Published private(set) var remoteError: String?
    @Published private(set) var timelines: [String: RepoTimeline] = [:]
    @Published private(set) var timelineErrors: [String: String] = [:]
    @Published private(set) var loadingMore: Set<String> = []
    @Published private(set) var moreErrors: [String: String] = [:]
    private var histories: [String: GitHubAPI.RepoHistory] = [:]

    private static let trackedKey = "dw_tracked_repos"
    private var trackedList: [TrackedRepo]

    init() {
        githubConnected = Keychain.read(AppState.key(.github)) != nil
        azureConnected = Keychain.read(AppState.key(.azure)) != nil
        trackedList = AppState.loadTracked()
        tracked = trackedList.map { AppState.placeholder($0) }
    }

    static func key(_ provider: Provider) -> String {
        provider == .github ? "github_pat" : "azure_pat"
    }

    func connected(_ provider: Provider) -> Bool {
        provider == .github ? githubConnected : azureConnected
    }

    private var githubToken: String? { Keychain.read(AppState.key(.github)) }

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

    func isTracked(_ id: String, _ provider: Provider) -> Bool {
        trackedList.contains { "\($0.owner)/\($0.name)" == id }
    }

    func repo(id: String) -> Repo? {
        tracked.first { $0.id == id }
    }

    // The timeline for a tracked repo, by its repo id (owner-name, lowercased).
    func timeline(forRepo id: String) -> RepoTimeline? {
        guard let r = repo(id: id) else { return nil }
        return timelines["\(r.owner)/\(r.name)"]
    }

    func timelineError(forRepo id: String) -> String? {
        guard let r = repo(id: id) else { return nil }
        return timelineErrors["\(r.owner)/\(r.name)"]
    }

    func isLoadingMore(forRepo id: String) -> Bool {
        guard let r = repo(id: id) else { return false }
        return loadingMore.contains("\(r.owner)/\(r.name)")
    }

    func moreError(forRepo id: String) -> String? {
        guard let r = repo(id: id) else { return nil }
        return moreErrors["\(r.owner)/\(r.name)"]
    }

    // Adds the next standard page of commits to a repo's timeline (the "Fetch more" button).
    func loadMore(forRepo id: String) async {
        guard let r = repo(id: id), let token = githubToken else { return }
        let key = "\(r.owner)/\(r.name)"
        guard let history = histories[key], history.hasMore, !loadingMore.contains(key) else { return }
        loadingMore.insert(key)
        moreErrors[key] = nil
        defer { loadingMore.remove(key) }
        do {
            var next = try await GitHubAPI.nextHistory(history, token: token)
            let tl = await GitHubAPI.timeline(&next, token: token)
            histories[key] = next
            timelines[key] = tl
        } catch {
            moreErrors[key] = messageOf(error)
        }
    }

    // MARK: Repos the user can pick

    // Loads the list of repos from GitHub. Called when the Add sheet opens.
    func loadRemote() async {
        guard let token = githubToken else {
            remoteError = "Connect GitHub first, from Settings."
            return
        }
        remoteLoading = true
        remoteError = nil
        defer { remoteLoading = false }
        do {
            remote = try await GitHubAPI.userRepos(token: token)
        } catch {
            remoteError = messageOf(error)
        }
    }

    // Adds the picked repos to the tracked list, saves it, and loads their data.
    func track(_ picks: [RemoteRepo]) {
        for pick in picks where !isTracked(pick.id, .github) {
            trackedList.append(TrackedRepo(owner: pick.owner, name: pick.name))
            tracked.append(AppState.placeholder(TrackedRepo(owner: pick.owner, name: pick.name)))
        }
        AppState.saveTracked(trackedList)
        Task { await refreshAll() }
    }

    // MARK: Tracked repos' data

    func refreshAll() async {
        for t in trackedList {
            await load(t)
        }
    }

    // Loads a repo's timeline the first time a screen needs it.
    func loadTimelineIfNeeded(forRepo id: String) async {
        guard let r = repo(id: id) else { return }
        let key = "\(r.owner)/\(r.name)"
        if timelines[key] != nil { return }
        guard let t = trackedList.first(where: { "\($0.owner)/\($0.name)" == key }) else { return }
        await load(t)
    }

    private func load(_ t: TrackedRepo) async {
        guard let token = githubToken else { return }
        let id = "\(t.owner)/\(t.name)"
        do {
            let s = try await GitHubAPI.summary(owner: t.owner, repo: t.name, token: token)
            var history = try await GitHubAPI.firstHistory(owner: t.owner, repo: t.name, defaultBranch: s.defaultBranch, token: token)
            let tl = await GitHubAPI.timeline(&history, token: token)
            histories[id] = history
            timelines[id] = tl
            timelineErrors[id] = nil
            let repo = Repo(
                id: id.lowercased().replacingOccurrences(of: "/", with: "-"),
                provider: .github,
                owner: t.owner,
                name: t.name,
                isPublic: s.isPublic,
                defaultBranch: s.defaultBranch,
                openPRs: s.openPrs,
                branches: s.branches,
                needReview: s.needsReview,
                readyToMerge: s.readyToMerge,
                pushed: s.pushed,
                sparkline: tl.sparkline,
                preview: Array(tl.commits.prefix(7))
            )
            if let i = tracked.firstIndex(where: { $0.id == repo.id }) {
                tracked[i] = repo
            }
        } catch {
            timelineErrors[id] = messageOf(error)
        }
    }

    // A tracked repo before its data arrives: no counts yet, and no sample numbers.
    private static func placeholder(_ t: TrackedRepo) -> Repo {
        Repo(
            id: "\(t.owner)/\(t.name)".lowercased().replacingOccurrences(of: "/", with: "-"),
            provider: .github,
            owner: t.owner,
            name: t.name,
            isPublic: true,
            defaultBranch: "",
            openPRs: 0,
            branches: 0,
            needReview: 0,
            readyToMerge: 0,
            pushed: "loading…",
            sparkline: [],
            preview: []
        )
    }

    // MARK: Saved list

    private static func loadTracked() -> [TrackedRepo] {
        guard let json = Keychain.read(trackedKey), let data = json.data(using: .utf8),
              let list = try? JSONDecoder().decode([TrackedRepo].self, from: data) else { return [] }
        return list
    }

    private static func saveTracked(_ list: [TrackedRepo]) {
        let data = (try? JSONEncoder().encode(list)) ?? Data()
        Keychain.write(trackedKey, String(decoding: data, as: UTF8.self))
    }
}
