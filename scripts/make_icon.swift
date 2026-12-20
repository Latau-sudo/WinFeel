#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Draws the WinFeel app icon at every iconset size. Usage: swift make_icon.swift <out.iconset>

let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
try? FileManager.default.removeItem(atPath: output)
try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha)
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func linearGradient(_ ctx: CGContext, _ colors: [CGColor], _ locations: [CGFloat], from: CGPoint, to: CGPoint) {
    let space = CGColorSpaceCreateDeviceRGB()
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
    ctx.drawLinearGradient(gradient, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

func drawIcon(_ ctx: CGContext) {
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    let tile = roundedRect(CGRect(x: 56, y: 56, width: 912, height: 912), 212)

    // Background gradient.
    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()
    linearGradient(
        ctx,
        [color(0x4A9BFF), color(0x155EEB), color(0x0B2D91), color(0x071B57)],
        [0, 0.38, 0.76, 1],
        from: CGPoint(x: 250, y: 970), to: CGPoint(x: 760, y: 50))

    // Soft radial glow in the upper-left corner.
    let glow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(0xFFFFFF, 0.28), color(0xFFFFFF, 0.06), color(0xFFFFFF, 0)] as CFArray,
        locations: [0, 0.45, 1])!
    ctx.drawRadialGradient(
        glow, startCenter: CGPoint(x: 300, y: 840), startRadius: 0,
        endCenter: CGPoint(x: 300, y: 840), endRadius: 560, options: [])

    // Lime glow near the lower right.
    let limeGlow = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [color(0xC9F65B, 0.24), color(0xC9F65B, 0)] as CFArray,
        locations: [0, 1])!
    ctx.drawRadialGradient(
        limeGlow, startCenter: CGPoint(x: 850, y: 160), startRadius: 0,
        endCenter: CGPoint(x: 850, y: 160), endRadius: 360, options: [])
    ctx.restoreGState()

    // Faint inner border.
    ctx.addPath(tile)
    ctx.setStrokeColor(color(0xFFFFFF, 0.24))
    ctx.setLineWidth(7)
    ctx.strokePath()

    // Motion lines on the left.
    let lines: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (160, 688, 130, 0.5), (142, 618, 170, 0.72), (168, 548, 110, 0.42),
    ]
    for (x, y, length, alpha) in lines {
        let path = CGPath(roundedRect: CGRect(x: x, y: y, width: length, height: 24), cornerWidth: 12, cornerHeight: 12, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(color(0xFFFFFF, alpha))
        ctx.fillPath()
    }

    // Mouse body with a soft drop shadow.
    let bodyRect = CGRect(x: 364, y: 206, width: 304, height: 524)
    let body = roundedRect(bodyRect, 152)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -22), blur: 42, color: color(0x03113D, 0.42))
    ctx.addPath(body)
    ctx.setFillColor(color(0xF7FAFF))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(body)
    ctx.clip()
    linearGradient(
        ctx, [color(0xFFFFFF), color(0xE8F0FF), color(0xCCDCFF)], [0, 0.55, 1],
        from: CGPoint(x: 420, y: 740), to: CGPoint(x: 640, y: 210))

    // Subtle right-side inset shading.
    linearGradient(
        ctx, [color(0x1754D6, 0), color(0x1754D6, 0.14)], [0, 1],
        from: CGPoint(x: 530, y: 470), to: CGPoint(x: 668, y: 470))
    ctx.restoreGState()

    // Top split.
    let split = CGMutablePath()
    split.move(to: CGPoint(x: 516, y: 730))
    split.addLine(to: CGPoint(x: 516, y: 548))
    ctx.addPath(split)
    ctx.setStrokeColor(color(0x1648C4))
    ctx.setLineWidth(17)
    ctx.setLineCap(.round)
    ctx.strokePath()

    // Lime wheel.
    let wheelRect = CGRect(x: 482, y: 586, width: 68, height: 116)
    let wheel = roundedRect(wheelRect, 34)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 12, color: color(0x06194A, 0.25))
    ctx.addPath(wheel)
    ctx.setFillColor(color(0xC9F65B))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(wheel)
    ctx.setStrokeColor(color(0x0C3EAF))
    ctx.setLineWidth(9)
    ctx.strokePath()
    let wheelLine = CGMutablePath()
    wheelLine.move(to: CGPoint(x: 516, y: 664))
    wheelLine.addLine(to: CGPoint(x: 516, y: 640))
    ctx.addPath(wheelLine)
    ctx.setStrokeColor(color(0x0C3EAF, 0.55))
    ctx.setLineWidth(8)
    ctx.setLineCap(.round)
    ctx.strokePath()

    // Four-pane Windows-inspired mark, top right.
    let pane = CGSize(width: 50, height: 50)
    let gap: CGFloat = 12
    let originX: CGFloat = 716
    let originY: CGFloat = 706
    for row in 0..<2 {
        for col in 0..<2 {
            let rect = CGRect(
                x: originX + CGFloat(col) * (pane.width + gap),
                y: originY + CGFloat(row) * (pane.height + gap),
                width: pane.width, height: pane.height)
            ctx.addPath(roundedRect(rect, 9))
            ctx.setFillColor(color(0xFFFFFF, row == 0 ? 0.95 : 0.82))
            ctx.fillPath()
        }
    }

    // Small lime status dot near the lower right of the mouse.
    let dot = CGRect(x: 652, y: 256, width: 54, height: 54)
    ctx.addPath(CGPath(ellipseIn: dot, transform: nil))
    ctx.setFillColor(color(0xC9F65B))
    ctx.fillPath()
    ctx.addPath(CGPath(ellipseIn: dot, transform: nil))
    ctx.setStrokeColor(color(0x0B2D91))
    ctx.setLineWidth(10)
    ctx.strokePath()
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

for (name, px) in entries {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: rep) else {
        fatalError("Could not create bitmap for \(name)")
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.clear(CGRect(x: 0, y: 0, width: px, height: px))
    context.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
    drawIcon(context.cgContext)
    context.cgContext.flush()
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Could not encode \(name)")
    }
    try data.write(to: URL(fileURLWithPath: output).appendingPathComponent(name))
}

print("Wrote \(entries.count) icon images to \(output)")
