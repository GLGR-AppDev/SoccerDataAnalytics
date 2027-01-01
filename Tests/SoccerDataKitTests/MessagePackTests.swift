import XCTest
@testable import SoccerDataKit

/// Tiny MessagePack encoder used only to build test fixtures.
enum MP {
    case i(Int), f(Double), s(String), b([UInt8]), a([MP]), n

    var bytes: [UInt8] {
        switch self {
        case .n: return [0xC0]
        case .i(let v):
            if v >= 0 && v < 128 { return [UInt8(v)] }
            if v >= 0 && v <= 0xFFFF { return [0xCD, UInt8(v >> 8), UInt8(v & 0xFF)] }
            if v >= 0 { return [0xCE] + (0..<4).reversed().map { UInt8((v >> ($0 * 8)) & 0xFF) } }
            return [0xD3] + (0..<8).reversed().map { UInt8((Int64(v) >> Int64($0 * 8)) & 0xFF) }
        case .f(let d):
            let bits = d.bitPattern
            return [0xCB] + (0..<8).reversed().map { UInt8((bits >> UInt64($0 * 8)) & 0xFF) }
        case .s(let s):
            let u = Array(s.utf8); return [0xD9, UInt8(u.count)] + u
        case .b(let b):
            return [0xC4, UInt8(b.count)] + b
        case .a(let xs):
            let head: [UInt8] = xs.count < 16 ? [0x90 | UInt8(xs.count)] : [0xDC, UInt8(xs.count >> 8), UInt8(xs.count & 0xFF)]
            return head + xs.flatMap(\.bytes)
        }
    }
    var data: Data { Data(bytes) }
}

final class MessagePackTests: XCTestCase {
    func testRoundTripBasics() throws {
        let v = try MessagePackDecoder.decode(MP.a([.i(1), .i(300), .i(70000), .i(-5), .f(1.5), .s("hello"), .b([1, 2, 3]), .n]).data)
        XCTAssertEqual(v[0]?.int, 1)
        XCTAssertEqual(v[1]?.int, 300)
        XCTAssertEqual(v[2]?.int, 70000)
        XCTAssertEqual(v[3]?.int, -5)
        XCTAssertEqual(v[4]?.double, 1.5)
        XCTAssertEqual(v[5]?.string, "hello")
        XCTAssertEqual(v[6]?.bytes, Data([1, 2, 3]))
        XCTAssertEqual(v[7], .nil_)
    }

    func testNegativeFixint() throws {
        XCTAssertEqual(try MessagePackDecoder.decode(Data([0xFF])).int, -1)
    }

    func testTruncatedThrows() {
        XCTAssertThrowsError(try MessagePackDecoder.decode(Data([0x92, 0x01])))
    }
}
