import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Zeigt ein Bild an, oder bei mehreren Bildern eine Slideshow mit sanftem Überblenden.
final class ImageWallpaperView: NSView, WallpaperRendering {
    private let imageURLs: [URL]
    private let interval: TimeInterval
    private let maxPixelSize: CGFloat
    private let imageLayer = CALayer()
    private var index = 0
    private var timer: Timer?
    private var paused = false
    private var loadGeneration = 0

    /// - Parameter interval: Sekunden bis zum nächsten Bild (0 = kein Wechsel)
    init(frame frameRect: NSRect, imageURLs: [URL], interval: TimeInterval, backingScale: CGFloat) {
        self.imageURLs = imageURLs
        self.interval = interval
        self.maxPixelSize = max(frameRect.width, frameRect.height) * backingScale
        super.init(frame: frameRect)

        layer = CALayer()
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        imageLayer.frame = bounds
        imageLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        imageLayer.contentsGravity = .resizeAspectFill
        imageLayer.masksToBounds = true
        layer?.addSublayer(imageLayer)

        showCurrentImage(animated: false)
        restartTimer()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) wird nicht unterstützt")
    }

    func setWallpaperPaused(_ paused: Bool) {
        guard paused != self.paused else { return }
        self.paused = paused
        restartTimer()
    }

    func tearDownWallpaper() {
        timer?.invalidate()
        timer = nil
        loadGeneration += 1 // Bilder, die noch laden, werden verworfen
    }

    private func restartTimer() {
        timer?.invalidate()
        timer = nil
        guard !paused, interval > 0, imageURLs.count > 1 else { return }

        let timer = Timer(timeInterval: interval, target: self, selector: #selector(showNextImage), userInfo: nil, repeats: true)
        // Mit etwas Toleranz darf macOS Timer bündeln, das spart Energie.
        timer.tolerance = min(interval * 0.1, 5)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func showNextImage() {
        index = (index + 1) % imageURLs.count
        showCurrentImage(animated: true)
    }

    private func showCurrentImage(animated: Bool) {
        guard !imageURLs.isEmpty else { return }
        let url = imageURLs[index]
        let maxPixelSize = maxPixelSize
        loadGeneration += 1
        let generation = loadGeneration

        // Große Fotos im Hintergrund dekodieren, damit das Menü nicht ruckelt.
        Task.detached(priority: .utility) { [weak self] in
            let image = ImageLoader.loadImage(at: url, maxPixelSize: maxPixelSize)
            await self?.display(image, generation: generation, animated: animated)
        }
    }

    private func display(_ image: CGImage?, generation: Int, animated: Bool) {
        guard generation == loadGeneration, let image else { return }
        if animated {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 1.5
            imageLayer.add(fade, forKey: "fade")
        }
        imageLayer.contents = image
    }
}

/// Bilder finden und speicherschonend laden.
enum ImageLoader {
    static func imageFiles(in folder: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []

        return files
            .filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) ?? false }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Lädt das Bild direkt in Bildschirmgröße, statt ein 50-Megapixel-Foto komplett in den RAM zu packen.
    static func loadImage(at url: URL, maxPixelSize: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
