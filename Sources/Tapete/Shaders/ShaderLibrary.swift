import Foundation

/// Ein Shader-Hintergrund: eingebaut oder eine `.metal`-Datei aus dem eigenen Ordner.
struct ShaderInfo: Identifiable, Hashable {
    let id: String
    let name: String
    /// Dateiname für Fehlermeldungen, damit die Zeilennummern zu deiner Datei passen
    let fileName: String
    /// Nur die `wallpaper(...)`-Funktion (plus eigene Helfer). Header und Footer kommen automatisch dazu.
    let body: String
}

/// Verwaltet eingebaute und eigene Shader und baut daraus vollständigen Metal-Code.
///
/// Ein Shader besteht nur aus einer Funktion:
///
///     float4 wallpaper(float2 uv, float time, float2 resolution)
///
/// Tapete hängt davor einen Header (Vertex-Shader, Helfer wie `tp_noise`) und
/// dahinter einen Footer, der `wallpaper` für jeden Pixel aufruft.
/// Kompiliert wird zur Laufzeit, deshalb kannst du eigene Shader einfach als
/// Textdatei in den Ordner legen.
enum ShaderLibrary {
    static let userPrefix = "user:"

    /// ~/Library/Application Support/Tapete/Shaders
    static var userFolder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Tapete/Shaders", isDirectory: true)
    }

    static func fullSource(for shader: ShaderInfo) -> String {
        let safeName = shader.fileName.replacingOccurrences(of: "\"", with: "'")
        return header
            + "\n#line 1 \"\(safeName)\"\n"
            + shader.body
            + "\n#line 1 \"Tapete-Footer\"\n"
            + footer
    }

    /// Legt den Ordner für eigene Shader an und beim ersten Start eine Beispieldatei.
    static func prepareUserFolder() {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: userFolder, withIntermediateDirectories: true)

        let markerKey = "exampleShaderWritten"
        guard !UserDefaults.standard.bool(forKey: markerKey) else { return }
        let exampleURL = userFolder.appendingPathComponent("Beispiel.metal")
        if !fileManager.fileExists(atPath: exampleURL.path) {
            try? exampleShader.write(to: exampleURL, atomically: true, encoding: .utf8)
        }
        UserDefaults.standard.set(true, forKey: markerKey)
    }

    static func loadUserShaders() -> [ShaderInfo] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: userFolder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []

        return files
            .filter { $0.pathExtension.lowercased() == "metal" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .compactMap { url in
                guard let body = try? String(contentsOf: url, encoding: .utf8) else { return nil }
                return ShaderInfo(
                    id: userPrefix + url.lastPathComponent,
                    name: url.deletingPathExtension().lastPathComponent,
                    fileName: url.lastPathComponent,
                    body: body
                )
            }
    }

    /// Schreibt alle eingebauten Shader (plus das Beispiel) als vollständige `.metal`-Dateien.
    @discardableResult
    static func exportAll(to folder: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let example = ShaderInfo(id: "beispiel", name: "Beispiel", fileName: "Beispiel.metal", body: exampleShader)
        var written: [URL] = []
        for shader in builtins + [example] {
            let url = folder.appendingPathComponent("\(shader.id).metal")
            try fullSource(for: shader).write(to: url, atomically: true, encoding: .utf8)
            written.append(url)
        }
        return written
    }

    // MARK: - Metal-Code drumherum

    static let header = """
    #include <metal_stdlib>
    using namespace metal;

    // Werte, die Tapete jedem Frame mitgibt (muss zu ShaderUniforms in Swift passen)
    struct TapeteUniforms {
        float2 resolution;
        float time;
        float padding;
    };

    struct TapeteVertexOut {
        float4 position [[position]];
        float2 uv;
    };

    // Ein Dreieck, das größer ist als der Bildschirm, deckt alles ab.
    // uv: (0,0) unten links bis (1,1) oben rechts
    vertex TapeteVertexOut tapete_vertex(uint vid [[vertex_id]]) {
        float2 corner = float2(float((vid << 1) & 2u), float(vid & 2u));
        TapeteVertexOut out;
        out.position = float4(corner * 2.0 - 1.0, 0.0, 1.0);
        out.uv = corner;
        return out;
    }

    // ---------- Helfer, die du in jedem Shader benutzen kannst ----------

    // Pseudo-Zufallszahl 0..1 für einen Punkt
    float tp_hash(float2 p) {
        p = fract(p * float2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
    }

    // Weiches Rauschen 0..1
    float tp_noise(float2 p) {
        float2 i = floor(p);
        float2 f = fract(p);
        float a = tp_hash(i);
        float b = tp_hash(i + float2(1.0, 0.0));
        float c = tp_hash(i + float2(0.0, 1.0));
        float d = tp_hash(i + float2(1.0, 1.0));
        float2 s = f * f * (3.0 - 2.0 * f);
        return mix(mix(a, b, s.x), mix(c, d, s.x), s.y);
    }

    // Mehrere Rausch-Schichten übereinander ("fractal Brownian motion"), wirkt wie Wolken
    float tp_fbm(float2 p) {
        float value = 0.0;
        float amplitude = 0.5;
        for (int i = 0; i < 5; i++) {
            value += amplitude * tp_noise(p);
            p = p * 2.02 + float2(1.7, 9.2);
            amplitude *= 0.5;
        }
        return value;
    }

    // Weiche Farbverläufe aus Cosinus-Wellen (Idee von Inigo Quilez)
    float3 tp_palette(float t, float3 a, float3 b, float3 c, float3 d) {
        return a + b * cos(6.2831853 * (c * t + d));
    }
    """

    static let footer = """
    fragment float4 tapete_fragment(TapeteVertexOut in [[stage_in]],
                                    constant TapeteUniforms &u [[buffer(0)]]) {
        return wallpaper(in.uv, u.time, u.resolution);
    }
    """

    // MARK: - Beispiel für eigene Shader

    static let exampleShader = """
    // ==========================================================
    //  Tapete – dein eigener Shader 🎨
    // ==========================================================
    //
    //  Jede .metal-Datei in diesem Ordner erscheint im Menü unter
    //  "Shader". Du brauchst nur EINE Funktion:
    //
    //    float4 wallpaper(float2 uv, float time, float2 resolution)
    //
    //    uv         Position auf dem Bildschirm:
    //               (0,0) = unten links, (1,1) = oben rechts
    //    time       Sekunden seit dem Start
    //    resolution Größe in Pixeln, z. B. (1512, 982)
    //
    //    Rückgabe:  float4(rot, grün, blau, 1.0), jeweils 0.0 bis 1.0
    //
    //  Fertige Helfer:
    //    tp_hash(p)    Zufallszahl 0..1
    //    tp_noise(p)   weiches Rauschen 0..1
    //    tp_fbm(p)     wolkiges Rauschen 0..1
    //    tp_palette(t, a, b, c, d)   bunte Farbverläufe
    //
    //  Nach dem Speichern: Menü → Shader → "Eigene Shader neu laden".
    //  Bei einem Fehler zeigt Tapete die Zeile an, und der alte
    //  Hintergrund läuft einfach weiter.
    // ==========================================================

    float4 wallpaper(float2 uv, float time, float2 resolution) {
        // Mitte des Bildschirms = (0,0), ohne Verzerrung durchs Seitenverhältnis
        float2 p = (uv - 0.5) * float2(resolution.x / resolution.y, 1.0);

        // Abstand zur Mitte: daraus werden Ringe, die nach außen wandern
        float d = length(p);
        float rings = 0.5 + 0.5 * sin(d * 30.0 - time * 2.0);

        // Farbe hängt vom Abstand und von der Zeit ab
        float3 color = tp_palette(d + time * 0.1,
                                  float3(0.5), float3(0.5),
                                  float3(1.0), float3(0.0, 0.1, 0.2));

        return float4(color * rings, 1.0);
    }
    """
}
