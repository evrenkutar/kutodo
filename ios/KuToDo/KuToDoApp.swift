import SwiftUI

@main
struct KuToDoApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var store = Store(vault: Keychain())
    @AppStorage("appearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            Group {
                if let account = store.account {
                    ListsView(user: account.session.user)
                } else {
                    SignInView()
                }
            }
            .environment(store)
            .preferredColorScheme(appearance == "system" ? nil : appearance == "dark" ? .dark : .light)
            .task(id: phase) {
                if phase == .active { await store.refresh() }
            }
        }
    }
}
