import CoreGraphics
import Foundation

@main
struct EngineTests {
    static var passed = 0
    static var failed = 0

    static func check(_ condition: Bool, _ name: String) {
        if condition {
            passed += 1
        } else {
            failed += 1
            print("  FAIL  \(name)")
        }
    }

    static func near(_ actual: Double, _ expected: Double, _ tolerance: Double = 1e-9, _ name: String) {
        check(abs(actual - expected) <= tolerance, "\(name): got \(actual), expected \(expected) ± \(tolerance)")
    }

    static func main() {
        pointerTests()
        tableTests()
        bezierTests()
        scrollTests()
        axisTests()
        settingsTests()

        print("\nEngineTests: \(passed) passed, \(failed) failed")
        if failed > 0 { exit(1) }
    }

    // MARK: Windows pointer model

    static func pointerTests() {
        print("Windows pointer model")
        let off: [(Int, Double)] = [
            (1, 0.03125), (2, 0.0625), (3, 0.125), (4, 0.25), (5, 0.375),
            (6, 0.5), (8, 0.75), (10, 1.0), (11, 1.25), (12, 1.5),
            (14, 2.0), (16, 2.5), (18, 3.0), (20, 3.5),
        ]
        for (speed, expected) in off {
            near(WindowsPointerModel.eppOffFactor(speed), expected, 1e-12, "EPP-off factor speed \(speed)")
        }
        near(WindowsPointerModel.eppOnFactor(10), 1.0, 1e-12, "EPP-on factor default")
        near(WindowsPointerModel.eppOnFactor(20), 2.0, 1e-12, "EPP-on factor max")

        var p = PointerSettings()
        let defaultKnots: [(Double, Double)] = [
            (3.5 * 0.430008, 0.8 * 1.070267),
            (3.5 * 1.25, 0.8 * 4.140625),
            (3.5 * 3.860001, 0.8 * 18.984375),
            (140.0, 355.0),
        ]
        for (counts, expected) in defaultKnots {
            near(WindowsPointerModel.points(counts: counts, settings: p), expected, 1e-9, "Windows 11 knot @\(counts)")
        }
        near(WindowsPointerModel.points(counts: 0, settings: p), 0, 1e-12, "origin")
        near(WindowsPointerModel.gain(counts: 16, settings: p), 1.36730, 1e-4, "default gain @16 counts")
        check(WindowsPointerModel.gain(counts: 140, settings: p) > WindowsPointerModel.gain(counts: 16, settings: p), "curve accelerates with report size")

        // Last segment must extend linearly beyond 140 counts, as Windows does.
        let slope = (355.0 - 0.8 * 18.984375) / (140.0 - 3.5 * 3.860001)
        near(WindowsPointerModel.points(counts: 280, settings: p), 355.0 + slope * 140.0, 1e-9, "extension past 140 counts")

        // Enhance Pointer Precision off: constant factor for every report size.
        p.precision = false
        near(WindowsPointerModel.points(counts: 10, settings: p), 10, 1e-12, "EPP off speed 10 is 1:1")
        near(WindowsPointerModel.points(counts: 1000, settings: p), 1000, 1e-12, "EPP off no acceleration at 1000 counts")
        p.speed = 20
        near(WindowsPointerModel.points(counts: 10, settings: p), 35, 1e-12, "EPP off speed 20 = 3.5x")
        p.speed = 1
        near(WindowsPointerModel.points(counts: 32, settings: p), 1, 1e-12, "EPP off speed 1 = 1/32x")

        // Windows 7 classic curve.
        p = PointerSettings()
        p.curve = .windows7
        near(WindowsPointerModel.points(counts: 140, settings: p), 568.0 * 0.64, 1e-9, "Windows 7 high knot")
        near(WindowsPointerModel.gain(counts: 0.001, settings: p), 1.369995 * 0.64 / (3.5 * 0.430008), 1e-6, "Windows 7 low gain")
        check(WindowsPointerModel.points(counts: 140, settings: p) > WindowsPointerModel.points(counts: 140, settings: PointerSettings()), "Windows 7 curve is faster at 140 counts")

        // Display scaling calibration: system 150% on a 200% Mac screen is 0.75x; 125% on 100% is 1.25x.
        p = PointerSettings()
        p.systemScale = 150
        p.screenScale = 200
        near(WindowsPointerModel.points(counts: 140, settings: p), 355.0 * 0.75, 1e-9, "scale 150/200")
        p.systemScale = 125
        p.screenScale = 100
        near(WindowsPointerModel.points(counts: 140, settings: p), 355.0 * 1.25, 1e-9, "scale 125/100")

        // Speed slider with EPP on scales only Y, so knees stay at the same counts.
        p = PointerSettings()
        p.speed = 20
        near(WindowsPointerModel.points(counts: 3.5 * 3.860001, settings: p), 2 * 0.8 * 18.984375, 1e-9, "EPP on speed 20 scales Y")
    }

    // MARK: Apple HID table encoding

    static func tableTests() {
        print("Apple HID acceleration table")
        var p = PointerSettings()
        let resolution = 400.0
        guard let table = WindowsPointerModel.appleTable(settings: p, resolution: resolution) else {
            check(false, "default table must encode")
            return
        }
        check([UInt8](table.prefix(4)) == [0x00, 0x00, 0x80, 0x00], "scale field 0x8000")
        check(Array(table[4..<8]) == Array("@200".utf8), "@200 signature")
        check(readU16(table, 8) == 1, "one curve")
        check(readU32(table, 10) == 0x0001_0000, "curve index 1.0")
        let count = Int(readU16(table, 14))
        check(count == 5, "four positive source knots + one far knot")
        check(table.count == 16 + count * 8, "table length matches point count")

        var previousX: UInt32 = 0
        var monotonic = true
        for i in 0..<count {
            let x = readU32(table, 16 + i * 8)
            if i > 0 && x <= previousX { monotonic = false }
            previousX = x
        }
        check(monotonic, "x knots strictly increasing")

        // hidd converts each stored point (x, y) into (x·resolution/67 counts, y·96/67 points).
        // Decode the second knot and compare with the Windows model.
        func decodedKnot(_ i: Int) -> (counts: Double, points: Double) {
            let x = Double(readU32(table, 16 + i * 8)) / 65536
            let y = Double(readU32(table, 16 + i * 8 + 4)) / 65536
            return (x * resolution / 67, y * 96 / 67)
        }
        let first = decodedKnot(0)
        near(first.counts, 3.5 * 0.430008, 0.002, "decoded knot 1 counts")
        near(first.points, 0.8 * 1.070267, 0.002, "decoded knot 1 points")
        let fourth = decodedKnot(3)
        near(fourth.counts, 140.0, 0.002, "decoded knot 4 counts")
        near(fourth.points, 355.0, 0.002, "decoded knot 4 points")
        let far = decodedKnot(4)
        near(far.counts, 1024.0, 0.002, "decoded far knot counts")
        near(far.points, WindowsPointerModel.points(counts: 1024, settings: p), 0.05, "decoded far knot points")

        // Resolution changes only the stored X coordinates, not the physical mapping.
        let hiDPI = WindowsPointerModel.appleTable(settings: p, resolution: 1600)
        check(hiDPI != nil, "1600 dpi table encodes")
        if let hiDPI {
            let x800 = readU32(table, 24)
            let x1600 = readU32(hiDPI, 24)
            check(x800 > x1600, "higher DPI produces smaller 16.16 X for the same counts")
            check(readU32(table, 28) == readU32(hiDPI, 28), "Y coordinates are DPI independent")
        }

        // Saturation must not overflow Int32 for fast settings.
        p.precision = false
        p.speed = 20
        check(WindowsPointerModel.appleTable(settings: p, resolution: 100) != nil, "EPP off max speed encodes")
        p = PointerSettings()
        p.speed = 20
        check(WindowsPointerModel.appleTable(settings: p, resolution: 100) != nil, "EPP on max speed encodes")

        check(WindowsPointerModel.appleTable(settings: p, resolution: 0) == nil, "zero dpi rejected")
        check(WindowsPointerModel.appleTable(settings: p, resolution: .nan) == nil, "NaN dpi rejected")

        // Apple's built-in restore table must stay byte-stable.
        check(WindowsPointerModel.appleDefaultTable.count > 96, "Apple default table length")
        check(Array(WindowsPointerModel.appleDefaultTable[4..<8]) == Array("@200".utf8), "Apple default signature")
    }

    // MARK: Bézier

    static func bezierTests() {
        print("Cubic Bézier easing")
        let standard = ChromiumScroll.ease()
        near(standard.value(at: 0), 0, 1e-12, "ease(0)")
        near(standard.value(at: 1), 1, 1e-12, "ease(1)")
        near(standard.value(at: 0.5), 0.5, 1e-9, "ease(0.5)")
        near(standard.slope(at: 0), 0, 1e-6, "zero slope at start")
        near(standard.slope(at: 1), 0, 1e-6, "zero slope at end")
        check(abs(standard.value(at: 0.25) - 0.129) < 0.002, "ease at quarter")
        check(abs(standard.slope(at: 0.5) - 1.72) < 0.03, "peak slope ≈ 1.72")
        near(ChromiumScroll.ease(slope: 1).slope(at: 0), 1, 1e-5, "velocity-continuous ease slope 1")
        near(ChromiumScroll.ease(slope: -1).slope(at: 0), -1, 1e-5, "reversal ease slope -1")
        near(ChromiumScroll.ease(slope: 5000).slope(at: 0), 1000, 1e-4, "slope clamped to 1000")
        near(ChromiumScroll.duration(forDistance: 100), 0.2, 1e-12, "100 pt duration")
        near(ChromiumScroll.duration(forDistance: 480), 0.1, 1e-12, "480 pt duration")
        near(ChromiumScroll.duration(forDistance: 1000), 0.1, 1e-12, "duration clamp at 1000 pt")
        near(ChromiumScroll.distance(lines: 3), 100, 1e-9, "3 lines = 100 pt")
        near(ChromiumScroll.distance(lines: 1), 100.0 / 3.0, 1e-9, "1 line = 100/3 pt")
    }

    // MARK: Chromium trajectories

    static func scrollTests() {
        print("Chromium scroll trajectories")

        // A. A single notch.
        do {
            let marks = [0.025, 0.05, 0.075, 0.1, 0.125, 0.15, 0.175, 0.2]
            let expected = [3.1, 12.9, 29.3, 50.0, 70.7, 87.1, 96.9, 100.0]
            let result = trajectory(notches: [(0, 100)], marks: marks)
            for (mark, pair) in zip(marks, zip(result.positions, expected)) {
                near(pair.0, pair.1, 0.06, "single notch @\(Int(mark * 1000)) ms")
            }
            near(result.finish, 0.2, 1e-12, "single notch finish time")
            var done = WheelAnimation()
            done.notch(at: 0, distance: 100)
            check(done.isFinished(at: 0.2), "single notch finished at 200 ms")
            near(done.velocity(at: 0.2), 0, 1e-12, "zero velocity at finish")
        }

        // B. Three notches 50 ms apart merge without dropping distance.
        do {
            let marks = [0.05, 0.1, 0.15, 0.2, 0.25]
            let expected = [12.9, 59.5, 145.1, 245.9, 297.1]
            let result = trajectory(notches: [(0, 100), (0.05, 100), (0.1, 100)], marks: marks)
            for (mark, pair) in zip(marks, zip(result.positions, expected)) {
                near(pair.0, pair.1, 0.12, "three notches @\(Int(mark * 1000)) ms")
            }
            near(result.finish, 0.2665, 0.002, "three notches finish time")
        }

        // C. Ten notches every 30 ms.
        do {
            let notches = (0..<10).map { (Double($0) * 0.03, 100.0) }
            let marks = [0.09, 0.18, 0.27, 0.30, 0.35, 0.40]
            let expected = [65.2, 358.5, 706.2, 808.4, 944.4, 996.6]
            let result = trajectory(notches: notches, marks: marks)
            for (mark, pair) in zip(marks, zip(result.positions, expected)) {
                near(pair.0, pair.1, 0.2, "rapid notches @\(Int(mark * 1000)) ms")
            }
            near(result.finish, 0.4217, 0.003, "rapid notches finish time")
            var a = WheelAnimation()
            for (t, d) in notches { a.notch(at: t, distance: d) }
            near(a.position(at: 2.0), 1000, 1e-12, "all distance delivered")
        }

        // D. Reversal 60 ms into a running notch: momentum continues briefly, then swings back.
        do {
            let marks = [0.03, 0.06, 0.09, 0.12, 0.15, 0.2]
            let expected = [4.5, 18.7, 33.5, 38.3, 32.9, 12.4]
            let result = trajectory(notches: [(0, 100), (0.06, -100)], marks: marks)
            for (mark, pair) in zip(marks, zip(result.positions, expected)) {
                near(pair.0, pair.1, 0.15, "reversal @\(Int(mark * 1000)) ms")
            }
            near(result.finish, 0.26, 0.003, "reversal finish time")
            var a = WheelAnimation()
            a.notch(at: 0, distance: 100)
            a.notch(at: 0.06, distance: -100)
            near(a.position(at: 2.0), 0, 1e-12, "reversal lands on zero")
        }

        // E. Jump mode (Windows animations off) must not interpolate.
        do {
            var a = WheelAnimation()
            a.jump(at: 0, distance: 100)
            near(a.position(at: 0), 100, 1e-12, "jump immediate")
            check(a.isFinished(at: 0), "jump has no running animation")
            a.jump(at: 1, distance: -33)
            near(a.position(at: 1), 67, 1e-12, "jump accumulates")
        }
    }

    // MARK: Whole-point frame stepping

    static func axisTests() {
        print("Wheel axis frame stepping")
        var axis = WheelAxis()
        axis.animation.notch(at: 0, distance: 100)
        var total: Int32 = 0
        var nonzeroFrames = 0
        var time = 0.0
        while time < 0.35 {
            let step = axis.step(at: time)
            if step != 0 { nonzeroFrames += 1 }
            total += step
            time += 1.0 / 120.0
        }
        check(total == 100, "single notch sums to exactly 100 pt (got \(total))")
        check(nonzeroFrames >= 8, "animation spans many frames (got \(nonzeroFrames))")
        check(axis.step(at: 1.0) == 0, "finished axis posts nothing more")

        // Fractional per-line distance accumulates without losing sub-point remainders.
        var fractional = WheelAxis()
        var sum: Int32 = 0
        for n in 0..<3 {
            let t = Double(n) * 0.3
            fractional.animation.notch(at: t, distance: 100.0 / 3.0)
            var local = t
            while local < t + 0.35 {
                sum += fractional.step(at: local)
                local += 1.0 / 120.0
            }
        }
        sum += fractional.step(at: 2.0)
        check(sum == 100, "three 1/3-line notches total 100 pt (got \(sum))")
    }

    // MARK: Settings persistence

    static func settingsTests() {
        print("Settings persistence")
        var s = AppSettings()
        s.enabled = false
        s.pointer.speed = 14
        s.pointer.precision = false
        s.pointer.curve = .windows7
        s.pointer.systemScale = 150
        s.pointer.screenScale = 125
        s.scroll.linesPerNotch = 5
        s.scroll.smooth = false
        s.scroll.naturalDirection = true
        s.scroll.controlZoom = false
        s.scroll.sideButtons = false
        let data = try! JSONEncoder().encode(s)
        let decoded = try! JSONDecoder().decode(AppSettings.self, from: data)
        check(decoded == s, "settings round-trip through JSON")

        // Missing keys take defaults; out-of-range numbers clamp.
        let partial = #"{"enabled": false, "pointer": {"speed": 999, "precision": false}, "scroll": {"linesPerNotch": -4}}"#
        let loose = try! JSONDecoder().decode(AppSettings.self, from: Data(partial.utf8))
        check(!loose.enabled, "partial decode keeps enabled")
        check(loose.pointer.speed == 20, "speed clamps to 20")
        check(!loose.pointer.precision, "partial decode keeps precision")
        check(loose.pointer.curve == .windows11, "missing curve takes default")
        check(loose.pointer.systemScale == 100, "missing system scale takes default")
        check(loose.scroll.linesPerNotch == 1, "lines clamp to 1")
        check(loose.scroll.smooth, "missing smooth takes default")
    }

    // MARK: Helpers

    /// Replays notches and sample marks in timestamp order. A notch at the same instant as a mark
    /// is applied first, matching Chromium's event ordering and the reference model.
    static func trajectory(notches: [(Double, Double)], marks: [Double]) -> (positions: [Double], finish: Double) {
        enum Event { case notch(Double), mark(Double) }
        var events: [(Double, Int, Event)] = []
        for (t, d) in notches { events.append((t, 0, .notch(d))) }
        for t in marks { events.append((t, 1, .mark(t))) }
        events.sort { a, b in
            if a.0 != b.0 { return a.0 < b.0 }
            if a.1 != b.1 { return a.1 < b.1 }
            if case let .notch(x) = a.2, case let .notch(y) = b.2 { return x < y }
            return false
        }
        var animation = WheelAnimation()
        var positions: [Double] = []
        for (t, _, event) in events {
            switch event {
            case .notch(let distance): animation.notch(at: t, distance: distance)
            case .mark: positions.append(animation.position(at: t))
            }
        }
        return (positions, animation.startTime + animation.duration)
    }

    static func readU16(_ data: Data, _ offset: Int) -> UInt16 {
        (UInt16(data[offset]) << 8) | UInt16(data[offset + 1])
    }

    static func readU32(_ data: Data, _ offset: Int) -> UInt32 {
        (UInt32(data[offset]) << 24) | (UInt32(data[offset + 1]) << 16)
            | (UInt32(data[offset + 2]) << 8) | UInt32(data[offset + 3])
    }
}
