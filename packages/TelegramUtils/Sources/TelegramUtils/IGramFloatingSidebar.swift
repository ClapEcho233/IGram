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
    static let windowCornerRadius: Double = 28
    private static var systemWindowCornerRadius: Double?

    public static var dualInsets: NSEdgeInsets {
        return isEnabled ? NSEdgeInsets(top: gap, left: gap, bottom: gap, right: 0) : NSEdgeInsets()
    }

    public static func applyWindowCorners(_ window: NSWindow, standard: Bool) {
        guard #available(macOS 27.0, *) else {
            return
        }
        guard window.responds(to: Selector(("_setCornerRadius:"))) else {
            return
        }
        if systemWindowCornerRadius == nil, window.responds(to: Selector(("_cornerRadius"))) {
            systemWindowCornerRadius = (window.value(forKey: "cornerRadius") as? NSNumber)?.doubleValue
        }
        let radius: Double
        if isEnabled {
            radius = standard && !window.styleMask.contains(.fullScreen) ? windowCornerRadius : 0
        } else if let systemWindowCornerRadius {
            radius = systemWindowCornerRadius
        } else {
            return
        }
        window.setValue(NSNumber(value: radius), forKey: "cornerRadius")
    }
}
