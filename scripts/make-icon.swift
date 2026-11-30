// Draws the Kafel logo: a rounded square with 4 tiles, one lit (the quarter the window will fill).
// The one source for the app icon and the README logo.
//
// Usage: swift scripts/make-icon.swift <folder>
// Writes <folder>/AppIcon.icns and <folder>/logo.png (512 px).
import AppKit

let folder = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "assets"

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// Draws the logo on a 1024 × 1024 canvas, scaled to `pixels`.
func draw(pixels: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let cg = NSGraphicsContext.current!.cgContext
    let scale = CGFloat(pixels) / 1024
    cg.scaleBy(x: scale, y: scale)

    // The body: the macOS icon grid's rounded square (824 of 1024), with a soft shadow below.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 28 * scale, color: color(0x000000, 0.35).cgColor)
    color(0x2A2F8F).setFill()
    bodyPath.fill()
    cg.restoreGState()
    NSGradient(starting: color(0x4F5BEA), ending: color(0x1E2370))!.draw(in: bodyPath, angle: -90)
    // A faint light from the top.
    cg.saveGState()
    bodyPath.addClip()
    NSGradient(starting: color(0xFFFFFF, 0.16), ending: color(0xFFFFFF, 0))!
        .draw(in: CGRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    cg.restoreGState()

    // The 4 tiles. The top-right one is lit.
    let grid = body.insetBy(dx: 128, dy: 128)
    let gap: CGFloat = 44
    let side = (grid.width - gap) / 2
    for row in 0..<2 {
        for column in 0..<2 {
            let tile = CGRect(x: grid.minX + CGFloat(column) * (side + gap), y: grid.minY + CGFloat(row) * (side + gap),
                              width: side, height: side)
            let path = NSBezierPath(roundedRect: tile, xRadius: 46, yRadius: 46)
            let lit = row == 1 && column == 1
            cg.saveGState()
            if lit {
                cg.setShadow(offset: .zero, blur: 60 * scale, color: color(0xFFB340, 0.75).cgColor)
                color(0xFFB340).setFill()
                path.fill()
                cg.restoreGState()
                NSGradient(starting: color(0xFFD27A), ending: color(0xFF8A1F))!.draw(in: path, angle: -90)
            } else {
                cg.setShadow(offset: CGSize(width: 0, height: -6 * scale), blur: 14 * scale, color: color(0x000000, 0.25).cgColor)
                color(0xFFFFFF, 0.92).setFill()
                path.fill()
                cg.restoreGState()
                NSGradient(starting: color(0xFFFFFF, 0.95), ending: color(0xDCE0FF, 0.9))!.draw(in: path, angle: -90)
            }
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func write(_ rep: NSBitmapImageRep, to path: String) {
    guard let png = rep.representation(using: .png, properties: [:]),
          FileManager.default.createFile(atPath: path, contents: png) else {
        fatalError("cannot write \(path)")
    }
}

let fm = FileManager.default
try fm.createDirectory(atPath: folder, withIntermediateDirectories: true)
let iconset = (NSTemporaryDirectory() as NSString).appendingPathComponent("Kafel-\(getpid()).iconset")
try fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(atPath: iconset) }
for points in [16, 32, 128, 256, 512] {
    write(draw(pixels: points), to: "\(iconset)/icon_\(points)x\(points).png")
    write(draw(pixels: points * 2), to: "\(iconset)/icon_\(points)x\(points)@2x.png")
}
write(draw(pixels: 512), to: "\(folder)/logo.png")

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset, "-o", "\(folder)/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote \(folder)/AppIcon.icns and \(folder)/logo.png")
