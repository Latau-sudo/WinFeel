import Foundation

/// A faithful, stateless model of Windows pointer ballistics as used by the HID filter.
///
/// Windows 8–11's "Enhance pointer precision" is a five-point piecewise-linear velocity curve
/// (`SmoothMouseXCurve` / `SmoothMouseYCurve`).  Input is counts per HID report, output is pixels
/// (here macOS points) per report.  Windows 7 used the same X curve with a taller Y curve and a
/// different DPI divisor.
enum WindowsPointerModel {
    static let maxSpeed = 20
    static let minSpeed = 1
    static let tableIndex: Int32 = 0x1_0000
    static let maxChartCounts = 140.0

    // MARK: Slider

    /// `MouseSensitivity` 1...20 with Enhance Pointer Precision OFF.
    static func eppOffFactor(_ speed: Int) -> Double {
        let s = Double(min(max(speed, 1), 20))
        if s <= 2 { return s / 32 }
        if s <= 10 { return (s - 2) / 8 }
        return (s - 6) / 4
    }

    /// The speed slider's multiplicative factor when EPP is ON (it scales the Y curve).
    static func eppOnFactor(_ speed: Int) -> Double {
        Double(min(max(speed, 1), 20)) / 10
    }

    // MARK: Curve

    /// Polyline knots in (counts per report, points per report), always including the origin.
    static func knots(_ settings: PointerSettings) -> [(counts: Double, points: Double)] {
        guard settings.precision else {
            return [(0, 0), (1, eppOffFactor(settings.speed))]
        }
        let system = Double(min(max(settings.systemScale, 100), 300)) / 100
        let screen = Double(min(max(settings.screenScale, 100), 300)) / 100
        let k = (system / screen) * (96.0 / settings.curve.dpiDivisor) * eppOnFactor(settings.speed)
        return zip(settings.curve.curveX, settings.curve.curveY).map { (3.5 * $0.0, k * $0.1) }
    }

    /// Windows' piecewise-linear lookup: interpolate between knots, extend the last segment.
    static func points(counts: Double, settings: PointerSettings) -> Double {
        guard counts > 0 else { return 0 }
        let table = knots(settings)
        var start = table[0]
        for (index, end) in table.enumerated().dropFirst() {
            if counts <= end.counts || index == table.count - 1 {
                let dx = end.counts - start.counts
                guard dx > 0 else { return end.points }
                return start.points + (end.points - start.points) / dx * (counts - start.counts)
            }
            start = end
        }
        return 0
    }

    /// Effective output/input gain at a given report size.
    static func gain(counts: Double, settings: PointerSettings) -> Double {
        let c = max(counts, 0.0001)
        return points(counts: c, settings: settings) / c
    }

    static func lowGain(_ settings: PointerSettings) -> Double {
        gain(counts: 0.001, settings: settings)
    }

    static func highGain(_ settings: PointerSettings, at counts: Double = maxChartCounts) -> Double {
        gain(counts: counts, settings: settings)
    }

    // MARK: Apple HID acceleration table

    /// Builds the big-endian 16.16 Apple table understood by `IOHIDPointerScrollFilter`.
    ///
    /// Format (from IOHIDFamily's IOHIDAccelerationTable): scale(4), signature "@200"(4),
    /// curveCount(2), then for each curve: fixed index(4), pointCount(2), {x fixed, y fixed}.
    /// hidd turns each point (x, y) into (x · resolution / 67 counts, y · 96 / 67 points).
    static func appleTable(settings: PointerSettings, resolution: Double) -> Data? {
        guard resolution.isFinite, resolution > 0 else { return nil }
        // hidd always starts its piecewise curve at the origin, so the (0, 0) knot is implicit.
        // A stored point with x = 0 would divide by zero, so only strictly positive knots are emitted.
        let source = knots(settings).filter { $0.counts > 0 }
        guard let lastSource = source.last else { return nil }
        // A far knot on the extended line keeps the last segment exact after 16.16 rounding.
        let farCounts = max(1024.0, 2.0 * lastSource.counts)
        let knots = source + [(farCounts, points(counts: farCounts, settings: settings))]

        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) {
            var big = value.bigEndian
            withUnsafeBytes(of: &big) { data.append(contentsOf: $0) }
        }
        func fixed(_ value: Double) -> Int32 {
            let scaled = (value * 65536).rounded()
            return Int32(min(max(scaled, -2_147_483_648), 2_147_483_647))
        }

        append(Int32(0x8000))
        data.append(contentsOf: [0x40, 0x32, 0x30, 0x30]) // "@200"
        append(UInt16(1))
        append(tableIndex)
        append(UInt16(knots.count))
        var previousX: Int32 = 0
        for knot in knots {
            let x = fixed(knot.counts * 67 / resolution)
            guard x > previousX else { return nil }
            previousX = x
            append(x)
            append(fixed(knot.points * 67 / 96))
        }
        return data
    }

    /// Apple's built-in table, written back when a mouse originally had no custom table.
    /// A HID property cannot be deleted once set, so restoring means restoring this default.
    static let appleDefaultTable = Data([
        0x00, 0x00, 0x80, 0x00,
        0x40, 0x32, 0x30, 0x30, 0x00, 0x02, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00,
        0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00,
        0x00, 0x09, 0x00, 0x00, 0x71, 0x3B, 0x00, 0x00,
        0x60, 0x00, 0x00, 0x04, 0x4E, 0xC5, 0x00, 0x10,
        0x80, 0x00, 0x00, 0x0C, 0x00, 0x00, 0x00, 0x5F,
        0x00, 0x00, 0x00, 0x16, 0xEC, 0x4F, 0x00, 0x8B,
        0x00, 0x00, 0x00, 0x1D, 0x3B, 0x14, 0x00, 0x94,
        0x80, 0x00, 0x00, 0x22, 0x76, 0x27, 0x00, 0x96,
        0x00, 0x00, 0x00, 0x24, 0x62, 0x76, 0x00, 0x96,
        0x00, 0x00, 0x00, 0x26, 0x00, 0x00, 0x00, 0x96,
        0x00, 0x00, 0x00, 0x28, 0x00, 0x00, 0x00, 0x96,
        0x00, 0x00,
    ])
}
