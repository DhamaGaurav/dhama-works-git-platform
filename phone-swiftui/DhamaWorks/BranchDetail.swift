import SwiftUI

// One branch: its commits (collapsed to the latest few), a stats card, the pull request, and a footer.
struct BranchDetailView: View {
    let route: BranchRoute
    @Environment(\.dismiss) private var dismiss
    @State private var showAll = false

    @EnvironmentObject private var app: AppState
    private var data: RepoTimeline {
        app.timeline(forRepo: route.repoID) ?? RepoTimeline(commits: [], branches: [], sparkline: [])
    }
    private static let collapsedCount = 3

    private var branch: BranchInfo? { data.branches.first { $0.name == route.branch } }
    private var commits: [Commit] { data.commits.filter { $0.branch == route.branch } }
    private var shown: [Commit] { showAll ? commits : Array(commits.prefix(Self.collapsedCount)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                stats

                SectionLabel(text: "Commits · \(commits.count)")
                VStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, commit in
                        commitRow(commit, last: index == shown.count - 1 && commits.count <= Self.collapsedCount)
                    }
                    if commits.count > Self.collapsedCount {
                        Button {
                            showAll.toggle()
                        } label: {
                            Text(showAll ? "Show fewer" : "Show \(commits.count - Self.collapsedCount) more")
                                .font(Type.text(14, .bold))
                                .foregroundStyle(Pal.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .card(radius: 16)

                pullRequest
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 62)
            .padding(.bottom, 130)
        }
        .background(Pal.ground.ignoresSafeArea())
        .overlay(alignment: .top) {
            HStack(spacing: 10) {
                BackCircle { dismiss() }
                Spacer()
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 8)
        }
        .overlay(alignment: .bottom) {
            FooterCapsule {
                Button("Compare") {}
                    .font(Type.text(15, .bold))
                    .foregroundStyle(Pal.ink)
                Spacer()
                PillButton(title: "Open PR", enabled: branch?.merged == false) {}
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(route.branch)
                .font(Type.mono(22, .heavy))
                .foregroundStyle(Pal.ink)
            Text(branch.map { $0.merged ? "Merged · \($0.age)" : "Open · \($0.age)" } ?? "")
                .font(Type.text(13))
                .foregroundStyle(Pal.muted)
        }
    }

    private var stats: some View {
        let authors = Set(commits.map(\.author)).count
        return HStack {
            stat(commits.count, "commits")
            stat(authors, "authors")
            stat(branch?.isDefault == true ? 0 : 1, "ahead of main")
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .card()
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(Type.mono(22, .heavy))
                .foregroundStyle(Pal.ink)
            Text(label)
                .font(Type.text(11))
                .foregroundStyle(Pal.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func commitRow(_ commit: Commit, last: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Text(commit.sha)
                    .font(Type.mono(12, .semibold))
                    .foregroundStyle(branchColor(branchColorIndex(name: commit.branch, isDefault: commit.isDefaultBranch)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(commit.title)
                        .font(Type.text(14, .semibold))
                        .foregroundStyle(Pal.ink)
                        .lineLimit(2)
                    Text("\(commit.author) · \(commit.age)")
                        .font(Type.text(12))
                        .foregroundStyle(Pal.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 14)
            if !last {
                Divider().background(Pal.line)
            }
        }
    }

    // The branch's pull request. Sample data until the provider is wired in.
    private var pullRequest: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Pull request")
            VStack(alignment: .leading, spacing: 6) {
                Text(branch?.merged == true ? "Merged into main" : "Not opened yet")
                    .font(Type.text(15, .bold))
                    .foregroundStyle(Pal.ink)
                Text(branch?.merged == true ? "Closed \(branch?.age ?? "")" : "Open a pull request to request review")
                    .font(Type.text(13))
                    .foregroundStyle(Pal.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: 16)
        }
    }
}
