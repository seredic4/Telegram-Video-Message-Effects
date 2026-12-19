import Foundation
import UIKit
import ConfettiEffect
import Display
import SwiftSignalKit
import TelegramCore
import AccountContext
import AppBundle
import TelegramPresentationData
import ComponentFlow
import ViewControllerComponent
import SheetComponent
import MultilineTextComponent
import BalancedTextComponent
import BundleIconComponent
import ButtonComponent
import GlassBarButtonComponent
import TableComponent
import CameraNeo
import RoundVideoMaskStore

/// The texts of the masks. The concept has no strings on the server, so they live here in two languages.
public struct RoundVideoMaskStrings {
    private let isRussian: Bool

    public init(_ strings: PresentationStrings) {
        self.isRussian = strings.baseLanguageCode == "ru"
    }

    private func text(_ russian: String, _ english: String) -> String {
        return self.isRussian ? russian : english
    }

    public var tryOn: String { return self.text("Примерить", "Try On") }
    var gift: String { return self.text("Подарить", "Gift") }
    public var buy: String { return self.text("Купить за", "Buy for") }
    var buyAndSend: String { return self.text("Купить и отправить за", "Buy and Send for") }
    var collectible: String { return self.text("Коллекционный эффект для видеосообщений", "Collectible effect for video messages") }
    var seasonal: String { return self.text("Сезонный эффект для видеосообщений", "Seasonal effect for video messages") }
    var free: String { return self.text("Бесплатный эффект для видеосообщений", "Free effect for video messages") }
    var sendInfo: String { return self.text("Примерить можно любой эффект. Чтобы отправить видеосообщение с коллекционным, нужно его купить.", "You can try any effect on. To send a video message with a collectible one, you need to own it.") }
    var status: String { return self.text("Статус", "Status") }
    public var owned: String { return self.text("Есть у вас", "You own it") }
    var notOwned: String { return self.text("Нет у вас", "You don't own it") }
    var price: String { return self.text("Цена", "Price") }
    public var freePrice: String { return self.text("Бесплатно", "Free") }
    var edition: String { return self.text("Выпущено", "Issued") }

    func editionValue(_ issued: String, _ total: String) -> String {
        return self.text("\(issued) из \(total)", "\(issued) of \(total)")
    }

    public var effects: String { return self.text("Эффекты", "Effects") }
    public var noEffect: String { return self.text("Без эффекта", "No Effect") }
    public var allEffects: String { return self.text("Все", "All") }
    public var freeEffects: String { return self.text("Бесплатные", "Free") }
    public var paidEffects: String { return self.text("Платные", "Paid") }
    public var myEffects: String { return self.text("Мои", "Mine") }
    public var noEffectsYet: String { return self.text("Здесь появятся эффекты, которые вы купите или получите в подарок.", "Effects you buy or receive as a gift will appear here.") }
    public var hideCatalog: String { return self.text("Свернуть каталог", "Collapse Catalog") }
    public var makeDefault: String { return self.text("По умолчанию", "Set as Default") }
    public var removeDefault: String { return self.text("Снять закрепление", "Remove Default") }
    public var defaultEffect: String { return self.text("По умолчанию", "Default") }
    public var proceed: String { return self.text("Продолжить", "Continue") }
    public var startRecording: String { return self.text("Начать запись", "Start Recording") }
    public var voiceMessage: String { return self.text("Голосовое сообщение", "Voice Message") }
    public var recordingTooltip: String { return self.text("Удерживайте камеру для записи. Нажмите на маску для примерки.", "Hold the camera to record. Tap the mask to try effects.") }

    public var boughtTitle: String { return self.text("Эффект куплен", "Effect Purchased") }

    public func boughtText(_ mask: RoundVideoMask) -> String {
        return self.text("\(mask.title) теперь всегда под рукой в камере видеосообщений.", "\(mask.title) is now in your video message camera.")
    }

    public var giftRecipient: String { return self.text("Кому подарить", "Choose Recipient") }

    public var giftText: String { return self.text("Эффект для видеосообщений. Примерьте его прямо сейчас.", "An effect for video messages. Try it on right now.") }

    public func giftReceived(_ price: Int64) -> String {
        return self.text("Вы получили в подарок эффект за ⭐️ \(price)", "You received an effect worth ⭐️ \(price)")
    }

    public func giftSent(_ price: Int64) -> String {
        return self.text("Вы подарили эффект за ⭐️ \(price)", "You sent an effect for ⭐️ \(price)")
    }
}

public extension RoundVideoMask {
    /// The backdrop of the card and of the catalog's tile, center and edge.
    var backdrop: (UIColor, UIColor) {
        switch self {
        case .pixelShades:
            return (UIColor(rgb: 0x6f7a8c), UIColor(rgb: 0x3a4352))
        case .santaHat:
            return (UIColor(rgb: 0x5aa8d8), UIColor(rgb: 0x2a5f96))
        case .catEars:
            return (UIColor(rgb: 0xd987c4), UIColor(rgb: 0x8a4a9c))
        case .chrome:
            return (UIColor(rgb: 0x7b6fe0), UIColor(rgb: 0x3f2f8f))
        case .goldCrown:
            return (UIColor(rgb: 0x5b7fd4), UIColor(rgb: 0x2b3f86))
        case .reindeerAntlers:
            return (UIColor(rgb: 0x62a86f), UIColor(rgb: 0x2d6344))
        case .tonRush:
            return (UIColor(rgb: 0x4c8df0), UIColor(rgb: 0x1f4aa8))
        case .venice:
            return (UIColor(rgb: 0xc08a4a), UIColor(rgb: 0x74432a))
        case .heartPop:
            return (UIColor(rgb: 0xff9cc4), UIColor(rgb: 0xc03a78))
        case .shades:
            return (UIColor(rgb: 0xf0b95c), UIColor(rgb: 0xb06a2c))
        case .blush:
            return (UIColor(rgb: 0xffc9c4), UIColor(rgb: 0xd47f94))
        case .morpho:
            return (UIColor(rgb: 0x8a8cf0), UIColor(rgb: 0x443a9c))
        case .volt:
            return (UIColor(rgb: 0x5a4bb8), UIColor(rgb: 0x1d1650))
        case .orbit:
            return (UIColor(rgb: 0x4a3a9a), UIColor(rgb: 0x150f3c))
        case .dragon:
            return (UIColor(rgb: 0xb8503a), UIColor(rgb: 0x4c1620))
        case .neonVisor:
            return (UIColor(rgb: 0x4a3a8c), UIColor(rgb: 0x1a1240))
        case .starAura:
            return (UIColor(rgb: 0x9a6cd8), UIColor(rgb: 0x4f2c8c))
        case .hologram:
            return (UIColor(rgb: 0x1f6a80), UIColor(rgb: 0x0a2634))
        case .halo:
            return (UIColor(rgb: 0x8fb4e8), UIColor(rgb: 0x4a6cae))
        }
    }
}

private final class MaskSheetContent: CombinedComponent {
    typealias EnvironmentType = ViewControllerComponentContainer.Environment

    let context: AccountContext
    let mask: RoundVideoMask
    let mode: RoundVideoMaskScreen.Mode
    let dismiss: (RoundVideoMaskScreen.Result?) -> Void

    init(
        context: AccountContext,
        mask: RoundVideoMask,
        mode: RoundVideoMaskScreen.Mode,
        dismiss: @escaping (RoundVideoMaskScreen.Result?) -> Void
    ) {
        self.context = context
        self.mask = mask
        self.mode = mode
        self.dismiss = dismiss
    }

    static func ==(lhs: MaskSheetContent, rhs: MaskSheetContent) -> Bool {
        return lhs.context === rhs.context && lhs.mask == rhs.mask && lhs.mode == rhs.mode
    }

    final class State: ComponentState {
        var starImage: (UIImage, PresentationTheme)?
        private(set) var isBuying = false

        /// Stands for the payment: no stars are spent.
        func buy(_ mask: RoundVideoMask, store: RoundVideoMaskStore, completion: @escaping () -> Void) {
            guard !self.isBuying else {
                return
            }
            self.isBuying = true
            self.updated(transition: .immediate)
            Queue.mainQueue().after(0.8) {
                store.acquire(mask)
                completion()
            }
        }
    }

    func makeState() -> State {
        return State()
    }

    static var body: Body {
        let header = Child(RoundVideoMaskHeaderComponent.self)
        let closeButton = Child(GlassBarButtonComponent.self)
        let title = Child(MultilineTextComponent.self)
        let subtitle = Child(MultilineTextComponent.self)
        let tryOnButton = Child(HeaderButtonComponent.self)
        let giftButton = Child(HeaderButtonComponent.self)
        let table = Child(TableComponent.self)
        let info = Child(BalancedTextComponent.self)
        let button = Child(ButtonComponent.self)

        return { context in
            let environment = context.environment[ViewControllerComponentContainer.Environment.self].value
            let component = context.component
            let state = context.state
            let theme = environment.theme
            let strings = RoundVideoMaskStrings(environment.strings)
            let mask = component.mask
            let store = RoundVideoMaskStore.account(component.context.account.peerId.toInt64())
            let isOwned = store.isOwned(mask)
            let width = context.availableSize.width
            let sideInset: CGFloat = 16.0

            let headerButtonHeight: CGFloat = 58.0
            let hasHeaderButtons = component.mode == .card
            let headerHeight: CGFloat = hasHeaderButtons ? 338.0 : 264.0
            let pictureCenter = CGPoint(x: width / 2.0, y: 112.0)

            let header = header.update(
                component: RoundVideoMaskHeaderComponent(context: component.context, mask: mask, pictureCenter: pictureCenter),
                availableSize: CGSize(width: width, height: headerHeight),
                transition: .immediate
            )
            context.add(header
                .position(CGPoint(x: width / 2.0, y: headerHeight / 2.0))
            )

            let closeButton = closeButton.update(
                component: GlassBarButtonComponent(
                    size: CGSize(width: 44.0, height: 44.0),
                    backgroundColor: mask.backdrop.1,
                    isDark: false,
                    state: .tintedGlass,
                    component: AnyComponentWithIdentity(id: "close", component: AnyComponent(
                        BundleIconComponent(name: "Navigation/Close", tintColor: .white)
                    )),
                    action: { _ in
                        component.dismiss(nil)
                    }
                ),
                availableSize: CGSize(width: 44.0, height: 44.0),
                transition: .immediate
            )
            context.add(closeButton
                .position(CGPoint(x: 16.0 + closeButton.size.width / 2.0, y: 16.0 + closeButton.size.height / 2.0))
            )

            let title = title.update(
                component: MultilineTextComponent(text: .plain(NSAttributedString(string: mask.title, font: Font.bold(20.0), textColor: .white, paragraphAlignment: .center))),
                availableSize: CGSize(width: width - sideInset * 2.0, height: 100.0),
                transition: .immediate
            )
            context.add(title
                .position(CGPoint(x: width / 2.0, y: 210.0))
            )

            let subtitleText = mask.isCollectible ? (mask.isSeasonal ? strings.seasonal : strings.collectible) : strings.free
            let subtitle = subtitle.update(
                component: MultilineTextComponent(text: .plain(NSAttributedString(string: subtitleText, font: Font.regular(13.0), textColor: UIColor(white: 1.0, alpha: 0.75), paragraphAlignment: .center))),
                availableSize: CGSize(width: width - sideInset * 2.0, height: 100.0),
                transition: .immediate
            )
            context.add(subtitle
                .position(CGPoint(x: width / 2.0, y: 233.0))
            )

            if hasHeaderButtons {
                // A free mask is everyone's already, there is nothing to give.
                let buttonCount: CGFloat = mask.isCollectible ? 2.0 : 1.0
                let buttonSpacing: CGFloat = 10.0
                let buttonSize = CGSize(width: floor((width - sideInset * 2.0 - buttonSpacing * (buttonCount - 1.0)) / buttonCount), height: headerButtonHeight)
                let buttonY = headerHeight - 16.0 - headerButtonHeight / 2.0
                let buttonColor = UIColor(rgb: 0xffffff, alpha: 0.1)

                let tryOnButton = tryOnButton.update(
                    component: HeaderButtonComponent(
                        title: strings.tryOn,
                        buttonColor: buttonColor,
                        iconName: "Premium/Collectible/Wear",
                        action: {
                            component.dismiss(.tryOn)
                        }
                    ),
                    environment: {},
                    availableSize: buttonSize,
                    transition: context.transition
                )
                context.add(tryOnButton
                    .position(CGPoint(x: sideInset + buttonSize.width / 2.0, y: buttonY))
                )

                if mask.isCollectible {
                    let giftButton = giftButton.update(
                        component: HeaderButtonComponent(
                            title: strings.gift,
                            buttonColor: buttonColor,
                            iconName: "Premium/Collectible/Transfer",
                            action: {
                                component.dismiss(.gift)
                            }
                        ),
                        environment: {},
                        availableSize: buttonSize,
                        transition: context.transition
                    )
                    context.add(giftButton
                        .position(CGPoint(x: width - sideInset - buttonSize.width / 2.0, y: buttonY))
                    )
                }
            }

            var contentHeight = headerHeight + 18.0

            let tableFont = Font.regular(15.0)
            let tableTextColor = theme.list.itemPrimaryTextColor
            func tableText(_ text: String) -> AnyComponent<Empty> {
                return AnyComponent(MultilineTextComponent(text: .plain(NSAttributedString(string: text, font: tableFont, textColor: tableTextColor))))
            }
            var tableItems: [TableComponent.Item] = [
                TableComponent.Item(id: "status", title: strings.status, component: tableText(isOwned ? strings.owned : strings.notOwned)),
                TableComponent.Item(id: "price", title: strings.price, component: tableText(mask.price == 0 ? strings.freePrice : "⭐️ \(mask.price)"))
            ]
            if let edition = mask.edition {
                let separator = environment.dateTimeFormat.groupingSeparator
                tableItems.append(TableComponent.Item(id: "edition", title: strings.edition, component: tableText(strings.editionValue(presentationStringsFormattedNumber(edition.issued, separator), presentationStringsFormattedNumber(edition.total, separator)))))
            }
            let table = table.update(
                component: TableComponent(theme: theme, items: tableItems),
                availableSize: CGSize(width: width - sideInset * 2.0, height: .greatestFiniteMagnitude),
                transition: .immediate
            )
            context.add(table
                .position(CGPoint(x: width / 2.0, y: contentHeight + table.size.height / 2.0))
            )
            contentHeight += table.size.height + 18.0

            if component.mode != .card {
                let info = info.update(
                    component: BalancedTextComponent(
                        text: .plain(NSAttributedString(string: strings.sendInfo, font: Font.regular(13.0), textColor: theme.list.itemSecondaryTextColor)),
                        horizontalAlignment: .center,
                        maximumNumberOfLines: 0,
                        lineSpacing: 0.2
                    ),
                    availableSize: CGSize(width: width - 32.0 * 2.0, height: 200.0),
                    transition: .immediate
                )
                context.add(info
                    .position(CGPoint(x: width / 2.0, y: contentHeight + info.size.height / 2.0))
                )
                contentHeight += info.size.height + 18.0
            }

            let buttonColor = theme.list.itemCheckColors.foregroundColor
            if state.starImage == nil || state.starImage?.1 !== theme, let image = generateTintedImage(image: UIImage(bundleImageName: "Item List/PremiumIcon"), color: buttonColor) {
                state.starImage = (image, theme)
            }
            let buttonText: NSMutableAttributedString
            if isOwned && component.mode == .card {
                buttonText = NSMutableAttributedString(string: environment.strings.Common_OK, font: Font.semibold(17.0), textColor: buttonColor)
            } else {
                buttonText = NSMutableAttributedString(string: "\(component.mode == .send ? strings.buyAndSend : strings.buy)  #  \(mask.price)", font: Font.semibold(17.0), textColor: buttonColor)
                if let range = buttonText.string.range(of: "#"), let starImage = state.starImage?.0 {
                    buttonText.addAttribute(.attachment, value: starImage, range: NSRange(range, in: buttonText.string))
                    buttonText.addAttribute(.baselineOffset, value: 1.0, range: NSRange(range, in: buttonText.string))
                }
            }
            let button = button.update(
                component: ButtonComponent(
                    background: ButtonComponent.Background(
                        style: .glass,
                        color: theme.list.itemCheckColors.fillColor,
                        foreground: buttonColor,
                        pressedColor: theme.list.itemCheckColors.fillColor.withMultipliedAlpha(0.9)
                    ),
                    content: AnyComponentWithIdentity(
                        id: AnyHashable(isOwned),
                        component: AnyComponent(MultilineTextComponent(text: .plain(buttonText)))
                    ),
                    isEnabled: true,
                    displaysProgress: state.isBuying,
                    action: { [weak state] in
                        if isOwned {
                            component.dismiss(component.mode == .send ? .bought : nil)
                        } else {
                            let controller = environment.controller
                            state?.buy(mask, store: store, completion: {
                                if !UIAccessibility.isReduceMotionEnabled, let window = controller()?.view.window {
                                    window.addSubview(ConfettiView(frame: window.bounds))
                                }
                                component.dismiss(.bought)
                            })
                        }
                    }
                ),
                availableSize: CGSize(width: width - 30.0 * 2.0, height: 52.0),
                transition: .immediate
            )
            context.add(button
                .position(CGPoint(x: width / 2.0, y: contentHeight + button.size.height / 2.0))
            )
            contentHeight += button.size.height + 30.0

            return CGSize(width: width, height: contentHeight)
        }
    }
}

private final class MaskSheetComponent: CombinedComponent {
    typealias EnvironmentType = ViewControllerComponentContainer.Environment

    let context: AccountContext
    let mask: RoundVideoMask
    let mode: RoundVideoMaskScreen.Mode
    let completion: (RoundVideoMaskScreen.Result) -> Void

    init(context: AccountContext, mask: RoundVideoMask, mode: RoundVideoMaskScreen.Mode, completion: @escaping (RoundVideoMaskScreen.Result) -> Void) {
        self.context = context
        self.mask = mask
        self.mode = mode
        self.completion = completion
    }

    static func ==(lhs: MaskSheetComponent, rhs: MaskSheetComponent) -> Bool {
        return lhs.context === rhs.context && lhs.mask == rhs.mask && lhs.mode == rhs.mode
    }

    static var body: Body {
        let sheet = Child(SheetComponent<EnvironmentType>.self)
        let animateOut = StoredActionSlot(Action<Void>.self)

        return { context in
            let environment = context.environment[EnvironmentType.self]
            let controller = environment.controller
            let component = context.component

            let dismiss: (Bool, RoundVideoMaskScreen.Result?) -> Void = { animated, result in
                let finish = {
                    controller()?.dismiss(completion: nil)
                    if let result {
                        component.completion(result)
                    }
                }
                if animated {
                    animateOut.invoke(Action { _ in
                        finish()
                    })
                } else {
                    finish()
                }
            }

            let sheet = sheet.update(
                component: SheetComponent<EnvironmentType>(
                    content: AnyComponent<EnvironmentType>(MaskSheetContent(
                        context: component.context,
                        mask: component.mask,
                        mode: component.mode,
                        dismiss: { result in
                            dismiss(true, result)
                        }
                    )),
                    style: .glass,
                    backgroundColor: .color(environment.theme.actionSheet.opaqueItemBackgroundColor),
                    followContentSizeChanges: true,
                    animateOut: animateOut
                ),
                environment: {
                    environment
                    SheetComponentEnvironment(
                        metrics: environment.metrics,
                        deviceMetrics: environment.deviceMetrics,
                        isDisplaying: environment.value.isVisible,
                        isCentered: environment.presentsFloatingPanels,
                        hasInputHeight: !environment.inputHeight.isZero,
                        regularMetricsSize: nil,
                        dismiss: { animated in
                            dismiss(animated, nil)
                        }
                    )
                },
                availableSize: context.availableSize,
                transition: context.transition
            )
            context.add(sheet
                .position(CGPoint(x: context.availableSize.width / 2.0, y: context.availableSize.height / 2.0))
            )
            return context.availableSize
        }
    }
}

/// The card of a mask, modelled on the gift card: try on, buy, gift.
public final class RoundVideoMaskScreen: ViewControllerComponentContainer {
    public enum Mode {
        /// Opened from a message.
        case card
        /// A recorded message with a mask the user does not own is about to be sent.
        case send
        /// Opened from the catalog in the camera.
        case buy
    }

    public enum Result {
        case tryOn
        case gift
        case bought
    }

    /// `completion` is called after the card is gone, and not called when it is closed.
    public init(context: AccountContext, mask: RoundVideoMask, mode: Mode, completion: @escaping (Result) -> Void) {
        super.init(context: context, component: MaskSheetComponent(context: context, mask: mask, mode: mode, completion: completion), navigationBarAppearance: .none, theme: .default)

        self.supportedOrientations = ViewControllerSupportedOrientations(regularSize: .all, compactSize: .portrait)
        self.navigationPresentation = .flatModal
    }

    required public init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()

        self.view.disablesInteractiveModalDismiss = true
    }
}
