// Generates the app icon at any size, straight from the design tokens.
//
// The mark is the design system's own app mark, promoted to an icon: an amber
// gradient squircle, the diagonal glass hatch that runs through every artwork
// surface in the UI, a dark play triangle in the on-amber colour, and a white
// sheen for the glass-pane idea behind the interface.
//
// The system's cyan is deliberately absent: over amber it mixes to olive at
// every alpha worth using. Cyan stays a screen-only signal colour.
//
// Usage: swift make_icon.swift <size> <output.png> [--inset <fraction>]
//
// CoreGraphics is used rather than an SVG toolchain so the repo needs no
// image dependencies to regenerate its icons.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Arguments

let args = CommandLine.arguments
guard args.count >= 3, let size = Int(args[1]) else {
    FileHandle.standardError.write(
        "usage: make_icon.swift <size> <output.png> [--inset <fraction>]\n".data(using: .utf8)!
    )
    exit(1)
}
let outputPath = args[2]

// macOS icons are not full-bleed: the system expects transparent margin.
var inset: CGFloat = 0
if let flag = args.firstIndex(of: "--inset"), args.count > flag + 1 {
    inset = CGFloat(Double(args[flag + 1]) ?? 0)
}

// MARK: - Design tokens

// Slightly widened from the UI gradient: an icon is seen at 16 px and needs
// more tonal range than a 30 px chip to still read as a gradient.
let amberLight = CGColor(red: 1.0, green: 0.784, blue: 0.118, alpha: 1)  // #FFC81E
let amberDeep  = CGColor(red: 0.949, green: 0.310, blue: 0.0, alpha: 1)  // #F24F00
let onAmber    = CGColor(red: 0.086, green: 0.043, blue: 0.008, alpha: 1) // #160B02

// MARK: - Canvas

let dimension = CGFloat(size)
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

ctx.setAllowsAntialiasing(true)
ctx.interpolationQuality = .high

let margin = dimension * inset
let rect = CGRect(x: margin, y: margin,
                  width: dimension - margin * 2,
                  height: dimension - margin * 2)

// Apple's squircle is close to a 22.5% corner radius on the icon body.
let radius = rect.width * 0.225
let body = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

// MARK: - Amber body

ctx.saveGState()
ctx.addPath(body)
ctx.clip()

let gradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [amberLight, amberDeep] as CFArray,
    locations: [0, 1]
)!
// 140° in CSS terms: light at the top-left, deep at the bottom-right.
ctx.drawLinearGradient(
    gradient,
    start: CGPoint(x: rect.minX, y: rect.maxY),
    end: CGPoint(x: rect.maxX, y: rect.minY),
    options: []
)

// The design's repeating diagonal hairline hatch, at icon scale.
let hatchSpacing = rect.width / 14
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.055))
ctx.setLineWidth(max(1, rect.width / 110))
var offset = -rect.height
while offset < rect.width + rect.height {
    ctx.move(to: CGPoint(x: rect.minX + offset, y: rect.minY))
    ctx.addLine(to: CGPoint(x: rect.minX + offset + rect.height * 0.55, y: rect.maxY))
    offset += hatchSpacing
}
ctx.strokePath()

// Glass sheen across the upper-left corner.
// Deliberately white rather than cyan: cyan over amber muddies to olive.
let glint = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.30),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0),
    ] as CFArray,
    locations: [0, 1]
)!
ctx.saveGState()
let glintPath = CGMutablePath()
glintPath.move(to: CGPoint(x: rect.minX, y: rect.maxY))
glintPath.addLine(to: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.maxY))
glintPath.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - rect.height * 0.62))
glintPath.closeSubpath()
ctx.addPath(glintPath)
ctx.clip()
ctx.drawRadialGradient(
    glint,
    startCenter: CGPoint(x: rect.minX, y: rect.maxY), startRadius: 0,
    endCenter: CGPoint(x: rect.minX, y: rect.maxY), endRadius: rect.width * 0.72,
    options: []
)
ctx.restoreGState()

// Top inner highlight, matching `inset 0 1px 0 rgba(255,255,255,.4)`.
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.30))
ctx.fill(CGRect(x: rect.minX + radius * 0.6,
                y: rect.maxY - max(1, rect.height / 150),
                width: rect.width - radius * 1.2,
                height: max(1, rect.height / 150)))

ctx.restoreGState()

// MARK: - Play mark

// An equilateral-ish play triangle with rounded joins, optically centred:
// the visual centre of a triangle sits left of its bounding box centre.
let playWidth = rect.width * 0.30
let playHeight = playWidth * 1.13
let playCenter = CGPoint(x: rect.midX + playWidth * 0.10, y: rect.midY)

let play = CGMutablePath()
play.move(to: CGPoint(x: playCenter.x - playWidth * 0.42, y: playCenter.y + playHeight / 2))
play.addLine(to: CGPoint(x: playCenter.x + playWidth * 0.58, y: playCenter.y))
play.addLine(to: CGPoint(x: playCenter.x - playWidth * 0.42, y: playCenter.y - playHeight / 2))
play.closeSubpath()

// Soft shadow under the mark so it reads on the bright amber.
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -rect.height * 0.012),
    blur: rect.width * 0.05,
    color: CGColor(red: 0.35, green: 0.12, blue: 0, alpha: 0.45)
)
ctx.setFillColor(onAmber)
ctx.setLineJoin(.round)
ctx.setLineWidth(rect.width * 0.055)
ctx.addPath(play)
ctx.strokePath()
ctx.addPath(play)
ctx.fillPath()
ctx.restoreGState()

// MARK: - Write

guard let image = ctx.makeImage() else { exit(1) }
let url = URL(fileURLWithPath: outputPath)
guard let destination = CGImageDestinationCreateWithURL(
    url as CFURL, UTType.png.identifier as CFString, 1, nil
) else { exit(1) }
CGImageDestinationAddImage(destination, image, nil)
if !CGImageDestinationFinalize(destination) { exit(1) }
