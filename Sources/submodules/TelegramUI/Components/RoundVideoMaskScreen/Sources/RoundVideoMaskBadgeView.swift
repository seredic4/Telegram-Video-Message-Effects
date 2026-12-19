import Foundation
import UIKit
import Display
import CameraNeo

private var cachedBackdrops: [RoundVideoMask: UIImage] = [:]

/// The light that stands behind the effect's picture, as on its card.
public func roundVideoMaskBackdrop(_ mask: RoundVideoMask) -> UIImage? {
    if let image = cachedBackdrops[mask] {
        return image
    }
    let image = generateImage(CGSize(width: 64.0, height: 64.0), opaque: true, rotatedContext: { size, context in
        let colors = [mask.backdrop.0.cgColor, mask.backdrop.1.cgColor] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) else {
            return
        }
        let center = CGPoint(x: size.width / 2.0, y: size.height * 0.45)
        context.drawRadialGradient(gradient, startCenter: center, startRadius: 0.0, endCenter: center, endRadius: size.width * 0.72, options: .drawsAfterEndLocation)
    })
    cachedBackdrops[mask] = image
    return image
}

/// The effect's picture on the edge of a sent video message. Opens the effect's card.
public final class RoundVideoMaskBadgeView: HighlightTrackingButton {
    public static let size = CGSize(width: 44.0, height: 44.0)

    private let backdropView = UIImageView()
    private let pictureView = UIImageView()
    private var effect: RoundVideoMask?

    public var action: (() -> Void)?

    override public init(frame: CGRect) {
        super.init(frame: frame)

        self.backdropView.clipsToBounds = true
        self.backdropView.layer.borderColor = UIColor.white.cgColor
        self.backdropView.layer.borderWidth = 2.0
        self.backdropView.layer.cornerRadius = Self.size.width / 2.0
        self.pictureView.contentMode = .scaleAspectFit
        for view in [self.backdropView, self.pictureView] {
            view.isUserInteractionEnabled = false
            self.addSubview(view)
        }
        self.backdropView.frame = CGRect(origin: .zero, size: Self.size)
        self.pictureView.frame = self.backdropView.frame.insetBy(dx: 6.0, dy: 6.0)
        self.accessibilityTraits = .button

        self.addTarget(self, action: #selector(self.pressed), for: .touchUpInside)
        self.highligthedChanged = { [weak self] highlighted in
            guard let self else {
                return
            }
            let scale: CGFloat = highlighted ? 0.9 : 1.0
            UIView.animate(withDuration: highlighted ? 0.15 : 0.4, delay: 0.0, usingSpringWithDamping: highlighted ? 1.0 : 0.55, initialSpringVelocity: 0.0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
                for view in [self.backdropView, self.pictureView] {
                    view.transform = CGAffineTransform(scaleX: scale, y: scale)
                }
            })
        }
    }

    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(mask: RoundVideoMask) {
        guard self.effect != mask else {
            return
        }
        self.effect = mask
        self.accessibilityLabel = mask.title
        self.backdropView.image = roundVideoMaskBackdrop(mask)
        self.pictureView.image = nil
        mask.loadPicture { [weak self] image in
            guard let self, self.effect == mask else {
                return
            }
            self.pictureView.image = image
        }
    }

    @objc private func pressed() {
        self.action?()
    }
}
