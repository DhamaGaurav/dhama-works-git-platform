import SwiftUI

// Route to a branch's detail screen.
struct BranchRoute: Hashable {
    let repoID: String
    let branch: String
}

// Timeline: the real lane graph, with floating cards for the latest branches. The graph is drawn
// across the whole screen. Inside the white window it scrolls and the cards and elbow lines sit
// beside their branch tips; above and below the window the same graph shows through the haze bands.
struct TimelineView: View {
    let repoID: String
    @EnvironmentObject private var app: AppState
    @Environment(\.colorScheme) private var scheme
    @State private var scroll: CGFloat = 0
    @State private var dragStart: CGFloat?
    @State private var selected: Commit?
    // Three card slots. A node tap puts its branch in the next slot: slot 1, then 2, then 3, then 1.
    @State private var slots: [BranchInfo?] = [nil, nil, nil]
    @State private var nextSlot = 0

    static let titleHeight: CGFloat = 130     // title row above the window
    static let bottomReserve: CGFloat = 110   // room for the tab bar and its haze below the window
    static let cardHeight: CGFloat = 76
    static let inset: CGFloat = 8
    static let corner: CGFloat = 20

    var body: some View {
        let repo = app.repo(id: repoID)
        let data = app.timeline(forRepo: repoID)
        GeometryReader { geo in
            let winW = geo.size.width - 2 * Self.inset
            let winH = max(300, geo.size.height - Self.titleHeight - Self.bottomReserve)
            ZStack(alignment: .topLeading) {
                if let data {
                    scene(data, size: geo.size, winW: winW, winH: winH)
                }

                VStack(spacing: 0) {
                    titleArea(data: data)
                        .frame(height: Self.titleHeight)
                        .background {
                            // Top haze: the blurred band above the window, strongest at the top edge
                            // and fading toward the window, so the branches look hazy as they leave it.
                            Self.haze(from: .top)
                        }

                    Group {
                        if let data {
                            windowCards(data, width: winW, height: winH)
                        } else {
                            windowMessage(app.timelineError(forRepo: repoID) ?? "Loading commits…", height: winH)
                        }
                    }
                    .padding(.horizontal, Self.inset)

                    Spacer(minLength: 0)
                }
                .overlay(alignment: .bottom) {
                    // Bottom haze under the tab bar (design: bottom 690–844).
                    ZStack(alignment: .bottom) {
                        Self.haze(from: .bottom)
                            .frame(height: Self.bottomReserve + 40)
                        TabBar(current: .repos)
                    }
                    .frame(maxWidth: .infinity, alignment: .bottom)
                    .ignoresSafeArea(edges: .bottom)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .background(Pal.ground.ignoresSafeArea())
        .navigationTitle(repo.map { "\($0.owner)/\($0.name)" } ?? "Timeline")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: BranchRoute.self) { route in
            BranchDetailView(route: route)
        }
        .task { await app.loadTimelineIfNeeded(forRepo: repoID) }
    }

    // A blurred, tinted band that fades out toward the window. Branches under it look hazy.
    @ViewBuilder
    static func haze(from edge: VerticalEdge) -> some View {
        let fade: [Color] = edge == .top ? [.black, .black.opacity(0.5)] : [.black.opacity(0.5), .black]
        ZStack {
            Rectangle().fill(.thickMaterial)
            Pal.haze
            Pal.haze
        }
        .mask(LinearGradient(colors: fade, startPoint: .top, endPoint: .bottom))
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

    private func windowMessage(_ text: String, height: CGFloat) -> some View {
        VStack(spacing: 16) {
            Text(text)
                .font(Type.text(14))
                .foregroundStyle(Pal.muted)
                .multilineTextAlignment(.center)
            // A failed load can be retried without leaving the screen.
            PillButton(title: "Try again") {
                Task { await app.loadTimelineIfNeeded(forRepo: repoID) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(24)
        .frame(height: height)
            .background(Pal.card, in: RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Self.corner, style: .continuous).stroke(Pal.windowLine, lineWidth: 1))
    }

    // MARK: Layout helpers

    private func cardLeftX(_ data: RepoTimeline) -> CGFloat {
        let maxLane = data.commits.map(\.lane).max() ?? 0
        // Cards sit in a fixed column at x 200 (or right of the graph, if it is wider).
        return max(200, CGFloat(GraphGeometry.width(maxLane: maxLane)) + 18)
    }

    private func clampedOffset(_ data: RepoTimeline, winH: CGFloat) -> CGFloat {
        let contentH = CGFloat(GraphGeometry.rowHeight) * CGFloat(data.commits.count)
        return min(max(scroll, 0), max(0, contentH - winH))
    }

    // MARK: Drawing

    // One canvas for the whole screen. The graph is drawn everywhere first, then the white window is
    // laid over the middle and the graph and connectors are drawn again, clipped to the window.
    private func scene(_ data: RepoTimeline, size: CGSize, winW: CGFloat, winH: CGFloat) -> some View {
        let commits = data.commits
        let cardLeft = cardLeftX(data)
        let off = clampedOffset(data, winH: winH)
        let cards = placements(data, cardLeft: cardLeft, offset: off, winH: winH)
        let originX = Self.inset
        let originY = Self.titleHeight
        return Canvas { ctx, _ in
            var screen = ctx
            screen.translateBy(x: originX, y: originY)
            drawGraph(&screen, commits: commits, offset: off, yRange: -originY...(size.height - originY))

            let window = Path(roundedRect: CGRect(x: 0, y: 0, width: winW, height: winH), cornerRadius: Self.corner)
            screen.fill(window, with: .color(Pal.card))

            var inner = screen
            inner.clip(to: window)
            drawGraph(&inner, commits: commits, offset: off, yRange: 0...winH)
            drawConnectors(&inner, cards: cards, cardLeft: cardLeft, commits: commits)

            screen.stroke(window, with: .color(Pal.windowLine), lineWidth: 1)
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    // The branch cards and the gestures for scrolling and selecting, laid over the window.
    private func windowCards(_ data: RepoTimeline, width: CGFloat, height: CGFloat) -> some View {
        let commits = data.commits
        let cardLeft = cardLeftX(data)
        let contentH = CGFloat(GraphGeometry.rowHeight) * CGFloat(commits.count)
        let off = clampedOffset(data, winH: height)
        let cards = placements(data, cardLeft: cardLeft, offset: off, winH: height)

        return ZStack(alignment: .topLeading) {
            // Cards move one after another: each starts its spring a little after the one above it.
            ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                NavigationLink(value: BranchRoute(repoID: repoID, branch: card.branch.name)) {
                    branchCard(card, width: width - cardLeft - 10)
                }
                .buttonStyle(.plain)
                .offset(x: cardLeft, y: card.top)
                .animation(
                    .spring(response: 0.45, dampingFraction: 0.8).delay(Double(index) * 0.07),
                    value: card.top
                )
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .overlay(alignment: .bottom) {
            // At the bottom of the chart: offer the next standard page of commits.
            if data.hasMore && off >= maxScroll(contentH: contentH, winH: height) - 1 {
                fetchMore()
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 4)
                .onChanged { value in
                    if dragStart == nil { dragStart = scroll }
                    scroll = min(max((dragStart ?? 0) - value.translation.height, 0), maxScroll(contentH: contentH, winH: height))
                }
                .onEnded { _ in dragStart = nil }
        )
        .simultaneousGesture(
            SpatialTapGesture().onEnded { value in
                selectNearest(value.location, data: data, offset: off)
            }
        )
    }

    private func fetchMore() -> some View {
        VStack(spacing: 8) {
            if let message = app.moreError(forRepo: repoID) {
                Text(message)
                    .font(Type.text(12))
                    .foregroundStyle(Pal.warn)
                    .multilineTextAlignment(.center)
            }
            if app.isLoadingMore(forRepo: repoID) {
                Text("Loading more commits…")
                    .font(Type.text(13))
                    .foregroundStyle(Pal.muted)
            } else {
                PillButton(title: "Fetch more") {
                    Task { await app.loadMore(forRepo: repoID) }
                }
            }
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(Pal.card.opacity(0.92))
    }

    private func maxScroll(contentH: CGFloat, winH: CGFloat) -> CGFloat {
        max(0, contentH - winH)
    }

    // The latest non-default branches (up to three), placed beside their tips inside the window.
    private func placements(_ data: RepoTimeline, cardLeft: CGFloat, offset: CGFloat, winH: CGFloat) -> [CardPlace] {
        let h = Self.cardHeight
        let rowH = CGFloat(GraphGeometry.rowHeight)
        // Up to three branches whose tips are in view get cards. The cards are then spread by CardLayout
        // (they spring apart and are pulled back toward their tips), so as you scroll, new tips bring
        // their cards in and the rest are re-spaced.
        func inView(_ b: BranchInfo) -> Bool {
            let y = CGFloat(GraphGeometry.y(b.tipRow)) - offset
            return y > -rowH && y < winH + rowH
        }
        // Cards sit on the nodes that are on screen. A slot whose node has scrolled off moves to a branch
        // that is on screen, and free room is filled with the branches whose tips are in view.
        let placed = slots.compactMap { $0 }.filter(inView)
        var items = placed
        for b in data.branches.filter({ !$0.isDefault }).sorted(by: { $0.tipRow < $1.tipRow }).filter(inView)
        where items.count < 3 && !items.contains(where: { $0.name == b.name }) {
            items.append(b)
        }
        items.sort { $0.tipRow < $1.tipRow }
        let nodeYs = items.map { CGFloat(GraphGeometry.y($0.tipRow)) - offset }
        let lo = Self.inset, hi = winH - h - Self.inset
        let gap = CGFloat(12)
        // CardLayout springs the cards apart and pulls them toward their tips. Its result is then kept
        // inside the window without losing the spacing: push up from the bottom, then down from the top.
        var tops = CardLayout.tops(targets: nodeYs.map { Double($0 - h / 2) }, heights: items.map { _ in Double(h) }, gap: Double(gap)).map { CGFloat($0) }
        if !tops.isEmpty {
            tops[tops.count - 1] = min(tops[tops.count - 1], hi)
            for i in stride(from: tops.count - 2, through: 0, by: -1) {
                tops[i] = min(tops[i], tops[i + 1] - h - gap)
            }
            tops[0] = max(tops[0], lo)
            for i in 1..<max(1, tops.count) {
                tops[i] = max(tops[i], tops[i - 1] + h + gap)
            }
        }
        var out: [CardPlace] = []
        for (i, branch) in items.enumerated() {
            let ny = nodeYs[i]
            let lane = data.commits.indices.contains(branch.tipRow) ? data.commits[branch.tipRow].lane : 0
            let author = data.commits.indices.contains(branch.tipRow) ? data.commits[branch.tipRow].author : ""
            out.append(CardPlace(
                branch: branch,
                author: author,
                top: tops[i],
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
            HStack(alignment: .top, spacing: 6) {
                // The full branch name, on up to two lines.
                Text(branch.name)
                    .font(Type.mono(12, .semibold))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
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

    // Lines and nodes. `offset` is the scroll position; `yRange` is the band of window y values to draw,
    // so the same code draws the window's rows and the rows above and below it.
    private func drawGraph(_ ctx: inout GraphicsContext, commits: [Commit], offset: CGFloat, yRange: ClosedRange<CGFloat>) {
        let dark = scheme == .dark
        let rowH = CGFloat(GraphGeometry.rowHeight)
        let first = max(0, Int((yRange.lowerBound + offset) / rowH) - 2)
        let last = min(commits.count - 1, Int((yRange.upperBound + offset) / rowH) + 2)
        guard first <= last else { return }
        // Lines: every link that crosses the drawn band, even when its start row is above or below it.
        // (A link can run from a row far above to one far below, so only drawing the rows in view loses it.)
        for row in 0..<commits.count {
            let c = commits[row]
            let color = branchUIColor(c.colorIndex, dark: dark)
            for link in c.links {
                let fx = CGFloat(GraphGeometry.x(c.lane))
                let fy = CGFloat(GraphGeometry.y(row)) - offset
                let vx = CGFloat(GraphGeometry.x(link.via))
                let tx = CGFloat(GraphGeometry.x(link.lane))
                let ty = CGFloat(GraphGeometry.y(link.row)) - offset
                if max(fy, ty) < yRange.lowerBound - rowH || min(fy, ty) > yRange.upperBound + rowH { continue }
                // Web edgePath: straight down the `via` lane, with a short S-bend at whichever end
                // sits in a different lane.
                let b = CGFloat(GraphGeometry.bend(dy: Double(ty - fy)))
                var path = Path()
                path.move(to: CGPoint(x: fx, y: fy))
                if fx == vx {
                    path.addLine(to: CGPoint(x: vx, y: fy + b))
                } else {
                    path.addCurve(to: CGPoint(x: vx, y: fy + b),
                                  control1: CGPoint(x: fx, y: fy + b / 2),
                                  control2: CGPoint(x: vx, y: fy + b / 2))
                }
                path.addLine(to: CGPoint(x: vx, y: ty - b))
                if vx == tx {
                    path.addLine(to: CGPoint(x: tx, y: ty))
                } else {
                    path.addCurve(to: CGPoint(x: tx, y: ty),
                                  control1: CGPoint(x: vx, y: ty - b / 2),
                                  control2: CGPoint(x: tx, y: ty - b / 2))
                }
                ctx.stroke(path, with: .color(color), lineWidth: 2)
            }
        }
        for row in first...last {
            let c = commits[row]
            let isTip = row == 0 || c.isTip
            let r = CGFloat(isTip ? GraphGeometry.tipRadius : GraphGeometry.nodeRadius)
            let cx = CGFloat(GraphGeometry.x(c.lane))
            let cy = CGFloat(GraphGeometry.y(row)) - offset
            let color = branchUIColor(c.colorIndex, dark: dark)
            let node = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            ctx.fill(node, with: .color(color))
            if isTip {
                let ground = dark ? UIColor(hex: 0x17120F) : UIColor(hex: 0xFBF5EC)
                ctx.stroke(node, with: .color(Color(uiColor: ground)), lineWidth: 2)
            }
        }
    }

    // Elbow line from each card's branch tip to the card's left edge.
    private func drawConnectors(_ ctx: inout GraphicsContext, cards: [CardPlace], cardLeft: CGFloat, commits: [Commit]) {
        for card in cards {
            // Same colour as the branch's tip dot (buildCommits picks it per repo).
            let tipRow = card.branch.tipRow
            let index = commits.indices.contains(tipRow) && commits[tipRow].branch == card.branch.name
                ? commits[tipRow].colorIndex
                : branchColorIndex(name: card.branch.name, isDefault: false)
            let color = branchUIColor(index, dark: scheme == .dark)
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
    private func selectNearest(_ point: CGPoint, data: RepoTimeline, offset: CGFloat) {
        var best: (commit: Commit, row: Int, dist: CGFloat)?
        for (row, c) in data.commits.enumerated() {
            let dx = CGFloat(GraphGeometry.x(c.lane)) - point.x
            let dy = CGFloat(GraphGeometry.y(row)) - offset - point.y
            let dist = (dx * dx + dy * dy).squareRoot()
            if dist < 14, best == nil || dist < best!.dist {
                best = (c, row, dist)
            }
        }
        if let best { pin(best.commit, row: best.row, data: data) }
    }

    // A tapped node takes the next card slot. Empty slots first take the branches nearest the node,
    // so a section with no cards gets all three.
    private func pin(_ commit: Commit, row: Int, data: RepoTimeline) {
        selected = commit
        let own: BranchInfo
        if commit.isDefaultBranch {
            // A node on the default branch has no card of its own: the branch nearest it takes the slot.
            guard let near = data.branches
                .filter({ !$0.isDefault })
                .min(by: { abs($0.tipRow - row) < abs($1.tipRow - row) }) else { return }
            own = BranchInfo(name: near.name, isDefault: false, merged: near.merged, tipRow: row, age: near.age)
        } else {
            own = data.branches.first(where: { $0.name == commit.branch && !$0.isDefault })
                ?? BranchInfo(name: commit.branch, isDefault: false, merged: true, tipRow: row, age: commit.age)
        }
        for i in slots.indices where slots[i]?.name == own.name { slots[i] = nil }
        var nearby = data.branches
            .filter { branch in !branch.isDefault && branch.name != own.name && !slots.contains(where: { $0?.name == branch.name }) }
            .sorted { abs($0.tipRow - row) < abs($1.tipRow - row) }
            .makeIterator()
        for i in slots.indices where slots[i] == nil {
            if let b = nearby.next() {
                slots[i] = BranchInfo(name: b.name, isDefault: false, merged: b.merged, tipRow: b.tipRow, age: b.age)
            }
        }
        slots[nextSlot] = BranchInfo(name: own.name, isDefault: false, merged: own.merged, tipRow: row, age: own.age)
        nextSlot = (nextSlot + 1) % 3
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
