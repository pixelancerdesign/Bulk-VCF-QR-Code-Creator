import SwiftUI
import AppKit

struct BrandingView: View {
    @State private var isHovered = false

    private let tipURL = URL(string: "https://www.paypal.com/donate/?hosted_button_id=APVR2MDU7FRX6")

    var body: some View {
        HStack(spacing: DS.s3) {
            if let url  = Bundle.appResources.url(forResource: "pixelancer_logo", withExtension: "png"),
               let logo = NSImage(contentsOf: url) {
                Image(nsImage: logo)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 28)
                    .opacity(0.5)
            }

            Spacer()

            // Donate button
            Button { if let url = tipURL { NSWorkspace.shared.open(url) } } label: {
                HStack(spacing: DS.s2) {
                    Text(isHovered ? "🪙" : "🎮")
                        .font(.system(size: 12))
                        .animation(DS.fast, value: isHovered)
                    Text("Insert coin")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(isHovered ? Color.brand : Color.secondary)
                }
                .padding(.horizontal, DS.s3)
                .padding(.vertical, DS.s1 + 2)
                .background(
                    Capsule()
                        .fill(isHovered ? Color.brand.opacity(0.08) : Color.clear)
                        .overlay(
                            Capsule().strokeBorder(
                                isHovered ? Color.brand.opacity(0.35) : Color(NSColor.separatorColor).opacity(0.5),
                                lineWidth: 1
                            )
                        )
                )
                .scaleEffect(isHovered ? 1.04 : 1.0)
                .animation(DS.spring, value: isHovered)
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
        }
        .padding(.horizontal, DS.s5)
        .padding(.vertical, DS.s2)
    }
}
