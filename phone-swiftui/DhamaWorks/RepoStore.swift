import Foundation

// The app's backend, run on the phone. Screens call these; they call GitHub and
// Azure DevOps directly with the saved tokens. No server is involved.
enum RepoStore {
    private static let listKey = "dw_tracked_repos"
    private static let githubKey = "github_token"
    private static let azureKey = "azure_tokens"

    // MARK: Saved data

    static func tracked() -> [Tracked] {
        guard let raw = Keychain.read(listKey), let data = raw.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([Tracked].self, from: data)) ?? []
    }

    static func save(_ list: [Tracked]) {
        let data = try? JSONEncoder().encode(list)
        Keychain.write(listKey, data.flatMap { String(data: $0, encoding: .utf8) })
    }

    static var githubToken: String? { Keychain.read(githubKey) }

    static func setGithubToken(_ token: String?) { Keychain.write(githubKey, token) }

    // Azure tokens, one per organisation address.
    private static func azureTokens() -> [String: String] {
        guard let raw = Keychain.read(azureKey), let data = raw.data(using: .utf8) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }

    static func azureToken(_ baseUrl: String) -> String? { azureTokens()[baseUrl] }

    static func saveAzureToken(_ baseUrl: String, _ token: String) {
        var all = azureTokens()
        all[baseUrl] = token
        let data = try? JSONEncoder().encode(all)
        Keychain.write(azureKey, data.flatMap { String(data: $0, encoding: .utf8) })
    }

    private static func requireAzureToken(_ baseUrl: String) throws -> String {
        guard let token = azureToken(baseUrl) else {
            throw BackendError("No Azure DevOps token is saved for this organisation. Remove the repo and add it again with a token.")
        }
        return token
    }

    private static func azureRef(_ t: Tracked) -> AzureRef {
        AzureRef(baseUrl: t.baseUrl ?? "", project: t.project ?? "", repo: t.repo)
    }

    // MARK: Home screen

    static func cards() async -> [RepoCardState] {
        let list = tracked()
        var results: [(Int, RepoCardState)] = []
        await withTaskGroup(of: (Int, RepoCardState).self) { group in
            for (i, t) in list.enumerated() {
                group.addTask { (i, await card(for: t)) }
            }
            for await item in group { results.append(item) }
        }
        return results.sorted { $0.0 < $1.0 }.map { $0.1 }
    }

    private static func card(for t: Tracked) async -> RepoCardState {
        do {
            let s = try await summary(for: t)
            return RepoCardState(id: t.id, name: t.displayName, summary: s, error: nil)
        } catch {
            return RepoCardState(id: t.id, name: t.displayName, summary: nil, error: messageOf(error))
        }
    }

    private static func summary(for t: Tracked) async throws -> RepoSummary {
        if t.isAzure {
            return try await AzureAPI.summary(azureRef(t), token: try requireAzureToken(t.baseUrl ?? ""))
        }
        return try await GitHubAPI.summary(owner: t.owner, repo: t.repo, token: githubToken)
    }

    // MARK: Add and remove

    static func addGitHub(_ input: String) async throws {
        guard let (owner, repo) = parseGitHubInput(input) else {
            throw BackendError("Enter the repo as owner/repo, or paste its github.com link.")
        }
        let id = "gh-\(owner)-\(repo)".lowercased()
        var list = tracked()
        if list.contains(where: { $0.id == id }) { throw BackendError("That repo is already tracked.") }
        // Checks that the repo can be read before it is saved.
        let s = try await GitHubAPI.summary(owner: owner, repo: repo, token: githubToken)
        list.append(Tracked(id: id, provider: nil, owner: owner, repo: repo, defaultBranch: s.defaultBranch, baseUrl: nil, project: nil))
        save(list)
    }

    // A token typed here is checked first and kept only if it works. Without one, the saved token is used.
    static func addAzure(_ input: String, typedToken: String) async throws {
        guard let ref = AzureAPI.parseURL(input) else {
            throw BackendError("Paste the repo address from Azure DevOps, like https://dev.azure.com/org/project/_git/repo.")
        }
        let pat = typedToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let owner = AzureAPI.ownerLabel(ref.baseUrl)
        let id = "az-\(slug(owner))-\(slug(ref.project))-\(slug(ref.repo))"
        var list = tracked()
        if list.contains(where: { $0.id == id }) { throw BackendError("That repo is already tracked.") }
        let token = pat.isEmpty ? try requireAzureToken(ref.baseUrl) : pat
        let s = try await AzureAPI.summary(ref, token: token)
        if !pat.isEmpty { saveAzureToken(ref.baseUrl, pat) }
        list.append(Tracked(id: id, provider: "azure", owner: owner, repo: ref.repo, defaultBranch: s.defaultBranch, baseUrl: ref.baseUrl, project: ref.project))
        save(list)
    }

    static func remove(_ id: String) {
        save(tracked().filter { $0.id != id })
    }

    // MARK: Timeline

    static func timeline(_ id: String) async throws -> (name: String, commits: [Commit]) {
        guard let t = tracked().first(where: { $0.id == id }) else {
            throw BackendError("This repo is no longer tracked.")
        }
        if t.isAzure {
            let commits = try await AzureAPI.timeline(azureRef(t), defaultBranch: t.defaultBranch, token: try requireAzureToken(t.baseUrl ?? ""))
            return (t.displayName, commits)
        }
        let commits = try await GitHubAPI.timeline(owner: t.owner, repo: t.repo, defaultBranch: t.defaultBranch, token: githubToken)
        return (t.displayName, commits)
    }

    // MARK: Parsing

    // Accepts "owner/repo" or a github.com link.
    static func parseGitHubInput(_ input: String) -> (String, String)? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["https://www.github.com/", "http://www.github.com/", "https://github.com/", "http://github.com/"]
        where s.lowercased().hasPrefix(prefix) {
            s = String(s.dropFirst(prefix.count))
            break
        }
        if s.lowercased().hasSuffix(".git") { s = String(s.dropLast(4)) }
        while s.hasSuffix("/") { s.removeLast() }
        let parts = s.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 2 else { return nil }
        let valid = { (x: String) in !x.isEmpty && x.allSatisfy { $0.isLetter || $0.isNumber || "_.-".contains($0) } }
        guard valid(parts[0]), valid(parts[1]) else { return nil }
        return (parts[0], parts[1])
    }

    // Lowercase, dashes for anything else: keeps ids safe.
    private static func slug(_ s: String) -> String {
        let mapped = s.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
        return mapped.split(separator: "-").joined(separator: "-")
    }
}
