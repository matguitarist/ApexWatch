import Foundation

// Alarms, reminders and quiet time. Each keeps the fields it doesn't show, so writing one back never resets them.
// The Swift twin of WatchRoutines.kt.

/// A message's numbers by field; a field that isn't there reads 0, as the watch leaves zeros out.
private struct Numbers {
    private let values: [Int: Int]
    init(_ data: Data) {
        values = Dictionary(Protobuf.decode(data).compactMap { f in f.value.int.map { (f.number, $0) } }, uniquingKeysWith: { $1 })
    }
    subscript(field: Int) -> Int { values[field] ?? 0 }
}

private func number(_ field: Int, _ value: Int) -> [UInt8] { Protobuf.encodeVarintField(field, UInt64(max(0, value))) }

/// Days as the watch counts them: bit 0 is Sunday, bit 6 Saturday.
public enum WatchDays {
    public static let every = 127
    public static let weekdays = 0b0111110
}

/// One alarm (message 22). With no days it rings once, on `date`.
public struct Alarm: Sendable, Hashable, Identifiable {
    public var id = 0
    public var hour = 7
    public var minute = 0
    public var days = 0
    public var isOn = true
    /// Year, month and day of a one-time alarm.
    public var date: DateComponents?
    public var snooze = true
    public var snoozeMinutes = 10
    /// 5 is a long vibration.
    public var action = 5
    public var label = ""

    public init(id: Int = 0, hour: Int = 7, minute: Int = 0, days: Int = 0, isOn: Bool = true, label: String = "") {
        (self.id, self.hour, self.minute, self.days, self.isOn, self.label) = (id, hour, minute, days, isOn, label)
    }

    /// Ready to send: a one-time alarm that is on gets the next day its time comes.
    public func scheduled(now: Date, calendar: Calendar = .current) -> Alarm {
        var alarm = self
        if days != 0 { alarm.date = nil; return alarm }
        if !isOn, date != nil { return alarm }
        let time = calendar.dateComponents([.hour, .minute], from: now)
        let isToday = (hour, minute) > (time.hour ?? 0, time.minute ?? 0)
        let day = isToday ? now : calendar.date(byAdding: .day, value: 1, to: now) ?? now
        alarm.date = calendar.dateComponents([.year, .month, .day], from: day)
        return alarm
    }

    public func addFrame() -> EAFrame { frame(0) }
    public func editFrame() -> EAFrame { frame(1) }
    public func deleteFrame() -> EAFrame { EAFrame(msgId: 22, payload: Data(number(1, 2) + number(2, id))) }

    private func frame(_ operation: Int) -> EAFrame {
        var body = Protobuf.encodeNonZero(2, id) + number(3, hour) + number(4, minute)
        if let date { body += number(5, date.year ?? 0) + number(6, date.month ?? 0) + number(7, date.day ?? 0) }
        body += Protobuf.encodeNonZero(8, days) + number(9, isOn ? 1 : 0) + number(10, snooze ? 1 : 0)
        body += Protobuf.encodeNonZero(11, snoozeMinutes) + Protobuf.encodeNonZero(12, action)
        if !label.isEmpty {
            // The watch has room for 60 bytes; cut between characters.
            var text = label
            while text.utf8.count > 60 { text.removeLast() }
            body += Protobuf.encodeBytesField(13, Data(text.utf8))
        }
        let head = Protobuf.encodeNonZero(1, operation) + (operation == 0 ? [] : number(2, id))
        return EAFrame(msgId: 22, payload: Data(head + Protobuf.encodeBytesField(3, Data(body))))
    }

    /// The alarms among the watch's reminders, earliest first.
    public static func list(_ payload: Data) -> [Alarm] {
        Protobuf.decode(payload).filter { $0.number == 3 }.compactMap { field in
            guard let data = field.value.data else { return nil }
            let f = Numbers(data)
            guard f[1] == 0, 0...23 ~= f[3], 0...59 ~= f[4] else { return nil }
            var alarm = Alarm(id: f[2], hour: f[3], minute: f[4], days: f[8] & WatchDays.every, isOn: f[9] != 0)
            if f[5] > 0 { alarm.date = DateComponents(year: f[5], month: f[6], day: f[7]) }
            alarm.snooze = f[10] != 0
            alarm.snoozeMinutes = f[11]
            alarm.action = f[12]
            alarm.label = Protobuf.decode(data).first { $0.number == 13 }?.value.data.map { String(decoding: $0, as: UTF8.self) } ?? ""
            return alarm
        }
        .sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }
}

/// From one time of day to another, in minutes after midnight; across midnight when the end is earlier.
public struct TimeWindow: Sendable, Hashable {
    public var from: Int
    public var to: Int

    public init(from: Int, to: Int) { (self.from, self.to) = (from, to) }

    fileprivate init(_ fromHour: Int, _ fromMinute: Int, _ toHour: Int, _ toMinute: Int) {
        func minutes(_ h: Int, _ m: Int) -> Int { min(23, max(0, h)) * 60 + min(59, max(0, m)) }
        self.init(from: minutes(fromHour, fromMinute), to: minutes(toHour, toMinute))
    }

    fileprivate func fields(_ first: Int) -> [UInt8] {
        number(first, from / 60) + number(first + 1, from % 60) + number(first + 2, to / 60) + number(first + 3, to % 60)
    }

    public static let daytime = TimeWindow(from: 9 * 60, to: 21 * 60)
    public static let nighttime = TimeWindow(from: 22 * 60, to: 7 * 60)
}

/// A nudge after sitting too long (message 18). The watch writes on as 11 and off as 10.
public struct MoveReminder: Sendable, Hashable {
    public var isOn = false
    public var minutes = 60
    public var window = TimeWindow.daytime
    public var days = WatchDays.every
    public var steps = 50
    public var noon = [0, 0, 0, 0, 0]

    public init() {}

    public init(protobuf data: Data) {
        let f = Numbers(data)
        // Never set up: the defaults, not a reminder every 0 minutes.
        guard f[1] > 0 else { return }
        isOn = f[8] == 11 || f[8] == 1
        (minutes, days, steps) = (f[1], f[2], f[7])
        window = TimeWindow(f[3], f[4], f[5], f[6])
        noon = (9...13).map { f[$0] }
    }

    public func encodeFrame() -> EAFrame {
        let head = number(1, minutes) + Protobuf.encodeNonZero(2, days) + window.fields(3)
        let tail = Protobuf.encodeNonZero(7, steps) + number(8, isOn ? 11 : 10) + noon.enumerated().flatMap { number(9 + $0, $1) }
        return EAFrame(msgId: 18, payload: Data(head + tail))
    }
}

/// A nudge to drink water (message 45, type 0).
public struct WaterReminder: Sendable, Hashable {
    public var isOn = false
    public var minutes = 60
    public var window = TimeWindow.daytime
    public var days = WatchDays.every
    public var cups = 1

    public init() {}

    /// nil when the message is about another reminder.
    public init?(protobuf data: Data) {
        let f = Numbers(data)
        guard f[1] == 0 else { return nil }
        guard f[3] > 0 else { return }
        (isOn, minutes, days, cups) = (f[2] != 0, f[3], f[4], f[10])
        window = TimeWindow(f[5], f[6], f[7], f[8])
    }

    public func encodeFrame() -> EAFrame {
        let head = number(1, 0) + number(2, isOn ? 1 : 0) + number(3, minutes) + Protobuf.encodeNonZero(4, days)
        return EAFrame(msgId: 45, payload: Data(head + window.fields(5) + Protobuf.encodeNonZero(10, cups)))
    }
}

/// Message 13: `now` is the watch's own switch; the schedule only counts while that one is off.
public struct DoNotDisturb: Sendable, Hashable {
    public var isScheduled = false
    public var window = TimeWindow.nighttime
    public var now = false

    public init() {}

    public init(protobuf data: Data) {
        let f = Numbers(data)
        (isScheduled, now) = (f[1] != 0, f[6] != 0)
        let kept = TimeWindow(f[2], f[3], f[4], f[5])
        if kept.from != kept.to { window = kept }
    }

    public func encodeFrame() -> EAFrame {
        EAFrame(msgId: 13, payload: Data(number(1, isScheduled ? 1 : 0) + window.fields(2) + number(6, now ? 1 : 0)))
    }
}

/// Lights the screen when you lift your wrist (message 28).
public struct RaiseToWake: Sendable, Hashable {
    public var isOn: Bool
    public init(isOn: Bool) { self.isOn = isOn }
    public init(protobuf data: Data) { isOn = Numbers(data)[1] != 0 }
    public func encodeFrame() -> EAFrame { EAFrame(msgId: 28, payload: Data(number(1, isOn ? 1 : 0))) }
}
