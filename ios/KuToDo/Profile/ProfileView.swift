import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("appearance") private var appearance = "system"
    @State private var selected: PhotosPickerItem?
    @State private var preview: Thumbnail?

    var body: some View {
        NavigationStack {
            Form {
                SyncStatus()
                if let account = store.account {
                    let user = account.session.user
                    Section {
                        HStack {
                            Avatar(name: user.username, key: user.picture)
                            VStack(alignment: .leading) {
                                Text(user.username).nunito(.headline)
                                Text(account.origin.absoluteString).nunito(.footnote)
                            }
                        }
                        PhotosPicker("Choose picture", selection: $selected, matching: .images)
                            .task(id: selected) { await loadPreview() }
                        if let preview {
                            Image(decorative: preview.image, scale: 1)
                            Button("Save picture") { save(preview.rgba) }
                            Button("Cancel", role: .cancel) { selected = nil }
                        } else if !user.picture.isEmpty {
                            Button("Remove picture", role: .destructive) { save(nil) }
                        }
                    }
                    .disabled(store.busy || !store.data.pending.isEmpty)
                    Section("About this server") {
                        LegalLinks(origin: account.origin)
                    }
                }
                Picker("Appearance", selection: $appearance) {
                    Text("Automatic").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                Section {
                    Button("Sign out", role: .destructive) { Task { await store.signOut() } }
                        .disabled(!store.canSignOut)
                } footer: {
                    if !store.canSignOut { Text("Finish syncing and review any issues before signing out.") }
                }
            }
            .paperBackground()
            .navigationTitle("Preferences")
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func loadPreview() async {
        preview = nil
        guard let selected else { return }
        do {
            guard let data = try await selected.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadCorruptFile) }
            try Task.checkCancellation()
            preview = try Thumbnail(data)
        } catch {
            if !Task.isCancelled { store.message = "Could not open this image." }
        }
    }

    private func save(_ pixels: Data?) {
        Task {
            await store.savePicture(pixels)
            selected = nil
        }
    }
}
