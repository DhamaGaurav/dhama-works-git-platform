import Foundation

// Pure logic for the timeline: colour hashing, lane geometry and card placement.
// No UI imports, so it can be unit tested (see GraphLogicTests).

// The web app's nameHash: h = h × 31 + UTF-16 code unit, kept to 32 bits.
func branchNameHash(_ name: String) -> UInt32 {
    var h: UInt32 = 0
    for unit in name.utf16 { h = h &* 31 &+ UInt32(unit) }
    return h
}

// Stable colour index per branch name. The default branch is always index 0.
// Other branches are 1...9, so a branch keeps its colour between launches.
// (Commits carry a per-repo colorIndex from buildCommits, which also keeps two branches from sharing one.)
func branchColorIndex(name: String, isDefault: Bool) -> Int {
    if isDefault { return 0 }
    return Int(branchNameHash(name) % 9) + 1
}

// Web app geometry: lane x = 17 + 20 × lane, node radius 4.5 (tip 6), S-bend height min(26, dy × 0.4).
enum GraphGeometry {
    static let rowHeight: Double = 56
    static let spacing: Double = 20
    static let nodeRadius: Double = 4.5
    static let tipRadius: Double = 6
    static let bendMax: Double = 26

    static func x(_ lane: Int) -> Double { 17 + spacing * Double(lane) }
    static func y(_ row: Int) -> Double { rowHeight * Double(row) + rowHeight / 2 }

    static func width(maxLane: Int) -> Double { x(maxLane) + 17 }

    // Height of the S-bend at each end of a line (web edgePath).
    static func bend(dy: Double) -> Double { min(bendMax, dy * 0.4) }
}

// Places floating branch cards beside their nodes without overlap.
// Each card is pulled toward its node's y. Cards keep at least `gap` between them.
// Solved with pool-adjacent-violators on u_i = target_i − offset_i, where offset_i = Σ_{j<i}(h_j + gap).
enum CardLayout {
    static func tops(targets: [Double], heights: [Double], gap: Double = 12) -> [Double] {
        precondition(targets.count == heights.count)
        let n = targets.count
        if n == 0 { return [] }

        // Order cards by their target, keeping the original index.
        let order = targets.indices.sorted { targets[$0] < targets[$1] }
        var offsets = [Double](repeating: 0, count: n)
        var running = 0.0
        for k in 0..<n {
            offsets[k] = running
            running += heights[order[k]] + gap
        }
        // u_k = target − offset; enforce non-decreasing u by pooling violators.
        var blocks: [(sum: Double, count: Int)] = []
        for k in 0..<n {
            let u = targets[order[k]] - offsets[k]
            blocks.append((u, 1))
            while blocks.count > 1 {
                let last = blocks[blocks.count - 1]
                let prev = blocks[blocks.count - 2]
                if prev.sum / Double(prev.count) <= last.sum / Double(last.count) { break }
                blocks.removeLast(2)
                blocks.append((prev.sum + last.sum, prev.count + last.count))
            }
        }
        var result = [Double](repeating: 0, count: n)
        var k = 0
        for block in blocks {
            let u = block.sum / Double(block.count)
            for _ in 0..<block.count {
                result[order[k]] = u + offsets[k]
                k += 1
            }
        }
        return result
    }
}

// Validates a GitHub token by its shape only. The token itself is checked by GitHub on use.
enum TokenFormat {
    static func looksRight(_ token: String) -> Bool {
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.hasPrefix("github_pat_") && t.count >= 40
    }

    static func lastFour(_ token: String) -> String {
        String(token.trimmingCharacters(in: .whitespacesAndNewlines).suffix(4))
    }
}
