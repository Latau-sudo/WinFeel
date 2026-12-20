import Foundation

// MARK: - Pointer

enum PointerCurveKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case windows11
    case windows7

    var id: String { rawValue }

    var title: String {
        switch self {
        case .windows11: return "Windows 11"
        case .windows7: return "Windows 7 经典"
        }
    }

    var shortTitle: String {
        switch self {
        case .windows11: return "Win 11"
        case .windows7: return "Win 7"
        }
    }

    var detail: String {
        switch self {
        case .windows11:
            return "Windows 8–11 默认的 SmoothMouse 曲线，低速稳、高速快，最接近现代 Windows 桌面。"
        case .windows7:
            return "Windows XP–7 时代的经典曲线，中低速响应更积极，高速略收敛。"
        }
    }

    /// Decoded `SmoothMouseXCurve` from HKCU\Control Panel\Mouse (16.16 fixed point).
    var curveX: [Double] {
        [0, 0.430008, 1.25, 3.860001, 40.0]
    }

    /// Decoded `SmoothMouseYCurve` for this Windows generation.
    var curveY: [Double] {
        switch self {
        case .windows11: return [0, 1.070267, 4.140625, 18.984375, 443.75]
        case .windows7: return [0, 1.369995, 5.300003, 24.300003, 568.0]
        }
    }

    /// Windows 8+ uses DPI/120; Windows 7 used DPI/150.
    var dpiDivisor: Double {
        switch self {
        case .windows11: return 120
        case .windows7: return 150
        }
    }
}

struct PointerSettings: Codable, Equatable, Sendable {
    var enabled = true
    var precision = true
    var speed = 10
    var curve = PointerCurveKind.windows11
    var systemScale = 100
    var screenScale = 100

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PointerSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        precision = try c.decodeIfPresent(Bool.self, forKey: .precision) ?? d.precision
        speed = min(max(try c.decodeIfPresent(Int.self, forKey: .speed) ?? d.speed, 1), 20)
        curve = try c.decodeIfPresent(PointerCurveKind.self, forKey: .curve) ?? d.curve
        systemScale = min(max(try c.decodeIfPresent(Int.self, forKey: .systemScale) ?? d.systemScale, 100), 300)
        screenScale = min(max(try c.decodeIfPresent(Int.self, forKey: .screenScale) ?? d.screenScale, 100), 300)
    }
}

// MARK: - Scroll

struct ScrollSettings: Codable, Equatable, Sendable {
    var enabled = true
    var smooth = true
    var linesPerNotch = 3
    var naturalDirection = false
    var horizontalWithShift = true
    var controlZoom = true
    var sideButtons = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ScrollSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        smooth = try c.decodeIfPresent(Bool.self, forKey: .smooth) ?? d.smooth
        linesPerNotch = min(max(try c.decodeIfPresent(Int.self, forKey: .linesPerNotch) ?? d.linesPerNotch, 1), 10)
        naturalDirection = try c.decodeIfPresent(Bool.self, forKey: .naturalDirection) ?? d.naturalDirection
        horizontalWithShift = try c.decodeIfPresent(Bool.self, forKey: .horizontalWithShift) ?? d.horizontalWithShift
        controlZoom = try c.decodeIfPresent(Bool.self, forKey: .controlZoom) ?? d.controlZoom
        sideButtons = try c.decodeIfPresent(Bool.self, forKey: .sideButtons) ?? d.sideButtons
    }
}

// MARK: - Root settings

struct AppSettings: Codable, Equatable, Sendable {
    var enabled = true
    var pointer = PointerSettings()
    var scroll = ScrollSettings()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        pointer = try c.decodeIfPresent(PointerSettings.self, forKey: .pointer) ?? d.pointer
        scroll = try c.decodeIfPresent(ScrollSettings.self, forKey: .scroll) ?? d.scroll
    }
}

// MARK: - Runtime value types

struct ConnectedMouse: Hashable, Identifiable, Sendable {
    let id: String
    let name: String
    let resolution: Double
    let vendorID: Int
    let productID: Int
}

struct EngineStatusSnapshot: Equatable, Sendable {
    var hasAccessibility = false
    var pointerRunning = false
    var scrollRunning = false
    var activeMice = 0
}
