import SwiftUI

// Repos home: the tracked repos, read straight from GitHub and Azure DevOps on the phone.
struct ReposView: View {
    @State private var cards: [RepoCardState]?
    @State private var showAdd = false
    @State private var showLogin = false
    @State private var signedIn = RepoStore.githubToken != nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if !signedIn { signInBanner }
                summaryBar
                if let cards, cards.isEmpty {
                    Text("No repos yet. Tap Add and paste a GitHub repo, like owner/repo, or an Azure DevOps repo address.")
                        .font(.system(size: 14))
                        .foregroundStyle(Pal.muted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else {
                    ForEach(Array((cards ?? []).enumerated()), id: \.element.id) { index, card in
                        RepoCardView(card: card, edge: laneColor(index))
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .background(Pal.ground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: String.self) { id in
            TimelineView(id: id)
        }
        .refreshable { await load() }
        .onAppear {
            signedIn = RepoStore.githubToken != nil
            Task { await load() }
        }
        .fullScreenCover(isPresented: $showAdd) {
            AddRepoView { Task { await load() } }
        }
        .fullScreenCover(isPresented: $showLogin) {
            LoginView {
                signedIn = true
                Task { await load() }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Repos")
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundStyle(Pal.ink)
                Text(cards.map { "\($0.count) tracked" } ?? "Loading…")
                    .font(.system(size: 13))
                    .foregroundStyle(Pal.muted)
            }
            Spacer()
            Button {
                showAdd = true
            } label: {
                Text("Add")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Pal.accentInk)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Pal.accent, in: Capsule())
            }
            .accessibilityLabel("Add a repo")
        }
        .padding(.top, 16)
    }

    private var signInBanner: some View {
        Button {
            showLogin = true
        } label: {
            Text("Sign in with GitHub to see private repos")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Pal.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Pal.card, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var summaryBar: some View {
        let prs = (cards ?? []).reduce(0) { $0 + ($1.summary?.openPrs ?? 0) }
        let review = (cards ?? []).reduce(0) { $0 + ($1.summary?.needsReview ?? 0) }
        return HStack {
            Stat(value: prs, label: "open PRs", warn: false)
            Stat(value: review, label: "need review", warn: review > 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(Pal.card, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: Pal.shadow.opacity(0.25), radius: 12, y: 6)
    }

    private func load() async {
        cards = await RepoStore.cards()
    }
}

// One tracked repo. The coloured top edge is the kind band from the design.
struct RepoCardView: View {
    let card: RepoCardState
    let edge: Color

    var body: some View {
        NavigationLink(value: card.id) {
            VStack(alignment: .leading, spacing: 12) {
                RoundedRectangle(cornerRadius: 2).fill(edge).frame(height: 4)
                if let s = card.summary {
                    detail(s)
                } else {
                    Text(card.name)
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(Pal.ink)
                    Text(card.error ?? "")
                        .font(.system(size: 13))
                        .foregroundStyle(Pal.warn)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Pal.card, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: Pal.shadow.opacity(0.2), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(card.name)")
    }

    @ViewBuilder
    private func detail(_ s: RepoSummary) -> some View {
        let cut = card.name.lastIndex(of: "/") ?? card.name.startIndex
        let owner = String(card.name[..<cut])
        let short = card.name[card.name.index(after: cut)...]
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(owner)/")
                    .font(.system(size: 13))
                    .foregroundStyle(Pal.muted)
                    .lineLimit(1)
                Text(String(short))
                    .font(.system(size: 18, weight: .heavy))
                    .foregroundStyle(Pal.ink)
                    .lineLimit(1)
            }
            Spacer()
            Text(s.isPublic ? "Public" : "Private")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(s.isPublic ? Pal.pubInk : Pal.privInk)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(s.isPublic ? Pal.pubBg : Pal.privBg, in: Capsule())
        }
        HStack(spacing: 22) {
            Stat(value: s.openPrs, label: "open PRs", warn: false)
            Stat(value: s.branches, label: "branches", warn: false)
            Stat(value: s.needsReview, label: "need review", warn: s.needsReview > 0)
            Spacer()
        }
        Text("Pushed \(s.pushed)")
            .font(.system(size: 12))
            .foregroundStyle(Pal.faint)
    }
}

struct Stat: View {
    let value: Int
    let label: String
    let warn: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 22, weight: .heavy, design: .monospaced))
                .foregroundStyle(warn ? Pal.warn : Pal.ink)
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(Pal.muted)
        }
        .frame(maxWidth: .infinity)
    }
}
