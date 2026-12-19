import Foundation
import UIKit
import SwiftSignalKit
import Display
import TelegramCore
import AccountContext
import UndoUI
import CameraNeo
import RoundVideoMaskStore
import RoundVideoMaskScreen

struct ReadyVideoRecorderRequest {
    let opensCatalog: Bool
}

extension ChatControllerImpl {
    /// The card of a mask: try on, buy, gift.
    func openRoundVideoMask(_ mask: RoundVideoMask) {
        self.chatDisplayNode.dismissInput()
        self.present(RoundVideoMaskScreen(context: self.context, mask: mask, mode: .card, completion: { [weak self] result in
            guard let self else {
                return
            }
            switch result {
            case .tryOn:
                self.tryOnRoundVideoMask(mask)
            case .gift:
                self.giftRoundVideoMask(mask)
            case .bought:
                self.presentRoundVideoMaskBought(mask)
            }
        }), in: .window(.root))
    }

    var roundVideoRecordingTooltip: String {
        return RoundVideoMaskStrings(self.presentationData.strings).recordingTooltip
    }

    /// Draws the catalog's pictures before it opens.
    func prepareRoundVideoMasks() {
        for mask in RoundVideoMask.allCases {
            mask.loadPicture { _ in }
        }
    }

    /// Opens the round camera without recording. Where it is open already, the recording starts.
    func openRoundVideoCamera(opensCatalog: Bool) {
        guard self.audioRecorderValue == nil else {
            return
        }
        if let videoRecorderValue = self.videoRecorderValue {
            if videoRecorderValue.isReady {
                // The button's touch is still being handled: it would end the recording at once.
                Queue.mainQueue().after(0.05) { [weak videoRecorderValue] in
                    videoRecorderValue?.startFromReady(pressing: false)
                }
            }
            return
        }
        self.chatDisplayNode.dismissInput()
        Queue.mainQueue().after(0.05) { [weak self] in
            guard let self, self.videoRecorderValue == nil, self.audioRecorderValue == nil else {
                return
            }
            if case .audio = self.presentationInterfaceState.interfaceState.mediaRecordingMode {
                // The panel's button belongs to the open camera.
                self.updateChatPresentationInterfaceState(interactive: true, {
                    $0.updatedInterfaceState { $0.withUpdatedMediaRecordingMode(.video) }
                })
            }
            self.readyVideoRecorderRequest = ReadyVideoRecorderRequest(opensCatalog: opensCatalog)
            self.interfaceInteraction?.beginMediaRecording(true)
        }
    }

    /// Opens the round camera with the mask on.
    func tryOnRoundVideoMask(_ mask: RoundVideoMask) {
        guard self.videoRecorderValue == nil, self.audioRecorderValue == nil else {
            return
        }
        RoundVideoMaskStore.account(self.context.account.peerId.toInt64()).tryOn(mask)
        self.openRoundVideoCamera(opensCatalog: false)
    }

    /// Before a message with a mask the user does not own is sent. `completion` runs once the mask is bought.
    func presentRoundVideoMaskPurchase(_ mask: RoundVideoMask, completion: @escaping () -> Void) {
        self.present(RoundVideoMaskScreen(context: self.context, mask: mask, mode: .send, completion: { [weak self] result in
            guard let self, case .bought = result else {
                return
            }
            completion()
            self.presentRoundVideoMaskBought(mask)
        }), in: .window(.root))
    }

    private func presentRoundVideoMaskBought(_ mask: RoundVideoMask) {
        let maskStrings = RoundVideoMaskStrings(self.presentationData.strings)
        self.present(UndoOverlayController(
            presentationData: self.presentationData,
            content: .universal(animation: "star_reaction_appear", scale: 0.066, colors: [:], title: maskStrings.boughtTitle, text: maskStrings.boughtText(mask), customUndoText: nil, timeout: nil),
            elevatedLayout: false,
            position: .top,
            action: { _ in return true }
        ), in: .current)
    }

    private func giftRoundVideoMask(_ mask: RoundVideoMask) {
        let controller = self.context.sharedContext.makePeerSelectionController(PeerSelectionControllerParams(
            context: self.context,
            updatedPresentationData: self.updatedPresentationData,
            filter: [.onlyWriteable, .onlyPrivateChats, .excludeDisabled, .excludeSecretChats],
            title: RoundVideoMaskStrings(self.presentationData.strings).giftRecipient
        ))
        controller.peerSelected = { [weak self, weak controller] peer, _ in
            guard let self else {
                return
            }
            self.addRoundVideoMaskGift(mask, peer: peer, completion: { [weak self] in
                guard let self, let navigationController = self.effectiveNavigationController else {
                    return
                }
                if self.chatLocation.peerId == peer.id {
                    controller?.dismiss()
                    self.chatDisplayNode.historyNode.scrollToEndOfHistory()
                } else {
                    self.context.sharedContext.navigateToChatController(NavigateToChatControllerParams(navigationController: navigationController, context: self.context, chatLocation: .peer(peer), keepStack: .always))
                }
            })
        }
        self.push(controller)
    }

    /// The gift message lives on this device only: nothing goes to the server or to the recipient.
    private func addRoundVideoMaskGift(_ mask: RoundVideoMask, peer: EnginePeer, completion: @escaping () -> Void) {
        RoundVideoMaskStore.account(peer.id.toInt64()).acquire(mask, giftFrom: self.context.account.peerId.toInt64())
        let _ = (self.context.engine.messages.insertLocalActionMessage(peerId: peer.id, action: .giftCode(slug: RoundVideoMaskStore.slug(for: mask), fromGiveaway: false, isUnclaimed: false, boostPeerId: nil, months: 0, currency: nil, amount: nil, cryptoCurrency: nil, cryptoAmount: nil, text: nil, entities: nil))
        |> deliverOnMainQueue).startStandalone(completed: completion)
    }
}
