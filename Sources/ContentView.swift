import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            HStack(spacing: 0) {
                SidebarView()
                mainArea
            }
            .ignoresSafeArea()

            if let notice = model.notice {
                ToastView(text: notice)
                    .padding(.trailing, 28)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .frame(minWidth: 1080, minHeight: 720)
        .background(Theme.canvas)
        .preferredColorScheme(.light)
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: model.notice)
    }

    private var mainArea: some View {
        ZStack {
            Theme.canvas

            Circle()
                .fill(Theme.accent.opacity(0.055))
                .frame(width: 390, height: 390)
                .blur(radius: 80)
                .offset(x: 310, y: -320)

            Circle()
                .fill(Theme.lime.opacity(0.11))
                .frame(width: 280, height: 280)
                .blur(radius: 70)
                .offset(x: -280, y: 340)

            ScrollView {
                Group {
                    switch model.section {
                    case .overview: OverviewView()
                    case .pointer: PointerView()
                    case .wheel: WheelView()
                    case .devices: DevicesView()
                    }
                }
                .frame(maxWidth: 1180, alignment: .topLeading)
                .frame(maxWidth: .infinity, alignment: .top)
            }
            .id(model.section)
            .scrollIndicators(.hidden)
        }
        .clipped()
    }
}

// MARK: - Sidebar

private struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(
                colors: [Color(hex: 0x091225), Color(hex: 0x0C1934), Color(hex: 0x0A142C)],
                startPoint: .topLeading, endPoint: .bottomTrailing)

            Circle()
                .fill(Theme.accent.opacity(0.32))
                .frame(width: 220, height: 220)
                .blur(radius: 68)
                .offset(x: 70, y: -75)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    BrandMark(size: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("WinFeel")
                            .font(.system(size: 21, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .tracking(-0.3)
                        Text("Windows 手感引擎")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .tracking(0.7)
                            .foregroundStyle(Color.white.opacity(0.45))
                    }
                }
                .padding(.top, 53)
                .padding(.horizontal, 21)

                Text("CONTROL")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(Color.white.opacity(0.3))
                    .padding(.leading, 24)
                    .padding(.top, 31)
                    .padding(.bottom, 9)

                VStack(spacing: 6) {
                    ForEach(AppModel.Section.allCases) { section in
                        navButton(section)
                    }
                }
                .padding(.horizontal, 13)

                Spacer(minLength: 14)

                statusCard
                    .padding(.horizontal, 13)

                Text("v1.0.0  ·  本地离线运行")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.27))
                    .padding(.leading, 22)
                    .padding(.top, 14)
                    .padding(.bottom, 17)
            }
        }
        .frame(width: 226)
        .frame(maxHeight: .infinity)
    }

    private func navButton(_ section: AppModel.Section) -> some View {
        let selected = model.section == section
        return Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                model.section = section
            }
        } label: {
            HStack(spacing: 11) {
                Image(systemName: section.icon)
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 20)
                    .foregroundStyle(selected ? Color.white : Color.white.opacity(0.55))
                Text(section.title)
                    .font(.system(size: 13.5, weight: selected ? .bold : .semibold, design: .rounded))
                    .foregroundStyle(selected ? Color.white : Color.white.opacity(0.66))
                Spacer(minLength: 0)
                if section == .devices && !model.hasAccessibility {
                    Circle()
                        .fill(Theme.amber)
                        .frame(width: 6, height: 6)
                        .shadow(color: Theme.amber.opacity(0.6), radius: 3)
                } else if selected {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8.5, weight: .heavy))
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
            .padding(.horizontal, 13)
            .frame(height: 43)
            .background(
                ZStack {
                    if selected {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x2D7DFF), Color(hex: 0x1559EC)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    } else {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.white.opacity(0.001))
                    }
                }
            )
            .shadow(color: selected ? Color(hex: 0x1769FF, opacity: 0.42) : .clear, radius: 13, x: 0, y: 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill((model.settings.enabled ? Theme.lime : Color.white.opacity(0.3)).opacity(0.18))
                        .frame(width: 22, height: 22)
                    StatusDot(color: model.settings.enabled ? Theme.lime : Color.white.opacity(0.4), size: 7)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.settings.enabled ? "手感引擎已开启" : "手感引擎已暂停")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text(statusDetail)
                        .font(.system(size: 9.8, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.45))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 6) {
                miniStatus(icon: "cursorarrow.motionlines", text: "指针", on: model.pointerRunning)
                miniStatus(icon: "scroll.fill", text: "滚轮", on: model.scrollRunning && model.settings.scroll.enabled)
                miniStatus(icon: "hand.tap.fill", text: "侧键", on: model.scrollRunning && model.settings.scroll.sideButtons)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Color.white.opacity(0.065)))
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(Color.white.opacity(0.085), lineWidth: 1))
    }

    private var statusDetail: String {
        if !model.settings.enabled { return "已恢复 macOS 原生手感" }
        if model.pointerRunning && model.mice.isEmpty && !model.scrollRunning {
            return "等待外接鼠标接入"
        }
        if model.pointerRunning && model.scrollRunning {
            return model.mice.isEmpty ? "指针已启用 · 滚轮在线" : "\(model.mice.count) 只鼠标 · 全部在线"
        }
        if model.pointerRunning { return model.mice.isEmpty ? "指针已启用 · 等待鼠标" : "\(model.mice.count) 只鼠标 · 指针在线" }
        if model.scrollRunning { return "滚轮与侧键在线" }
        return "等待开启功能"
    }

    private func miniStatus(icon: String, text: String, on: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 8, weight: .bold))
            Text(text).font(.system(size: 9, weight: .bold, design: .rounded))
        }
        .foregroundStyle(on ? Theme.lime : Color.white.opacity(0.32))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(on ? 0.075 : 0.035)))
    }
}

// MARK: - Toast

private struct ToastView: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.lime)
            Text(text)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.ink.opacity(0.95)))
        .overlay(Capsule(style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.22), radius: 16, x: 0, y: 8)
    }
}
