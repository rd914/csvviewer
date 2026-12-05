import AppKit
import CSVCore

/// Read-only document. The Objective-C name must match NSDocumentClass in Info.plist.
@objc(CSVDocument)
final class CSVDocument: NSDocument {
    private(set) var table = CSVTable(rows: [], delimiter: ",")

    override class var autosavesInPlace: Bool { false }

    override class func canConcurrentlyReadDocuments(ofType typeName: String) -> Bool { true }

    override func read(from data: Data, ofType typeName: String) throws {
        let isTSV = typeName.contains("tab-separated") || fileURL?.pathExtension.lowercased() == "tsv"
        table = CSVParser.parse(data: data, delimiter: isTSV ? "\t" : nil)
    }

    override func data(ofType typeName: String) throws -> Data {
        throw NSError(domain: NSCocoaErrorDomain, code: NSFeatureUnsupportedError)
    }

    override func makeWindowControllers() {
        addWindowController(CSVWindowController(table: table))
    }
}
