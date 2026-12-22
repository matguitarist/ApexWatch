import Foundation

public struct EAFrame: Sendable, Equatable {
    public let msgId: UInt16
    public let payload: Data

    public init(msgId: UInt16, payload: Data) {
        self.msgId = msgId
        self.payload = payload
    }

    public func encode() -> Data {
        let payloadLen = UInt16(2 + payload.count)
        var bytes: [UInt8] = [
            0xEA,
            UInt8(payloadLen & 0xFF),
            UInt8((payloadLen >> 8) & 0xFF),
            UInt8(msgId & 0xFF),
            UInt8((msgId >> 8) & 0xFF),
        ]
        bytes.append(contentsOf: payload)
        bytes.append(0xEF)
        return Data(bytes)
    }

    public static func decode(from buffer: Data) -> (frame: EAFrame, consumed: Int)? {
        let b = [UInt8](buffer)
        guard b.count >= 6, b[0] == 0xEA else { return nil }
        let payloadLen = Int(b[1]) | (Int(b[2]) << 8)
        let totalLen = 3 + payloadLen + 1
        guard b.count >= totalLen else { return nil }
        guard b[totalLen - 1] == 0xEF, payloadLen >= 2 else { return nil }
        let msgId = UInt16(b[3]) | (UInt16(b[4]) << 8)
        let payload = Data(b[5..<(totalLen - 1)])
        return (EAFrame(msgId: msgId, payload: payload), totalLen)
    }

    public static func getRequest(targetMsgId: UInt64) -> EAFrame {
        EAFrame(msgId: 2, payload: Data(Protobuf.encodeVarintField(1, targetMsgId)))
    }
}

/// Joins the pieces of one channel into frames, and skips bytes that belong to no frame.
public struct FrameBuffer: Sendable {
    private var bytes = Data()

    public init() {}

    public mutating func append(_ piece: Data) -> [EAFrame] {
        bytes.append(piece)
        var frames: [EAFrame] = []
        while let start = bytes.firstIndex(of: 0xEA) {
            bytes = Data(bytes[start...])
            if let (frame, consumed) = EAFrame.decode(from: bytes) {
                frames.append(frame)
                bytes = Data(bytes.dropFirst(consumed))
                continue
            }
            guard bytes.count >= 3 else { return frames }
            let total = 4 + Int(bytes[1]) + Int(bytes[2]) << 8
            // The whole frame is here but broken: look for the next start byte.
            guard bytes.count >= total else { return frames }
            bytes = Data(bytes.dropFirst())
        }
        bytes = Data()
        return frames
    }
}

public struct WatchInfo: Sendable, Equatable {
    public let watchId: String
    public let watchType: String
    public let firmwareVersion: String
    public let userId: String
    public let bleMac: String
    public let lcdWidth: Int
    public let lcdHeight: Int
    public let previewWidth: Int
    public let previewHeight: Int
    public let previewRadius: Int
    public let maxWatchSizeKB: Int
    public let pixelType: Int

    public init(watchId: String, watchType: String, firmwareVersion: String, userId: String, bleMac: String,
                lcdWidth: Int, lcdHeight: Int, previewWidth: Int, previewHeight: Int, previewRadius: Int,
                maxWatchSizeKB: Int, pixelType: Int) {
        self.watchId = watchId
        self.watchType = watchType
        self.firmwareVersion = firmwareVersion
        self.userId = userId
        self.bleMac = bleMac
        self.lcdWidth = lcdWidth
        self.lcdHeight = lcdHeight
        self.previewWidth = previewWidth
        self.previewHeight = previewHeight
        self.previewRadius = previewRadius
        self.maxWatchSizeKB = maxWatchSizeKB
        self.pixelType = pixelType
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        func str(_ n: Int) -> String { fields.first(where: { $0.number == n })?.value.string ?? "" }
        func num(_ n: Int) -> Int { fields.first(where: { $0.number == n })?.value.int ?? 0 }
        watchId = str(1)
        watchType = str(2)
        firmwareVersion = str(3)
        userId = str(5)
        bleMac = str(7)
        lcdWidth = num(10)
        lcdHeight = num(11)
        previewWidth = num(13)
        previewHeight = num(14)
        previewRadius = num(15)
        maxWatchSizeKB = num(17)
        pixelType = num(18)
    }
}

public struct WatchTime: Sendable, Equatable {
    public let year: Int
    public let month: Int
    public let day: Int
    public let hour: Int
    public let minute: Int
    public let second: Int
    public let is24Hour: Bool
    public let tzDirection: Int // 1 = East (+), 2 = West (-)
    public let tzHour: Int
    public let tzMinute: Int

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        func num(_ n: Int) -> Int { fields.first(where: { $0.number == n })?.value.int ?? 0 }
        year = num(1)
        month = num(2)
        day = num(3)
        hour = num(4)
        minute = num(5)
        second = num(6)
        is24Hour = num(7) == 1
        tzDirection = num(8)
        tzHour = num(9)
        tzMinute = num(10)
    }

    public init(date: Date, timeZone: TimeZone = .current) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        year = c.year ?? 2026
        month = c.month ?? 1
        day = c.day ?? 1
        hour = c.hour ?? 0
        minute = c.minute ?? 0
        second = c.second ?? 0
        is24Hour = true
        let offsetSec = timeZone.secondsFromGMT(for: date)
        tzDirection = offsetSec >= 0 ? 1 : 2
        let absMin = abs(offsetSec) / 60
        tzHour = absMin / 60
        tzMinute = absMin % 60
    }

    public func encodeFrame() -> EAFrame {
        var pb: [UInt8] = []
        pb += Protobuf.encodeVarintField(1, UInt64(year))
        pb += Protobuf.encodeVarintField(2, UInt64(month))
        pb += Protobuf.encodeVarintField(3, UInt64(day))
        pb += Protobuf.encodeVarintField(4, UInt64(hour))
        pb += Protobuf.encodeVarintField(5, UInt64(minute))
        pb += Protobuf.encodeVarintField(6, UInt64(second))
        pb += Protobuf.encodeVarintField(7, is24Hour ? 1 : 0)
        pb += Protobuf.encodeVarintField(8, UInt64(tzDirection))
        pb += Protobuf.encodeVarintField(9, UInt64(tzHour))
        if tzMinute > 0 {
            pb += Protobuf.encodeVarintField(10, UInt64(tzMinute))
        }
        return EAFrame(msgId: 5, payload: Data(pb))
    }

    public var formatted: String {
        let sign = tzDirection == 2 ? "-" : "+"
        let tz = tzMinute > 0 ? String(format: "UTC%@%d:%02d", sign, tzHour, tzMinute) : String(format: "UTC%@%d", sign, tzHour)
        return String(format: "%04d-%02d-%02d %02d:%02d:%02d (%@, %@)", year, month, day, hour, minute, second, is24Hour ? "24h" : "12h", tz)
    }
}

public struct BatteryInfo: Sendable, Equatable {
    public let charging: Bool
    public let level: Int

    public init(charging: Bool, level: Int) {
        self.charging = charging
        self.level = level
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        charging = (fields.first(where: { $0.number == 1 })?.value.int ?? 0) != 0
        level = fields.first(where: { $0.number == 2 })?.value.int ?? 0
    }
}

public struct UserProfile: Sendable, Equatable {
    public let age: Int
    public let heightCm: Int
    public let weightGrams: Int

    public init(age: Int, heightCm: Int, weightGrams: Int) {
        self.age = age
        self.heightCm = heightCm
        self.weightGrams = weightGrams
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        age = fields.first(where: { $0.number == 2 })?.value.int ?? 0
        heightCm = fields.first(where: { $0.number == 3 })?.value.int ?? 0
        weightGrams = fields.first(where: { $0.number == 4 })?.value.int ?? 0
    }
}

public struct DailyGoals: Sendable, Hashable, Codable {
    public var steps: Int
    public var calories: Int
    public var distanceMeters: Int
    public var sportSeconds: Int
    public var sleepSeconds: Int

    public init(steps: Int, calories: Int, distanceMeters: Int, sportSeconds: Int, sleepSeconds: Int) {
        self.steps = steps
        self.calories = calories
        self.distanceMeters = distanceMeters
        self.sportSeconds = sportSeconds
        self.sleepSeconds = sleepSeconds
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        func subGoal(_ n: Int) -> Int {
            guard let sub = fields.first(where: { $0.number == n })?.value.data else { return 0 }
            return Protobuf.decode(sub).first(where: { $0.number == 2 })?.value.int ?? 0
        }
        steps = subGoal(1)
        calories = subGoal(2)
        distanceMeters = subGoal(3)
        sportSeconds = subGoal(4)
        sleepSeconds = subGoal(5)
    }

    public func encodeFrame() -> EAFrame {
        func encodeSub(_ fieldNum: Int, _ val: Int) -> [UInt8] {
            let inner = Protobuf.encodeVarintField(1, 1) + Protobuf.encodeVarintField(2, UInt64(max(0, val)))
            return Protobuf.encodeBytesField(fieldNum, Data(inner))
        }
        var pb: [UInt8] = []
        pb += encodeSub(1, steps)
        pb += encodeSub(2, calories)
        pb += encodeSub(3, distanceMeters)
        pb += encodeSub(4, sportSeconds)
        pb += encodeSub(5, sleepSeconds)
        return EAFrame(msgId: 15, payload: Data(pb))
    }
}

public struct ScreenBrightness: Sendable, Equatable {
    public var level: Int

    public init(level: Int) {
        self.level = max(10, min(100, level))
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        level = max(10, min(100, fields.first(where: { $0.number == 1 })?.value.int ?? 60))
    }

    public func encodeFrame() -> EAFrame {
        EAFrame(msgId: 7, payload: Data(Protobuf.encodeVarintField(1, UInt64(max(10, min(100, level))))))
    }
}

public struct ScreenTimeout: Sendable, Equatable {
    public var seconds: Int

    public init(seconds: Int) {
        self.seconds = max(5, min(60, seconds))
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        seconds = max(5, min(60, fields.first(where: { $0.number == 1 })?.value.int ?? 10))
    }

    public func encodeFrame() -> EAFrame {
        EAFrame(msgId: 8, payload: Data(Protobuf.encodeVarintField(1, UInt64(max(5, min(60, seconds))))))
    }
}

public struct HeartRateAlert: Sendable, Equatable {
    public var enabled: Bool
    public var maxBpm: Int
    public var minBpm: Int

    public init(enabled: Bool, maxBpm: Int, minBpm: Int) {
        self.enabled = enabled
        self.maxBpm = max(100, min(220, maxBpm))
        self.minBpm = max(35, min(90, minBpm))
    }

    public init(protobuf data: Data) {
        let fields = Protobuf.decode(data)
        enabled = (fields.first(where: { $0.number == 1 })?.value.int ?? 0) != 0
        let hi = fields.first(where: { $0.number == 2 })?.value.int ?? 160
        let lo = fields.first(where: { $0.number == 3 })?.value.int ?? 45
        maxBpm = max(100, min(220, hi == 0 ? 160 : hi))
        minBpm = max(35, min(90, lo == 0 ? 45 : lo))
    }

    public func encodeFrame() -> EAFrame {
        var pb: [UInt8] = []
        pb += Protobuf.encodeVarintField(1, enabled ? 1 : 0)
        pb += Protobuf.encodeVarintField(2, UInt64(maxBpm))
        pb += Protobuf.encodeVarintField(3, UInt64(minBpm))
        return EAFrame(msgId: 26, payload: Data(pb))
    }
}

/// How strongly the watch vibrates (message 53).
public enum VibrationStrength: Int, Sendable, CaseIterable {
    case light = 0, medium = 1, strong = 2, off = 3

    public init(protobuf data: Data) {
        let raw = Protobuf.decode(data).first(where: { $0.number == 1 })?.value.int ?? 0
        self = VibrationStrength(rawValue: raw) ?? .medium
    }

    public func encodeFrame() -> EAFrame {
        EAFrame(msgId: 53, payload: Data(Protobuf.encodeNonZero(1, rawValue)))
    }
}

/// What the watch measures by itself: heart rate (message 17), oxygen during sleep (50) and stress (51).
public struct HealthMonitoring: Sendable, Hashable {
    /// Minutes between heart rate readings, 0 for off.
    public var heartRateMinutes: Int
    public var sleepOxygen: Bool
    public var stress: Bool

    public init(heartRateMinutes: Int = 0, sleepOxygen: Bool = false, stress: Bool = false) {
        self.heartRateMinutes = heartRateMinutes
        self.sleepOxygen = sleepOxygen
        self.stress = stress
    }

    public static let recommended = HealthMonitoring(heartRateMinutes: 10, sleepOxygen: true, stress: true)
    static let intervalMinutes = 30

    /// Takes one of the three replies; false for any other message.
    @discardableResult
    public mutating func read(_ frame: EAFrame) -> Bool {
        let first = Protobuf.decode(frame.payload).first(where: { $0.number == 1 })?.value.int ?? 0
        switch frame.msgId {
        case 17: heartRateMinutes = first
        case 50: sleepOxygen = first != 0
        case 51: stress = first != 0
        default: return false
        }
        return true
    }

    public func encodeFrames() -> [EAFrame] {
        func toggle(_ id: UInt16, _ on: Bool) -> EAFrame {
            let fields = on ? Protobuf.encodeNonZero(1, 1) + Protobuf.encodeNonZero(2, Self.intervalMinutes) : []
            return EAFrame(msgId: id, payload: Data(fields))
        }
        return [
            EAFrame(msgId: 17, payload: Data(Protobuf.encodeNonZero(1, heartRateMinutes))),
            toggle(50, sleepOxygen),
            toggle(51, stress),
        ]
    }
}

/// Makes the watch ring and vibrate (message 12).
public enum FindWatch {
    public static func frame(on: Bool) -> EAFrame {
        EAFrame(msgId: 12, payload: Data(Protobuf.encodeNonZero(1, on ? 10 : 11)))
    }
}

public func crc16CCITTFalse(_ data: Data) -> UInt16 {
    var crc: UInt16 = 0xFFFF
    for byte in data {
        crc ^= UInt16(byte) << 8
        for _ in 0..<8 {
            if (crc & 0x8000) != 0 {
                crc = (crc << 1) ^ 0x1021
            } else {
                crc <<= 1
            }
        }
    }
    return crc
}

public struct DialUploadRequest: Sendable {
    public let resAddr: UInt32
    public let payload: Data
    public let crc16: UInt16
    public let waitBytes: UInt64

    public init?(dialFileData: Data, waitBytes: UInt64 = 2048) {
        guard dialFileData.count > 0x100 else { return nil }
        let addr = UInt32(dialFileData[0])
            | (UInt32(dialFileData[1]) << 8)
            | (UInt32(dialFileData[2]) << 16)
            | (UInt32(dialFileData[3]) << 24)
        var body = dialFileData.subdata(in: 4..<dialFileData.count)
        if body.count > 0x80 && body[0x68] == 0 {
            let idBytes = Array("9990001000000000001".utf8)
            body.replaceSubrange(0x68..<(0x68 + idBytes.count), with: idBytes)
        }
        self.resAddr = addr
        self.payload = body
        self.crc16 = crc16CCITTFalse(body)
        self.waitBytes = waitBytes
    }

    public func encodeStartFrame() -> EAFrame {
        let signedCrc32 = UInt64(UInt32(bitPattern: Int32(Int16(bitPattern: crc16))))
        var pb: [UInt8] = []
        pb += Protobuf.encodeVarintField(1, 7)
        pb += Protobuf.encodeVarintField(3, UInt64(payload.count))
        pb += Protobuf.encodeVarintField(4, UInt64(payload.count))
        pb += Protobuf.encodeVarintField(5, signedCrc32)
        pb += Protobuf.encodeVarintField(6, UInt64(resAddr))
        pb += Protobuf.encodeVarintField(7, waitBytes)
        pb += Protobuf.encodeVarintField(8, 1)
        pb += Protobuf.encodeVarintField(9, 1)
        return EAFrame(msgId: 9001, payload: Data(pb))
    }
}

public struct OTAResponse: Sendable {
    public let requestId: Int
    public let status: Int
    public let receivedBytes: Int

    public init(protobuf data: Data) {
        let f = Protobuf.decode(data)
        requestId = f.first(where: { $0.number == 1 })?.value.int ?? 0
        status = f.first(where: { $0.number == 2 })?.value.int ?? 0
        receivedBytes = f.first(where: { $0.number == 3 })?.value.int ?? 0
    }
}
