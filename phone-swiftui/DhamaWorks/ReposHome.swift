import SwiftUI

// Repos home: the tracked repos only. Available repos live behind Add.
struct ReposHomeView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.colorScheme) private var scheme
    @State private var showAdd = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                summary

                ForEach(app.tracked) { repo in
                    NavigationLink(value: repo.id) {
                        RepoCard(repo: repo, dark: scheme == .dark)
                    }
                    .buttonStyle(.plain)
                }

                if app.tracked.isEmpty {
                    Text("No repos yet. Tap Add to pick the ones you want to track.")
                        .font(Type.text(14))
                        .foregroundStyle(Pal.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 40)
        }
        .background(Pal.ground.ignoresSafeArea())
        .navigationDestination(for: String.self) { id in
            TimelineView(repoID: id)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAdd) {
            AddRepoSheet()
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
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
            HStack(spacing: 8) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Pal.ink)
                        .frame(width: 36, height: 36)
                        .background(Pal.card, in: Circle())
                        .overlay(Circle().stroke(Pal.line, lineWidth: 1))
                }
                .accessibilityLabel("Settings")
                NavigationLink {
                    PeopleView()
                } label: {
                    Image(systemName: "person.2")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Pal.ink)
                        .frame(width: 36, height: 36)
                        .background(Pal.card, in: Circle())
                        .overlay(Circle().stroke(Pal.line, lineWidth: 1))
                }
                .accessibilityLabel("People")
                PillButton(title: "+ Add") { showAdd = true }
            }
        }
        .padding(.top, 16)
    }

    private var summary: some View {
        let prs = app.tracked.reduce(0) { $0 + $1.openPRs }
        let review = app.tracked.reduce(0) { $0 + $1.needReview }
        let ready = app.tracked.reduce(0) { $0 + $1.readyToMerge }
        return HStack {
            stat(prs, "open", color: Pal.ink)
            stat(review, "need review", color: review > 0 ? Pal.warn : Pal.ink)
            stat(ready, "ready to merge", color: Pal.good)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .card()
    }

    private func stat(_ value: Int, _ label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(Type.mono(22, .heavy))
                .foregroundStyle(color)
            Text(label)
                .font(Type.text(11))
                .foregroundStyle(Pal.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

// One tracked repo. The kind band is the default branch's lane colour.
struct RepoCard: View {
    let repo: Repo
    let dark: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            KindBand(color: branchColor(0))
                .padding(.horizontal, 0)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(repo.owner)/")
                        .font(Type.mono(12))
                        .foregroundStyle(Pal.muted)
                    Text(repo.name)
                        .font(Type.mono(17, .heavy))
                        .foregroundStyle(Pal.ink)
                        .lineLimit(1)
                }
                Spacer()
                VisibilityChip(isPublic: repo.isPublic)
            }

            HStack(spacing: 18) {
                count(repo.openPRs, "open", Pal.ink)
                count(repo.branches, "branches", Pal.ink)
                count(repo.needReview, "need review", repo.needReview > 0 ? Pal.warn : Pal.ink)
                Spacer()
            }

            HStack(alignment: .bottom, spacing: 14) {
                MiniGraph(commits: repo.preview, dark: dark)
                Sparkline(values: repo.sparkline, color: branchColor(0))
                    .frame(height: 40)
                    .frame(maxWidth: .infinity)
            }

            Text("Pushed \(repo.pushed)")
                .font(Type.text(12))
                .foregroundStyle(Pal.faint)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func count(_ value: Int, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(value)")
                .font(Type.mono(17, .heavy))
                .foregroundStyle(color)
            Text(label)
                .font(Type.text(11))
                .foregroundStyle(Pal.muted)
        }
    }
}

// Add repos: pick the repos to track. Provider segment and dropdowns only; no text search.
struct AddRepoSheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var provider: Provider = .github
    @State private var owner = "All owners"
    @State private var visibility = "all"
    @State private var sort = "recent"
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

            Segmented(options: Provider.allCases.map { ($0, $0.rawValue) }, selection: $provider)
                .onChange(of: provider) { _, _ in picked = [] }

            if !app.connected(provider) {
                Text("Connect \(provider.rawValue) first, from Settings.")
                    .font(Type.text(13))
                    .foregroundStyle(Pal.muted)
            } else {
                HStack(spacing: 8) {
                    Dropdown(label: "Owner", options: [("All owners", "All owners")], selection: $owner)
                    Dropdown(label: "Visibility", options: [("all", "All"), ("private", "Private"), ("public", "Public")], selection: $visibility)
                    Dropdown(label: "Sort", options: [("recent", "Recent"), ("name", "Name")], selection: $sort)
                }

                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(filtered(), id: \.name) { item in
                            Button {
                                toggle(item.name)
                            } label: {
                                HStack(spacing: 14) {
                                    Checkbox(on: picked.contains(item.name))
                                    Text(item.name)
                                        .font(Type.mono(15, .bold))
                                        .foregroundStyle(Pal.ink)
                                        .lineLimit(1)
                                    Spacer()
                                    VisibilityChip(isPublic: item.isPublic)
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
                    let chosen = SampleData.available(provider).filter { picked.contains($0.name) }
                    app.track(chosen, provider: provider)
                    dismiss()
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private func filtered() -> [(name: String, isPublic: Bool)] {
        var items = SampleData.available(provider)
        if visibility == "private" { items = items.filter { !$0.isPublic } }
        if visibility == "public" { items = items.filter { $0.isPublic } }
        if sort == "name" { items.sort { $0.name < $1.name } }
        return items
    }

    private func toggle(_ name: String) {
        if picked.contains(name) { picked.remove(name) } else { picked.insert(name) }
    }
}
