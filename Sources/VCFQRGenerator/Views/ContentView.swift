import SwiftUI
import AppKit

struct ContentView: View {
    private static let appIcon: NSImage? = {
        guard let url = Bundle.appResources.url(forResource: "app_icon", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()
    @EnvironmentObject var state: AppState
    @State private var showStaleExportAlert = false

    var body: some View {
        VStack(spacing: 0) {
            header

            // ── File-changed banner ───────────────────────────────────────
            if state.fileChangedOnDisk {
                fileChangedBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ScrollView {
                VStack(spacing: DS.s4) {
                    DropZoneView()
                    if state.fileURL != nil {
                        ConfigView(showStaleExportAlert: $showStaleExportAlert)
                    }
                    if !state.logEntries.isEmpty || state.isExporting {
                        ExportLogView()
                    }
                }
                .padding(DS.s5)
            }

            if state.isDone {
                doneFooter
            }

            Divider().opacity(0.4)
            BrandingView()
        }
        .frame(width: DS.windowWidth)
        .frame(minHeight: 500)
        .background(Color(NSColor.windowBackgroundColor))
        .animation(DS.normal, value: state.fileChangedOnDisk)
        // Confirmation when user tries to export with a stale file
        .confirmationDialog(
            "Source file has changed",
            isPresented: $showStaleExportAlert,
            titleVisibility: .visible
        ) {
            Button("Reload First") { state.reloadCurrentFile() }
            Button("Generate Anyway", role: .destructive) { state.startExport() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The source file was modified since it was last loaded. Reload to include the latest changes, or generate from the current data.")
        }
    }

    // MARK: — File-changed banner

    var fileChangedBanner: some View {
        HStack(spacing: DS.s3) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.subheadline)

            Text("Source file was modified — reload to see the latest contacts.")
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)

            Spacer()

            Button("Reload Now") {
                state.reloadCurrentFile()
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.small)

            Button {
                state.fileChangedOnDisk = false
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, DS.s5)
        .padding(.vertical, DS.s3)
        .background(Color.orange.opacity(0.08))
        .overlay(alignment: .bottom) {
            Divider().opacity(0.4)
        }
    }

    // MARK: — Header

    var header: some View {
        ZStack(alignment: .bottom) {
            // Gradient tint strip
            LinearGradient(
                colors: [Color.brand.opacity(0.07), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 72)

            HStack(spacing: DS.s3) {
                Group {
                    if let icon = Self.appIcon {
                        Image(nsImage: icon)
                            .resizable()
                            .interpolation(.high)
                    } else {
                        Image(systemName: "qrcode")
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.brand)
                    }
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 11))
                .shadow(color: Color.brand.opacity(0.25), radius: 8, y: 3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("VCF QR Generator")
                        .font(.title3.weight(.bold))
                    Text("Excel  →  vCard QR Codes")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if state.fileURL != nil || state.isDone {
                    Button {
                        state.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 30)
                            .background(
                                Circle()
                                    .fill(Color(NSColor.controlBackgroundColor))
                                    .shadow(color: DS.shadowSm.color, radius: DS.shadowSm.radius, y: DS.shadowSm.y)
                            )
                    }
                    .buttonStyle(.plain)
                    .hoverScale(1.08)
                    .help("Start over")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, DS.s5)
            .padding(.vertical, DS.s4)
        }
        .animation(DS.normal, value: state.fileURL == nil)
    }

    // MARK: — Done footer

    var doneFooter: some View {
        VStack(spacing: 0) {
            Divider().opacity(0.4)
            HStack(spacing: DS.s3) {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.15))
                        .frame(width: 32, height: 32)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.system(size: 18))
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Export complete")
                        .font(.subheadline.weight(.semibold))
                    Text("\(state.lastGeneratedCount) QR code(s) generated")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let outputURL = state.outputURL {
                    Button {
                        NSWorkspace.shared.open(outputURL)
                    } label: {
                        Label("Show in Finder", systemImage: "folder")
                            .font(.subheadline.weight(.medium))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.brand)
                    .controlSize(.small)
                    .hoverScale(1.03)
                }
            }
            .padding(.horizontal, DS.s5)
            .padding(.vertical, DS.s3)
            .background(Color.green.opacity(0.05))
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
