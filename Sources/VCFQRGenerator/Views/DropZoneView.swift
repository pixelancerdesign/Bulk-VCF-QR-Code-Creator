import SwiftUI
import UniformTypeIdentifiers

struct DropZoneView: View {
    @EnvironmentObject var state: AppState
    @State private var isTargeted     = false
    @State private var showFilePicker = false
    @State private var showSavePicker = false
    @State private var iconScale: CGFloat = 1.0

    private let xlsxType = UTType(filenameExtension: "xlsx") ?? .data

    var body: some View {
        VStack(spacing: DS.s2) {
            dropZone
            if state.fileURL == nil {
                bottomBar
            }
        }
    }

    // MARK: — Drop zone

    var dropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: DS.radius)
                .fill(isTargeted
                    ? Color.brand.opacity(0.06)
                    : Color(NSColor.controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.radius)
                        .strokeBorder(
                            isTargeted ? Color.brand : Color(NSColor.separatorColor).opacity(0.7),
                            style: StrokeStyle(lineWidth: isTargeted ? 1.5 : 1, dash: [6, 4])
                        )
                )
                .shadow(color: DS.shadowSm.color, radius: DS.shadowSm.radius, y: DS.shadowSm.y)
                .animation(DS.fast, value: isTargeted)

            if let fileURL = state.fileURL {
                fileSelectedContent(fileURL)
            } else {
                emptyContent
            }
        }
        .frame(height: state.fileURL == nil ? 140 : 70)
        .animation(DS.normal, value: state.fileURL == nil)
        .onDrop(of: [xlsxType], isTargeted: $isTargeted) { providers in
            handleDrop(providers)
        }
        .onTapGesture {
            if state.fileURL == nil { showFilePicker = true }
        }
        .fileImporter(
            isPresented: $showFilePicker,
            allowedContentTypes: [xlsxType],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                state.loadFile(url: url)
            }
        }
        .onChange(of: isTargeted) { targeted in
            withAnimation(DS.spring) {
                iconScale = targeted ? 1.18 : 1.0
            }
        }
    }

    // MARK: — Empty state

    var emptyContent: some View {
        VStack(spacing: DS.s2) {
            ZStack {
                Circle()
                    .fill(isTargeted ? Color.brand.opacity(0.12) : Color(NSColor.separatorColor).opacity(0.15))
                    .frame(width: 52, height: 52)
                Image(systemName: isTargeted ? "arrow.down.circle.fill" : "arrow.down.doc")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(isTargeted ? Color.brand : Color.secondary)
            }
            .scaleEffect(iconScale)
            .animation(DS.spring, value: isTargeted)

            VStack(spacing: 3) {
                Text(isTargeted ? "Release to import" : "Drop your Excel file here")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isTargeted ? Color.brand : Color.primary)
                Text("or click to browse  •  .xlsx only")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: — File selected state

    func fileSelectedContent(_ url: URL) -> some View {
        HStack(spacing: DS.s3) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.radiusXs)
                    .fill(Color.brand.opacity(0.1))
                    .frame(width: 36, height: 36)
                Image(systemName: "doc.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.brand)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text("\(state.sheets.count) sheet(s) detected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Open in Excel / Numbers
            Button {
                state.openSourceFileInExternalApp()
            } label: {
                Label("Open", systemImage: "arrow.up.forward.app")
                    .font(.caption.weight(.medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Open source file in Excel or Numbers")

            // Re-parse without re-selecting
            Button {
                state.reloadCurrentFile()
            } label: {
                Label("Reload", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Re-read the file from disk after saving changes")

            Button {
                showFilePicker = true
            } label: {
                Text("Change")
                    .font(.caption.weight(.medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, DS.s4)
    }

    // MARK: — Bottom bar (template + recent files)

    var bottomBar: some View {
        HStack(spacing: 0) {
            Button {
                showSavePicker = true
            } label: {
                Label("Get Template", systemImage: "arrow.down.circle")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.brand)
            }
            .buttonStyle(.plain)
            .hoverScale(1.05)
            .fileExporter(
                isPresented: $showSavePicker,
                document: TemplateDocument(),
                contentType: xlsxType,
                defaultFilename: "Business Cards Template"
            ) { _ in }

            if !state.recentFiles.isEmpty {
                Rectangle()
                    .fill(Color(NSColor.separatorColor))
                    .frame(width: 1, height: 12)
                    .padding(.horizontal, DS.s3)

                Label("Recent:", systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.trailing, DS.s2)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s2) {
                        ForEach(state.recentFiles, id: \.path) { url in
                            Button {
                                state.loadFile(url: url)
                            } label: {
                                Text(url.deletingPathExtension().lastPathComponent)
                                    .font(.caption)
                                    .lineLimit(1)
                                    .padding(.horizontal, DS.s2)
                                    .padding(.vertical, DS.s1)
                                    .background(
                                        Capsule()
                                            .fill(Color(NSColor.controlBackgroundColor))
                                            .overlay(
                                                Capsule().strokeBorder(
                                                    Color(NSColor.separatorColor).opacity(0.7),
                                                    lineWidth: 0.5
                                                )
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                            .hoverScale(1.04)
                        }
                    }
                }

                Button {
                    state.clearRecentFiles()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(Color.secondary.opacity(0.5))
                }
                .buttonStyle(.plain)
                .help("Clear recent files")
                .padding(.leading, DS.s1)
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: — Drop handler

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: xlsxType.identifier, options: nil) { item, _ in
            DispatchQueue.main.async {
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else if let fileURL = item as? URL {
                    url = fileURL
                } else {
                    url = nil
                }
                if let url { state.loadFile(url: url) }
            }
        }
        return true
    }
}

// MARK: — Template document

struct TemplateDocument: FileDocument {
    static var readableContentTypes: [UTType] { [UTType(filenameExtension: "xlsx") ?? .data] }
    init() {}
    init(configuration: ReadConfiguration) throws {}

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let url  = Bundle.appResources.url(forResource: "Business Cards Template", withExtension: "xlsx"),
              let data = try? Data(contentsOf: url) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return FileWrapper(regularFileWithContents: data)
    }
}
