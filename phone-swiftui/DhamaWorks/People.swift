import SwiftUI

// People: who has open and merged work across the tracked repos. Two dropdowns, no typing.
struct PeopleView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var repoFilter = "all"
    @State private var sort = "active"

    // People are the authors of the commits in the tracked repos' timelines. Nothing is made up.
    private var people: [Person] {
        var byName: [String: (open: Int, merged: Int, repos: Set<String>, last: String)] = [:]
        for repo in app.tracked {
            guard let tl = app.timeline(forRepo: repo.id) else { continue }
            for c in tl.commits {
                var e = byName[c.author] ?? (0, 0, [], "")
                if c.isDefaultBranch { e.merged += 1 } else { e.open += 1 }
                e.repos.insert(repo.name)
                if e.last.isEmpty { e.last = c.age }
                byName[c.author] = e
            }
        }
        return byName.keys.sorted().enumerated().map { index, name in
            let e = byName[name]!
            return Person(
                id: name,
                name: name,
                initials: initials(name),
                colorIndex: index,
                open: e.open,
                merged: e.merged,
                repos: e.repos.sorted(),
                lastActive: e.last
            )
        }
    }

    private func initials(_ name: String) -> String {
        let parts = name.split { $0 == " " || $0 == "-" || $0 == "_" }
        let letters = parts.prefix(2).compactMap { $0.first }.map { String($0).uppercased() }
        return letters.isEmpty ? "?" : letters.joined()
    }

    private var repoOptions: [(String, String)] {
        [("all", "All repos")] + app.tracked.map { ($0.name, $0.name) }
    }

    private var visible: [Person] {
        var list = people
        if repoFilter != "all" {
            list = list.filter { $0.repos.contains(repoFilter) }
        }
        if sort == "merged" {
            list.sort { $0.merged > $1.merged }
        } else if sort == "name" {
            list.sort { $0.name < $1.name }
        }
        return list
    }

    private var repoCount: Int {
        Set(people.flatMap(\.repos)).count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("People")
                    .font(Type.text(30, .heavy))
                    .tracking(-0.9)
                    .foregroundStyle(Pal.ink)
                    .padding(.top, 62)

                HStack(spacing: 8) {
                    Dropdown(label: "Repo", options: repoOptions, selection: $repoFilter)
                    Dropdown(
                        label: "Sort",
                        options: [("active", "Most active"), ("merged", "Most merged"), ("name", "Name")],
                        selection: $sort
                    )
                }

                ForEach(visible) { person in
                    personCard(person)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.bottom, 130)
        }
        .background(Pal.ground.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            FooterCapsule {
                Text("\(visible.count) people · \(repoCount) repos")
                    .font(Type.text(14, .bold))
                    .foregroundStyle(Pal.muted)
                Spacer()
                PillButton(title: "Done") { dismiss() }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func personCard(_ person: Person) -> some View {
        let color = branchColor(person.colorIndex)
        return HStack(spacing: 14) {
            Text(person.initials)
                .font(Type.text(14, .heavy))
                .foregroundStyle(Pal.accentInk)
                .frame(width: 44, height: 44)
                .background(color, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(person.name)
                    .font(Type.text(15, .heavy))
                    .foregroundStyle(Pal.ink)
                HStack(spacing: 5) {
                    ForEach(Array(person.repos.enumerated()), id: \.offset) { index, _ in
                        Circle()
                            .fill(branchColor(index))
                            .frame(width: 7, height: 7)
                    }
                    Text(person.repos.joined(separator: ", "))
                        .font(Type.mono(11))
                        .foregroundStyle(Pal.muted)
                        .lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(person.open) open")
                    .font(Type.mono(13, .bold))
                    .foregroundStyle(Pal.ink)
                Text("\(person.merged) merged · \(person.lastActive)")
                    .font(Type.text(11))
                    .foregroundStyle(Pal.muted)
            }
        }
        .padding(16)
        .card()
    }
}
