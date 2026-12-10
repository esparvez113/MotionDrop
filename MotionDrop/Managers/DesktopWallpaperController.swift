import AppKit
import AVFoundation

enum DisplayTarget: String, Codable, CaseIterable, Identifiable {
    case builtIn = "builtIn"
    case external = "external"
    case all = "all"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .builtIn: return "Built-in display only"
        case .external: return "External monitor only"
        case .all: return "All monitors"
        }
    }

    var shortTitle: String {
        switch self {
        case .builtIn: return "Built-in display"
        case .external: return "External monitor"
        case .all: return "All monitors"
        }
    }

    var iconName: String {
        switch self {
        case .builtIn: return "laptopcomputer"
        case .external: return "display"
        case .all: return "display.2"
        }
    }
}

/// Custom NSView hosting AVPlayerLayer that auto-resizes cleanly on layout changes.
final class DesktopPlayerView: NSView {
    let playerLayer = AVPlayerLayer()

    init(frame: NSRect, player: AVQueuePlayer) {
        super.init(frame: frame)
        wantsLayer = true
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.frame = bounds
        layer?.addSublayer(playerLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }
}

/// Independent playback session for a single physical screen.
final class DisplayPlaybackSession {
    let displayID: CGDirectDisplayID
    let screen: NSScreen
    private(set) var window: NSWindow?
    private(set) var player: AVQueuePlayer?
    private(set) var looper: AVPlayerLooper?
    private(set) var currentURL: URL?

    init(screen: NSScreen, displayID: CGDirectDisplayID) {
        self.screen = screen
        self.displayID = displayID
    }

    func play(url: URL, looping: Bool, muted: Bool, isPlaying: Bool) {
        // If already playing the same URL on this display, update settings only
        if currentURL == url, let player = player {
            player.isMuted = muted
            setLooping(looping)
            setPlaying(isPlaying)
            return
        }

        stop()

        guard FileManager.default.fileExists(atPath: url.path) else { return }
        self.currentURL = url

        let item = AVPlayerItem(url: url)
        let qPlayer = AVQueuePlayer(playerItem: item)
        qPlayer.isMuted = muted
        qPlayer.preventsDisplaySleepDuringVideoPlayback = true
        self.player = qPlayer

        if looping {
            let templateItem = AVPlayerItem(url: url)
            self.looper = AVPlayerLooper(player: qPlayer, templateItem: templateItem)
        }

        let win = makeDesktopWindow(for: screen, player: qPlayer)
        self.window = win

        if isPlaying {
            qPlayer.play()
        }
    }

    func stop() {
        player?.pause()
        player = nil
        looper?.disableLooping()
        looper = nil
        currentURL = nil
        window?.orderOut(nil)
        window = nil
    }

    func setPlaying(_ isPlaying: Bool) {
        if isPlaying {
            player?.play()
        } else {
            player?.pause()
        }
    }

    func setMuted(_ isMuted: Bool) {
        player?.isMuted = isMuted
    }

    func setLooping(_ enabled: Bool) {
        guard let player = player, let url = currentURL else { return }
        if enabled && looper == nil {
            let templateItem = AVPlayerItem(url: url)
            looper = AVPlayerLooper(player: player, templateItem: templateItem)
        } else if !enabled {
            looper?.disableLooping()
            looper = nil
        }
    }

    private func makeDesktopWindow(for screen: NSScreen, player: AVQueuePlayer) -> NSWindow {
        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.level = NSWindow.Level(
            rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1
        )
        window.isOpaque = true
        window.backgroundColor = .black
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.setFrame(screen.frame, display: true)
        window.title = "MotionDrop Desktop (\(screen.localizedName))"

        let hostView = DesktopPlayerView(frame: CGRect(origin: .zero, size: screen.frame.size), player: player)
        window.contentView = hostView
        window.orderFront(nil)

        return window
    }
}

/// Manages multiple independent playback sessions across built-in and external displays.
final class DesktopWallpaperController {

    private var sessions: [CGDirectDisplayID: DisplayPlaybackSession] = [:]
    private var builtInURL: URL?
    private var externalURL: URL?
    private var isPlayingState: Bool = true
    private var isLoopingState: Bool = true
    private var isMutedState: Bool = true
    private var screenObserver: Any?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.rebuildSessions()
        }
    }

    deinit {
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        stop()
    }

    // MARK: – Per-Display Targets

    /// Assign and play video on Built-in display(s) only.
    func setBuiltInVideo(url: URL?, looping: Bool, muted: Bool) {
        self.builtInURL = url
        self.isLoopingState = looping
        self.isMutedState = muted

        let builtInScreens = NSScreen.screens.filter { isBuiltIn(screen: $0) }
        for screen in builtInScreens {
            let id = screenID(screen)
            if let url = url {
                let session = sessions[id] ?? DisplayPlaybackSession(screen: screen, displayID: id)
                sessions[id] = session
                session.play(url: url, looping: looping, muted: muted, isPlaying: isPlayingState)
            } else {
                sessions[id]?.stop()
                sessions.removeValue(forKey: id)
            }
        }
    }

    /// Assign and play video on External display(s) only.
    func setExternalVideo(url: URL?, looping: Bool, muted: Bool) {
        self.externalURL = url
        self.isLoopingState = looping
        self.isMutedState = muted

        let externalScreens = NSScreen.screens.filter { !isBuiltIn(screen: $0) }
        for screen in externalScreens {
            let id = screenID(screen)
            if let url = url {
                let session = sessions[id] ?? DisplayPlaybackSession(screen: screen, displayID: id)
                sessions[id] = session
                session.play(url: url, looping: looping, muted: muted, isPlaying: isPlayingState)
            } else {
                sessions[id]?.stop()
                sessions.removeValue(forKey: id)
            }
        }
    }

    /// Assign and play video on All displays.
    func setAllDisplaysVideo(url: URL, looping: Bool, muted: Bool) {
        setBuiltInVideo(url: url, looping: looping, muted: muted)
        setExternalVideo(url: url, looping: looping, muted: muted)
    }

    // MARK: – Global Controls

    func setPlaying(_ isPlaying: Bool) {
        self.isPlayingState = isPlaying
        for session in sessions.values {
            session.setPlaying(isPlaying)
        }
    }

    func setMuted(_ muted: Bool) {
        self.isMutedState = muted
        for session in sessions.values {
            session.setMuted(muted)
        }
    }

    func setLooping(_ enabled: Bool) {
        self.isLoopingState = enabled
        for session in sessions.values {
            session.setLooping(enabled)
        }
    }

    func stop() {
        for session in sessions.values {
            session.stop()
        }
        sessions.removeAll()
        builtInURL = nil
        externalURL = nil
    }

    // MARK: – Display Layout & Hardware Rebuilding

    func rebuildSessions() {
        let currentScreens = NSScreen.screens
        let currentIDs = Set(currentScreens.map { screenID($0) })

        // Remove dead sessions
        for (id, session) in sessions where !currentIDs.contains(id) {
            session.stop()
            sessions.removeValue(forKey: id)
        }

        // Re-apply to all connected screens
        for screen in currentScreens {
            let id = screenID(screen)
            let isInternal = isBuiltIn(screen: screen)
            let targetURL = isInternal ? builtInURL : externalURL

            if let url = targetURL {
                let session = sessions[id] ?? DisplayPlaybackSession(screen: screen, displayID: id)
                sessions[id] = session
                session.play(url: url, looping: isLoopingState, muted: isMutedState, isPlaying: isPlayingState)
            }
        }
    }

    func screenID(_ screen: NSScreen) -> CGDirectDisplayID {
        if let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return num.uint32Value
        }
        if let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
            return id
        }
        return 0
    }

    func isBuiltIn(screen: NSScreen) -> Bool {
        let all = NSScreen.screens
        let hasAnyBuiltIn = all.contains { s in
            let id = screenID(s)
            return CGDisplayIsBuiltin(id) != 0
        }

        let id = screenID(screen)
        if hasAnyBuiltIn {
            return CGDisplayIsBuiltin(id) != 0
        } else {
            // Fallback for Mac mini / Studio: first screen is primary / built-in
            return screen == all.first
        }
    }
}
