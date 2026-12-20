import AppKit
import CoreGraphics
import Foundation

// Undocumented CGEvent fields used by macOS's own mouse pipeline. On a future macOS update these
// are verified defensively: if field 87 stops identifying a physical sender, we leave the wheel alone.
let wfSenderField = CGEventField(rawValue: 87)!
let wfDirectionInvertedField = CGEventField(rawValue: 137)!

/// A discrete, line-based wheel notch that came from a physical HID device.
/// Trackpads, Magic Mouse and drivers that already post smooth pixel events are left untouched.
func isDiscreteDeviceNotch(_ event: CGEvent) -> Bool {
    event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0
        && event.getIntegerValueField(.scrollWheelEventScrollPhase) == 0
        && event.getIntegerValueField(.scrollWheelEventMomentumPhase) == 0
        && event.getIntegerValueField(wfSenderField) != 0
}

/// Signed notches on one axis, in the direction macOS delivered them. Only the sign is used:
/// macOS has already scaled the integer delta, but for a classic wheel one event is one detent.
func discreteNotches(_ event: CGEvent, axis: CGEventField) -> Double {
    Double(event.getIntegerValueField(axis).signum())
}

func isDirectionInvertedFromDevice(_ event: CGEvent) -> Bool {
    event.getIntegerValueField(wfDirectionInvertedField) != 0
}

/// Negates an event in place and clears its "inverted from device" mark. DeltaAxis is written first
/// because changing it makes CoreGraphics recompute PointDeltaAxis; point and fixed fields follow.
func reverseWheelDirection(_ event: CGEvent) {
    func negate(_ lines: CGEventField, _ fixed: CGEventField, _ points: CGEventField) {
        let l = event.getIntegerValueField(lines)
        let f = event.getDoubleValueField(fixed)
        let p = event.getIntegerValueField(points)
        event.setIntegerValueField(lines, value: -l)
        event.setDoubleValueField(fixed, value: -f)
        event.setIntegerValueField(points, value: -p)
    }
    negate(.scrollWheelEventDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventPointDeltaAxis1)
    negate(.scrollWheelEventDeltaAxis2, .scrollWheelEventFixedPtDeltaAxis2, .scrollWheelEventPointDeltaAxis2)
    event.setIntegerValueField(wfDirectionInvertedField, value: 0)
}

/// Builds one animated frame or the ending phase of a scroll sequence.
struct WheelSequence: Equatable {
    private(set) var active = false

    mutating func event(dy: Int32, dx: Int32, grouped: Bool) -> CGEvent? {
        guard dy != 0 || dx != 0,
              let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                  wheel1: dy, wheel2: dx, wheel3: 0) else { return nil }
        if grouped {
            event.setIntegerValueField(.scrollWheelEventScrollPhase, value: active ? 2 : 1)
            active = true
        }
        return event
    }

    mutating func end(cancelled: Bool = false) -> CGEvent? {
        guard active else { return nil }
        active = false
        let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                            wheel1: 0, wheel2: 0, wheel3: 0)
        event?.setIntegerValueField(.scrollWheelEventScrollPhase, value: cancelled ? 8 : 4)
        return event
    }
}

/// Browsers need explicit phase markers for scroll snapping and scroll-linked UI; native AppKit
/// views scroll better with phase-free pixel events (no rubber-banding from a trackpad-like gesture).
func browserUsesGroupedFrames(_ bundleID: String?) -> Bool {
    guard let bundleID else { return false }
    return [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview",
        "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.canary",
        "org.chromium.Chromium", "org.chromium.Chromium.helper",
        "com.microsoft.edgemac", "com.microsoft.edgemac.Beta", "com.microsoft.edgemac.Dev",
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly",
        "com.brave.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
        "company.thebrowser.Browser",
    ].contains(bundleID)
}

// MARK: - Side buttons and Ctrl + wheel

enum SideButton: Sendable {
    case back, forward

    init?(_ number: Int64) {
        switch number {
        case 3: self = .back
        case 4: self = .forward
        default: return nil
        }
    }
}

struct KeyStroke: Equatable, Sendable {
    let code: CGKeyCode
    let flags: CGEventFlags
}

private let keyLeftBracket: CGKeyCode = 0x21
private let keyRightBracket: CGKeyCode = 0x1E
private let keyLeftArrow: CGKeyCode = 0x7B
private let keyRightArrow: CGKeyCode = 0x7C
private let keyMinus: CGKeyCode = 0x1B
private let keyEqual: CGKeyCode = 0x18

/// Apple apps that ignore mouse side buttons but navigate with Command-[ and Command-].
private let bracketNavigationApps: Set<String> = [
    "com.apple.finder", "com.apple.Safari", "com.apple.SafariTechnologyPreview",
    "com.apple.systempreferences", "com.apple.AppStore", "com.apple.Music",
    "com.apple.TV", "com.apple.Preview",
]

/// The keyboard shortcut for a side button in a given app, or nil to pass the button through
/// unchanged (browsers and editors such as Chrome, Edge, Firefox, VS Code and JetBrains handle it).
func navigationKeys(for button: SideButton, app bundleID: String?) -> KeyStroke? {
    guard let bundleID else { return nil }
    if bundleID == "com.apple.dt.Xcode" {
        let code = button == .back ? keyLeftArrow : keyRightArrow
        return KeyStroke(code: code, flags: [.maskControl, .maskCommand])
    }
    guard bracketNavigationApps.contains(bundleID) else { return nil }
    return KeyStroke(code: button == .back ? keyLeftBracket : keyRightBracket, flags: .maskCommand)
}

func zoomKeyStroke(zoomIn: Bool) -> KeyStroke {
    KeyStroke(code: zoomIn ? keyEqual : keyMinus, flags: .maskCommand)
}

func isControlOnly(_ flags: CGEventFlags) -> Bool {
    flags.contains(.maskControl) && flags.isDisjoint(with: [.maskCommand, .maskAlternate, .maskShift])
}

/// Whether macOS's own Zoom already claims Control + wheel (Modifier 1 << 18). Read-only.
func systemZoomUsesControlWheel() -> Bool {
    let access = UserDefaults(suiteName: "com.apple.universalaccess")
    guard access?.bool(forKey: "closeViewScrollWheelToggle") == true else { return false }
    let modifiers = access?.object(forKey: "closeViewScrollWheelModifiersInt") as? Int ?? (1 << 18)
    return modifiers & (1 << 18) != 0
}
