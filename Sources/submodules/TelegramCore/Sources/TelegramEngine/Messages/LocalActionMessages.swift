import Foundation
import Postbox
import SwiftSignalKit

/// Adds a service message from the current user that stays on this device: it is never sent.
func _internal_insertLocalActionMessage(account: Account, peerId: PeerId, action: TelegramMediaActionType) -> Signal<Void, NoError> {
    let timestamp = Int32(account.network.context.globalTime())
    let threadId: Int64? = peerId == account.peerId ? account.peerId.toInt64() : nil
    return account.postbox.transaction { transaction -> Void in
        let message = StoreMessage(peerId: peerId, namespace: Namespaces.Message.Local, customStableId: nil, globallyUniqueId: Int64.random(in: Int64.min ... Int64.max), groupingKey: nil, threadId: threadId, timestamp: timestamp, flags: [], tags: [], globalTags: [], localTags: [], forwardInfo: nil, authorId: account.peerId, text: "", attributes: [], media: [TelegramMediaAction(action: action)])
        let _ = transaction.addMessages([message], location: .Random)
        updatePeerChatInclusionWithMinTimestamp(transaction: transaction, id: peerId, minTimestamp: timestamp, forceRootGroupIfNotExists: true)
    }
}
