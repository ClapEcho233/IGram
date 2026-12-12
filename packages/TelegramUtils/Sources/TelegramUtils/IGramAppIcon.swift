import Foundation

/// IGram ships one fixed app icon (MonoBlack, `IGramAppIcon` in Assets.xcassets).
/// Upstream's icon picker (Settings ▸ Appearance, the empty-chat widget, LocalAgent)
/// and the download of icons from the @macos_app_icons channel are turned off.
public enum IGramAppIcon {
    public static let isFixed = true
}
