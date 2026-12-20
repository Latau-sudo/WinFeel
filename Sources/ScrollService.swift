import AppKit
import CoreGraphics
import OSLog
import QuartzCore

/// The single event tap that turns discrete wheel notches into Windows-style scrolling, maps
/// Control + wheel to zoom, and routes side-button navigation. Trackpads and smooth-scrolling
/// devices never match `isDiscreteDeviceNotch`, so they pass through untouched.
///
/// Threading: `apply` and `stop` run on the main actor. Everything else (`handle`, frames, health
/// timer, animation state) belongs to one dedicated engine thread with its own run loop. The main
/// thread only mutates engine state by scheduling a block on that run loop, or after `stop`.
final class ScrollService: NSObject, @unchecked Sendable {
    var onPermissionLost: (@MainActor () -> Void)?

    private var loop: CFRunLoop?
    private var ended: DispatchSemaphore?

    // Engine-thread state.
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var health: Timer?
    private var fallback: Timer?
    private var link: CADisplayLink?
    private var settings = AppSettings()
    private var front = FrontApp(nil)
    private var vertical = WheelAxis()
    private var horizontal = WheelAxis()
    private var flags: CGEventFlags = []
    private var lastFrame = 0.0
    private var sequence = WheelSequence()
    private var scrollLocation = CGPoint.zero
    private var scrollPID: pid_t?
    private var scrollWindow: Int64 = 0
    private var groupedScroll = false
    private var held: [Int64: (keys: KeyStroke, pid: pid_t?)] = [:]
    private var zoomTaken = false
    private var failedChecks = 0
    private let keySource = CGEventSource(stateID: .hidSystemState)

    override init() {
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let self, self.loop != nil else { return }
            let app = FrontApp(note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)
            self.onEngine {
                self.cancelScroll()
                self.front = app
            }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.replaceLink() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.replaceLink() }
        }
    }

    // MARK: Main-thread control

    @MainActor
    @discardableResult
    func apply(_ settings: AppSettings) -> Bool {
        let wanted = settings.enabled && (settings.scroll.enabled || settings.scroll.sideButtons)
        guard wanted else {
            stop()
            return false
        }
        guard loop == nil else {
            let zoomTaken = settings.scroll.controlZoom && systemZoomUsesControlWheel()
            onEngine {
                if self.settings != settings { self.cancelScroll() }
                self.settings = settings
                self.zoomTaken = zoomTaken
            }
            return true
        }
        return start(settings)
    }

    @MainActor
    func stop() {
        guard let ended else { return }
        onEngine { self.shutDown() }
        loop = nil
        ended.wait()
        self.ended = nil
    }

    @MainActor
    private func start(_ settings: AppSettings) -> Bool {
        let mask = [CGEventType.scrollWheel, .otherMouseDown, .otherMouseUp]
            .reduce(CGEventMask(0)) { $0 | CGEventMask(1) << $1.rawValue }
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, engine in
                autoreleasepool {
                    Unmanaged<ScrollService>.fromOpaque(engine!).takeUnretainedValue().handle(type, event)
                }
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return false }

        self.tap = tap
        self.settings = settings
        failedChecks = 0
        front = FrontApp(NSWorkspace.shared.frontmostApplication)
        vertical = WheelAxis()
        horizontal = WheelAxis()
        sequence = WheelSequence()
        lastFrame = 0
        held = [:]
        zoomTaken = settings.scroll.controlZoom && systemZoomUsesControlWheel()

        let started = DispatchSemaphore(value: 0)
        let ended = DispatchSemaphore(value: 0)
        let thread = Thread { self.run(started: started, ended: ended) }
        thread.name = "WinFeel scroll engine"
        thread.qualityOfService = .userInteractive
        thread.start()
        started.wait()
        self.ended = ended
        replaceLink()
        return true
    }

    private func onEngine(_ work: @escaping () -> Void) {
        guard let loop else { return }
        CFRunLoopPerformBlock(loop, CFRunLoopMode.commonModes.rawValue, work)
        CFRunLoopWakeUp(loop)
    }

    // MARK: Engine thread

    private func run(started: DispatchSemaphore, ended: DispatchSemaphore) {
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        if let source { CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes) }

        let health = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            autoreleasepool { self?.checkHealth() }
        }
        RunLoop.current.add(health, forMode: .common)
        self.health = health

        // If AppKit cannot give us a display link, a 120 Hz run-loop timer keeps animations moving.
        let fallback = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            autoreleasepool { self?.fallbackTick() }
        }
        RunLoop.current.add(fallback, forMode: .common)
        self.fallback = fallback

        loop = CFRunLoopGetCurrent()
        started.signal()
        CFRunLoopRun()
        ended.signal()
    }

    private func fallbackTick() {
        guard link == nil else { return }
        let now = CACurrentMediaTime()
        lastFrame = max(lastFrame, now)
        post(at: now)
    }

    private func checkHealth() {
        guard let tap else { return }
        failedChecks = canFilterInput() ? 0 : failedChecks + 1
        if failedChecks >= 2 {
            failedChecks = 0
            shutDown()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.stop()
                self.onPermissionLost?()
            }
        } else if failedChecks == 0 {
            if !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
            if settings.scroll.controlZoom { zoomTaken = systemZoomUsesControlWheel() }
        }
    }

    private func shutDown() {
        cancelScroll()
        if let tap {
            // Disabling is not enough: WindowServer otherwise keeps a stale tap attached to input.
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes) }
        link?.invalidate()
        health?.invalidate()
        fallback?.invalidate()
        tap = nil
        source = nil
        link = nil
        health = nil
        fallback = nil
        CFRunLoopStop(CFRunLoopGetCurrent())
    }

    @MainActor
    private func replaceLink() {
        guard loop != nil else { return }
        let newLink = NSScreen.main?.displayLink(target: self, selector: #selector(frame(_:)))
        onEngine { self.use(newLink) }
    }

    private func use(_ newLink: CADisplayLink?) {
        link?.invalidate()
        link = newLink
        newLink?.add(to: .current, forMode: .common)
        lastFrame = max(lastFrame, CACurrentMediaTime())
    }

    @objc
    private func frame(_ displayLink: CADisplayLink) {
        guard link === displayLink else { return }
        let stamp = displayLink.targetTimestamp
        lastFrame = max(lastFrame, stamp)
        post(at: lastFrame)
    }

    // MARK: Event tap

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            cancelScroll()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            held = [:]
            return Unmanaged.passUnretained(event)
        case .scrollWheel:
            return wheel(event) ? nil : Unmanaged.passUnretained(event)
        case .otherMouseDown, .otherMouseUp:
            return sideButton(event, down: type == .otherMouseDown) ? nil : Unmanaged.passUnretained(event)
        default:
            return Unmanaged.passUnretained(event)
        }
    }

    /// True when the event is consumed and must not reach the foreground app.
    private func wheel(_ event: CGEvent) -> Bool {
        guard settings.scroll.enabled, isDiscreteDeviceNotch(event) else {
            if !idle(at: CACurrentMediaTime()) { cancelScroll() }
            return false
        }
        let up = discreteNotches(event, axis: .scrollWheelEventDeltaAxis1)
        let left = discreteNotches(event, axis: .scrollWheelEventDeltaAxis2)
        guard up != 0 || left != 0 else { return false }

        let inverted = isDirectionInvertedFromDevice(event)
        // Default is Windows' physical direction: wheel away scrolls toward the top. macOS may have
        // already applied Natural scrolling to the event, so undo that unless the user opted in.
        let shouldFlip = settings.scroll.naturalDirection ? !inverted : inverted
        let flags = event.flags

        if front.isGame {
            cancelScroll()
            if shouldFlip { reverseWheelDirection(event) }
            return false
        }

        if settings.scroll.controlZoom, up != 0, isControlOnly(flags), !zoomTaken, front.bundleID != nil {
            cancelScroll()
            guard isOverFrontApp(event) else { return false }
            let physicalUp = inverted ? -up : up
            postKeys(zoomKeyStroke(zoomIn: physicalUp > 0))
            return true
        }

        if !flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]) {
            cancelScroll()
            if shouldFlip { reverseWheelDirection(event) }
            return false
        }

        let step = ChromiumScroll.distance(lines: settings.scroll.linesPerNotch)
        var dy = up * step
        var dx = left * step
        if settings.scroll.horizontalWithShift, flags.contains(.maskShift), up == 0 || left == 0 {
            dx = (up + left) * step
            dy = 0
        }
        if shouldFlip {
            dx = -dx
            dy = -dy
        }

        let outputFlags = flags.subtracting(.maskShift)
        let targetPID = event.getIntegerValueField(.eventTargetUnixProcessID)
        let pid = targetPID > 0 && targetPID <= Int64(Int32.max) ? pid_t(targetPID) : windowOwner(event)
        let window = event.getIntegerValueField(.mouseEventWindowUnderMousePointer)
        let time = CACurrentMediaTime()
        let now = max(time, lastFrame)

        if self.flags != outputFlags || scrollPID != pid || scrollWindow != window {
            cancelScroll()
        }
        if idle(at: now) {
            post(at: now)
            scrollWindow = window
            scrollLocation = event.location
            scrollPID = pid
            let targetBundle = pid.flatMap { NSRunningApplication(processIdentifier: $0)?.bundleIdentifier }
            groupedScroll = browserUsesGroupedFrames(targetBundle ?? (isOverFrontApp(event) ? front.bundleID : nil))
        }
        self.flags = outputFlags

        if settings.scroll.smooth, link != nil {
            if dy != 0 { vertical.animation.notch(at: now, distance: dy) }
            if dx != 0 { horizontal.animation.notch(at: now, distance: dx) }
        } else {
            if dy != 0 { vertical.animation.jump(at: now, distance: dy) }
            if dx != 0 { horizontal.animation.jump(at: now, distance: dx) }
            post(at: now)
        }
        return true
    }

    /// Posts whole-point deltas for whatever the animations advanced since the previous frame.
    private func post(at time: Double) {
        let dy = vertical.step(at: time)
        let dx = horizontal.step(at: time)
        if let event = sequence.event(dy: dy, dx: dx, grouped: groupedScroll && settings.scroll.smooth) {
            deliver(event)
        }
        if idle(at: time), let end = sequence.end() {
            deliver(end)
        }
    }

    private func deliver(_ event: CGEvent) {
        event.flags = flags
        event.location = scrollLocation
        // Posting to the session tap lets WindowServer route by the frozen location. Posting
        // directly to a PID drops scrolling in fresh windows and bypasses window annotations.
        event.post(tap: .cgSessionEventTap)
    }

    private func cancelScroll() {
        if let end = sequence.end(cancelled: true) { deliver(end) }
        vertical = WheelAxis()
        horizontal = WheelAxis()
    }

    private func idle(at time: Double) -> Bool {
        vertical.animation.isFinished(at: time) && horizontal.animation.isFinished(at: time)
    }

    // MARK: Side buttons

    /// Windows navigates on release, so hold back the press and send the shortcut on release.
    private func sideButton(_ event: CGEvent, down: Bool) -> Bool {
        let number = event.getIntegerValueField(.mouseEventButtonNumber)
        guard let side = SideButton(number) else { return false }

        guard down else {
            guard let press = held.removeValue(forKey: number) else { return false }
            if press.pid == front.pid { postKeys(press.keys) }
            return true
        }

        held[number] = nil
        guard settings.scroll.sideButtons, !front.isGame,
              event.flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate, .maskShift]),
              let keys = navigationKeys(for: side, app: front.bundleID),
              isOverFrontApp(event)
        else { return false }

        held[number] = (keys, front.pid)
        return true
    }

    private func isOverFrontApp(_ event: CGEvent) -> Bool {
        guard let owner = windowOwner(event), let frontPID = front.pid else { return true }
        return owner == frontPID
    }

    private func windowOwner(_ event: CGEvent) -> pid_t? {
        let window = event.getIntegerValueField(.mouseEventWindowUnderMousePointer)
        guard window > 0, let id = CGWindowID(exactly: window),
              let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]],
              let owner = info.first?[kCGWindowOwnerPID as String] as? pid_t
        else { return nil }
        return owner
    }

    private func postKeys(_ keys: KeyStroke) {
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: keySource, virtualKey: keys.code, keyDown: isDown) else { return }
            event.flags = keys.flags
            event.post(tap: .cgSessionEventTap)
        }
    }
}

// MARK: - Front app

private struct FrontApp: Equatable {
    let bundleID: String?
    let pid: pid_t?
    let isGame: Bool

    init(_ app: NSRunningApplication?) {
        bundleID = app?.bundleIdentifier
        pid = app?.processIdentifier
        let category = app?.bundleURL
            .flatMap { Bundle(url: $0)?.object(forInfoDictionaryKey: "LSApplicationCategoryType") } as? String
        isGame = category?.lowercased().contains("games") ?? false
    }
}

// MARK: - Permission probe

/// Tests whether this process can install an event tap. Creating a real tap is the only reliable
/// check: AXIsProcessTrusted caches its answer and can stay stale after the user flips the switch.
/// The probe is never scheduled on a run loop and therefore never sees input.
func canFilterInput() -> Bool {
    guard let probe = CGEvent.tapCreate(
        tap: .cghidEventTap, place: .tailAppendEventTap, options: .defaultTap,
        eventsOfInterest: CGEventMask(1) << CGEventType.scrollWheel.rawValue,
        callback: { _, _, event, _ in Unmanaged.passUnretained(event) }, userInfo: nil)
    else { return false }
    CFMachPortInvalidate(probe)
    return true
}

private let log = Logger(subsystem: "com.winfeel.app", category: "scroll")
