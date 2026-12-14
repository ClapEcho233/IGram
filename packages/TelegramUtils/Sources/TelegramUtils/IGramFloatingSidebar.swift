import Cocoa
import InAppSettings
import SwiftSignalKit

public enum IGramFloatingSidebar {
    public static var isEnabled: Bool {
        return IGramSettings.shared.current.floatingSidebar
    }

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

    public static let gap: CGFloat = 8
    static let minimumCornerRadius: CGFloat = 6

    public static var dualInsets: NSEdgeInsets {
        return isEnabled ? NSEdgeInsets(top: gap, left: gap, bottom: gap, right: 0) : NSEdgeInsets()
    }

    public static var windowCornerRadius: CGFloat {
        if #available(macOS 26.0, *) {
            return 16
        }
        return 10
    }

    public static func panelCornerRadius(compact: Bool) -> CGFloat {
        guard isEnabled, !compact else {
            return 0
        }
        return max(windowCornerRadius - gap, minimumCornerRadius)
    }
}
