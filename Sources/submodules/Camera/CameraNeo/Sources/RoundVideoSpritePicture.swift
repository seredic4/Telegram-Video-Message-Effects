import Foundation
import CoreGraphics

/// The pictures the scenes are made of. Drawn once, at a size that holds in the recorded frame, and kept.
enum RoundVideoSpritePicture: Hashable {
    case artwork(RoundVideoMask)
    /// A band of light over the mask's picture, at one of `shineSteps` places.
    case shine(RoundVideoMask, Int)
    case tint(UInt32)
    case glint(UInt32)
    case glow(UInt32)
    case snowflake
    case rainbowBlock
    case pixelPlus(Int)
    case heart
    case shades
    case freckle
    case tonCoin
    case goldStar
    case butterflyWing(warm: Bool)
    case butterflyBody
    case bolt(variant: Int, cold: Bool)
    case whiskers
    case catNose
    case starfield
    case orbitRing
    case planet(Int, ringed: Bool)
    case trail(UInt32)
    case horn
    case redNose
    case neonVisor
    case haloRing
    case feather
    case hologramFace
    case scanline
    case reticle

    static let shineSteps = 14
    static let boltVariants = 8

    private static let rainbow: [UInt32] = [0xff4169, 0xff9d24, 0xffe82e, 0x46f290, 0x32cdff, 0xae65ff]

    func makeImage(artwork: (RoundVideoMask) -> CGImage?, snowflake: () -> CGImage?) -> CGImage? {
        switch self {
        case let .artwork(mask):
            return artwork(mask)
        case .snowflake:
            return snowflake()
        case let .shine(mask, step):
            guard let image = artwork(mask) else {
                return nil
            }
            return Self.draw(width: 320, units: CGSize(width: 1.0, height: 1.0)) { c in
                let x = -0.34 + 0.62 * CGFloat(step) / CGFloat(Self.shineSteps - 1)
                c.saveGState()
                c.rotate(by: 0.35)
                Self.linear(c, [(0xffffff, 0.0, 0.0), (0xffffff, 0.15, 0.25), (0xffffff, 0.75, 0.5), (0xffffff, 0.15, 0.75), (0xffffff, 0.0, 1.0)], from: CGPoint(x: x - 0.055, y: 0.0), to: CGPoint(x: x + 0.055, y: 0.0))
                c.restoreGState()
                c.setBlendMode(.destinationIn)
                c.scaleBy(x: 1.0, y: -1.0)
                c.draw(image, in: CGRect(x: -0.5, y: -0.5, width: 1.0, height: 1.0))
            }
        case let .tint(color):
            return Self.draw(width: 256, units: CGSize(width: 1.0, height: 1.0)) { c in
                Self.radial(c, [(color, 0.0, 0.0), (color, 0.05, 0.40), (color, 0.55, 0.72), (color, 1.0, 1.0)], center: .zero, radius: 0.54, extends: true)
            }
        case let .glint(color):
            return Self.draw(width: 96, units: CGSize(width: 2.7, height: 2.7)) { c in
                Self.radial(c, [(color, 0.9, 0.0), (color, 0.30, 0.35), (color, 0.0, 1.0)], center: .zero, radius: 1.35)
                c.setFillColor(Self.color(0xffffff))
                c.move(to: CGPoint(x: 0.0, y: -1.0))
                for i in 0 ..< 4 {
                    let a = CGFloat(i + 1) * .pi / 2.0
                    let b = a - .pi / 4.0
                    c.addQuadCurve(to: CGPoint(x: sin(a), y: -cos(a)), control: CGPoint(x: sin(b) * 0.09, y: -cos(b) * 0.09))
                }
                c.fillPath()
            }
        case let .glow(color):
            return Self.draw(width: 128, units: CGSize(width: 2.0, height: 2.0)) { c in
                Self.radial(c, [(color, 1.0, 0.0), (color, 0.62, 0.28), (color, 0.20, 0.62), (color, 0.0, 1.0)], center: .zero, radius: 1.0)
            }
        case .rainbowBlock:
            return Self.draw(width: 12, units: CGSize(width: 1.0, height: 6.0)) { c in
                for (i, color) in Self.rainbow.enumerated() {
                    c.setFillColor(Self.color(color))
                    c.fill(CGRect(x: -0.5, y: -3.0 + CGFloat(i), width: 1.0, height: 1.0))
                }
            }
        case let .pixelPlus(index):
            return Self.draw(width: 24, units: CGSize(width: 3.0, height: 3.0)) { c in
                c.setFillColor(Self.color(Self.rainbow[index]))
                c.fill(CGRect(x: -1.5, y: -0.5, width: 3.0, height: 1.0))
                c.fill(CGRect(x: -0.5, y: -1.5, width: 1.0, height: 3.0))
                c.setFillColor(Self.color(0xffffff, 0.8))
                c.fill(CGRect(x: -0.5, y: -0.5, width: 1.0, height: 1.0))
            }
        case .heart:
            return Self.draw(width: 144, units: CGSize(width: 3.6, height: 3.6)) { c in
                Self.radial(c, [(0xff227f, 0.55, 0.0), (0xff227f, 0.0, 1.0)], center: .zero, radius: 1.8)
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0.0, y: 0.99))
                path.addCurve(to: CGPoint(x: 0.0, y: -0.59), control1: CGPoint(x: -2.0, y: -0.28), control2: CGPoint(x: -0.73, y: -1.47))
                path.addCurve(to: CGPoint(x: 0.0, y: 0.99), control1: CGPoint(x: 0.73, y: -1.47), control2: CGPoint(x: 2.0, y: -0.28))
                Self.clipped(c, path) {
                    Self.linear(c, [(0xfff2fd, 1.0, 0.0), (0xff8bbf, 1.0, 0.25), (0xff1056, 1.0, 0.5), (0xb60844, 1.0, 0.78), (0xff77af, 1.0, 1.0)], from: CGPoint(x: -0.5, y: -1.0), to: CGPoint(x: 0.4, y: 1.0))
                }
                c.rotate(by: -0.7)
                c.setFillColor(Self.color(0xffffff, 0.85))
                c.fillEllipse(in: CGRect(x: -0.26, y: -0.795, width: 0.38, height: 0.17))
            }
        case .shades:
            return Self.draw(width: 448, units: CGSize(width: 2.8, height: 1.0)) { c in
                c.setLineCap(.round)
                c.setStrokeColor(Self.color(0x0b0b0d))
                c.setLineWidth(0.09)
                c.move(to: CGPoint(x: -0.16, y: -0.06))
                c.addQuadCurve(to: CGPoint(x: 0.16, y: -0.06), control: CGPoint(x: 0.0, y: -0.18))
                for side: CGFloat in [-1.0, 1.0] {
                    c.move(to: CGPoint(x: side * 0.96, y: -0.12))
                    c.addLine(to: CGPoint(x: side * 1.32, y: -0.20))
                }
                c.strokePath()
                for side: CGFloat in [-1.0, 1.0] {
                    // A wayfarer's lens: flat on top, round below, the outer corner raised.
                    let lens = CGMutablePath()
                    lens.move(to: CGPoint(x: side * 0.13, y: -0.24))
                    lens.addQuadCurve(to: CGPoint(x: side * 1.04, y: -0.31), control: CGPoint(x: side * 0.6, y: -0.34))
                    lens.addQuadCurve(to: CGPoint(x: side * 0.92, y: 0.20), control: CGPoint(x: side * 1.06, y: 0.0))
                    lens.addQuadCurve(to: CGPoint(x: side * 0.30, y: 0.28), control: CGPoint(x: side * 0.68, y: 0.44))
                    lens.addQuadCurve(to: CGPoint(x: side * 0.13, y: -0.24), control: CGPoint(x: side * 0.12, y: 0.10))
                    lens.closeSubpath()
                    Self.clipped(c, lens) {
                        Self.linear(c, [(0x08080c, 1.0, 0.0), (0x1e2030, 1.0, 0.55), (0x5a5f86, 1.0, 1.0)], from: CGPoint(x: 0.0, y: -0.32), to: CGPoint(x: 0.0, y: 0.40))
                        c.setFillColor(Self.color(0xffffff, 0.20))
                        c.move(to: CGPoint(x: side * 0.56 - 0.18, y: -0.5))
                        c.addLine(to: CGPoint(x: side * 0.56 + 0.06, y: -0.5))
                        c.addLine(to: CGPoint(x: side * 0.56 - 0.22, y: 0.5))
                        c.addLine(to: CGPoint(x: side * 0.56 - 0.46, y: 0.5))
                        c.fillPath()
                    }
                    c.addPath(lens)
                    c.setLineJoin(.round)
                    c.setLineWidth(0.065)
                    c.strokePath()
                }
            }
        case .freckle:
            return Self.draw(width: 24, units: CGSize(width: 2.0, height: 2.0)) { c in
                c.setFillColor(Self.color(0xfff4f8))
                c.fillEllipse(in: CGRect(x: -1.0, y: -1.0, width: 2.0, height: 2.0))
            }
        case .tonCoin:
            return Self.draw(width: 128, units: CGSize(width: 2.2, height: 2.2)) { c in
                Self.disc(c, radius: 1.0, y: 0.07) { Self.fill(c, 0x064aba) }
                Self.disc(c, radius: 1.0) {
                    Self.linear(c, [(0xf5fcff, 1.0, 0.0), (0x71e6ff, 1.0, 0.33), (0x0d65e7, 1.0, 0.66), (0x87edff, 1.0, 1.0)], from: CGPoint(x: -0.6, y: -1.0), to: CGPoint(x: 0.48, y: 1.0))
                }
                Self.disc(c, radius: 0.875) {
                    Self.linear(c, [(0x024acf, 1.0, 0.0), (0x00adff, 1.0, 0.5), (0x0144c9, 1.0, 1.0)], from: CGPoint(x: -0.6, y: -1.0), to: CGPoint(x: 0.48, y: 1.0))
                }
                c.setLineJoin(.round)
                c.setLineWidth(0.14)
                c.setStrokeColor(Self.color(0xffffff))
                c.move(to: CGPoint(x: -0.54, y: -0.38))
                c.addLine(to: CGPoint(x: 0.54, y: -0.38))
                c.addLine(to: CGPoint(x: 0.0, y: 0.56))
                c.closePath()
                c.move(to: CGPoint(x: 0.0, y: -0.38))
                c.addLine(to: CGPoint(x: 0.0, y: 0.5))
                c.strokePath()
            }
        case .goldStar:
            return Self.draw(width: 128, units: CGSize(width: 2.2, height: 2.2)) { c in
                let path = CGMutablePath()
                for i in 0 ..< 10 {
                    let a = CGFloat(i) * .pi / 5.0
                    let r: CGFloat = i % 2 == 0 ? 0.94 : 0.52
                    let point = CGPoint(x: sin(a) * r, y: -cos(a) * r + 0.05)
                    if i == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
                path.closeSubpath()
                c.setLineJoin(.round)
                c.setLineWidth(0.20)
                c.setStrokeColor(Self.color(0xd9780e))
                c.addPath(path)
                c.strokePath()
                Self.clipped(c, path) {
                    Self.linear(c, [(0xfff9b0, 1.0, 0.0), (0xffcf16, 1.0, 0.5), (0xff8a00, 1.0, 1.0)], from: CGPoint(x: -0.6, y: -1.0), to: CGPoint(x: 0.48, y: 1.0))
                }
                c.setLineWidth(0.07)
                c.setStrokeColor(Self.color(0xfffac0))
                c.addPath(path)
                c.strokePath()
                c.setFillColor(Self.color(0xffffff, 0.8))
                c.fillEllipse(in: CGRect(x: -0.36, y: -0.42, width: 0.22, height: 0.16))
            }
        case let .butterflyWing(warm):
            return Self.draw(width: 120, units: CGSize(width: 1.2, height: 2.2)) { c in
                c.translateBy(x: -0.6, y: 0.0)
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0.0, y: 0.1))
                path.addCurve(to: CGPoint(x: 1.05, y: -0.51), control1: CGPoint(x: 0.15, y: -0.52), control2: CGPoint(x: 1.26, y: -1.18))
                path.addQuadCurve(to: CGPoint(x: 0.58, y: 0.08), control: CGPoint(x: 0.97, y: -0.02))
                path.addCurve(to: CGPoint(x: 0.15, y: 0.46), control1: CGPoint(x: 1.05, y: 0.44), control2: CGPoint(x: 0.47, y: 0.97))
                path.closeSubpath()
                let colors: [UInt32] = warm ? [0x61163a, 0xfa4169, 0xffab48, 0xfff494] : [0x301878, 0x5250ff, 0x00dbfa, 0xd3ffef]
                Self.clipped(c, path) {
                    Self.linear(c, colors.enumerated().map { ($1, 1.0, CGFloat($0) / 3.0) }, from: CGPoint(x: 0.05, y: 0.0), to: CGPoint(x: 0.98, y: -0.25))
                }
                c.setLineJoin(.round)
                c.setStrokeColor(Self.color(0x130d32))
                c.setLineWidth(0.07)
                c.addPath(path)
                c.strokePath()
                c.setLineWidth(0.025)
                for (x, y) in [(0.98, -0.6), (0.91, -0.29), (0.62, 0.08), (0.63, 0.43), (0.37, 0.58)] as [(CGFloat, CGFloat)] {
                    c.move(to: CGPoint(x: 0.0, y: 0.09))
                    c.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: 0.34, y: 0.05))
                }
                c.strokePath()
                c.setFillColor(Self.color(0xfffcef))
                for (x, y) in [(0.92, -0.55), (0.87, -0.37), (0.79, -0.23), (0.65, 0.27), (0.56, 0.43)] as [(CGFloat, CGFloat)] {
                    c.fillEllipse(in: CGRect(x: x - 0.052, y: y - 0.052, width: 0.104, height: 0.104))
                }
            }
        case .butterflyBody:
            return Self.draw(width: 24, units: CGSize(width: 0.2, height: 0.9)) { c in
                c.setFillColor(Self.color(0x170f2b))
                c.fillEllipse(in: CGRect(x: -0.065, y: -0.31, width: 0.13, height: 0.74))
            }
        case let .bolt(variant, cold):
            return Self.draw(width: 320, units: CGSize(width: 2.0, height: 0.8)) { c in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: -1.0, y: 0.0))
                var branch: CGPoint?
                for j in 1 ... 18 {
                    let d = CGFloat(j) / 18.0
                    let y = (Self.random(j, variant * 13) - 0.5) * 0.34 * min(1.0, d * 3.0) + sin(d * 5.0 + CGFloat(variant)) * 0.10 * d
                    let point = CGPoint(x: -1.0 + d * 1.95, y: y)
                    path.addLine(to: point)
                    if j == 7 + variant % 5 {
                        branch = point
                    }
                }
                if let branch {
                    path.move(to: branch)
                    let side: CGFloat = variant % 2 == 0 ? 1.0 : -1.0
                    path.addLine(to: CGPoint(x: branch.x + 0.17, y: branch.y + side * 0.12))
                    path.addLine(to: CGPoint(x: branch.x + 0.30, y: branch.y + side * 0.10))
                    path.addLine(to: CGPoint(x: branch.x + 0.46, y: branch.y + side * 0.24))
                }
                Self.neon(c, path, color: cold ? 0x1f8cff : 0xd43cff, width: 0.022)
                // It fades towards its end.
                c.setBlendMode(.destinationIn)
                Self.linear(c, [(0xffffff, 1.0, 0.0), (0xffffff, 1.0, 0.55), (0xffffff, 0.0, 1.0)], from: CGPoint(x: -1.0, y: 0.0), to: CGPoint(x: 1.0, y: 0.0))
            }
        case .whiskers:
            return Self.draw(width: 144, units: CGSize(width: 0.9, height: 0.62)) { c in
                c.setLineCap(.round)
                for (color, alpha, width) in [(0x5a2038, 0.35, 0.045), (0xfffbf6, 1.0, 0.026)] as [(UInt32, CGFloat, CGFloat)] {
                    c.setStrokeColor(Self.color(color, alpha))
                    c.setLineWidth(width)
                    for j: CGFloat in [-1.0, 0.0, 1.0] {
                        c.move(to: CGPoint(x: -0.42, y: 0.07 * j))
                        c.addQuadCurve(to: CGPoint(x: 0.42, y: 0.25 * j), control: CGPoint(x: -0.02, y: 0.13 * j - 0.04))
                    }
                    c.strokePath()
                }
            }
        case .catNose:
            return Self.draw(width: 72, units: CGSize(width: 0.34, height: 0.24)) { c in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0.0, y: 0.105))
                path.addCurve(to: CGPoint(x: 0.0, y: -0.085), control1: CGPoint(x: -0.20, y: 0.0), control2: CGPoint(x: -0.19, y: -0.12))
                path.addCurve(to: CGPoint(x: 0.0, y: 0.105), control1: CGPoint(x: 0.19, y: -0.12), control2: CGPoint(x: 0.20, y: 0.0))
                Self.clipped(c, path) {
                    Self.linear(c, [(0xffb5cb, 1.0, 0.0), (0xff5f93, 1.0, 1.0)], from: CGPoint(x: 0.0, y: -0.1), to: CGPoint(x: 0.0, y: 0.1))
                }
                c.setFillColor(Self.color(0xffffff, 0.8))
                c.fillEllipse(in: CGRect(x: -0.08, y: -0.065, width: 0.07, height: 0.035))
            }
        case .starfield:
            return Self.draw(width: 560, units: CGSize(width: 6.4, height: 6.4)) { c in
                for i in 0 ..< 150 {
                    let a = Self.random(i, 1) * 2.0 * .pi
                    let r = 1.3 + Self.random(i, 2) * 1.9
                    let size = 0.010 + 0.05 * pow(Self.random(i, 3), 4.0)
                    let center = CGPoint(x: cos(a) * r, y: sin(a) * r)
                    if i % 6 == 0 {
                        Self.radial(c, [(0x8a5cff, 0.45, 0.0), (0x8a5cff, 0.0, 1.0)], center: center, radius: 0.26)
                    }
                    c.setFillColor(Self.color(i % 4 == 0 ? 0xa8e6ff : 0xfffbee))
                    c.fillEllipse(in: CGRect(x: center.x - size, y: center.y - size, width: size * 2.0, height: size * 2.0))
                }
            }
        case .orbitRing:
            return Self.draw(width: 440, units: CGSize(width: 2.4, height: 2.4)) { c in
                for (scale, color, width) in [(0.93, 0x21caff, 0.004), (1.0, 0x6c38ff, 0.011), (1.11, 0x21caff, 0.004)] as [(CGFloat, UInt32, CGFloat)] {
                    let path = CGMutablePath()
                    // Open at the top, where it would pass behind the head.
                    path.addArc(center: .zero, radius: scale, startAngle: -0.8, endAngle: .pi + 0.8, clockwise: false)
                    Self.neon(c, path, color: color, width: width)
                }
            }
        case let .planet(kind, ringed):
            let (light, mid, dark): (UInt32, UInt32, UInt32) = [(0xfff8a0, 0xff8216, 0xa82750), (0xfffaff, 0x21d6ff, 0x2332af), (0xffc0ff, 0xb366ff, 0x410f99)][kind]
            return Self.draw(width: 176, units: CGSize(width: 4.0, height: 4.0)) { c in
                Self.radial(c, [(mid, 0.6, 0.0), (mid, 0.35, 0.5), (mid, 0.0, 1.0)], center: .zero, radius: 1.9)
                Self.disc(c, radius: 1.0) {
                    Self.radial(c, [(0xffffff, 1.0, 0.0), (light, 1.0, 0.22), (mid, 1.0, 0.57), (dark, 1.0, 0.93), (light, 1.0, 1.0)], center: CGPoint(x: -0.38, y: -0.46), radius: 1.62, extends: true)
                }
                if ringed {
                    c.rotate(by: -0.2)
                    c.scaleBy(x: 1.0, y: 0.26)
                    let path = CGMutablePath()
                    path.addArc(center: .zero, radius: 1.6, startAngle: -0.8, endAngle: .pi + 0.8, clockwise: false)
                    c.addPath(path)
                    c.setLineCap(.round)
                    c.setStrokeColor(Self.color(light, 0.95))
                    c.setLineWidth(0.24)
                    c.strokePath()
                    c.addPath(path)
                    c.setStrokeColor(Self.color(mid))
                    c.setLineWidth(0.08)
                    c.strokePath()
                }
            }
        case let .trail(color):
            return Self.draw(width: 160, units: CGSize(width: 8.0, height: 1.0)) { c in
                let bar = CGPath(roundedRect: CGRect(x: -4.0, y: -0.25, width: 8.0, height: 0.5), cornerWidth: 0.25, cornerHeight: 0.25, transform: nil)
                Self.clipped(c, CGPath(rect: CGRect(x: -4.0, y: -0.5, width: 8.0, height: 1.0), transform: nil)) {
                    Self.linear(c, [(color, 0.35, 0.0), (color, 0.0, 1.0)], from: CGPoint(x: -4.0, y: 0.0), to: CGPoint(x: 4.0, y: 0.0))
                }
                Self.clipped(c, bar) {
                    Self.linear(c, [(0xffffff, 1.0, 0.0), (color, 1.0, 0.3), (color, 0.0, 1.0)], from: CGPoint(x: -4.0, y: 0.0), to: CGPoint(x: 4.0, y: 0.0))
                }
            }
        case .horn:
            return Self.draw(width: 180, units: CGSize(width: 0.9, height: 1.35)) { c in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: -0.38, y: 0.60))
                path.addCurve(to: CGPoint(x: 0.30, y: -0.62), control1: CGPoint(x: -0.34, y: 0.05), control2: CGPoint(x: -0.06, y: -0.40))
                path.addCurve(to: CGPoint(x: 0.20, y: 0.60), control1: CGPoint(x: 0.22, y: -0.20), control2: CGPoint(x: 0.36, y: 0.20))
                path.addQuadCurve(to: CGPoint(x: -0.38, y: 0.60), control: CGPoint(x: -0.08, y: 0.70))
                path.closeSubpath()
                Self.clipped(c, path) {
                    Self.linear(c, [(0xffe08a, 1.0, 0.0), (0xff8a2e, 1.0, 0.30), (0x9c2a12, 1.0, 0.70), (0x3c0f0a, 1.0, 1.0)], from: CGPoint(x: 0.28, y: -0.62), to: CGPoint(x: -0.10, y: 0.62))
                    c.setLineWidth(0.035)
                    for i in 0 ..< 8 {
                        let y = 0.52 - CGFloat(i) * 0.135
                        c.setStrokeColor(Self.color(0x2a0806, 0.5))
                        c.move(to: CGPoint(x: -0.5, y: y - 0.10))
                        c.addQuadCurve(to: CGPoint(x: 0.5, y: y - 0.16), control: CGPoint(x: 0.0, y: y + 0.14))
                        c.strokePath()
                        c.setStrokeColor(Self.color(0xffd9a0, 0.35))
                        c.move(to: CGPoint(x: -0.5, y: y - 0.065))
                        c.addQuadCurve(to: CGPoint(x: 0.5, y: y - 0.125), control: CGPoint(x: 0.0, y: y + 0.175))
                        c.strokePath()
                    }
                    Self.linear(c, [(0xffffff, 0.38, 0.0), (0xffffff, 0.0, 0.35), (0x000000, 0.0, 0.6), (0x000000, 0.45, 1.0)], from: CGPoint(x: -0.36, y: 0.0), to: CGPoint(x: 0.32, y: 0.10))
                }
            }
        case .redNose:
            return Self.draw(width: 96, units: CGSize(width: 2.1, height: 2.1)) { c in
                Self.disc(c, radius: 1.0) {
                    Self.radial(c, [(0xffbbb4, 1.0, 0.0), (0xff2a19, 1.0, 0.38), (0x990023, 1.0, 1.0)], center: CGPoint(x: -0.32, y: -0.35), radius: 1.45, extends: true)
                }
                c.setFillColor(Self.color(0xffffff, 0.95))
                c.fillEllipse(in: CGRect(x: -0.48, y: -0.54, width: 0.34, height: 0.28))
            }
        case .neonVisor:
            return Self.draw(width: 480, units: CGSize(width: 3.2, height: 1.4)) { c in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: -1.22, y: -0.24))
                path.addQuadCurve(to: CGPoint(x: 1.22, y: -0.24), control: CGPoint(x: 0.0, y: -0.52))
                path.addQuadCurve(to: CGPoint(x: 1.16, y: 0.28), control: CGPoint(x: 1.36, y: 0.05))
                path.addQuadCurve(to: CGPoint(x: -1.16, y: 0.28), control: CGPoint(x: 0.0, y: 0.22))
                path.addQuadCurve(to: CGPoint(x: -1.22, y: -0.24), control: CGPoint(x: -1.36, y: 0.05))
                path.closeSubpath()
                Self.clipped(c, path) {
                    Self.linear(c, [(0x0b1d3a, 0.94, 0.0), (0x140a36, 0.90, 0.5), (0x35093c, 0.94, 1.0)], from: CGPoint(x: -1.2, y: 0.0), to: CGPoint(x: 1.2, y: 0.0))
                    Self.linear(c, [(0xffffff, 0.30, 0.0), (0xffffff, 0.0, 1.0)], from: CGPoint(x: 0.0, y: -0.40), to: CGPoint(x: 0.0, y: -0.14))
                }
                for (width, alpha) in [(0.34, 0.10), (0.20, 0.18), (0.11, 0.45), (0.06, 1.0)] as [(CGFloat, CGFloat)] {
                    Self.clipped(c, path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1.0)) {
                        Self.linear(c, [(0x19e3ff, alpha, 0.0), (0x7a5cff, alpha, 0.5), (0xff3df0, alpha, 1.0)], from: CGPoint(x: -1.2, y: 0.0), to: CGPoint(x: 1.2, y: 0.0))
                    }
                }
                c.addPath(path)
                c.setStrokeColor(Self.color(0xffffff, 0.9))
                c.setLineWidth(0.016)
                c.strokePath()
            }
        case .haloRing:
            return Self.draw(width: 400, units: CGSize(width: 2.5, height: 1.0)) { c in
                let path = CGPath(ellipseIn: CGRect(x: -0.95, y: -0.26, width: 1.9, height: 0.52), transform: nil)
                for (width, color, alpha) in [(0.44, 0xffc83d, 0.10), (0.30, 0xffc83d, 0.20), (0.19, 0xffcf55, 0.50), (0.12, 0xffe48e, 1.0), (0.05, 0xffffff, 1.0)] as [(CGFloat, UInt32, CGFloat)] {
                    c.addPath(path)
                    c.setStrokeColor(Self.color(color, alpha))
                    c.setLineWidth(width)
                    c.strokePath()
                }
            }
        case .feather:
            return Self.draw(width: 56, units: CGSize(width: 0.44, height: 1.0)) { c in
                let path = CGMutablePath()
                path.move(to: CGPoint(x: 0.0, y: 0.46))
                path.addCurve(to: CGPoint(x: 0.03, y: -0.46), control1: CGPoint(x: -0.30, y: 0.20), control2: CGPoint(x: -0.18, y: -0.36))
                path.addCurve(to: CGPoint(x: 0.0, y: 0.46), control1: CGPoint(x: 0.28, y: -0.20), control2: CGPoint(x: 0.20, y: 0.26))
                Self.clipped(c, path) {
                    Self.linear(c, [(0xffffff, 1.0, 0.0), (0xffe9bd, 1.0, 1.0)], from: CGPoint(x: -0.15, y: -0.4), to: CGPoint(x: 0.15, y: 0.4))
                }
                c.setStrokeColor(Self.color(0xe0b868, 0.8))
                c.setLineWidth(0.02)
                c.move(to: CGPoint(x: 0.0, y: 0.5))
                c.addQuadCurve(to: CGPoint(x: 0.03, y: -0.40), control: CGPoint(x: -0.05, y: 0.0))
                c.strokePath()
            }
        case .hologramFace:
            return Self.draw(width: 400, units: CGSize(width: 2.9, height: 3.9)) { c in
                let outline = CGMutablePath()
                outline.move(to: CGPoint(x: 0.0, y: -1.72))
                outline.addCurve(to: CGPoint(x: 1.20, y: 0.15), control1: CGPoint(x: 0.85, y: -1.72), control2: CGPoint(x: 1.22, y: -0.85))
                outline.addCurve(to: CGPoint(x: 0.0, y: 1.66), control1: CGPoint(x: 1.16, y: 0.95), control2: CGPoint(x: 0.55, y: 1.62))
                outline.addCurve(to: CGPoint(x: -1.20, y: 0.15), control1: CGPoint(x: -0.55, y: 1.62), control2: CGPoint(x: -1.16, y: 0.95))
                outline.addCurve(to: CGPoint(x: 0.0, y: -1.72), control1: CGPoint(x: -1.22, y: -0.85), control2: CGPoint(x: -0.85, y: -1.72))
                Self.clipped(c, outline) {
                    Self.linear(c, [(0x28dcff, 0.30, 0.0), (0x28dcff, 0.08, 0.5), (0x28dcff, 0.30, 1.0)], from: CGPoint(x: -1.2, y: 0.0), to: CGPoint(x: 1.2, y: 0.0))
                    // A mesh bent around the head.
                    c.setLineWidth(0.012)
                    c.setStrokeColor(Self.color(0x5cecff, 0.55))
                    for i in -5 ... 5 {
                        let k = CGFloat(i) / 5.0
                        let x = sin(k * 1.35) * 1.26
                        c.move(to: CGPoint(x: x * 0.45, y: -1.8))
                        c.addCurve(to: CGPoint(x: x * 0.40, y: 1.75), control1: CGPoint(x: x * 1.30, y: -0.95), control2: CGPoint(x: x * 1.25, y: 0.85))
                    }
                    for i in 0 ..< 15 {
                        let y = -1.6 + CGFloat(i) * 0.23
                        c.move(to: CGPoint(x: -1.4, y: y))
                        c.addQuadCurve(to: CGPoint(x: 1.4, y: y), control: CGPoint(x: 0.0, y: y + (y + 0.1) * 0.26))
                    }
                    c.strokePath()
                }
                for i in 0 ..< 150 {
                    let a = Self.random(i, 1) * 2.0 * .pi
                    let r = sqrt(Self.random(i, 2))
                    let size = 0.011 + 0.014 * Self.random(i, 3)
                    let center = CGPoint(x: cos(a) * r * 1.10, y: sin(a) * r * 1.55 - 0.05)
                    c.setFillColor(Self.color(i % 5 == 0 ? 0xffffff : 0x8df6ff, 0.95))
                    c.fillEllipse(in: CGRect(x: center.x - size, y: center.y - size, width: size * 2.0, height: size * 2.0))
                }
                Self.neon(c, outline, color: 0x3ce6ff, width: 0.018)
            }
        case .scanline:
            return Self.draw(width: 64, units: CGSize(width: 1.0, height: 1.0)) { c in
                Self.linear(c, [(0x3ce6ff, 0.0, 0.0), (0x3ce6ff, 0.30, 0.42), (0xd8ffff, 0.95, 0.5), (0x3ce6ff, 0.30, 0.58), (0x3ce6ff, 0.0, 1.0)], from: CGPoint(x: 0.0, y: -0.5), to: CGPoint(x: 0.0, y: 0.5))
            }
        case .reticle:
            return Self.draw(width: 128, units: CGSize(width: 2.2, height: 2.2)) { c in
                for i in 0 ..< 4 {
                    let start = CGFloat(i) * .pi / 2.0 + 0.25
                    let path = CGMutablePath()
                    path.addArc(center: .zero, radius: 0.92, startAngle: start, endAngle: start + 1.05, clockwise: false)
                    Self.neon(c, path, color: 0x3ce6ff, width: 0.045)
                }
                c.setStrokeColor(Self.color(0xbffcff, 0.8))
                c.setLineWidth(0.03)
                c.strokeEllipse(in: CGRect(x: -0.62, y: -0.62, width: 1.24, height: 1.24))
            }
        }
    }

    // MARK: - Drawing

    private static func random(_ index: Int, _ salt: Int) -> CGFloat {
        let value = abs(sin(Double(index) * 91.7 + Double(salt) * 47.3 + 1.0)) * 43758.5453
        return CGFloat(value - floor(value))
    }

    private static func color(_ rgb: UInt32, _ alpha: CGFloat = 1.0) -> CGColor {
        return CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [
            CGFloat((rgb >> 16) & 0xff) / 255.0,
            CGFloat((rgb >> 8) & 0xff) / 255.0,
            CGFloat(rgb & 0xff) / 255.0,
            alpha
        ])!
    }

    /// A picture `units` in size around zero, y down.
    private static func draw(width: Int, units: CGSize, _ f: (CGContext) -> Void) -> CGImage? {
        let height = max(1, Int((CGFloat(width) * units.height / units.width).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else {
            return nil
        }
        context.translateBy(x: CGFloat(width) / 2.0, y: CGFloat(height) / 2.0)
        context.scaleBy(x: CGFloat(width) / units.width, y: -CGFloat(height) / units.height)
        f(context)
        return context.makeImage()
    }

    private static func gradient(_ stops: [(UInt32, CGFloat, CGFloat)]) -> CGGradient {
        return CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops.map { self.color($0.0, $0.1) } as CFArray, locations: stops.map { $0.2 })!
    }

    private static func linear(_ c: CGContext, _ stops: [(UInt32, CGFloat, CGFloat)], from: CGPoint, to: CGPoint) {
        c.drawLinearGradient(self.gradient(stops), start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    private static func radial(_ c: CGContext, _ stops: [(UInt32, CGFloat, CGFloat)], center: CGPoint, radius: CGFloat, extends: Bool = false) {
        c.drawRadialGradient(self.gradient(stops), startCenter: center, startRadius: 0.0, endCenter: center, endRadius: radius, options: extends ? [.drawsAfterEndLocation] : [])
    }

    private static func clipped(_ c: CGContext, _ path: CGPath, _ f: () -> Void) {
        c.saveGState()
        c.addPath(path)
        c.clip()
        f()
        c.restoreGState()
    }

    private static func disc(_ c: CGContext, radius: CGFloat, y: CGFloat = 0.0, _ f: () -> Void) {
        self.clipped(c, CGPath(ellipseIn: CGRect(x: -radius, y: y - radius, width: radius * 2.0, height: radius * 2.0), transform: nil), f)
    }

    private static func fill(_ c: CGContext, _ rgb: UInt32) {
        c.setFillColor(self.color(rgb))
        c.fill(CGRect(x: -10.0, y: -10.0, width: 20.0, height: 20.0))
    }

    private static func neon(_ c: CGContext, _ path: CGPath, color: UInt32, width: CGFloat) {
        c.setLineCap(.round)
        c.setLineJoin(.round)
        for (scale, alpha) in [(8.0, 0.10), (4.0, 0.24), (2.0, 0.68)] as [(CGFloat, CGFloat)] {
            c.addPath(path)
            c.setStrokeColor(self.color(color, alpha))
            c.setLineWidth(width * scale)
            c.strokePath()
        }
        c.addPath(path)
        c.setStrokeColor(self.color(0xffffff))
        c.setLineWidth(width)
        c.strokePath()
    }
}

/// Draws a scene into a context whose y runs down.
func drawRoundVideoSprites(_ sprites: [RoundVideoSprite], face: RoundVideoFace, side: CGFloat, context: CGContext, image: (RoundVideoSpritePicture) -> CGImage?) {
    for sprite in sprites where sprite.alpha > 0.01 {
        guard let image = image(sprite.picture) else {
            continue
        }
        context.saveGState()
        context.setAlpha(min(1.0, sprite.alpha))
        context.concatenate(sprite.transform(face: face, side: side))
        context.scaleBy(x: 1.0, y: -1.0)
        context.draw(image, in: CGRect(x: -0.5, y: -0.5, width: 1.0, height: 1.0))
        context.restoreGState()
    }
}
