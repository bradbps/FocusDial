#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputICNSPath = CommandLine.arguments[1]
let tempDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("FocusDialIcon-\(UUID().uuidString)", isDirectory: true)
let iconsetURL = tempDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)

try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tempDir) }

func renderIconPNG(pixelSize: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        return nil
    }

    rep.size = NSSize(width: pixelSize, height: pixelSize)
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context

    let s = CGFloat(pixelSize)
    let cg = context.cgContext
    cg.clear(CGRect(x: 0, y: 0, width: s, height: s))

    // Outer macOS squircle housing
    let inset = s * 0.08
    let outerRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = outerRect.width * 0.225
    let housingPath = NSBezierPath(roundedRect: outerRect, xRadius: cornerRadius, yRadius: cornerRadius)

    let housingGrad = NSGradient(
        colors: [
            NSColor(calibratedRed: 0.16, green: 0.16, blue: 0.18, alpha: 1.0),
            NSColor(calibratedRed: 0.09, green: 0.09, blue: 0.11, alpha: 1.0)
        ]
    )
    housingGrad?.draw(in: housingPath, angle: -90)

    NSColor.white.withAlphaComponent(0.14).setStroke()
    housingPath.lineWidth = max(1.0, s * 0.01)
    housingPath.stroke()

    // Recessed circular dial face
    let center = NSPoint(x: s / 2.0, y: s / 2.0)
    let dialRadius = s * 0.31
    let dialRect = NSRect(
        x: center.x - dialRadius,
        y: center.y - dialRadius,
        width: dialRadius * 2,
        height: dialRadius * 2
    )
    let dialPath = NSBezierPath(ovalIn: dialRect)
    NSColor(calibratedRed: 0.05, green: 0.05, blue: 0.06, alpha: 1.0).setFill()
    dialPath.fill()

    // Metallic bevel ring
    let ringPath = NSBezierPath(ovalIn: dialRect.insetBy(dx: s * 0.015, dy: s * 0.015))
    NSColor(calibratedRed: 0.72, green: 0.74, blue: 0.78, alpha: 0.24).setStroke()
    ringPath.lineWidth = max(1.0, s * 0.014)
    ringPath.stroke()

    // Precision dial tick marks around circumference
    let tickCount = 24
    for i in 0..<tickCount {
        let angle = CGFloat(i) * (2.0 * .pi / CGFloat(tickCount))
        let isMajor = (i % 6) == 0
        let rOuter = dialRadius * 0.86
        let rInner = dialRadius * (isMajor ? 0.68 : 0.76)

        let p1 = NSPoint(x: center.x + cos(angle) * rInner, y: center.y + sin(angle) * rInner)
        let p2 = NSPoint(x: center.x + cos(angle) * rOuter, y: center.y + sin(angle) * rOuter)

        let tick = NSBezierPath()
        tick.move(to: p1)
        tick.line(to: p2)
        tick.lineWidth = max(1.0, s * (isMajor ? 0.018 : 0.010))
        tick.lineCapStyle = .round
        NSColor.white.withAlphaComponent(isMajor ? 0.78 : 0.34).setStroke()
        tick.stroke()
    }

    // Amber focus arc (75% sweep clockwise from 12 o'clock)
    let amber = NSColor(calibratedRed: 0.96, green: 0.65, blue: 0.14, alpha: 1.0)
    let arcPath = NSBezierPath()
    arcPath.appendArc(
        withCenter: center,
        radius: dialRadius * 0.50,
        startAngle: 90,
        endAngle: -165,
        clockwise: true
    )
    arcPath.lineWidth = max(1.5, s * 0.036)
    arcPath.lineCapStyle = .round
    amber.setStroke()
    arcPath.stroke()

    // Amber pointer needle pointing straight up (12 o'clock)
    let needle = NSBezierPath()
    needle.move(to: center)
    needle.line(to: NSPoint(x: center.x, y: center.y + dialRadius * 0.84))
    needle.lineWidth = max(1.5, s * 0.024)
    needle.lineCapStyle = .round
    amber.setStroke()
    needle.stroke()

    // Center metallic spindle cap
    let capRadius = s * 0.042
    let capPath = NSBezierPath(ovalIn: NSRect(
        x: center.x - capRadius,
        y: center.y - capRadius,
        width: capRadius * 2,
        height: capRadius * 2
    ))
    NSColor(calibratedRed: 0.90, green: 0.91, blue: 0.93, alpha: 1.0).setFill()
    capPath.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(name: String, px: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for spec in specs {
    guard let png = renderIconPNG(pixelSize: spec.px) else {
        fputs("Failed to render \(spec.name)\n", stderr)
        exit(1)
    }
    try png.write(to: iconsetURL.appendingPathComponent(spec.name))
}

let outDir = URL(fileURLWithPath: outputICNSPath).deletingLastPathComponent()
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetURL.path, "-o", outputICNSPath]
try process.run()
process.waitUntilExit()

if process.terminationStatus != 0 {
    fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
    exit(process.terminationStatus)
}

print("Generated AppIcon.icns at \(outputICNSPath)")
