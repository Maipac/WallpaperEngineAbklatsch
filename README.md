# Tapete ✨

Kostenlose Live-Wallpaper für den Mac: native mit Swift, SwiftUI und Metal gebaut.
Tapete ist eine eigenständige App und enthält keinen Code und keine Inhalte von anderen Wallpaper-Programmen.

## Was kann Tapete?

- **Shader-Animationen**, live auf der Grafikkarte berechnet: Nordlicht, Farbfluss, Retro-Sonnenuntergang, Sternenflug, Plasma
- **Eigene Shader**: Leg eine `.metal`-Datei in einen Ordner, und sie erscheint sofort im Menü
- **Videos** (MP4, MOV, M4V …), stumm in Endlosschleife und hardwarebeschleunigt
- **Bilder & Slideshows** aus einem Ordner, mit sanftem Überblenden
- **Menüleisten-App**: kein Dock-Icon, alles über das ✨-Symbol oben rechts
- Funktioniert auf allen Bildschirmen und allen Spaces
- Pausiert automatisch, wenn der Bildschirm schläft oder gesperrt ist
- Optionaler Autostart beim Login

## Voraussetzungen

- macOS 13 Ventura oder neuer
- Xcode 15 oder neuer

## Starten

### Variante A: In Xcode (zum Entwickeln)

```bash
open Package.swift
```

Dann oben das Schema **Tapete** und **My Mac** wählen und auf ▶︎ klicken.
Das ✨-Symbol erscheint in der Menüleiste.

### Variante B: Als fertige App

```bash
./scripts/build-app.sh
open build/Tapete.app
# oder dauerhaft installieren:
cp -R build/Tapete.app /Applications/
```

Der Autostart beim Login funktioniert nur in dieser Variante.

### Variante C: Fertig gebaut von GitHub

Bei jedem Push baut GitHub Actions die App auf einem echten Mac.
Unter **Actions → letzter Build → Artifacts → Tapete** kannst du die ZIP-Datei herunterladen.
Weil die App nicht von Apple notarisiert ist, blockiert macOS sie beim ersten Öffnen. So gibst du sie frei:

```bash
xattr -dr com.apple.quarantine /Pfad/zu/Tapete.app
```

## Eigene Shader schreiben 🎨

1. Menü → **Shader → Ordner für eigene Shader öffnen**
   (`~/Library/Application Support/Tapete/Shaders`)
2. Dort liegt schon eine `Beispiel.metal`. Kopier sie und benenn sie um, zum Beispiel in `MeinShader.metal`.
3. Du schreibst nur **eine** Funktion:

```metal
float4 wallpaper(float2 uv, float time, float2 resolution) {
    // uv: (0,0) = unten links, (1,1) = oben rechts
    float3 farbe = float3(uv.x, uv.y, 0.5 + 0.5 * sin(time));
    return float4(farbe, 1.0);
}
```

4. Menü → **Shader → Eigene Shader neu laden**

Diese Helfer kannst du überall benutzen: `tp_hash`, `tp_noise`, `tp_fbm` und `tp_palette`.
Bei einem Fehler zeigt Tapete die Meldung mit der passenden Zeilennummer, und der alte Hintergrund läuft einfach weiter.

Die eingebauten Shader liegen in `Sources/Tapete/Shaders/BuiltinShaders.swift`. Sie sind gute Vorlagen!
Mit `swift run Tapete --export-shaders exported-shaders` bekommst du alle Shader als vollständige `.metal`-Dateien.
Die Sprache ist die **Metal Shading Language**, sehr ähnlich zu GLSL bzw. Shadertoy.

## Wie funktioniert das?

Der Trick hinter Live-Wallpapern auf dem Mac ist erstaunlich simpel (siehe `Core/DesktopWindow.swift`):

Für jeden Bildschirm erzeugt Tapete ein **randloses Fenster auf der Desktop-Ebene**
(`CGWindowLevelForKey(.desktopWindow)`). Es liegt über dem normalen Hintergrundbild,
aber unter den Desktop-Icons und allen anderen Fenstern. Es ist auf allen Spaces sichtbar,
und Mausklicks gehen einfach hindurch. In dieses Fenster zeichnet Tapete dann mit
Metal, AVFoundation oder Core Animation.

```
Sources/Tapete/
├── App/
│   ├── Entry.swift              Einstieg (+ --export-shaders)
│   ├── TapeteApp.swift          SwiftUI-App mit MenuBarExtra
│   └── MenuContent.swift        das Menü
├── Core/
│   ├── WallpaperManager.swift   Herzstück: Fenster, Wechsel, Pause, Speichern
│   ├── DesktopWindow.swift      das Fenster auf Desktop-Ebene
│   ├── Wallpaper.swift          Datenmodell
│   └── TapeteError.swift        Fehlermeldungen
├── Renderers/
│   ├── ShaderWallpaperView.swift   Metal
│   ├── VideoWallpaperView.swift    AVFoundation
│   └── ImageWallpaperView.swift    Bilder & Slideshow
└── Shaders/
    ├── ShaderLibrary.swift      Header/Footer, eigene Shader laden
    └── BuiltinShaders.swift     die eingebauten Shader
```

### Energiesparen

- Shader laufen standardmäßig mit 30 FPS und in Punkt-Auflösung statt Retina (ein Viertel der Pixel)
- Videos verhindern nicht, dass der Bildschirm in den Ruhezustand geht
- Bilder werden direkt in Bildschirmgröße dekodiert
- Pause bei Ruhezustand und Sperrbildschirm

## Ideen für später

- Pro Bildschirm ein eigener Hintergrund
- Automatisch pausieren bei Vollbild-Apps oder im Akkubetrieb
- Shader, die auf die Maus oder auf Musik reagieren
- Webseiten bzw. HTML als Hintergrund (`WKWebView`)
- Ein Einstellungsfenster mit Vorschaubildern

## Lizenz

Apache 2.0, siehe [LICENSE](LICENSE).
