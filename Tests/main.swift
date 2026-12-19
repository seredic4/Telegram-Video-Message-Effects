import Foundation
import CameraNeo

let masks = RoundVideoMask.allCases
precondition(masks.count == 19)
precondition(Set(masks.map { $0.rawValue }).count == masks.count)
precondition(masks.filter { !$0.isCollectible }.count == 4)
precondition(RoundVideoMaskStore.fileName(for: nil) == "video.mp4")
precondition(RoundVideoMaskStore.mask(slug: "unrelated") == nil)
precondition(RoundVideoMaskStore.mask(slug: "round_video_mask:missing") == nil)
let store = RoundVideoMaskStore.shared
for (index, mask) in masks.enumerated() {
    precondition(!mask.title.isEmpty)
    precondition((mask.price > 0) == mask.isCollectible)
    precondition(RoundVideoMaskStore.mask(slug: RoundVideoMaskStore.slug(for: mask)) == mask)
    let file = RoundVideoMaskStore.fileName(for: mask)
    precondition(store.mask(accountId: 1, stableId: UInt32(index), fileName: file) == mask)
    precondition(store.mask(accountId: 1, stableId: UInt32(index), fileName: nil) == mask)
    precondition(store.mask(accountId: 2, stableId: UInt32(index), fileName: nil) == nil)
}
store.selectedMask = .heartPop
store.acquire(.reindeerAntlers)
precondition(store.isOwned(.reindeerAntlers))
store.defaultMask = .reindeerAntlers
store.tryOn(.pixelShades)
precondition(store.takeOpeningMask() == .pixelShades)
precondition(store.takeOpeningMask() == .reindeerAntlers)
store.defaultMask = nil
precondition(store.takeOpeningMask() == .heartPop)
print("Passed catalog, pricing, message, gift link and default selection checks.")
