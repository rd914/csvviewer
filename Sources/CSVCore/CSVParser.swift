import Foundation

/// A parsed delimited-text file. Rows may have differing lengths ("ragged" files).
public struct CSVTable: Equatable {
    public var rows: [[String]]
    public var delimiter: Character
    public let columnCount: Int

    public init(rows: [[String]], delimiter: Character) {
        self.rows = rows
        self.delimiter = delimiter
        self.columnCount = rows.reduce(0) { max($0, $1.count) }
    }
}

/// RFC 4180-style parser, lenient about common real-world deviations:
/// quoted fields with embedded delimiters/newlines, `""` escapes, CR/LF/CRLF line
/// endings, a UTF-8 or UTF-16 byte-order mark, and non-UTF-8 (Windows-1252) files.
public enum CSVParser {
    static let candidateDelimiters: [UInt8] = [0x2C, 0x09, 0x3B, 0x7C] // , \t ; |

    public static func parse(data: Data, delimiter: Character? = nil) -> CSVTable {
        parse(decode(data), delimiter: delimiter)
    }

    public static func parse(_ text: String, delimiter: Character? = nil) -> CSVTable {
        var text = text
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let bytes = Array(text.utf8)
        let delim = delimiter?.asciiValue ?? detectDelimiter(bytes)
        return CSVTable(rows: parseRows(bytes, delimiter: delim), delimiter: Character(Unicode.Scalar(delim)))
    }

    /// Decodes file bytes, preferring UTF-16 (when a BOM says so), then UTF-8, then Windows-1252.
    public static func decode(_ data: Data) -> String {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let s = String(data: data, encoding: .utf16) {
            return s
        }
        if let s = String(data: data, encoding: .utf8) { return s }
        if let s = String(data: data, encoding: .windowsCP1252) { return s }
        return String(decoding: data, as: UTF8.self)
    }

    /// Picks the candidate delimiter that occurs most often (outside quotes) in the first line.
    static func detectDelimiter(_ bytes: [UInt8]) -> UInt8 {
        var counts = [UInt8: Int]()
        var inQuotes = false
        for b in bytes {
            if b == 0x22 { inQuotes.toggle(); continue }
            if inQuotes { continue }
            if b == 0x0A || b == 0x0D { break }
            if candidateDelimiters.contains(b) { counts[b, default: 0] += 1 }
        }
        var best: UInt8 = 0x2C
        var bestCount = 0
        for d in candidateDelimiters where counts[d, default: 0] > bestCount {
            best = d
            bestCount = counts[d, default: 0]
        }
        return best
    }

    static func parseRows(_ b: [UInt8], delimiter: UInt8) -> [[String]] {
        let quote: UInt8 = 0x22, cr: UInt8 = 0x0D, lf: UInt8 = 0x0A
        var rows = [[String]]()
        var row = [String]()
        var field = [UInt8]()
        var inQuotes = false
        var fieldWasQuoted = false

        func endField() {
            row.append(String(decoding: field, as: UTF8.self))
            field.removeAll(keepingCapacity: true)
            fieldWasQuoted = false
        }
        func endRow() {
            endField()
            // Skip completely blank lines.
            if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
            row = []
        }

        let n = b.count
        var i = 0
        while i < n {
            let c = b[i]
            if inQuotes {
                if c == quote {
                    if i + 1 < n && b[i + 1] == quote {
                        field.append(quote)
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(c)
                }
            } else if c == quote && field.isEmpty && !fieldWasQuoted {
                inQuotes = true
                fieldWasQuoted = true
            } else if c == delimiter {
                endField()
            } else if c == lf {
                endRow()
            } else if c == cr {
                endRow()
                if i + 1 < n && b[i + 1] == lf { i += 1 }
            } else {
                field.append(c)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty || fieldWasQuoted { endRow() }
        return rows
    }
}
