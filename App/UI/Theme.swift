// The shared look: neutral colours, the brand colours of the connected organisation, the type scale and the small
// building blocks every screen uses (cards, buttons, avatars, pills, chips, toast). Values from DESIGN.md, section 1.

import SwiftUI

extension Color {
    /// `Color(hex: 0x1D4ED8)`.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Neutrals, the same for every organisation type.
enum Palette {
    static let background = Color(hex: 0xF4F6F9)
    static let surface = Color.white
    static let text = Color(hex: 0x0F172A)
    static let secondaryText = Color(hex: 0x5B6B80)
    static let hairline = Color(hex: 0xE2E8F0)
    static let success = Color(hex: 0x15803D)
    static let warning = Color(hex: 0xB45309)
    static let warningBackground = Color(hex: 0xFEF3C7)
    static let danger = Color(hex: 0xDC2626)
    /// Pill backgrounds for the neutral, success and danger tones.
    static let neutralBackground = Color(hex: 0xF1F5F9)
    static let successBackground = Color(hex: 0xDCFCE7)
    static let dangerBackground = Color(hex: 0xFEE2E2)
}

extension Brand {
    var primary: Color { Color(hex: primaryHex) }
    var primaryDark: Color { Color(hex: primaryDarkHex) }
    var tint: Color { Color(hex: tintHex) }
}

/// The type scale (system font).
enum AppFont {
    static let display = Font.system(size: 30, weight: .bold)
    static let title = Font.system(size: 22, weight: .bold)
    static let headline = Font.system(size: 17, weight: .semibold)
    static let body = Font.system(size: 15, weight: .regular)
    static let bodyStrong = Font.system(size: 15, weight: .semibold)
    static let label = Font.system(size: 13, weight: .semibold)
    static let caption = Font.system(size: 12, weight: .regular)
}

enum Metrics {
    static let sidePadding: CGFloat = 20
    static let cardPadding: CGFloat = 16
    static let cardGap: CGFloat = 12
    static let cardRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 12
}

// MARK: - Cards

struct CardBackground: ViewModifier {
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).stroke(Palette.hairline, lineWidth: 1)
            )
    }
}

extension View {
    /// A white card: radius 16, padding 16, hairline border.
    func card(padding: CGFloat = Metrics.cardPadding) -> some View {
        modifier(CardBackground(padding: padding))
    }

    /// A tinted card in the organisation's light colour.
    func tintCard(_ brand: Brand, padding: CGFloat = Metrics.cardPadding) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).fill(brand.tint))
    }

    /// The grey app background behind a screen.
    func screenBackground() -> some View {
        background(Palette.background.ignoresSafeArea())
    }
}

/// A 1-pt hairline between rows inside a card.
struct Hairline: View {
    var leadingInset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(Palette.hairline)
            .frame(height: 1)
            .padding(.leading, leadingInset)
    }
}

/// A screen title (22/700) at the top of a tab.
struct ScreenTitle: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(AppFont.title)
            .foregroundColor(Palette.text)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A section heading (17/600) above a card.
struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(AppFont.headline)
            .foregroundColor(Palette.text)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Buttons

/// Full-width primary button: radius 12, white label, dimmed when disabled.
struct PrimaryButtonStyle: ButtonStyle {
    let brand: Brand
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.bodyStrong)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: Metrics.buttonRadius, style: .continuous)
                    .fill(configuration.isPressed ? brand.primaryDark : brand.primary)
            )
            .opacity(isEnabled ? 1 : 0.45)
    }
}

/// A compact primary button (fully rounded) for inline actions such as "Turn on".
struct CompactPrimaryButtonStyle: ButtonStyle {
    let brand: Brand

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.label)
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(Capsule().fill(configuration.isPressed ? brand.primaryDark : brand.primary))
    }
}

/// A text button in the primary colour, with a 44-pt tap target.
struct TextButtonStyle: ButtonStyle {
    let brand: Brand
    var color: Color?

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.bodyStrong)
            .foregroundColor(color ?? brand.primary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

// MARK: - Small parts

/// A circle with initials: tint background, primary letters.
struct Avatar: View {
    let initials: String
    let size: CGFloat
    let brand: Brand

    var body: some View {
        Text(verbatim: initials)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundColor(brand.primary)
            .frame(width: size, height: size)
            .background(Circle().fill(brand.tint))
            .accessibilityHidden(true)
    }
}

/// An SF Symbol in a tint circle.
struct IconCircle: View {
    let symbol: String
    let size: CGFloat
    let brand: Brand
    var background: Color?

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundColor(brand.primary)
            .frame(width: size, height: size)
            .background(Circle().fill(background ?? brand.tint))
            .accessibilityHidden(true)
    }
}

/// A fully rounded status pill.
struct Pill: View {
    let text: String
    let tone: PillTone

    private var colors: (foreground: Color, background: Color) {
        switch tone {
        case .neutral: return (Palette.secondaryText, Palette.neutralBackground)
        case .warning: return (Palette.warning, Palette.warningBackground)
        case .success: return (Palette.success, Palette.successBackground)
        case .danger: return (Palette.danger, Palette.dangerBackground)
        }
    }

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(colors.foreground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(colors.background))
    }
}

/// A small data-category chip.
struct Chip: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(AppFont.caption)
            .foregroundColor(Palette.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Palette.neutralBackground))
            .overlay(Capsule().stroke(Palette.hairline, lineWidth: 1))
    }
}

/// A red inline error message.
struct ErrorMessage: View {
    let text: String

    var body: some View {
        Label {
            Text(verbatim: text).font(AppFont.body)
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
        }
        .foregroundColor(Palette.danger)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("error-message")
    }
}

/// A short message near the bottom of the screen ("Demo only: Send money").
struct ToastView: View {
    let message: String

    var body: some View {
        Text(verbatim: message)
            .font(AppFont.label)
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Capsule().fill(Palette.text.opacity(0.94)))
            .shadow(color: Color.black.opacity(0.15), radius: 8, y: 4)
            .padding(.horizontal, Metrics.sidePadding)
            .accessibilityIdentifier("toast")
    }
}

/// Lays chips out left to right, wrapping onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, maxWidth: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let origins = arrange(subviews, maxWidth: bounds.width).origins
        for (index, origin) in origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> (origins: [CGPoint], size: CGSize) {
        var origins: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var width: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            width = max(width, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (origins, CGSize(width: width, height: y + rowHeight))
    }
}
