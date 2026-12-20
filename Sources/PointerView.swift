import SwiftUI

struct PointerView: View {
    @EnvironmentObject private var model: AppModel
    private var settings: PointerSettings { model.settings.pointer }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            PageHeader(
                eyebrow: "POINTER FEEL · 指针手感",
                title: "每份报告，都按 Windows 的曲线走。",
                subtitle: "HID 层逐报告计算，曲线与倍率对齐 Windows。") {
                Pill(
                    text: model.pointerCurveLabel,
                    icon: "waveform.path.ecg",
                    tint: Theme.accent,
                    background: Theme.accent.opacity(0.09))
            }

            HStack(alignment: .top, spacing: 16) {
                curveCard
                controlsCard
                    .frame(width: 332)
            }

            scalingCard
        }
        .padding(.horizontal, 30)
        .padding(.top, 28)
        .padding(.bottom, 28)
    }

    // MARK: Chart card

    private var curveCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("增益曲线")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("每报告 counts → 输出 pt ÷ 输入 count")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                HStack(spacing: 6) {
                    Circle().fill(Theme.lime).frame(width: 7, height: 7)
                    Text("拖动探针")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.limeSoft))
            }

            CurveGraphView(settings: settings, showsProbe: true, probeCounts: Binding(
                get: { model.probeCounts },
                set: { model.probeCounts = $0 }))
                .frame(height: 265)
                .padding(.top, 8)

            HStack(spacing: 14) {
                HStack(spacing: 6) {
                    Capsule().fill(Theme.accent).frame(width: 18, height: 3)
                    Text("WinFeel 输出增益")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.muted)
                }
                HStack(spacing: 6) {
                    Rectangle().fill(Theme.faint).frame(width: 16, height: 1.5)
                    Text("1:1 原始输入")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(.top, 2)

            Divider().overlay(Theme.border).padding(.vertical, 15)

            HStack(spacing: 9) {
                statTile(label: "低速增益", value: "×" + fixed2(WindowsPointerModel.lowGain(settings)), tint: Theme.accent)
                statTile(label: "140 counts", value: "×" + fixed2(WindowsPointerModel.highGain(settings)), tint: Theme.violet)
                statTile(label: "速度倍率", value: "×" + fixed2(settings.precision ? WindowsPointerModel.eppOnFactor(settings.speed) : WindowsPointerModel.eppOffFactor(settings.speed)), tint: Theme.mint)
            }
        }
        .wfCard(padding: 20, radius: 24)
        .frame(maxWidth: .infinity)
    }

    private func statTile(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.065)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(tint.opacity(0.12), lineWidth: 1))
    }

    // MARK: Controls

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Windows 指针参数")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button("恢复默认") { model.resetPointer() }
                    .buttonStyle(PlainTextButtonStyle())
            }

            SettingToggleRow(
                title: "增强指针精度",
                subtitle: "Windows「提高指针精确度」",
                isOn: $model.settings.pointer.precision)
                .padding(.top, 16)

            Divider().overlay(Theme.border).padding(.vertical, 14)

            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .firstTextBaseline) {
                    Text("指针速度")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(settings.speed)")
                        .font(.system(size: 25, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText())
                    Text("/ 20")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.faint)
                    Pill(
                        text: "×" + fixed2(settings.precision ? WindowsPointerModel.eppOnFactor(settings.speed) : WindowsPointerModel.eppOffFactor(settings.speed)),
                        tint: Theme.accent,
                        background: Theme.accent.opacity(0.09))
                }
                Slider(value: speedBinding, in: 1...20, step: 1)
                    .tint(Theme.accent)
                    .controlSize(.regular)
                HStack {
                    Text("1 · 慢")
                    Spacer()
                    Text("10 · 默认")
                    Spacer()
                    Text("20 · 快")
                }
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.faint)
            }

            Divider().overlay(Theme.border).padding(.vertical, 14)

            VStack(alignment: .leading, spacing: 8) {
                Text("曲线基准")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                HStack(spacing: 8) {
                    ForEach(PointerCurveKind.allCases) { kind in
                        curveChoice(kind)
                    }
                }
                .opacity(settings.precision ? 1 : 0.48)
                .allowsHitTesting(settings.precision)

                if !settings.precision {
                    Text("增强精度已关闭：当前为线性倍率。")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 2)
                }
            }
        }
        .wfCard(padding: 19, radius: 24)
    }

    private func curveChoice(_ kind: PointerCurveKind) -> some View {
        let selected = settings.curve == kind
        return Button {
            model.settings.pointer.curve = kind
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(kind.shortTitle)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    Spacer(minLength: 0)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(kind == .windows11 ? "Win 8–11 默认" : "XP–7 经典")
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .opacity(0.62)
            }
            .foregroundStyle(selected ? Theme.accent : Theme.muted)
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? Theme.accent.opacity(0.085) : Color(hex: 0xF8F7F3)))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? Theme.accent.opacity(0.55) : Theme.border, lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: Scaling

    private var scalingCard: some View {
        HStack(spacing: 18) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.violetSoft).frame(width: 30, height: 30)
                    Image(systemName: "rectangle.on.rectangle.angled")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.violet)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("显示缩放校准")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text(settings.precision ? "100% / 100% = Windows 标准" : "增强精度关闭时无需校准")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
            }
            Spacer(minLength: 12)
            scaleMenu(title: "Windows 缩放", value: $model.settings.pointer.systemScale)
                .frame(width: 172)
            Image(systemName: "arrow.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.faint)
            scaleMenu(title: "Mac 屏幕缩放", value: $model.settings.pointer.screenScale)
                .frame(width: 172)
        }
        .opacity(settings.precision ? 1 : 0.55)
        .allowsHitTesting(settings.precision)
        .wfCard(padding: 19, radius: 24)
        .frame(maxWidth: .infinity)
    }

    private func scaleMenu(title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            Menu {
                ForEach([100, 110, 125, 150, 175, 200, 225, 250, 300], id: \.self) { percent in
                    Button("\(percent)%") { value.wrappedValue = percent }
                }
            } label: {
                HStack {
                    Text("\(value.wrappedValue)%")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.faint)
                }
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: 0xF8F7F3)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Helpers

    private var speedBinding: Binding<Double> {
        Binding(
            get: { Double(model.settings.pointer.speed) },
            set: { model.settings.pointer.speed = min(max(Int($0.rounded()), 1), 20) })
    }

    private func fixed2(_ value: Double) -> String {
        String(format: "%.2f", value)
    }
}
