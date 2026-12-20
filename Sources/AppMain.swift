import AppKit
import Combine
import SwiftUI

@main
enum WinFeelLauncher {
    static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            print(PointerService.diagnose())
            exit(0)
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    private let model = AppModel()
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusMenu: NSMenu?
    private var cancellables: Set<AnyCancellable> = []

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .aqua)
        setupMainMenu()
        setupWindow()
        setupStatusItem()

        model.$settings
            .map(\.enabled)
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                self?.statusItem?.button?.image = NSImage(
                    systemSymbolName: enabled ? "computermouse.fill" : "computermouse",
                    accessibilityDescription: enabled ? "WinFeel 运行中" : "WinFeel 已暂停")
                self?.statusItem?.button?.image?.isTemplate = true
            }
            .store(in: &cancellables)

        model.start()
        showMainWindow()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.shutdown()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow() }
        return true
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    // MARK: Main window

    private func setupWindow() {
        let root = ContentView().environmentObject(model)
        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false)
        window.title = "WinFeel"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .wfCanvas
        window.isMovableByWindowBackground = true
        window.contentViewController = hosting
        window.minSize = NSSize(width: 1080, height: 720)
        window.setContentSize(NSSize(width: 1180, height: 800))
        window.center()
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.collectionBehavior = [.fullScreenPrimary]
        if #available(macOS 11.0, *) {
            window.titlebarSeparatorStyle = .none
        }
        window.delegate = self
        self.window = window
    }

    @objc private func showMainWindowAction() {
        showMainWindow()
    }

    private func showMainWindow() {
        if window == nil { setupWindow() }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: Main menu

    private func setupMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "WinFeel")
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 WinFeel", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let openItem = NSMenuItem(title: "打开 WinFeel", action: #selector(showMainWindowAction), keyEquivalent: "o")
        openItem.target = self
        appMenu.addItem(openItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 WinFeel", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        let quitItem = NSMenuItem(title: "退出 WinFeel", action: #selector(quitAction), keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)

        let editItem = NSMenuItem()
        main.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let windowItem = NSMenuItem()
        main.addItem(windowItem)
        let windowMenu = NSMenu(title: "窗口")
        windowItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowMenu.addItem(.separator())
        windowMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = main
    }

    // MARK: Status menu

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let image = NSImage(systemSymbolName: "computermouse.fill", accessibilityDescription: "WinFeel")
            image?.isTemplate = true
            button.image = image
            button.toolTip = "WinFeel — Windows 鼠标手感"
        }
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        statusItem = item
        statusMenu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let muted = NSColor.secondaryLabelColor
        let small = NSFont.systemFont(ofSize: 11.5, weight: .medium)

        let header = NSMenuItem(title: "WinFeel", action: nil, keyEquivalent: "")
        header.attributedTitle = NSAttributedString(
            string: "WinFeel",
            attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .bold), .foregroundColor: NSColor.labelColor])
        header.isEnabled = false
        menu.addItem(header)

        let state = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        let stateText = model.settings.enabled ? "● 手感引擎运行中" : "○ 手感引擎已暂停"
        state.attributedTitle = NSAttributedString(
            string: stateText,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: model.settings.enabled ? NSColor.systemGreen : NSColor.secondaryLabelColor,
            ])
        state.isEnabled = false
        menu.addItem(state)

        for line in statusLines() {
            let info = NSMenuItem(title: line, action: nil, keyEquivalent: "")
            info.attributedTitle = NSAttributedString(
                string: line, attributes: [.font: small, .foregroundColor: muted])
            info.isEnabled = false
            menu.addItem(info)
        }

        menu.addItem(.separator())

        let toggle = NSMenuItem(
            title: model.settings.enabled ? "暂停手感引擎" : "开启手感引擎",
            action: #selector(toggleEngineAction),
            keyEquivalent: "")
        toggle.target = self
        toggle.isEnabled = true
        menu.addItem(toggle)

        let open = NSMenuItem(title: "打开 WinFeel", action: #selector(showMainWindowAction), keyEquivalent: "o")
        open.target = self
        open.isEnabled = true
        menu.addItem(open)

        if !model.hasAccessibility {
            let permission = NSMenuItem(
                title: "授权辅助功能（滚轮与侧键）",
                action: #selector(openAccessibilityAction),
                keyEquivalent: "")
            permission.target = self
            permission.isEnabled = true
            menu.addItem(permission)
        }

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出 WinFeel", action: #selector(quitAction), keyEquivalent: "q")
        quit.target = self
        quit.isEnabled = true
        menu.addItem(quit)
    }

    private func statusLines() -> [String] {
        let mice = model.mice.isEmpty ? "等待接入" : "\(model.mice.count) 只在线"
        return [
            "指针：\(model.pointerSummary)",
            "滚轮：\(model.scrollSummary)",
            "外接鼠标：\(mice)",
            "辅助功能：\(model.hasAccessibility ? "已授权" : "待授权")",
        ]
    }

    @objc private func toggleEngineAction() {
        model.settings.enabled.toggle()
    }

    @objc private func openAccessibilityAction() {
        model.openAccessibilitySettings()
    }

    @objc private func quitAction() {
        model.shutdown()
        NSApp.terminate(nil)
    }
}
