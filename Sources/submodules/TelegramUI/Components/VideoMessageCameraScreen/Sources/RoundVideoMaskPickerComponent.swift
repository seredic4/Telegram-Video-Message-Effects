import Foundation
import UIKit
import Display
import ComponentFlow
import TelegramPresentationData
import CameraNeo
import RoundVideoMaskScreen
import GlassBackgroundComponent

private var cachedDefaultIcon: (color: UIColor, image: UIImage?)?

/// Marks the effect that the camera always opens with.
private func roundVideoDefaultMaskIcon(theme: PresentationTheme) -> UIImage? {
    let color = UIColor(rgb: 0x34c759)
    if let cachedDefaultIcon, cachedDefaultIcon.color == color {
        return cachedDefaultIcon.image
    }
    let image = generateImage(CGSize(width: 20.0, height: 20.0), rotatedContext: { size, context in
        context.clear(CGRect(origin: .zero, size: size))
        context.setFillColor(color.cgColor)
        context.fillEllipse(in: CGRect(origin: .zero, size: size))
        if let icon = generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Pin"), color: .white) {
            UIGraphicsPushContext(context)
            icon.draw(in: CGRect(x: 3.0, y: 3.0, width: 14.0, height: 14.0))
            UIGraphicsPopContext()
        }
    })
    cachedDefaultIcon = (color, image)
    return image
}

/// Does not hold the touches back from the scroll view it lies in.
final class RoundVideoMaskScrollView: UIScrollView {
    override init(frame: CGRect) {
        super.init(frame: frame)

        self.contentInsetAdjustmentBehavior = .never
        self.showsHorizontalScrollIndicator = false
        self.showsVerticalScrollIndicator = false
        self.scrollsToTop = false
        self.delaysContentTouches = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesShouldCancel(in view: UIView) -> Bool {
        return true
    }
}

/// A button that gives way a little under the finger.
class RoundVideoMaskButton: HighlightTrackingButton {
    var action: (() -> Void)?
    /// On a hold, in place of the tap.
    var holdAction: ((UIView) -> Void)? {
        didSet {
            if self.holdAction != nil && self.holdRecognizer == nil {
                let holdRecognizer = UILongPressGestureRecognizer(target: self, action: #selector(self.held(_:)))
                holdRecognizer.minimumPressDuration = 0.35
                self.holdRecognizer = holdRecognizer
                self.addGestureRecognizer(holdRecognizer)
            }
        }
    }
    private var holdRecognizer: UILongPressGestureRecognizer?

    override init(frame: CGRect) {
        super.init(frame: frame)

        self.addTarget(self, action: #selector(self.pressed), for: .touchUpInside)
        self.highligthedChanged = { [weak self] highlighted in
            guard let self else {
                return
            }
            UIView.animate(withDuration: highlighted ? 0.15 : 0.4, delay: 0.0, usingSpringWithDamping: highlighted ? 1.0 : 0.55, initialSpringVelocity: 0.0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
                self.transform = highlighted ? CGAffineTransform(scaleX: 0.92, y: 0.92) : .identity
            })
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func pressed() {
        self.action?()
    }

    @objc private func held(_ recognizer: UILongPressGestureRecognizer) {
        if case .began = recognizer.state {
            self.holdAction?(self)
        }
    }
}

/// The row of effects under the circle: the catalog's button, no effect, and the effects.
final class RoundVideoMaskPickerComponent: Component {
    static let diameter: CGFloat = 72.0
    static let itemSize = CGSize(width: diameter, height: diameter + 23.0)
    private static let spacing: CGFloat = 10.0
    private static let sideInset: CGFloat = 16.0

    let theme: PresentationTheme
    let strings: RoundVideoMaskStrings
    let selectedMask: RoundVideoMask?
    let ownedMasks: Set<RoundVideoMask>
    let defaultMask: RoundVideoMask?
    let action: (RoundVideoMask?) -> Void
    let openMenu: (RoundVideoMask, UIView) -> Void
    /// Nil where there is no room for the catalog.
    let openCatalog: (() -> Void)?

    init(theme: PresentationTheme, strings: RoundVideoMaskStrings, selectedMask: RoundVideoMask?, ownedMasks: Set<RoundVideoMask>, defaultMask: RoundVideoMask?, action: @escaping (RoundVideoMask?) -> Void, openMenu: @escaping (RoundVideoMask, UIView) -> Void, openCatalog: (() -> Void)?) {
        self.theme = theme
        self.strings = strings
        self.selectedMask = selectedMask
        self.ownedMasks = ownedMasks
        self.defaultMask = defaultMask
        self.action = action
        self.openMenu = openMenu
        self.openCatalog = openCatalog
    }

    static func ==(lhs: RoundVideoMaskPickerComponent, rhs: RoundVideoMaskPickerComponent) -> Bool {
        return lhs.theme === rhs.theme && lhs.selectedMask == rhs.selectedMask && lhs.ownedMasks == rhs.ownedMasks && lhs.defaultMask == rhs.defaultMask && (lhs.openCatalog == nil) == (rhs.openCatalog == nil)
    }

    private final class ItemView: RoundVideoMaskButton {
        private let backdropView = UIImageView()
        private let pictureView = UIImageView()
        private let nameLabel = UILabel()
        private let starView = UIImageView()
        private let defaultView = UIImageView()
        private let selectionView = UIView()
        private var glassView: GlassBackgroundView?

        override init(frame: CGRect) {
            super.init(frame: frame)

            self.backdropView.clipsToBounds = true
            for view in [self.backdropView, self.pictureView, self.selectionView, self.nameLabel, self.starView, self.defaultView] {
                view.isUserInteractionEnabled = false
                self.addSubview(view)
            }
            self.pictureView.contentMode = .scaleAspectFit
            self.nameLabel.textAlignment = .center
            self.nameLabel.lineBreakMode = .byTruncatingTail
            self.nameLabel.isAccessibilityElement = false
            self.starView.contentMode = .scaleAspectFit
            self.starView.backgroundColor = UIColor.black.withAlphaComponent(0.64)
            self.starView.layer.cornerRadius = 9.0
            self.starView.clipsToBounds = true
            self.selectionView.layer.borderWidth = 2.5
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func update(mask: RoundVideoMask, isSelected: Bool, isOwned: Bool, isDefault: Bool, theme: PresentationTheme, transition: ComponentTransition) {
            let side = RoundVideoMaskPickerComponent.diameter
            let bounds = CGRect(x: 0, y: 0, width: side, height: side)
            self.backdropView.image = roundVideoMaskBackdrop(mask)
            if self.pictureView.image == nil {
                mask.loadPicture { [weak self] image in
                    self?.pictureView.image = image
                }
            }
            self.pictureView.frame = bounds.insetBy(dx: 7.0, dy: 7.0)
            self.starView.isHidden = !mask.isCollectible
            if self.starView.image == nil {
                self.starView.image = UIImage(bundleImageName: "Premium/Stars/StarSmall")
            }
            self.starView.frame = CGRect(x: bounds.width - 18.0, y: bounds.height - 18.0, width: 18.0, height: 18.0)
            self.defaultView.image = roundVideoDefaultMaskIcon(theme: theme)
            self.defaultView.bounds = CGRect(x: 0.0, y: 0.0, width: 20.0, height: 20.0)
            self.defaultView.center = CGPoint(x: bounds.width - 10.0, y: 10.0)
            transition.setAlpha(view: self.defaultView, alpha: isDefault ? 1.0 : 0.0)
            transition.setScale(view: self.defaultView, scale: isDefault ? 1.0 : 0.01)
            self.updateSelection(isSelected: isSelected, theme: theme, bounds: bounds, transition: transition)
            self.nameLabel.text = mask.title
            self.accessibilityLabel = mask.title
        }

        func update(iconName: String, title: String, isSelected: Bool, theme: PresentationTheme, transition: ComponentTransition) {
            let side = RoundVideoMaskPickerComponent.diameter
            let bounds = CGRect(x: 0, y: 0, width: side, height: side)
            let glassView: GlassBackgroundView
            if let current = self.glassView {
                glassView = current
            } else {
                glassView = GlassBackgroundView(frame: bounds)
                glassView.isUserInteractionEnabled = false
                self.insertSubview(glassView, at: 0)
                self.glassView = glassView
            }
            glassView.frame = bounds
            glassView.update(size: bounds.size, cornerRadius: bounds.height / 2.0, isDark: theme.overallDarkAppearance, tintColor: .init(kind: .panel), transition: .immediate)
            self.pictureView.contentMode = .center
            self.pictureView.image = generateTintedImage(image: UIImage(bundleImageName: iconName), color: theme.chat.inputPanel.panelControlColor)
            self.pictureView.frame = bounds
            self.starView.isHidden = true
            self.updateSelection(isSelected: isSelected, theme: theme, bounds: bounds, transition: transition)
            self.nameLabel.text = title
            self.accessibilityLabel = title
        }

        private func updateSelection(isSelected: Bool, theme: PresentationTheme, bounds: CGRect, transition: ComponentTransition) {
            self.nameLabel.frame = CGRect(x: 0, y: bounds.maxY + 4.0, width: bounds.width, height: 18.0)
            self.nameLabel.font = isSelected ? Font.semibold(12.0) : Font.medium(12.0)
            self.nameLabel.textColor = theme.chat.inputPanel.panelControlColor
            let inset: CGFloat = isSelected ? 5.0 : 0.0
            transition.setFrame(view: self.backdropView, frame: bounds.insetBy(dx: inset, dy: inset))
            transition.setCornerRadius(layer: self.backdropView.layer, cornerRadius: bounds.height / 2.0 - inset)
            self.selectionView.frame = bounds
            self.selectionView.layer.cornerRadius = bounds.height / 2.0
            self.selectionView.layer.borderColor = theme.list.itemAccentColor.cgColor
            transition.setAlpha(view: self.selectionView, alpha: isSelected ? 1.0 : 0.0)
            self.isSelected = isSelected
            self.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }

    final class View: UIView {
        private let maskedView = UIView()
        private let scrollView = RoundVideoMaskScrollView()
        private let catalogView = ItemView()
        private let edgeMask = CAGradientLayer()
        private let noneView = ItemView()
        private var maskViews: [RoundVideoMask: ItemView] = [:]
        private var component: RoundVideoMaskPickerComponent?

        override init(frame: CGRect) {
            super.init(frame: frame)

            let maskedView = self.maskedView
            maskedView.layer.mask = self.edgeMask
            self.edgeMask.startPoint = CGPoint(x: 0.0, y: 0.5)
            self.edgeMask.endPoint = CGPoint(x: 1.0, y: 0.5)
            self.addSubview(maskedView)
            maskedView.addSubview(self.scrollView)
            self.addSubview(self.catalogView)
            self.scrollView.addSubview(self.noneView)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func update(component: RoundVideoMaskPickerComponent, availableSize: CGSize, transition: ComponentTransition) -> CGSize {
            let previousComponent = self.component
            self.component = component

            let itemSize = RoundVideoMaskPickerComponent.itemSize
            var x = RoundVideoMaskPickerComponent.sideInset
            func place(_ view: UIView) {
                view.bounds = CGRect(origin: .zero, size: itemSize)
                view.center = CGPoint(x: x + itemSize.width / 2.0, y: itemSize.height / 2.0)
                x += itemSize.width + RoundVideoMaskPickerComponent.spacing
            }

            self.catalogView.isHidden = component.openCatalog == nil
            if component.openCatalog != nil {
                // It stays in reach wherever the row is scrolled to.
                place(self.catalogView)
                x = RoundVideoMaskPickerComponent.spacing
                self.catalogView.update(iconName: "Chat/Input/Media/EntityInputMasksIcon", title: component.strings.effects, isSelected: false, theme: component.theme, transition: .immediate)
                self.catalogView.action = { [weak self] in
                    self?.component?.openCatalog?()
                }
            }
            place(self.noneView)
            self.noneView.update(iconName: "Chat/Context Menu/Ban", title: component.strings.noEffect, isSelected: component.selectedMask == nil, theme: component.theme, transition: transition)
            self.noneView.action = { [weak self] in
                self?.component?.action(nil)
            }
            var selectedCenter = self.noneView.center.x
            for mask in RoundVideoMask.allCases {
                let view: ItemView
                if let current = self.maskViews[mask] {
                    view = current
                } else {
                    view = ItemView()
                    view.action = { [weak self] in
                        self?.component?.action(mask)
                    }
                    view.holdAction = { [weak self] sourceView in
                        self?.component?.openMenu(mask, sourceView)
                    }
                    self.maskViews[mask] = view
                    self.scrollView.addSubview(view)
                }
                place(view)
                view.update(mask: mask, isSelected: mask == component.selectedMask, isOwned: component.ownedMasks.contains(mask), isDefault: mask == component.defaultMask, theme: component.theme, transition: transition)
                if mask == component.selectedMask {
                    selectedCenter = view.center.x
                }
            }

            let scrollX = component.openCatalog == nil ? 0.0 : RoundVideoMaskPickerComponent.sideInset + itemSize.width
            let size = CGSize(width: availableSize.width, height: itemSize.height)
            let scrollWidth = size.width - scrollX
            self.maskedView.frame = CGRect(x: scrollX, y: 0.0, width: scrollWidth, height: size.height)
            self.scrollView.frame = self.maskedView.bounds
            // The effects fade out before they reach the catalog's button.
            let fade = component.openCatalog == nil ? 0.0 : 24.0 / max(1.0, scrollWidth)
            self.edgeMask.frame = self.maskedView.bounds
            self.edgeMask.colors = [UIColor(white: 0.0, alpha: fade == 0.0 ? 1.0 : 0.0).cgColor, UIColor.black.cgColor, UIColor.black.cgColor]
            self.edgeMask.locations = [0.0, NSNumber(value: Double(fade)), 1.0]
            let contentSize = CGSize(width: x - RoundVideoMaskPickerComponent.spacing + RoundVideoMaskPickerComponent.sideInset, height: size.height)
            if self.scrollView.contentSize != contentSize {
                self.scrollView.contentSize = contentSize
            }
            if previousComponent == nil || previousComponent?.selectedMask != component.selectedMask {
                // The chosen effect comes to the middle, its neighbours stay in reach.
                let offset = max(0.0, min(selectedCenter - scrollWidth / 2.0, contentSize.width - scrollWidth))
                self.scrollView.setContentOffset(CGPoint(x: offset, y: 0.0), animated: previousComponent != nil)
            }
            return size
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, transition: transition)
    }
}

/// The name of the effect that is on, and its price where it has to be bought.
final class RoundVideoMaskCaptionComponent: Component {
    let theme: PresentationTheme
    let strings: RoundVideoMaskStrings
    let mask: RoundVideoMask
    let isOwned: Bool
    let buy: () -> Void

    init(theme: PresentationTheme, strings: RoundVideoMaskStrings, mask: RoundVideoMask, isOwned: Bool, buy: @escaping () -> Void) {
        self.theme = theme
        self.strings = strings
        self.mask = mask
        self.isOwned = isOwned
        self.buy = buy
    }

    static func ==(lhs: RoundVideoMaskCaptionComponent, rhs: RoundVideoMaskCaptionComponent) -> Bool {
        return lhs.theme === rhs.theme && lhs.mask == rhs.mask && lhs.isOwned == rhs.isOwned
    }

    final class View: RoundVideoMaskButton {
        private let label = UILabel()
        private let purchase = UILabel()

        override init(frame: CGRect) {
            super.init(frame: frame)
            self.addSubview(self.label)
            self.addSubview(self.purchase)
            self.label.lineBreakMode = .byTruncatingTail
            self.label.textColor = .white
            self.label.font = Font.medium(13.0)
            self.purchase.layer.cornerRadius = 14.0
            self.purchase.clipsToBounds = true
            self.purchase.textAlignment = .center
            self.isAccessibilityElement = true
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func update(component: RoundVideoMaskCaptionComponent, maxWidth: CGFloat) -> CGSize {
            if let previous = self.label.text, previous != component.mask.title, !UIAccessibility.isReduceMotionEnabled {
                UIView.transition(with: self.label, duration: 0.16, options: [.transitionCrossDissolve, .beginFromCurrentState], animations: {
                    self.label.text = component.mask.title
                })
            } else {
                self.label.text = component.mask.title
            }
            let colors = component.theme.list.itemCheckColors
            self.purchase.isHidden = component.isOwned
            self.purchase.backgroundColor = colors.fillColor
            self.purchase.attributedText = roundVideoMaskPriceText(component.strings.buy + " ", price: component.mask.price, font: Font.semibold(13.0), color: colors.foregroundColor)
            let actionWidth = component.isOwned ? 0.0 : min(max(0.0, maxWidth - 26.0), ceil(self.purchase.intrinsicContentSize.width) + 20.0)
            let trailing: CGFloat = component.isOwned ? 12.0 : 3.0
            let leading: CGFloat = component.isOwned ? 12.0 : 3.0
            self.label.isHidden = !component.isOwned
            let width: CGFloat = component.isOwned ? min(ceil(self.label.intrinsicContentSize.width), max(0.0, maxWidth - leading - trailing)) : 0.0
            let size = CGSize(width: width + leading + trailing + actionWidth, height: component.isOwned ? 26.0 : 34.0)
            self.clipsToBounds = true
            self.backgroundColor = UIColor.black.withAlphaComponent(0.55)
            self.layer.cornerRadius = size.height / 2.0
            self.label.frame = CGRect(x: 12.0, y: 0.0, width: width, height: size.height)
            self.purchase.frame = CGRect(x: size.width - actionWidth - 3.0, y: 3.0, width: actionWidth, height: 28.0)
            self.accessibilityTraits = component.isOwned ? .staticText : .button
            self.isUserInteractionEnabled = !component.isOwned
            self.accessibilityLabel = component.isOwned ? component.mask.title : "\(component.mask.title), \(component.strings.buy) \(component.mask.price)"
            self.action = component.buy
            return size
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, maxWidth: availableSize.width)
    }
}

/// `prefix`, a star and the price.
func roundVideoMaskPriceText(_ prefix: String, price: Int64, font: UIFont, color: UIColor) -> NSAttributedString {
    let text = NSMutableAttributedString(string: prefix, font: font, textColor: color)
    if let image = UIImage(bundleImageName: "Premium/Stars/StarSmall") {
        let attachment = NSTextAttachment()
        attachment.image = image
        let side = ceil(font.pointSize * 1.1)
        attachment.bounds = CGRect(x: 0.0, y: floorToScreenPixels((font.capHeight - side) / 2.0), width: side, height: side)
        text.append(NSAttributedString(attachment: attachment))
    }
    text.append(NSAttributedString(string: " \(price)", font: font, textColor: color))
    return text
}
