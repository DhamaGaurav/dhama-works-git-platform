import Foundation

// A tracked repo, saved on the phone. Repos saved before Azure support have no provider: those are GitHub.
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
}

struct RepoCardState: Identifiable {
    var id: String
    var name: String
    var summary: RepoSummary?
    var error: String?
}

struct GraphLink: Equatable {
    var row: Int
    var lane: Int
}

struct Commit: Identifiable {
    var id: String
    var sha: String
    var title: String
    var author: String
    var age: String
    var branch: String
    var lane: Int
    var links: [GraphLink]
}

// What a provider returns for one commit, before lanes are worked out.
struct RawCommit {
    var sha: String
    var title: String
    var author: String
    var date: Date?
    var parents: [String]
}
