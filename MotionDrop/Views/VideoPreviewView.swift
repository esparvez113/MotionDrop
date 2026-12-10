import SwiftUI
import AVKit

/// Wraps an AVPlayerView to display a looping preview of the active wallpaper with play/pause and sound support.
struct VideoPreviewView: NSViewRepresentable {
    let url: URL?
    var isPlaying: Bool = true
    var isMuted: Bool = true

    class Coordinator {
        var player: AVQueuePlayer?
        var looper: AVPlayerLooper?
        private var currentURL: URL?

        func setupPlayer(with url: URL, in playerView: AVPlayerView, isPlaying: Bool, isMuted: Bool) {
            if currentURL != url || player == nil {
                currentURL = url
                cleanup()

                guard FileManager.default.fileExists(atPath: url.path) else { return }

                let item = AVPlayerItem(url: url)
                let newPlayer = AVQueuePlayer(playerItem: item)
                newPlayer.isMuted = isMuted

                let templateItem = AVPlayerItem(url: url)
                looper = AVPlayerLooper(player: newPlayer, templateItem: templateItem)

                playerView.player = newPlayer
                player = newPlayer
            }

            player?.isMuted = isMuted
            if isPlaying {
                player?.play()
            } else {
                player?.pause()
            }
        }

        func updatePlayback(isPlaying: Bool, isMuted: Bool) {
            player?.isMuted = isMuted
            if isPlaying {
                player?.play()
            } else {
                player?.pause()
            }
        }

        func cleanup() {
            player?.pause()
            player = nil
            looper?.disableLooping()
            looper = nil
            currentURL = nil
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> AVPlayerView {
        let playerView = AVPlayerView()
        playerView.controlsStyle = .none
        playerView.videoGravity = .resizeAspectFill
        playerView.allowsPictureInPicturePlayback = false

        if let url {
            context.coordinator.setupPlayer(with: url, in: playerView, isPlaying: isPlaying, isMuted: isMuted)
        }

        return playerView
    }

    func updateNSView(_ playerView: AVPlayerView, context: Context) {
        if let url {
            context.coordinator.setupPlayer(with: url, in: playerView, isPlaying: isPlaying, isMuted: isMuted)
        } else {
            context.coordinator.cleanup()
            playerView.player = nil
        }
    }

    static func dismantleNSView(_ nsView: AVPlayerView, coordinator: Coordinator) {
        coordinator.cleanup()
    }
}
