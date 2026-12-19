import Foundation
import UIKit
import Display
import AccountContext
import ComponentFlow
import PeerInfoCoverComponent
import CameraNeo

/// The top of a mask's card: the effect as it plays in the camera over a pattern of its own symbol. From time to time the
/// effect hops, and the landing sends a wave through the pattern.
final class RoundVideoMaskHeaderComponent: Component {
    let context: AccountContext
    let mask: RoundVideoMask
    let pictureCenter: CGPoint

    init(context: AccountContext, mask: RoundVideoMask, pictureCenter: CGPoint) {
        self.context = context
        self.mask = mask
        self.pictureCenter = pictureCenter
    }

    static func ==(lhs: RoundVideoMaskHeaderComponent, rhs: RoundVideoMaskHeaderComponent) -> Bool {
        return lhs.context === rhs.context && lhs.mask == rhs.mask && lhs.pictureCenter == rhs.pictureCenter
    }

    final class View: UIView {
        private static let hopPeriod: Double = 3.6
        private static let hopDelay: Double = 0.9
        /// When the picture touches the ground again, from the start of a hop.
        private static let landing: Double = 0.62

        private let background = ComponentView<Empty>()
        private let pictureView = RoundVideoMaskPreviewView(frame: CGRect())

        private var component: RoundVideoMaskHeaderComponent?
        private weak var state: EmptyComponentState?
        private var patternImage: UIImage?
        private var isHopping = false

        override func didMoveToWindow() {
            super.didMoveToWindow()

            if self.window == nil {
                self.isHopping = false
            }
            self.startHopping()
        }

        private func startHopping() {
            guard !self.isHopping, self.window != nil, self.component != nil, !UIAccessibility.isReduceMotionEnabled else {
                return
            }
            guard let backgroundView = self.background.view as? PeerInfoCoverComponent.View else {
                return
            }
            self.isHopping = true

            let beginTime = CACurrentMediaTime() + Self.hopDelay
            let times: [Double] = [0.0, 0.14, 0.38, Self.landing, 0.74, 0.90, 1.06, Self.hopPeriod]

            func add(_ keyPath: String, _ values: [CGFloat]) {
                let animation = CAKeyframeAnimation(keyPath: keyPath)
                animation.values = values.map { $0 as NSNumber }
                animation.keyTimes = times.map { ($0 / Self.hopPeriod) as NSNumber }
                // Up slows down, down speeds up, the rest is soft.
                animation.timingFunctions = [.easeInEaseOut, .easeOut, .easeIn, .easeOut, .easeInEaseOut, .easeInEaseOut, .linear].map(CAMediaTimingFunction.init(name:))
                animation.duration = Self.hopPeriod
                animation.repeatCount = .infinity
                animation.beginTime = self.pictureView.layer.convertTime(beginTime, from: nil)
                animation.isAdditive = keyPath != "transform.scale.x" && keyPath != "transform.scale.y"
                animation.isRemovedOnCompletion = false
                self.pictureView.layer.add(animation, forKey: "hop.\(keyPath)")
            }
            add("position.y", [0.0, 4.0, -22.0, 0.0, 4.0, -3.0, 0.0, 0.0])
            add("transform.scale.x", [1.0, 1.06, 0.98, 1.0, 1.07, 0.985, 1.0, 1.0])
            add("transform.scale.y", [1.0, 0.92, 1.05, 1.02, 0.92, 1.02, 1.0, 1.0])
            add("transform.rotation.z", [0.0, 0.0, -0.06, 0.0, 0.015, 0.0, 0.0, 0.0])

            backgroundView.animatePatternRipple(beginTime: beginTime + Self.landing, period: Self.hopPeriod)
        }

        func update(component: RoundVideoMaskHeaderComponent, availableSize: CGSize, state: EmptyComponentState, environment: Environment<Empty>, transition: ComponentTransition) -> CGSize {
            if self.component?.mask != component.mask {
                self.patternImage = nil
                let mask = component.mask
                mask.loadPatternPicture { [weak self] image in
                    guard let self, self.component?.mask == mask else {
                        return
                    }
                    self.patternImage = image
                    self.state?.updated(transition: .immediate)
                }
            }
            self.component = component
            self.state = state

            let backgroundSize = self.background.update(
                transition: transition,
                component: AnyComponent(PeerInfoCoverComponent(
                    context: component.context,
                    subject: .custom(component.mask.backdrop.1, component.mask.backdrop.0, nil, nil),
                    files: [:],
                    isDark: false,
                    avatarCenter: component.pictureCenter,
                    avatarSize: CGSize(width: 128.0, height: 128.0),
                    avatarScale: 1.0,
                    defaultHeight: availableSize.height,
                    gradientCenter: CGPoint(x: 0.5, y: component.pictureCenter.y / availableSize.height),
                    avatarTransitionFraction: 0.0,
                    patternTransitionFraction: 0.0,
                    patternImage: self.patternImage
                )),
                environment: {},
                containerSize: availableSize
            )
            if let backgroundView = self.background.view {
                if backgroundView.superview == nil {
                    self.addSubview(backgroundView)
                    self.addSubview(self.pictureView)
                }
                backgroundView.frame = CGRect(origin: CGPoint(), size: backgroundSize)
            }

            self.pictureView.bounds = CGRect(origin: CGPoint(), size: CGSize(width: 168.0, height: 168.0))
            self.pictureView.center = component.pictureCenter
            self.pictureView.effect = component.mask

            self.startHopping()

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
