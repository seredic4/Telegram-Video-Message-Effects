import Foundation
import CoreGraphics

/// A face in the recorded square: points from 0 to 1, y down, `leftEye` on the picture's left.
struct RoundVideoFace: Equatable {
    var leftEye: CGPoint
    var rightEye: CGPoint
    /// The distance between the eyes as it would be with the face turned to the camera.
    var eyeDistance: CGFloat
    /// From 0 to 1.
    var smile: CGFloat = 0.0
    var openMouth: CGFloat = 0.0

    func interpolated(to other: RoundVideoFace, amount: CGFloat) -> RoundVideoFace {
        func mix(_ lhs: CGFloat, _ rhs: CGFloat, _ amount: CGFloat) -> CGFloat {
            return lhs + (rhs - lhs) * amount
        }
        return RoundVideoFace(
            leftEye: CGPoint(x: mix(self.leftEye.x, other.leftEye.x, amount), y: mix(self.leftEye.y, other.leftEye.y, amount)),
            rightEye: CGPoint(x: mix(self.rightEye.x, other.rightEye.x, amount), y: mix(self.rightEye.y, other.rightEye.y, amount)),
            eyeDistance: mix(self.eyeDistance, other.eyeDistance, amount),
            // The expression eases in and out, or the particles would jump with every detection.
            smile: mix(self.smile, other.smile, 0.15),
            openMouth: mix(self.openMouth, other.openMouth, 0.3)
        )
    }

    /// Takes face units to a square of `side`, both with y down. The origin is between the eyes, 1 is their distance.
    func transform(side: CGFloat) -> CGAffineTransform {
        let scale = self.eyeDistance * side
        return CGAffineTransform(translationX: (self.leftEye.x + self.rightEye.x) / 2.0 * side, y: (self.leftEye.y + self.rightEye.y) / 2.0 * side)
            .rotated(by: atan2(self.rightEye.y - self.leftEye.y, self.rightEye.x - self.leftEye.x))
            .scaledBy(x: scale, y: scale)
    }
}

/// The square the masks' pictures are drawn on: the eyes are always at the same two points, so a picture needs no anchors.
enum RoundVideoMaskCanvas {
    static let side: CGFloat = 1024.0
    static let eyesCenter = CGPoint(x: 512.0, y: 600.0)
    static let eyeDistance: CGFloat = 200.0

    /// The picture in face units.
    static let frame = CGRect(x: -Self.eyesCenter.x / Self.eyeDistance, y: -Self.eyesCenter.y / Self.eyeDistance, width: Self.side / Self.eyeDistance, height: Self.side / Self.eyeDistance)
}

/// One picture of a scene. Everything that moves is made of these, so the preview can move layers and the recorder can
/// draw the same pictures into its frames.
struct RoundVideoSprite {
    enum Space {
        /// Face units: the origin between the eyes, 1 is the distance between them.
        case face
        /// The recorded square, from 0 to 1.
        case frame
    }

    var picture: RoundVideoSpritePicture
    var space: Space = .face
    var center: CGPoint
    var size: CGSize
    var rotation: CGFloat = 0.0
    var isMirrored = false
    var alpha: CGFloat = 1.0

    /// Takes the unit square around zero to a square of `side`.
    func transform(face: RoundVideoFace, side: CGFloat) -> CGAffineTransform {
        let base = self.space == .face ? face.transform(side: side) : CGAffineTransform(scaleX: side, y: side)
        return base
            .translatedBy(x: self.center.x, y: self.center.y)
            .rotated(by: self.rotation)
            .scaledBy(x: self.size.width * (self.isMirrored ? -1.0 : 1.0), y: self.size.height)
    }
}

private func fraction(_ value: Double) -> Double {
    return value - floor(value)
}

private func random(_ index: Int, _ salt: Int = 0) -> Double {
    return fraction(abs(sin(Double(index) * 127.1 + Double(salt) * 311.7 + 5.0)) * 43758.5453)
}

/// The scenes: what each effect shows at a moment, with no state of its own.
enum RoundVideoMaskScene {
    private static let pi = Double.pi

    /// `age` is the time since the effect was put on.
    static func sprites(mask: RoundVideoMask, time t: Double, age: Double, face: RoundVideoFace) -> [RoundVideoSprite] {
        var sprites = self.scene(mask: mask, time: t, smile: Double(face.smile), openMouth: Double(face.openMouth), headroom: Double((face.leftEye.y + face.rightEye.y) / 2.0 / max(0.01, face.eyeDistance)))

        // It pops on, a little past its size and back.
        let progress = min(1.0, max(0.0, age / 0.45))
        if progress < 1.0 {
            let overshoot = 1.9
            let p = progress - 1.0
            let scale = CGFloat(max(0.01, 1.0 + (overshoot + 1.0) * p * p * p + overshoot * p * p))
            let alpha = CGFloat(min(1.0, progress * 3.0))
            for index in sprites.indices {
                sprites[index].alpha *= alpha
                if sprites[index].space == .face {
                    sprites[index].center.x *= scale
                    sprites[index].center.y *= scale
                    sprites[index].size.width *= scale
                    sprites[index].size.height *= scale
                }
            }
        }
        // And throws off sparks.
        let burst = age / 0.75
        if burst >= 0.0 && burst < 1.0 {
            let travel = 1.0 - pow(1.0 - burst, 3.0)
            for i in 0 ..< 14 {
                let angle = (Double(i) + random(i) * 0.6) / 14.0 * 2.0 * Self.pi
                let distance = 0.5 + travel * (1.2 + random(i, 1) * 0.9)
                sprites.append(self.glint(x: cos(angle) * distance, y: 0.2 + sin(angle) * distance, radius: (0.12 + random(i, 2) * 0.14) * sin(burst * Self.pi), color: self.sparkColor(mask)))
            }
        }
        return sprites
    }

    private static func sparkColor(_ mask: RoundVideoMask) -> UInt32 {
        switch mask {
        case .tonRush, .neonVisor, .hologram, .santaHat, .volt:
            return 0x78e4ff
        case .heartPop, .blush, .catEars:
            return 0xff86b4
        case .morpho, .orbit, .chrome:
            return 0xb98cff
        case .dragon, .reindeerAntlers:
            return 0xff8a3c
        default:
            return 0xffd24a
        }
    }

    // MARK: - Parts

    private static func sprite(_ picture: RoundVideoSpritePicture, x: Double, y: Double, width: Double, height: Double? = nil, rotation: Double = 0.0, mirrored: Bool = false, alpha: Double = 1.0) -> RoundVideoSprite {
        return RoundVideoSprite(picture: picture, center: CGPoint(x: x, y: y), size: CGSize(width: width, height: height ?? width), rotation: CGFloat(rotation), isMirrored: mirrored, alpha: CGFloat(max(0.0, min(1.0, alpha))))
    }

    private static func glint(x: Double, y: Double, radius: Double, color: UInt32) -> RoundVideoSprite {
        return self.sprite(.glint(color), x: x, y: y, width: max(0.001, radius * 2.7))
    }

    private static func glow(x: Double, y: Double, radius: Double, color: UInt32, alpha: Double) -> RoundVideoSprite {
        return self.sprite(.glow(color), x: x, y: y, width: radius * 2.0, alpha: alpha)
    }

    /// The mask's picture, turned by `rotation` around the point `pivot`.
    private static func artwork(_ mask: RoundVideoMask, dy: Double = 0.0, rotation: Double = 0.0, pivotY: Double = 0.0) -> RoundVideoSprite {
        let frame = RoundVideoMaskCanvas.frame
        let x = Double(frame.midX)
        let y = Double(frame.midY) - pivotY
        return self.sprite(.artwork(mask), x: x * cos(rotation) - y * sin(rotation), y: pivotY + x * sin(rotation) + y * cos(rotation) + dy, width: Double(frame.width), rotation: rotation)
    }

    /// What is worn on the head sits on the hair, and where the circle's edge is close it gets a little smaller and slides
    /// down rather than be cut off. `top` and `bottom` are where it is drawn, `seat` is where its bottom belongs.
    private static func onHead(_ sprites: [RoundVideoSprite], top: Double, bottom: Double, seat: Double, headroom: Double) -> [RoundVideoSprite] {
        let available = headroom - 0.06
        let height = bottom - top
        let scale = max(0.74, min(1.0, (available + seat) / height))
        let slide = max(0.0, min(0.28, height * scale - seat - available))
        return sprites.map { sprite in
            var sprite = sprite
            sprite.center.x *= CGFloat(scale)
            sprite.center.y = CGFloat(seat + slide + (Double(sprite.center.y) - bottom) * scale)
            sprite.size.width *= CGFloat(scale)
            sprite.size.height *= CGFloat(scale)
            return sprite
        }
    }

    /// A band of light that runs over the picture, then waits.
    private static func shine(_ mask: RoundVideoMask, time t: Double, dy: Double = 0.0) -> [RoundVideoSprite] {
        let position = fraction(t / 2.6) * 2.0
        guard position < 1.0 else {
            return []
        }
        let frame = RoundVideoMaskCanvas.frame
        let step = min(RoundVideoSpritePicture.shineSteps - 1, Int(position * Double(RoundVideoSpritePicture.shineSteps)))
        return [self.sprite(.shine(mask, step), x: Double(frame.midX), y: Double(frame.midY) + dy, width: Double(frame.width))]
    }

    private static func tint(_ color: UInt32, alpha: Double) -> RoundVideoSprite {
        return RoundVideoSprite(picture: .tint(color), space: .frame, center: CGPoint(x: 0.5, y: 0.5), size: CGSize(width: 1.0, height: 1.0), alpha: CGFloat(alpha))
    }

    private static func butterfly(x: Double, y: Double, radius r: Double, angle: Double, phase: Double, warm: Bool) -> [RoundVideoSprite] {
        let open = 0.34 + 0.66 * abs(sin(phase))
        var result: [RoundVideoSprite] = []
        for side in [-1.0, 1.0] {
            let offset = side * open * 0.6 * r
            result.append(self.sprite(.butterflyWing(warm: warm), x: x + offset * cos(angle), y: y + offset * sin(angle), width: 1.2 * r * open, height: 2.2 * r, rotation: angle, mirrored: side < 0.0))
        }
        result.append(self.sprite(.butterflyBody, x: x, y: y, width: 0.2 * r, height: 0.9 * r, rotation: angle))
        return result
    }

    private static func spinning(_ picture: RoundVideoSpritePicture, x: Double, y: Double, radius: Double, spin: Double, alpha: Double = 1.0) -> RoundVideoSprite {
        return self.sprite(picture, x: x, y: y, width: max(0.002, radius * 2.2 * (0.16 + 0.84 * abs(cos(spin)))), height: max(0.002, radius * 2.2), rotation: 0.23 * sin(spin), alpha: alpha)
    }

    // MARK: - Scenes

    private static func scene(mask: RoundVideoMask, time t: Double, smile: Double, openMouth: Double, headroom: Double) -> [RoundVideoSprite] {
        var s: [RoundVideoSprite] = []
        switch mask {
        case .pixelShades:
            for side in [-1.0, 1.0] {
                for i in 0 ..< 12 {
                    let y = (sin(Double(i) * 0.45 - t * 4.0) * 1.3).rounded() * 0.06
                    s.append(self.sprite(.rainbowBlock, x: side * (1.2 + Double(i) * 0.11), y: y - 0.04, width: 0.115, height: 0.5, alpha: (1.0 - Double(i) / 12.0) * (0.6 + 0.4 * smile)))
                }
            }
            s.append(self.artwork(mask))
            for i in 0 ..< 12 {
                let u = fraction(random(i) + t * 0.22)
                s.append(self.sprite(.pixelPlus(i % 6), x: (i % 2 == 0 ? -1.0 : 1.0) * (1.2 + random(i, 1) * 1.2), y: 1.5 - u * 3.2, width: 0.16, alpha: sin(u * Self.pi) * 1.4))
            }
        case .heartPop:
            s.append(self.tint(0xf31371, alpha: 0.24))
            for side in [-1.0, 1.0] {
                s.append(self.glow(x: side * 0.72, y: 0.56, radius: 0.5, color: 0xff497d, alpha: 0.5))
            }
            for i in 0 ..< 20 {
                let u = fraction(random(i) + t * (0.19 + random(i, 3) * 0.13))
                let r = (0.13 + 0.2 * random(i, 9)) * pow(sin(u * Self.pi), 0.45) * (i < 11 ? 1.0 : smile)
                guard r > 0.01 else {
                    continue
                }
                let x = (i % 2 == 0 ? -1.0 : 1.0) * (0.93 + random(i, 6) * 0.94 + 0.16 * sin(t * 2.0 + Double(i)))
                let y = 1.85 - u * 4.0
                let pulse = 1.0 + 0.08 * sin(t * 6.0 + Double(i))
                s.append(self.sprite(.heart, x: x, y: y, width: r * 3.6 * pulse, rotation: 0.42 * sin(t * 2.0 + Double(i))))
                if i % 3 == 0 {
                    s.append(self.glint(x: x + r * 0.8, y: y - r * 0.6, radius: r * 0.5 * abs(sin(t * 3.0 + Double(i))), color: 0xffc0dc))
                }
            }
        case .shades:
            s.append(self.sprite(.shades, x: 0.0, y: 0.0, width: 2.8, height: 1.0))
            for side in [-1.0, 1.0] {
                let flash = pow(max(0.0, sin(t * 1.7 + side * 0.5)), 6.0)
                s.append(self.glint(x: side * 0.56 - 0.24, y: -0.17, radius: 0.24 * flash, color: 0xffffff))
            }
        case .blush:
            for side in [-1.0, 1.0] {
                s.append(self.glow(x: side * 0.76, y: 0.62, radius: 0.52, color: 0xff5a82, alpha: 0.62 + 0.12 * sin(t * 2.0)))
                for i in 0 ..< 4 {
                    s.append(self.sprite(.freckle, x: side * (0.6 + Double(i) * 0.11), y: 0.56 + 0.05 * sin(Double(i) * 3.0), width: 0.05))
                }
            }
            for i in 0 ..< 14 {
                let a = random(i) * 2.0 * Self.pi
                let r = 1.35 + random(i, 5) * 0.8
                let twinkle = max(0.0, sin(t * (1.6 + random(i, 2) * 1.6) + Double(i) * 2.0))
                s.append(self.glint(x: cos(a) * r, y: 0.3 + sin(a) * r * 1.15, radius: 0.24 * twinkle, color: i % 2 == 0 ? 0xffb3d1 : 0xffe9a8))
            }
        case .santaHat:
            s.append(self.tint(0x1b4f8c, alpha: 0.18))
            var hat = [self.artwork(mask, rotation: 0.03 * sin(t * 2.2), pivotY: -1.2)]
            for i in 0 ..< 34 {
                let fall = fraction(random(i, 2) + t * (0.08 + random(i, 1) * 0.15))
                let size = 0.020 + random(i, 6) * random(i, 6) * 0.055
                s.append(RoundVideoSprite(
                    picture: .snowflake,
                    space: .frame,
                    center: CGPoint(x: random(i, 5) + sin(t * (0.6 + random(i, 3)) + random(i, 4) * 6.28) * 0.035, y: fall * 1.12 - 0.06),
                    size: CGSize(width: size, height: size),
                    rotation: CGFloat(t * (random(i, 7) - 0.5) * 2.4),
                    alpha: CGFloat(0.55 + random(i, 8) * 0.45)
                ))
            }
            for i in 0 ..< 5 {
                hat.append(self.glint(x: (random(i, 11) - 0.5) * 2.2, y: -1.35 - random(i, 12) * 1.0, radius: 0.16 * pow(max(0.0, sin(t * 2.4 + Double(i) * 1.9)), 4.0), color: 0xffffff))
            }
            s.append(contentsOf: self.onHead(hat, top: -2.86, bottom: -1.12, seat: -0.80, headroom: headroom))
        case .tonRush:
            s.append(self.tint(0x003d98, alpha: 0.36))
            for i in 0 ..< 18 {
                let u = fraction(t * (0.22 + 0.04 * Double(i % 4)) + Double(i) * 0.618)
                let x = (i % 2 == 0 ? -1.0 : 1.0) * (1.4 + 0.9 * pow(sin(Double(i) * 17.0), 2.0) + 0.12 * cos(t + Double(i)))
                let r = (0.13 + Double(i % 3) * 0.07) * sqrt(sin(u * Self.pi)) * (i < 11 ? 1.0 : 0.1 + smile)
                s.append(self.spinning(.tonCoin, x: x, y: u * 4.7 - 2.4, radius: r, spin: t * 2.2 + Double(i)))
            }
            s.append(self.artwork(mask))
            s.append(contentsOf: self.shine(mask, time: t))
            for side in [-1.0, 1.0] {
                s.append(self.glint(x: side * 0.515 - 0.29, y: -0.35, radius: 0.13 + 0.08 * sin(t * 4.0 + side), color: 0xb2ffff))
            }
        case .goldCrown:
            let bob = 0.05 * sin(t * 2.7)
            s.append(self.tint(0x6d1835, alpha: 0.32))
            for i in 0 ..< 18 {
                let u = fraction(t * (0.2 + 0.04 * Double(i % 4)) + Double(i) * 0.618)
                let x = (i % 2 == 0 ? -1.0 : 1.0) * (1.4 + 0.9 * pow(sin(Double(i) * 17.0), 2.0) + 0.12 * cos(t + Double(i)))
                let r = (0.12 + Double(i % 3) * 0.06) * sqrt(sin(u * Self.pi)) * (i < 11 ? 1.0 : 0.1 + smile)
                s.append(self.spinning(.goldStar, x: x, y: 1.98 - u * 4.3, radius: r, spin: t * 2.0 + Double(i)))
            }
            var crown = [self.artwork(mask, dy: bob)]
            crown.append(contentsOf: self.shine(mask, time: t, dy: bob))
            for i in 0 ..< 9 {
                crown.append(self.glint(x: 1.15 * cos(Double(i) * 3.9), y: bob - 1.55 - 0.6 * sin(Double(i) * 7.0), radius: 0.24 * pow(sin(t * 1.6 + Double(i)), 6.0), color: 0xffe898))
            }
            s.append(contentsOf: self.onHead(crown, top: -2.87, bottom: -1.2, seat: -0.96, headroom: headroom))
            for side in [-1.0, 1.0] {
                s.append(self.spinning(.goldStar, x: side * 0.83, y: 0.45, radius: 0.12 + 0.05 * smile, spin: side * 0.5 + 0.4 * sin(t * 2.0)))
            }
        case .morpho:
            s.append(self.tint(0x422584, alpha: 0.37))
            for i in 0 ..< 22 {
                let u = fraction(t * 0.18 + Double(i) * 0.618)
                s.append(self.glint(x: (i % 2 == 0 ? -1.0 : 1.0) * (0.5 + 1.66 * abs(sin(Double(i) * 8.0))), y: 1.7 - u * 3.4, radius: 0.1 * pow(sin(u * Self.pi), 2.0), color: 0xffdd8e))
            }
            for i in 0 ..< 8 {
                let a = t * (0.8 + Double(i) * 0.026) + Double(i) * 4.4
                let grow = i < 5 ? 1.0 : smile
                guard grow > 0.03 else {
                    continue
                }
                s.append(contentsOf: self.butterfly(x: (i % 2 == 0 ? -1.0 : 1.0) * (1.36 + 0.44 * cos(a)), y: 0.04 + sin(a * 1.6) * 1.27, radius: grow * (0.30 + 0.11 * cos(a)), angle: 0.63 * cos(a * 1.6), phase: t * 7.0 + Double(i), warm: i % 3 == 0))
            }
            s.append(contentsOf: self.butterfly(x: 0.0, y: 0.5, radius: 0.28, angle: -0.24, phase: t * 3.0 + 0.4, warm: false))
            s.append(contentsOf: self.butterfly(x: -0.85, y: -0.62, radius: 0.38, angle: -0.5, phase: t * 4.0, warm: true))
        case .volt:
            let power = 0.35 + 0.65 * max(openMouth, smile * 0.7)
            s.append(self.tint(0x130843, alpha: 0.50))
            for side in [-1.0, 1.0] {
                let isLeft = side < 0.0
                s.append(self.glow(x: side * 0.5, y: 0.0, radius: 0.72, color: isLeft ? 0x006aff : 0xcb22ff, alpha: 0.85))
                for i in 0 ..< 3 {
                    // A bolt holds its shape for a few frames, then strikes anew.
                    let strike = Int(t * 14.0) + i * 5 + (isLeft ? 0 : 3)
                    let angle = (Double(i) - 1.0) * 0.42 + 0.08 * sin(t * 3.0 + Double(i))
                    let length = 1.7 + 0.5 * power
                    let distance = 0.5 + length / 2.0 * cos(angle)
                    s.append(self.sprite(.bolt(variant: (strike * 7) % RoundVideoSpritePicture.boltVariants, cold: isLeft), x: side * distance, y: length / 2.0 * sin(angle), width: length, height: 0.8, rotation: side * angle, mirrored: isLeft, alpha: (i == 1 ? 1.0 : 0.55 + 0.45 * power) * (random(strike, 4) > 0.12 ? 1.0 : 0.25)))
                }
                s.append(self.glow(x: side * 0.5, y: 0.0, radius: 0.30 + 0.06 * sin(t * 18.0), color: isLeft ? 0x8ff6ff : 0xffa8ee, alpha: 1.0))
                s.append(self.glint(x: side * 0.5, y: 0.0, radius: 0.26 + 0.05 * sin(t * 11.0 + side), color: 0xffffff))
            }
        case .venice:
            s.append(self.tint(0x061845, alpha: 0.42))
            s.append(self.artwork(mask))
            s.append(contentsOf: self.shine(mask, time: t))
            for i in 0 ..< 22 {
                let u = fraction(Double(i) * 0.618 + t * 0.25)
                s.append(self.glint(x: (i % 2 == 0 ? -1.0 : 1.0) * (0.94 + 0.28 * sin(Double(i)) + 0.62 * u), y: 0.32 - 1.8 * u, radius: 0.15 * pow(sin(u * Self.pi), 3.0), color: 0xffcb4b))
            }
            s.append(self.glint(x: 0.0, y: -0.3, radius: 0.18 + 0.09 * sin(t * 4.0), color: 0x78fff4))
            for side in [-1.0, 1.0] {
                s.append(self.glint(x: side * 1.12, y: -0.48, radius: 0.28 * pow(max(0.0, sin(t * 3.0 + side * 2.0)), 3.0), color: 0xfff5c3))
            }
        case .catEars:
            s.append(self.tint(0xff5f9e, alpha: 0.13))
            let twitch = pow(max(0.0, sin(t * 1.3)), 24.0) * 0.06 * sin(t * 38.0)
            for side in [-1.0, 1.0] {
                s.append(self.glow(x: side * 0.7, y: 0.5, radius: 0.42, color: 0xff477e, alpha: 0.5))
                s.append(self.sprite(.whiskers, x: side * 0.98, y: 0.62 - 0.05 * smile, width: 0.9, height: 0.62, rotation: side * (0.04 * sin(t * 2.6) - 0.1 * smile), mirrored: side < 0.0))
            }
            s.append(self.sprite(.catNose, x: 0.0, y: 0.60, width: 0.34, height: 0.24))
            s.append(contentsOf: self.onHead([self.artwork(mask, rotation: 0.02 * sin(t * 2.0) + twitch, pivotY: -1.0)], top: -2.45, bottom: -1.26, seat: -1.0, headroom: headroom))
            for i in 0 ..< 7 {
                let u = fraction(t * 0.2 + random(i))
                s.append(self.sprite(.heart, x: (i % 2 == 0 ? -1.0 : 1.0) * (1.25 + random(i, 1) * 0.7) + 0.1 * sin(t * 2.0 + Double(i)), y: 1.2 - u * 2.8, width: 0.34 * sin(u * Self.pi) * (0.5 + 0.8 * smile), rotation: 0.3 * sin(t * 1.5 + Double(i))))
            }
        case .orbit:
            s.append(self.tint(0x1c0745, alpha: 0.66))
            s.append(self.sprite(.starfield, x: 0.0, y: 0.4, width: 6.4, rotation: t * 0.10))
            let tilt = -0.12 + 0.09 * sin(t)
            let radius = 1.84 + 0.10 * sin(t * 1.6)
            let height = 1.22 + 0.25 * openMouth
            func tilted(_ x: Double, _ y: Double) -> (Double, Double) {
                return (x * cos(tilt) - y * sin(tilt), x * sin(tilt) + y * cos(tilt))
            }
            let ring = tilted(0.0, 0.64)
            s.append(self.sprite(.orbitRing, x: ring.0, y: ring.1, width: radius * 2.4, height: height * 2.4, rotation: tilt))
            for i in 0 ..< 6 {
                let a = t * 0.88 + Double(i) * Self.pi / 3.0
                let x = radius * cos(a)
                // A planet passes behind the head.
                let hidden = sin(a) < 0.0 ? max(0.0, min(1.0, (abs(x) - 1.1) / 0.35)) : 1.0
                guard hidden > 0.0 else {
                    continue
                }
                let r = [0.32, 0.13, 0.22, 0.21, 0.31, 0.13][i] * (1.0 + 0.2 * sin(a))
                let position = tilted(x, 0.64 + height * sin(a))
                s.append(self.sprite(.planet(i % 3, ringed: i == 0 || i == 4), x: position.0, y: position.1, width: r * 4.0, rotation: tilt, alpha: hidden))
            }
        case .chrome:
            s.append(self.tint(0x430654, alpha: 0.40))
            for side in [-1.0, 1.0] {
                for j in 0 ..< 9 {
                    let d = fraction(t * (1.5 + Double(j % 3) * 0.3) + Double(j) / 9.0)
                    let length = 0.5 + d * 0.9
                    s.append(self.sprite(.trail([0xfd1c91, 0x1be9ff, 0xfed156][j % 3]), x: side * (1.0 + d * 1.5 + length / 2.0), y: -0.30 + Double(j) * 0.075, width: length, height: 0.07, mirrored: side < 0.0, alpha: (1.0 - d) * 1.2))
                }
            }
            s.append(self.artwork(mask))
            s.append(contentsOf: self.shine(mask, time: t * 1.5))
            for side in [-1.0, 1.0] {
                s.append(self.glint(x: side * 1.05, y: -0.30, radius: 0.30 * pow(max(0.0, sin(t * 3.0 + side * 2.0)), 3.0), color: 0xfff5c3))
            }
        case .dragon:
            let fire = max(0.18, max(openMouth, smile * 0.85))
            s.append(self.tint(0x5a1400, alpha: 0.40))
            for side in [-1.0, 1.0] {
                s.append(contentsOf: self.onHead([self.sprite(.horn, x: side * 0.90, y: -1.72, width: 0.9, height: 1.35, rotation: side * 0.02 * sin(t * 2.0), mirrored: side < 0.0)], top: -2.36, bottom: -1.08, seat: -0.88, headroom: headroom))
                s.append(self.glow(x: side * 0.5, y: 0.0, radius: 0.42 + 0.05 * sin(t * 9.0 + side), color: 0xff7a1e, alpha: 0.85))
                s.append(self.glint(x: side * 0.5, y: 0.0, radius: 0.16 + 0.04 * sin(t * 7.0), color: 0xffd27a))
            }
            let puffs = (0 ..< 26).map { (index: $0, age: fraction(t * 1.25 + Double($0) / 26.0)) }.sorted(by: { $0.age > $1.age })
            for (i, u) in puffs {
                let spread = (random(i, 2) - 0.5) * 1.5 * u
                let color: UInt32 = u < 0.25 ? 0xfff0a0 : (u < 0.55 ? 0xffa02a : 0xf0380c)
                s.append(self.glow(x: spread + 0.05 * sin(t * 12.0 + Double(i)), y: 1.15 + u * (0.7 + 1.1 * fire), radius: (0.16 + 0.55 * u) * (0.55 + 0.6 * fire), color: color, alpha: (1.0 - u * u) * min(1.0, 1.5 * fire)))
            }
            for i in 0 ..< 14 {
                let u = fraction(random(i) + t * (0.25 + random(i, 1) * 0.2))
                s.append(self.glow(x: (random(i, 3) - 0.5) * 4.2 + 0.2 * sin(t * 2.0 + Double(i)), y: 1.9 - u * 4.0, radius: 0.07, color: 0xffb04a, alpha: sin(u * Self.pi) * 1.3))
            }
        case .reindeerAntlers:
            s.append(self.tint(0x12402c, alpha: 0.24))
            var antlers = [self.artwork(mask, rotation: 0.02 * sin(t * 2.0), pivotY: -1.0)]
            s.append(self.glow(x: 0.0, y: 0.60, radius: 0.50 + 0.09 * sin(t * 5.0), color: 0xff1520, alpha: 0.75))
            s.append(self.sprite(.redNose, x: 0.0, y: 0.60, width: 0.40))
            for i in 0 ..< 12 {
                antlers.append(self.glint(x: (i % 2 == 0 ? -1.0 : 1.0) * (0.5 + random(i) * 1.1), y: -1.1 - random(i, 1) * 1.3, radius: 0.2 * pow(max(0.0, sin(t * 2.4 + Double(i) * 1.7)), 3.0), color: [0xffd24a, 0xff6a5a, 0x7dff9a][i % 3]))
            }
            s.append(contentsOf: self.onHead(antlers, top: -2.80, bottom: -1.26, seat: -0.96, headroom: headroom))
            for i in 0 ..< 16 {
                let fall = fraction(random(i, 2) + t * (0.08 + random(i, 1) * 0.12))
                let size = 0.018 + random(i, 6) * 0.026
                s.append(RoundVideoSprite(picture: .snowflake, space: .frame, center: CGPoint(x: random(i, 5) + sin(t + Double(i)) * 0.02, y: fall * 1.1 - 0.05), size: CGSize(width: size, height: size), rotation: CGFloat(t * (random(i, 7) - 0.5) * 2.0), alpha: 0.8))
            }
        case .neonVisor:
            s.append(self.tint(0x0a0838, alpha: 0.40))
            let pulse = 0.85 + 0.15 * sin(t * 5.0)
            s.append(self.glow(x: -0.7, y: 0.0, radius: 1.0, color: 0x19e3ff, alpha: 0.45 * pulse))
            s.append(self.glow(x: 0.7, y: 0.0, radius: 1.0, color: 0xff3df0, alpha: 0.45 * pulse))
            s.append(self.sprite(.neonVisor, x: 0.0, y: 0.0, width: 3.2, height: 1.4))
            let scan = sin(t * 2.6)
            s.append(self.sprite(.glow(0x7df4ff), x: scan * 0.92, y: -0.06 + 0.04 * scan * scan, width: 0.50, height: 0.40, alpha: 0.95))
            for i in 0 ..< 9 {
                s.append(self.sprite(.freckle, x: -0.96 + Double(i) * 0.24, y: -0.03 + sin(t * 4.0 + Double(i)) * 0.05, width: 0.12, height: 0.026, alpha: 0.8))
            }
        case .starAura:
            s.append(self.tint(0x3a1a6e, alpha: 0.34))
            for i in 0 ..< 14 {
                let a = t * 1.2 + Double(i) * 2.0 * Self.pi / 14.0
                let depth = sin(a)
                let x = cos(a) * 1.75
                let hidden = depth < 0.0 ? max(0.0, min(1.0, (abs(x) - 1.0) / 0.35)) : 1.0
                let y = -0.1 + depth * 0.5 + sin(Double(i) * 2.1) * 0.55
                s.append(self.glow(x: x, y: y, radius: 0.36, color: 0xffb52e, alpha: 0.5 * hidden))
                s.append(self.spinning(.goldStar, x: x, y: y, radius: 0.16 + (depth + 1.0) * 0.08, spin: a * 1.5, alpha: hidden))
            }
            for i in 0 ..< 10 {
                let a = random(i) * 2.0 * Self.pi
                s.append(self.glint(x: cos(a) * (1.5 + random(i, 1) * 0.8), y: 0.2 + sin(a) * 1.8, radius: 0.18 * pow(max(0.0, sin(t * 2.0 + Double(i) * 2.2)), 2.0), color: 0xffe898))
            }
        case .hologram:
            let scan = fraction(t * 0.45) * 1.3 - 0.15
            s.append(self.tint(0x00283c, alpha: 0.50))
            s.append(self.sprite(.hologramFace, x: 0.0, y: 0.36, width: 2.9, height: 3.9, alpha: 0.80 + 0.12 * sin(t * 23.0) * sin(t * 3.1)))
            s.append(RoundVideoSprite(picture: .scanline, space: .frame, center: CGPoint(x: 0.5, y: scan), size: CGSize(width: 1.0, height: 0.13)))
            for side in [-1.0, 1.0] {
                s.append(self.sprite(.reticle, x: side * 0.5, y: 0.0, width: 0.62 + 0.04 * sin(t * 4.0), rotation: side * t * 0.8))
            }
        case .halo:
            let y = -1.95 + 0.06 * sin(t * 2.0)
            s.append(self.tint(0xffc65a, alpha: 0.18))
            var ring = [
                self.glow(x: 0.0, y: y, radius: 1.7, color: 0xffdc78, alpha: 0.6),
                self.sprite(.haloRing, x: 0.0, y: y, width: 2.5, height: 1.0, rotation: 0.04 * sin(t * 1.4))
            ]
            for i in 0 ..< 6 {
                let a = t * 1.5 + Double(i) * Self.pi / 3.0
                ring.append(self.glint(x: cos(a) * 0.95, y: y + sin(a) * 0.26, radius: 0.2 * (0.5 + 0.5 * sin(t * 5.0 + Double(i))), color: 0xfff3c4))
            }
            s.append(contentsOf: self.onHead(ring, top: -2.32, bottom: -1.6, seat: -1.36, headroom: headroom))
            for i in 0 ..< 12 {
                let u = fraction(random(i) + t * 0.16)
                s.append(self.sprite(.feather, x: (i % 2 == 0 ? -1.0 : 1.0) * (1.15 + random(i, 1) * 1.0) + 0.22 * sin(t * 1.4 + Double(i)), y: -2.0 + u * 4.2, width: 0.17, height: 0.46, rotation: 0.9 * sin(t * 1.4 + Double(i)), alpha: sin(u * Self.pi) * 1.2))
            }
        }
        return s
    }
}
