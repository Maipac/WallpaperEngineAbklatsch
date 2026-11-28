import Foundation

/// Einstiegspunkt der App.
///
/// Normalerweise startet hier einfach die SwiftUI-App. Mit
/// `Tapete --export-shaders <ordner>` werden stattdessen alle eingebauten
/// Shader als komplette `.metal`-Dateien exportiert. Das nutzt die CI, um die
/// Shader mit Apples Metal-Compiler zu prüfen, und du kannst sie als Vorlage
/// für eigene Shader verwenden.
@main
enum Entry {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments

        if let flagIndex = arguments.firstIndex(of: "--export-shaders") {
            let target = arguments.indices.contains(flagIndex + 1) ? arguments[flagIndex + 1] : "exported-shaders"
            do {
                let files = try ShaderLibrary.exportAll(to: URL(fileURLWithPath: target, isDirectory: true))
                for file in files {
                    print("✔︎ \(file.path)")
                }
            } catch {
                FileHandle.standardError.write(Data("Export fehlgeschlagen: \(error.localizedDescription)\n".utf8))
                exit(1)
            }
            return
        }

        TapeteApp.main()
    }
}
