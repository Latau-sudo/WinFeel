import Foundation

/// A cubic Bézier easing curve, evaluated as y(x) with x monotonic in [0, 1].
struct CubicBezierEase: Equatable, Sendable {
    let x1: Double
    let y1: Double
    let x2: Double
    let y2: Double

    private var cx: Double { 3 * x1 }
    private var bx: Double { 3 * (x2 - x1) - cx }
    private var ax: Double { 1 - cx - bx }
    private var cy: Double { 3 * y1 }
    private var by: Double { 3 * (y2 - y1) - cy }
    private var ay: Double { 1 - cy - by }

    private func curveX(_ t: Double) -> Double { ((ax * t + bx) * t + cx) * t }
    private func curveY(_ t: Double) -> Double { ((ay * t + by) * t + cy) * t }
    private func curveDX(_ t: Double) -> Double { (3 * ax * t + 2 * bx) * t + cx }
    private func curveDY(_ t: Double) -> Double { (3 * ay * t + 2 * by) * t + cy }

    private func parameter(for x: Double) -> Double {
        var lo = 0.0, hi = 1.0
        for _ in 0..<56 {
            let mid = (lo + hi) / 2
            if curveX(mid) < x { lo = mid } else { hi = mid }
        }
        return (lo + hi) / 2
    }

    func value(at x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        return curveY(parameter(for: x))
    }

    func slope(at x: Double) -> Double {
        let clamped = min(max(x, 0), 1)
        let t = parameter(for: clamped)
        let dx = curveDX(t), dy = curveDY(t)
        return dx == 0 && dy == 0 ? 0 : dy / dx
    }
}

/// Chromium's mouse-wheel scroll animation, as shipped by Chrome and Edge on Windows.
/// One notch is 100 DIP for the default three lines; the curve is CSS ease-in-out
/// `cubic-bezier(0.42, 0, 0.58, 1)`, lasting 200 ms up to 120 pt and 100 ms from 480 pt.
enum ChromiumScroll {
    static let pointsPerLine = 100.0 / 3.0
    static let epsilon = 0.01

    static func distance(lines: Int) -> Double {
        Double(min(max(lines, 1), 10)) * pointsPerLine
    }

    /// 200 ms for 120 pt, 100 ms at 480 pt, linear in between; clamped to [100, 200] ms.
    static func duration(forDistance distance: Double) -> Double {
        min(max(14 - abs(distance) / 60, 6), 12) / 60
    }

    /// `cubic-bezier(0.42, 0.42 * slope, 0.58, 1)`. A non-zero slope preserves velocity when a
    /// new notch arrives during an active animation.
    static func ease(slope: Double = 0) -> CubicBezierEase {
        let s = min(max(slope, -1000), 1000)
        return CubicBezierEase(x1: 0.42, y1: 0.42 * s, x2: 0.58, y2: 1)
    }
}

/// One axis of the scroll trajectory in points. Value type, so deterministic unit tests can
/// replay notches without a display link.
struct WheelAnimation: Equatable, Sendable {
    private(set) var startPosition = 0.0
    private(set) var target = 0.0
    private(set) var startTime = 0.0
    private(set) var duration = 0.0
    private(set) var ease = ChromiumScroll.ease()

    init(position: Double = 0) {
        startPosition = position
        target = position
    }

    func position(at time: Double) -> Double {
        guard duration > 0 else { return target }
        let x = (time - startTime) / duration
        if x >= 1 { return target }
        if x <= 0 { return startPosition }
        return startPosition + (target - startPosition) * ease.value(at: x)
    }

    func velocity(at time: Double) -> Double {
        guard duration > 0 else { return 0 }
        let x = (time - startTime) / duration
        if x >= 1 { return 0 }
        let cx = max(0, x)
        return ease.slope(at: cx) * (target - startPosition) / duration
    }

    func isFinished(at time: Double) -> Bool {
        duration <= 0 || time >= startTime + duration - 1e-9
    }

    /// Adds a wheel notch at `time`. Mirrors Chromium's ScrollOffsetAnimationCurve::UpdateTarget:
    /// accumulate the target, cap duration when already moving toward it, preserve velocity via
    /// the first Bézier control point, and jump when the remaining duration is under 10 ms.
    mutating func notch(at time: Double, distance: Double) {
        guard distance != 0 else { return }
        if time >= startTime + duration - 1e-9 {
            startPosition = target
            target += distance
            startTime = time
            duration = ChromiumScroll.duration(forDistance: distance)
            ease = ChromiumScroll.ease()
            return
        }

        let newTarget = target + distance
        let currentPosition = position(at: time)
        let currentVelocity = velocity(at: time)
        let delta = newTarget - currentPosition

        if abs(delta) < ChromiumScroll.epsilon {
            target = newTarget
            duration = time - startTime
            return
        }

        var newDuration = ChromiumScroll.duration(forDistance: delta)
        if abs(currentVelocity) >= ChromiumScroll.epsilon {
            let velocityBound = (delta / currentVelocity) * 2.5
            if velocityBound >= 0 {
                newDuration = min(newDuration, velocityBound)
            }
        }

        if newDuration < ChromiumScroll.epsilon {
            target = newTarget
            duration = time - startTime
            return
        }

        ease = ChromiumScroll.ease(slope: currentVelocity * newDuration / delta)
        startPosition = currentPosition
        target = newTarget
        startTime = time
        duration = newDuration
    }

    /// No animation, just move the endpoint. Used for Windows animations-off mode.
    mutating func jump(at time: Double, distance: Double) {
        target += distance
        startPosition = target
        startTime = time
        duration = 0
        ease = ChromiumScroll.ease()
    }
}

/// Converts the animation position into whole-point deltas, preserving the sub-point remainder.
struct WheelAxis: Equatable, Sendable {
    var animation = WheelAnimation()
    private(set) var posted = 0.0

    mutating func step(at time: Double) -> Int32 {
        let delta = (animation.position(at: time) - posted).rounded()
        guard delta != 0 else { return 0 }
        posted += delta
        return Int32(min(max(delta, -1_000_000), 1_000_000))
    }

    mutating func reset() {
        animation = WheelAnimation()
        posted = 0
    }
}
