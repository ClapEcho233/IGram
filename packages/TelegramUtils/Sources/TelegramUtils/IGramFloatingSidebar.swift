import Cocoa
import InAppSettings
import SwiftSignalKit

/// IGram ▸ Appearance ▸ Floating Sidebar. Telegram 13.5.0 made the chat list
/// pane flush with the window; this keeps the older floating "island": an 8 pt
/// gap around the list in the two-pane layout and rounded corners on the shell.
public enum IGramFloatingSidebar {
    public static var isEnabled: Bool {
        return IGramSettings.shared.current.floatingSidebar
    }

    /// Fires on every change of the setting (not on the first value).
    public static var changes: Signal<Bool, NoError> {
        return Signal { subscriber in
            var first = true
            return (IGramSettings.shared.signal |> map { $0.floatingSidebar } |> distinctUntilChanged).start(next: { value in
                if first {
                    first = false
                } else {
                    subscriber.putNext(value)
                }
            })
        }
    }

    /// Insets of the chat list pane in the two-pane layout.
    public static var dualInsets: NSEdgeInsets {
        return isEnabled ? NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 0) : NSEdgeInsets()
    }
}
