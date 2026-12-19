import Foundation
import UIKit
import Display
import ComponentFlow
import TelegramPresentationData
import AccountContext
import CameraNeo
import RoundVideoMaskStore
import RoundVideoMaskScreen
import GiftItemComponent
import TabSelectorComponent
import EdgeEffect
import ButtonComponent
import MultilineTextComponent

let roundVideoMaskCatalogTag = GenericComponentViewTag()

/// All the effects under the camera's preview: free ones, the ones for stars, and the user's own.
final class RoundVideoMaskCatalogComponent: Component {
    enum Filter: Int, CaseIterable {
        case all
        case free
        case paid
        case mine
    }

    let context: AccountContext
    let theme: PresentationTheme
    let strings: RoundVideoMaskStrings
    let presentationStrings: PresentationStrings
    /// What stands on the panel's lower part: the list scrolls on under it.
    let bottomInset: CGFloat
    let cornerRadius: CGFloat
    let showsContinue: Bool
    let selectedMask: RoundVideoMask?
    let ownedMasks: Set<RoundVideoMask>
    let defaultMask: RoundVideoMask?
    let action: (RoundVideoMask?) -> Void
    let openMenu: (RoundVideoMask, UIView) -> Void
    let collapse: () -> Void
    let proceed: () -> Void

    init(context: AccountContext, theme: PresentationTheme, strings: RoundVideoMaskStrings, presentationStrings: PresentationStrings, bottomInset: CGFloat, cornerRadius: CGFloat, showsContinue: Bool, selectedMask: RoundVideoMask?, ownedMasks: Set<RoundVideoMask>, defaultMask: RoundVideoMask?, action: @escaping (RoundVideoMask?) -> Void, openMenu: @escaping (RoundVideoMask, UIView) -> Void, collapse: @escaping () -> Void, proceed: @escaping () -> Void) {
        self.context = context
        self.theme = theme
        self.strings = strings
        self.presentationStrings = presentationStrings
        self.bottomInset = bottomInset
        self.cornerRadius = cornerRadius
        self.showsContinue = showsContinue
        self.selectedMask = selectedMask
        self.ownedMasks = ownedMasks
        self.defaultMask = defaultMask
        self.action = action
        self.openMenu = openMenu
        self.collapse = collapse
        self.proceed = proceed
    }

    static func ==(lhs: RoundVideoMaskCatalogComponent, rhs: RoundVideoMaskCatalogComponent) -> Bool {
        return lhs.theme === rhs.theme && lhs.presentationStrings === rhs.presentationStrings && lhs.bottomInset == rhs.bottomInset && lhs.cornerRadius == rhs.cornerRadius && lhs.showsContinue == rhs.showsContinue && lhs.selectedMask == rhs.selectedMask && lhs.ownedMasks == rhs.ownedMasks && lhs.defaultMask == rhs.defaultMask
    }

    /// An effect on a tile of the gift catalog.
    private final class TileView: RoundVideoMaskButton {
        static let height: CGFloat = 156.0
        private static let pictureSide: CGFloat = 88.0

        private let effect: RoundVideoMask?
        private let tile = ComponentView<Empty>()
        private let pictureView = UIImageView()
        private var playingView: RoundVideoMaskPreviewView?
        private var patternImage: UIImage?
        private var update: (() -> Void)?

        init(mask: RoundVideoMask?) {
            self.effect = mask

            super.init(frame: CGRect())

            self.pictureView.isUserInteractionEnabled = false
            if let mask {
                self.pictureView.contentMode = .scaleAspectFit
                mask.loadPicture { [weak self] image in
                    self?.pictureView.image = image
                }
                mask.loadPatternPicture { [weak self] image in
                    self?.patternImage = image
                    self?.update?()
                }
            } else {
                self.pictureView.contentMode = .center
                self.pictureView.image = generateTintedImage(image: UIImage(bundleImageName: "Chat/Context Menu/Ban"), color: .white)
            }
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func update(width: CGFloat, isSelected: Bool, component: RoundVideoMaskCatalogComponent, transition: ComponentTransition) {
            self.update = { [weak self] in
                self?.update(width: width, isSelected: isSelected, component: component, transition: .immediate)
            }
            let strings = component.strings
            let price: String
            let colors: (UIColor, UIColor)
            if let mask = self.effect {
                colors = mask.backdrop
                if mask == component.defaultMask {
                    price = strings.defaultEffect
                } else if !mask.isCollectible {
                    price = strings.freePrice
                } else if component.ownedMasks.contains(mask) {
                    price = strings.owned
                } else {
                    price = "# \(mask.price)"
                }
            } else {
                colors = (UIColor(rgb: 0xa9b4c2), UIColor(rgb: 0x77849a))
                price = strings.freePrice
            }
            let title = self.effect?.title ?? strings.noEffect

            let size = self.tile.update(
                transition: transition,
                component: AnyComponent(GiftItemComponent(
                    context: component.context,
                    style: .glass,
                    theme: component.theme,
                    strings: component.presentationStrings,
                    subject: .effect(GiftItemComponent.Effect(
                        centerColor: colors.0,
                        edgeColor: colors.1,
                        patternImage: self.patternImage,
                        price: price
                    )),
                    title: title,
                    isSelected: isSelected
                )),
                environment: {},
                containerSize: CGSize(width: width, height: Self.height)
            )
            if let tileView = self.tile.view {
                if tileView.superview == nil {
                    tileView.isUserInteractionEnabled = false
                    self.addSubview(tileView)
                    self.addSubview(self.pictureView)
                }
                tileView.frame = CGRect(origin: CGPoint(), size: size)
            }
            let pictureFrame = CGRect(x: floorToScreenPixels((width - Self.pictureSide) / 2.0), y: 6.0, width: Self.pictureSide, height: Self.pictureSide)
            self.pictureView.frame = pictureFrame

            // The chosen effect plays.
            if isSelected, let mask = self.effect {
                if self.playingView == nil {
                    let playingView = RoundVideoMaskPreviewView(frame: pictureFrame)
                    playingView.isUserInteractionEnabled = false
                    playingView.effect = mask
                    self.addSubview(playingView)
                    self.playingView = playingView
                    self.pictureView.isHidden = true
                }
                self.playingView?.frame = pictureFrame
            } else if let playingView = self.playingView {
                self.playingView = nil
                playingView.removeFromSuperview()
                self.pictureView.isHidden = false
            }

            self.accessibilityLabel = "\(title), \(price.replacingOccurrences(of: "# ", with: ""))"
            self.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }

    final class View: UIView, UIScrollViewDelegate, ComponentTaggedView {
        private let titleLabel = UILabel()
        private let collapseButton = RoundVideoMaskButton()
        private let tabSelector = ComponentView<Empty>()
        private let clippingView = UIView()
        private let scrollView = RoundVideoMaskScrollView()
        private let topEdgeEffectView = EdgeEffectView()
        private let bottomEdgeEffectView = EdgeEffectView()
        private let continueButton = ComponentView<Empty>()
        private let emptyLabel = UILabel()
        private let noneView = TileView(mask: nil)
        private var tileViews: [RoundVideoMask: TileView] = [:]

        private var filter: Filter = .all
        private var component: RoundVideoMaskCatalogComponent?
        private var size: CGSize?

        override init(frame: CGRect) {
            super.init(frame: frame)

            self.clippingView.clipsToBounds = true
            self.clippingView.layer.cornerRadius = 30.0
            self.clippingView.layer.cornerCurve = .continuous
            self.addSubview(self.clippingView)
            self.addSubview(self.titleLabel)
            self.addSubview(self.collapseButton)
            self.clippingView.addSubview(self.scrollView)
            self.scrollView.alwaysBounceVertical = true
            self.scrollView.delegate = self
            self.topEdgeEffectView.alpha = 0.0
            self.emptyLabel.numberOfLines = 0
            self.emptyLabel.textAlignment = .center
            self.clippingView.addSubview(self.emptyLabel)
            for edgeEffectView in [self.topEdgeEffectView, self.bottomEdgeEffectView] {
                edgeEffectView.isUserInteractionEnabled = false
                self.clippingView.addSubview(edgeEffectView)
            }

            self.collapseButton.action = { [weak self] in
                self?.component?.collapse()
            }
            self.noneView.action = { [weak self] in
                self?.component?.action(nil)
            }
            self.scrollView.addSubview(self.noneView)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        func matches(tag: Any) -> Bool {
            return (tag as AnyObject) === roundVideoMaskCatalogTag
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            self.updateTopEdge()
        }

        /// Nothing lies under the title until the list is scrolled, as in the gift catalog.
        private func updateTopEdge() {
            self.topEdgeEffectView.alpha = max(0.0, min(1.0, (self.scrollView.contentOffset.y + self.scrollView.contentInset.top) / 20.0))
        }

        private func setFilter(_ filter: Filter) {
            guard self.filter != filter, let component = self.component, let size = self.size else {
                return
            }
            self.filter = filter
            self.scrollView.setContentOffset(CGPoint(x: 0.0, y: -self.scrollView.contentInset.top), animated: false)
            let _ = self.update(component: component, availableSize: size, transition: .spring(duration: 0.4))
        }

        func update(component: RoundVideoMaskCatalogComponent, availableSize: CGSize, transition: ComponentTransition) -> CGSize {
            let previousComponent = self.component
            let themeUpdated = self.component?.theme !== component.theme
            self.component = component
            self.size = availableSize
            let theme = component.theme

            self.clippingView.backgroundColor = theme.list.blocksBackgroundColor

            self.titleLabel.attributedText = NSAttributedString(string: component.strings.effects, font: Font.semibold(17.0), textColor: theme.list.itemPrimaryTextColor)
            let titleSize = self.titleLabel.sizeThatFits(availableSize)
            self.titleLabel.frame = CGRect(x: floorToScreenPixels((availableSize.width - titleSize.width) / 2.0), y: 14.0, width: ceil(titleSize.width), height: titleSize.height)

            if themeUpdated {
                self.collapseButton.setImage(generateTintedImage(image: UIImage(bundleImageName: "Media Editor/DownArrow"), color: theme.list.itemSecondaryTextColor), for: .normal)
            }
            self.collapseButton.accessibilityLabel = component.strings.hideCatalog
            self.collapseButton.bounds = CGRect(x: 0.0, y: 0.0, width: 44.0, height: 44.0)
            self.collapseButton.center = CGPoint(x: availableSize.width - 28.0, y: 25.0)

            let titles: [(Filter, String)] = [
                (.all, component.strings.allEffects),
                (.free, component.strings.freeEffects),
                (.paid, component.strings.paidEffects),
                (.mine, component.strings.myEffects)
            ]
            let tabSelectorSize = self.tabSelector.update(
                transition: transition,
                component: AnyComponent(TabSelectorComponent(
                    context: component.context,
                    colors: TabSelectorComponent.Colors(
                        foreground: theme.list.itemPrimaryTextColor,
                        selection: theme.list.itemSecondaryTextColor.withMultipliedAlpha(0.15),
                        simple: true
                    ),
                    theme: theme,
                    items: titles.map { TabSelectorComponent.Item(id: AnyHashable($0.0.rawValue), title: $0.1) },
                    selectedId: AnyHashable(self.filter.rawValue),
                    setSelectedId: { [weak self] id in
                        guard let value = id.base as? Int, let filter = Filter(rawValue: value) else {
                            return
                        }
                        self?.setFilter(filter)
                    }
                )),
                environment: {},
                containerSize: CGSize(width: availableSize.width - 16.0, height: 50.0)
            )
            let tabSelectorY: CGFloat = 44.0
            if let view = self.tabSelector.view {
                if view.superview == nil {
                    self.addSubview(view)
                }
                transition.setFrame(view: view, frame: CGRect(origin: CGPoint(x: floorToScreenPixels((availableSize.width - tabSelectorSize.width) / 2.0), y: tabSelectorY), size: tabSelectorSize))
            }

            let listY = tabSelectorY + tabSelectorSize.height + 6.0
            self.clippingView.layer.cornerRadius = component.cornerRadius
            self.clippingView.frame = CGRect(origin: .zero, size: availableSize)
            self.scrollView.frame = self.clippingView.bounds
            let contentInset = UIEdgeInsets(top: listY, left: 0.0, bottom: component.bottomInset, right: 0.0)
            if self.scrollView.contentInset != contentInset {
                let isAtTop = self.scrollView.contentOffset.y <= -self.scrollView.contentInset.top
                self.scrollView.contentInset = contentInset
                if isAtTop {
                    self.scrollView.contentOffset = CGPoint(x: 0.0, y: -contentInset.top)
                }
            }

            let edgeColor = theme.list.blocksBackgroundColor
            let topEdgeFrame = CGRect(x: 0.0, y: 0.0, width: availableSize.width, height: listY + 14.0)
            self.topEdgeEffectView.frame = topEdgeFrame
            self.topEdgeEffectView.update(content: edgeColor, blur: true, alpha: 1.0, rect: topEdgeFrame, edge: .top, edgeSize: 26.0, transition: .immediate)
            let bottomEdgeHeight = max(40.0, min(component.bottomInset, 112.0) + 12.0)
            let bottomEdgeFrame = CGRect(x: 0.0, y: availableSize.height - bottomEdgeHeight, width: availableSize.width, height: bottomEdgeHeight)
            self.bottomEdgeEffectView.frame = bottomEdgeFrame
            self.bottomEdgeEffectView.update(content: edgeColor, blur: true, alpha: 1.0, rect: bottomEdgeFrame, edge: .bottom, edgeSize: bottomEdgeFrame.height, transition: .immediate)
            self.updateTopEdge()

            let visibleMasks = RoundVideoMask.allCases.filter { mask in
                switch self.filter {
                case .all:
                    return true
                case .free:
                    return !mask.isCollectible
                case .paid:
                    return mask.isCollectible
                case .mine:
                    return mask.isCollectible && component.ownedMasks.contains(mask)
                }
            }

            let columnCount = 3
            let sideInset: CGFloat = 16.0
            let spacing: CGFloat = 10.0
            let tileWidth = floor((availableSize.width - sideInset * 2.0 - spacing * CGFloat(columnCount - 1)) / CGFloat(columnCount))
            let tileSize = CGSize(width: tileWidth, height: TileView.height)
            var index = 0
            func place(_ view: TileView, isVisible: Bool) {
                let wasVisible = view.alpha > 0.0 && view.bounds.width > 0.0
                view.bounds = CGRect(origin: .zero, size: tileSize)
                if isVisible {
                    let center = CGPoint(
                        x: sideInset + CGFloat(index % columnCount) * (tileSize.width + spacing) + tileSize.width / 2.0,
                        y: 6.0 + CGFloat(index / columnCount) * (tileSize.height + spacing) + tileSize.height / 2.0
                    )
                    if wasVisible {
                        transition.setPosition(view: view, position: center)
                    } else {
                        view.center = center
                    }
                    index += 1
                }
                transition.setAlpha(view: view, alpha: isVisible ? 1.0 : 0.0)
                view.isUserInteractionEnabled = isVisible
            }

            place(self.noneView, isVisible: self.filter == .all)
            self.noneView.update(width: tileWidth, isSelected: component.selectedMask == nil, component: component, transition: transition)
            for mask in RoundVideoMask.allCases {
                let view: TileView
                if let current = self.tileViews[mask] {
                    view = current
                } else {
                    view = TileView(mask: mask)
                    view.action = { [weak self] in
                        self?.component?.action(mask)
                    }
                    view.holdAction = { [weak self] sourceView in
                        self?.component?.openMenu(mask, sourceView)
                    }
                    self.tileViews[mask] = view
                    self.scrollView.addSubview(view)
                }
                let isVisible = visibleMasks.contains(mask)
                place(view, isVisible: isVisible)
                view.update(width: tileWidth, isSelected: isVisible && mask == component.selectedMask, component: component, transition: transition)
            }

            let rowCount = (index + columnCount - 1) / columnCount
            let contentSize = CGSize(width: availableSize.width, height: 6.0 + CGFloat(rowCount) * (tileSize.height + spacing) + 8.0)
            if self.scrollView.contentSize != contentSize {
                self.scrollView.contentSize = contentSize
            }

            self.emptyLabel.attributedText = NSAttributedString(string: component.strings.noEffectsYet, font: Font.regular(15.0), textColor: theme.list.itemSecondaryTextColor, paragraphAlignment: .center)
            let emptySize = self.emptyLabel.sizeThatFits(CGSize(width: availableSize.width - 64.0, height: .greatestFiniteMagnitude))
            self.emptyLabel.frame = CGRect(x: 32.0, y: floorToScreenPixels(listY + (availableSize.height - component.bottomInset - listY - emptySize.height) / 2.0), width: availableSize.width - 64.0, height: emptySize.height)
            self.emptyLabel.isHidden = index != 0

            let buttonSize = self.continueButton.update(
                transition: .immediate,
                component: AnyComponent(ButtonComponent(
                    background: ButtonComponent.Background(
                        style: .glass,
                        color: theme.list.itemCheckColors.fillColor,
                        foreground: theme.list.itemCheckColors.foregroundColor,
                        pressedColor: theme.list.itemCheckColors.fillColor.withMultipliedAlpha(0.9)
                    ),
                    content: AnyComponentWithIdentity(
                        id: AnyHashable(0 as Int),
                        component: AnyComponent(MultilineTextComponent(text: .plain(NSAttributedString(string: component.strings.proceed, font: Font.semibold(17.0), textColor: theme.list.itemCheckColors.foregroundColor))))
                    ),
                    isEnabled: true,
                    displaysProgress: false,
                    action: { [weak self] in
                        self?.component?.proceed()
                    }
                )),
                environment: {},
                containerSize: CGSize(width: availableSize.width - 32.0, height: 52.0)
            )
            if let view = self.continueButton.view {
                if view.superview == nil {
                    view.alpha = 0.0
                    self.addSubview(view)
                }
                view.bounds = CGRect(origin: .zero, size: buttonSize)
                view.isUserInteractionEnabled = component.showsContinue
                view.accessibilityElementsHidden = !component.showsContinue
                // It rises from under the edge once an effect is chosen.
                transition.setPosition(view: view, position: CGPoint(x: availableSize.width / 2.0, y: availableSize.height - 16.0 - buttonSize.height / 2.0 + (component.showsContinue ? 0.0 : 24.0)))
                transition.setAlpha(view: view, alpha: component.showsContinue ? 1.0 : 0.0)
            }

            if let previousComponent, previousComponent.selectedMask != component.selectedMask || previousComponent.showsContinue != component.showsContinue, let selectedMask = component.selectedMask, visibleMasks.contains(selectedMask), let view = self.tileViews[selectedMask] {
                // The button must not cover the chosen effect.
                let tileFrame = CGRect(x: view.center.x - tileSize.width / 2.0, y: view.center.y - tileSize.height / 2.0, width: tileSize.width, height: tileSize.height)
                self.scrollView.scrollRectToVisible(tileFrame.insetBy(dx: 0.0, dy: -6.0), animated: true)
            }

            return availableSize
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, transition: transition)
    }
}
