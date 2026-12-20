import AppKit
import SwiftUI

/// Development-only screenshot harness: renders the real SwiftUI views to PNG without needing
/// Screen Recording permission. It starts and cleanly stops the engine so the pointer backup is
/// restored before exit. Usage: SnapshotTests <output-directory>
@main
enum SnapshotMain {
    @MainActor
    static func main() {
        let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/snapshots"
        try? FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.appearance = NSAppearance(named: .aqua)

        let model = AppModel()
        let root = ContentView().environmentObject(model)
        let hosting = NSHostingController(rootView: root)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .wfCanvas
        window.isMovableByWindowBackground = true
        window.contentViewController = hosting
        window.setContentSize(NSSize(width: 1180, height: 800))
        window.center()
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.collectionBehavior = [.fullScreenPrimary]
        window.makeKeyAndOrderFront(nil)

        model.start()
        pump(1.2)
        window.displayIfNeeded()

        let sections: [(AppModel.Section, String)] = [
            (.overview, "01-overview"),
            (.pointer, "02-pointer"),
            (.wheel, "03-wheel"),
            (.devices, "04-devices"),
        ]
        for (section, name) in sections {
            model.section = section
            pump(0.75)
            window.displayIfNeeded()
            capture(view: hosting.view, to: "\(output)/\(name).png")
        }

        model.shutdown()
        print("Snapshots written to \(output)")
        exit(0)
    }

    @MainActor
    private static func pump(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    @MainActor
    private static func capture(view: NSView, to path: String) {
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        let bounds = view.bounds
        guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else {
            print("Could not allocate bitmap for \(path)")
            return
        }
        view.cacheDisplay(in: bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            print("Could not encode \(path)")
            return
        }
        do {
            try data.write(to: URL(fileURLWithPath: path))
            print("wrote \(path) \(rep.pixelsWide)x\(rep.pixelsHigh)")
        } catch {
            print("write failed \(path): \(error)")
        }
    }
}
