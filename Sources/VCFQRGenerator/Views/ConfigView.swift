import SwiftUI

// MARK: - ConfigView

struct ConfigView: View {
    @EnvironmentObject var state: AppState
    @Binding var showStaleExportAlert: Bool
    @State private var showOutputPicker  = false
    @State private var exportHovered     = false
    @State private var editingSchemeID: UUID? = nil
    @State private var editingName:     String = ""

    var body: some View {
        VStack(spacing: DS.s3) {
            sheetSection
            if state.totalContactCount > 0 || state.isLoadingPreview {
                previewSection
            }
            columnMappingSection
            colorSection
            formatSection
            outputSection
            exportButton
        }
    }

    // MARK: — Sheet selector

    var sheetSection: some View {
        VStack(alignment: .leading, spacing: DS.s3) {
            // Header
            HStack {
                DSLabel(title: "Sheets", icon: "tablecells")
                Spacer()
                if state.sheets.count > 1 {
                    let allSelected = state.exportSheetIndices.count == state.sheets.count
                    Button(allSelected ? "Deselect All" : "Select All") {
                        state.exportSheetIndices = allSelected ? [] : Set(state.sheets.indices)
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.brand)
                    .accessibilityLabel(allSelected ? "Deselect all sheets" : "Select all sheets")
                }
            }

            // Hint
            Text("Check the sheets you want to export. Tap a name to preview its contacts.")
                .font(.caption2)
                .foregroundStyle(.tertiary)

            // Sheet rows — use indices as id so SwiftUI tracks by position, not offset
            VStack(spacing: DS.s1 / 2) {
                ForEach(state.sheets.indices, id: \.self) { index in
                    sheetRow(index: index, sheet: state.sheets[index])
                }
            }

            // Selection summary
            let selected = state.exportSheetIndices.count
            let total    = state.sheets.count
            HStack(spacing: DS.s1) {
                Image(systemName: selected == total ? "checkmark.circle.fill" : "circle.dotted")
                    .font(.caption2)
                    .foregroundStyle(selected == total ? Color.brand : Color.secondary)
                Text(selected == total
                     ? "All \(total) sheet(s) selected for export"
                     : "\(selected) of \(total) sheet(s) selected for export")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .animation(DS.fast, value: selected)

            // Live filename preview
            if let first = state.previewContacts.first {
                let suffix  = state.sheetSuffixes[state.selectedSheet?.name ?? ""] ?? ""
                let base    = AppState.makeFilename(for: first, index: 1)
                let ext     = state.exportFormat.rawValue.lowercased()
                let example = "\(base)\(suffix).\(ext)"
                HStack(spacing: DS.s1) {
                    Image(systemName: "doc.text")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text("Example:")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text(example)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .dsCard()
    }

    @ViewBuilder
    private func sheetRow(index: Int, sheet: SheetInfo) -> some View {
        let isPreview  = state.selectedSheetIndex == index
        let isIncluded = state.exportSheetIndices.contains(index)

        HStack(spacing: DS.s2) {
            // ── Checkbox: include / exclude from export ──
            Button {
                state.exportSheetIndices.formSymmetricDifference([index])
            } label: {
                Image(systemName: isIncluded ? "checkmark.square.fill" : "square")
                    .foregroundStyle(isIncluded ? Color.brand : Color(NSColor.separatorColor))
                    .font(.system(size: 15))
                    .animation(DS.fast, value: isIncluded)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isIncluded ? "Deselect \(sheet.name)" : "Select \(sheet.name)")

            // ── Sheet name: tap to preview ──
            Button {
                state.selectedSheetIndex = index
            } label: {
                Text(sheet.name)
                    .font(.subheadline.weight(isPreview ? .semibold : .regular))
                    .foregroundStyle(isPreview ? Color.brand : Color.primary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows a preview of this sheet's contacts")

            // ── Previewing badge (replaces eye icon — unambiguous) ──
            if isPreview {
                Text("Previewing")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(Color.brand)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(
                        Capsule().fill(Color.brand.opacity(0.1))
                    )
                    .transition(.scale.combined(with: .opacity))
            }

            // ── File tag (filename suffix) ──
            HStack(spacing: DS.s1) {
                Text("File tag")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                TextField("_EN", text: Binding(
                    get: { state.sheetSuffixes[sheet.name] ?? "" },
                    set: { state.sheetSuffixes[sheet.name] = $0 }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.system(.caption, design: .monospaced))
                .frame(width: 52)
                .accessibilityLabel("Filename tag for \(sheet.name)")
            }
        }
        .padding(.horizontal, DS.s2)
        .padding(.vertical, DS.s1 + 1)
        .background(
            // Animation scoped to background only — avoids animating TextFields
            RoundedRectangle(cornerRadius: DS.radiusXs)
                .fill(isPreview ? Color.brand.opacity(0.06) : Color.clear)
                .animation(DS.fast, value: isPreview)
        )
    }

    // MARK: — Preview

    var previewSection: some View {
        HStack(spacing: DS.s4) {
            // QR thumbnail
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusSm)
                    .fill(state.qrBackground)
                    .frame(width: 110, height: 110)
                    .shadow(color: DS.shadowMd.color, radius: DS.shadowMd.radius, y: DS.shadowMd.y)

                if state.isLoadingPreview {
                    ProgressView()
                        .scaleEffect(0.7)
                } else if let img = state.previewQRImage {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 110, height: 110)
                        .clipShape(RoundedRectangle(cornerRadius: DS.radiusSm))
                        .transition(.opacity.animation(DS.normal))
                }
            }
            .animation(DS.normal, value: state.isLoadingPreview)

            VStack(alignment: .leading, spacing: DS.s2) {
                HStack(spacing: DS.s2) {
                    Image(systemName: "person.2.fill")
                        .foregroundStyle(Color.brand)
                        .font(.callout)
                    Text("\(state.totalContactCount) contact(s) found")
                        .font(.subheadline.weight(.semibold))
                }

                if let first = state.previewContacts.first {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(first.displayName)
                            .font(.callout.weight(.medium))
                            .lineLimit(1)

                        if !first.company.isEmpty {
                            Label(first.company, systemImage: "building.2")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        if !first.email.isEmpty {
                            Label(first.email, systemImage: "envelope")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        let phone = [first.mobile, first.phone].first { !$0.isEmpty } ?? ""
                        if !phone.isEmpty {
                            Label(phone, systemImage: "phone")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            Spacer()
        }
        .dsCard()
    }

    // MARK: — Column mapping

    var columnMappingSection: some View {
        VStack(alignment: .leading, spacing: DS.s3) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    DSLabel(title: "Match Spreadsheet Columns", icon: "square.grid.3x3")
                    Text("Enter the column letter from your Excel file for each field.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                Spacer()
                Button("Reset") { state.columnMapping = .default }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.brand)
            }

            LazyVGrid(
                columns: [GridItem(.flexible()), GridItem(.flexible())],
                spacing: DS.s2
            ) {
                ForEach(ColumnMapping.fields, id: \.label) { field in
                    HStack(spacing: DS.s2) {
                        Text(field.label)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(width: 68, alignment: .leading)
                            .lineLimit(1)

                        Text("Col")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)

                        TextField("–", text: Binding(
                            get: { state.columnMapping[keyPath: field.key] },
                            set: { state.columnMapping[keyPath: field.key] = $0 }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.caption, design: .monospaced))
                        .frame(width: 32)
                        .multilineTextAlignment(.center)
                        .accessibilityLabel("\(field.label) column letter")

                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .dsCard()
    }

    // MARK: — QR colours

    var colorSection: some View {
        VStack(alignment: .leading, spacing: DS.s3) {
            HStack {
                DSLabel(title: "QR Colours", icon: "paintpalette")
                Spacer()
                Button("Reset") {
                    state.qrForeground = .black
                    state.qrBackground = .white
                }
                .buttonStyle(.plain)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.brand)
            }

            // Colour pickers + save
            HStack(spacing: DS.s3) {
                VStack(alignment: .leading, spacing: DS.s2) {
                    ColorPicker("Foreground", selection: $state.qrForeground, supportsOpacity: false)
                        .font(.caption)
                    ColorPicker("Background", selection: $state.qrBackground, supportsOpacity: false)
                        .font(.caption)
                }

                Spacer()

                Button {
                    state.saveCurrentScheme()
                } label: {
                    Label("Save", systemImage: "square.and.arrow.down")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            // Saved schemes
            if !state.savedColorSchemes.isEmpty {
                DSDivider()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s2) {
                        ForEach(state.savedColorSchemes) { scheme in
                            savedSchemeChip(scheme)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .dsCard()
    }

    @ViewBuilder
    private func savedSchemeChip(_ scheme: SavedColorScheme) -> some View {
        let isEditing = editingSchemeID == scheme.id

        HStack(spacing: DS.s1) {
            // Colour preview
            Button {
                state.qrForeground = Color(hex: scheme.foregroundHex)
                state.qrBackground = Color(hex: scheme.backgroundHex)
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: DS.radiusXs)
                        .fill(Color(hex: scheme.backgroundHex))
                        .frame(width: 28, height: 28)
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.radiusXs)
                                .strokeBorder(Color(NSColor.separatorColor).opacity(0.4), lineWidth: 0.5)
                        )
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: scheme.foregroundHex))
                        .frame(width: 14, height: 14)
                }
            }
            .buttonStyle(.plain)
            .hoverScale(1.06)

            if isEditing {
                TextField("Name", text: $editingName)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11, design: .default))
                    .frame(width: 72)
                    .onSubmit {
                        let trimmed = editingName.trimmingCharacters(in: .whitespaces)
                        if !trimmed.isEmpty {
                            state.renameScheme(id: scheme.id, to: trimmed)
                        }
                        editingSchemeID = nil
                    }
            } else {
                Text(scheme.name)
                    .font(.system(size: 11))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .onTapGesture {
                        editingName     = scheme.name
                        editingSchemeID = scheme.id
                    }
            }

            Button {
                state.deleteScheme(id: scheme.id)
                if editingSchemeID == scheme.id { editingSchemeID = nil }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, DS.s2)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: DS.radiusXs)
                .fill(Color(NSColor.controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radiusXs)
                        .strokeBorder(Color(NSColor.separatorColor).opacity(0.4), lineWidth: 0.5)
                )
        )
        .shadow(color: DS.shadowSm.color, radius: DS.shadowSm.radius, y: DS.shadowSm.y)
    }

    // MARK: — Export format & size

    var formatSection: some View {
        VStack(alignment: .leading, spacing: DS.s3) {
            HStack(spacing: DS.s3) {
                DSLabel(title: "Format & Size", icon: "doc.badge.gearshape")
                Spacer()
                Picker("", selection: $state.exportFormat) {
                    ForEach(ExportFormat.allCases) { fmt in
                        Text(fmt.rawValue).tag(fmt)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
            }

            HStack(spacing: DS.s2) {
                Text("Size")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField("500", value: $state.exportSize, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.caption, design: .monospaced))
                    .frame(width: 72)
                    .multilineTextAlignment(.trailing)

                Picker("", selection: $state.exportSizeUnit) {
                    ForEach(SizeUnit.allCases) { unit in
                        Text(unit.rawValue).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 72)

                Spacer()

                Text(state.exportSizeUnit == .px
                     ? "\(Int(state.exportSize)) × \(Int(state.exportSize)) px"
                     : String(format: "%.1f × %.1f cm", state.exportSize, state.exportSize))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .dsCard()
    }

    // MARK: — Output folder

    var outputSection: some View {
        HStack(spacing: DS.s3) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusXs)
                    .fill(state.outputURL == nil
                        ? Color(NSColor.separatorColor).opacity(0.15)
                        : Color.brand.opacity(0.1))
                    .frame(width: 36, height: 36)
                Image(systemName: "folder.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(state.outputURL == nil ? Color.secondary : Color.brand)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Output Folder")
                    .font(.subheadline.weight(.medium))
                if let url = state.outputURL {
                    Text(url.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else {
                    Text("No folder selected")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button(state.outputURL == nil ? "Choose…" : "Change") {
                showOutputPicker = true
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .dsCard()
        .fileImporter(
            isPresented: $showOutputPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                state.outputURL = url
            }
        }
    }

    // MARK: — Export button

    var exportButton: some View {
        Button {
            if state.fileChangedOnDisk {
                showStaleExportAlert = true   // ask user to reload or proceed
            } else {
                state.startExport()
            }
        } label: {
            HStack(spacing: DS.s2) {
                if state.isExporting {
                    ProgressView()
                        .scaleEffect(0.7)
                        .frame(width: 16, height: 16)
                } else {
                    Image(systemName: "qrcode")
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(state.isExporting ? "Generating…" : {
                    let n = state.exportSheetIndices.count
                    return n > 1 ? "Generate QR Codes (\(n) sheets)" : "Generate QR Codes"
                }())
                .font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background(
                Group {
                    if state.canExport {
                        LinearGradient(
                            colors: [Color.brand, Color.brand.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    } else {
                        Color(NSColor.controlColor)
                    }
                }
            )
            .foregroundStyle(state.canExport ? .white : Color.secondary)
            .clipShape(RoundedRectangle(cornerRadius: DS.radiusSm))
            .shadow(
                color: state.canExport ? Color.brand.opacity(0.35) : .clear,
                radius: exportHovered ? 12 : 6,
                y: exportHovered ? 4 : 2
            )
            .scaleEffect(exportHovered && state.canExport ? 1.015 : 1.0)
            .animation(DS.spring, value: exportHovered)
        }
        .buttonStyle(.plain)
        .disabled(!state.canExport)
        .onHover { exportHovered = $0 }
    }
}
