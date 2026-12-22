import Foundation

public enum ProtoValue: Sendable {
    case varint(UInt64)
    case fixed64(Data)
    case bytes(Data)
    case fixed32(Data)

    public var uint64: UInt64? {
        if case .varint(let v) = self { return v }
        return nil
    }

    public var int: Int? {
        uint64.map { Int(clamping: $0) }
    }

    public var data: Data? {
        if case .bytes(let d) = self { return d }
        return nil
    }

    public var string: String? {
        guard case .bytes(let d) = self else { return nil }
        return String(data: d, encoding: .utf8)
    }
}

public struct ProtoField: Sendable {
    public let number: Int
    public let value: ProtoValue

    public init(number: Int, value: ProtoValue) {
        self.number = number
        self.value = value
    }
}

public enum Protobuf {
    public static func decode(_ data: Data) -> [ProtoField] {
        var fields: [ProtoField] = []
        let bytes = [UInt8](data)
        var i = 0

        func readVarint() -> UInt64? {
            var result: UInt64 = 0
            var shift: UInt64 = 0
            while i < bytes.count {
                let b = bytes[i]
                i += 1
                result |= UInt64(b & 0x7F) << shift
                if (b & 0x80) == 0 { return result }
                shift += 7
                if shift >= 64 { return nil }
            }
            return nil
        }

        while i < bytes.count {
            guard let tag = readVarint() else { break }
            let fieldNumber = Int(tag >> 3)
            let wireType = tag & 0x07
            switch wireType {
            case 0:
                guard let v = readVarint() else { return fields }
                fields.append(ProtoField(number: fieldNumber, value: .varint(v)))
            case 1:
                guard i + 8 <= bytes.count else { return fields }
                fields.append(ProtoField(number: fieldNumber, value: .fixed64(Data(bytes[i..<i+8]))))
                i += 8
            case 2:
                guard let len = readVarint(), len <= UInt64(bytes.count - i) else { return fields }
                fields.append(ProtoField(number: fieldNumber, value: .bytes(Data(bytes[i..<i+Int(len)]))))
                i += Int(len)
            case 5:
                guard i + 4 <= bytes.count else { return fields }
                fields.append(ProtoField(number: fieldNumber, value: .fixed32(Data(bytes[i..<i+4]))))
                i += 4
            default:
                return fields
            }
        }
        return fields
    }

    public static func encodeVarint(_ value: UInt64) -> [UInt8] {
        var v = value
        var out: [UInt8] = []
        repeat {
            var byte = UInt8(v & 0x7F)
            v >>= 7
            if v != 0 { byte |= 0x80 }
            out.append(byte)
        } while v != 0
        return out
    }

    public static func encodeVarintField(_ fieldNumber: Int, _ value: UInt64) -> [UInt8] {
        encodeVarint(UInt64((fieldNumber << 3) | 0)) + encodeVarint(value)
    }

    /// proto3 leaves a zero out.
    public static func encodeNonZero(_ fieldNumber: Int, _ value: Int) -> [UInt8] {
        value > 0 ? encodeVarintField(fieldNumber, UInt64(value)) : []
    }

    public static func encodeBytesField(_ fieldNumber: Int, _ data: Data) -> [UInt8] {
        encodeVarint(UInt64((fieldNumber << 3) | 2)) + encodeVarint(UInt64(data.count)) + [UInt8](data)
    }

    public static func prettyPrint(_ data: Data, indent: String = "  ") -> String {
        let fields = decode(data)
        if fields.isEmpty { return "\(indent)(empty)" }
        return fields.map { f in
            switch f.value {
            case .varint(let v):
                return "\(indent)f\(f.number): \(v)"
            case .fixed64(let d):
                return "\(indent)f\(f.number) (64b): \(d.hexString)"
            case .fixed32(let d):
                return "\(indent)f\(f.number) (32b): \(d.hexString)"
            case .bytes(let d):
                let printable = !d.isEmpty && d.allSatisfy { $0 >= 0x20 && $0 < 0x7F }
                if printable, let s = String(data: d, encoding: .utf8) {
                    return "\(indent)f\(f.number): \"\(s)\""
                }
                return "\(indent)f\(f.number) (bytes[\(d.count)]): \(d.hexString)"
            }
        }.joined(separator: "\n")
    }

    public static func inlineSummary(_ data: Data) -> String {
        let fields = decode(data)
        if fields.isEmpty { return data.isEmpty ? "(empty)" : "[\(data.count)B]" }
        return fields.map { f in
            switch f.value {
            case .varint(let v):
                return "f\(f.number)=\(v)"
            case .fixed64(let d):
                return "f\(f.number)=\(d.hexString)"
            case .fixed32(let d):
                return "f\(f.number)=\(d.hexString)"
            case .bytes(let d):
                let printable = !d.isEmpty && d.count <= 32 && d.allSatisfy { $0 >= 0x20 && $0 < 0x7F }
                if printable, let s = String(data: d, encoding: .utf8) {
                    return "f\(f.number)=\"\(s)\""
                }
                return "f\(f.number)=[\(d.count)B]"
            }
        }.joined(separator: ", ")
    }
}

public extension Data {
    var hexString: String {
        map { String(format: "%02x", $0) }.joined(separator: " ")
    }
}
