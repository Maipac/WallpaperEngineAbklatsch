import AppKit

/// Gemeinsame Schnittstelle aller Hintergrund-Ansichten (Shader, Video, Bild).
@MainActor
protocol WallpaperRendering: AnyObject {
    /// Anhalten bzw. weiterlaufen lassen, um Akku zu sparen.
    func setWallpaperPaused(_ paused: Bool)
    /// Alles stoppen und Ressourcen freigeben, bevor die Ansicht ersetzt wird.
    func tearDownWallpaper()
}
