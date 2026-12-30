import SwiftUI
import ImageIO

struct Avatar: View {
    let name: String
    let key: String
    @Environment(Store.self) private var store
    @State private var photo: CGImage?
    @ScaledMetric private var size = 30.0

    var body: some View {
        Group {
            if let photo {
                Image(decorative: photo, scale: 1).resizable()
            } else {
                Text(name.prefix(1).uppercased()).nunito(.caption1, weight: 700)
            }
        }
        .frame(width: size, height: size)
        .background(.tint.opacity(0.15), in: .circle)
        .clipShape(.circle)
        .accessibilityHidden(true)
        .task(id: key) { await load() }
    }

    private func load() async {
        photo = nil
        guard !key.isEmpty, let api = store.account?.api,
              let bytes = try? await api.picture(key), !Task.isCancelled,
              let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return }
        photo = CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
