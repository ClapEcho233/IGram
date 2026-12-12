import ModalAlerts
import Postbox
import TelegramContext
import TelegramUtils
import TGUIKit

enum IGramStoryGate {
    static func open(context: any AccountContextProtocol, peerId: PeerId?, _ show: @escaping () -> Void) {
        guard IGramGhost.asksBeforeOpeningStory, peerId != context.peerId else {
            show()
            return
        }
        verifyAlert(for: context.window, header: L.iGram.storyAlertTitle, information: L.iGram.storyAlertText, ok: L.iGram.storyAlertView, option: L.iGram.storyAlertWithoutViews, optionIsSelected: nil, successHandler: { result in
            if result == .thrid {
                IGramGhost.stopSendingStoryViews()
            }
            show()
        })
    }
}
