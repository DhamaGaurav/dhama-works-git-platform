import Foundation

// Azure DevOps REST calls, made from the phone with a personal access token (Code: Read).
// Ported from the Expo app's and the desktop page's Azure code.
struct AzureRef {
    var baseUrl: String   // organisation or server address, e.g. https://dev.azure.com/org
    var project: String
    var repo: String
}

enum AzureAPI {
    static let apiVersion = "6.0"

    // Accepts the address from the browser:
    //   https://dev.azure.com/{org}/{project}/_git/{repo}
    //   https://{org}.visualstudio.com/{project}/_git/{repo}
    //   https://{server}/{collection}/{project}/_git/{repo}
    static func parseURL(_ input: String) -> AzureRef? {
        guard let u = URL(string: input.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = u.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = u.host?.lowercased() else { return nil }
        let parts = u.path.split(separator: "/").map { String($0).removingPercentEncoding ?? String($0) }
        guard let gi = parts.firstIndex(of: "_git"), gi >= 1, gi + 1 < parts.count else { return nil }
        let cloud = host == "dev.azure.com" || host.hasSuffix(".dev.azure.com")

        var project = parts[gi - 1]
        var baseParts = Array(parts[0..<(gi - 1)])
        // https://dev.azure.com/{org}/_git/{repo}: the project is named like the repo
        if gi == 1 && cloud {
            project = parts[gi + 1]
            baseParts = Array(parts[0..<gi])
        }
        if baseParts.isEmpty && cloud { return nil }

        let port = u.port.map { ":\($0)" } ?? ""
        let origin = "\(scheme)://\(host)\(port)"
        let basePath = baseParts.isEmpty ? "" : "/" + baseParts.map { enc($0) }.joined(separator: "/")
        return AzureRef(baseUrl: origin + basePath, project: project, repo: parts[gi + 1])
    }

    // "https://dev.azure.com/org" -> "org"; other servers keep their host and path.
    static func ownerLabel(_ baseUrl: String) -> String {
        var s = baseUrl
        for prefix in ["https://", "http://"] where s.lowercased().hasPrefix(prefix) {
            s.removeFirst(prefix.count)
        }
        if s.lowercased().hasPrefix("dev.azure.com/") { s.removeFirst("dev.azure.com/".count) }
        return s
    }

    private static func repoApi(_ r: AzureRef) -> String {
        "\(r.baseUrl)/\(enc(r.project))/_apis/git/repositories/\(enc(r.repo))"
    }

    private static func stripHeads(_ name: String) -> String {
        name.hasPrefix("refs/heads/") ? String(name.dropFirst("refs/heads/".count)) : name
    }

    private static func send(_ url: String, token: String?) async throws -> (Data, HTTPURLResponse) {
        let sep = url.contains("?") ? "&" : "?"
        guard let target = URL(string: "\(url)\(sep)api-version=\(apiVersion)") else {
            throw BackendError("Bad Azure DevOps address.")
        }
        var req = URLRequest(url: target)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token {
            let basic = Data(":\(token)".utf8).base64EncodedString()
            req.setValue("Basic \(basic)", forHTTPHeaderField: "Authorization")
        }
        let data: Data
        let resp: URLResponse
        do {
            (data, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw BackendError("Couldn't reach Azure DevOps. Check your connection.")
        }
        guard let http = resp as? HTTPURLResponse else { throw BackendError("Azure DevOps returned no answer.") }
        // A rejected token often comes back as 203 with a sign-in page, not a 401.
        let isJson = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased().contains("json")
        if http.statusCode == 401 || http.statusCode == 203 || (http.statusCode < 300 && !isJson) {
            throw BackendError("Azure DevOps did not accept the token. Check it is correct, not expired, and has Code: Read.")
        }
        switch http.statusCode {
        case 200..<300: return (data, http)
        case 403: throw BackendError("Azure DevOps refused the request. The token may lack Code: Read for this repo.")
        case 404: throw BackendError("Repo not found, or the token can't see it. Check the organisation, project and repo name.")
        default: throw BackendError("Azure DevOps returned \(http.statusCode).")
        }
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ url: String, token: String?) async throws -> T {
        let (data, _) = try await send(url, token: token)
        return try JSONDecoder().decode(T.self, from: data)
    }

    // Every branch. Azure pages the list with a continuation token header.
    private static func branches(_ r: AzureRef, token: String?) async throws -> [AzBranch] {
        var out: [AzBranch] = []
        var continuation: String?
        for _ in 0..<50 {
            var url = "\(repoApi(r))/refs?filter=heads/&$top=1000"
            if let c = continuation { url += "&continuationToken=\(enc(c))" }
            let (data, http) = try await send(url, token: token)
            let list = try JSONDecoder().decode(AzRefs.self, from: data)
            for b in list.value ?? [] {
                out.append(AzBranch(name: stripHeads(b.name), sha: b.objectId))
            }
            continuation = http.value(forHTTPHeaderField: "x-ms-continuationtoken")
            if continuation?.isEmpty ?? true { break }
        }
        return out
    }

    // Every active (open) pull request, 100 at a time.
    private static func activePulls(_ r: AzureRef, token: String?) async throws -> [AzPull] {
        var out: [AzPull] = []
        var skip = 0
        while true {
            let list = try await decode(AzPulls.self, "\(repoApi(r))/pullrequests?searchCriteria.status=active&$top=100&$skip=\(skip)", token: token).value ?? []
            out += list
            if list.count < 100 { return out }
            skip += 100
        }
    }

    private static func latestDate(_ r: AzureRef, branch: String, token: String?) async throws -> Date? {
        let url = "\(repoApi(r))/commits?searchCriteria.itemVersion.version=\(enc(branch))&searchCriteria.itemVersion.versionType=branch&searchCriteria.$top=1"
        guard let first = try await decode(AzCommits.self, url, token: token).value?.first else { return nil }
        return parseISO(first.committer?.date ?? first.author?.date)
    }

    // Whether the project is public. Falls back to private if the token can't read project details.
    private static func isPublic(_ r: AzureRef, token: String?) async -> Bool {
        guard let project = try? await decode(AzProject.self, "\(r.baseUrl)/_apis/projects/\(enc(r.project))", token: token) else {
            return false
        }
        return project.visibility == "public"
    }

    static func summary(_ r: AzureRef, token: String?) async throws -> RepoSummary {
        let info = try await decode(AzRepo.self, repoApi(r), token: token)
        let branchName = stripHeads(info.defaultBranch ?? "")
        let defaultBranch = branchName.isEmpty ? "main" : branchName
        let branchList = try await branches(r, token: token)
        let pulls = try await activePulls(r, token: token)
        let latest = try await latestDate(r, branch: defaultBranch, token: token)
        let pub = await isPublic(r, token: token)
        return RepoSummary(
            isPublic: pub,
            pushed: latest.map { agoPhrase($0) } ?? "never",
            defaultBranch: defaultBranch,
            openPrs: pulls.count,
            branches: branchList.count,
            // Azure has no requested-reviewers list. A reviewer with no vote yet (vote 0) is one still to review.
            needsReview: pulls.filter { ($0.reviewers ?? []).contains { $0.vote == 0 } }.count,
            // Approved (vote 5 or 10) and nobody rejecting (vote -5 or -10).
            readyToMerge: pulls.filter { p in
                let votes = (p.reviewers ?? []).compactMap(\.vote)
                return votes.contains { $0 >= 5 } && !votes.contains { $0 <= -5 }
            }.count
        )
    }

    static func timeline(_ r: AzureRef, defaultBranch: String, token: String?) async throws -> [Commit] {
        let url = "\(repoApi(r))/commits?searchCriteria.itemVersion.version=\(enc(defaultBranch))&searchCriteria.itemVersion.versionType=branch&searchCriteria.$top=60"
        let list = try await decode(AzCommits.self, url, token: token).value ?? []
        let branchList = try await branches(r, token: token)

        // The commit list has no parent ids; only the single-commit call does. Six at a time.
        let shas = list.map { $0.commitId }
        var parentMap: [String: [String]] = [:]
        for start in stride(from: 0, to: shas.count, by: 6) {
            let chunk = Array(shas[start..<min(start + 6, shas.count)])
            try await withThrowingTaskGroup(of: (String, [String]).self) { group in
                for sha in chunk {
                    group.addTask {
                        let c = try await decode(AzCommit.self, "\(repoApi(r))/commits/\(sha)", token: token)
                        return (sha, c.parents ?? [])
                    }
                }
                for try await (sha, parents) in group {
                    parentMap[sha] = parents
                }
            }
        }

        var heads: [String: String] = [:]
        for b in branchList { heads[b.sha] = b.name }
        let raw = list.map { c -> RawCommit in
            let firstLine = (c.comment ?? "").components(separatedBy: "\n").first ?? ""
            return RawCommit(
                sha: c.commitId,
                title: firstLine.isEmpty ? "(no message)" : firstLine,
                author: c.author?.name ?? "unknown",
                date: parseISO(c.committer?.date ?? c.author?.date),
                parents: parentMap[c.commitId] ?? []
            )
        }
        return buildCommits(raw, heads: heads, defaultBranch: defaultBranch)
    }
}

// MARK: Response shapes

private struct AzBranch { let name: String; let sha: String }
private struct AzRefs: Decodable {
    let value: [Item]?
    struct Item: Decodable {
        let name: String
        let objectId: String
    }
}
private struct AzRepo: Decodable { let defaultBranch: String? }
private struct AzProject: Decodable { let visibility: String? }
private struct AzPulls: Decodable { let value: [AzPull]? }
private struct AzPull: Decodable {
    let reviewers: [Reviewer]?
    struct Reviewer: Decodable { let vote: Int? }
}
private struct AzCommits: Decodable { let value: [AzCommitInfo]? }
private struct AzCommit: Decodable { let parents: [String]? }
private struct AzCommitInfo: Decodable {
    let commitId: String
    let comment: String?
    let author: Person?
    let committer: Person?
    struct Person: Decodable {
        let name: String?
        let date: String?
    }
}
