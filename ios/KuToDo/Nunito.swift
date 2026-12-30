import SwiftUI
import CoreText

@MainActor
enum Nunito {
    static func register() {
        guard let url = Bundle.main.url(forResource: "Nunito", withExtension: "ttf"),
              CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil) else {
            assertionFailure("Could not register bundled Nunito")
            return
        }

        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: font(.headline, weight: 600)]
        bar.largeTitleTextAttributes = [.font: font(.largeTitle, weight: 700)]
    }

    static func font(_ style: UIFont.TextStyle, weight: Int, traits: UITraitCollection? = nil) -> UIFont {
        let system = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
        // The variable font's default face is ExtraLight. Set its 'wght' axis explicitly.
        guard let base = UIFont(name: "Nunito-ExtraLight", size: system.pointSize) else { return system }
        let descriptor = base.fontDescriptor.addingAttributes([
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [0x77676874: weight]
        ])
        return UIFont(descriptor: descriptor, size: system.pointSize)
    }
}

private struct NunitoStyle: ViewModifier {
    @Environment(\.sizeCategory) private var category
    @Environment(\.legibilityWeight) private var legibility
    let style: UIFont.TextStyle
    let weight: Int

    func body(content: Content) -> some View {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(category))
        let adjusted = weight + (legibility == .bold ? 200 : 0)
        content.font(Font(Nunito.font(style, weight: adjusted, traits: traits)))
    }
}

extension View {
    func nunito(_ style: UIFont.TextStyle, weight: Int? = nil) -> some View {
        modifier(NunitoStyle(style: style, weight: weight ?? (style == .headline ? 600 : 400)))
    }
}
