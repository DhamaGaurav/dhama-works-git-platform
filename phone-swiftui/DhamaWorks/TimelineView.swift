import SwiftUI

// Route to a branch's detail screen.
struct BranchRoute: Hashable {
    let repoID: String
    let branch: String
}

// Timeline: the real lane graph in a window, with floating cards for the latest branches. Each card
// sits beside its branch tip and is joined to it by an elbow line. The graph scrolls inside the
// window; the cards and lines stay inside it.
struct TimelineView: View {
    let repoID: String
    @EnvironmentObject private var app: AppState
    @Environment(\.colorScheme) private var scheme
    @State private var scroll: CGFloat = 0
    @State private var dragStart: CGFloat?
    @State private var selected: Commit?

    static let titleHeight: CGFloat = 130
    static let windowHeight: CGFloat = 560
    static let cardHeight: CGFloat = 76
    static let inset: CGFloat = 8

    var body: some View {
        let repo = app.repo(id: repoID)
        let data = app.timeline(forRepo: repoID)
        GeometryReader { geo in
            VStack(spacing: 0) {
                titleArea(data: data)
                    .frame(height: Self.titleHeight)
                    .background {
                        // Top haze: the blurred band above the window (design: top 0–130).
                        Rectangle().fill(.ultraThinMaterial).overlay(Pal.haze)
                    }

                Group {
                    if let data {
                        window(data, width: geo.size.width - 2 * Self.inset)
                    } else {
                        windowMessage(app.timelineError(forRepo: repoID) ?? "Loading commits…")
                    }
                }
                .padding(.horizontal, Self.inset)

                Spacer(minLength: 0)
            }
            .overlay(alignment: .bottom) {
                // Bottom haze under the tab bar (design: bottom 690–844).
                ZStack(alignment: .bottom) {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .overlay(Pal.haze)
                        .frame(height: 130)
                    TabBar(current: .repos)
                }
                .frame(maxWidth: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .background(Pal.ground.ignoresSafeArea())
        .navigationTitle(repo.map { "\($0.owner)/\($0.name)" } ?? "Timeline")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: BranchRoute.self) { route in
            BranchDetailView(route: route)
        }
        .task { await app.loadTimelineIfNeeded(forRepo: repoID) }
    }

    // Title row (design): "Timeline" on the left, the branch count as a chip on the right.
    // The navigation bar above carries the repo name and the back button.
    private func titleArea(data: RepoTimeline?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text("Timeline")
                    .font(Type.text(30, .heavy))
                    .tracking(-0.9)
                    .foregroundStyle(Pal.ink)
                Spacer()
                Text("\(data?.branches.count ?? 0) branches")
                    .font(Type.text(12, .bold))
                    .foregroundStyle(Pal.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Pal.card, in: Capsule())
                    .overlay(Capsule().stroke(Pal.line, lineWidth: 1))
            }
            if let selected {
                Text("\(selected.sha) · \(selected.title)")
                    .font(Type.mono(12))
                    .foregroundStyle(Pal.muted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func windowMessage(_ text: String) -> some View {
        Text(text)
            .font(Type.text(14))
            .foregroundStyle(Pal.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(24)
            .frame(height: Self.windowHeight)
            .background(Pal.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Pal.windowLine, lineWidth: 1))
    }

    private func window(_ data: RepoTimeline, width: CGFloat) -> some View {
        let commits = data.commits
        let rowH = CGFloat(GraphGeometry.rowHeight)
        let maxLane = commits.map(\.lane).max() ?? 0
        // Cards sit in a fixed column at x 200 (or right of the graph, if it is wider).
        let cardLeft = max(200, CGFloat(GraphGeometry.width(maxLane: maxLane)) + 18)
        let contentH = rowH * CGFloat(commits.count)
        let off = min(max(scroll, 0), max(0, contentH - Self.windowHeight))
        let cards = placements(data, cardLeft: cardLeft, offset: off)

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Pal.card)

            Canvas { ctx, _ in
                drawGraph(&ctx, commits: commits, offset: off)
                drawConnectors(&ctx, cards: cards, cardLeft: cardLeft)
            }

            ForEach(cards) { card in
                NavigationLink(value: BranchRoute(repoID: repoID, branch: card.branch.name)) {
                    branchCard(card, width: width - cardLeft - 10)
                }
                .buttonStyle(.plain)
                .offset(x: cardLeft, y: card.top)
            }
        }
        .frame(width: width, height: Self.windowHeight)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Pal.windowLine, lineWidth: 1))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    if dragStart == nil { dragStart = scroll }
                    scroll = min(max((dragStart ?? 0) - value.translation.height, 0), maxScroll(contentH: contentH))
                }
                .onEnded { _ in dragStart = nil }
        )
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                selectNearest(value.location, commits: commits, offset: off)
            }
        )
    }

    private func maxScroll(contentH: CGFloat) -> CGFloat {
        max(0, contentH - Self.windowHeight)
    }

    // The latest non-default branches (up to three), placed beside their tips inside the window.
    private func placements(_ data: RepoTimeline, cardLeft: CGFloat, offset: CGFloat) -> [CardPlace] {
        let items = data.branches
            .filter { !$0.isDefault }
            .sorted { $0.tipRow < $1.tipRow }
            .prefix(3)
        let h = Self.cardHeight
        let rowH = CGFloat(GraphGeometry.rowHeight)
        let nodeYs = items.map { CGFloat(GraphGeometry.y($0.tipRow)) - offset }
        let tops = CardLayout.tops(targets: nodeYs.map { Double($0 - h / 2) }, heights: items.map { _ in Double(h) })
        let lo = Self.inset, hi = Self.windowHeight - h - Self.inset
        var out: [CardPlace] = []
        for (i, branch) in items.enumerated() {
            let ny = nodeYs[i]
            guard ny > -rowH, ny < Self.windowHeight + rowH else { continue }
            let lane = data.commits.indices.contains(branch.tipRow) ? data.commits[branch.tipRow].lane : 0
            let author = data.commits.indices.contains(branch.tipRow) ? data.commits[branch.tipRow].author : ""
            out.append(CardPlace(
                branch: branch,
                author: author,
                top: min(max(CGFloat(tops[i]), lo), hi),
                nodeX: CGFloat(GraphGeometry.x(lane)),
                nodeY: ny
            ))
        }
        return out
    }

    // Design card: branch name, status pill, state and age, and the tip commit's author.
    private func branchCard(_ card: CardPlace, width: CGFloat) -> some View {
        let branch = card.branch
        let pill: (text: String, ink: Color, bg: Color) = branch.merged
            ? ("Merged", Pal.accent, Pal.accent.opacity(0.14))
            : ("Open", Pal.good, Pal.good.opacity(0.14))
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(branch.name)
                    .font(Type.mono(12, .semibold))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(pill.text)
                    .font(Type.text(9, .bold))
                    .foregroundStyle(pill.ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(pill.bg, in: Capsule())
            }
            Text("\(branch.merged ? "Merged" : "Open") · \(branch.age)")
                .font(Type.text(11))
                .foregroundStyle(Pal.muted)
                .lineLimit(1)
            if !card.author.isEmpty {
                Text(card.author)
                    .font(Type.text(11))
                    .foregroundStyle(Pal.muted)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(width: width, height: Self.cardHeight, alignment: .topLeading)
        .card(radius: 16)
    }

    // Lines and nodes, drawn at the scroll offset.
    private func drawGraph(_ ctx: inout GraphicsContext, commits: [Commit], offset: CGFloat) {
        let dark = scheme == .dark
        let rowH = CGFloat(GraphGeometry.rowHeight)
        let first = max(0, Int((offset - rowH) / rowH))
        let last = min(commits.count - 1, Int((offset + Self.windowHeight + rowH) / rowH))
        guard first <= last else { return }
        for row in first...last {
            let c = commits[row]
            let color = branchUIColor(branchColorIndex(name: c.branch, isDefault: c.isDefaultBranch), dark: dark)
            for link in c.links {
                let fx = CGFloat(GraphGeometry.x(c.lane))
                let fy = CGFloat(GraphGeometry.y(row)) - offset
                let tx = CGFloat(GraphGeometry.x(link.lane))
                let ty = CGFloat(GraphGeometry.y(link.row)) - offset
                var path = Path()
                path.move(to: CGPoint(x: fx, y: fy))
                let seg = GraphGeometry.segment(from: (Double(fx), Double(fy)), to: (Double(tx), Double(ty)))
                if seg.isStraight {
                    path.addLine(to: CGPoint(x: tx, y: ty))
                } else {
                    let bend = CGFloat(seg.bend)
                    path.addCurve(to: CGPoint(x: tx, y: ty),
                                  control1: CGPoint(x: fx, y: fy + bend),
                                  control2: CGPoint(x: tx, y: ty - bend))
                }
                ctx.stroke(path, with: .color(color), lineWidth: 2)
            }
        }
        for row in first...last {
            let c = commits[row]
            let isTip = row == 0
            let r = CGFloat(isTip ? GraphGeometry.tipRadius : GraphGeometry.nodeRadius)
            let cx = CGFloat(GraphGeometry.x(c.lane))
            let cy = CGFloat(GraphGeometry.y(row)) - offset
            let color = branchUIColor(branchColorIndex(name: c.branch, isDefault: c.isDefaultBranch), dark: dark)
            let node = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            ctx.fill(node, with: .color(color))
            if isTip {
                let ground = dark ? UIColor(hex: 0x17120F) : UIColor(hex: 0xFBF5EC)
                ctx.stroke(node, with: .color(Color(uiColor: ground)), lineWidth: 2)
            }
        }
    }

    // Elbow line from each card's branch tip to the card's left edge.
    private func drawConnectors(_ ctx: inout GraphicsContext, cards: [CardPlace], cardLeft: CGFloat) {
        for card in cards {
            let color = branchUIColor(branchColorIndex(name: card.branch.name, isDefault: false), dark: scheme == .dark)
            let cy = card.top + Self.cardHeight / 2
            let startX = card.nodeX + 8
            let elbowX = min(cardLeft - 10, startX + 10)
            var path = Path()
            path.move(to: CGPoint(x: startX, y: card.nodeY))
            path.addLine(to: CGPoint(x: elbowX, y: card.nodeY))
            path.addLine(to: CGPoint(x: elbowX, y: cy))
            path.addLine(to: CGPoint(x: cardLeft - 2, y: cy))
            ctx.stroke(path, with: .color(color.opacity(0.45)), lineWidth: 1)
        }
    }

    // Tapping a node selects its commit. Taps further than 14pt from any node do nothing.
    private func selectNearest(_ point: CGPoint, commits: [Commit], offset: CGFloat) {
        var best: (commit: Commit, dist: CGFloat)?
        for (row, c) in commits.enumerated() {
            let dx = CGFloat(GraphGeometry.x(c.lane)) - point.x
            let dy = CGFloat(GraphGeometry.y(row)) - offset - point.y
            let dist = (dx * dx + dy * dy).squareRoot()
            if dist < 14, best == nil || dist < best!.dist {
                best = (c, dist)
            }
        }
        if let best { selected = best.commit }
    }
}

private struct CardPlace: Identifiable {
    var id: String { branch.name }
    let branch: BranchInfo
    let author: String
    let top: CGFloat
    let nodeX: CGFloat
    let nodeY: CGFloat
}
