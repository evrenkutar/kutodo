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

enum Palette {
    static let paper = color(0xE9E1CC, dark: 0x191B13)
    static let sage = color(0xC2C0A2, dark: 0x54563F)
    static let olive = color(0x9A9F78)
    static let card = color(0xFAF7EE, dark: 0x292C20)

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
