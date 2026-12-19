// Disegna Resources/Icon/AppIcon-1024.png: squircle ambra con una goccia bianca e una freccia verso il basso,
// la goccia che esce dalla spina. Uso: swift tools/render-icon.swift Resources/Icon/AppIcon-1024.png

import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon-1024.png"
let size: CGFloat = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// Griglia delle icone macOS: corpo 824 x 824 centrato, angoli ~185.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let squircle = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

// Ombra leggera sotto il corpo.
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = color(0x000000, 0.28)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
color(0xE38A12).setFill()
squircle.fill()
NSGraphicsContext.restoreGraphicsState()

// Sfumatura ambra: chiara in alto, profonda in basso.
NSGradient(colors: [color(0xFFC24D), color(0xF09A1C), color(0xC96A08)], atLocations: [0, 0.5, 1],
           colorSpace: .sRGB)!.draw(in: squircle, angle: -90)

// Riflesso morbido in alto, come la schiuma.
NSGraphicsContext.saveGraphicsState()
squircle.addClip()
let foam = NSBezierPath(ovalIn: NSRect(x: 40, y: 640, width: 944, height: 520))
NSGradient(colors: [color(0xFFFFFF, 0.30), color(0xFFFFFF, 0)])!.draw(in: foam, angle: -90)
NSGraphicsContext.restoreGraphicsState()

// La goccia: punta in alto, pancia rotonda in basso.
let cx: CGFloat = 512
let r: CGFloat = 210
let cy: CGFloat = 420
let tipY: CGFloat = 820
let drop = NSBezierPath()
drop.move(to: NSPoint(x: cx, y: tipY))
drop.curve(to: NSPoint(x: cx + r, y: cy), controlPoint1: NSPoint(x: cx + 40, y: tipY - 120),
           controlPoint2: NSPoint(x: cx + r, y: cy + 170))
drop.appendArc(withCenter: NSPoint(x: cx, y: cy), radius: r, startAngle: 0, endAngle: 180, clockwise: true)
drop.curve(to: NSPoint(x: cx, y: tipY), controlPoint1: NSPoint(x: cx - r, y: cy + 170),
           controlPoint2: NSPoint(x: cx - 40, y: tipY - 120))
drop.close()

NSGraphicsContext.saveGraphicsState()
let dropShadow = NSShadow()
dropShadow.shadowColor = color(0x7A3A00, 0.35)
dropShadow.shadowBlurRadius = 24
dropShadow.shadowOffset = NSSize(width: 0, height: -12)
dropShadow.set()
color(0xFFFFFF).setFill()
drop.fill()
NSGraphicsContext.restoreGraphicsState()

// Freccia ambra dentro la goccia.
let arrow = NSBezierPath()
arrow.lineWidth = 46
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
arrow.move(to: NSPoint(x: cx, y: 560))
arrow.line(to: NSPoint(x: cx, y: 330))
arrow.move(to: NSPoint(x: cx - 95, y: 425))
arrow.line(to: NSPoint(x: cx, y: 330))
arrow.line(to: NSPoint(x: cx + 95, y: 425))
color(0xE07F0A).setStroke()
arrow.stroke()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Icona: \(out)")
