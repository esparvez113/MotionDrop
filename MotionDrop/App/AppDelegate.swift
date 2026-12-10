import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {

    var window: NSWindow?
    var statusItem: NSStatusItem?
    var manager: WallpaperManager?
    private var statusMenu: NSMenu?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        let mgr = WallpaperManager()
        self.manager = mgr

        let contentView = ContentView()
            .environmentObject(mgr)

        let hostingView = NSHostingView(rootView: contentView)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 592),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        window.contentView = hostingView
        window.title = "MotionDrop"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 800, height: 592))
        window.minSize = NSSize(width: 800, height: 592)
        window.maxSize = NSSize(width: 800, height: 592)
        window.center()
        window.delegate = self

        self.window = window

        setupStatusItem()

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: – Status Item / Menu Bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
            if let image = NSImage(systemSymbolName: "play.rectangle.on.rectangle", accessibilityDescription: "MotionDrop")?.withSymbolConfiguration(config) {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "🌊"
            }
            button.toolTip = "MotionDrop Live Wallpaper"
        }

        let menu = NSMenu()
        menu.delegate = self
        statusItem?.menu = menu
        self.statusMenu = menu
        buildStatusMenu()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        buildStatusMenu()
    }

    private func buildStatusMenu() {
        guard let menu = statusMenu, let mgr = manager else { return }
        menu.removeAllItems()

        // 1. Open Window
        let openItem = NSMenuItem(title: "Open MotionDrop", action: #selector(openMainWindow), keyEquivalent: "o")
        openItem.target = self
        openItem.attributedTitle = NSAttributedString(
            string: "Open MotionDrop",
            attributes: [.font: NSFont.boldSystemFont(ofSize: 13)]
        )
        menu.addItem(openItem)

        menu.addItem(NSMenuItem.separator())

        // 2. Active per-display status
        if let builtIn = mgr.builtInWallpaper, let external = mgr.externalWallpaper, builtIn.id == external.id {
            let item = NSMenuItem(title: "🖥 All monitors: \(builtIn.name)", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        } else {
            if let builtIn = mgr.builtInWallpaper {
                let item = NSMenuItem(title: "💻 Built-in: \(builtIn.name)", action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            }
            if let external = mgr.externalWallpaper {
                let item = NSMenuItem(title: "🖥 External: \(external.name)", action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            }
            if mgr.builtInWallpaper == nil && mgr.externalWallpaper == nil {
                let item = NSMenuItem(title: "No active desktop wallpaper", action: nil, keyEquivalent: "")
                item.isEnabled = false
                menu.addItem(item)
            }
        }

        // 4. Looping Toggle
        let loopItem = NSMenuItem(title: "Looping", action: #selector(toggleLoopingFromMenu), keyEquivalent: "")
        loopItem.target = self
        loopItem.state = mgr.isLooping ? .on : .off
        menu.addItem(loopItem)

        // 5. Sound Toggle
        let soundItem = NSMenuItem(title: "Sound", action: #selector(toggleSoundFromMenu), keyEquivalent: "")
        soundItem.target = self
        soundItem.state = mgr.isSoundOn ? .on : .off
        menu.addItem(soundItem)

        // 6. Dark Mode Toggle
        let darkItem = NSMenuItem(title: "Dark Mode", action: #selector(toggleDarkModeFromMenu), keyEquivalent: "")
        darkItem.target = self
        darkItem.state = mgr.isDarkMode ? .on : .off
        menu.addItem(darkItem)

        // 7. Shuffle Toggle
        let shuffleTitle = mgr.isShuffleEnabled ? "Shuffle: ON (\(mgr.shuffleIntervalMinutes)m)" : "Shuffle Wallpapers"
        let shuffleItem = NSMenuItem(title: shuffleTitle, action: #selector(toggleShuffleFromMenu), keyEquivalent: "")
        shuffleItem.target = self
        shuffleItem.state = mgr.isShuffleEnabled ? .on : .off
        menu.addItem(shuffleItem)

        menu.addItem(NSMenuItem.separator())

        // 6. Import actions
        let importFileItem = NSMenuItem(title: "Import Video File…", action: #selector(importFileFromMenu), keyEquivalent: "i")
        importFileItem.target = self
        menu.addItem(importFileItem)

        let importURLItem = NSMenuItem(title: "Add from URL…", action: #selector(importURLFromMenu), keyEquivalent: "u")
        importURLItem.target = self
        menu.addItem(importURLItem)

        menu.addItem(NSMenuItem.separator())

        // 7. Preferences
        let prefItem = NSMenuItem(title: "Preferences…", action: #selector(openPreferencesFromMenu), keyEquivalent: ",")
        prefItem.target = self
        menu.addItem(prefItem)

        // 8. Quit
        let quitItem = NSMenuItem(title: "Quit MotionDrop", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    // MARK: – Actions

    @objc func openMainWindow() {
        // Restore regular activation policy so app is visible in Dock
        NSApp.setActivationPolicy(.regular)
        if let window = self.window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    @objc private func setDisplayTargetFromMenu(_ sender: NSMenuItem) {
        if let target = sender.representedObject as? DisplayTarget {
            manager?.setDisplayTarget(target)
        }
    }

    @objc private func toggleLoopingFromMenu() {
        manager?.toggleLooping()
    }

    @objc private func toggleSoundFromMenu() {
        manager?.toggleSound()
    }

    @objc private func toggleDarkModeFromMenu() {
        manager?.toggleDarkMode()
    }

    @objc private func toggleShuffleFromMenu() {
        if let mgr = manager {
            mgr.setShuffle(enabled: !mgr.isShuffleEnabled)
        }
    }

    @objc private func importFileFromMenu() {
        openMainWindow()
        manager?.importFromLocalFile()
    }

    @objc private func importURLFromMenu() {
        openMainWindow()
        manager?.showURLSheet = true
    }

    @objc private func openPreferencesFromMenu() {
        openMainWindow()
        manager?.showSettings = true
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: – Window Delegate (Close hides window & removes from Dock)

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        manager?.saveData()
        // Hide window from screen
        sender.orderOut(nil)
        // Switch to accessory policy so app icon disappears from Dock
        NSApp.setActivationPolicy(.accessory)
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openMainWindow()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        if let win = self.window, !win.isVisible {
            openMainWindow()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager?.saveData()
        manager?.stopDesktopPlayback()
    }
}
