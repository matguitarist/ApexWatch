import Foundation

// What the watch records and uploads on 8803. The layouts follow the notes of the
// Apache-2.0 project Vestcodes/blerivo, checked against a real Apex Fit PLUS.
// The JSON keys are shared with the Android app: change both sides or neither.

public protocol HealthRecord: Codable, Sendable, Equatable {
    /// Unix seconds.
    var t: Int { get }
}

/// Movement since the previous record. Energy is in cal (1000 to a kcal), distance in cm.
public struct ActivityRecord: HealthRecord {
    public var t: Int
    public var steps: Int
    public var cal: Int
    public var cm: Int
    public var sec: Int
    public var bpm: Int

    public init(t: Int, steps: Int, cal: Int, cm: Int, sec: Int, bpm: Int) {
        (self.t, self.steps, self.cal, self.cm, self.sec, self.bpm) = (t, steps, cal, cm, sec, bpm)
    }
}

/// A heart rate, resting heart rate, oxygen or stress reading.
public struct Reading: HealthRecord {
    public var t: Int
    public var v: Int

    public init(t: Int, v: Int) { (self.t, self.v) = (t, v) }
}

public enum SleepStage: Int, Sendable, CaseIterable {
    case awake = 2, rem = 3, light = 4, deep = 5
}

/// A change of sleep stage, which lasts until the next mark. Nodes that aren't a stage only end the one before.
public struct SleepMark: HealthRecord {
    public var t: Int
    public var node: Int

    public init(t: Int, node: Int) { (self.t, self.node) = (t, node) }
    public var stage: SleepStage? { SleepStage(rawValue: node) }
}

public struct Workout: HealthRecord {
    public var t: Int
    public var end: Int
    public var sport: Int
    public var steps: Int
    public var cal: Int
    public var cm: Int
    public var sec: Int
    public var avgBpm: Int
    public var maxBpm: Int
    public var minBpm: Int
    /// Time in each heart rate zone, easy to maximum. The watch doesn't say the unit, so only the shares count.
    public var zones: [Int]

    public init(t: Int, end: Int, sport: Int, steps: Int, cal: Int, cm: Int, sec: Int,
                avgBpm: Int, maxBpm: Int, minBpm: Int, zones: [Int]) {
        (self.t, self.end, self.sport, self.steps, self.cal, self.cm) = (t, end, sport, steps, cal, cm)
        (self.sec, self.avgBpm, self.maxBpm, self.minBpm, self.zones) = (sec, avgBpm, maxBpm, minBpm, zones)
    }
}

/// The running totals the watch shows for one of its days ("2026-12-21").
public struct DayTotal: Codable, Sendable, Equatable {
    public var day: String
    public var steps: Int
    public var cal: Int
    public var cm: Int
    public var sec: Int

    public init(day: String, steps: Int, cal: Int, cm: Int, sec: Int) {
        (self.day, self.steps, self.cal, self.cm, self.sec) = (day, steps, cal, cm, sec)
    }

    /// Message 40.
    public init(day: String, protobuf data: Data) {
        let f = Fields(data)
        self.init(day: day, steps: f[1], cal: f[2], cm: f[3], sec: f[4])
    }
}

/// The numeric fields of a message; a missing one is 0, as in proto3.
struct Fields {
    private let values: [Int: Int]

    init(_ data: Data) {
        var values: [Int: Int] = [:]
        for field in Protobuf.decode(data) { if let v = field.value.int { values[field.number] = v } }
        self.values = values
    }

    subscript(_ number: Int) -> Int { values[number] ?? 0 }
}

/// The records of one 8803 frame.
public enum HealthHistory: Sendable, Equatable {
    case activity([ActivityRecord])
    case sleep([SleepMark])
    case heartRate([Reading])
    case workouts([Workout])
    case oxygen([Reading])
    case stress([Reading])
    case restingHeartRate([Reading])
    /// GPS, cadence, pace and others: kept in the journal, not shown.
    case other(UInt16)

    public static let commands: ClosedRange<UInt16> = 3001...3999

    public init?(_ frame: EAFrame) {
        guard Self.commands.contains(frame.msgId) else { return nil }
        let records = Protobuf.decode(frame.payload).filter { $0.number == 2 }.compactMap(\.value.data).map(Fields.init)
        // The watch marks a bad record with the highest time.
        func good(_ t: Int) -> Bool { t > 0 && t < Int(UInt32.max) }
        func readings(_ range: ClosedRange<Int>) -> [Reading] {
            records.filter { good($0[1]) && range.contains($0[2]) }.map { Reading(t: $0[1], v: $0[2]) }
        }
        switch frame.msgId {
        case 3001:
            self = .activity(records.filter { good($0[1]) }.map {
                ActivityRecord(t: $0[1], steps: $0[2], cal: $0[3], cm: $0[4], sec: $0[5], bpm: $0[6])
            })
        case 3002: self = .sleep(records.filter { good($0[1]) }.map { SleepMark(t: $0[1], node: $0[2]) })
        case 3003: self = .heartRate(readings(1...255))
        case 3005:
            self = .workouts(records.filter { good($0[2]) && good($0[3]) && $0[3] >= $0[2] }.map { f in
                Workout(t: f[2], end: f[3], sport: f[1], steps: f[4], cal: f[5], cm: f[6], sec: f[7],
                        avgBpm: f[14], maxBpm: f[21], minBpm: f[22], zones: (8...13).map { f[$0] })
            })
        case 3006: self = .oxygen(readings(1...100))
        case 3007: self = .stress(readings(1...100))
        case 3010: self = .restingHeartRate(readings(1...255))
        default: self = .other(frame.msgId)
        }
    }

    /// Tells the watch the frame is safe, and the watch then forgets it. Save first.
    public static func acknowledgement(for frame: EAFrame) -> EAFrame {
        let flag = Fields(frame.payload)[1]
        return EAFrame(msgId: 3000, payload: Data(Protobuf.encodeNonZero(1, Int(frame.msgId)) + Protobuf.encodeNonZero(2, flag)))
    }
}

/// One upload from the watch: asks for each type in turn, and moves on when the watch says it is done.
public struct HealthUpload: Sendable {
    /// Activity, sleep, heart rate, GPS, workouts, oxygen, stress, cadence, pace, resting heart rate.
    public static let kinds = Array(1...10)
    private var next = 0

    public init() {}

    public var fraction: Double { Double(max(0, next - 1)) / Double(Self.kinds.count) }

    /// The next request, or nil when every type has been asked for.
    public mutating func nextRequest() -> EAFrame? {
        guard next < Self.kinds.count else { return nil }
        let kind = Self.kinds[next]
        next += 1
        return EAFrame(msgId: 29, payload: Data(Protobuf.encodeNonZero(kind, kind)))
    }

    /// The watch has sent everything it had for the request.
    public static func isFinished(_ frame: EAFrame) -> Bool {
        frame.msgId == 2001 && Fields(frame.payload)[1] == 8
    }
}

/// A reading people start from the app (message 48), with its result (message 2009).
public enum SpotCheck: Int, Sendable, CaseIterable {
    case heartRate = 1, stress = 2, oxygen = 3

    public enum Result: Sendable, Equatable { case started, failed, value(Int) }

    public var startFrame: EAFrame {
        EAFrame(msgId: 48, payload: Data(Protobuf.encodeNonZero(1, rawValue) + Protobuf.encodeNonZero(2, 1)))
    }

    public func result(_ frame: EAFrame) -> Result? {
        guard frame.msgId == 2009 else { return nil }
        let f = Fields(frame.payload)
        guard f[1] == rawValue else { return nil }
        switch f[3] {
        case 2: return .started
        case 1 where f[2] > 0: return .value(f[2])
        default: return .failed
        }
    }
}
