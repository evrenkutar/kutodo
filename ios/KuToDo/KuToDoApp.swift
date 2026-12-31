import SwiftUI

@main
struct KuToDoApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var store: Store
    @AppStorage("appearance") private var appearance = "system"

    init() {
        Nunito.register()
        let store = Store(vault: Keychain())
        _store = State(initialValue: store)
        ReminderNotifications.shared.install(store)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let account = store.account {
                    ListsView(user: account.session.user)
                } else {
                    SignInView()
                }
            }
            .nunito(.body)
            .tint(Palette.accent)
            .environment(store)
            .preferredColorScheme(appearance == "system" ? nil : appearance == "dark" ? .dark : .light)
            .task(id: phase) {
                if phase == .active {
                    ReminderNotifications.shared.refresh()
                    await store.refresh()
                }
            }
        }
    }
}

enum Palette {
    static let accent = Color("AccentColor")
    static let paper = color(0xF5F5D5, dark: 0x1B2618)
    static let sage = color(0xC7B793, dark: 0x5C724A)
    static let olive = color(0xA3B68A)
    static let card = color(0xFCFCF2, dark: 0x354A2F)

    private static func color(_ light: Int, dark: Int? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? (dark ?? light) : light
            return UIColor(red: CGFloat(rgb >> 16) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

extension View {
    func paperBackground() -> some View {
        scrollContentBackground(.hidden).background(Palette.paper)
    }
}
