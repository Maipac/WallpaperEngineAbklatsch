import AppKit
import SwiftUI

/// Die App besteht nur aus einem Icon in der Menüleiste: kein Dock-Icon, kein Fenster.
/// Die eigentlichen Hintergründe sind randlose Fenster auf der Desktop-Ebene,
/// die der `WallpaperManager` verwaltet.
struct TapeteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Tapete", systemImage: "sparkles") {
            MenuContent(manager: WallpaperManager.shared)
        }
        .menuBarExtraStyle(.menu)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // Kein Dock-Icon, auch wenn die App direkt aus Xcode (ohne Info.plist) läuft.
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        WallpaperManager.shared.start()
    }
}
