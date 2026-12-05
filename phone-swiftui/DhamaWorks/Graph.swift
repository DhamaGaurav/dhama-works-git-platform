import Foundation

// Turns a newest-first commit list into lanes and links, the same way the
// Expo app's graph.ts does. Each lane waits for a particular commit (its next parent).
func buildCommits(_ input: [RawCommit], heads: [String: String], defaultBranch: String) -> [Commit] {
    var rowOf: [String: Int] = [:]
    for (i, c) in input.enumerated() { rowOf[c.sha] = i }

    var waiting: [String?] = []
    var labels: [String?] = []
    var out: [Commit] = []

    func put(_ arr: inout [String?], _ i: Int, _ v: String?) {
        while arr.count <= i { arr.append(nil) }
        arr[i] = v
    }

    for (row, raw) in input.enumerated() {
        var lane = waiting.firstIndex(where: { $0 == raw.sha }) ?? -1
        if lane == -1 {
            lane = waiting.firstIndex(where: { $0 == nil }) ?? waiting.count
            put(&labels, lane, heads[raw.sha] ?? defaultBranch)
        }
        let branch = heads[raw.sha] ?? (lane < labels.count ? labels[lane] : nil) ?? defaultBranch
        put(&waiting, lane, nil)

        var links: [GraphLink] = []
        let parents = raw.parents.filter { rowOf[$0] != nil }
        for (idx, parent) in parents.enumerated() {
            if let already = waiting.firstIndex(where: { $0 == parent }) {
                links.append(GraphLink(row: rowOf[parent]!, lane: already))
                continue
            }
            let target: Int
            if idx == 0 && waiting[lane] == nil {
                target = lane
            } else {
                target = waiting.firstIndex(where: { $0 == nil }) ?? waiting.count
            }
            put(&waiting, target, parent)
            put(&labels, target, branch)
            links.append(GraphLink(row: rowOf[parent]!, lane: target))
        }

        let short = String(raw.sha.prefix(7))
        out.append(Commit(
            id: "\(short)-\(row)",
            sha: short,
            title: raw.title,
            author: raw.author,
            age: shortAge(raw.date),
            branch: branch,
            lane: lane,
            links: links
        ))
    }
    return out
}
