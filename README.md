# CSV Viewer

A small native macOS app (AppKit, no dependencies) for viewing `.csv` and `.tsv` files.

## Build & run

Requires Xcode (or the Swift toolchain) on macOS 13+.

```sh
./build.sh        # builds "build/CSV Viewer.app"
./build.sh run    # builds and launches it
./build.sh install  # installs to /Applications and makes it the default app for .csv and .tsv files
swift test        # runs the CSV parser tests
```

`./build.sh install` copies the app to `/Applications` and sets it as the default
app for CSV and TSV files (run `swift scripts/set-default-handler.swift` to do only the
latter). Open files by double-clicking them in Finder, with File > Open (⌘O), or by
dragging them onto the Dock icon.

## Features

- Opens each file in its own window or tab, with Open Recent and window restoration.
- Handles quoted fields, embedded commas, newlines and `""` escapes, plus CR/LF/CRLF line endings.
- Detects comma, tab, semicolon or pipe delimiters automatically.
- Reads UTF-8 (with or without a BOM), UTF-16 and Windows-1252 files.
- Click a column header to sort it. Numbers sort by value, text in natural order.
- Filter rows from the toolbar search field (⌘F).
- Turn "Use First Row as Header" on or off in the View menu (it is on by default).
- Copy selected rows as tab-separated text (⌘C), which pastes cleanly into spreadsheets.
- The status bar shows row and column counts, the number of matching rows and the delimiter.

## Layout

- `Sources/CSVCore` — the parser (UI-free, unit tested)
- `Sources/CSVViewer` — the app: `NSDocument` subclass, window controller with `NSTableView`, menus
- `Resources/Info.plist` — bundle metadata and document type registration
