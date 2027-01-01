import Foundation

/// Minimal, dependency-free MessagePack decoder.
/// Equivalent to Python `msgpack.unpackb(raw=True, strict_map_key=False)`: strings are kept
/// as raw bytes too (`.str` carries both), maps allow any key type.
public indirect enum MPValue: Equatable, Sendable {
    case nil_
    case bool(Bool)
    case int(Int64)
    case uint(UInt64)
    case float(Double)
    case str(Data)
    case bin(Data)
    case array([MPValue])
    case map([(MPValue, MPValue)])
    case ext(Int8, Data)

    public static func == (a: MPValue, b: MPValue) -> Bool {
        switch (a, b) {
        case (.nil_, .nil_): return true
        case let (.bool(x), .bool(y)): return x == y
        case let (.float(x), .float(y)): return x == y
        case let (.str(x), .str(y)), let (.bin(x), .bin(y)): return x == y
        case let (.array(x), .array(y)): return x == y
        case let (.map(x), .map(y)):
            return x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        case let (.ext(t1, d1), .ext(t2, d2)): return t1 == t2 && d1 == d2
        default:
            if let x = a.int, let y = b.int { return x == y }
            return false
        }
    }

    // MARK: Convenience accessors
    public var int: Int? {
        switch self {
        case .int(let v): return Int(exactly: v)
        case .uint(let v): return Int(exactly: v)
        case .float(let v): return Int(exactly: v.rounded())
        case .bool(let b): return b ? 1 : 0
        default: return nil
        }
    }
    public var double: Double? {
        switch self {
        case .int(let v): return Double(v)
        case .uint(let v): return Double(v)
        case .float(let v): return v
        default: return nil
        }
    }
    public var array: [MPValue]? { if case .array(let a) = self { return a }; return nil }
    /// Bytes of a str or bin value.
    public var bytes: Data? {
        switch self { case .str(let d), .bin(let d): return d; default: return nil }
    }
    public var string: String? { bytes.flatMap { String(data: $0, encoding: .utf8) } }
    public subscript(i: Int) -> MPValue? {
        guard let a = array, i >= 0, i < a.count else { return nil }
        return a[i]
    }
}

public enum MessagePackError: Error, Equatable {
    case truncated(at: Int)
    case unsupportedType(UInt8, at: Int)
}

public struct MessagePackDecoder {
    private let d: [UInt8]
    private var p = 0

    public static func decode(_ data: Data) throws -> MPValue {
        var dec = MessagePackDecoder(bytes: [UInt8](data))
        return try dec.next()
    }

    /// Decodes and also reports how many bytes were consumed (useful to detect trailing junk).
    public static func decodeWithLength(_ data: Data) throws -> (MPValue, Int) {
        var dec = MessagePackDecoder(bytes: [UInt8](data))
        let v = try dec.next()
        return (v, dec.p)
    }

    init(bytes: [UInt8]) { d = bytes }

    private mutating func take(_ n: Int) throws -> ArraySlice<UInt8> {
        guard n >= 0, p + n <= d.count else { throw MessagePackError.truncated(at: p) }
        defer { p += n }
        return d[p..<(p + n)]
    }
    private mutating func be<T: FixedWidthInteger>(_: T.Type) throws -> T {
        try take(MemoryLayout<T>.size).reduce(T(0)) { ($0 << 8) | T($1) }
    }

    mutating func next() throws -> MPValue {
        let start = p
        let b = try take(1).first!
        switch b {
        case 0x00...0x7F: return .int(Int64(b))
        case 0x80...0x8F: return try map(Int(b & 0x0F))
        case 0x90...0x9F: return try array(Int(b & 0x0F))
        case 0xA0...0xBF: return .str(Data(try take(Int(b & 0x1F))))
        case 0xC0: return .nil_
        case 0xC2: return .bool(false)
        case 0xC3: return .bool(true)
        case 0xC4: return .bin(Data(try take(Int(try be(UInt8.self)))))
        case 0xC5: return .bin(Data(try take(Int(try be(UInt16.self)))))
        case 0xC6: return .bin(Data(try take(Int(try be(UInt32.self)))))
        case 0xC7: let n = Int(try be(UInt8.self)); return try ext(n)
        case 0xC8: let n = Int(try be(UInt16.self)); return try ext(n)
        case 0xC9: let n = Int(try be(UInt32.self)); return try ext(n)
        case 0xCA: return .float(Double(Float(bitPattern: try be(UInt32.self))))
        case 0xCB: return .float(Double(bitPattern: try be(UInt64.self)))
        case 0xCC: return .uint(UInt64(try be(UInt8.self)))
        case 0xCD: return .uint(UInt64(try be(UInt16.self)))
        case 0xCE: return .uint(UInt64(try be(UInt32.self)))
        case 0xCF: return .uint(try be(UInt64.self))
        case 0xD0: return .int(Int64(Int8(bitPattern: try be(UInt8.self))))
        case 0xD1: return .int(Int64(Int16(bitPattern: try be(UInt16.self))))
        case 0xD2: return .int(Int64(Int32(bitPattern: try be(UInt32.self))))
        case 0xD3: return .int(Int64(bitPattern: try be(UInt64.self)))
        case 0xD4: return try ext(1)
        case 0xD5: return try ext(2)
        case 0xD6: return try ext(4)
        case 0xD7: return try ext(8)
        case 0xD8: return try ext(16)
        case 0xD9: return .str(Data(try take(Int(try be(UInt8.self)))))
        case 0xDA: return .str(Data(try take(Int(try be(UInt16.self)))))
        case 0xDB: return .str(Data(try take(Int(try be(UInt32.self)))))
        case 0xDC: return try array(Int(try be(UInt16.self)))
        case 0xDD: return try array(Int(try be(UInt32.self)))
        case 0xDE: return try map(Int(try be(UInt16.self)))
        case 0xDF: return try map(Int(try be(UInt32.self)))
        case 0xE0...0xFF: return .int(Int64(Int8(bitPattern: b)))
        default: throw MessagePackError.unsupportedType(b, at: start)
        }
    }

    private mutating func array(_ n: Int) throws -> MPValue {
        var out: [MPValue] = []; out.reserveCapacity(min(n, 4096))
        for _ in 0..<n { out.append(try next()) }
        return .array(out)
    }
    private mutating func map(_ n: Int) throws -> MPValue {
        var out: [(MPValue, MPValue)] = []
        for _ in 0..<n { out.append((try next(), try next())) }
        return .map(out)
    }
    private mutating func ext(_ n: Int) throws -> MPValue {
        let t = Int8(bitPattern: try be(UInt8.self))
        return .ext(t, Data(try take(n)))
    }
}
