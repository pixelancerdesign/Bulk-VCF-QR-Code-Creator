import Foundation
import CoreXLSX

struct SheetInfo: Identifiable, Sendable {
    let id   = UUID()
    let name: String
    let path: String
}

enum ExcelParseError: LocalizedError {
    case corruptedFile
    case noSheets

    var errorDescription: String? {
        switch self {
        case .corruptedFile: return "File is corrupted or not a valid Excel file."
        case .noSheets:      return "No worksheets found in the file."
        }
    }
}

// MARK: — Parser

final class ExcelParser {
    private let file:          XLSXFile
    private let sharedStrings: SharedStrings?
    private let archivePath:   String   // kept for the XML fallback

    init(url: URL) throws {
        self.archivePath = url.path
        guard let xlsxFile = XLSXFile(filepath: url.path) else {
            throw ExcelParseError.corruptedFile
        }
        self.file = xlsxFile
        // parseSharedStrings() reads xl/sharedStrings.xml directly — no _rels/.rels needed
        self.sharedStrings = try? xlsxFile.parseSharedStrings()
    }

    // MARK: — Sheet discovery

    /// Returns all sheets in the workbook.
    /// Tries the CoreXLSX path first; falls back to direct XML parsing when
    /// the file contains Microsoft-specific relationship types that CoreXLSX
    /// cannot decode (e.g. classificationlabels used by Outlook/Purview).
    func availableSheets() throws -> [SheetInfo] {
        if let workbook  = try? file.parseWorkbooks().first,
           let sheets    = try? file.parseWorksheetPathsAndNames(workbook: workbook),
           !sheets.isEmpty {
            return sheets.map { SheetInfo(name: $0.name ?? "Sheet", path: $0.path) }
        }

        // Fallback: read workbook XML directly, bypassing _rels/.rels entirely
        return try parseSheetsFallback()
    }

    // MARK: — Contact parsing

    func parseContacts(sheetPath: String, mapping: ColumnMapping, headerRow: UInt = 1) throws -> [Contact] {
        let worksheet = try file.parseWorksheet(at: sheetPath)
        guard let rows = worksheet.data?.rows else { return [] }

        return rows.compactMap { row in
            guard row.reference > headerRow else { return nil }

            let contact = Contact(
                firstName: cell(row, mapping.firstName),
                lastName:  cell(row, mapping.lastName),
                company:   cell(row, mapping.company),
                // Job title is normalised to Title Case when the source data
                // is ALL CAPS (common in Greek and other language Excel exports).
                title:     toTitleCase(cell(row, mapping.title)),
                phone:     cell(row, mapping.phone),
                mobile:    cell(row, mapping.mobile),
                email:     cell(row, mapping.email),
                address:   cell(row, mapping.address),
                city:      cell(row, mapping.city),
                state:     cell(row, mapping.state),
                zipCode:   cell(row, mapping.zipCode),
                country:   cell(row, mapping.country),
                website:   cell(row, mapping.website)
            )
            return contact.hasData ? contact : nil
        }
    }

    // MARK: — Unicode Title Case

    /// Converts a string to Title Case **only** when every cased character is
    /// already uppercase — i.e. the string is ALL CAPS.
    ///
    /// Mixed-case and lowercase values are returned unchanged, preserving
    /// intentional capitalisation ("iPhone", "MacBook Pro").
    ///
    /// Uses ICU's `capitalized(with:)` which correctly handles:
    ///  - Greek final sigma: "ΉΛΙΟΣ" → "Ήλιος"
    ///  - Greek tone marks:  "ΠΩΛΉΣΕΩΝ" → "Πωλήσεων"
    ///  - Spanish ñ:         "NIÑO" → "Niño"
    ///  - French accents:    "RÉSEAU" → "Réseau"
    ///  - Turkish dotted İ / dotless ı (pass `Locale(identifier: "tr")`)
    private func toTitleCase(_ string: String, locale: Locale = .current) -> String {
        guard !string.isEmpty, string == string.uppercased() else { return string }
        return string.capitalized(with: locale)
    }

    // MARK: — Cell helpers

    private func cell(_ row: Row, _ column: String) -> String {
        // Column references in CoreXLSX are always uppercase; normalise the
        // user-supplied mapping value so "a" and "A" both resolve correctly.
        let col = column.uppercased()
        guard !col.isEmpty,
              let c = row.cells.first(where: { $0.reference.column.value == col })
        else { return "" }
        return stringValue(c)
    }

    private func stringValue(_ cell: Cell) -> String {
        switch cell.type {
        case .sharedString:
            guard let value = cell.value,
                  let idx   = Int(value),
                  let ss    = sharedStrings,
                  idx < ss.items.count else { return "" }
            let item = ss.items[idx]
            // Plain text element — the common case.
            if let text = item.text, !text.isEmpty {
                return text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            // Rich-text runs: Excel stores formatted cells (bold, mixed fonts,
            // etc.) as multiple <r><t>…</t></r> children with no top-level <t>.
            // Concatenate all run texts to recover the full value.
            let richText = item.richText
                .compactMap { $0.text }
                .joined()
            return richText.trimmingCharacters(in: .whitespacesAndNewlines)

        default:
            // Numeric cells (phone, zip): stored as integer or float string.
            // Strip trailing ".0" that Excel adds for whole numbers.
            let raw = (cell.value ?? "").trimmingCharacters(in: .whitespaces)
            return raw.hasSuffix(".0") ? String(raw.dropLast(2)) : raw
        }
    }
}

// MARK: — Fallback sheet discovery (direct XML)

private extension ExcelParser {

    func parseSheetsFallback() throws -> [SheetInfo] {
        let wbXML   = Self.unzipEntry("xl/workbook.xml",              from: archivePath)
        let relsXML = Self.unzipEntry("xl/_rels/workbook.xml.rels",   from: archivePath)

        guard !wbXML.isEmpty, !relsXML.isEmpty else { throw ExcelParseError.noSheets }

        let sheetEntries = parseSheetElements(from: wbXML)
        let relsMap      = parseRelationshipsMap(from: relsXML)

        let sheets = sheetEntries.compactMap { (name, rId) -> SheetInfo? in
            guard let target = relsMap[rId] else { return nil }
            return SheetInfo(name: name, path: "xl/\(target)")
        }

        guard !sheets.isEmpty else { throw ExcelParseError.noSheets }
        return sheets
    }

    // Extract a single entry from the xlsx ZIP via /usr/bin/unzip -p
    static func unzipEntry(_ entry: String, from archivePath: String) -> Data {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        task.arguments     = ["-p", archivePath, entry]
        let outPipe = Pipe(), errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError  = errPipe
        try? task.run()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return Data() }
        return outPipe.fileHandleForReading.readDataToEndOfFile()
    }

    // Parse <sheet name="..." r:id="rId1"/> elements from workbook.xml
    func parseSheetElements(from data: Data) -> [(name: String, rId: String)] {
        let delegate = SheetNameDelegate()
        let parser   = XMLParser(data: data)
        parser.shouldProcessNamespaces = false
        parser.delegate = delegate
        parser.parse()
        return delegate.sheets
    }

    // Parse <Relationship Id="rId1" Target="worksheets/sheet1.xml"/> from .rels
    func parseRelationshipsMap(from data: Data) -> [String: String] {
        let delegate = RelationshipDelegate()
        let parser   = XMLParser(data: data)
        parser.shouldProcessNamespaces = false
        parser.delegate = delegate
        parser.parse()
        return delegate.map
    }
}

// MARK: — SAX delegates

private final class SheetNameDelegate: NSObject, XMLParserDelegate {
    var sheets: [(name: String, rId: String)] = []

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String]) {
        guard elementName == "sheet" else { return }
        let name = attributes["name"] ?? ""
        let rId  = attributes["r:id"] ?? ""
        if !name.isEmpty && !rId.isEmpty {
            sheets.append((name, rId))
        }
    }
}

private final class RelationshipDelegate: NSObject, XMLParserDelegate {
    var map: [String: String] = [:]

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName: String?,
                attributes: [String: String]) {
        guard elementName == "Relationship" else { return }
        let id     = attributes["Id"] ?? ""
        let target = attributes["Target"] ?? ""
        if !id.isEmpty && !target.isEmpty {
            map[id] = target
        }
    }
}
