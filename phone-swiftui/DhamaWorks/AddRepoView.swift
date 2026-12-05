import SwiftUI

// Add a repo. GitHub takes owner/repo; Azure DevOps takes the repo address and a token.
struct AddRepoView: View {
    @Environment(\.dismiss) private var dismiss
    var onAdded: () -> Void

    @State private var azure = false
    @State private var address = ""
    @State private var token = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Picker("Service", selection: $azure) {
                    Text("GitHub").tag(false)
                    Text("Azure DevOps").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: azure) { _, _ in error = nil }

                label("REPO")
                TextField(
                    azure ? "https://dev.azure.com/org/project/_git/repo" : "owner/repo or a github.com link",
                    text: $address
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(.body, design: .monospaced))
                .padding(14)
                .background(Pal.card, in: RoundedRectangle(cornerRadius: 14))

                if azure {
                    label("PERSONAL ACCESS TOKEN")
                    SecureField("Code: Read. Leave blank if one is saved", text: $token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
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
                .disabled(busy || address.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(busy || address.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                .padding(.top, 6)

                Spacer()
            }
            .padding(24)
            .background(Pal.ground.ignoresSafeArea())
            .navigationTitle("Add a repo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Pal.muted)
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
