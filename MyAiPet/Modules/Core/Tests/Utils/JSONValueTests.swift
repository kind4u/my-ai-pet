import Foundation
import Testing
@testable import Core

@Suite("JSONValue")
struct JSONValueTests {
    private func decode(_ text: String) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    }

    @Test("true·false 는 숫자가 아니라 Bool 로 읽는다")
    func bool_isNotDecodedAsInt() throws {
        #expect(try decode("true") == .bool(true))
        #expect(try decode("false") == .bool(false))
    }

    @Test("소수점이 없는 숫자는 Int, 있는 숫자는 Double 로 읽는다")
    func numbers_decodeAsIntOrDouble() throws {
        #expect(try decode("1") == .int(1))
        #expect(try decode("0") == .int(0))
        #expect(try decode("1.5") == .double(1.5))
    }

    @Test("중첩된 객체·배열·null 을 그대로 읽는다")
    func nested_decodes() throws {
        let json = try decode(#"{"kind":"reply","segments":[{"type":"dialogue","text":"멍"}],"mood":null}"#)

        #expect(json["kind"]?.stringValue == "reply")
        #expect(json["segments"]?.arrayValue?.first?["text"]?.stringValue == "멍")
        #expect(json["mood"] == .null)
        #expect(json["missing"] == nil)
    }

    @Test("인코딩했다가 다시 읽으면 같은 값이 된다")
    func roundTrips() throws {
        let value: JSONValue = .object([
            "string": .string("보리"),
            "int": .int(3),
            "double": .double(0.5),
            "bool": .bool(true),
            "array": .array([.int(1), .null]),
        ])
        let data = try JSONEncoder().encode(value)

        #expect(try JSONDecoder().decode(JSONValue.self, from: data) == value)
    }

    @Test("타입이 다른 접근자는 nil 을 돌려준다")
    func accessors_returnNilForOtherCases() {
        #expect(JSONValue.int(1).stringValue == nil)
        #expect(JSONValue.string("1").intValue == nil)
        #expect(JSONValue.bool(true).intValue == nil)
        #expect(JSONValue.string("x")["key"] == nil)
    }
}
