import SwiftUI

// Add a repo, full screen as in the Expo app. GitHub takes owner/repo; Azure DevOps takes the address and a token.
struct AddRepoView: View {
    @Environment(\.dismiss) private var dismiss
    var onAdded: () -> Void

    @State private var azure = false
    @State private var address = ""
    @State private var token = ""
    @State private var busy = false
    @State private var error: String?

    private var empty: Bool { address.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                Text("Add a repo")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Pal.ink)
                HStack {
                    Button("Cancel") { dismiss() }
                        .font(.system(size: 16))
                        .foregroundStyle(Pal.muted)
                    Spacer()
                }
            }
            .padding(.top, 8)

            HStack(spacing: 4) {
                serviceTab("GitHub", selected: !azure) { azure = false; error = nil }
                serviceTab("Azure DevOps", selected: azure) { azure = true; error = nil }
            }
            .padding(4)
            .background(Pal.card, in: Capsule())
            .padding(.top, 8)

            label("REPO")
            field(azure ? "https://dev.azure.com/org/project/_git/repo" : "owner/repo or a github.com link", text: $address)

            if azure {
                label("PERSONAL ACCESS TOKEN")
                SecureField("Code: Read. Leave blank if one is saved", text: $token)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(size: 16, design: .monospaced))
                    .padding(14)
                    .background(Pal.card, in: RoundedRectangle(cornerRadius: 14))
            }

            if let error {
                Text(error)
                    .font(.system(size: 14))
                    .foregroundStyle(Pal.warn)
            }

            Button {
                Task { await add() }
            } label: {
                Text(busy ? "Checking…" : "Add repo")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Pal.accentInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Pal.accent, in: Capsule())
            }
            .disabled(busy || empty)
            .opacity(busy || empty ? 0.5 : 1)
            .padding(.top, 6)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Pal.ground.ignoresSafeArea())
    }

    private func serviceTab(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(selected ? Pal.accentInk : Pal.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(selected ? Pal.accent : Color.clear, in: Capsule())
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Pal.muted)
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(.system(size: 16, design: .monospaced))
            .padding(14)
            .background(Pal.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func add() async {
        busy = true
        error = nil
        defer { busy = false }
        do {
            if azure {
                try await RepoStore.addAzure(address, typedToken: token)
            } else {
                try await RepoStore.addGitHub(address)
            }
            onAdded()
            dismiss()
        } catch {
            self.error = messageOf(error)
        }
    }
}
