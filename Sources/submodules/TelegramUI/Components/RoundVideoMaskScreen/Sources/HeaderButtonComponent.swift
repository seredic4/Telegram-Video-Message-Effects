import Foundation
import UIKit
import Display
import ComponentFlow
import MultilineTextComponent
import BundleIconComponent
import GlassBackgroundComponent

/// The round-cornered button of a gift card's header, the same as in `GiftViewScreen`, where it is private.
final class HeaderButtonComponent: Component {
    let title: String
    let buttonColor: UIColor
    let iconName: String
    let isLocked: Bool
    let action: () -> Void

    init(
        title: String,
        buttonColor: UIColor,
        iconName: String,
        isLocked: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.buttonColor = buttonColor
        self.iconName = iconName
        self.isLocked = isLocked
        self.action = action
    }

    static func ==(lhs: HeaderButtonComponent, rhs: HeaderButtonComponent) -> Bool {
        if lhs.title != rhs.title {
            return false
        }
        if lhs.buttonColor != rhs.buttonColor {
            return false
        }
        if lhs.iconName != rhs.iconName {
            return false
        }
        if lhs.isLocked != rhs.isLocked {
            return false
        }
        return true
    }

    final class View: UIView {
        private var component: HeaderButtonComponent?
        private weak var componentState: EmptyComponentState?

        private let backgroundView = GlassBackgroundView()
        private let title = ComponentView<Empty>()
        private let icon = ComponentView<Empty>()
        private let lockIcon = ComponentView<Empty>()
        private let button = HighlightTrackingButton()

        override init(frame: CGRect) {
            super.init(frame: frame)

            self.addSubview(self.backgroundView)
            self.backgroundView.contentView.addSubview(self.button)

            self.button.addTarget(self, action: #selector(self.buttonPressed), for: .touchUpInside)
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        @objc private func buttonPressed() {
            if let component = self.component {
                component.action()
            }
        }

        func update(component: HeaderButtonComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
            self.component = component
            self.componentState = state

            let bounds = CGRect(origin: .zero, size: availableSize)

            self.backgroundView.update(size: bounds.size, cornerRadius: 16.0, isDark: true, tintColor: .init(kind: .custom(style: .default, color: component.buttonColor)), isInteractive: true, transition: transition)
            transition.setFrame(view: self.backgroundView, frame: bounds)

            let iconSize = self.icon.update(
                transition: transition,
                component: AnyComponent(
                    BundleIconComponent(
                        name: component.iconName,
                        tintColor: UIColor.white
                    )
                ),
                environment: {},
                containerSize: availableSize
            )
            if let iconView = self.icon.view {
                if iconView.superview == nil {
                    iconView.isUserInteractionEnabled = false
                    self.backgroundView.contentView.addSubview(iconView)
                }
                iconView.frame = CGRect(origin: CGPoint(x: floorToScreenPixels((availableSize.width - iconSize.width) / 2.0), y: floorToScreenPixels(22.0 - iconSize.height * 0.5)), size: iconSize)
            }

            let titleSize = self.title.update(
                transition: transition,
                component: AnyComponent(
                    MultilineTextComponent(
                        text: .plain(NSAttributedString(
                            string: component.title,
                            font: Font.regular(11.0),
                            textColor: UIColor.white,
                            paragraphAlignment: .natural
                        )),
                        horizontalAlignment: .center,
                        maximumNumberOfLines: 1
                    )
                ),
                environment: {},
                containerSize: CGSize(width: availableSize.width - 16.0, height: availableSize.height)
            )

            var totalTitleWidth = titleSize.width
            var titleOriginX = availableSize.width / 2.0 - totalTitleWidth / 2.0
            if component.isLocked {
                let titleSpacing: CGFloat = 3.0

                let lockIconSize = self.lockIcon.update(
                    transition: transition,
                    component: AnyComponent(
                        BundleIconComponent(
                            name: "Chat List/StatusLockIcon",
                            tintColor: .white
                        )
                    ),
                    environment: {},
                    containerSize: availableSize
                )
                totalTitleWidth += lockIconSize.width + titleSpacing
                titleOriginX = availableSize.width / 2.0 - totalTitleWidth / 2.0

                if let lockIconView = self.lockIcon.view {
                    if lockIconView.superview == nil {
                        lockIconView.isUserInteractionEnabled = false
                        self.backgroundView.contentView.addSubview(lockIconView)
                    }
                    lockIconView.frame = CGRect(origin: CGPoint(x: titleOriginX, y: floorToScreenPixels(42.0 - lockIconSize.height * 0.5)), size: lockIconSize)
                }
                titleOriginX += lockIconSize.width + titleSpacing
            }

            if let titleView = self.title.view {
                if titleView.superview == nil {
                    titleView.isUserInteractionEnabled = false
                    self.backgroundView.contentView.addSubview(titleView)
                }
                titleView.frame = CGRect(origin: CGPoint(x: titleOriginX, y: floorToScreenPixels(42.0 - titleSize.height * 0.5)), size: titleSize)
            }

            self.button.frame = bounds

            return availableSize
        }
    }

    func makeView() -> View {
        return View(frame: CGRect())
    }

    func update(view: View, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
        return view.update(component: self, availableSize: availableSize, state: state, environment: environment, transition: transition)
    }
}
