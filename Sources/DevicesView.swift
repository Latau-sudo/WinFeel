import SwiftUI

struct DevicesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            PageHeader(
                eyebrow: "DEVICES & ACCESS · 设备与权限",
                title: "只接管该接管的，其他原样不动。",
                subtitle: "指针曲线在 HID 层完成；辅助功能仅用于滚轮与侧键。") {
                HStack(spacing: 8) {
                    Pill(
                        text: model.hasAccessibility ? "辅助功能已授权" : "辅助功能待授权",
                        icon: model.hasAccessibility ? "checkmark.shield.fill" : "hand.raised.fill",
                        tint: model.hasAccessibility ? Theme.mint : Theme.amber,
                        background: model.hasAccessibility ? Theme.mintSoft : Theme.amberSoft)
                }
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 16) {
                    permissionCard
                    miceCard
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 16) {
                    engineStatusCard
                    conflictCard
                    launchCard
                    privacyCard
                }
                .frame(width: 298)
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 28)
        .padding(.bottom, 28)
    }

    // MARK: Permission

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.accent.opacity(0.1))
                        .frame(width: 42, height: 42)
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("辅助功能权限")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("滚轮、缩放与侧键")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Pill(
                    text: model.hasAccessibility ? "已授权" : "待授权",
                    icon: model.hasAccessibility ? "checkmark.circle.fill" : "clock.fill",
                    tint: model.hasAccessibility ? Theme.mint : Theme.amber,
                    background: model.hasAccessibility ? Theme.mintSoft : Theme.amberSoft)
            }

            Text("滚轮、Ctrl+缩放与侧键使用；指针曲线不需要。")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)

            if !model.hasAccessibility {
                HStack(spacing: 9) {
                    Button {
                        model.requestAccessibility()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "key.fill").font(.system(size: 10, weight: .bold))
                            Text("请求权限")
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())

                    Button("打开系统设置") { model.openAccessibilitySettings() }
                        .buttonStyle(SecondaryButtonStyle())

                    Spacer()
                }
                Text("在「系统设置 → 系统与 App 保护覆盖」中打开 WinFeel。")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.muted)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Theme.mint)
                    Text("权限已生效。")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Button("打开系统设置") { model.openAccessibilitySettings() }
                        .buttonStyle(PlainTextButtonStyle())
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.mintSoft))
            }
        }
        .wfCard(padding: 20, radius: 24)
    }

    // MARK: Mice

    private var miceCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("已接管的外接鼠标")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text("按 Vendor / Product ID 识别")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
                Pill(
                    text: "\(model.mice.count) 只在线",
                    tint: model.mice.isEmpty ? Theme.muted : Theme.mint,
                    background: model.mice.isEmpty ? Theme.ink.opacity(0.05) : Theme.mintSoft)
            }

            if model.mice.isEmpty {
                HStack(spacing: 15) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(LinearGradient(colors: [Color(hex: 0xEEF4FF), Color(hex: 0xE2ECFF)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 88, height: 88)
                        Image(systemName: "computermouse.fill")
                            .font(.system(size: 38, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .rotationEffect(.degrees(-13))
                        Circle().fill(Theme.lime).frame(width: 16, height: 16)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3))
                            .offset(x: 32, y: -32)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(model.settings.enabled && model.settings.pointer.enabled ? "等待外接鼠标接入" : "指针曲线当前处于暂停状态")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.ink)
                        Text(model.settings.enabled && model.settings.pointer.enabled
                             ? "连接 USB 或蓝牙鼠标后自动写入曲线。"
                             : "开启指针接管后自动写入曲线。")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Theme.muted)
                        HStack(spacing: 6) {
                            smallTag("USB 鼠标")
                            smallTag("2.4G 接收器")
                            smallTag("蓝牙鼠标")
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0xF9F8F5)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.border.opacity(0.8), lineWidth: 1))
            } else {
                VStack(spacing: 8) {
                    ForEach(model.mice) { mouse in
                        HStack(spacing: 11) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.accent.opacity(0.09))
                                    .frame(width: 38, height: 38)
                                Image(systemName: "computermouse.fill")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Theme.accent)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mouse.name)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text(String(format: "VID 0x%04X · PID 0x%04X · %d DPI", mouse.vendorID, mouse.productID, Int(mouse.resolution.rounded())))
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 6)
                            Pill(text: "曲线生效", icon: "checkmark", tint: Theme.mint, background: Theme.mintSoft)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0xF9F8F5)))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.border.opacity(0.8), lineWidth: 1))
                    }
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                Text("拔掉即恢复，重新插上自动写入。")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
            }
        }
        .wfCard(padding: 20, radius: 24)
    }

    private func smallTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.inkSoft)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
    }

    // MARK: Engine status (dark card)

    private var engineStatus: (title: String, color: Color, icon: String) {
        if !model.settings.enabled { return ("已暂停", Theme.faint, "pause.fill") }
        let tapWanted = model.settings.scroll.enabled || model.settings.scroll.sideButtons
        if model.settings.pointer.enabled && (!tapWanted || model.scrollRunning) {
            return ("全部就绪", Theme.lime, "bolt.fill")
        }
        if model.settings.pointer.enabled { return ("等待授权", Theme.amber, "hand.raised.fill") }
        if model.scrollRunning { return ("滚轮在线", Theme.lime, "bolt.fill") }
        return ("待命", Theme.faint, "moon.fill")
    }

    private var engineStatusCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 38, height: 38)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.lime)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("引擎状态")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.62))
                    Text(engineStatus.title)
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                }
                Spacer()
                StatusDot(color: engineStatus.color, size: 9)
            }

            VStack(spacing: 9) {
                darkStatusRow(label: "指针曲线", value: model.settings.pointer.enabled ? (model.pointerRunning ? "已启用 · \(model.mice.count) 只鼠标" : "等待写入") : "已关闭", on: model.pointerRunning)
                darkStatusRow(label: "滚轮接管", value: scrollStatus, on: model.scrollRunning && model.settings.scroll.enabled)
                darkStatusRow(label: "侧键导航", value: sideButtonStatus, on: model.scrollRunning && model.settings.scroll.sideButtons)
                darkStatusRow(label: "事件监听", value: model.scrollRunning ? "在线" : "离线", on: model.scrollRunning)
                darkStatusRow(label: "登录启动", value: model.launchAtLogin ? "已开启" : "未开启", on: model.launchAtLogin)
            }
            .padding(.top, 2)

        }
        .padding(19)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x0B1736), Color(hex: 0x0D2A6F)],
                        startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1))
        .shadow(color: Color(hex: 0x0B2A6B, opacity: 0.24), radius: 20, x: 0, y: 10)
    }

    private var scrollStatus: String {
        guard model.settings.scroll.enabled else { return "已关闭" }
        if model.scrollRunning { return "运行中" }
        return model.hasAccessibility ? "等待重试" : "等待授权"
    }

    private var sideButtonStatus: String {
        guard model.settings.scroll.sideButtons else { return "已关闭" }
        if model.scrollRunning { return "运行中" }
        return model.hasAccessibility ? "等待重试" : "等待授权"
    }

    private func darkStatusRow(label: String, value: String, on: Bool) -> some View {
        HStack(spacing: 8) {
            StatusDot(color: on ? Theme.lime : Color.white.opacity(0.28), size: 6)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.62))
            Spacer()
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(on ? Color.white : Color.white.opacity(0.45))
                .lineLimit(1)
        }
    }

    // MARK: Conflict card

    private var conflictCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: model.conflicts.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(model.conflicts.isEmpty ? Theme.mint : Theme.amber)
                Text(model.conflicts.isEmpty ? "没有发现同类工具冲突" : "检测到同类工具正在运行")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }
            if model.conflicts.isEmpty {
                Text("LinearMouse、Mac Mouse Fix、Mos 均未运行。")
                    .font(.system(size: 10.8, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(model.conflicts.joined(separator: "、"))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.amber)
                Text("多个工具会互相覆盖，请退出其中一个。")
                    .font(.system(size: 10.8, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .wfCard(padding: 17, radius: 21)
    }

    // MARK: Launch card

    private var launchCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("启动与维护")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.ink)

            SettingToggleRow(
                title: "登录时自动启动",
                isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }))

            if let error = model.launchError {
                Text(error)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                model.applyNow()
                model.flash("已重新应用全部设置")
            } label: {
                Text("重新应用设置")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .wfCard(padding: 17, radius: 21)
    }

    // MARK: Privacy card

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.accent)
                Text("数据与隐私")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Pill(text: "本地", tint: Theme.mint, background: Theme.mintSoft)
            }
            privacyRow("设置仅保存在本机")
            privacyRow("无网络请求与遥测")
            privacyRow("退出时恢复原始 HID 参数")

            Button {
                model.resetAll()
            } label: {
                Text("恢复全部默认设置")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(SecondaryButtonStyle())
            .padding(.top, 2)

            Text("WinFeel 1.0.0 · macOS 14+ · Apple Silicon / Intel")
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.faint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 2)
        }
        .wfCard(padding: 17, radius: 21)
    }

    private func privacyRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "checkmark")
                .font(.system(size: 8.5, weight: .heavy))
                .foregroundStyle(Theme.mint)
                .padding(.top, 2)
            Text(text)
                .font(.system(size: 10.8, weight: .medium))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
