import AppKit
import ServiceManagement
import UniformTypeIdentifiers

/// Das Herz der App.
///
/// Merkt sich den aktuellen Hintergrund, baut für jeden Bildschirm ein
/// Desktop-Fenster und reagiert auf neue Bildschirme, Ruhezustand und Sperrbildschirm.
@MainActor
final class WallpaperManager: NSObject, ObservableObject {
    static let shared = WallpaperManager()

    static let slideshowIntervals: [TimeInterval] = [10, 30, 60, 300, 900, 3600]

    // MARK: - Zustand fürs Menü

    @Published private(set) var current: Wallpaper
    @Published private(set) var userShaders: [ShaderInfo] = []

    @Published var isPaused = false {
        didSet { applyPauseState() }
    }

    @Published var slideshowInterval: TimeInterval {
        didSet {
            UserDefaults.standard.set(slideshowInterval, forKey: Keys.slideshowInterval)
            if case .slideshow = current { reloadCurrent() }
        }
    }

    @Published var shaderFPS: Int {
        didSet {
            UserDefaults.standard.set(shaderFPS, forKey: Keys.shaderFPS)
            if case .shader = current { reloadCurrent() }
        }
    }

    @Published var launchAtLogin = false {
        didSet {
            guard !isSyncingLaunchAtLogin, launchAtLogin != oldValue else { return }
            updateLoginItem(enabled: launchAtLogin)
        }
    }

    let builtinShaders = ShaderLibrary.builtins

    var allShaders: [ShaderInfo] { builtinShaders + userShaders }

    /// Für die Shader-Auswahl im Menü: ID des laufenden Shaders, oder "", wenn gerade kein Shader läuft.
    var selectedShaderID: String {
        get {
            if case .shader(let id) = current { return id }
            return ""
        }
        set {
            select(.shader(id: newValue))
        }
    }

    var currentTitle: String {
        let title: String
        switch current {
        case .shader(let id):
            title = "Shader: " + (allShaders.first(where: { $0.id == id })?.name ?? id)
        case .video(let path):
            title = "Video: " + URL(fileURLWithPath: path).lastPathComponent
        case .image(let path):
            title = "Bild: " + URL(fileURLWithPath: path).lastPathComponent
        case .slideshow(let folderPath):
            title = "Slideshow: " + URL(fileURLWithPath: folderPath).lastPathComponent
        }
        return isPaused ? title + " (pausiert)" : title
    }

    // MARK: - Intern

    /// Was ein Hintergrund zum Anzeigen braucht, schon geprüft und vorbereitet.
    private enum Content {
        case shader(ShaderProgram)
        case video(URL)
        case images([URL])
        case empty
    }

    private enum Keys {
        static let wallpaper = "currentWallpaper"
        static let slideshowInterval = "slideshowInterval"
        static let shaderFPS = "shaderFPS"
    }

    private var windows: [NSWindow] = []
    private var screensAsleep = false
    private var sessionInactive = false
    private var isSyncingLaunchAtLogin = false
    private var started = false

    private override init() {
        let defaults = UserDefaults.standard
        current = Self.loadSavedWallpaper() ?? .standard
        let interval = defaults.double(forKey: Keys.slideshowInterval)
        slideshowInterval = interval > 0 ? interval : 30
        let fps = defaults.integer(forKey: Keys.shaderFPS)
        shaderFPS = fps > 0 ? fps : 30
        super.init()
    }

    func start() {
        guard !started else { return }
        started = true

        ShaderLibrary.prepareUserFolder()
        userShaders = ShaderLibrary.loadUserShaders()
        syncLaunchAtLogin()
        registerObservers()
        rebuildWindows()
    }

    // MARK: - Hintergrund wechseln

    /// Wechselt zu einem neuen Hintergrund. Wenn er nicht geladen werden kann
    /// (z. B. Fehler im Shader), bleibt der alte stehen und es gibt eine Meldung.
    func select(_ wallpaper: Wallpaper) {
        do {
            let content = try prepareContent(for: wallpaper)
            current = wallpaper
            save()
            apply(content)
        } catch {
            showAlert(title: "Das hat leider nicht geklappt", message: error.localizedDescription)
        }
    }

    func chooseVideo() {
        if let url = openPanel(message: "Wähle ein Video für deinen Hintergrund", contentTypes: [.movie]) {
            select(.video(path: url.path))
        }
    }

    func chooseImage() {
        if let url = openPanel(message: "Wähle ein Bild für deinen Hintergrund", contentTypes: [.image]) {
            select(.image(path: url.path))
        }
    }

    func chooseSlideshowFolder() {
        if let url = openPanel(message: "Wähle einen Ordner mit Bildern für die Slideshow", contentTypes: nil) {
            select(.slideshow(folderPath: url.path))
        }
    }

    func openUserShaderFolder() {
        ShaderLibrary.prepareUserFolder()
        NSWorkspace.shared.open(ShaderLibrary.userFolder)
    }

    func reloadUserShaders() {
        userShaders = ShaderLibrary.loadUserShaders()
        if case .shader(let id) = current, id.hasPrefix(ShaderLibrary.userPrefix) {
            // Lädt den bearbeiteten Shader neu. Bei einem Fehler läuft die alte Version weiter.
            select(current)
        }
    }

    // MARK: - Fenster & Inhalte

    private func rebuildWindows() {
        for window in windows {
            (window.contentView as? WallpaperRendering)?.tearDownWallpaper()
            window.orderOut(nil)
            window.close()
        }
        windows = NSScreen.screens.map { DesktopWindow.make(for: $0) }
        reloadCurrent()
    }

    /// Lädt den aktuellen Hintergrund neu, z. B. nach einem Bildschirmwechsel.
    /// Klappt das nicht (Video gelöscht …), geht es mit dem Standard-Shader weiter.
    private func reloadCurrent() {
        do {
            apply(try prepareContent(for: current))
        } catch {
            showAlert(title: "Hintergrund konnte nicht geladen werden", message: error.localizedDescription)
            if current != .standard, let fallback = try? prepareContent(for: .standard) {
                current = .standard
                save()
                apply(fallback)
            } else {
                apply(.empty)
            }
        }
    }

    private func prepareContent(for wallpaper: Wallpaper) throws -> Content {
        switch wallpaper {
        case .shader(let id):
            guard let shader = allShaders.first(where: { $0.id == id }) else {
                throw TapeteError.shaderNotFound(id)
            }
            return .shader(try ShaderProgram(shader: shader))

        case .video(let path):
            guard FileManager.default.fileExists(atPath: path) else {
                throw TapeteError.fileNotFound(path)
            }
            return .video(URL(fileURLWithPath: path))

        case .image(let path):
            guard FileManager.default.fileExists(atPath: path) else {
                throw TapeteError.fileNotFound(path)
            }
            return .images([URL(fileURLWithPath: path)])

        case .slideshow(let folderPath):
            let images = ImageLoader.imageFiles(in: URL(fileURLWithPath: folderPath, isDirectory: true))
            guard !images.isEmpty else {
                throw TapeteError.noImagesInFolder(folderPath)
            }
            return .images(images)
        }
    }

    private func apply(_ content: Content) {
        for window in windows {
            (window.contentView as? WallpaperRendering)?.tearDownWallpaper()
            window.contentView = makeView(for: content, in: window)
            window.orderFrontRegardless()
        }
        applyPauseState()
    }

    private func makeView(for content: Content, in window: NSWindow) -> NSView {
        let frame = NSRect(origin: .zero, size: window.frame.size)
        switch content {
        case .shader(let program):
            return ShaderWallpaperView(frame: frame, program: program, fps: shaderFPS)
        case .video(let url):
            return VideoWallpaperView(frame: frame, url: url)
        case .images(let urls):
            return ImageWallpaperView(
                frame: frame,
                imageURLs: urls,
                interval: urls.count > 1 ? slideshowInterval : 0,
                backingScale: window.backingScaleFactor
            )
        case .empty:
            let view = NSView(frame: frame)
            view.wantsLayer = true
            view.layer?.backgroundColor = NSColor.black.cgColor
            return view
        }
    }

    // MARK: - Pausieren (von Hand, Ruhezustand, Sperrbildschirm)

    private func applyPauseState() {
        let paused = isPaused || screensAsleep || sessionInactive
        for window in windows {
            (window.contentView as? WallpaperRendering)?.setWallpaperPaused(paused)
        }
    }

    private func registerObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(screensDidSleep(_:)), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screensDidSleep(_:)), name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screensDidWake(_:)), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(screensDidWake(_:)), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionDidResignActive(_:)), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionDidBecomeActive(_:)), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
    }

    @objc private func screenParametersChanged(_ notification: Notification) {
        // Beim Anstecken eines Monitors kommen oft mehrere Events hintereinander: kurz abwarten.
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(rebuildAfterScreenChange), object: nil)
        perform(#selector(rebuildAfterScreenChange), with: nil, afterDelay: 0.5)
    }

    @objc private func rebuildAfterScreenChange() {
        rebuildWindows()
    }

    @objc private func screensDidSleep(_ notification: Notification) {
        screensAsleep = true
        applyPauseState()
    }

    @objc private func screensDidWake(_ notification: Notification) {
        screensAsleep = false
        applyPauseState()
    }

    @objc private func sessionDidResignActive(_ notification: Notification) {
        sessionInactive = true
        applyPauseState()
    }

    @objc private func sessionDidBecomeActive(_ notification: Notification) {
        sessionInactive = false
        applyPauseState()
    }

    // MARK: - Autostart

    private func updateLoginItem(enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            showAlert(
                title: "Autostart konnte nicht geändert werden",
                message: error.localizedDescription
                    + "\n\nTipp: Autostart klappt nur, wenn Tapete als fertige App läuft (scripts/build-app.sh) und nicht direkt aus Xcode."
            )
        }
        syncLaunchAtLogin()
    }

    private func syncLaunchAtLogin() {
        isSyncingLaunchAtLogin = true
        launchAtLogin = SMAppService.mainApp.status == .enabled
        isSyncingLaunchAtLogin = false
    }

    // MARK: - Helfer

    private func openPanel(message: String, contentTypes: [UTType]?) -> URL? {
        let panel = NSOpenPanel()
        panel.message = message
        panel.allowsMultipleSelection = false
        if let contentTypes {
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowedContentTypes = contentTypes
        } else {
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
        }
        activateApp()
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func showAlert(title: String, message: String) {
        activateApp()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    /// Menüleisten-Apps sind im Hintergrund: ohne Aktivieren landen Dialoge hinter anderen Fenstern.
    private func activateApp() {
        NSApp.activate(ignoringOtherApps: true)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: Keys.wallpaper)
        }
    }

    private static func loadSavedWallpaper() -> Wallpaper? {
        guard let data = UserDefaults.standard.data(forKey: Keys.wallpaper) else { return nil }
        return try? JSONDecoder().decode(Wallpaper.self, from: data)
    }
}
