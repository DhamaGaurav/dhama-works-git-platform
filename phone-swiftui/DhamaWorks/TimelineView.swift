import SwiftUI

// Route to a branch's detail screen.
struct BranchRoute: Hashable {
    let repoID: String
    let branch: String
}

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

// Timeline: the lane graph in a window, with floating cards for the latest branches.
// The window sits between a haze over the title (top 130pt) and a haze over the bottom.
struct TimelineView: View {
    let repoID: String
    @EnvironmentObject private var app: AppState
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var offset: CGFloat = 0
    @State private var selected: Commit?

    private static let titleHeight: CGFloat = 130
    private static let windowHeight: CGFloat = 560
    private static let cardHeight: Double = 52
    private static let cardWidth: CGFloat = 170

    private let data = SampleData.timeline()

    var body: some View {
        let repo = app.repo(id: repoID)
        GeometryReader { geo in
            VStack(spacing: 0) {
                titleArea(repo: repo)
                    .frame(height: Self.titleHeight)
                    .background(.ultraThinMaterial)
                    .overlay(Pal.haze)

                window(width: geo.size.width - 16)
                    .padding(.horizontal, 8)

                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.ultraThinMaterial)
                    .overlay(Pal.haze)
            }
            .ignoresSafeArea(edges: [.top, .bottom])
        }
        .background(Pal.ground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: BranchRoute.self) { route in
            BranchDetailView(route: route)
        }
    }

    private func titleArea(repo: Repo?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                BackCircle { dismiss() }
                Text(repo.map { "\($0.owner)/\($0.name)" } ?? "")
                    .font(Type.mono(12))
                    .foregroundStyle(Pal.muted)
                    .lineLimit(1)
                Spacer()
            }
            Text("Timeline")
                .font(Type.text(30, .heavy))
                .tracking(-0.9)
                .foregroundStyle(Pal.ink)
            Text(subline)
                .font(Type.mono(12))
                .foregroundStyle(Pal.muted)
                .lineLimit(1)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 62)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var subline: String {
        if let selected {
            return "\(selected.sha) · \(selected.title)"
        }
        let branches = data.branches.count
        return "main · \(branches) branches"
    }

    // The graph window. Nodes and lines are drawn in one Canvas; cards sit on top, in the same scroll.
    private func window(width: CGFloat) -> some View {
        let commits = data.commits
        let maxLane = commits.map(\.lane).max() ?? 0
        let rowH = GraphGeometry.rowHeight
        let contentH = CGFloat(rowH) * CGFloat(commits.count) + CGFloat(rowH)
        let cardLeft = CGFloat(GraphGeometry.width(maxLane: maxLane)) + 18
        let placed = cards(cardLeft: cardLeft, width: width)

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Pal.card)

            ScrollView(.vertical, showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, _ in
                        drawGraph(&ctx, commits: commits, cardLeft: cardLeft)
                    }
                    .frame(width: width, height: contentH)

                    ForEach(placed) { place in
                        NavigationLink(value: BranchRoute(repoID: repoID, branch: place.branch.name)) {
                            branchCard(place.branch, width: width - cardLeft - 10)
                        }
                        .buttonStyle(.plain)
                        .offset(x: cardLeft, y: place.top)
                    }
                }
                .frame(width: width, height: contentH, alignment: .topLeading)
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        selectNearest(value.location, commits: commits)
                    }
                )
                .background(
                    GeometryReader { g in
                        Color.clear.preference(
                            key: ScrollOffsetKey.self,
                            value: -g.frame(in: .named("timelineScroll")).minY
                        )
                    }
                )
            }
            .coordinateSpace(name: "timelineScroll")
            .onPreferenceChange(ScrollOffsetKey.self) { offset = $0 }
        }
        .frame(width: width, height: Self.windowHeight)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Pal.windowLine, lineWidth: 1))
    }

    // Latest three branches, placed by the solver. A card is dropped when its node leaves the window.
    private func cards(cardLeft: CGFloat, width: CGFloat) -> [CardPlace] {
        let latest = data.branches.sorted { $0.tipRow < $1.tipRow }.prefix(3)
        let h = Self.cardHeight
        let targets = latest.map { GraphGeometry.y($0.tipRow) - h / 2 }
        let tops = CardLayout.tops(targets: targets, heights: latest.map { _ in h })
        var out: [CardPlace] = []
        for (i, branch) in latest.enumerated() {
            let nodeY = GraphGeometry.y(branch.tipRow)
            let visible = nodeY >= Double(offset) - 80 && nodeY <= Double(offset) + Double(Self.windowHeight) + 80
            guard visible else { continue }
            out.append(CardPlace(branch: branch, top: CGFloat(tops[i]), nodeY: nodeY))
        }
        return out
    }

    private func branchCard(_ branch: BranchInfo, width: CGFloat) -> some View {
        let color = branchColor(branchColorIndex(name: branch.name, isDefault: branch.isDefault))
        return HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 3) {
                Text(branch.name)
                    .font(Type.mono(12, .semibold))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(1)
                Text(branch.merged ? "Merged · \(branch.age)" : "Open · \(branch.age)")
                    .font(Type.text(11))
                    .foregroundStyle(Pal.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(width: width, height: Self.cardHeight, alignment: .leading)
        .card(radius: 14)
    }

    private func drawGraph(_ ctx: inout GraphicsContext, commits: [Commit], cardLeft: CGFloat) {
        let dark = scheme == .dark
        // Lines: straight in a lane, one S-bend where a link changes lane.
        for (row, c) in commits.enumerated() {
            let color = branchUIColor(branchColorIndex(name: c.branch, isDefault: c.isDefaultBranch), dark: dark)
            for link in c.links {
                let from = (x: GraphGeometry.x(c.lane), y: GraphGeometry.y(row))
                let to = (x: GraphGeometry.x(link.lane), y: GraphGeometry.y(link.row))
                var path = Path()
                path.move(to: CGPoint(x: from.x, y: from.y))
                let seg = GraphGeometry.segment(from: from, to: to)
                if seg.isStraight {
                    path.addLine(to: CGPoint(x: to.x, y: to.y))
                } else {
                    let bend = CGFloat(seg.bend)
                    path.addCurve(
                        to: CGPoint(x: to.x, y: to.y),
                        control1: CGPoint(x: from.x, y: from.y + bend),
                        control2: CGPoint(x: to.x, y: to.y - bend)
                    )
                }
                ctx.stroke(path, with: .color(color), lineWidth: 2)
            }
        }
        // Nodes. The tip of the default branch gets a ground ring.
        for (row, c) in commits.enumerated() {
            let isTip = row == 0
            let r = CGFloat(isTip ? GraphGeometry.tipRadius : GraphGeometry.nodeRadius)
            let cx = CGFloat(GraphGeometry.x(c.lane))
            let cy = CGFloat(GraphGeometry.y(row))
            let color = branchUIColor(branchColorIndex(name: c.branch, isDefault: c.isDefaultBranch), dark: dark)
            let node = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            ctx.fill(node, with: .color(color))
            if isTip {
                let ground = dark ? UIColor(hex: 0x17120F) : UIColor(hex: 0xFBF5EC)
                ctx.stroke(node, with: .color(Color(uiColor: ground)), lineWidth: 2)
            }
        }
    }

    // Tapping a node selects its commit. Taps further than 14pt from any node do nothing.
    private func selectNearest(_ point: CGPoint, commits: [Commit]) {
        var best: (commit: Commit, dist: CGFloat)?
        for (row, c) in commits.enumerated() {
            let dx = CGFloat(GraphGeometry.x(c.lane)) - point.x
            let dy = CGFloat(GraphGeometry.y(row)) - point.y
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
    let top: CGFloat
    let nodeY: Double
}
