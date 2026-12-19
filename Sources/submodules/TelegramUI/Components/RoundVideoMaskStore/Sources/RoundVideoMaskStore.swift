import Foundation
import CameraNeo

/// Which masks the user has, and which mask a sent video message wears. A stub: everything lives on this device, nothing
/// is bought or sent to the server.
public final class RoundVideoMaskStore {
    public static let shared = RoundVideoMaskStore()

    private static let selectedKey = "roundVideoSelectedMask"
    private static let defaultKey = "roundVideoDefaultMask"
    private static let accountsLock = NSLock()
    private static var stores: [Int64: RoundVideoMaskStore] = [:]

    public static func account(_ id: Int64) -> RoundVideoMaskStore {
        accountsLock.lock()
        defer { accountsLock.unlock() }
        if let existing = stores[id] { return existing }
        let store = RoundVideoMaskStore(prefix: "roundEffects.\(id).")
        stores[id] = store
        return store
    }

    private let prefix: String
    private var receiptsKey: String { self.prefix + "receipts" }
    private static let messagesKey = "roundVideoMaskMessages"
    private static let fileNamePrefix = "round_video_mask_"
    private static let giftSlugPrefix = "round_video_mask:"

    private let defaults = UserDefaults.standard
    private let lock = NSLock()
    private var messageMasks: [String: String]

    private init(prefix: String = "") {
        self.prefix = prefix
        self.messageMasks = (self.defaults.dictionary(forKey: Self.messagesKey) as? [String: String]) ?? [:]
    }

    private var tryOnMask: RoundVideoMask?

    /// The mask that the camera always opens with, whatever was worn last. Nil: it opens with the last one.
    public var defaultMask: RoundVideoMask? {
        get {
            return self.defaults.string(forKey: self.prefix + Self.defaultKey).flatMap(RoundVideoMask.init(rawValue:))
        }
        set {
            self.defaults.set(newValue?.rawValue, forKey: self.prefix + Self.defaultKey)
        }
    }

    /// The next camera opens with this mask, over the default one.
    public func tryOn(_ mask: RoundVideoMask) {
        self.tryOnMask = mask
    }

    /// The mask for a camera that opens now.
    public func takeOpeningMask() -> RoundVideoMask? {
        let mask = self.tryOnMask ?? self.defaultMask ?? self.selectedMask
        self.tryOnMask = nil
        return mask
    }

    /// The mask worn last.
    public var selectedMask: RoundVideoMask? {
        get {
            return self.defaults.string(forKey: self.prefix + Self.selectedKey).flatMap(RoundVideoMask.init(rawValue:))
        }
        set {
            self.defaults.set(newValue?.rawValue, forKey: self.prefix + Self.selectedKey)
        }
    }

    /// Free masks are everyone's.
    public func isOwned(_ mask: RoundVideoMask) -> Bool {
        return !mask.isCollectible || self.receipt(for: mask) != nil
    }

    public func receipt(for mask: RoundVideoMask) -> [String: String]? {
        self.lock.lock()
        defer { self.lock.unlock() }
        return self.defaults.dictionary(forKey: self.receiptsKey)?[mask.rawValue] as? [String: String]
    }

    /// Local prototype only. A gift credits the target profile, never the sender.
    @discardableResult
    public func acquire(_ mask: RoundVideoMask, giftFrom sender: Int64? = nil) -> Bool {
        guard mask.isCollectible else { return false }
        self.lock.lock()
        defer { self.lock.unlock() }
        var records = self.defaults.dictionary(forKey: self.receiptsKey) ?? [:]
        guard records[mask.rawValue] == nil else { return false }
        var record = ["kind": sender == nil ? "purchase" : "gift", "price": String(mask.price)]
        if let sender { record["from"] = String(sender) }
        records[mask.rawValue] = record
        self.defaults.set(records, forKey: self.receiptsKey)
        return true
    }

    // MARK: - Messages

    /// The name of the sent file: it tells the message's mask until the server's file takes its place.
    public static func fileName(for mask: RoundVideoMask?) -> String {
        guard let mask else {
            return "video.mp4"
        }
        return "\(Self.fileNamePrefix)\(mask.rawValue).mp4"
    }

    /// The mask of a video message. `stableId` stays the same when a sent message gets its server id, so a mask read once
    /// from the file name is kept. Called from the chat's layout queues.
    public func mask(accountId: Int64, stableId: UInt32, fileName: String?) -> RoundVideoMask? {
        let key = "\(accountId)_\(stableId)"
        self.lock.lock()
        defer { self.lock.unlock() }
        if let value = self.messageMasks[key] {
            return RoundVideoMask(rawValue: value)
        }
        guard let fileName, fileName.hasPrefix(Self.fileNamePrefix), let mask = RoundVideoMask(rawValue: String(fileName.dropFirst(Self.fileNamePrefix.count).prefix(while: { $0 != "." }))) else {
            return nil
        }
        self.messageMasks[key] = mask.rawValue
        self.defaults.set(self.messageMasks, forKey: Self.messagesKey)
        return mask
    }

    // MARK: - Links inside messages

    /// Stands for a mask in a gift message and in the badge on a video message.
    public static func slug(for mask: RoundVideoMask) -> String {
        return "\(Self.giftSlugPrefix)\(mask.rawValue)"
    }

    public static func mask(slug: String) -> RoundVideoMask? {
        guard slug.hasPrefix(Self.giftSlugPrefix) else {
            return nil
        }
        return RoundVideoMask(rawValue: String(slug.dropFirst(Self.giftSlugPrefix.count)))
    }
}

public extension RoundVideoMask {
    /// In stars.
    var price: Int64 {
        switch self {
        case .pixelShades, .heartPop, .shades, .blush:
            return 0
        case .halo:
            return 100
        case .catEars, .neonVisor:
            return 150
        case .reindeerAntlers:
            return 200
        case .santaHat, .morpho:
            return 250
        case .chrome:
            return 300
        case .starAura:
            return 350
        case .volt:
            return 400
        case .tonRush:
            return 500
        case .orbit:
            return 600
        case .venice:
            return 750
        case .goldCrown:
            return 1000
        case .dragon:
            return 1500
        case .hologram:
            return 2500
        }
    }

    /// How many were issued and how many of them are taken. Nil for a free mask.
    var edition: (issued: Int32, total: Int32)? {
        switch self {
        case .pixelShades, .heartPop, .shades, .blush:
            return nil
        case .santaHat:
            return (3812, 10000)
        case .catEars:
            return (6140, 20000)
        case .chrome:
            return (1977, 5000)
        case .goldCrown:
            return (412, 1000)
        case .reindeerAntlers:
            return (2205, 10000)
        case .tonRush:
            return (931, 3000)
        case .venice:
            return (688, 2000)
        case .morpho:
            return (2460, 7500)
        case .volt:
            return (1204, 4000)
        case .orbit:
            return (842, 2500)
        case .dragon:
            return (206, 700)
        case .neonVisor:
            return (5318, 15000)
        case .starAura:
            return (1533, 5000)
        case .hologram:
            return (97, 500)
        case .halo:
            return (7925, 25000)
        }
    }

    var isSeasonal: Bool {
        return self == .santaHat || self == .reindeerAntlers
    }
}
