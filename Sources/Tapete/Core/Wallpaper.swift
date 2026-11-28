import Foundation

/// Ein Hintergrund, den Tapete anzeigen kann.
/// Wird als JSON in den UserDefaults gespeichert, damit er nach einem Neustart wieder da ist.
enum Wallpaper: Codable, Equatable {
    /// Eingebauter Shader (z. B. "aurora") oder eigener Shader ("user:Datei.metal")
    case shader(id: String)
    /// Video in Endlosschleife (MP4, MOV, M4V …)
    case video(path: String)
    /// Ein einzelnes Bild
    case image(path: String)
    /// Alle Bilder eines Ordners, die nacheinander eingeblendet werden
    case slideshow(folderPath: String)

    static let standard = Wallpaper.shader(id: "aurora")
}
