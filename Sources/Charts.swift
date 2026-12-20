import SwiftUI

// MARK: - Pointer gain chart

struct CurveChartMetrics {
    let size: CGSize
    let settings: PointerSettings
    let yMax: Double

    static let maxCounts = WindowsPointerModel.maxChartCounts

    var plot: CGRect {
        CGRect(x: 48, y: 26, width: max(20, size.width - 48 - 18), height: max(20, size.height - 26 - 38))
    }

    func x(forCounts counts: Double) -> CGFloat {
        let f = sqrt(min(max(counts, 0), Self.maxCounts) / Self.maxCounts)
        return plot.minX + CGFloat(f) * plot.width
    }

    func y(forGain gain: Double) -> CGFloat {
        let f = min(max(gain, 0), yMax) / yMax
        return plot.maxY - CGFloat(f) * plot.height
    }

    func counts(atX x: CGFloat) -> Double {
        let f = min(max((x - plot.minX) / plot.width, 0), 1)
        return max(0.5, Self.maxCounts * Double(f * f))
    }

    func gain(atCounts counts: Double) -> Double {
        WindowsPointerModel.gain(counts: counts, settings: settings)
    }

    static func niceMaximum(forHighGain high: Double) -> Double {
        let target = max(1.25, high * 1.1 + 0.1)
        let choices: [Double] = [1.25, 1.5, 2, 2.5, 3, 3.5, 4, 5, 6, 8, 10, 12, 16]
        return choices.first(where: { $0 >= target }) ?? (ceil(target / 2) * 2)
    }
}

struct CurveGraphView: View {
    let settings: PointerSettings
    var showsProbe = false
    @Binding var probeCounts: Double

    private var yMax: Double {
        CurveChartMetrics.niceMaximum(
            forHighGain: WindowsPointerModel.highGain(settings, at: CurveChartMetrics.maxCounts))
    }

    var body: some View {
        GeometryReader { geo in
            let metrics = CurveChartMetrics(size: geo.size, settings: settings, yMax: yMax)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    drawChart(context: &context, metrics: metrics)
                }
                if showsProbe {
                    probeOverlay(metrics: metrics)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard showsProbe else { return }
                        probeCounts = metrics.counts(atX: value.location.x)
                    })
        }
    }

    private func drawChart(context: inout GraphicsContext, metrics m: CurveChartMetrics) {
        let plot = m.plot
        let gridColor = Theme.ink.opacity(0.065)
        let axisColor = Theme.faint.opacity(0.75)

        context.fill(
            Path(roundedRect: plot.insetBy(dx: -2, dy: -2), cornerRadius: 10),
            with: .color(Theme.ink.opacity(0.018)))

        // Horizontal grid + gain labels.
        for i in 0...4 {
            let value = m.yMax * Double(i) / 4
            let y = m.y(forGain: value)
            var line = Path()
            line.move(to: CGPoint(x: plot.minX, y: y))
            line.addLine(to: CGPoint(x: plot.maxX, y: y))
            context.stroke(line, with: .color(gridColor), lineWidth: 1)
            let label = i == 0 ? "0" : String(format: "%.1f×", value)
            context.draw(
                Text(label)
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.faint),
                at: CGPoint(x: plot.minX - 8, y: y),
                anchor: .trailing)
        }

        // Vertical grid at the interesting knees (chosen so labels do not collide).
        for tick in [4.0, 16.0, 40.0, 140.0] {
            let x = m.x(forCounts: tick)
            var line = Path()
            line.move(to: CGPoint(x: x, y: plot.minY))
            line.addLine(to: CGPoint(x: x, y: plot.maxY))
            context.stroke(line, with: .color(gridColor), lineWidth: 1)
        }
        for tick in [0.0, 4.0, 16.0, 40.0, 140.0] {
            let x = m.x(forCounts: tick)
            context.draw(
                Text(tick == 0 ? "0" : "\(Int(tick))")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.faint),
                at: CGPoint(x: x, y: plot.maxY + 9),
                anchor: .top)
        }
        context.draw(
            Text("每报告 counts")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.faint),
            at: CGPoint(x: plot.maxX, y: plot.maxY + 25),
            anchor: .trailing)
        context.draw(
            Text("增益 ×")
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.faint),
            at: CGPoint(x: plot.minX, y: plot.minY - 13),
            anchor: .leading)

        // 1:1 reference.
        if 1.0 <= m.yMax {
            let oneY = m.y(forGain: 1.0)
            var baseline = Path()
            baseline.move(to: CGPoint(x: plot.minX, y: oneY))
            baseline.addLine(to: CGPoint(x: plot.maxX, y: oneY))
            context.stroke(
                baseline,
                with: .color(Theme.faint.opacity(0.85)),
                style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
            context.draw(
                Text("1:1 原始输入")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.faint),
                at: CGPoint(x: plot.maxX - 3, y: oneY - 6),
                anchor: .bottomTrailing)
        }

        // Gain curve. Sampling in screen space (counts = max * f²) gives an even stroke on the
        // square-root count axis while evaluating the real Windows transfer function at every point.
        let samples = 220
        var curve = Path()
        for i in 0...samples {
            let f = Double(i) / Double(samples)
            let counts = max(0.01, CurveChartMetrics.maxCounts * f * f)
            let gain = m.gain(atCounts: counts)
            let point = CGPoint(x: m.x(forCounts: counts), y: m.y(forGain: gain))
            if i == 0 { curve.move(to: point) } else { curve.addLine(to: point) }
        }
        var area = curve
        area.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
        area.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
        area.closeSubpath()
        context.fill(
            area,
            with: .linearGradient(
                Gradient(colors: [Theme.accent.opacity(0.23), Theme.accent.opacity(0.015)]),
                startPoint: CGPoint(x: plot.midX, y: plot.minY),
                endPoint: CGPoint(x: plot.midX, y: plot.maxY)))
        context.stroke(
            curve,
            with: .linearGradient(
                Gradient(colors: [Theme.accent, Theme.violet, Theme.accentBright]),
                startPoint: CGPoint(x: plot.minX, y: plot.maxY),
                endPoint: CGPoint(x: plot.maxX, y: plot.minY)),
            style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))

        // Axis lines.
        var xAxis = Path()
        xAxis.move(to: CGPoint(x: plot.minX, y: plot.maxY))
        xAxis.addLine(to: CGPoint(x: plot.maxX + 2, y: plot.maxY))
        context.stroke(xAxis, with: .color(axisColor), lineWidth: 1)

        if showsProbe {
            let px = m.x(forCounts: probeCounts)
            let gain = m.gain(atCounts: probeCounts)
            let py = m.y(forGain: gain)
            var probeLine = Path()
            probeLine.move(to: CGPoint(x: px, y: plot.minY))
            probeLine.addLine(to: CGPoint(x: px, y: plot.maxY))
            context.stroke(
                probeLine,
                with: .color(Theme.accent.opacity(0.35)),
                style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
            context.fill(Path(ellipseIn: CGRect(x: px - 8, y: py - 8, width: 16, height: 16)), with: .color(Theme.lime))
            context.fill(Path(ellipseIn: CGRect(x: px - 4, y: py - 4, width: 8, height: 8)), with: .color(Theme.accent))
            context.stroke(
                Path(ellipseIn: CGRect(x: px - 8, y: py - 8, width: 16, height: 16)),
                with: .color(Color.white.opacity(0.9)), lineWidth: 1.5)
        }
    }

    @ViewBuilder
    private func probeOverlay(metrics m: CurveChartMetrics) -> some View {
        let gain = m.gain(atCounts: probeCounts)
        let points = probeCounts * gain
        let rawLabel = probeCounts < 2
            ? String(format: "%.1f", probeCounts)
            : "\(Int(probeCounts.rounded()))"
        let tipX = min(max(m.x(forCounts: probeCounts), m.plot.minX + 74), m.plot.maxX - 74)
        let tipY = m.plot.minY + 26
        VStack(alignment: .leading, spacing: 2) {
            Text("\(rawLabel) counts / 报告")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.68))
            Text(String(format: "×%.2f  ·  %.1f pt", gain, points))
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(width: 148, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.ink.opacity(0.94)))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
        .position(x: tipX, y: tipY)
        .allowsHitTesting(false)
    }
}

// MARK: - Chromium easing curve

struct EaseCurveView: View {
    let ease: CubicBezierEase
    var lineColor: Color = Theme.accent

    var body: some View {
        Canvas { context, size in
            let plot = CGRect(x: 12, y: 8, width: max(10, size.width - 24), height: max(10, size.height - 24))
            for i in 0...2 {
                let y = plot.minY + plot.height * CGFloat(i) / 2
                var line = Path()
                line.move(to: CGPoint(x: plot.minX, y: y))
                line.addLine(to: CGPoint(x: plot.maxX, y: y))
                context.stroke(line, with: .color(Theme.ink.opacity(0.07)), lineWidth: 1)
            }
            var path = Path()
            for i in 0...80 {
                let x = Double(i) / 80
                let point = CGPoint(
                    x: plot.minX + CGFloat(x) * plot.width,
                    y: plot.maxY - CGFloat(ease.value(at: x)) * plot.height)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            var area = path
            area.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
            area.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
            area.closeSubpath()
            context.fill(
                area,
                with: .linearGradient(
                    Gradient(colors: [lineColor.opacity(0.18), lineColor.opacity(0.01)]),
                    startPoint: CGPoint(x: plot.midX, y: plot.minY),
                    endPoint: CGPoint(x: plot.midX, y: plot.maxY)))
            context.stroke(path, with: .color(lineColor), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: plot.maxX - 3.5, y: plot.minY - 3.5, width: 7, height: 7)), with: .color(lineColor))
            context.fill(Path(ellipseIn: CGRect(x: plot.minX - 3.5, y: plot.maxY - 3.5, width: 7, height: 7)), with: .color(Theme.faint))
        }
    }
}

// MARK: - Hero art

struct HeroCurveArt: View {
    let settings: PointerSettings

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(x: 18, y: 18, width: size.width - 36, height: size.height - 36)
            let gridColor = Color.white.opacity(0.075)
            for i in 0...5 {
                let x = rect.minX + rect.width * CGFloat(i) / 5
                var v = Path()
                v.move(to: CGPoint(x: x, y: rect.minY))
                v.addLine(to: CGPoint(x: x, y: rect.maxY))
                context.stroke(v, with: .color(gridColor), lineWidth: 1)
            }
            for i in 0...4 {
                let y = rect.minY + rect.height * CGFloat(i) / 4
                var h = Path()
                h.move(to: CGPoint(x: rect.minX, y: y))
                h.addLine(to: CGPoint(x: rect.maxX, y: y))
                context.stroke(h, with: .color(gridColor), lineWidth: 1)
            }

            let high = WindowsPointerModel.highGain(settings, at: 140)
            let low = WindowsPointerModel.lowGain(settings)
            let top = max(high, low) * 1.06
            let bottom = min(low, high) * 0.55
            func gainY(_ gain: Double) -> CGFloat {
                let f = (gain - bottom) / max(0.0001, top - bottom)
                return rect.maxY - CGFloat(min(max(f, 0), 1)) * rect.height
            }
            var path = Path()
            for i in 0...120 {
                let f = Double(i) / 120
                let counts = max(0.01, 140 * f * f)
                let x = rect.minX + CGFloat(f) * rect.width
                let y = gainY(WindowsPointerModel.gain(counts: counts, settings: settings))
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            // Soft glow under the stroke.
            context.stroke(path, with: .color(Theme.lime.opacity(0.18)), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.65), Theme.lime, Color.white]),
                    startPoint: CGPoint(x: rect.minX, y: rect.maxY),
                    endPoint: CGPoint(x: rect.maxX, y: rect.minY)),
                style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))

            let endX = rect.maxX
            let endY = gainY(high)
            context.fill(Path(ellipseIn: CGRect(x: endX - 13, y: endY - 13, width: 26, height: 26)), with: .color(Theme.lime.opacity(0.2)))
            context.fill(Path(ellipseIn: CGRect(x: endX - 6, y: endY - 6, width: 12, height: 12)), with: .color(Theme.lime))
            context.stroke(Path(ellipseIn: CGRect(x: endX - 6, y: endY - 6, width: 12, height: 12)), with: .color(.white.opacity(0.9)), lineWidth: 1.5)
        }
    }
}
