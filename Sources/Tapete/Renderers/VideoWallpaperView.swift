import AppKit
import AVFoundation

/// Spielt ein Video stumm in Endlosschleife ab und füllt dabei den ganzen Bildschirm.
/// AVFoundation dekodiert H.264/HEVC über die Hardware, das schont den Akku.
final class VideoWallpaperView: NSView, WallpaperRendering {
    private let player = AVQueuePlayer()
    private let playerLayer = AVPlayerLayer()
    private var looper: AVPlayerLooper?

    init(frame frameRect: NSRect, url: URL) {
        super.init(frame: frameRect)

        layer = CALayer()
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        player.isMuted = true
        // Ganz wichtig: Sonst geht der Bildschirm nie mehr in den Ruhezustand.
        player.preventsDisplaySleepDuringVideoPlayback = false
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))

        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.frame = bounds
        playerLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        layer?.addSublayer(playerLayer)

        player.play()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) wird nicht unterstützt")
    }

    func setWallpaperPaused(_ paused: Bool) {
        if paused {
            player.pause()
        } else {
            player.play()
        }
    }

    func tearDownWallpaper() {
        player.pause()
        looper?.disableLooping()
        looper = nil
        player.removeAllItems()
        playerLayer.player = nil
    }
}
