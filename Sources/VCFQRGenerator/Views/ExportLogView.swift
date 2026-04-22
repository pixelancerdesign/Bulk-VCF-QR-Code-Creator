import SwiftUI

struct ExportLogView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            logHeader
            DSDivider()
            if state.isExporting {
                progressBar
                DSDivider()
            }
            logEntries
        }
        .dsCard()
    }

    // MARK: — Header

    var logHeader: some View {
        HStack {
            DSLabel(title: "Export Log", icon: "list.bullet.rectangle")

            Spacer()

            if state.isExporting {
                HStack(spacing: DS.s3) {
                    Text("\(Int(state.progress * 100))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.brand)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(DS.fast, value: state.progress)

                    Button {
                        state.cancelExport()
                    } label: {
                        Label("Cancel", systemImage: "xmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .hoverScale(1.05)
                }
            } else if !state.logEntries.isEmpty {
                Button("Clear") { state.logEntries.removeAll() }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, DS.s3)
    }

    // MARK: — Animated progress bar

    var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.brand.opacity(0.12))
                    .frame(height: 6)

                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        LinearGradient(
                            colors: [Color.brand, Color.brandTeal],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(6, geo.size.width * state.progress), height: 6)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: state.progress)
            }
        }
        .frame(height: 6)
        .padding(.vertical, DS.s3)
    }

    // MARK: — Log rows

    var logEntries: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(state.logEntries) { entry in
                    LogRow(entry: entry)
                    if entry.id != state.logEntries.last?.id {
                        Divider()
                            .padding(.leading, DS.s4)
                            .opacity(0.3)
                    }
                }
            }
            .padding(.top, DS.s2)
        }
        .frame(maxHeight: 220)
    }
}

// MARK: — Log Row

struct LogRow: View {
    let entry: LogEntry

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        HStack(alignment: .top, spacing: DS.s2) {
            Text(Self.formatter.string(from: entry.timestamp))
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.tertiary)
                .frame(width: 54, alignment: .leading)

            rowIcon
                .padding(.top, 1)

            Text(entry.message)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(entry.isError ? .red : .primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, DS.s1)
        .padding(.vertical, DS.s2)
        .background(entry.isError ? Color.red.opacity(0.04) : Color.clear)
    }

    @ViewBuilder
    var rowIcon: some View {
        if entry.isError {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.red)
        } else if entry.message.hasPrefix("✓") {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 10))
                .foregroundStyle(Color.brand)
        } else {
            Circle()
                .fill(Color(NSColor.tertiaryLabelColor))
                .frame(width: 5, height: 5)
                .padding(.top, 3)
        }
    }
}
