import AppKit
import SwiftUI

/// Inhalt des Menüleisten-Menüs.
struct MenuContent: View {
    @ObservedObject var manager: WallpaperManager

    var body: some View {
        Text(manager.currentTitle)

        Divider()

        Menu("Shader") {
            Picker("Eingebaut", selection: $manager.selectedShaderID) {
                ForEach(manager.builtinShaders) { shader in
                    Text(shader.name).tag(shader.id)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()

            if !manager.userShaders.isEmpty {
                Divider()
                Text("Eigene Shader")
                Picker("Eigene Shader", selection: $manager.selectedShaderID) {
                    ForEach(manager.userShaders) { shader in
                        Text(shader.name).tag(shader.id)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Divider()

            Button("Ordner für eigene Shader öffnen") {
                manager.openUserShaderFolder()
            }
            Button("Eigene Shader neu laden") {
                manager.reloadUserShaders()
            }
        }

        Button("Video auswählen …") {
            manager.chooseVideo()
        }
        Button("Bild auswählen …") {
            manager.chooseImage()
        }
        Button("Ordner für Slideshow auswählen …") {
            manager.chooseSlideshowFolder()
        }

        Divider()

        Picker("Slideshow-Intervall", selection: $manager.slideshowInterval) {
            ForEach(WallpaperManager.slideshowIntervals, id: \.self) { seconds in
                Text(Self.intervalLabel(seconds)).tag(seconds)
            }
        }
        .pickerStyle(.menu)

        Picker("Shader-Bildrate", selection: $manager.shaderFPS) {
            Text("30 FPS (spart Akku)").tag(30)
            Text("60 FPS (extra flüssig)").tag(60)
        }
        .pickerStyle(.menu)

        Divider()

        Button(manager.isPaused ? "Fortsetzen" : "Pausieren") {
            manager.isPaused.toggle()
        }

        Toggle("Beim Login starten", isOn: $manager.launchAtLogin)

        Divider()

        Button("Tapete beenden") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private static func intervalLabel(_ seconds: TimeInterval) -> String {
        let value = Int(seconds)
        switch value {
        case ..<60:
            return "\(value) Sekunden"
        case 60:
            return "1 Minute"
        case ..<3600:
            return "\(value / 60) Minuten"
        case 3600:
            return "1 Stunde"
        default:
            return "\(value / 3600) Stunden"
        }
    }
}
