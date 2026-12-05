import AppKit
import CSVCore

/// One window showing a CSV table: sortable, filterable, with a row-number column and a status bar.
final class CSVWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate,
    NSToolbarDelegate, NSMenuItemValidation {

    private static let rowNumberID = NSUserInterfaceItemIdentifier("rowNumber")
    private static let rowNumberCellID = NSUserInterfaceItemIdentifier("rowNumberCell")
    private static let cellID = NSUserInterfaceItemIdentifier("cell")
    private static let searchItemID = NSToolbarItem.Identifier("search")
    private static let statusBarHeight: CGFloat = 24

    private let table: CSVTable
    private var useHeaderRow = true
    private var filterText = ""
    /// Indices into `table.rows` of the rows currently shown, in display order.
    private var visibleRows: [Int] = []

    private let tableView = NSTableView()
    private let statusLabel = NSTextField(labelWithString: "")
    private weak var searchItem: NSSearchToolbarItem?

    private var firstDataRow: Int { useHeaderRow && !table.rows.isEmpty ? 1 : 0 }

    init(table: CSVTable) {
        self.table = table
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 620),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.minSize = NSSize(width: 400, height: 240)
        window.tabbingMode = .preferred
        super.init(window: window)
        setUpWindow(window)
        rebuildColumns()
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: - Setup

    private func setUpWindow(_ window: NSWindow) {
        let toolbar = NSToolbar(identifier: "CSVToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.toolbarStyle = .unified

        tableView.dataSource = self
        tableView.delegate = self
        tableView.style = .fullWidth
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnReordering = true
        tableView.allowsColumnResizing = true
        tableView.columnAutoresizingStyle = .noColumnAutoresizing
        tableView.gridStyleMask = [.solidVerticalGridLineMask]
        tableView.intercellSpacing = NSSize(width: 0, height: 0)
        tableView.rowHeight = 22

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        statusLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(scrollView)
        content.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: content.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -Self.statusBarHeight),
            statusLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 10),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -10),
            statusLabel.centerYAnchor.constraint(equalTo: content.bottomAnchor, constant: -Self.statusBarHeight / 2),
        ])
        window.contentView = content
        window.setContentBorderThickness(Self.statusBarHeight, for: .minY)
        window.setAutorecalculatesContentBorderThickness(false, for: .minY)
    }

    private func rebuildColumns() {
        for column in tableView.tableColumns { tableView.removeTableColumn(column) }

        let dataRowCount = table.rows.count - firstDataRow
        let digits = String(max(dataRowCount, 1)).count
        let rowNumbers = NSTableColumn(identifier: Self.rowNumberID)
        rowNumbers.title = ""
        rowNumbers.width = CGFloat(digits) * 8 + 16
        rowNumbers.minWidth = rowNumbers.width
        rowNumbers.resizingMask = []
        tableView.addTableColumn(rowNumbers)

        let header = useHeaderRow ? (table.rows.first ?? []) : []
        let sample = table.rows.dropFirst(firstDataRow).prefix(200)
        for index in 0..<table.columnCount {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(String(index)))
            let name = index < header.count ? header[index] : ""
            column.title = name.isEmpty ? Self.columnLetter(index) : name
            column.headerToolTip = column.title
            column.sortDescriptorPrototype = NSSortDescriptor(key: String(index), ascending: true)
            let longest = sample.reduce(column.title.count) { max($0, $1.count > index ? $1[index].count : 0) }
            column.width = min(max(CGFloat(longest) * 7.5 + 20, 60), 360)
            column.minWidth = 40
            tableView.addTableColumn(column)
        }
        tableView.sortDescriptors = []
        refreshRows()
    }

    /// Recomputes which rows are visible (filter) and their order (sort), then reloads.
    private func refreshRows() {
        var indices = Array(firstDataRow..<table.rows.count)

        if !filterText.isEmpty {
            indices = indices.filter { row in
                table.rows[row].contains {
                    $0.range(of: filterText, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                }
            }
        }

        if let sort = tableView.sortDescriptors.first, let key = sort.key, let column = Int(key) {
            // Decorate once so each value is parsed a single time.
            let keyed = indices.map { row -> (row: Int, number: Double?, text: String) in
                let text = value(row: row, column: column)
                return (row, Double(text.trimmingCharacters(in: .whitespaces)), text)
            }
            let ascending = sort.ascending
            indices = keyed.sorted { a, b in
                let order: ComparisonResult
                if let x = a.number, let y = b.number {
                    order = x < y ? .orderedAscending : (x > y ? .orderedDescending : .orderedSame)
                } else {
                    order = a.text.localizedStandardCompare(b.text)
                }
                if order == .orderedSame { return a.row < b.row }
                return ascending ? order == .orderedAscending : order == .orderedDescending
            }.map(\.row)
        }

        visibleRows = indices
        tableView.reloadData()
        updateStatus()
    }

    private func updateStatus() {
        let format = NumberFormatter()
        format.numberStyle = .decimal
        func n(_ value: Int) -> String { format.string(from: NSNumber(value: value)) ?? String(value) }

        let total = table.rows.count - firstDataRow
        var parts = ["\(n(total)) \(total == 1 ? "row" : "rows") × \(n(table.columnCount)) columns"]
        if !filterText.isEmpty { parts.append("\(n(visibleRows.count)) matching") }
        parts.append(Self.delimiterName(table.delimiter))
        statusLabel.stringValue = parts.joined(separator: "  ·  ")
    }

    private func value(row: Int, column: Int) -> String {
        let cells = table.rows[row]
        return column < cells.count ? cells[column] : ""
    }

    // MARK: - Table data source / delegate

    func numberOfRows(in tableView: NSTableView) -> Int { visibleRows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn else { return nil }
        let isRowNumber = tableColumn.identifier == Self.rowNumberID
        let cell = dequeueCell(isRowNumber: isRowNumber)
        let sourceRow = visibleRows[row]

        if isRowNumber {
            cell.textField?.stringValue = String(sourceRow - firstDataRow + 1)
        } else if let column = Int(tableColumn.identifier.rawValue) {
            let text = value(row: sourceRow, column: column)
            let multiline = text.contains(where: \.isNewline)
            cell.textField?.stringValue = multiline
                ? text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).joined(separator: " ⏎ ")
                : text
            cell.textField?.toolTip = (multiline || text.count > 40) ? text : nil
        }
        return cell
    }

    private func dequeueCell(isRowNumber: Bool) -> NSTableCellView {
        let id = isRowNumber ? Self.rowNumberCellID : Self.cellID
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView { return reused }

        let cell = NSTableCellView()
        cell.identifier = id
        let label = NSTextField(labelWithString: "")
        label.lineBreakMode = .byTruncatingTail
        label.cell?.truncatesLastVisibleLine = true
        label.translatesAutoresizingMaskIntoConstraints = false
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        if isRowNumber {
            label.alignment = .right
            label.textColor = .secondaryLabelColor
            label.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        }
        cell.addSubview(label)
        cell.textField = label
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
        ])
        return cell
    }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        refreshRows()
    }

    // MARK: - Toolbar

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, Self.searchItemID]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard id == Self.searchItemID else { return nil }
        let item = NSSearchToolbarItem(itemIdentifier: id)
        item.searchField.placeholderString = "Filter rows"
        item.searchField.target = self
        item.searchField.action = #selector(searchChanged(_:))
        searchItem = item
        return item
    }

    @objc private func searchChanged(_ sender: NSSearchField) {
        guard sender.stringValue != filterText else { return }
        filterText = sender.stringValue
        refreshRows()
    }

    // MARK: - Actions

    @objc func focusSearch(_ sender: Any?) {
        searchItem?.beginSearchInteraction()
    }

    @objc func toggleHeaderRow(_ sender: Any?) {
        useHeaderRow.toggle()
        rebuildColumns()
    }

    /// Copies the selected rows as tab-separated text (pastes cleanly into spreadsheets).
    @objc func copy(_ sender: Any?) {
        let lines = tableView.selectedRowIndexes.map { displayRow in
            (0..<table.columnCount).map { value(row: visibleRows[displayRow], column: $0) }.joined(separator: "\t")
        }
        guard !lines.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleHeaderRow(_:)):
            item.state = useHeaderRow ? .on : .off
            return !table.rows.isEmpty
        case #selector(copy(_:)):
            return tableView.selectedRow >= 0
        default:
            return true
        }
    }

    // MARK: - Helpers

    /// Spreadsheet-style column names: A, B, …, Z, AA, AB, …
    static func columnLetter(_ index: Int) -> String {
        var n = index + 1
        var name = ""
        while n > 0 {
            let r = (n - 1) % 26
            name = String(UnicodeScalar(65 + r)!) + name
            n = (n - 1) / 26
        }
        return name
    }

    static func delimiterName(_ delimiter: Character) -> String {
        switch delimiter {
        case ",": return "Comma-separated"
        case "\t": return "Tab-separated"
        case ";": return "Semicolon-separated"
        case "|": return "Pipe-separated"
        default: return "“\(delimiter)”-separated"
        }
    }
}
