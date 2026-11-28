import AppKit

/// Baut das Fenster, das als Hintergrund dient.
///
/// Der ganze Trick hinter Live-Wallpapern auf dem Mac:
/// - randloses Fenster in genau der Größe des Bildschirms
/// - Fensterebene `desktopWindow`: über dem normalen Hintergrundbild,
///   aber unter den Desktop-Icons und allen anderen Fenstern
/// - auf allen Spaces sichtbar, bleibt bei Mission Control stehen
/// - Mausklicks gehen einfach durch das Fenster hindurch
@MainActor
enum DesktopWindow {
    static func make(for screen: NSScreen) -> NSWindow {
        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.setFrame(screen.frame, display: false)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isOpaque = true
        window.hasShadow = false
        window.backgroundColor = .black
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        return window
    }
}
