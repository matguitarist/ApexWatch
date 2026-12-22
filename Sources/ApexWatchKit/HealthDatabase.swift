import Foundation

/// Every health record, sorted by time with one record per moment. Also the export format, shared with Android.
public struct HealthDatabase: Codable, Sendable, Equatable {
    public var version = 1
    public var activity: [ActivityRecord] = []
    public var heartRate: [Reading] = []
    public var restingHeartRate: [Reading] = []
    public var oxygen: [Reading] = []
    public var stress: [Reading] = []
    public var sleep: [SleepMark] = []
    public var workouts: [Workout] = []
    public var totals: [DayTotal] = []
    public var goals: DailyGoals?

    public init() {}

    public var isEmpty: Bool {
        activity.isEmpty && heartRate.isEmpty && restingHeartRate.isEmpty && oxygen.isEmpty
            && stress.isEmpty && sleep.isEmpty && workouts.isEmpty && totals.isEmpty
    }

    public mutating func merge(_ history: HealthHistory) {
        switch history {
        case .activity(let r): Self.merge(r, into: &activity)
        case .sleep(let r): Self.merge(r, into: &sleep)
        case .heartRate(let r): Self.merge(r, into: &heartRate)
        case .workouts(let r): Self.merge(r, into: &workouts)
        case .oxygen(let r): Self.merge(r, into: &oxygen)
        case .stress(let r): Self.merge(r, into: &stress)
        case .restingHeartRate(let r): Self.merge(r, into: &restingHeartRate)
        case .other: break
        }
    }

    /// Adds another copy of the data, such as an export from the phone.
    public mutating func merge(_ other: HealthDatabase) {
        Self.merge(other.activity, into: &activity)
        Self.merge(other.heartRate, into: &heartRate)
        Self.merge(other.restingHeartRate, into: &restingHeartRate)
        Self.merge(other.oxygen, into: &oxygen)
        Self.merge(other.stress, into: &stress)
        Self.merge(other.sleep, into: &sleep)
        Self.merge(other.workouts, into: &workouts)
        other.totals.forEach { merge($0) }
        if goals == nil { goals = other.goals }
    }

    /// A day's totals only grow.
    public mutating func merge(_ total: DayTotal) {
        guard let i = totals.firstIndex(where: { $0.day >= total.day }) else { return totals.append(total) }
        guard totals[i].day == total.day else { return totals.insert(total, at: i) }
        let old = totals[i]
        totals[i] = DayTotal(day: old.day, steps: max(old.steps, total.steps), cal: max(old.cal, total.cal),
                             cm: max(old.cm, total.cm), sec: max(old.sec, total.sec))
    }

    /// A record at a time already known replaces the old one, so a repeated upload adds nothing.
    static func merge<R: HealthRecord>(_ new: [R], into records: inout [R]) {
        guard !new.isEmpty else { return }
        let sorted = new.sorted { $0.t < $1.t }
        if let last = records.last, sorted[0].t <= last.t {
            var byTime = Dictionary(records.map { ($0.t, $0) }, uniquingKeysWith: { $1 })
            for r in new { byTime[r.t] = r }
            records = byTime.values.sorted { $0.t < $1.t }
        } else {
            for r in sorted {
                if records.last?.t == r.t { records[records.count - 1] = r } else { records.append(r) }
            }
        }
    }
}

/// Where health data lives: `<name>.json` with the records, `<name>.journal` with raw frames not yet
/// saved in it, and `<name>.archive` with all the older frames.
///
/// The watch forgets a frame once it is acknowledged, so the journal is written and flushed to disk
/// first. The archive holds what the app doesn't decode yet, and rebuilds the records if the file is lost.
public final class HealthStore: @unchecked Sendable {
    public let fileURL: URL
    public var journalURL: URL { fileURL.deletingPathExtension().appendingPathExtension("journal") }
    public var archiveURL: URL { fileURL.deletingPathExtension().appendingPathExtension("archive") }

    public init(fileURL: URL) { self.fileURL = fileURL }

    /// The saved records plus anything in the journal that a crash kept out of them.
    public func load() -> HealthDatabase {
        var database = HealthDatabase()
        var frames = Self.frames(in: journalURL)
        let data = try? Data(contentsOf: fileURL)
        if let data, let saved = try? JSONDecoder().decode(HealthDatabase.self, from: data) {
            database = saved
        } else {
            frames = Self.frames(in: archiveURL) + frames
            if data != nil {
                // Unreadable: keep it aside so the next save can't destroy it.
                let aside = fileURL.deletingPathExtension().appendingPathExtension("damaged-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.moveItem(at: fileURL, to: aside)
            }
        }
        for frame in frames { if let history = HealthHistory(frame) { database.merge(history) } }
        return database
    }

    public func save(_ database: HealthDatabase) throws {
        try makeFolder()
        try JSONEncoder().encode(database).write(to: fileURL, options: .atomic)
        guard let saved = try? Data(contentsOf: journalURL), !saved.isEmpty else { return }
        try Self.append(saved, to: archiveURL)
        try FileManager.default.removeItem(at: journalURL)
    }

    /// Adds a raw frame and waits until it is on disk.
    public func record(_ frame: EAFrame) throws {
        try makeFolder()
        let hex = frame.payload.map { String(format: "%02x", $0) }.joined()
        try Self.append(Data("\(frame.msgId) \(hex)\n".utf8), to: journalURL)
    }

    private static func append(_ data: Data, to url: URL) throws {
        if !FileManager.default.fileExists(atPath: url.path) { try Data().write(to: url) }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
        try handle.synchronize()
    }

    public static func frames(in url: URL) -> [EAFrame] {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ")
            guard let id = parts.first.flatMap({ UInt16($0) }) else { return nil }
            return Data(hex: parts.count > 1 ? String(parts[1]) : "").map { EAFrame(msgId: id, payload: $0) }
        }
    }

    private func makeFolder() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
    }
}

public extension Data {
    init?(hex: String) {
        let digits = Array(hex.utf8)
        guard digits.count % 2 == 0 else { return nil }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(digits.count / 2)
        for i in stride(from: 0, to: digits.count, by: 2) {
            guard let byte = UInt8(String(decoding: digits[i...i + 1], as: UTF8.self), radix: 16) else { return nil }
            bytes.append(byte)
        }
        self.init(bytes)
    }
}
