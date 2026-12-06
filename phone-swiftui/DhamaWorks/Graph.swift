import Foundation

// Turns a newest-first commit list into lanes, links and branch colours, the same way the
// web app's layoutLanes / ownerOf / branchColor do.
//
// - Lane 0 belongs to the default branch's first-parent chain (the spine) and to nothing else,
//   so it is one straight line however other branches fork from it or merge into it.
// - Every other commit gets the lane that is waiting for it, else the first free lane from 1 up.
// - A link runs straight down lane `via` (the lane it was reserved in), with a short S-bend at
//   whichever end sits in a different lane.
// - Colour follows the branch that owns the commit, not the lane.
func buildCommits(_ input: [RawCommit], heads: [String: String], defaultBranch: String) -> [Commit] {
    if input.isEmpty { return [] }
    var rowOf: [String: Int] = [:]
    for (i, c) in input.enumerated() where rowOf[c.sha] == nil { rowOf[c.sha] = i }
    let drawn = Set(rowOf.keys)

    // Spine: first-parent chain from the default branch's tip.
    let defaultTip: String = {
        if let t = heads.first(where: { $0.value == defaultBranch })?.key, drawn.contains(t) { return t }
        return input[0].sha
    }()
    var spine = Set<String>()
    var walk: String? = defaultTip
    while let s = walk, let row = rowOf[s], !spine.contains(s) {
        spine.insert(s)
        walk = input[row].parents.first
    }

    // Ownership: the default branch owns the spine; each live branch owns its tip and the
    // first-parent chain below it, until the spine, another branch's tip or an owned commit.
    var owner: [String: String] = [:]
    for s in spine { owner[s] = defaultBranch }

    func chain(from tip: String, name: String) -> [String] {
        var out: [String] = []
        var cur: String? = tip
        while let s = cur, let row = rowOf[s] {
            if s != tip {
                if spine.contains(s) || owner[s] != nil { break }
                if let other = heads[s], other != name { break }
            }
            out.append(s)
            cur = input[row].parents.first
        }
        return out
    }

    // Live branches: the most specific (shortest own chain) claims first.
    let liveHeads = heads.filter { $0.value != defaultBranch && drawn.contains($0.key) }
    let chains = liveHeads.map { (name: $0.value, shas: chain(from: $0.key, name: $0.value)) }
        .sorted { $0.shas.count != $1.shas.count ? $0.shas.count < $1.shas.count : $0.name < $1.name }
    for ch in chains {
        for (i, s) in ch.shas.enumerated() {
            // A branch's tip always carries its name (as on the web), unless it is the default branch's tip.
            if i == 0 && s != defaultTip { owner[s] = ch.name }
            else if owner[s] == nil { owner[s] = ch.name }
        }
    }

    // Merged (often deleted) branches: named from the merge commit's message.
    var derivedNames = Set<String>()
    for c in input where c.parents.count > 1 {
        for p in c.parents.dropFirst() where drawn.contains(p) && owner[p] == nil {
            let name = mergedBranchName(c.title) ?? "merged-\(p.prefix(7))"
            derivedNames.insert(name)
            var cur: String? = p
            while let s = cur, let row = rowOf[s], owner[s] == nil {
                owner[s] = name
                cur = input[row].parents.first
            }
        }
    }
    // Anything left (its children are outside the list): a child's owner, else the default branch.
    var childOwner: [String: String] = [:]
    for c in input {
        guard let o = owner[c.sha] else { continue }
        for p in c.parents where childOwner[p] == nil { childOwner[p] = o }
    }
    for c in input where owner[c.sha] == nil {
        let o = childOwner[c.sha] ?? defaultBranch
        owner[c.sha] = o
        for p in c.parents where childOwner[p] == nil { childOwner[p] = o }
    }

    // Colour slots: live branches choose first (alphabetical), then merged ones, so branches in
    // one repo do not share a colour until there are more than nine.
    var slot: [String: Int] = [:]
    var used = Set<Int>()
    let live = Set(liveHeads.values).sorted()
    let merged = derivedNames.subtracting(live).subtracting([defaultBranch]).sorted()
    for name in live + merged {
        var k = Int(branchNameHash(name) % 9)
        var tries = 0
        while tries < 9 && used.contains(k) { k = (k + 1) % 9; tries += 1 }
        used.insert(k)
        slot[name] = k
    }
    func colorIndex(_ name: String) -> Int {
        if name == defaultBranch { return 0 }
        return 1 + (slot[name] ?? Int(branchNameHash(name) % 9))
    }

    // Lanes (web layoutLanes). lanes[i] is the sha lane i is waiting for, or nil.
    let base = spine.isEmpty ? 0 : 1
    var lanes: [String?] = spine.isEmpty ? [] : [nil]
    func freeLane() -> Int {
        var i = base
        while i < lanes.count { if lanes[i] == nil { return i }; i += 1 }
        lanes.append(nil)
        return lanes.count - 1
    }
    func laneFor(_ sha: String) -> Int {
        var i = base
        while i < lanes.count { if lanes[i] == sha { return i }; i += 1 }
        let f = freeLane()
        lanes[f] = sha
        return f
    }

    var laneOf = [Int](repeating: 0, count: input.count)
    var pending = [[(row: Int, via: Int)]](repeating: [], count: input.count)
    for (row, raw) in input.enumerated() {
        let sha = raw.sha
        let onSpine = spine.contains(sha)
        var laneIdx = onSpine ? 0 : -1
        var i = base
        while i < lanes.count {
            if lanes[i] == sha {
                if laneIdx == -1 { laneIdx = i } else { lanes[i] = nil }
            }
            i += 1
        }
        if laneIdx == -1 { laneIdx = freeLane() }
        laneOf[row] = laneIdx
        lanes[laneIdx] = nil
        for (k, p) in raw.parents.filter({ drawn.contains($0) }).enumerated() {
            let via: Int
            if k == 0 && onSpine && spine.contains(p) {
                via = 0; lanes[0] = p
            } else if k == 0 && !onSpine {
                via = laneIdx; lanes[laneIdx] = p
            } else {
                via = laneFor(p)
            }
            pending[row].append((rowOf[p]!, via))
        }
    }

    var out: [Commit] = []
    for (row, raw) in input.enumerated() {
        let name = owner[raw.sha] ?? defaultBranch
        let short = String(raw.sha.prefix(7))
        out.append(Commit(
            id: "\(short)-\(row)",
            sha: short,
            title: raw.title,
            author: raw.author,
            age: shortAge(raw.date),
            branch: name,
            lane: laneOf[row],
            links: pending[row].map { GraphLink(row: $0.row, lane: laneOf[$0.row], via: $0.via) },
            isDefaultBranch: name == defaultBranch,
            isTip: heads[raw.sha] != nil,
            colorIndex: colorIndex(name)
        ))
    }
    return out
}

// The branch a merge commit brought in, read from its message:
// "Merge pull request #12 from user/feature-x", "Merge branch 'feature-x' into main",
// "Merge remote-tracking branch 'origin/feature-x'".
func mergedBranchName(_ title: String) -> String? {
    if let r = title.range(of: "Merge pull request #") {
        let rest = title[r.upperBound...]
        guard let from = rest.range(of: " from ") else { return nil }
        let ref = rest[from.upperBound...].split(separator: " ").first.map(String.init) ?? ""
        guard let slash = ref.firstIndex(of: "/") else { return ref.isEmpty ? nil : ref }
        let name = String(ref[ref.index(after: slash)...])
        return name.isEmpty ? nil : name
    }
    for prefix in ["Merge remote-tracking branch '", "Merge branch '"] {
        if let r = title.range(of: prefix) {
            let rest = title[r.upperBound...]
            guard let end = rest.firstIndex(of: "'") else { return nil }
            var name = String(rest[..<end])
            if prefix.hasPrefix("Merge remote"), let slash = name.firstIndex(of: "/") {
                name = String(name[name.index(after: slash)...])
            }
            return name.isEmpty ? nil : name
        }
    }
    return nil
}
