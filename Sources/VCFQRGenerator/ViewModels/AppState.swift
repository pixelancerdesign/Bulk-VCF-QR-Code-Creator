import Foundation
import SwiftUI
import AppKit

// MARK: — Color helpers

extension Color {
    /// Returns a CSS hex string like "#1aecc2", suitable for SVG fill attributes.
    var hexString: String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? NSColor(self)
        let r  = Int((ns.redComponent   * 255).rounded())
        let g  = Int((ns.greenComponent * 255).rounded())
        let b  = Int((ns.blueComponent  * 255).rounded())
        return String(format: "#%02x%02x%02x", r, g, b)
    }
}

extension CIColor {
    /// Convenience init from a CSS hex string like "#1aecc2".
    convenience init(hex: String) {
        let h   = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var rgb: UInt64 = 0
        Scanner(string: h).scanHexInt64(&rgb)
        self.init(
            red:   CGFloat((rgb >> 16) & 0xff) / 255,
            green: CGFloat((rgb >>  8) & 0xff) / 255,
            blue:  CGFloat( rgb        & 0xff) / 255
        )
    }
}

extension Color {
    init(hex: String) {
        let ci = CIColor(hex: hex)
        self.init(red: Double(ci.red), green: Double(ci.green), blue: Double(ci.blue))
    }
}

struct SavedColorScheme: Identifiable, Codable {
    let id:            UUID
    var name:          String
    var foregroundHex: String
    var backgroundHex: String
}

enum ExportFormat: String, CaseIterable, Identifiable {
    case svg = "SVG"
    case png = "PNG"
    var id: String { rawValue }
}

enum SizeUnit: String, CaseIterable, Identifiable {
    case px = "px"
    case cm = "cm"
    var id: String { rawValue }
}

struct LogEntry: Identifiable {
    let id        = UUID()
    let timestamp = Date()
    let message:  String
    let isError:  Bool
}

@MainActor
final class AppState: ObservableObject {

    // MARK: — File selection

    @Published var fileURL: URL?             = nil
    @Published var sheets:  [SheetInfo]      = []
    @Published var selectedSheetIndex: Int   = 0 {
        didSet { refreshPreview() }
    }
    @Published var recentFiles: [URL]        = []

    private static let recentFilesKey      = "recentFiles"
    private static let maxRecentFiles       = 5
    private static let savedSchemesKey      = "savedColorSchemes"

    // MARK: — Config

    @Published var columnMapping = ColumnMapping.default {
        didSet { refreshPreview() }
    }
    @Published var qrForeground: Color = .black {
        didSet { refreshPreview() }
    }
    @Published var qrBackground: Color = .white {
        didSet { refreshPreview() }
    }
    @Published var sheetSuffixes: [String: String]  = [:]
    @Published var exportSheetIndices: Set<Int>     = []
    @Published var savedColorSchemes: [SavedColorScheme] = []
    @Published var exportFormat: ExportFormat = .svg
    @Published var exportSize: Double         = 500
    @Published var exportSizeUnit: SizeUnit   = .px
    @Published var outputURL: URL?            = nil

    // MARK: — Preview (from reference repo idea)

    @Published var totalContactCount: Int    = 0
    @Published var previewContacts: [Contact] = []
    @Published var previewQRImage: NSImage?  = nil
    @Published var isLoadingPreview          = false

    // MARK: — Export state

    @Published var isExporting               = false
    @Published var progress: Double          = 0
    @Published var logEntries: [LogEntry]    = []
    @Published var lastGeneratedCount: Int   = 0
    @Published var isDone                    = false

    // MARK: — File-change detection

    /// True when the source file on disk is newer than when it was last loaded.
    @Published var fileChangedOnDisk         = false

    private var lastKnownModificationDate: Date?
    private var exportTask:   Task<Void, Never>?
    private var previewTask:  Task<Void, Never>?
    private var pollingTask:  Task<Void, Never>?

    // MARK: — Derived

    var selectedSheet: SheetInfo? {
        sheets.indices.contains(selectedSheetIndex) ? sheets[selectedSheetIndex] : nil
    }

    var canExport: Bool {
        fileURL != nil && !exportSheetIndices.isEmpty && outputURL != nil && !isExporting
    }

    // MARK: — Recent files

    func loadRecentFiles() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.recentFilesKey) ?? []
        recentFiles = paths
            .compactMap { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func clearRecentFiles() {
        UserDefaults.standard.removeObject(forKey: Self.recentFilesKey)
        recentFiles = []
    }

    private func addToRecents(_ url: URL) {
        var paths = UserDefaults.standard.stringArray(forKey: Self.recentFilesKey) ?? []
        paths.removeAll { $0 == url.path }
        paths.insert(url.path, at: 0)
        if paths.count > Self.maxRecentFiles { paths = Array(paths.prefix(Self.maxRecentFiles)) }
        UserDefaults.standard.set(paths, forKey: Self.recentFilesKey)
        recentFiles = paths
            .compactMap { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    // MARK: — Saved colour schemes

    func loadSavedSchemes() {
        guard let data = UserDefaults.standard.data(forKey: Self.savedSchemesKey),
              let decoded = try? JSONDecoder().decode([SavedColorScheme].self, from: data)
        else { return }
        savedColorSchemes = decoded
    }

    func saveCurrentScheme() {
        let number = savedColorSchemes.count + 1
        let scheme = SavedColorScheme(
            id:            UUID(),
            name:          "Scheme \(number)",
            foregroundHex: qrForeground.hexString,
            backgroundHex: qrBackground.hexString
        )
        savedColorSchemes.append(scheme)
        persistSchemes()
    }

    func deleteScheme(id: UUID) {
        savedColorSchemes.removeAll { $0.id == id }
        persistSchemes()
    }

    func renameScheme(id: UUID, to name: String) {
        guard let idx = savedColorSchemes.firstIndex(where: { $0.id == id }) else { return }
        var updated = savedColorSchemes[idx]
        updated.name = name
        savedColorSchemes[idx] = updated
        persistSchemes()
    }

    private func persistSchemes() {
        guard let data = try? JSONEncoder().encode(savedColorSchemes) else { return }
        UserDefaults.standard.set(data, forKey: Self.savedSchemesKey)
    }

    // MARK: — File loading

    func loadFile(url: URL) {
        fileURL  = nil
        sheets   = []
        isDone   = false
        previewContacts = []
        previewQRImage  = nil
        totalContactCount = 0
        logEntries.removeAll()
        fileChangedOnDisk = false

        do {
            let parser = try ExcelParser(url: url)
            let found  = try parser.availableSheets()
            guard !found.isEmpty else {
                addLog("No sheets found in file.", isError: true)
                return
            }
            fileURL             = url
            sheets              = found
            selectedSheetIndex  = 0
            exportSheetIndices  = Set(found.indices)
            addToRecents(url)
            snapshotModificationDate(for: url)
            startPolling()
            addLog("Loaded \(found.count) sheet(s) from \(url.lastPathComponent)")
            refreshPreview()
        } catch {
            addLog(error.localizedDescription, isError: true)
        }
    }

    /// Re-parses the already-loaded file without resetting user configuration
    /// (sheet selection, suffixes, colours, output folder all preserved).
    func reloadCurrentFile() {
        guard let url = fileURL else { return }
        fileChangedOnDisk = false

        do {
            let parser = try ExcelParser(url: url)
            let found  = try parser.availableSheets()
            guard !found.isEmpty else {
                addLog("Reload: no sheets found in file.", isError: true)
                return
            }

            // Re-anchor selection to same sheet name when possible
            let previousName = selectedSheet?.name
            sheets = found
            if let name = previousName,
               let newIdx = found.firstIndex(where: { $0.name == name }) {
                selectedSheetIndex = newIdx
            } else {
                selectedSheetIndex = 0
            }

            // Trim export selection to valid indices; restore all if nothing left
            exportSheetIndices = exportSheetIndices.filter { found.indices.contains($0) }
            if exportSheetIndices.isEmpty { exportSheetIndices = Set(found.indices) }

            snapshotModificationDate(for: url)
            addLog("↺ Reloaded \(url.lastPathComponent) — \(found.count) sheet(s)")
            refreshPreview()
        } catch {
            addLog("Reload failed: \(error.localizedDescription)", isError: true)
        }
    }

    /// Opens the loaded file in whatever app the system associates with .xlsx.
    func openSourceFileInExternalApp() {
        guard let url = fileURL else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: — File-change polling (every 2 s, paused during export)

    private func startPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                self?.checkForFileChanges()
            }
        }
    }

    private func snapshotModificationDate(for url: URL) {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        lastKnownModificationDate = attrs?[.modificationDate] as? Date
    }

    private func checkForFileChanges() {
        // Don't surface the banner while already exporting or already shown
        guard let url = fileURL, !isExporting, !fileChangedOnDisk else { return }
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        guard let modDate = attrs?[.modificationDate] as? Date,
              let last    = lastKnownModificationDate else { return }
        if modDate > last {
            fileChangedOnDisk = true
        }
    }

    // MARK: — Preview (contact count + sample QR)

    func refreshPreview() {
        guard let url = fileURL, let sheet = selectedSheet else {
            previewContacts   = []
            previewQRImage    = nil
            totalContactCount = 0
            return
        }
        let mapping = columnMapping
        let path    = sheet.path
        let fgHex   = qrForeground.hexString
        let bgHex   = qrBackground.hexString

        isLoadingPreview = true
        previewTask?.cancel()

        previewTask = Task.detached(priority: .utility) {
            guard !Task.isCancelled else { return }

            let contacts = (try? ExcelParser(url: url)
                .parseContacts(sheetPath: path, mapping: mapping)) ?? []
            let preview  = Array(contacts.prefix(3))
            let count    = contacts.count

            guard !Task.isCancelled else { return }

            let sampleImage: NSImage? = preview.first.flatMap { contact in
                let vcf = VCardBuilder.build(from: contact)
                return Self.makePreviewImage(from: vcf, size: 180, foregroundHex: fgHex, backgroundHex: bgHex)
            }

            await MainActor.run { [weak self] in
                self?.previewContacts   = preview
                self?.totalContactCount = count
                self?.previewQRImage    = sampleImage
                self?.isLoadingPreview  = false
            }
        }
    }

    // MARK: — Export

    func startExport() {
        guard let fileURL, !exportSheetIndices.isEmpty, let outputDir = outputURL else { return }

        isExporting = true
        isDone      = false
        progress    = 0
        logEntries.removeAll()

        let mapping        = columnMapping
        let fgHex          = qrForeground.hexString
        let bgHex          = qrBackground.hexString
        let format         = exportFormat
        let size           = exportSize
        let sizeUnit       = exportSizeUnit
        let suffixMap      = sheetSuffixes
        // Capture the ordered list of sheets to export
        let sheetsToExport = exportSheetIndices
            .sorted()
            .compactMap { sheets.indices.contains($0) ? sheets[$0] : nil }

        // Pre-compute size values once — identical for every contact
        // PNG  → 300 DPI raster:   px = cm × 300 / 2.54
        // SVG  → native CSS units: embed "Xcm" string, no rounding error
        let pxSize: Int = {
            switch sizeUnit {
            case .px: return Int(size)
            case .cm: return Int((size * 300 / 2.54).rounded())
            }
        }()
        let svgSizeAttr: String = {
            switch sizeUnit {
            case .px: return "\(Int(size))"
            case .cm: return "\(String(format: "%g", size))cm"
            }
        }()

        exportTask = Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let parser = try ExcelParser(url: fileURL)

                // Load all contacts upfront for accurate global progress
                var allWork: [(sheet: SheetInfo, contacts: [Contact], suffix: String)] = []
                for sheet in sheetsToExport {
                    let contacts = (try? parser.parseContacts(sheetPath: sheet.path, mapping: mapping)) ?? []
                    allWork.append((sheet, contacts, suffixMap[sheet.name] ?? ""))
                }

                let totalContacts = allWork.reduce(0) { $0 + $1.contacts.count }
                guard totalContacts > 0 else {
                    await self?.finish(generated: 0, outputURL: outputDir, message: "No contacts found.")
                    return
                }

                let sheetWord = allWork.count == 1 ? "sheet" : "sheets"
                await self?.addLog("Processing \(totalContacts) contact(s) across \(allWork.count) \(sheetWord)…")

                var generated   = 0
                var globalIndex = 0

                for work in allWork {
                    if work.contacts.isEmpty {
                        await self?.addLog("⚠︎ \"\(work.sheet.name)\" — no contacts, skipping.")
                        continue
                    }
                    if allWork.count > 1 {
                        await self?.addLog("── \(work.sheet.name) ──")
                    }

                    for (i, contact) in work.contacts.enumerated() {
                        if Task.isCancelled {
                            await self?.handleCancellation(generated: generated)
                            return
                        }

                        let vcf      = VCardBuilder.build(from: contact)
                        let filename = Self.makeFilename(for: contact, index: i + 1)
                        let ext      = format.rawValue.lowercased()
                        let dest     = outputDir.appendingPathComponent("\(filename)\(work.suffix).\(ext)")

                        let written: Bool
                        switch format {
                        case .svg:
                            if let svg = SVGQRGenerator.generate(from: vcf, foreground: fgHex, background: bgHex,
                                                                 sizeAttribute: svgSizeAttr) {
                                try svg.write(to: dest, atomically: true, encoding: .utf8)
                                written = true
                            } else { written = false }
                        case .png:
                            if let data = PNGQRGenerator.generate(from: vcf, foreground: fgHex, background: bgHex,
                                                                   size: pxSize) {
                                try data.write(to: dest)
                                written = true
                            } else { written = false }
                        }

                        globalIndex += 1
                        if written {
                            generated += 1
                            let p = Double(globalIndex) / Double(totalContacts)
                            await self?.report(progress: p,
                                               message: "✓ \(contact.displayName) → \(filename)\(work.suffix).\(ext)")
                        } else {
                            await self?.addLog("⚠︎ Could not generate QR for \(contact.displayName)", isError: true)
                        }
                    }
                }

                let summary = allWork.count > 1
                    ? "Done. Generated \(generated) QR code(s) across \(allWork.count) sheets."
                    : "Done. Generated \(generated) QR code(s)."
                await self?.finish(generated: generated, outputURL: outputDir, message: summary)
            } catch {
                await self?.fail(error.localizedDescription)
            }
        }
    }

    func cancelExport() {
        exportTask?.cancel()
    }

    func reset() {
        exportTask?.cancel()
        previewTask?.cancel()
        pollingTask?.cancel()
        fileURL                   = nil
        sheets                    = []
        isDone                    = false
        isExporting               = false
        progress                  = 0
        previewContacts           = []
        previewQRImage            = nil
        totalContactCount         = 0
        qrForeground              = .black
        qrBackground              = .white
        exportFormat              = .svg
        exportSize                = 500
        exportSizeUnit            = .px
        sheetSuffixes             = [:]
        exportSheetIndices        = []
        fileChangedOnDisk         = false
        lastKnownModificationDate = nil
        logEntries.removeAll()
    }

    // MARK: — Private helpers

    nonisolated static func makeFilename(for contact: Contact, index: Int) -> String {
        let parts = [contact.lastName, contact.firstName].filter { !$0.isEmpty }
        let base  = parts.joined(separator: "_")
            .replacingOccurrences(of: " ", with: "_")
            .filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        return base.isEmpty ? String(format: "contact_%04d", index) : base
    }

    /// Renders a QR code as an NSImage for preview, using pixel-reading + CGContext for accurate colours.
    nonisolated static func makePreviewImage(
        from text: String,
        size: CGFloat,
        foregroundHex: String = "#000000",
        backgroundHex: String = "#ffffff"
    ) -> NSImage? {
        guard let data = text.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let ciImage = filter.outputImage else { return nil }

        let ciContext = CIContext()
        guard let src = ciContext.createCGImage(ciImage, from: ciImage.extent,
                                                format: .RGBA8,
                                                colorSpace: CGColorSpaceCreateDeviceRGB())
        else { return nil }

        let qrW = src.width
        let qrH = src.height
        guard let cfData = src.dataProvider?.data,
              let ptr   = CFDataGetBytePtr(cfData) else { return nil }
        let bytesPerRow  = src.bytesPerRow
        let bytesPerPx   = src.bitsPerPixel / 8

        // Parse hex colours
        func rgba(_ hex: String) -> (CGFloat, CGFloat, CGFloat) {
            let h   = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            var rgb: UInt64 = 0
            Scanner(string: h).scanHexInt64(&rgb)
            return (CGFloat((rgb >> 16) & 0xff) / 255,
                    CGFloat((rgb >>  8) & 0xff) / 255,
                    CGFloat( rgb        & 0xff) / 255)
        }
        let (fgR, fgG, fgB) = rgba(foregroundHex)
        let (bgR, bgG, bgB) = rgba(backgroundHex)

        let intSize = Int(size)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let ctx = CGContext(data: nil,
                                  width: intSize, height: intSize,
                                  bitsPerComponent: 8, bytesPerRow: intSize * 4,
                                  space: colorSpace, bitmapInfo: bitmapInfo.rawValue)
        else { return nil }

        let scale = CGFloat(intSize) / CGFloat(qrW)

        // Background
        ctx.setFillColor(red: bgR, green: bgG, blue: bgB, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: intSize, height: intSize))

        // Dark modules
        ctx.setFillColor(red: fgR, green: fgG, blue: fgB, alpha: 1)
        for y in 0..<qrH {
            for x in 0..<qrW {
                let offset = y * bytesPerRow + x * bytesPerPx
                if ptr[offset] < 128 {
                    let rect = CGRect(
                        x: CGFloat(x) * scale,
                        y: CGFloat(qrH - y - 1) * scale,
                        width: scale, height: scale
                    )
                    ctx.fill(rect)
                }
            }
        }

        guard let result = ctx.makeImage() else { return nil }
        return NSImage(cgImage: result, size: NSSize(width: size, height: size))
    }

    private func report(progress value: Double, message: String) {
        progress = value
        addLog(message)
    }

    private func finish(generated: Int, outputURL: URL, message: String) {
        lastGeneratedCount = generated
        isExporting        = false
        isDone             = true
        addLog(message)
    }

    private func handleCancellation(generated: Int) {
        isExporting = false
        addLog("Export cancelled. \(generated) file(s) written before stopping.")
    }

    private func fail(_ message: String) {
        isExporting = false
        addLog(message, isError: true)
    }

    func addLog(_ message: String, isError: Bool = false) {
        let entry = LogEntry(message: message, isError: isError)
        logEntries.insert(entry, at: 0)
        if logEntries.count > 200 {
            logEntries = Array(logEntries.prefix(200))
        }
    }
}
