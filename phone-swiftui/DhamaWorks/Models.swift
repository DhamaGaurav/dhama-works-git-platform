import Foundation

// MARK: Screen models (what the views draw)

enum Provider: String, CaseIterable, Identifiable {
    case github = "GitHub"
    case azure = "Azure DevOps"
    var id: String { rawValue }
    var chip: String { self == .github ? "GH" : "AZ" }
}

struct Repo: Identifiable, Hashable {
    let id: String
    let provider: Provider
    let owner: String
    let name: String
    let isPublic: Bool
    let defaultBranch: String
    let openPRs: Int
    let branches: Int
    let needReview: Int
    let readyToMerge: Int
    let pushed: String
    let sparkline: [Int]
    // A few commits for the mini graph on the card.
    let preview: [Commit]

    var fullName: String { owner.isEmpty ? name : "\(owner)/\(name)" }
}

struct BranchInfo: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let isDefault: Bool
    let merged: Bool
    let tipRow: Int
    let age: String
}

struct Link: Equatable {
    var row: Int
    var lane: Int
    // The lane the line runs down between its two ends (web edge.via).
    var via: Int
}
typealias GraphLink = Link

struct Commit: Identifiable, Hashable {
    var id: String
    var sha: String
    var title: String
    var author: String
    var age: String
    var branch: String
    var lane: Int
    var links: [GraphLink]
    var isDefaultBranch: Bool = false
    // A branch points at this commit (drawn as a larger dot).
    var isTip: Bool = false
    // Index into the branch palette (0 = default branch), worked out per repo in buildCommits.
    var colorIndex: Int = 0

    static func == (a: Commit, b: Commit) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct Person: Identifiable {
    let id: String
    let name: String
    let initials: String
    let colorIndex: Int
    let open: Int
    let merged: Int
    let repos: [String]
    let lastActive: String
}

// MARK: Tracked repos saved by the app (provider data, for the wiring that comes later)

struct Tracked: Codable, Identifiable, Equatable {
    var id: String
    var provider: String?
    var owner: String
    var repo: String
    var defaultBranch: String
    var baseUrl: String?
    var project: String?

    var isAzure: Bool { provider == "azure" }
    var displayName: String {
        isAzure ? "\(owner)/\(project ?? "")/\(repo)" : "\(owner)/\(repo)"
    }
}

struct RepoSummary {
    var isPublic: Bool
    var pushed: String
    var defaultBranch: String
    var openPrs: Int
    var branches: Int
    var needsReview: Int
    var readyToMerge: Int
}

// A repo the user can track, as GitHub lists it.
struct RemoteRepo: Codable, Hashable, Identifiable {
    let owner: String
    let name: String
    let isPublic: Bool
    let defaultBranch: String
    let pushedAt: String?
    var id: String { "\(owner)/\(name)" }
}

// A repo the user has picked. Saved in the Keychain, so it survives restarts.
struct TrackedRepo: Codable, Hashable {
    let owner: String
    let name: String
}

// Everything the timeline and branch screens draw for one repo.
struct RepoTimeline {
    var commits: [Commit]
    var branches: [BranchInfo]
    var sparkline: [Int]
    var hasMore = false     // more commits can be fetched with "Fetch more"
}

struct RepoCardState: Identifiable {
    var id: String
    var name: String
    var summary: RepoSummary?
    var error: String?
}

// What a provider returns for one commit, before lanes are worked out.
struct RawCommit {
    var sha: String
    var title: String
    var author: String
    var date: Date?
    var parents: [String]
}
