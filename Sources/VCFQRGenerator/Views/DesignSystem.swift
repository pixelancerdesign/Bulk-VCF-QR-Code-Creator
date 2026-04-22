import SwiftUI

// MARK: - Brand Colors

extension Color {
    static let brand     = Color(red: 0.22,  green: 0.52,  blue: 0.98)    // Primary blue
    static let brandTeal = Color(red: 0.102, green: 0.925, blue: 0.761)   // Pixelancer teal
    static let brandNavy = Color(red: 0.09,  green: 0.106, blue: 0.18)    // Dark navy
}

// MARK: - Design Tokens

enum DS {
    // Layout
    static let windowWidth: CGFloat    = 580
    static let contentPadding: CGFloat = 20

    // Shape
    static let radius: CGFloat   = 14
    static let radiusSm: CGFloat = 8
    static let radiusXs: CGFloat = 5

    // Spacing (8 pt grid)
    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 20
    static let s6: CGFloat = 24

    // Elevation
    static let shadowSm = ShadowToken(color: .black.opacity(0.05), radius: 4,  y: 2)
    static let shadowMd = ShadowToken(color: .black.opacity(0.07), radius: 8,  y: 3)
    static let shadowLg = ShadowToken(color: .black.opacity(0.10), radius: 16, y: 6)

    // Animation
    static let fast:   Animation = .easeInOut(duration: 0.15)
    static let normal: Animation = .easeInOut(duration: 0.25)
    static let spring: Animation = .spring(response: 0.3, dampingFraction: 0.7)
}

struct ShadowToken {
    let color: Color
    let radius: CGFloat
    let y: CGFloat
}

// MARK: - View Modifiers

extension View {
    /// Standard card surface
    func dsCard() -> some View {
        self
            .padding(DS.s4)
            .background(
                RoundedRectangle(cornerRadius: DS.radius)
                    .fill(Color(NSColor.controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.radius)
                            .strokeBorder(Color(NSColor.separatorColor).opacity(0.5), lineWidth: 0.5)
                    )
                    .shadow(color: DS.shadowMd.color, radius: DS.shadowMd.radius, y: DS.shadowMd.y)
            )
    }

    /// Hover scale spring
    func hoverScale(_ amount: CGFloat = 1.015) -> some View {
        modifier(HoverScaleModifier(amount: amount))
    }
}

private struct HoverScaleModifier: ViewModifier {
    let amount: CGFloat
    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(hovered ? amount : 1.0)
            .animation(DS.spring, value: hovered)
            .onHover { hovered = $0 }
    }
}

// MARK: - Reusable components

struct DSLabel: View {
    let title: String
    let icon:  String

    var body: some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}

struct DSDivider: View {
    var body: some View {
        Divider().opacity(0.6)
    }
}
