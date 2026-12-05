import Foundation

// Placeholder data for the screens, shaped like what the real APIs will return.
// Swap these for the providers when the real data is wired in.
enum SampleData {
    // A repo with a main branch, a merged search branch, and open checkout and fix branches.
    static func timeline() -> (commits: [Commit], branches: [BranchInfo]) {
        // Rows are newest first. Each row lists its parents by sha.
        let rows: [(sha: String, title: String, author: String, age: String, branch: String, parents: [String])] = [
            ("e41a7c2", "Pass the token to the search client", "Dana", "2h", "main", ["b07c3d9", "f3b1e02"]),
            ("9c2d0aa", "Checkout: show the step list", "Ben", "3h", "feature/checkout-v2", ["d18e44b"]),
            ("d18e44b", "Checkout: route the new page", "Ben", "1d", "feature/checkout-v2", ["b07c3d9"]),
            ("f3b1e02", "Search: debounce the query", "Dana", "2d", "feature/search", ["b07c3d9"]),
            ("7a4f9c1", "Fix the date parse for UTC", "Chen", "3d", "fix/date-parse", ["b07c3d9"]),
            ("b07c3d9", "Merge pull request #431 from feature/login", "Asha", "4d", "main", ["a2e5b10", "c60d8f7"]),
            ("c60d8f7", "Login: remember the email", "Ben", "5d", "feature/login", ["a2e5b10"]),
            ("a2e5b10", "Release 2.3", "Asha", "7d", "main", ["0be4c92"]),
            ("0be4c92", "Set up the CI check", "Chen", "9d", "main", []),
        ]
        var heads: [String: String] = [:]
        for r in rows { heads[r.sha] = r.branch }
        let raw = rows.map { r in
            RawCommit(sha: r.sha, title: r.title, author: r.author, date: Date().addingTimeInterval(-86_400 * 1), parents: r.parents)
        }
        let commits = buildCommits(raw, heads: heads, defaultBranch: "main").enumerated().map { index, c -> Commit in
            var out = c
            out.age = rows[index].age
            out.isDefaultBranch = rows[index].branch == "main"
            out.id = "\(c.sha)-\(index)"
            return out
        }
        let branches = [
            BranchInfo(name: "main", isDefault: true, merged: false, tipRow: 0, age: "2h"),
            BranchInfo(name: "feature/checkout-v2", isDefault: false, merged: false, tipRow: 1, age: "3h"),
            BranchInfo(name: "feature/search", isDefault: false, merged: true, tipRow: 3, age: "2d"),
            BranchInfo(name: "fix/date-parse", isDefault: false, merged: true, tipRow: 4, age: "3d"),
        ]
        return (commits, branches)
    }

    static func repos() -> [Repo] {
        let preview = timeline().commits
        return [
            Repo(id: "gh-dhamagaurav-paisafetch", provider: .github, owner: "dhamagaurav", name: "paisafetch", isPublic: true,
                 defaultBranch: "main", openPRs: 4, branches: 11, needReview: 1, readyToMerge: 2, pushed: "2 days ago",
                 sparkline: [0, 1, 1, 2, 0, 3, 2, 1, 4, 2, 1, 3, 2, 4], preview: preview),
            Repo(id: "gh-dhamagaurav-petdex", provider: .github, owner: "dhamagaurav", name: "petdex", isPublic: false,
                 defaultBranch: "main", openPRs: 2, branches: 5, needReview: 0, readyToMerge: 1, pushed: "5 hours ago",
                 sparkline: [1, 0, 2, 1, 1, 2, 0, 1, 2, 3, 1, 1, 2, 2], preview: preview),
            Repo(id: "az-org-platform-api", provider: .azure, owner: "org", name: "platform-api", isPublic: false,
                 defaultBranch: "main", openPRs: 5, branches: 7, needReview: 2, readyToMerge: 0, pushed: "1 week ago",
                 sparkline: [0, 0, 1, 0, 2, 1, 0, 0, 1, 0, 0, 1, 0, 0], preview: preview),
        ]
    }

    // Repos a connected account can track (Add repos sheet).
    static func available(_ provider: Provider) -> [(name: String, isPublic: Bool)] {
        switch provider {
        case .github:
            return [("dhamagaurav/paisafetch", true), ("dhamagaurav/petdex", false), ("dhamagaurav/gloss", true),
                    ("dhamagaurav/recipery", false), ("dhamagaurav/debt-pilot", false)]
        case .azure:
            return [("org/platform-api", false), ("org/billing", false), ("org/mobile-shell", false)]
        }
    }

    static func people() -> [Person] {
        [
            Person(id: "asha", name: "Asha Patel", initials: "AP", colorIndex: 1, open: 2, merged: 4, repos: ["paisafetch", "petdex"], lastActive: "2h"),
            Person(id: "ben", name: "Ben Ortiz", initials: "BO", colorIndex: 2, open: 3, merged: 2, repos: ["paisafetch", "platform-api"], lastActive: "3h"),
            Person(id: "dana", name: "Dana Lee", initials: "DL", colorIndex: 4, open: 1, merged: 6, repos: ["paisafetch"], lastActive: "1d"),
            Person(id: "chen", name: "Chen Wu", initials: "CW", colorIndex: 5, open: 0, merged: 3, repos: ["platform-api", "petdex"], lastActive: "3d"),
        ]
    }
}
