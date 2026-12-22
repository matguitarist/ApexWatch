import Foundation

/// How good a night was, out of 100: how long you slept, how steady your bedtime is, and how much you were awake.
public struct SleepScore: Sendable, Equatable {
    public enum Level: String, Sendable { case excellent, good, fair, low }

    /// Out of 50.
    public var duration: Int
    /// Out of 30; nil until there are three earlier nights to compare with.
    public var bedtime: Int?
    /// Out of 20.
    public var interruptions: Int

    public init(duration: Int, bedtime: Int?, interruptions: Int) {
        (self.duration, self.bedtime, self.interruptions) = (duration, bedtime, interruptions)
    }

    public var total: Int {
        guard let bedtime else { return Int((Double(duration + interruptions) / 70 * 100).rounded()) }
        return duration + bedtime + interruptions
    }

    public var level: Level {
        switch total {
        case 85...: .excellent
        case 70..<85: .good
        case 50..<70: .fair
        default: .low
        }
    }
}

public enum VitalKind: String, CaseIterable, Sendable, Identifiable {
    case sleepingHeartRate, restingHeartRate, oxygen, sleep

    public var id: String { rawValue }
    /// Smaller differences than this are never out of the ordinary.
    var margin: Double {
        switch self {
        case .sleepingHeartRate, .restingHeartRate: 3
        case .oxygen: 1
        case .sleep: 2700
        }
    }
}

/// Last night's value next to what is usual for you.
public struct Vital: Sendable, Equatable, Identifiable {
    public enum Status: String, Sendable { case below, usual, above }

    public var kind: VitalKind
    public var value: Double
    /// nil until there are seven earlier nights.
    public var range: ClosedRange<Double>?

    public var id: String { kind.rawValue }
    public var status: Status? {
        range.map { value < $0.lowerBound ? .below : value > $0.upperBound ? .above : .usual }
    }
}

public struct BestDay: Sendable, Equatable {
    public var date: Date
    public var value: Double
}

public extension HealthAnalytics {
    /// The score of the night that ended on `date`.
    func sleepScore(on date: Date) -> SleepScore? {
        guard let night = mainSleep(on: date) else { return nil }
        func share(_ x: Double) -> Double { min(1, max(0, x)) }
        let slept = night.asleep / (goal(.sleep) ?? 28_800)
        let awake = night.seconds(in: .awake) / 60
        let off = usualBedtime(before: date).map { abs(bedtime(night) - $0) }
        return SleepScore(
            duration: Int((50 * share((slept - 0.4) / 0.6)).rounded()),
            bedtime: off.map { Int((30 * share(1 - ($0 - 30) / 120)).rounded()) },
            interruptions: Int((20 * share(1 - (awake - 10) / 60)).rounded())
        )
    }

    /// The middle bedtime of the 13 nights before, in minutes after noon.
    func usualBedtime(before date: Date) -> Double? {
        let times = earlier(13, date).compactMap { mainSleep(on: $0).map(bedtime) }.sorted()
        guard times.count >= 3 else { return nil }
        return (times[(times.count - 1) / 2] + times[times.count / 2]) / 2
    }

    /// Minutes after noon, so an evening and the small hours follow each other.
    private func bedtime(_ night: SleepSession) -> Double {
        let c = calendar.dateComponents([.hour, .minute], from: night.start)
        return Double(((c.hour ?? 0) * 60 + (c.minute ?? 0) + 720) % 1440)
    }

    /// The night that ended on `date`, each value next to the usual range of the 28 days before.
    func vitals(on date: Date) -> [Vital] {
        let before = earlier(28, date)
        return VitalKind.allCases.compactMap { kind in
            guard let value = vital(kind, on: date) else { return nil }
            let values = before.compactMap { vital(kind, on: $0) }
            guard values.count >= 7 else { return Vital(kind: kind, value: value, range: nil) }
            let mean = values.reduce(0, +) / Double(values.count)
            let deviation = (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)).squareRoot()
            let width = max(1.5 * deviation, kind.margin)
            return Vital(kind: kind, value: value, range: (mean - width)...(mean + width))
        }
    }

    private func vital(_ kind: VitalKind, on date: Date) -> Double? {
        if kind == .restingHeartRate { return value(.restingHeartRate, on: date) }
        guard let night = mainSleep(on: date) else { return nil }
        func average(_ metric: HealthMetric) -> Double? {
            let values = readings(metric, from: night.start, to: night.end)
            return values.count < 3 ? nil : Double(values.reduce(0) { $0 + $1.v }) / Double(values.count)
        }
        return switch kind {
        case .sleepingHeartRate: average(.heartRate)
        case .oxygen: average(.oxygen)
        default: night.asleep
        }
    }

    /// The day with the most of something that adds up; the first one when days tie.
    func best(_ metric: HealthMetric) -> BestDay? {
        guard metric.isTotal else { return nil }
        let starts = [database.activity.first.map { Date(timeIntervalSince1970: Double($0.t)) }, sessions.first?.end,
                      database.totals.first.flatMap { Self.date($0.day, calendar: calendar) }].compactMap { $0 }
        let ends = [database.activity.last.map { Date(timeIntervalSince1970: Double($0.t)) }, sessions.last?.end,
                    database.totals.last.flatMap { Self.date($0.day, calendar: calendar) }].compactMap { $0 }
        guard let first = starts.min(), let last = ends.max() else { return nil }
        var best: BestDay?
        for day in days(from: calendar.startOfDay(for: first), to: last.addingTimeInterval(1)) {
            if let value = value(metric, on: day), value > best?.value ?? 0 { best = BestDay(date: day, value: value) }
        }
        return best
    }

    private static func date(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 ? calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) : nil
    }

    private func earlier(_ count: Int, _ date: Date) -> [Date] {
        (1...count).compactMap { calendar.date(byAdding: .day, value: -$0, to: date) }
    }
}
