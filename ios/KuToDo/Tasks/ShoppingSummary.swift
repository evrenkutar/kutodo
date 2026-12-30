import SwiftUI

struct ShoppingSummary: View {
    let tasks: [Todo]
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @State private var prediction: Date?
    @State private var unavailable = false

    var body: some View {
        var local = calendar
        local.timeZone = timeZone
        let history = ShoppingHistory(tasks: tasks, calendar: local)
        return Section("Shopping habits") {
            VStack(alignment: .leading, spacing: 6) {
                if let last = history.trips.last {
                    LabeledContent("Last shop", value: last.day.formatted(date: .abbreviated, time: .omitted))
                    Text("\(history.trips.count) shopping days · \(last.items) items last trip")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if history.trips.count < 8 {
                    Text("Check off items on 8 different days to get a shopping forecast.")
                        .font(.subheadline)
                } else if let prediction {
                    LabeledContent("Estimated next shop", value: prediction.formatted(date: .abbreviated, time: .omitted))
                } else if unavailable {
                    Text("Forecast unavailable").foregroundStyle(.secondary)
                } else {
                    ProgressView("Estimating next shop")
                }
            }
            .listRowBackground(Palette.card)
            .task(id: history) {
                prediction = nil
                unavailable = false
                let result = try? await history.forecast()
                guard !Task.isCancelled else { return }
                prediction = result
                unavailable = result == nil
            }
        }
    }
}
