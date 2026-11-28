import Foundation

/// Fehler mit freundlichen deutschen Meldungen für die Alert-Fenster.
enum TapeteError: LocalizedError {
    case metalUnavailable
    case shaderNotFound(String)
    case shaderCompileFailed(name: String, log: String)
    case fileNotFound(String)
    case noImagesInFolder(String)

    var errorDescription: String? {
        switch self {
        case .metalUnavailable:
            return "Auf diesem Mac ist Metal nicht verfügbar, deshalb können keine Shader laufen."
        case .shaderNotFound(let id):
            return "Der Shader „\(id)“ wurde nicht gefunden."
        case .shaderCompileFailed(let name, let log):
            return "Im Shader „\(name)“ ist ein Fehler:\n\n\(log)"
        case .fileNotFound(let path):
            return "Die Datei wurde nicht gefunden:\n\(path)"
        case .noImagesInFolder(let path):
            return "In diesem Ordner liegen keine Bilder:\n\(path)"
        }
    }
}
