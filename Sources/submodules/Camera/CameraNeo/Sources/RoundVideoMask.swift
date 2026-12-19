import Foundation
import UIKit
import AppBundle

/// A camera that can put a mask on the face it sees.
public protocol RoundVideoMaskingCamera: AnyObject {
    func setMask(_ mask: RoundVideoMask?)
    /// Draws the mask over the preview. Its bounds stand for the recorded square.
    var maskOverlayView: UIView { get }
}

public extension RoundVideoMask {
    /// The effect as it looks at one moment, without a face. The first call for an effect draws it, then it is kept.
    func loadPicture(_ completion: @escaping (UIImage?) -> Void) {
        if let picture = RoundVideoMaskArtwork.shared.cachedPicture(for: self) {
            completion(picture)
            return
        }
        RoundVideoMaskArtwork.queue.async {
            let picture = RoundVideoMaskArtwork.shared.picture(for: self)
            DispatchQueue.main.async {
                completion(picture)
            }
        }
    }

    var picture: UIImage? {
        return RoundVideoMaskArtwork.shared.picture(for: self)
    }

    /// The effect's symbol in one color, for the pattern behind it. Drawn once, then kept.
    func loadPatternPicture(_ completion: @escaping (UIImage?) -> Void) {
        RoundVideoMaskArtwork.queue.async {
            let picture = RoundVideoMaskArtwork.shared.patternPicture(for: self)
            DispatchQueue.main.async {
                completion(picture)
            }
        }
    }
}

extension RoundVideoMask {
    /// The face a picture of the effect is drawn for: what the effect shows fills the square.
    var pictureFace: RoundVideoFace {
        let (y, eyeDistance): (CGFloat, CGFloat)
        switch self {
        case .pixelShades, .chrome:
            (y, eyeDistance) = (0.50, 0.28)
        case .heartPop, .morpho, .volt, .starAura:
            (y, eyeDistance) = (0.50, 0.23)
        case .shades, .tonRush, .neonVisor:
            (y, eyeDistance) = (0.50, 0.33)
        case .blush:
            (y, eyeDistance) = (0.38, 0.28)
        case .santaHat:
            (y, eyeDistance) = (0.92, 0.27)
        case .goldCrown:
            (y, eyeDistance) = (0.96, 0.30)
        case .venice:
            (y, eyeDistance) = (0.54, 0.34)
        case .catEars, .reindeerAntlers:
            (y, eyeDistance) = (0.70, 0.24)
        case .orbit:
            (y, eyeDistance) = (0.38, 0.20)
        case .dragon:
            (y, eyeDistance) = (0.52, 0.21)
        case .hologram:
            (y, eyeDistance) = (0.41, 0.23)
        case .halo:
            (y, eyeDistance) = (1.02, 0.33)
        }
        return RoundVideoFace(leftEye: CGPoint(x: 0.5 - eyeDistance / 2.0, y: y), rightEye: CGPoint(x: 0.5 + eyeDistance / 2.0, y: y), eyeDistance: eyeDistance, smile: 0.7, openMouth: 0.7)
    }

    /// The effect without a camera behind it: no darkening of the edges.
    func pictureSprites(time: Double, age: Double) -> [RoundVideoSprite] {
        return RoundVideoMaskScene.sprites(mask: self, time: time, age: age, face: self.pictureFace).filter { sprite in
            if case .tint = sprite.picture {
                return false
            }
            return true
        }
    }
}

private extension RoundVideoMask {
    /// The part of the effect that stands for it in the pattern.
    var patternSymbol: RoundVideoSpritePicture {
        switch self {
        case .pixelShades, .santaHat, .tonRush, .goldCrown, .venice, .catEars, .chrome, .reindeerAntlers:
            return .artwork(self)
        case .heartPop:
            return .heart
        case .shades:
            return .shades
        case .blush:
            return .glint(0xffffff)
        case .morpho:
            return .butterflyWing(warm: false)
        case .volt:
            return .bolt(variant: 0, cold: false)
        case .orbit:
            return .planet(1, ringed: true)
        case .dragon:
            return .horn
        case .neonVisor:
            return .neonVisor
        case .starAura:
            return .goldStar
        case .hologram:
            return .reticle
        case .halo:
            return .haloRing
        }
    }
}

/// The pictures of the effects: `RoundVideoMasks/<id>` from the app's images, and what is drawn in code. The first two
/// masks have a drawn stand-in too.
final class RoundVideoMaskArtwork {
    static let shared = RoundVideoMaskArtwork()
    static let queue = DispatchQueue(label: "RoundVideoMaskArtwork", qos: .userInitiated)

    private let lock = NSLock()
    private var images: [RoundVideoMask: CGImage] = [:]
    private var pictures: [RoundVideoMask: UIImage] = [:]
    private var patternPictures: [RoundVideoMask: UIImage] = [:]
    private var spriteImages: [RoundVideoSpritePicture: CGImage] = [:]
    private var cachedSnowflake: CGImage?

    private init() {
    }

    func image(for picture: RoundVideoSpritePicture) -> CGImage? {
        self.lock.lock()
        defer { self.lock.unlock() }
        if let image = self.spriteImages[picture] {
            return image
        }
        let image = picture.makeImage(artwork: { self.lockedImage(for: $0) }, snowflake: { self.lockedSnowflake() })
        self.spriteImages[picture] = image
        return image
    }

    /// Draws what the effect will need, so that putting it on does not stutter.
    func prepare(_ mask: RoundVideoMask) {
        Self.queue.async {
            for step in 0 ..< 60 {
                for sprite in RoundVideoMaskScene.sprites(mask: mask, time: Double(step) * 0.1, age: step == 0 ? 0.3 : 10.0, face: mask.pictureFace) {
                    let _ = self.image(for: sprite.picture)
                }
            }
        }
    }

    func cachedPicture(for mask: RoundVideoMask) -> UIImage? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.pictures[mask]
    }

    func picture(for mask: RoundVideoMask) -> UIImage? {
        if let picture = self.cachedPicture(for: mask) {
            return picture
        }
        let side: CGFloat = 264.0
        let image = Self.draw(side: side) { context in
            drawRoundVideoSprites(mask.pictureSprites(time: 3.3, age: 10.0), face: mask.pictureFace, side: side, context: context, image: { self.image(for: $0) })
        }
        let picture = image.map { UIImage(cgImage: $0, scale: 3.0, orientation: .up) }
        self.lock.lock()
        self.pictures[mask] = picture
        self.lock.unlock()
        return picture
    }

    /// Called on `queue` only.
    func patternPicture(for mask: RoundVideoMask) -> UIImage? {
        if let picture = self.patternPictures[mask] {
            return picture
        }
        guard let symbol = self.image(for: mask.patternSymbol) else {
            return nil
        }
        // A butterfly is drawn as one wing.
        let isMirrored = mask == .morpho
        let side = 96
        let aspect = CGFloat(symbol.height) / CGFloat(symbol.width)

        func pixels(_ rect: CGRect) -> [UInt8]? {
            var data = [UInt8](repeating: 0, count: side * side * 4)
            let isDrawn = data.withUnsafeMutableBytes { buffer -> Bool in
                guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                    return false
                }
                context.interpolationQuality = .high
                context.draw(symbol, in: rect)
                return true
            }
            return isDrawn ? data : nil
        }

        // The picture has empty space around the symbol: find the symbol, then draw it over the whole square.
        let full = CGSize(width: min(1.0, 1.0 / aspect) * CGFloat(side), height: min(1.0, aspect) * CGFloat(side))
        guard let measured = pixels(CGRect(origin: .zero, size: full)) else {
            return nil
        }
        var (minX, minY, maxX, maxY) = (side, side, -1, -1)
        for y in 0 ..< side {
            for x in 0 ..< side where measured[(y * side + x) * 4 + 3] > 150 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                // The rows of the bitmap go down, the context's axis goes up.
                minY = min(minY, side - 1 - y)
                maxY = max(maxY, side - 1 - y)
            }
        }
        guard maxX >= minX, maxY >= minY else {
            return nil
        }
        let found = CGRect(x: CGFloat(minX), y: CGFloat(minY), width: CGFloat(maxX - minX + 1), height: CGFloat(maxY - minY + 1))
        let available = CGSize(width: CGFloat(side) * (isMirrored ? 0.5 : 1.0), height: CGFloat(side))
        let scale = min(available.width / found.width, available.height / found.height)
        let offset = CGPoint(x: isMirrored ? available.width : (available.width - found.width * scale) / 2.0, y: (available.height - found.height * scale) / 2.0)
        guard var data = pixels(CGRect(x: offset.x - found.minX * scale, y: offset.y - found.minY * scale, width: full.width * scale, height: full.height * scale)) else {
            return nil
        }

        // One color; what is dark in a bright symbol stays visible as a thinner tone.
        let isDark = mask == .pixelShades || mask == .shades
        for y in 0 ..< side {
            for x in 0 ..< side {
                let i = (y * side + x) * 4
                let alpha = CGFloat(data[i + 3]) / 255.0
                var value: CGFloat = 0.0
                if alpha > 0.0 {
                    let brightness = CGFloat(max(data[i], data[i + 1], data[i + 2])) / 255.0 / alpha
                    value = max(0.0, min(1.0, (alpha - 0.45) / 0.35)) * (isDark ? 1.0 : 0.45 + 0.55 * min(1.0, brightness))
                }
                let byte = UInt8(max(0.0, min(255.0, value * 255.0)))
                data[i] = byte
                data[i + 1] = byte
                data[i + 2] = byte
                data[i + 3] = byte
            }
        }
        if isMirrored {
            for y in 0 ..< side {
                for x in 0 ..< side / 2 {
                    let source = (y * side + side - 1 - x) * 4
                    let target = (y * side + x) * 4
                    for c in 0 ..< 4 {
                        data[target + c] = data[source + c]
                    }
                }
            }
        }
        let image = data.withUnsafeMutableBytes { buffer in
            return CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
        let picture = image.map { UIImage(cgImage: $0, scale: 3.0, orientation: .up) }
        self.patternPictures[mask] = picture
        return picture
    }

    private func lockedImage(for mask: RoundVideoMask) -> CGImage? {
        if let image = self.images[mask] {
            return image
        }
        let image: CGImage?
        if let bundleImage = UIImage(bundleImageName: "RoundVideoMasks/\(mask.rawValue)")?.cgImage {
            image = bundleImage
        } else {
            image = Self.draw(side: RoundVideoMaskCanvas.side) { context in
                switch mask {
                case .pixelShades:
                    Self.drawPixelShades(context)
                case .santaHat:
                    Self.drawSantaHat(context)
                default:
                    break
                }
            }
        }
        self.images[mask] = image
        return image
    }

    private func lockedSnowflake() -> CGImage? {
        if let cachedSnowflake = self.cachedSnowflake {
            return cachedSnowflake
        }
        let image = UIImage(bundleImageName: "RoundVideoMasks/snowflake")?.cgImage ?? Self.draw(side: 64.0) { context in
            context.setStrokeColor(UIColor.white.cgColor)
            context.setLineWidth(5.0)
            context.setLineCap(.round)
            for arm in 0 ..< 6 {
                context.saveGState()
                context.translateBy(x: 32.0, y: 32.0)
                context.rotate(by: CGFloat(arm) * .pi / 3.0)
                context.move(to: .zero)
                context.addLine(to: CGPoint(x: 0.0, y: -27.0))
                context.move(to: CGPoint(x: -8.0, y: -23.0))
                context.addLine(to: CGPoint(x: 0.0, y: -15.0))
                context.addLine(to: CGPoint(x: 8.0, y: -23.0))
                context.strokePath()
                context.restoreGState()
            }
        }
        self.cachedSnowflake = image
        return image
    }

    /// Draws with y down, as the canvas has it.
    private static func draw(side: CGFloat, _ f: (CGContext) -> Void) -> CGImage? {
        guard let context = CGContext(data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else {
            return nil
        }
        context.translateBy(x: 0.0, y: side)
        context.scaleBy(x: 1.0, y: -1.0)
        f(context)
        return context.makeImage()
    }

    private static func drawPixelShades(_ context: CGContext) {
        // Blocks of 20: "#" frame, "o" highlight. 24 blocks wide, from x 272 to x 752.
        let rows = [
            "########################",
            "########################",
            ".##o#o#####..##o#o#####.",
            ".###o#o####..###o#o####.",
            ".####o#o###..####o#o###.",
            "..########....########..",
            "...######......######..."
        ]
        let block: CGFloat = 20.0
        for (y, row) in rows.enumerated() {
            for (x, character) in row.enumerated() where character != "." {
                context.setFillColor((character == "o" ? UIColor.white : UIColor.black).cgColor)
                context.fill(CGRect(x: 272.0 + CGFloat(x) * block, y: 540.0 + CGFloat(y) * block, width: block, height: block))
            }
        }
    }

    private static func drawSantaHat(_ context: CGContext) {
        let red = CGMutablePath()
        red.move(to: CGPoint(x: 268.0, y: 330.0))
        red.addCurve(to: CGPoint(x: 560.0, y: 40.0), control1: CGPoint(x: 290.0, y: 150.0), control2: CGPoint(x: 420.0, y: 40.0))
        red.addCurve(to: CGPoint(x: 800.0, y: 270.0), control1: CGPoint(x: 690.0, y: 40.0), control2: CGPoint(x: 790.0, y: 130.0))
        red.addCurve(to: CGPoint(x: 700.0, y: 190.0), control1: CGPoint(x: 775.0, y: 230.0), control2: CGPoint(x: 740.0, y: 200.0))
        red.addCurve(to: CGPoint(x: 756.0, y: 330.0), control1: CGPoint(x: 735.0, y: 230.0), control2: CGPoint(x: 755.0, y: 280.0))
        red.closeSubpath()
        context.saveGState()
        context.addPath(red)
        context.clip()
        let colors = [UIColor(red: 0.95, green: 0.20, blue: 0.20, alpha: 1.0).cgColor, UIColor(red: 0.66, green: 0.05, blue: 0.09, alpha: 1.0).cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
            context.drawLinearGradient(gradient, start: CGPoint(x: 400.0, y: 40.0), end: CGPoint(x: 620.0, y: 350.0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        context.restoreGState()

        func fur(_ centers: [(CGFloat, CGFloat, CGFloat)]) {
            context.setFillColor(UIColor(white: 0.84, alpha: 1.0).cgColor)
            for (x, y, radius) in centers {
                context.fillEllipse(in: CGRect(x: x - radius, y: y - radius + 6.0, width: radius * 2.0, height: radius * 2.0))
            }
            context.setFillColor(UIColor(white: 0.98, alpha: 1.0).cgColor)
            for (x, y, radius) in centers {
                context.fillEllipse(in: CGRect(x: x - radius, y: y - radius - 2.0, width: radius * 2.0, height: radius * 2.0 - 4.0))
            }
        }
        fur((0 ... 12).map { index in
            let t = CGFloat(index) / 12.0
            let arc = sin(t * .pi)
            return (262.0 + t * 500.0, 342.0 - arc * 26.0, 40.0)
        })
        fur([(800.0, 296.0, 48.0)])
    }
}

/// Draws a mask into a recorded frame.
final class RoundVideoMaskRenderer {
    let mask: RoundVideoMask
    private let startTime: Double

    init(mask: RoundVideoMask, startTime: Double) {
        self.mask = mask
        self.startTime = startTime
    }

    func render(into pixelBuffer: CVPixelBuffer, face: RoundVideoFace?, time: Double) {
        guard CVPixelBufferLockBaseAddress(pixelBuffer, []) == kCVReturnSuccess else {
            return
        }
        defer {
            CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
        }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(pixelBuffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return
        }
        let side = CGFloat(min(width, height))
        context.translateBy(x: 0.0, y: CGFloat(height))
        context.scaleBy(x: 1.0, y: -1.0)
        // The frame is white outside the circle, and stays so.
        context.addEllipse(in: CGRect(x: 0.0, y: 0.0, width: side, height: side))
        context.clip()
        context.interpolationQuality = .medium
        let sprites = visibleRoundVideoSprites(mask: self.mask, time: time, age: time - self.startTime, face: face)
        drawRoundVideoSprites(sprites, face: face ?? self.mask.pictureFace, side: side, context: context, image: { RoundVideoMaskArtwork.shared.image(for: $0) })
    }
}

/// Without a face only what fills the whole frame is left.
private func visibleRoundVideoSprites(mask: RoundVideoMask, time: Double, age: Double, face: RoundVideoFace?) -> [RoundVideoSprite] {
    if let face {
        return RoundVideoMaskScene.sprites(mask: mask, time: time, age: age, face: face)
    }
    return RoundVideoMaskScene.sprites(mask: mask, time: time, age: age, face: mask.pictureFace).filter { $0.space == .frame }
}

/// Moves layers as the scene says.
private final class RoundVideoSpriteLayers {
    private let container: CALayer
    private var layers: [(layer: CALayer, picture: RoundVideoSpritePicture?)] = []

    init(container: CALayer) {
        self.container = container
    }

    func update(sprites: [RoundVideoSprite], face: RoundVideoFace, side: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        while self.layers.count < sprites.count {
            let layer = CALayer()
            layer.bounds = CGRect(x: 0.0, y: 0.0, width: 1.0, height: 1.0)
            layer.position = .zero
            self.container.addSublayer(layer)
            self.layers.append((layer, nil))
        }
        for index in self.layers.indices {
            let layer = self.layers[index].layer
            guard index < sprites.count, sprites[index].alpha > 0.01 else {
                layer.isHidden = true
                continue
            }
            let sprite = sprites[index]
            if self.layers[index].picture != sprite.picture {
                self.layers[index].picture = sprite.picture
                layer.contents = RoundVideoMaskArtwork.shared.image(for: sprite.picture)
            }
            layer.isHidden = false
            layer.opacity = Float(min(1.0, sprite.alpha))
            layer.setAffineTransform(sprite.transform(face: face, side: side))
        }
        CATransaction.commit()
    }
}

/// The mask over the live preview, moved by the same faces and the same clock as the recorded one.
final class RoundVideoMaskOverlayView: UIView {
    private lazy var spriteLayers = RoundVideoSpriteLayers(container: self.layer)
    private var displayLink: CADisplayLink?
    private var startTime: Double = 0.0

    var faceSource: (() -> RoundVideoFace?)?

    var appliedMask: RoundVideoMask? {
        didSet {
            if self.appliedMask != oldValue {
                self.startTime = CACurrentMediaTime()
                self.updateDisplayLink()
                self.tick()
            }
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)

        self.isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        self.displayLink?.invalidate()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        self.updateDisplayLink()
    }

    private func updateDisplayLink() {
        if self.appliedMask != nil && self.window != nil {
            if self.displayLink == nil {
                self.displayLink = makeRoundVideoMaskDisplayLink { [weak self] in
                    self?.tick()
                }
            }
        } else {
            self.displayLink?.invalidate()
            self.displayLink = nil
        }
    }

    private func tick() {
        let side = min(self.bounds.width, self.bounds.height)
        guard side > 0.0 else {
            return
        }
        guard let mask = self.appliedMask else {
            self.spriteLayers.update(sprites: [], face: RoundVideoMask.pixelShades.pictureFace, side: side)
            return
        }
        let time = CACurrentMediaTime()
        let face = self.faceSource?()
        self.spriteLayers.update(sprites: visibleRoundVideoSprites(mask: mask, time: time, age: time - self.startTime, face: face), face: face ?? mask.pictureFace, side: side)
    }
}

/// An effect playing on its own, without a camera: in the catalog and on its card.
public final class RoundVideoMaskPreviewView: UIView {
    private lazy var spriteLayers = RoundVideoSpriteLayers(container: self.layer)
    private var displayLink: CADisplayLink?
    private var startTime: Double = 0.0

    public var effect: RoundVideoMask? {
        didSet {
            if self.effect != oldValue {
                self.startTime = CACurrentMediaTime()
                self.updateDisplayLink()
                self.tick()
            }
        }
    }

    override public init(frame: CGRect) {
        super.init(frame: frame)

        self.isUserInteractionEnabled = false
    }

    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        self.displayLink?.invalidate()
    }

    override public func didMoveToWindow() {
        super.didMoveToWindow()
        self.updateDisplayLink()
    }

    private func updateDisplayLink() {
        if self.effect != nil && self.window != nil {
            if self.displayLink == nil {
                self.displayLink = makeRoundVideoMaskDisplayLink { [weak self] in
                    self?.tick()
                }
            }
        } else {
            self.displayLink?.invalidate()
            self.displayLink = nil
        }
    }

    private func tick() {
        let side = min(self.bounds.width, self.bounds.height)
        guard side > 0.0, let mask = self.effect else {
            return
        }
        let time = CACurrentMediaTime()
        self.spriteLayers.update(sprites: mask.pictureSprites(time: time, age: time - self.startTime), face: mask.pictureFace, side: side)
    }
}

private func makeRoundVideoMaskDisplayLink(_ f: @escaping () -> Void) -> CADisplayLink {
    let displayLink = CADisplayLink(target: RoundVideoMaskDisplayLinkTarget(f), selector: #selector(RoundVideoMaskDisplayLinkTarget.tick))
    displayLink.add(to: .main, forMode: .common)
    return displayLink
}

/// A display link keeps its target alive, and would keep the view.
private final class RoundVideoMaskDisplayLinkTarget: NSObject {
    private let f: () -> Void

    init(_ f: @escaping () -> Void) {
        self.f = f
        super.init()
    }

    @objc func tick() {
        self.f()
    }
}
