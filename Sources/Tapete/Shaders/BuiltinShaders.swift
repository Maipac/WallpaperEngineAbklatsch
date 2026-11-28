import Foundation

/// Die eingebauten Shader. Jeder ist nur die `wallpaper(...)`-Funktion;
/// Header (mit tp_hash, tp_noise, tp_fbm, tp_palette) und Footer kommen aus `ShaderLibrary`.
extension ShaderLibrary {
    static let builtins: [ShaderInfo] = [
        ShaderInfo(id: "aurora", name: "Nordlicht", fileName: "Nordlicht.metal", body: aurora),
        ShaderInfo(id: "farbfluss", name: "Farbfluss", fileName: "Farbfluss.metal", body: colorFlow),
        ShaderInfo(id: "synthwave", name: "Retro-Sonnenuntergang", fileName: "Synthwave.metal", body: synthwave),
        ShaderInfo(id: "sternenflug", name: "Sternenflug", fileName: "Sternenflug.metal", body: starfield),
        ShaderInfo(id: "plasma", name: "Plasma", fileName: "Plasma.metal", body: plasma)
    ]

    // MARK: Nordlicht: Polarlichter über einer Bergkette

    private static let aurora = """
    float4 wallpaper(float2 uv, float time, float2 resolution) {
        float aspect = resolution.x / resolution.y;
        float2 p = float2(uv.x * aspect, uv.y);
        float t = time * 0.05;

        // Nachthimmel: am Horizont etwas heller
        float3 col = mix(float3(0.02, 0.05, 0.10), float3(0.0, 0.01, 0.04), uv.y);

        // Funkelnde Sterne
        float2 starGrid = p * 90.0;
        float2 cell = floor(starGrid);
        float rnd = tp_hash(cell);
        float2 starOffset = float2(tp_hash(cell + 11.0), tp_hash(cell + 23.0)) - 0.5;
        float starDist = length(fract(starGrid) - 0.5 - starOffset * 0.6);
        float twinkle = 0.6 + 0.4 * sin(time * 1.5 + rnd * 40.0);
        float star = step(0.985, rnd) * (1.0 - smoothstep(0.0, 0.12, starDist)) * twinkle;
        col += float3(0.9, 0.95, 1.0) * star * smoothstep(0.25, 0.6, uv.y);

        // Drei Lichtvorhänge, die langsam wabern
        for (int i = 0; i < 3; i++) {
            float fi = float(i);
            float wave = tp_fbm(float2(p.x * 0.8 + fi * 4.3 - t, t * 0.7 + fi * 1.7));
            float base = 0.45 + fi * 0.09 + (wave - 0.5) * 0.45;
            float d = uv.y - base;

            // scharfe Unterkante, nach oben weich auslaufend
            float curtain = d > 0.0 ? exp(-d * 4.5) : exp(d * 40.0);
            // senkrechte Lichtstrahlen
            float rays = 0.55 + 0.45 * tp_noise(float2(p.x * 25.0 + fi * 13.0, t * 3.0));
            // unten grün, oben violett
            float3 tint = mix(float3(0.1, 1.0, 0.55), float3(0.55, 0.25, 1.0), saturate(d * 2.5 + fi * 0.15));

            col += tint * curtain * rays * (0.32 - fi * 0.07);
        }

        // Berg-Silhouette
        float ridge = 0.10 + 0.08 * tp_fbm(float2(p.x * 1.6, 3.7));
        float mountain = 1.0 - smoothstep(ridge, ridge + 0.004, uv.y);
        col = mix(col, float3(0.005, 0.01, 0.02), mountain);

        return float4(col, 1.0);
    }
    """

    // MARK: Farbfluss: ruhige, ineinander fließende Farben

    private static let colorFlow = """
    float4 wallpaper(float2 uv, float time, float2 resolution) {
        float2 p = uv * float2(resolution.x / resolution.y, 1.0) * 1.6;
        float t = time * 0.03;

        // "Domain Warping": Rauschen verbiegt Rauschen, das sieht aus wie Flüssigkeit
        float2 q = float2(tp_fbm(p + float2(0.0, t)),
                          tp_fbm(p + float2(5.2, 1.3) - t));
        float2 r = float2(tp_fbm(p + 3.0 * q + float2(1.7, 9.2) + 1.5 * t),
                          tp_fbm(p + 3.0 * q + float2(8.3, 2.8) - 1.2 * t));
        float f = tp_fbm(p + 3.0 * r);

        float3 col = mix(float3(0.10, 0.12, 0.35), float3(0.55, 0.20, 0.55), saturate(f * f * 3.0));
        col = mix(col, float3(0.95, 0.55, 0.45), saturate(length(q) - 0.55));
        col = mix(col, float3(0.15, 0.65, 0.75), saturate(r.x * r.x * 1.2));
        col *= 0.55 + 0.6 * f;

        return float4(col, 1.0);
    }
    """

    // MARK: Retro-Sonnenuntergang: Neon-Gitter und gestreifte Sonne

    private static let synthwave = """
    float4 wallpaper(float2 uv, float time, float2 resolution) {
        float aspect = resolution.x / resolution.y;
        float2 p = float2((uv.x - 0.5) * aspect, uv.y);
        const float horizon = 0.36;
        float3 col;

        if (p.y > horizon) {
            // Himmel: Pink am Horizont, oben Dunkelviolett
            float h = (p.y - horizon) / (1.0 - horizon);
            col = mix(float3(0.95, 0.30, 0.50), float3(0.06, 0.02, 0.18), pow(h, 0.55));

            // ein paar Sterne ganz oben
            float2 starGrid = p * 70.0;
            float rnd = tp_hash(floor(starGrid));
            float star = step(0.992, rnd) * (1.0 - smoothstep(0.0, 0.15, length(fract(starGrid) - 0.5)));
            col += star * smoothstep(0.4, 0.9, h) * 0.8;

            // Sonne mit Streifen, die nach unten breiter werden
            const float sunRadius = 0.2;
            float2 sunCenter = float2(0.0, horizon + sunRadius);
            float r = length(p - sunCenter);
            float3 sunColor = mix(float3(1.0, 0.15, 0.55), float3(1.0, 0.85, 0.25),
                                  saturate((p.y - horizon) / (sunRadius * 2.0)));
            float sun = 1.0 - smoothstep(sunRadius - 0.003, sunRadius, r);
            float below = saturate((sunCenter.y - p.y) / sunRadius); // 0 = Mitte, 1 = unten
            float gap = step(fract(p.y * 28.0 - time * 0.25), below * 0.7);
            sun *= 1.0 - gap;

            col += float3(1.0, 0.3, 0.6) * 0.35 * exp(-r * 5.0); // Leuchten
            col = mix(col, sunColor, sun);
        } else {
            // Boden: perspektivisches Gitter, das auf dich zukommt
            float depth = horizon - p.y;              // 0 am Horizont
            float z = 0.3 / max(depth, 0.0005);       // Entfernung
            float2 world = float2(p.x * z, z + time * 0.8);
            float2 g = abs(fract(world + 0.5) - 0.5); // 0 genau auf einer Linie

            // Linienbreite in Pixeln umrechnen, damit nichts flimmert
            float pixel = 1.0 / resolution.y;
            float widthX = z * pixel * 1.5;
            float widthZ = z * z / 0.3 * pixel * 1.5;
            float lines = max(1.0 - smoothstep(widthX * 0.5, widthX * 1.5, g.x),
                              1.0 - smoothstep(widthZ * 0.5, widthZ * 1.5, g.y));
            lines *= smoothstep(0.0, 0.1, depth);

            col = float3(0.04, 0.0, 0.08) + float3(1.0, 0.25, 0.85) * lines;
            col += float3(1.0, 0.3, 0.6) * exp(-depth * 30.0) * 0.5; // Dunst am Horizont
        }

        return float4(col, 1.0);
    }
    """

    // MARK: Sternenflug: durch Sterne und Nebel fliegen

    private static let starfield = """
    float4 wallpaper(float2 uv, float time, float2 resolution) {
        float2 p = (uv - 0.5) * float2(resolution.x / resolution.y, 1.0);
        float t = time * 0.06;

        // farbiger Nebel im Hintergrund
        float nebula = tp_fbm(p * 1.8 + float2(t * 0.5, -t * 0.3));
        float3 col = float3(0.0, 0.0, 0.015)
                   + float3(0.25, 0.08, 0.35) * nebula * nebula * 0.8
                   + float3(0.02, 0.10, 0.20) * tp_fbm(p * 3.0 - t) * 0.5;

        // vier Sternenebenen, die nacheinander auf dich zufliegen
        for (int i = 0; i < 4; i++) {
            float fi = float(i);
            float layerDepth = fract(t + fi * 0.25);   // 0 = fern, 1 = ganz nah
            float scale = mix(20.0, 1.5, layerDepth);
            float fade = smoothstep(0.0, 0.25, layerDepth) * (1.0 - smoothstep(0.85, 1.0, layerDepth));

            float2 q = p * scale + fi * 31.7;
            float2 cell = floor(q);
            float rnd = tp_hash(cell);
            float2 offset = float2(tp_hash(cell + 5.3), tp_hash(cell + 9.1)) - 0.5;
            float d = length(fract(q) - 0.5 - offset * 0.6);

            float size = 0.015 + 0.03 * rnd;
            float star = (1.0 - smoothstep(0.0, size, d))
                       + 0.25 * (1.0 - smoothstep(0.0, size * 5.0, d));
            float3 tint = mix(float3(0.7, 0.8, 1.0), float3(1.0, 0.75, 0.6), tp_hash(cell + 2.2));

            col += tint * star * fade * step(0.25, rnd);
        }

        return float4(col, 1.0);
    }
    """

    // MARK: Plasma: der bunte Klassiker aus der Demoszene

    private static let plasma = """
    float4 wallpaper(float2 uv, float time, float2 resolution) {
        float2 p = (uv - 0.5) * float2(resolution.x / resolution.y, 1.0) * 4.0;
        float t = time * 0.4;

        float v = sin(p.x + t);
        v += sin((p.y + t) * 0.5);
        v += sin((p.x + p.y + t) * 0.5);
        float2 c = p + float2(2.0 * sin(t / 3.0), 2.0 * cos(t / 2.0));
        v += sin(sqrt(dot(c, c) + 1.0) + t);
        v *= 0.5;

        float3 col = tp_palette(v * 0.25 + time * 0.02,
                                float3(0.5), float3(0.5), float3(1.0), float3(0.0, 0.33, 0.67));
        return float4(col * 0.9, 1.0);
    }
    """
}
