import Foundation

public enum HealthMetric: String, CaseIterable, Sendable, Identifiable {
    case steps, energy, distance, activeTime, heartRate, restingHeartRate, oxygen, stress, sleep

    public var id: String { rawValue }
    /// Adds up over a day; the others are averaged.
    public var isTotal: Bool {
        switch self {
        case .steps, .energy, .distance, .activeTime, .sleep: true
        default: false
        }
    }
}

public enum HealthRange: String, CaseIterable, Sendable, Identifiable {
    case day, week, month, year

    public var id: String { rawValue }
}

/// One bar or point of a chart. Totals carry their sum in `value`; readings their average, with the lowest and highest.
public struct HealthBucket: Sendable, Equatable, Identifiable {
    public var start: Date
    public var end: Date
    public var value: Double
    public var low: Double
    public var high: Double

    public var id: Date { start }
}

public struct SleepSegment: Sendable, Equatable, Identifiable {
    public var start: Date
    public var end: Date
    public var stage: SleepStage

    public var id: Date { start }
    public var seconds: TimeInterval { end.timeIntervalSince(start) }
}

/// One stretch of sleep, filed under the day it ends.
public struct SleepSession: Sendable, Equatable, Identifiable {
    public var segments: [SleepSegment]

    public var id: Date { start }
    public var start: Date { segments[0].start }
    public var end: Date { segments[segments.count - 1].end }
    public var asleep: TimeInterval { segments.filter { $0.stage != .awake }.reduce(0) { $0 + $1.seconds } }

    public func seconds(in stage: SleepStage) -> TimeInterval {
        segments.filter { $0.stage == stage }.reduce(0) { $0 + $1.seconds }
    }
}

/// This week next to the one before.
public struct HealthTrend: Sendable, Equatable, Identifiable {
    public var metric: HealthMetric
    public var recent: Double
    public var previous: Double

    public var id: String { metric.rawValue }
    public var change: Double { previous > 0 ? (recent - previous) / previous : 0 }
}

/// Answers questions about a database. The calendar is a parameter so tests can fix the time zone.
public struct HealthAnalytics: Sendable {
    public let database: HealthDatabase
    public let calendar: Calendar
    /// Every stretch of sleep, oldest first.
    public let sessions: [SleepSession]
    private let totals: [String: DayTotal]
    private let sleepByDay: [Date: TimeInterval]

    public init(_ database: HealthDatabase, calendar: Calendar = .current) {
        self.database = database
        self.calendar = calendar
        totals = Dictionary(database.totals.map { ($0.day, $0) }, uniquingKeysWith: { $1 })
        let sessions = Self.sessions(database.sleep)
        self.sessions = sessions
        sleepByDay = sessions.reduce(into: [:]) { $0[calendar.startOfDay(for: $1.end), default: 0] += $1.asleep }
    }

    // MARK: Days

    /// The watch names its days by the local calendar.
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The day's total, or average for readings. nil when nothing was recorded.
    public func value(_ metric: HealthMetric, on date: Date) -> Double? {
        let start = calendar.startOfDay(for: date)
        if metric == .sleep { return sleepByDay[start] }
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
        let bucket = bucket(metric, from: start, to: end)
        guard metric.isTotal, let total = totals[Self.dayKey(start, calendar: calendar)] else { return bucket?.value }
        // The watch may still hold part of the day's records, so the larger number is the true one.
        return max(bucket?.value ?? 0, Self.amount(metric, steps: total.steps, cal: total.cal, cm: total.cm, sec: total.sec))
    }

    public func readings(_ metric: HealthMetric, on date: Date) -> [Reading] {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return Array(readings(metric, from: start, to: end))
    }

    public func latest(_ metric: HealthMetric) -> Reading? { all(metric).last }

    // MARK: Charts

    /// The day, or the 7 days, 30 days or 12 months that end with it, so the span is never half empty.
    public func interval(_ range: HealthRange, containing date: Date) -> DateInterval {
        func ending(_ unit: Calendar.Component, _ count: Int) -> DateInterval? {
            guard let last = calendar.dateInterval(of: unit, for: date),
                  let start = calendar.date(byAdding: unit, value: 1 - count, to: last.start) else { return nil }
            return DateInterval(start: start, end: last.end)
        }
        let span = switch range {
        case .day: ending(.day, 1)
        case .week: ending(.day, 7)
        case .month: ending(.day, 30)
        case .year: ending(.month, 12)
        }
        return span ?? DateInterval(start: date, duration: 86_400)
    }

    /// Hours of a day, days of a week or month, months of a year. Empty ones are left out.
    /// In a year, a month's value is its average day.
    public func buckets(_ metric: HealthMetric, _ range: HealthRange, containing date: Date) -> [HealthBucket] {
        let span = interval(range, containing: date)
        let unit: Calendar.Component = range == .day ? .hour : range == .year ? .month : .day
        var result: [HealthBucket] = []
        var start = span.start
        while start < span.end, let end = calendar.date(byAdding: unit, value: 1, to: start) {
            defer { start = end }
            switch range {
            case .day:
                if let b = bucket(metric, from: start, to: end) { result.append(b) }
            case .week, .month:
                if let value = value(metric, on: start) {
                    let b = metric.isTotal ? nil : bucket(metric, from: start, to: end)
                    result.append(HealthBucket(start: start, end: end, value: value, low: b?.low ?? value, high: b?.high ?? value))
                }
            case .year:
                let days = days(from: start, to: end).compactMap { value(metric, on: $0) }
                if !days.isEmpty {
                    result.append(HealthBucket(start: start, end: end, value: days.reduce(0, +) / Double(days.count),
                                               low: days.min() ?? 0, high: days.max() ?? 0))
                }
            }
        }
        return result
    }

    // MARK: Insights

    /// The last seven full days next to the seven before; needs three days with data in each.
    public func trend(_ metric: HealthMetric, today: Date) -> HealthTrend? {
        func average(_ daysAgo: ClosedRange<Int>) -> Double? {
            let values = daysAgo.compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
                .compactMap { value(metric, on: $0) }
            return values.count >= 3 ? values.reduce(0, +) / Double(values.count) : nil
        }
        guard let recent = average(1...7), let previous = average(8...14) else { return nil }
        return HealthTrend(metric: metric, recent: recent, previous: previous)
    }

    /// Days in a row that reached the goal. Today counts once it is reached, and never breaks the streak.
    public func streak(_ metric: HealthMetric, goal: Double, today: Date) -> Int {
        guard goal > 0 else { return 0 }
        var count = (value(metric, on: today) ?? 0) >= goal ? 1 : 0
        var day = today
        while let previous = calendar.date(byAdding: .day, value: -1, to: day),
              (value(metric, on: previous) ?? 0) >= goal {
            count += 1
            day = previous
        }
        return count
    }

    public func goal(_ metric: HealthMetric) -> Double? {
        guard let g = database.goals else { return nil }
        let value: Double? = switch metric {
        case .steps: Double(g.steps)
        case .energy: Double(g.calories) / 1000
        case .distance: Double(g.distanceMeters) / 1000
        case .activeTime: Double(g.sportSeconds) / 60
        case .sleep: Double(g.sleepSeconds)
        default: nil
        }
        return value.flatMap { $0 > 0 ? $0 : nil }
    }

    /// The day's longest stretch of sleep.
    public func mainSleep(on date: Date) -> SleepSession? {
        sessions.filter { calendar.isDate($0.end, inSameDayAs: date) }.max { $0.asleep < $1.asleep }
    }

    // MARK: Parts

    /// Steps, kcal, km and minutes.
    private static func amount(_ metric: HealthMetric, steps: Int, cal: Int, cm: Int, sec: Int) -> Double {
        switch metric {
        case .steps: Double(steps)
        case .energy: Double(cal) / 1000
        case .distance: Double(cm) / 100_000
        case .activeTime: Double(sec) / 60
        default: 0
        }
    }

    private func all(_ metric: HealthMetric) -> [Reading] {
        switch metric {
        case .heartRate: database.heartRate
        case .restingHeartRate: database.restingHeartRate
        case .oxygen: database.oxygen
        case .stress: database.stress
        default: []
        }
    }

    private func readings(_ metric: HealthMetric, from start: Date, to end: Date) -> ArraySlice<Reading> {
        Self.slice(all(metric), from: start, to: end)
    }

    private func bucket(_ metric: HealthMetric, from start: Date, to end: Date) -> HealthBucket? {
        if metric.isTotal {
            let records = Self.slice(database.activity, from: start, to: end)
            guard !records.isEmpty else { return nil }
            let sum = records.reduce(0) { $0 + Self.amount(metric, steps: $1.steps, cal: $1.cal, cm: $1.cm, sec: $1.sec) }
            return HealthBucket(start: start, end: end, value: sum, low: sum, high: sum)
        }
        let values = readings(metric, from: start, to: end).map(\.v)
        guard let low = values.min(), let high = values.max() else { return nil }
        return HealthBucket(start: start, end: end, value: Double(values.reduce(0, +)) / Double(values.count),
                            low: Double(low), high: Double(high))
    }

    private func days(from start: Date, to end: Date) -> [Date] {
        var days: [Date] = []
        var day = start
        while day < end, let next = calendar.date(byAdding: .day, value: 1, to: day) {
            days.append(day)
            day = next
        }
        return days
    }

    /// Records are sorted, so the edges are found by halving.
    private static func slice<R: HealthRecord>(_ records: [R], from start: Date, to end: Date) -> ArraySlice<R> {
        func first(at time: Int) -> Int {
            var low = 0, high = records.count
            while low < high {
                let middle = (low + high) / 2
                if records[middle].t < time { low = middle + 1 } else { high = middle }
            }
            return low
        }
        let from = first(at: Int(start.timeIntervalSince1970))
        return records[from..<max(from, first(at: Int(end.timeIntervalSince1970)))]
    }

    /// Longer than any real stage: the watch lost the mark that ends it.
    private static let longestStage = 4 * 3600
    /// The watch's own app joins sleep broken by less than an hour.
    private static let longestBreak: TimeInterval = 3600

    static func sessions(_ marks: [SleepMark]) -> [SleepSession] {
        var sessions: [SleepSession] = []
        for (mark, next) in zip(marks, marks.dropFirst()) {
            guard let stage = mark.stage, next.t - mark.t <= longestStage else { continue }
            let segment = SleepSegment(start: Date(timeIntervalSince1970: Double(mark.t)),
                                       end: Date(timeIntervalSince1970: Double(next.t)), stage: stage)
            if let last = sessions.last, segment.start.timeIntervalSince(last.end) <= longestBreak {
                sessions[sessions.count - 1].segments.append(segment)
            } else {
                sessions.append(SleepSession(segments: [segment]))
            }
        }
        return sessions.filter { $0.asleep > 0 }
    }
}

public extension HealthDatabase {
    /// One table for spreadsheets: time, kind, value, unit.
    func csv() -> String {
        let format = ISO8601DateFormatter()
        func time(_ t: Int) -> String { format.string(from: Date(timeIntervalSince1970: Double(t))) }
        var rows = ["time,kind,value,unit"]
        for r in activity {
            rows.append("\(time(r.t)),steps,\(r.steps),count")
            rows.append("\(time(r.t)),distance,\(Double(r.cm) / 100),m")
            rows.append("\(time(r.t)),active_energy,\(Double(r.cal) / 1000),kcal")
            rows.append("\(time(r.t)),active_time,\(r.sec),s")
        }
        for (kind, unit, readings) in [("heart_rate", "bpm", heartRate), ("resting_heart_rate", "bpm", restingHeartRate),
                                       ("blood_oxygen", "%", oxygen), ("stress", "score", stress)] {
            for r in readings { rows.append("\(time(r.t)),\(kind),\(r.v),\(unit)") }
        }
        for session in HealthAnalytics.sessions(sleep) {
            for s in session.segments {
                rows.append("\(format.string(from: s.start)),sleep_\(s.stage),\(Int(s.seconds)),s")
            }
        }
        for w in workouts { rows.append("\(time(w.t)),workout_\(w.sport),\(w.sec),s") }
        return rows.joined(separator: "\n") + "\n"
    }
}
