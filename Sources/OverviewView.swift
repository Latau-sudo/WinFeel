import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            PageHeader(
                eyebrow: "OVERVIEW · 总览",
                title: "把 Windows 的手感，带回 Mac。",
                subtitle: "外接鼠标专属，触控板保持原样。") {
                HStack(spacing: 8) {
                    Pill(text: "本地离线", icon: "lock.fill", tint: Theme.inkSoft, background: Color.white.opacity(0.85))
                    Pill(text: "v1.0.0", tint: Theme.accent, background: Theme.accent.opacity(0.09))
                }
            }

            heroCard

            if !model.conflicts.isEmpty {
                conflictBanner
            }

            HStack(spacing: 14) {
                pointerMetric
                scrollMetric
                permissionMetric
            }

            HStack(alignment: .top, spacing: 16) {
                curveCard
                mouseCard
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 28)
        .padding(.bottom, 28)
    }

    // MARK: Hero

    private var heroCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x0A1534), Color(hex: 0x0D2A6F), Color(hex: 0x155EEB)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))

            Circle()
                .fill(Color(hex: 0x4E9BFF).opacity(0.32))
                .frame(width: 310, height: 310)
                .blur(radius: 58)
                .offset(x: 310, y: -105)
            Circle()
                .fill(Theme.lime.opacity(0.13))
                .frame(width: 190, height: 190)
                .blur(radius: 46)
                .offset(x: 330, y: 100)

            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Pill(text: "WINFEEL ENGINE", icon: "bolt.fill", tint: Theme.lime, background: Color.white.opacity(0.1))

                    Text("熟悉的跟手，回到 Mac。")
                        .font(.system(size: 29, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .tracking(-0.6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)

                    Text("Windows 11 五点指针曲线 · Edge / Chrome 滚轮节奏")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.7))
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 7) {
                        heroChip(icon: "speedometer", text: "\(model.pointerCurveLabel) · \(model.settings.pointer.speed)")
                        heroChip(icon: "scroll.fill", text: "\(model.settings.scroll.linesPerNotch) 行 / 格")
                        heroChip(icon: "waveform.path", text: model.settings.scroll.smooth ? "平滑滚动" : "瞬时滚动")
                    }
                    .padding(.top, 1)

                    Button {
                        model.section = .pointer
                    } label: {
                        HStack(spacing: 5) {
                            Text("微调指针手感")
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.lime)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.white.opacity(0.09)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 6) {
                    HeroSwitch(isOn: $model.settings.enabled)
                    Spacer(minLength: 0)
                    HeroCurveArt(settings: model.settings.pointer)
                        .frame(width: 270, height: 138)
                }
                .frame(width: 270)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 23)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1))
        .shadow(color: Color(hex: 0x0B2A6B, opacity: 0.28), radius: 26, x: 0, y: 14)
    }

    private func heroChip(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9.5, weight: .bold))
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
        .foregroundStyle(Color.white.opacity(0.9))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.085)))
        .overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1))
    }

    private var conflictBanner: some View {
        HStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.amber)
            Text("\(model.conflicts.joined(separator: "、")) 正在运行，请只保留一个鼠标工具。")
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("查看") { model.section = .devices }
                .buttonStyle(PlainTextButtonStyle())
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.amberSoft))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.amber.opacity(0.25), lineWidth: 1))
    }

    // MARK: Quick metric cards

    private var pointerMetric: some View {
        QuickMetricCard(
            icon: "cursorarrow.motionlines",
            tint: Theme.accent,
            label: "指针速度",
            value: "\(model.settings.pointer.speed)",
            unit: " / 20",
            footnote: "低速 ×\(fmt(WindowsPointerModel.lowGain(model.settings.pointer))) · 高速 ×\(fmt(WindowsPointerModel.highGain(model.settings.pointer)))",
            action: { model.section = .pointer })
    }

    private var scrollMetric: some View {
        let s = model.settings.scroll
        return QuickMetricCard(
            icon: "computermouse.fill",
            tint: Theme.violet,
            label: "滚轮节奏",
            value: "\(s.linesPerNotch)",
            unit: " 行 / 格",
            footnote: "≈ \(Int(ChromiumScroll.distance(lines: s.linesPerNotch).rounded())) pt · \(s.smooth ? "200 ms 缓动" : "即时跳转")",
            action: { model.section = .wheel })
    }

    private var permissionMetric: some View {
        let needed = model.settings.enabled && (model.settings.scroll.enabled || model.settings.scroll.sideButtons)
        let state: (String, String, Color)
        if !needed {
            state = ("未启用", "打开滚轮或侧键后才会请求", Theme.faint)
        } else if model.hasAccessibility {
            state = ("已就绪", "滚轮、缩放与侧键可接管", Theme.mint)
        } else {
            state = ("待授权", "点此完成辅助功能授权", Theme.amber)
        }
        return QuickMetricCard(
            icon: model.hasAccessibility ? "checkmark.shield.fill" : "hand.raised.fill",
            tint: state.2,
            label: "辅助功能",
            value: state.0,
            unit: "",
            footnote: state.1,
            valueSize: 24,
            action: { model.section = .devices })
    }

    // MARK: Bottom cards

    private var curveCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("指针响应曲线")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("输出 pt ÷ 输入 count")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Pill(
                    text: model.pointerCurveLabel,
                    icon: "chart.xyaxis.line",
                    tint: Theme.accent,
                    background: Theme.accent.opacity(0.09))
            }
            CurveGraphView(settings: model.settings.pointer, showsProbe: false, probeCounts: .constant(16))
                .frame(height: 204)
            HStack(spacing: 14) {
                legend(color: Theme.accent, text: "WinFeel 曲线", dashed: false)
                legend(color: Theme.faint, text: "1:1 原始输入", dashed: true)
                Spacer()
                Text("\(Int(WindowsPointerModel.highGain(model.settings.pointer) * 140)) pt @ 140")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.muted)
            }
        }
        .wfCard(padding: 20, radius: 24)
        .frame(maxWidth: .infinity)
    }

    private var mouseCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("外接鼠标")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Pill(
                    text: "\(model.mice.count) 只在线",
                    tint: model.mice.isEmpty ? Theme.muted : Theme.mint,
                    background: model.mice.isEmpty ? Theme.ink.opacity(0.05) : Theme.mintSoft)
            }

            if model.mice.isEmpty {
                VStack(spacing: 11) {
                    ZStack {
                        Circle().fill(Theme.accent.opacity(0.08)).frame(width: 86, height: 86)
                        Circle().stroke(Theme.accent.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [4, 5])).frame(width: 104, height: 104)
                        Image(systemName: "computermouse.fill")
                            .font(.system(size: 34, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .rotationEffect(.degrees(-12))
                        Circle()
                            .fill(Theme.lime)
                            .frame(width: 15, height: 15)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3))
                            .offset(x: 27, y: -27)
                    }
                    .padding(.top, 15)
                    Text("等待外接鼠标")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("插上 USB 或蓝牙鼠标即可自动生效。")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .lineSpacing(2.5)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 6)
            } else {
                VStack(spacing: 9) {
                    ForEach(model.mice.prefix(4)) { mouse in
                        HStack(spacing: 10) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.accent.opacity(0.09))
                                    .frame(width: 34, height: 34)
                                Image(systemName: "computermouse.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mouse.name)
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text("\(Int(mouse.resolution.rounded())) DPI · Windows 曲线生效中")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            StatusDot(color: Theme.mint, size: 7)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color(hex: 0xF8F7F3)))
                    }
                }
                .padding(.top, 14)
                Spacer(minLength: 8)
            }

            Button {
                model.section = .devices
            } label: {
                HStack {
                    Text("设备与权限")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .wfCard(padding: 19, radius: 24)
        .frame(width: 268)
    }

    private func legend(color: Color, text: String, dashed: Bool) -> some View {
        HStack(spacing: 6) {
            if dashed {
                Rectangle()
                    .fill(color)
                    .frame(width: 16, height: 1.5)
                    .opacity(0.8)
            } else {
                Capsule().fill(color).frame(width: 17, height: 3)
            }
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.muted)
        }
    }

    private func fmt(_ value: Double) -> String {
        String(format: "%.2f", value)
    }
}

// MARK: - Quick metric card

private struct QuickMetricCard: View {
    let icon: String
    let tint: Color
    let label: String
    let value: String
    let unit: String
    let footnote: String
    var valueSize: CGFloat = 29
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(tint.opacity(0.11))
                            .frame(width: 30, height: 30)
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(tint)
                    }
                    Text(label)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.faint.opacity(0.7))
                }
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: valueSize, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text(unit)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.faint)
                }
                .padding(.top, 10)
                Text(footnote)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 2)
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(Color.white))
            .overlay(
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .stroke(Theme.border.opacity(0.9), lineWidth: 1))
            .shadow(color: Color(hex: 0x101828, opacity: 0.04), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }
}
