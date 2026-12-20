import SwiftUI

struct WheelView: View {
    @EnvironmentObject private var model: AppModel

    private var scroll: ScrollSettings { model.settings.scroll }
    private var step: Double { ChromiumScroll.distance(lines: scroll.linesPerNotch) }
    private var tapNeeded: Bool {
        model.settings.enabled && (scroll.enabled || scroll.sideButtons)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            PageHeader(
                eyebrow: "WHEEL & BUTTONS · 滚轮与侧键",
                title: "滚轮要有节奏，也要干脆。",
                subtitle: "Edge / Chrome 在 Windows 上的滚轮节奏，触控板保持原样。") {
                Pill(
                    text: scroll.smooth ? "Chromium 缓动" : "经典瞬时",
                    icon: "waveform.path",
                    tint: Theme.violet,
                    background: Theme.violetSoft)
            }

            if tapNeeded && !model.hasAccessibility {
                permissionBanner
            }

            HStack(alignment: .top, spacing: 16) {
                previewColumn
                controlsCard
                    .frame(width: 356)
            }

        }
        .padding(.horizontal, 30)
        .padding(.top, 28)
        .padding(.bottom, 28)
    }

    // MARK: Permission banner

    private var permissionBanner: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle().fill(Theme.amber.opacity(0.15)).frame(width: 32, height: 32)
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.amber)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("等待辅助功能权限")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            Spacer(minLength: 8)
            Button("去授权") { model.section = .devices }
                .buttonStyle(PrimaryButtonStyle(tint: Theme.ink))
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.amberSoft))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Theme.amber.opacity(0.25), lineWidth: 1))
    }

    // MARK: Preview column

    private var previewColumn: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("滚动节奏预览")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                        Text(scroll.smooth ? "两格连滚 · 400 ms 间隔" : "瞬时跳转")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Image(systemName: "scroll.fill").font(.system(size: 9.5, weight: .bold))
                        Text("2 格 = \(Int((step * 2).rounded())) pt")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(Theme.violet)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Theme.violetSoft))
                }

                ScrollPreviewView(smooth: scroll.smooth)
                    .frame(height: 222)
            }
            .wfCard(padding: 19, radius: 24)

            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 13) {
                    EaseCurveView(ease: ChromiumScroll.ease(), lineColor: Theme.violet)
                        .frame(width: 134, height: 78)
                        .padding(5)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.violet.opacity(0.055)))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Chromium ease-in-out")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                        Text("cubic-bezier(0.42, 0, 0.58, 1)")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.violet)
                        Text("200 ms → 100 ms（≥480 pt）")
                            .font(.system(size: 10.8, weight: .medium))
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            .wfCard(padding: 17, radius: 22)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Controls

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Windows 滚轮参数")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button("恢复默认") { model.resetScroll() }
                    .buttonStyle(PlainTextButtonStyle())
            }

            VStack(spacing: 13) {
                SettingToggleRow(
                    title: "接管离散滚轮",
                    subtitle: "仅外接鼠标，触控板放行",
                    isOn: $model.settings.scroll.enabled)

                SettingToggleRow(
                    title: "Windows 平滑滚动",
                    isOn: $model.settings.scroll.smooth,
                    disabled: !scroll.enabled)

                linesStepper
                    .opacity(scroll.enabled ? 1 : 0.6)

                SettingToggleRow(
                    title: "自然滚动方向",
                    subtitle: "关闭 = Windows 方向",
                    isOn: $model.settings.scroll.naturalDirection,
                    disabled: !scroll.enabled)
            }
            .padding(.top, 15)

            Divider().overlay(Theme.border).padding(.vertical, 13)

            VStack(spacing: 12) {
                SettingToggleRow(
                    title: "Shift + 滚轮横向滚动",
                    isOn: $model.settings.scroll.horizontalWithShift,
                    disabled: !scroll.enabled)

                SettingToggleRow(
                    title: "Ctrl + 滚轮缩放",
                    isOn: $model.settings.scroll.controlZoom,
                    disabled: !scroll.enabled)

                SettingToggleRow(
                    title: "侧键后退 / 前进",
                    isOn: $model.settings.scroll.sideButtons)
            }
        }
        .wfCard(padding: 19, radius: 24)
    }

    private var linesStepper: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("每格滚动行数")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(scroll.enabled ? Theme.ink : Theme.faint)
                    Text("3 行 = 100 pt · Chrome / Edge 默认")
                        .font(.system(size: 11.2, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 8)
                HStack(spacing: 0) {
                    stepperButton(icon: "minus", disabled: !scroll.enabled || scroll.linesPerNotch <= 1) {
                        model.settings.scroll.linesPerNotch = max(1, scroll.linesPerNotch - 1)
                    }
                    Text("\(scroll.linesPerNotch)")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(scroll.enabled ? Theme.ink : Theme.faint)
                        .frame(width: 38)
                        .contentTransition(.numericText())
                    stepperButton(icon: "plus", disabled: !scroll.enabled || scroll.linesPerNotch >= 10) {
                        model.settings.scroll.linesPerNotch = min(10, scroll.linesPerNotch + 1)
                    }
                }
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color(hex: 0xF7F6F2)))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.border, lineWidth: 1))
            }
        }
    }

    private func stepperButton(icon: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .heavy))
                .foregroundStyle(disabled ? Theme.faint.opacity(0.5) : Theme.ink)
                .frame(width: 26, height: 28)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.border.opacity(disabled ? 0.5 : 1), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

}
