import SwiftUI

private struct PreviewRow: Identifiable {
    let id: Int
    let category: String
    let title: String
    let detail: String
    let tint: Color

    static let all: [PreviewRow] = [
        PreviewRow(id: 0, category: "指针", title: "为什么 Windows 指针更跟手", detail: "5 点速度曲线 · 每份 HID 报告计算一次", tint: Theme.accent),
        PreviewRow(id: 1, category: "滚轮", title: "Chrome 与 Edge 的滚动节奏", detail: "100 DIP / 格 · 200 ms ease-in-out", tint: Theme.violet),
        PreviewRow(id: 2, category: "系统", title: "高回报率鼠标为什么更稳", detail: "不按时间归一化，保留原始 count 粒度", tint: Theme.mint),
        PreviewRow(id: 3, category: "快捷键", title: "Ctrl + 滚轮缩放的正确姿势", detail: "与 Windows 一致的放大、缩小方向", tint: Theme.amber),
        PreviewRow(id: 4, category: "鼠标", title: "侧键后退与前进", detail: "Finder、Safari、Xcode 自动适配快捷键", tint: Theme.red),
        PreviewRow(id: 5, category: "显示", title: "缩放屏幕下的线性手感", detail: "输出以 macOS point 提交，随屏幕缩放", tint: Theme.accent),
        PreviewRow(id: 6, category: "触控板", title: "为什么触控板完全不受影响", detail: "只接管外接鼠标的离散刻度事件", tint: Theme.violet),
        PreviewRow(id: 7, category: "隐私", title: "设置只留在本机", detail: "没有账号、没有遥测、没有网络请求", tint: Theme.mint),
    ]
}

/// A deterministic, live rendering of two wheel notches through the same WheelAnimation model the
/// event tap uses. Two notches arrive 400 ms apart: the second merges into the running animation.
struct ScrollPreviewView: View {
    let smooth: Bool

    var body: some View {
        TimelineView(AnimationTimelineSchedule(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
            previewFrame(at: timeline.date)
        }
    }

    private func previewFrame(at date: Date) -> some View {
        let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.0)
        let t = smooth ? cycle : 2.0
        var animation = WheelAnimation()
        if t >= 0.35 { animation.notch(at: 0.35, distance: -100) }
        if t >= 0.75 { animation.notch(at: 0.75, distance: -100) }
        let position = smooth ? animation.position(at: t) : -200
        let velocity = smooth ? animation.velocity(at: t) : 0
        let moving = smooth && !animation.isFinished(at: t) && abs(velocity) > 1
        return document(position: position, moving: moving)
    }

    private func document(position: Double, moving: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle().fill(Color(hex: 0xFF6B62)).frame(width: 7, height: 7)
                    Circle().fill(Color(hex: 0xFFC24B)).frame(width: 7, height: 7)
                    Circle().fill(Color(hex: 0x2BCB65)).frame(width: 7, height: 7)
                }
                HStack(spacing: 5) {
                    Image(systemName: "lock.fill").font(.system(size: 7, weight: .bold))
                    Text("winfeel.local / 阅读预览")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                }
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.9)))
                .overlay(Capsule().stroke(Theme.border.opacity(0.8), lineWidth: 1))
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(moving ? Theme.accent : Theme.faint.opacity(0.45))
                        .frame(width: 6, height: 6)
                    Text(moving ? "滚动中" : "就绪")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(moving ? Theme.accent : Theme.muted)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(moving ? Theme.accent.opacity(0.1) : Color.white.opacity(0.7)))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)

            ZStack(alignment: .top) {
                Color(hex: 0xF5F8FF)
                VStack(spacing: 7) {
                    ForEach(PreviewRow.all) { row in
                        HStack(spacing: 9) {
                            Text(row.category)
                                .font(.system(size: 8.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(row.tint)
                                .frame(width: 38, height: 22)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(row.tint.opacity(0.11)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.title)
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text(row.detail)
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundStyle(Theme.muted)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 9)
                        .frame(height: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Color.white))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(Color(hex: 0xE3EAF8), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 12)
                .offset(y: CGFloat(position))
            }
            .frame(height: 174)
            .clipped()
            .overlay(alignment: .bottomTrailing) {
                HStack(spacing: 5) {
                    Image(systemName: "computermouse.fill")
                        .font(.system(size: 9, weight: .semibold))
                    Text("外接鼠标")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                }
                .foregroundStyle(Theme.inkSoft)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.94)))
                .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
                .shadow(color: Color.black.opacity(0.06), radius: 6, y: 2)
                .padding(9)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Color(hex: 0xEEF3FC)))
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(Color(hex: 0xDDE6F5), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}
