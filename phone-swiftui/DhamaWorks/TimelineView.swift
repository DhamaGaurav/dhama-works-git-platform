import SwiftUI

// Timeline: one lane graph on the left, commit rows beside it. Newest at the top.
struct TimelineView: View {
    let id: String
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var commits: [Commit] = []
    @State private var error: String?
    @State private var loading = true
    @State private var confirmRemove = false

    private let rowH = GraphLayout.rowH

    var body: some View {
        Group {
            if let error, commits.isEmpty {
                VStack(spacing: 14) {
                    Text(error)
                        .font(.system(size: 14))
                        .foregroundStyle(Pal.warn)
                        .multilineTextAlignment(.center)
                    Button("Try again") { Task { await load() } }
                        .buttonStyle(.borderedProminent)
                }
                .padding(24)
            } else if loading && commits.isEmpty {
                Text("Loading commits…")
                    .font(.system(size: 14))
                    .foregroundStyle(Pal.muted)
            } else if commits.isEmpty {
                Text("No commits to show yet.")
                    .font(.system(size: 14))
                    .foregroundStyle(Pal.muted)
            } else {
                timeline
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Pal.ground.ignoresSafeArea())
        .safeAreaInset(edge: .top) { topBar }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Remove this repo?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                RepoStore.remove(id)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It stays on the service; it only leaves this list.")
        }
        .task(id: id) { await load() }
        .refreshable { await load() }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            BackCircle { dismiss() }
            Text(name.isEmpty ? "Loading…" : name)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Pal.muted)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
            Button("Remove") { confirmRemove = true }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Pal.crit)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Pal.ground)
    }

    private var timeline: some View {
        let dark = colorScheme == .dark
        let width = GraphLayout.width(commits)
        let graphWidth = width + 8
        let height = rowH * CGFloat(commits.count)
        return ScrollView {
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    drawGraph(ctx, dark: dark)
                }
                .frame(width: width, height: height)

                VStack(spacing: 0) {
                    ForEach(commits) { commit in
                        row(commit)
                            .frame(height: rowH)
                    }
                }
                .padding(.leading, graphWidth)
            }
            .frame(height: height)
            .padding(.bottom, 120)
        }
    }

    private func row(_ commit: Commit) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(commit.title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(1)
                Text("\(commit.sha) · \(commit.author) · \(commit.age)")
                    .font(.system(size: 12))
                    .foregroundStyle(Pal.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(commit.branch)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Pal.muted)
                .lineLimit(1)
                .frame(maxWidth: 120, alignment: .leading)
                .padding(.leading, 9)
                .overlay(alignment: .leading) {
                    Rectangle().fill(laneColor(commit.lane)).frame(width: 3)
                }
        }
        .padding(.trailing, 24)
    }

    // Lane geometry is the same as the Expo app's layout.ts.
    private func drawGraph(_ ctx: GraphicsContext, dark: Bool) {
        for (row, commit) in commits.enumerated() {
            for link in commit.links {
                let x1 = GraphLayout.x(commit.lane), y1 = GraphLayout.y(row)
                let x2 = GraphLayout.x(link.lane), y2 = GraphLayout.y(link.row)
                var path = Path()
                path.move(to: CGPoint(x: x1, y: y1))
                if x1 == x2 {
                    path.addLine(to: CGPoint(x: x2, y: y2))
                } else {
                    let bend = min(GraphLayout.bendMax, (y2 - y1) * 0.4)
                    path.addCurve(
                        to: CGPoint(x: x2, y: y2),
                        control1: CGPoint(x: x1, y: y1 + bend),
                        control2: CGPoint(x: x2, y: y2 - bend)
                    )
                }
                ctx.stroke(path, with: .color(laneUIColor(commit.lane, dark: dark)), lineWidth: 2)
            }
        }
        for (row, commit) in commits.enumerated() {
            let isTip = row == 0
            let r = isTip ? GraphLayout.tipR : GraphLayout.nodeR
            let center = CGPoint(x: GraphLayout.x(commit.lane), y: GraphLayout.y(row))
            let circle = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            ctx.fill(circle, with: .color(laneUIColor(commit.lane, dark: dark)))
            if isTip {
                let ground = dark ? Color(uiColor: UIColor(hex: 0x17120F)) : Color(uiColor: UIColor(hex: 0xFBF5EC))
                ctx.stroke(circle, with: .color(ground), lineWidth: 2)
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            let result = try await RepoStore.timeline(id)
            name = result.name
            commits = result.commits
            error = nil
        } catch {
            self.error = messageOf(error)
        }
    }
}

enum GraphLayout {
    static let rowH: CGFloat = 56
    static let nodeR: CGFloat = 4.5
    static let tipR: CGFloat = 6
    static let bendMax: CGFloat = 26

    static func x(_ lane: Int) -> CGFloat { 17 + 20 * CGFloat(lane) }
    static func y(_ row: Int) -> CGFloat { rowH * CGFloat(row) + rowH / 2 }

    static func width(_ commits: [Commit]) -> CGFloat {
        let maxLane = commits.map(\.lane).max() ?? 0
        return x(maxLane) + 17
    }
}
