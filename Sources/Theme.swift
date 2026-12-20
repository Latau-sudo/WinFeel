import AppKit
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity)
    }
}

enum Theme {
    static let ink = Color(hex: 0x101828)
    static let inkSoft = Color(hex: 0x344054)
    static let muted = Color(hex: 0x667085)
    static let faint = Color(hex: 0x98A2B3)
    static let canvas = Color(hex: 0xF3F1EC)
    static let canvasDeep = Color(hex: 0xEAE7DF)
    static let card = Color.white
    static let border = Color(hex: 0xE7E4DD)
    static let accent = Color(hex: 0x1769FF)
    static let accentBright = Color(hex: 0x3B8CFF)
    static let accentDeep = Color(hex: 0x0A3BB3)
    static let navy = Color(hex: 0x0B1736)
    static let lime = Color(hex: 0xC9F65B)
    static let limeSoft = Color(hex: 0xEEFBD0)
    static let mint = Color(hex: 0x12B76A)
    static let mintSoft = Color(hex: 0xE8F8F0)
    static let amber = Color(hex: 0xF79009)
    static let amberSoft = Color(hex: 0xFFF5E5)
    static let red = Color(hex: 0xE5484D)
    static let redSoft = Color(hex: 0xFFEDED)
    static let violet = Color(hex: 0x7A5AF8)
    static let violetSoft = Color(hex: 0xF1EEFF)
}

extension NSColor {
    static let wfCanvas = NSColor(srgbRed: 243 / 255, green: 241 / 255, blue: 236 / 255, alpha: 1)
}

// MARK: - Card

private struct CardModifier: ViewModifier {
    var padding: CGFloat
    var radius: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.card))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Theme.border.opacity(0.9), lineWidth: 1))
            .shadow(color: Color(hex: 0x101828, opacity: 0.045), radius: 20, x: 0, y: 8)
    }
}

extension View {
    func wfCard(padding: CGFloat = 22, radius: CGFloat = 24) -> some View {
        modifier(CardModifier(padding: padding, radius: radius))
    }
}

// MARK: - Brand mark

struct BrandMark: View {
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x347FFF), Color(hex: 0x0D47D1)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                        .stroke(Color.white.opacity(0.24), lineWidth: 1))
                .shadow(color: Color(hex: 0x1769FF, opacity: 0.38), radius: size * 0.28, x: 0, y: size * 0.12)

            Image(systemName: "computermouse.fill")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(.white)
                .offset(y: size * 0.015)

            Circle()
                .fill(Theme.lime)
                .frame(width: size * 0.19, height: size * 0.19)
                .overlay(Circle().stroke(Color(hex: 0x0D47D1), lineWidth: size * 0.035))
                .offset(x: size * 0.31, y: -size * 0.31)
        }
        .frame(width: size * 1.14, height: size * 1.14)
    }
}

// MARK: - Pills, dots, badges

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: color.opacity(0.55), radius: size * 0.5)
    }
}

struct Pill: View {
    let text: String
    var icon: String? = nil
    var tint: Color = Theme.accent
    var background: Color = Theme.accent.opacity(0.1)

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule(style: .continuous).fill(background))
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Theme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(tint))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.2), lineWidth: 1))
            .shadow(color: tint.opacity(configuration.isPressed ? 0.15 : 0.32), radius: 12, x: 0, y: 5)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(isEnabled ? Theme.ink : Theme.faint)
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(configuration.isPressed ? Color(hex: 0xF2F0EA) : Color.white))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1))
            .opacity(isEnabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PlainTextButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.accent.opacity(configuration.isPressed ? 0.12 : 0)))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// MARK: - Toggle row

struct SettingToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var disabled = false

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(disabled ? Theme.faint : Theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.muted.opacity(disabled ? 0.6 : 1))
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(1.5)
                }
            }
            Spacer(minLength: 10)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.accent)
                .controlSize(.small)
                .disabled(disabled)
        }
        .opacity(disabled ? 0.72 : 1)
    }
}

// MARK: - Page header

struct PageHeader<Trailing: View>: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 7) {
                Text(eyebrow)
                    .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                    .tracking(1.7)
                    .foregroundStyle(Theme.accent)
                Text(title)
                    .font(.system(size: 31, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .tracking(-0.6)
                Text(subtitle)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 16)
            trailing()
                .padding(.top, 6)
        }
    }
}

extension PageHeader where Trailing == EmptyView {
    init(eyebrow: String, title: String, subtitle: String) {
        self.init(eyebrow: eyebrow, title: title, subtitle: subtitle, trailing: { EmptyView() })
    }
}

// MARK: - Native-style pill switch for the dark hero

struct HeroSwitch: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                isOn.toggle()
            }
        } label: {
            HStack(spacing: 9) {
                Text(isOn ? "引擎已开启" : "引擎已暂停")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule(style: .continuous)
                        .fill(isOn ? Theme.lime : Color.white.opacity(0.2))
                        .frame(width: 48, height: 28)
                    Circle()
                        .fill(isOn ? Theme.ink : Color.white.opacity(0.9))
                        .frame(width: 22, height: 22)
                        .padding(3)
                        .shadow(color: Color.black.opacity(0.18), radius: 3, y: 1)
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .background(Capsule(style: .continuous).fill(Color.white.opacity(0.09)))
            .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
