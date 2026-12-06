import SwiftUI

// Repos home: the repos the user tracks, with real counts from GitHub.
struct ReposHomeView: View {
    @EnvironmentObject private var app: AppState
    @State private var showAdd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                summary
                ForEach(Array(app.tracked.enumerated()), id: \.element.id) { index, repo in
                    NavigationLink(value: repo.id) {
                        RepoCard(repo: repo, color: branchColor(index))
                    }
                    .buttonStyle(.plain)
                }
                if app.tracked.isEmpty {
                    Text("No repos yet. Tap Add to pick the ones you want to track.")
                        .font(Type.text(14))
                        .foregroundStyle(Pal.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
                if let message = app.timelineErrors.values.first {
                    Text(message)
                        .font(Type.text(13))
                        .foregroundStyle(Pal.warn)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 60)
            .padding(.bottom, 120)
        }
        .background(Pal.ground.ignoresSafeArea())
        .navigationDestination(for: String.self) { id in
            TimelineView(repoID: id)
        }
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) { TabBar(current: .repos) }
        .sheet(isPresented: $showAdd) {
            AddRepoSheet()
        }
        .task { await app.refreshAll() }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Repos")
                    .font(Type.text(30, .heavy))
                    .tracking(-0.9)
                    .foregroundStyle(Pal.ink)
                Text("\(app.tracked.count) tracked")
                    .font(Type.text(13))
                    .foregroundStyle(Pal.muted)
            }
            Spacer()
            Button { showAdd = true } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 12, weight: .bold))
                    Text("Add").font(Type.text(13, .bold))
                }
                .foregroundStyle(Pal.accentInk)
                .padding(.horizontal, 16)
                .frame(height: 36)
                .background(Pal.accent, in: Capsule())
            }
        }
    }

    private var summary: some View {
        let prs = app.tracked.reduce(0) { $0 + $1.openPRs }
        let review = app.tracked.reduce(0) { $0 + $1.needReview }
        let ready = app.tracked.reduce(0) { $0 + $1.readyToMerge }
        return HStack {
            stat(prs, "open", Pal.ink)
            stat(review, "need review", Pal.warn)
            stat(ready, "ready to merge", Pal.good)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .card()
    }

    private func stat(_ value: Int, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(Type.text(28, .heavy))
                .foregroundStyle(color)
            Text(label)
                .font(Type.text(11))
                .foregroundStyle(Pal.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

// One tracked repo. A 3pt band in the repo's lane colour runs along the top edge.
struct RepoCard: View {
    let repo: Repo
    let color: Color
    @Environment(\.colorScheme) private var scheme
    private var dark: Bool { scheme == .dark }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(repo.owner)/\(repo.name)")
                    .font(Type.mono(14, .semibold))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text("default \(repo.defaultBranch) · pushed \(repo.pushed)")
                        .font(Type.text(12))
                        .foregroundStyle(Pal.muted)
                        .lineLimit(1)
                    VisibilityChip(isPublic: repo.isPublic)
                }
            }

            HStack(alignment: .bottom) {
                HStack(spacing: 12) {
                    count(repo.openPRs, "open", Pal.ink)
                    count(repo.branches, "branches", Pal.ink)
                    count(repo.needReview, "need review", repo.needReview > 0 ? Pal.warn : Pal.ink)
                    count(repo.readyToMerge, "ready", repo.readyToMerge > 0 ? Pal.good : Pal.ink)
                }
                .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 8)
                MiniGraph(commits: repo.preview, dark: dark)
            }
            BarSpark(values: repo.sparkline, color: color)
                .frame(maxWidth: .infinity)
                .frame(height: 22)
        }
        .padding(EdgeInsets(top: 16, leading: 20, bottom: 14, trailing: 16))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Pal.card, in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay(alignment: .top) {
            Rectangle().fill(color).frame(height: 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Pal.line, lineWidth: 1))
        .shadow(color: Pal.shadow, radius: 14, y: 12)
    }

    private func count(_ value: Int, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(value)")
                .font(Type.text(13, .heavy))
                .foregroundStyle(color)
            Text(label)
                .font(Type.text(12))
                .foregroundStyle(Pal.muted)
                .lineLimit(1)
                .fixedSize()
        }
    }
}

// Add repos: the repos GitHub lists for the user. Dropdowns only, no typing.
struct AddRepoSheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var owner = "all"
    @State private var visibility = "all"
    @State private var picked: Set<String> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add repos")
                        .font(Type.text(28, .heavy))
                        .tracking(-0.8)
                        .foregroundStyle(Pal.ink)
                    Text("Pick the ones to track")
                        .font(Type.text(14))
                        .foregroundStyle(Pal.muted)
                }
                Spacer()
                IconCircle(systemName: "xmark", label: "Close") { dismiss() }
            }

            if !app.connected(.github) {
                Text("Connect GitHub first, from Settings.")
                    .font(Type.text(13))
                    .foregroundStyle(Pal.muted)
            } else {
                HStack(spacing: 8) {
                    Dropdown(label: "Owner", options: ownerOptions, selection: $owner)
                    Dropdown(label: "Visibility", options: [("all", "All"), ("private", "Private"), ("public", "Public")], selection: $visibility)
                }

                if app.remoteLoading {
                    Text("Loading your repos from GitHub…")
                        .font(Type.text(13))
                        .foregroundStyle(Pal.muted)
                } else if let error = app.remoteError {
                    Text(error)
                        .font(Type.text(13))
                        .foregroundStyle(Pal.warn)
                }

                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(filtered()) { repo in
                            Button {
                                toggle(repo.id)
                            } label: {
                                HStack(spacing: 14) {
                                    Checkbox(on: picked.contains(repo.id))
                                    Text(repo.id)
                                        .font(Type.mono(14, .semibold))
                                        .foregroundStyle(Pal.ink)
                                        .lineLimit(1)
                                    Spacer()
                                    VisibilityChip(isPublic: repo.isPublic)
                                }
                                .padding(16)
                                .card()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.bottom, 120)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Pal.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            FooterCapsule {
                Text("\(picked.count) selected")
                    .font(Type.text(14, .bold))
                    .foregroundStyle(Pal.muted)
                Spacer()
                PillButton(title: "Track", enabled: !picked.isEmpty) {
                    let chosen = app.remote.filter { picked.contains($0.id) }
                    app.track(chosen)
                    dismiss()
                }
            }
        }
        .presentationDragIndicator(.visible)
        .task { await app.loadRemote() }
    }

    // Owners come from the repos GitHub returned, so the list is never made up.
    private var ownerOptions: [(String, String)] {
        let owners = Array(Set(app.remote.map(\.owner))).sorted()
        return [("all", "All owners")] + owners.map { ($0, $0) }
    }

    private func filtered() -> [RemoteRepo] {
        app.remote.filter { repo in
            (owner == "all" || repo.owner == owner)
                && (visibility == "all" || (visibility == "public") == repo.isPublic)
                && !app.isTracked(repo.id, .github)
        }
    }

    private func toggle(_ id: String) {
        if picked.contains(id) { picked.remove(id) } else { picked.insert(id) }
    }
}

// Bars of the 14-day commit count, oldest on the left. Drawn in the repo's lane colour.
struct BarSpark: View {
    let values: [Int]
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            guard !values.isEmpty else { return }
            let top = max(values.max() ?? 1, 1)
            let slot = size.width / CGFloat(values.count)
            for (i, v) in values.enumerated() {
                let h = max(2, size.height * CGFloat(v) / CGFloat(top))
                let rect = CGRect(x: CGFloat(i) * slot + (slot - 6) / 2, y: size.height - h, width: 6, height: h)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color.opacity(v == 0 ? 0.2 : 1)))
            }
        }
    }
}

// Bottom tab bar: a 66pt capsule, 20pt from the sides, 28pt above the bottom edge.
struct TabBar: View {
    enum Tab { case repos, people, settings }
    let current: Tab

    var body: some View {
        HStack(spacing: 0) {
            tab("Repos", "square.stack", .repos) { ReposHomeView() }
            tab("People", "person.2", .people) { PeopleView() }
            tab("Settings", "gearshape", .settings) { SettingsView() }
        }
        .padding(6)
        .frame(height: Metrics.footerHeight)
        .background(Pal.card, in: Capsule())
        .overlay(Capsule().stroke(Pal.line, lineWidth: 1))
        .shadow(color: Pal.shadow, radius: 14, y: 10)
        .padding(.horizontal, Metrics.footerInset)
        .padding(.bottom, Metrics.footerLift)
    }

    @ViewBuilder
    private func tab<Dest: View>(_ title: String, _ icon: String, _ tab: Tab, @ViewBuilder destination: () -> Dest) -> some View {
        let on = tab == current
        if on {
            item(title, icon, on: true)
        } else {
            NavigationLink(destination: destination()) { item(title, icon, on: false) }
                .buttonStyle(.plain)
        }
    }

    private func item(_ title: String, _ icon: String, on: Bool) -> some View {
        VStack(spacing: 2) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold))
            Text(title).font(Type.text(11, .bold))
        }
        .foregroundStyle(on ? Pal.accentInk : Pal.muted)
        .frame(maxWidth: .infinity)
        .frame(height: 54)
        .background(on ? Pal.accent : Color.clear, in: Capsule())
    }
}
