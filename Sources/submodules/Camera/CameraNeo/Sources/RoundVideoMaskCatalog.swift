import Foundation

/// A face effect of a round video, drawn over the preview and into the recorded frames.
public enum RoundVideoMask: String, CaseIterable {
    // The order of the catalog: what is free first, then the collectibles.
    case pixelShades = "pixel_shades"
    case heartPop = "heart_pop"
    case shades = "shades"
    case blush = "blush"
    case santaHat = "santa_hat"
    case tonRush = "ton_rush"
    case goldCrown = "gold_crown"
    case morpho = "morpho"
    case volt = "volt"
    case venice = "venice"
    case catEars = "cat_ears"
    case orbit = "orbit"
    case chrome = "chrome"
    case dragon = "dragon"
    case reindeerAntlers = "reindeer_antlers"
    case neonVisor = "neon_visor"
    case starAura = "star_aura"
    case hologram = "hologram"
    case halo = "halo"

    public var title: String {
        switch self {
        case .pixelShades:
            return "Pixel Shades"
        case .heartPop:
            return "Heart Pop"
        case .shades:
            return "Shades"
        case .blush:
            return "Blush"
        case .santaHat:
            return "Santa Hat"
        case .tonRush:
            return "TON Rush"
        case .goldCrown:
            return "Star King"
        case .morpho:
            return "Morpho"
        case .volt:
            return "Volt"
        case .venice:
            return "Venezia"
        case .catEars:
            return "Cat Ears"
        case .orbit:
            return "Orbit"
        case .chrome:
            return "Hyperdrive"
        case .dragon:
            return "Dragon Breath"
        case .reindeerAntlers:
            return "Reindeer"
        case .neonVisor:
            return "Neon Visor"
        case .starAura:
            return "Star Aura"
        case .hologram:
            return "Hologram"
        case .halo:
            return "Halo"
        }
    }

    /// A collectible can be tried on by anyone and sent only by its owner.
    public var isCollectible: Bool {
        switch self {
        case .pixelShades, .heartPop, .shades, .blush:
            return false
        default:
            return true
        }
    }
}
