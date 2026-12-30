import Foundation
import CoreML
import CreateMLComponents

struct ShoppingHistory: Equatable, Sendable {
    struct Trip: Equatable, Sendable {
        let day: Date
        let items: Int
        let waitDays: Double
    }

    let trips: [Trip]
    let calendar: Calendar

    init(tasks: [Todo], calendar: Calendar = .current) {
        self.calendar = calendar
        var days: [Date: [Double]] = [:]
        func record(_ item: Todo) {
            guard item.done, let start = item.createdAt, let end = item.doneAt,
                  start >= 0, end >= start else { return }
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: Double(end)))
            days[day, default: []].append(Double(end - start) / 86_400)
        }
        for task in tasks {
            record(task)
            for step in task.steps { record(step) }
        }
        trips = days.map { day, waits in
            Trip(day: day, items: waits.count, waitDays: waits.reduce(0, +) / Double(waits.count))
        }.sorted { $0.day < $1.day }
    }

    // Each training label is the gap to the following trip. The newest trip
    // has no label yet, so use its features only for inference.
    func forecast() async throws -> Date? {
        let recent = Array(trips.suffix(52))
        guard recent.count >= 8, let last = recent.last else { return nil }
        let gaps = zip(recent, recent.dropFirst()).map { earlier, later in
            calendar.dateComponents([.day], from: earlier.day, to: later.day).day ?? 1
        }
        func features(_ index: Int) -> MLShapedArray<Double> {
            let trip = recent[index]
            return MLShapedArray(scalars: [Double(gaps[index - 1]), Double(trip.items), trip.waitDays], shape: [3])
        }
        let examples = (1..<gaps.count).map { index in
            AnnotatedFeature(feature: features(index), annotation: Double(gaps[index]))
        }
        try Task.checkCancellation()
        let model = try await LinearRegressor<Double>().fitted(to: examples)
        let estimate = try await model.applied(to: features(gaps.count))
        guard estimate.isFinite, let shortest = gaps.min(), let longest = gaps.max() else { return nil }
        let interval = min(Double(longest), max(Double(shortest), estimate.rounded()))
        return calendar.date(byAdding: .day, value: Int(interval), to: last.day)
    }
}
