import AppKit
import Combine
import CoreGraphics
import Foundation
import ServiceManagement

@MainActor
final class AppModel: ObservableObject {
    enum Section: String, CaseIterable, Identifiable {
        case overview, pointer, wheel, devices

        var id: String { rawValue }

        var title: String {
            switch self {
            case .overview: return "总览"
            case .pointer: return "指针手感"
            case .wheel: return "滚轮与侧键"
            case .devices: return "设备与权限"
            }
        }

        var icon: String {
            switch self {
            case .overview: return "square.grid.2x2.fill"
            case .pointer: return "cursorarrow.motionlines"
            case .wheel: return "computermouse.fill"
            case .devices: return "shield.lefthalf.filled"
            }
        }

        var eyebrow: String {
            switch self {
            case .overview: return "OVERVIEW"
            case .pointer: return "POINTER FEEL"
            case .wheel: return "WHEEL & BUTTONS"
            case .devices: return "DEVICES & ACCESS"
            }
        }
    }

    @Published var settings: AppSettings {
        didSet {
            guard !isLoading else { return }
            persist()
            scheduleApply()
        }
    }
    @Published var section: Section = .overview
    @Published var notice: String?
    @Published var probeCounts = 16.0

    @Published private(set) var mice: [ConnectedMouse] = []
    @Published private(set) var hasAccessibility = false
    @Published private(set) var pointerRunning = false
    @Published private(set) var scrollRunning = false
    @Published private(set) var conflicts: [String] = []
    @Published private(set) var launchAtLogin = false
    @Published var launchError: String?

    private let pointerService = PointerService()
    private let scrollService = ScrollService()
    private var isLoading = true
    private var pendingApply: DispatchWorkItem?
    private var timer: Timer?
    private var noticeToken = UUID()
    private var didShutdown = false
    private var observers: [NSObjectProtocol] = []

    private static let storageKey = "winfeel.settings.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = saved
        } else {
            settings = AppSettings()
        }
        isLoading = false

        pointerService.onMiceChange = { [weak self] mice in
            guard let self else { return }
            self.mice = mice
            self.pointerRunning = self.settings.enabled && self.settings.pointer.enabled
        }
        scrollService.onPermissionLost = { [weak self] in
            guard let self else { return }
            self.hasAccessibility = false
            self.scrollRunning = false
            self.flash("辅助功能权限已失效，滚轮接管已暂停")
        }

        let workspace = NSWorkspace.shared.notificationCenter
        observers.append(workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.applyNow() }
        })
        observers.append(workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.refreshConflicts()
                self?.refreshPermissions()
            }
        })
    }

    // MARK: Lifecycle

    func start() {
        refreshLaunchAtLogin()
        refreshConflicts()
        applyNow()
        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshPermissions() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func shutdown() {
        guard !didShutdown else { return }
        didShutdown = true
        pendingApply?.cancel()
        timer?.invalidate()
        timer = nil
        persist()
        scrollService.stop()
        pointerService.shutdown()
    }

    // MARK: Applying changes

    private func scheduleApply() {
        pendingApply?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.applyNow() }
        }
        pendingApply = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    func applyNow() {
        pendingApply?.cancel()
        let wantedPointer = settings.enabled && settings.pointer.enabled
        pointerRunning = wantedPointer
        pointerService.apply(settings)
        refreshConflicts()
        let trusted = canFilterInput()
        if trusted != hasAccessibility { hasAccessibility = trusted }
        reconcileScrollEngine()
    }

    private func reconcileScrollEngine() {
        let wanted = settings.enabled && (settings.scroll.enabled || settings.scroll.sideButtons)
        if wanted, hasAccessibility {
            let running = scrollService.apply(settings)
            scrollRunning = running
        } else {
            scrollService.stop()
            scrollRunning = false
        }
    }

    func refreshPermissions() {
        let trusted = canFilterInput()
        if trusted != hasAccessibility {
            hasAccessibility = trusted
            reconcileScrollEngine()
        }
    }

    // MARK: Permission actions

    func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            Task { @MainActor in self?.refreshPermissions() }
        }
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Conflicts and login item

    private func refreshConflicts() {
        let known = [
            "com.linearmouse.app": "LinearMouse",
            "com.nuebling.mac-mouse-fix": "Mac Mouse Fix",
            "com.nuebling.mac-mouse-fix.helper": "Mac Mouse Fix Helper",
            "org.mos.mos": "Mos",
            "com.robstech.ScrollReverser": "Scroll Reverser",
        ]
        let running = NSWorkspace.shared.runningApplications.compactMap { app -> String? in
            guard let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier else { return nil }
            return known[id]
        }
        let unique = Array(Set(running)).sorted()
        if unique != conflicts { conflicts = unique }
    }

    func refreshLaunchAtLogin() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchError = nil
            flash(enabled ? "已开启登录时自动启动" : "已关闭登录时自动启动")
        } catch {
            launchError = "系统未接受登录项设置：\(error.localizedDescription)"
        }
        refreshLaunchAtLogin()
    }

    // MARK: User actions

    func resetPointer() {
        settings.pointer = PointerSettings()
        flash("指针设置已恢复为 Windows 11 默认")
    }

    func resetScroll() {
        settings.scroll = ScrollSettings()
        flash("滚轮与侧键设置已恢复默认")
    }

    func resetAll() {
        let enabled = settings.enabled
        settings = AppSettings()
        settings.enabled = enabled
        flash("全部设置已恢复默认")
    }

    func flash(_ message: String) {
        notice = message
        let token = UUID()
        noticeToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let self, self.noticeToken == token else { return }
            self.notice = nil
        }
    }

    // MARK: Derived state

    var pointerCurveLabel: String {
        settings.pointer.precision ? settings.pointer.curve.title : "线性 1:1"
    }

    var pointerSummary: String {
        let p = settings.pointer
        if p.precision {
            return "\(p.curve.shortTitle) · 增强精度 · 速度 \(p.speed)"
        }
        return "线性 · 增强精度关闭 · 速度 \(p.speed)"
    }

    var scrollSummary: String {
        let s = settings.scroll
        return "\(s.linesPerNotch) 行 / 格 · \(s.smooth ? "平滑" : "瞬时") · \(Int((ChromiumScroll.distance(lines: s.linesPerNotch)).rounded())) pt"
    }

    // MARK: Persistence

    private func persist() {
        guard !isLoading, let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }
}
