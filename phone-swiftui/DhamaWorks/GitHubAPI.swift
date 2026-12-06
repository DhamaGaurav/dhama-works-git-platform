import Foundation

// GitHub REST calls and sign-in, made from the phone. The token goes only to api.github.com.
enum GitHubAPI {
    static let base = "https://api.github.com"
    // OAuth App client ID. Public, not a secret.
    static let clientId = "Ov23li9tZU8zHrJeX1YC"

    private static func send(_ path: String, token: String?) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: base + path) else { throw BackendError("Bad GitHub address.") }
        var req = URLRequest(url: url)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }

        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw BackendError("Couldn't reach GitHub. Check your connection.")
        }
        guard let http = resp as? HTTPURLResponse else { throw BackendError("GitHub returned no answer.") }
        switch http.statusCode {
        case 200..<300: return (data, http)
        case 401: throw BackendError("GitHub did not accept the token. Check it and try again.")
        case 403: throw BackendError("GitHub refused the request. The token may lack access, or the rate limit was reached.")
        case 404: throw BackendError("Repo not found, or the token can't see it.")
        default: throw BackendError("GitHub returned \(http.statusCode).")
        }
    }

    private static func json<T: Decodable>(_ type: T.Type, _ path: String, token: String?) async throws -> T {
        let (data, _) = try await send(path, token: token)
        return try JSONDecoder().decode(T.self, from: data)
    }

    // Total items in a list endpoint, read from the Link header's last page.
    private static func count(_ path: String, token: String?) async throws -> Int {
        let sep = path.contains("?") ? "&" : "?"
        let (data, http) = try await send("\(path)\(sep)per_page=1", token: token)
        if let link = http.value(forHTTPHeaderField: "Link"), let rel = link.range(of: "rel=\"last\"") {
            let head = link[..<rel.lowerBound]
            if let p = head.range(of: "page=", options: .backwards),
               let n = Int(head[p.upperBound...].prefix { $0.isNumber }) {
                return n
            }
        }
        return (try? JSONSerialization.jsonObject(with: data) as? [Any])?.count ?? 0
    }

    // Every open PR, 100 at a time, so the review count is exact.
    private static func openPulls(_ base: String, token: String?) async throws -> [GhPull] {
        var out: [GhPull] = []
        var page = 1
        while true {
            let items = try await json([GhPull].self, "\(base)/pulls?state=open&per_page=100&page=\(page)", token: token)
            out += items
            if items.count < 100 { return out }
            page += 1
        }
    }

    static func summary(owner: String, repo: String, token: String?) async throws -> RepoSummary {
        let base = "/repos/\(owner)/\(repo)"
        let info = try await json(GhRepo.self, base, token: token)
        let branches = try await count("\(base)/branches", token: token)
        let openPrs = try await count("\(base)/pulls?state=open", token: token)
        let pulls = try await openPulls(base, token: token)
        return RepoSummary(
            isPublic: !info.isPrivate,
            pushed: info.pushedAt.map { agoPhrase(parseISO($0)) } ?? "never",
            defaultBranch: info.defaultBranch,
            openPrs: openPrs,
            branches: branches,
            needsReview: pulls.filter { !$0.requestedReviewers.isEmpty }.count,
            readyToMerge: try await readyCount(base, pulls: pulls, token: token)
        )
    }

    // Open PRs with at least one approval and no change request. Checked for the first 30 PRs
    // only, to stay inside the rate limit; a repo with more open PRs shows its count of the 30.
    private static func readyCount(_ base: String, pulls: [GhPull], token: String?) async throws -> Int {
        var ready = 0
        for pull in pulls.prefix(30) {
            let reviews = try await json([GhReview].self, "\(base)/pulls/\(pull.number)/reviews?per_page=100", token: token)
            let states = reviews.map(\.state)
            if states.contains("APPROVED") && !states.contains("CHANGES_REQUESTED") { ready += 1 }
        }
        return ready
    }

    // The user's repos, most recently pushed first. Covers repos they own, collaborate on and
    // get through an organisation.
    static func userRepos(token: String) async throws -> [RemoteRepo] {
        var out: [GhFullRepo] = []
        var page = 1
        while true {
            let items = try await json([GhFullRepo].self,
                "/user/repos?per_page=100&sort=pushed&affiliation=owner,collaborator,organization_member&page=\(page)",
                token: token)
            out += items
            if items.count < 100 { break }
            page += 1
        }
        return out.map { r in
            RemoteRepo(owner: r.owner.login, name: r.name, isPublic: !r.isPrivate, defaultBranch: r.defaultBranch, pushedAt: r.pushedAt)
        }
    }

    // One repo's history as loaded so far: the default branch's commits, the unmerged commits of the
    // other branches, and where each page left off. "Fetch more" adds one standard page at a time.
    struct RepoHistory {
        let owner: String
        let repo: String
        let defaultBranch: String
        let heads: [String: String]
        let tips: [BranchTip]
        var mainRaw: [RawCommit] = []
        var extra: [RawCommit] = []
        var sideOpen: [String] = []        // side branches whose history may go on below the last page
        var page = 1
        var hasMore = false
        var merged: [String: Bool] = [:]
    }

    struct BranchTip {
        let name: String
        let sha: String
    }

    // The default branch's first page of commits, the branch list, and the unmerged commits of the
    // other branches. Without the branches' own commits every line would be the default branch's.
    private static let maxSideBranches = 20
    private static let sideBranchDepth = 30
    private static let mainPageSize = 60

    static func firstHistory(owner: String, repo: String, defaultBranch: String, token: String?) async throws -> RepoHistory {
        let base = "/repos/\(owner)/\(repo)"
        let commits = try await json([GhCommit].self, "\(base)/commits?sha=\(enc(defaultBranch))&per_page=\(mainPageSize)&page=1", token: token)
        let branches = try await json([GhBranch].self, "\(base)/branches?per_page=100", token: token)

        // Branch tips; where two branches share a tip, the default branch's name wins (as on the web).
        var heads: [String: String] = [:]
        for b in branches where heads[b.commit.sha] == nil || b.name == defaultBranch { heads[b.commit.sha] = b.name }

        var h = RepoHistory(
            owner: owner, repo: repo, defaultBranch: defaultBranch, heads: heads,
            tips: branches.map { BranchTip(name: $0.name, sha: $0.commit.sha) },
            mainRaw: commits.map(raw), hasMore: commits.count == mainPageSize
        )
        let known = Set(h.mainRaw.map(\.sha))
        h.sideOpen = branches
            .filter { $0.name != defaultBranch && !known.contains($0.commit.sha) }
            .prefix(maxSideBranches)
            .map(\.name)
        await fetchSidePages(&h, token: token)
        return h
    }

    // The next standard page of the default branch, and the next page of each side branch still open.
    static func nextHistory(_ old: RepoHistory, token: String?) async throws -> RepoHistory {
        var h = old
        let base = "/repos/\(h.owner)/\(h.repo)"
        let page = h.page + 1
        let commits = try await json([GhCommit].self, "\(base)/commits?sha=\(enc(h.defaultBranch))&per_page=\(mainPageSize)&page=\(page)", token: token)
        let known = Set(h.mainRaw.map(\.sha))
        h.mainRaw += commits.map(raw).filter { !known.contains($0.sha) }
        h.page = page
        h.hasMore = commits.count == mainPageSize
        await fetchSidePages(&h, token: token)
        return h
    }

    // Fetches page `h.page` of each open side branch, keeping the commits above the point where the
    // branch leaves the history already shown. A branch stays open while its pages come back full.
    private static func fetchSidePages(_ h: inout RepoHistory, token: String?) async {
        let base = "/repos/\(h.owner)/\(h.repo)"
        let names = h.sideOpen
        let page = h.page
        let fetched: [[GhCommit]] = await withTaskGroup(of: (Int, [GhCommit]).self) { group in
            for (i, name) in names.enumerated() {
                group.addTask {
                    let list = (try? await json([GhCommit].self, "\(base)/commits?sha=\(enc(name))&per_page=\(sideBranchDepth)&page=\(page)", token: token)) ?? []
                    return (i, list)
                }
            }
            var out = [[GhCommit]](repeating: [], count: names.count)
            for await (i, list) in group { out[i] = list }
            return out
        }

        var known = Set(h.mainRaw.map(\.sha) + h.extra.map(\.sha))
        let oldest = h.mainRaw.compactMap(\.date).min()
        var open: [String] = []
        for (i, name) in names.enumerated() {
            let list = fetched[i]
            var reached = false
            for c in list {
                if known.contains(c.sha) { reached = true; break }        // reached shared history
                let r = raw(c)
                if let d = r.date, let oldest, d < oldest { reached = true; break }   // older than the window shown
                known.insert(c.sha)
                h.extra.append(r)
            }
            if !reached && list.count == sideBranchDepth { open.append(name) }
        }
        h.sideOpen = open
    }

    // The first page of commits as graph rows (used by RepoStore).
    static func timeline(owner: String, repo: String, defaultBranch: String, token: String?) async throws -> [Commit] {
        let h = try await firstHistory(owner: owner, repo: repo, defaultBranch: defaultBranch, token: token)
        return buildCommits(topoOrder(h.mainRaw + h.extra), heads: h.heads, defaultBranch: defaultBranch)
    }

    // Commits, branches (with the row of each tip) and 14 days of commit counts, for a loaded history.
    // Merged status is asked of GitHub once per branch and remembered in the history.
    static func timeline(_ h: inout RepoHistory, token: String?) async -> RepoTimeline {
        let ordered = topoOrder(h.mainRaw + h.extra)
        let graph = buildCommits(ordered, heads: h.heads, defaultBranch: h.defaultBranch)

        var rowOf: [String: Int] = [:]
        for (i, c) in ordered.enumerated() where rowOf[c.sha] == nil { rowOf[c.sha] = i }
        var infos: [BranchInfo] = []
        for b in h.tips {
            guard let row = rowOf[b.sha] else { continue }   // tip older than the commits shown
            let date = ordered[row].date
            let isDefault = b.name == h.defaultBranch
            var merged = false
            if !isDefault {
                if let known = h.merged[b.name] {
                    merged = known
                } else {
                    merged = await isMerged(owner: h.owner, repo: h.repo, base: h.defaultBranch, head: b.name, token: token)
                    h.merged[b.name] = merged
                }
            }
            infos.append(BranchInfo(
                name: b.name,
                isDefault: isDefault,
                merged: merged,
                tipRow: row,
                age: date.map { shortAge($0) } ?? ""
            ))
        }
        infos.sort { $0.tipRow < $1.tipRow }

        // Commits per day on the default branch for the last 14 days, oldest first.
        var perDay = [Int](repeating: 0, count: 14)
        let now = Date()
        for c in h.mainRaw {
            guard let d = c.date else { continue }
            let days = Int(now.timeIntervalSince(d) / 86_400)
            if days >= 0 && days < 14 { perDay[13 - days] += 1 }
        }
        return RepoTimeline(commits: graph, branches: infos, sparkline: perDay, hasMore: h.hasMore)
    }

    private static func raw(_ c: GhCommit) -> RawCommit {
        RawCommit(
            sha: c.sha,
            title: c.commit.message.components(separatedBy: "\n").first.flatMap { $0.isEmpty ? nil : $0 } ?? "(no message)",
            author: c.author?.login ?? c.commit.author?.name ?? "unknown",
            date: parseISO(c.commit.author?.date),
            parents: c.parents.map { $0.sha }
        )
    }

    // Newest first, but never a parent above one of its children.
    private static func topoOrder(_ list: [RawCommit]) -> [RawCommit] {
        let sorted = list.enumerated().sorted { a, b in
            let da = a.element.date ?? .distantPast, db = b.element.date ?? .distantPast
            return da != db ? da > db : a.offset < b.offset
        }.map(\.element)
        let shas = Set(sorted.map(\.sha))
        var childCount: [String: Int] = [:]
        for c in sorted { for p in Set(c.parents) where shas.contains(p) { childCount[p, default: 0] += 1 } }
        var done = Set<String>()
        var out: [RawCommit] = []
        out.reserveCapacity(sorted.count)
        while out.count < sorted.count {
            // The newest commit whose children are all placed (fall back to the newest left, for safety).
            let next = sorted.first { !done.contains($0.sha) && childCount[$0.sha, default: 0] == 0 }
                ?? sorted.first { !done.contains($0.sha) }!
            done.insert(next.sha)
            out.append(next)
            for p in Set(next.parents) where shas.contains(p) { childCount[p, default: 0] -= 1 }
        }
        return out
    }

    // A branch is merged when its tip is already part of the default branch: GitHub's compare reports
    // "behind" (its commits are all in base) or "identical". Any failure counts as not merged.
    private static func isMerged(owner: String, repo: String, base: String, head: String, token: String?) async -> Bool {
        guard let c = try? await json(GhCompare.self, "/repos/\(owner)/\(repo)/compare/\(enc(base))...\(enc(head))", token: token) else {
            return false
        }
        return c.status == "behind" || c.status == "identical"
    }


    // MARK: Sign-in (GitHub device flow)

    struct DeviceCode: Decodable {
        let device_code: String
        let user_code: String
        let verification_uri: String
        let expires_in: Int
        let interval: Int
    }

    private struct TokenReply: Decodable {
        let access_token: String?
        let error: String?
        let error_description: String?
    }

    static func requestDeviceCode() async throws -> DeviceCode {
        try await postForm("https://github.com/login/device/code", ["client_id": clientId, "scope": "repo"])
    }

    // Asks GitHub right away, then every few seconds, until the user approves, denies, or the code expires.
    // `progress` tells the screen what happened on each check.
    static func pollForToken(_ code: DeviceCode, progress: @escaping @MainActor (String) -> Void) async throws -> String {
        var interval = Double(max(code.interval, 5))
        let deadline = Date().addingTimeInterval(Double(code.expires_in))
        while Date() < deadline {
            try Task.checkCancellation()
            let reply: TokenReply
            do {
                reply = try await postForm("https://github.com/login/oauth/access_token", [
                    "client_id": clientId,
                    "device_code": code.device_code,
                    "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
                ])
            } catch {
                // A dropped connection (for example while Safari was in front) is not the end of
                // sign-in: wait and try again until the code expires.
                NSLog("[signin] check failed, retrying: \(error)")
                await progress("Connection problem. Trying again…")
                try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                continue
            }
            if let token = reply.access_token { return token }
            switch reply.error {
            case "authorization_pending":
                await progress("Still waiting. Approve the code on GitHub, then come back here.")
            case "slow_down":
                interval += 5
                await progress("GitHub asked us to slow down. Still waiting for approval.")
            case "access_denied": throw BackendError("You said no on GitHub. Try again when you are ready.")
            case "expired_token": throw BackendError("The code expired. Start sign-in again.")
            default: throw BackendError(reply.error_description ?? "Sign-in failed. Try again.")
            }
            try await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
        }
        throw BackendError("The code expired. Start sign-in again.")
    }

    private static func postForm<T: Decodable>(_ url: String, _ params: [String: String]) async throws -> T {
        var req = URLRequest(url: URL(string: url)!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = params.map { "\(enc($0.key))=\(enc($0.value))" }.joined(separator: "&").data(using: .utf8)
        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw BackendError("Couldn't reach GitHub. Check your connection.")
        }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            throw BackendError("GitHub returned HTTP \(code) during sign-in.")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: Response shapes

private struct GhRepo: Decodable {
    let isPrivate: Bool
    let pushedAt: String?
    let defaultBranch: String
    enum CodingKeys: String, CodingKey {
        case isPrivate = "private"
        case pushedAt = "pushed_at"
        case defaultBranch = "default_branch"
    }
}

private struct GhUser: Decodable { let login: String? }

private struct GhPull: Decodable {
    let number: Int
    let requestedReviewers: [GhUser]
    enum CodingKeys: String, CodingKey { case number, requestedReviewers = "requested_reviewers" }
}

private struct GhReview: Decodable { let state: String }

private struct GhFullRepo: Decodable {
    let name: String
    let isPrivate: Bool
    let defaultBranch: String
    let pushedAt: String?
    let owner: Owner
    struct Owner: Decodable { let login: String }
    enum CodingKeys: String, CodingKey {
        case name, owner
        case isPrivate = "private"
        case defaultBranch = "default_branch"
        case pushedAt = "pushed_at"
    }
}

private struct GhBranch: Decodable {
    let name: String
    let commit: Sha
    struct Sha: Decodable { let sha: String }
}

// /compare/{base}...{head}: "behind" or "identical" means head is already in base.
private struct GhCompare: Decodable {
    let status: String
}

private struct GhCommit: Decodable {
    let sha: String
    let commit: Inner
    let author: GhUser?
    let parents: [Sha]
    struct Sha: Decodable { let sha: String }
    struct Inner: Decodable {
        let message: String
        let author: Who?
    }
    struct Who: Decodable {
        let name: String?
        let date: String?
    }
}
