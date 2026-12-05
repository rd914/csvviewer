import XCTest
@testable import CSVCore

final class CSVParserTests: XCTestCase {
    func testSimple() {
        let t = CSVParser.parse("a,b,c\n1,2,3\n")
        XCTAssertEqual(t.rows, [["a", "b", "c"], ["1", "2", "3"]])
        XCTAssertEqual(t.columnCount, 3)
        XCTAssertEqual(t.delimiter, ",")
    }

    func testQuotedFields() {
        let t = CSVParser.parse("name,note\n\"Smith, J\",\"said \"\"hi\"\"\"\n\"multi\nline\",x")
        XCTAssertEqual(t.rows, [["name", "note"], ["Smith, J", "said \"hi\""], ["multi\nline", "x"]])
    }

    func testLineEndingsAndBlankLines() {
        let t = CSVParser.parse("a,b\r\n1,2\r\n\r\n3,4\r5,6")
        XCTAssertEqual(t.rows, [["a", "b"], ["1", "2"], ["3", "4"], ["5", "6"]])
    }

    func testEmptyFieldsAndRaggedRows() {
        let t = CSVParser.parse("a,,c\n1\n,\n\"\"")
        XCTAssertEqual(t.rows, [["a", "", "c"], ["1"], ["", ""]])
        XCTAssertEqual(t.columnCount, 3)
    }

    func testDelimiterDetection() {
        XCTAssertEqual(CSVParser.parse("a\tb\tc\n1\t2\t3").delimiter, "\t")
        XCTAssertEqual(CSVParser.parse("a;b;c\n1,5;2;3").rows[1], ["1,5", "2", "3"])
        XCTAssertEqual(CSVParser.parse("\"x;y\",z").delimiter, ",")
    }

    func testExplicitDelimiter() {
        XCTAssertEqual(CSVParser.parse("a,b|c", delimiter: "|").rows, [["a,b", "c"]])
    }

    func testBOMAndEncodings() {
        let utf8BOM = Data([0xEF, 0xBB, 0xBF]) + Data("h\u{E9},b".utf8)
        XCTAssertEqual(CSVParser.parse(data: utf8BOM).rows, [["h\u{E9}", "b"]])

        let latin1 = Data([0x63, 0x61, 0x66, 0xE9, 0x2C, 0x78]) // "café,x" in Windows-1252
        XCTAssertEqual(CSVParser.parse(data: latin1).rows, [["caf\u{E9}", "x"]])

        let utf16 = "a,b\n1,2".data(using: .utf16)!
        XCTAssertEqual(CSVParser.parse(data: utf16).rows, [["a", "b"], ["1", "2"]])
    }

    func testEmptyInput() {
        XCTAssertEqual(CSVParser.parse("").rows, [])
        XCTAssertEqual(CSVParser.parse("").columnCount, 0)
    }
}
