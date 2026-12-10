import SwiftUI
import AVKit
import UniformTypeIdentifiers

final class ContentViewModel: ObservableObject {
    @Published var showHeroRename: Bool = false
    @Published var heroEditingName: String = ""
    @Published var isDraggingOver: Bool = false
}

/// The main interface of MotionDrop with Desktop and Lock Screen tabs, video HUD, shuffle, and drag-and-drop.
struct ContentView: View {
    @EnvironmentObject var manager: WallpaperManager
    @StateObject private var vm = ContentViewModel()

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // ── Top Bar ──
                topBar
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .padding(.top, 4)
                    .padding(.bottom, 6)

                // ── Main Content Area ──
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 30) {
                        if manager.selectedTab == .desktop {
                            desktopHeroSection
                            desktopWallpaperListSection
                        } else {
                            lockScreenHeroSection
                            lockScreenListSection
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 20)
                }
            }
            .frame(width: 800, height: 592)
            .background(manager.isDarkMode ? Color(red: 0.12, green: 0.12, blue: 0.14) : Color(red: 0.985, green: 0.985, blue: 0.99))
            .preferredColorScheme(manager.colorScheme)
            .ignoresSafeArea(.all, edges: .top)

            // ── Drag & Drop Overlay ──
            if vm.isDraggingOver {
                dragDropOverlay
            }
        }
        .frame(width: 800, height: 592)
        .onDrop(of: [UTType.fileURL], isTargeted: $vm.isDraggingOver) { providers in
            handleDrop(providers: providers)
        }
        .sheet(isPresented: $manager.showURLSheet) {
            URLImportSheet()
                .environmentObject(manager)
                .preferredColorScheme(manager.colorScheme)
        }
        .sheet(isPresented: $manager.showSettings) {
            SettingsView()
                .environmentObject(manager)
                .preferredColorScheme(manager.colorScheme)
        }
    }

    // MARK: – Top Bar
    @ViewBuilder
    private var topBar: some View {
        HStack(alignment: .center, spacing: 0) {
            // Space to clear native window traffic lights
            Spacer()
                .frame(width: 76)

            Spacer()

            // Center: Dedicated Tabs (Desktop & Lock Screen)
            tabBar

            Spacer()

            // Header Action Buttons (Clean borderless icons, 10% larger, Apple gear icon)
            HStack(spacing: 12) {
                // Shuffle Active Indicator
                if manager.isShuffleEnabled {
                    Button(action: { manager.showSettings = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "shuffle")
                                .font(.system(size: 11, weight: .bold))
                            Text("\(manager.shuffleIntervalMinutes)m")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(Color.blue)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule()
                                .fill(Color.blue.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Wallpaper Shuffle is ON (interval: \(manager.shuffleIntervalMinutes)m)")
                }

                // Plus button with dropdown (10% larger, outline only)
                Button(action: { manager.showAddMenu.toggle() }) {
                    Image(systemName: "plus")
                        .font(.system(size: 16.5, weight: .regular))
                        .foregroundStyle(manager.isDarkMode ? Color(white: 0.85) : Color(red: 0.35, green: 0.36, blue: 0.4))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $manager.showAddMenu, arrowEdge: .bottom) {
                    addMenuPopover
                }
                .help("Import video wallpaper")

                // Settings button (Apple gear icon, 10% larger, outline only)
                Button(action: { manager.showSettings = true }) {
                    Image(systemName: "gear")
                        .font(.system(size: 16.5, weight: .regular))
                        .foregroundStyle(manager.isDarkMode ? Color(white: 0.85) : Color(red: 0.45, green: 0.46, blue: 0.5))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Settings")
            }
        }
    }

    // MARK: – Segmented Tab Bar
    @ViewBuilder
    private var tabBar: some View {
        HStack(spacing: 3) {
            ForEach(AppTab.allCases) { tab in
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        manager.selectedTab = tab
                    }
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: tab.iconName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(
                        manager.selectedTab == tab
                            ? (manager.isDarkMode ? Color.white : Color(red: 0.1, green: 0.1, blue: 0.12))
                            : Color.secondary
                    )
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                manager.selectedTab == tab
                                    ? (manager.isDarkMode ? Color(white: 0.25) : Color.white)
                                    : Color.clear
                            )
                            .shadow(color: manager.selectedTab == tab ? Color.black.opacity(0.06) : Color.clear, radius: 2, y: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                .fill(manager.isDarkMode ? Color(white: 0.16) : Color(red: 0.93, green: 0.94, blue: 0.96))
        )
    }

    // MARK: – Add Menu Popover
    @ViewBuilder
    private var addMenuPopover: some View {
        VStack(alignment: .leading, spacing: 3) {
            Button(action: {
                manager.showAddMenu = false
                manager.importFromLocalFile()
            }) {
                HStack(spacing: 10) {
                    Image(systemName: "folder")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.25, green: 0.26, blue: 0.3))
                        .frame(width: 18)
                    Text("Import (local storage)")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.15, green: 0.16, blue: 0.18))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button(action: {
                manager.showAddMenu = false
                manager.showURLSheet = true
            }) {
                HStack(spacing: 10) {
                    Image(systemName: "link")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.25, green: 0.26, blue: 0.3))
                        .frame(width: 18)
                    Text("Add URL")
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.15, green: 0.16, blue: 0.18))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(6)
        .frame(width: 200)
    }

    // MARK: – Desktop Hero Section
    @ViewBuilder
    private var desktopHeroSection: some View {
        HStack(alignment: .top, spacing: 22) {
            // Live video preview card with Play and Sound controls
            ZStack(alignment: .bottomLeading) {
                if let active = manager.activeWallpaper {
                    VideoPreviewView(
                        url: manager.fileURL(for: active),
                        isPlaying: manager.isPlaying,
                        isMuted: !manager.isSoundOn
                    )
                    .background(Color.black)
                } else {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.22, green: 0.26, blue: 0.35),
                                    Color(red: 0.12, green: 0.14, blue: 0.20)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "play.rectangle.on.rectangle")
                                    .font(.system(size: 32))
                                    .foregroundStyle(Color.white.opacity(0.4))
                                Text("No Active Wallpaper")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.75))
                                Text("Drop an MP4 video or click + above")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color.white.opacity(0.45))
                            }
                        }
                }

                // Play / Pause and Sound Controls overlay
                if manager.activeWallpaper != nil {
                    HStack(spacing: 8) {
                        Button(action: { manager.togglePlayPause() }) {
                            HStack(spacing: 5) {
                                Image(systemName: manager.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text(manager.isPlaying ? "Pause" : "Play")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.68))
                            )
                        }
                        .buttonStyle(.plain)
                        .help(manager.isPlaying ? "Pause desktop wallpaper" : "Play desktop wallpaper")

                        Button(action: { manager.toggleSound() }) {
                            HStack(spacing: 5) {
                                Image(systemName: manager.isSoundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text(manager.isSoundOn ? "Sound on" : "Muted")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.68))
                            )
                        }
                        .buttonStyle(.plain)
                        .help(manager.isSoundOn ? "Mute wallpaper audio" : "Unmute wallpaper audio")
                    }
                    .padding(10)
                }
            }
            .frame(width: 326, height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(manager.isDarkMode ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)

            // Info Column
            VStack(alignment: .leading, spacing: 9) {
                if let active = manager.activeWallpaper {
                    let currentStatus = manager.displayStatus(for: active)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(currentStatus.isActive ? Color(red: 0.05, green: 0.65, blue: 0.35) : Color.secondary)
                            .frame(width: 7, height: 7)
                        Text(currentStatus.isActive ? "Currently active" : "Previewing")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(currentStatus.isActive ? Color(red: 0.05, green: 0.65, blue: 0.35) : Color.secondary)
                    }

                    // Title with Pencil Edit Icon
                    HStack(spacing: 8) {
                        Text(active.name)
                            .font(.system(size: 23, weight: .bold))
                            .foregroundStyle(manager.isDarkMode ? Color(white: 0.95) : Color(red: 0.1, green: 0.1, blue: 0.12))
                            .lineLimit(2)

                        Button(action: {
                            vm.heroEditingName = active.name
                            vm.showHeroRename = true
                        }) {
                            Image(systemName: "pencil")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(manager.isDarkMode ? Color(white: 0.75) : Color(red: 0.45, green: 0.47, blue: 0.52))
                                .frame(width: 22, height: 22)
                                .background(
                                    Circle()
                                        .fill(manager.isDarkMode ? Color.white.opacity(0.08) : Color.primary.opacity(0.04))
                                )
                        }
                        .buttonStyle(.plain)
                        .popover(isPresented: $vm.showHeroRename, arrowEdge: .bottom) {
                            renameHeroPopover(for: active)
                        }
                        .help("Edit wallpaper name")
                    }

                    Text(active.metadataString)
                        .font(.system(size: 12.5))
                        .foregroundStyle(manager.isDarkMode ? Color(white: 0.6) : Color(red: 0.45, green: 0.47, blue: 0.52))
                        .padding(.top, 1)

                    // Display Target Switcher
                    Menu {
                        ForEach(DisplayTarget.allCases) { target in
                            Button(action: { manager.setDisplayTarget(for: active, target: target) }) {
                                HStack {
                                    Text(target.title)
                                    if currentStatus.currentTarget == target {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: (currentStatus.currentTarget ?? .all).iconName)
                                .font(.system(size: 12))
                            Text(currentStatus.currentTarget?.title ?? "Set Display")
                                .font(.system(size: 12.5, weight: .medium))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9))
                                .foregroundStyle(Color.secondary)
                        }
                        .foregroundStyle(manager.isDarkMode ? Color(red: 0.45, green: 0.75, blue: 1.0) : Color(red: 0.1, green: 0.45, blue: 0.95))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(manager.isDarkMode ? Color.blue.opacity(0.18) : Color.blue.opacity(0.08))
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .padding(.top, 2)

                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome to MotionDrop")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(manager.isDarkMode ? Color(white: 0.95) : Color(red: 0.1, green: 0.1, blue: 0.12))

                        Text("Set any video as your lively desktop wallpaper on macOS.")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.secondary)

                        HStack(spacing: 10) {
                            Button(action: { manager.importFromLocalFile() }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "plus.circle.fill")
                                    Text("Import Video")
                                }
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(Color(red: 0.05, green: 0.45, blue: 0.95))
                                )
                            }
                            .buttonStyle(.plain)

                            Button(action: { manager.showURLSheet = true }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "link")
                                    Text("Add URL")
                                }
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(manager.isDarkMode ? Color(white: 0.9) : Color(red: 0.2, green: 0.22, blue: 0.25))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(manager.isDarkMode ? Color(white: 0.22) : Color(red: 0.92, green: 0.93, blue: 0.95))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 12)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
    }

    // MARK: – Desktop Wallpaper List Section
    @ViewBuilder
    private var desktopWallpaperListSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Your wallpapers")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(manager.isDarkMode ? Color(white: 0.95) : Color(red: 0.1, green: 0.1, blue: 0.12))

                Spacer()

                Text("\(manager.wallpapers.count) wallpaper\(manager.wallpapers.count == 1 ? "" : "s")")
                    .font(.system(size: 12.5))
                    .foregroundStyle(manager.isDarkMode ? Color(white: 0.6) : Color(red: 0.45, green: 0.47, blue: 0.52))
            }
            .padding(.horizontal, 2)

            // Bordered Card Container
            VStack(spacing: 0) {
                if manager.wallpapers.isEmpty {
                    emptyListPlaceholder
                } else {
                    ForEach(Array(manager.wallpapers.enumerated()), id: \.element.id) { index, wallpaper in
                        let status = manager.displayStatus(for: wallpaper)
                        let isSelected = (wallpaper.id == manager.activeWallpaper?.id)
                        WallpaperRow(
                            wallpaper: wallpaper,
                            status: status,
                            isSelected: isSelected,
                            fileURL: manager.fileURL(for: wallpaper),
                            thumbURL: manager.thumbURL(for: wallpaper),
                            isLockScreenMode: false,
                            onSelect: {
                                manager.activeWallpaperID = wallpaper.id
                            },
                            onActivateWithTarget: { target in
                                manager.setDisplayTarget(for: wallpaper, target: target)
                            },
                            onRename: { newName in
                                manager.renameWallpaper(id: wallpaper.id, newName: newName)
                            },
                            onDelete: { manager.deleteWallpaper(wallpaper) }
                        )

                        if index < manager.wallpapers.count - 1 {
                            Divider()
                                .background(manager.isDarkMode ? Color(white: 0.22) : Color(red: 0.93, green: 0.94, blue: 0.96))
                                .padding(.leading, 74)
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(manager.isDarkMode ? Color(red: 0.16, green: 0.16, blue: 0.18) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(manager.isDarkMode ? Color(white: 0.24) : Color(red: 0.9, green: 0.91, blue: 0.93), lineWidth: 1)
            )
        }
    }

    // MARK: – Lock Screen Hero Section
    @ViewBuilder
    private var lockScreenHeroSection: some View {
        HStack(alignment: .top, spacing: 22) {
            // Lock screen preview card with simulated macOS clock
            ZStack {
                if let lockItem = manager.lockScreenWallpaper ?? manager.activeWallpaper {
                    VideoPreviewView(
                        url: manager.fileURL(for: lockItem),
                        isPlaying: true,
                        isMuted: true
                    )
                    .background(Color.black)
                } else {
                    Rectangle()
                        .fill(Color(white: 0.18))
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "lock.slash")
                                    .font(.system(size: 32))
                                    .foregroundStyle(Color.white.opacity(0.4))
                                Text("No Lock Screen Wallpaper")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Color.white.opacity(0.75))
                            }
                        }
                }

                // Simulated macOS Lock Screen HUD
                VStack(spacing: 3) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.top, 14)

                    Text(lockScreenTimeFormatted)
                        .font(.system(size: 36, weight: .thin, design: .rounded))
                        .foregroundStyle(.white)

                    Text(lockScreenDateFormatted)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(.white.opacity(0.9))

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "lock.laptopcomputer")
                            .font(.system(size: 9.5))
                        Text("macOS Lock Screen Preview")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.55))
                    )
                    .padding(.bottom, 9)
                }
            }
            .frame(width: 326, height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(manager.isDarkMode ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)

            // Info Column
            VStack(alignment: .leading, spacing: 9) {
                if let lockItem = manager.lockScreenWallpaper ?? manager.activeWallpaper {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 7, height: 7)
                        Text(manager.lockScreenWallpaperID == lockItem.id ? "Assigned Lock Screen" : "Active Lock Screen")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Color.orange)
                    }

                    HStack(spacing: 8) {
                        Text(lockItem.name)
                            .font(.system(size: 23, weight: .bold))
                            .foregroundStyle(manager.isDarkMode ? Color(white: 0.95) : Color(red: 0.1, green: 0.1, blue: 0.12))
                            .lineLimit(2)

                        Button(action: {
                            vm.heroEditingName = lockItem.name
                            vm.showHeroRename = true
                        }) {
                            Image(systemName: "pencil")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(manager.isDarkMode ? Color(white: 0.75) : Color(red: 0.45, green: 0.47, blue: 0.52))
                                .frame(width: 22, height: 22)
                                .background(
                                    Circle()
                                        .fill(manager.isDarkMode ? Color.white.opacity(0.08) : Color.primary.opacity(0.04))
                                )
                        }
                        .buttonStyle(.plain)
                        .popover(isPresented: $vm.showHeroRename, arrowEdge: .bottom) {
                            renameHeroPopover(for: lockItem)
                        }
                        .help("Edit wallpaper name")
                    }

                    Text(lockItem.metadataString)
                        .font(.system(size: 12.5))
                        .foregroundStyle(manager.isDarkMode ? Color(white: 0.6) : Color(red: 0.45, green: 0.47, blue: 0.52))
                        .padding(.top, 1)

                    Text("This wallpaper is assigned to your Mac lock screen and shows when your screen sleeps or locks.")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.secondary)
                        .lineLimit(2)
                        .padding(.top, 2)

                    Button(action: {
                        manager.assignLockScreenWallpaper(lockItem)
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 11))
                            Text("Re-assign to macOS Lock Screen")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(red: 0.95, green: 0.52, blue: 0.12))
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)

                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No Lock Screen Wallpaper")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(manager.isDarkMode ? Color(white: 0.95) : Color(red: 0.1, green: 0.1, blue: 0.12))
                        Text("Select any wallpaper below to assign it specifically to your Mac Lock Screen.")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.secondary)
                    }
                    .padding(.top, 12)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
    }

    // MARK: – Lock Screen List Section
    @ViewBuilder
    private var lockScreenListSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Select Lock Screen Wallpaper")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(manager.isDarkMode ? Color(white: 0.95) : Color(red: 0.1, green: 0.1, blue: 0.12))

                Spacer()

                Text("\(manager.wallpapers.count) wallpaper\(manager.wallpapers.count == 1 ? "" : "s")")
                    .font(.system(size: 12.5))
                    .foregroundStyle(manager.isDarkMode ? Color(white: 0.6) : Color(red: 0.45, green: 0.47, blue: 0.52))
            }
            .padding(.horizontal, 2)

            // Bordered Card Container
            VStack(spacing: 0) {
                if manager.wallpapers.isEmpty {
                    emptyListPlaceholder
                } else {
                    ForEach(Array(manager.wallpapers.enumerated()), id: \.element.id) { index, wallpaper in
                        let status = manager.displayStatus(for: wallpaper)
                        let isSelected = (wallpaper.id == manager.lockScreenWallpaperID)
                        WallpaperRow(
                            wallpaper: wallpaper,
                            status: status,
                            isSelected: isSelected,
                            fileURL: manager.fileURL(for: wallpaper),
                            thumbURL: manager.thumbURL(for: wallpaper),
                            isLockScreenMode: true,
                            onSelect: {
                                manager.assignLockScreenWallpaper(wallpaper)
                            },
                            onActivateWithTarget: { target in
                                manager.setDisplayTarget(for: wallpaper, target: target)
                            },
                            onAssignLockScreen: {
                                manager.assignLockScreenWallpaper(wallpaper)
                            },
                            onRename: { newName in
                                manager.renameWallpaper(id: wallpaper.id, newName: newName)
                            },
                            onDelete: { manager.deleteWallpaper(wallpaper) }
                        )

                        if index < manager.wallpapers.count - 1 {
                            Divider()
                                .background(manager.isDarkMode ? Color(white: 0.22) : Color(red: 0.93, green: 0.94, blue: 0.96))
                                .padding(.leading, 74)
                        }
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(manager.isDarkMode ? Color(red: 0.16, green: 0.16, blue: 0.18) : Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(manager.isDarkMode ? Color(white: 0.24) : Color(red: 0.9, green: 0.91, blue: 0.93), lineWidth: 1)
            )
        }
    }

    // MARK: – Popover Helper
    @ViewBuilder
    private func renameHeroPopover(for item: WallpaperItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Edit Wallpaper Name")
                .font(.system(size: 12.5, weight: .semibold))
            TextField("Wallpaper Name", text: $vm.heroEditingName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
                .onSubmit {
                    manager.renameWallpaper(id: item.id, newName: vm.heroEditingName)
                    vm.showHeroRename = false
                }
            HStack {
                Button("Cancel") { vm.showHeroRename = false }
                Spacer()
                Button("Save") {
                    manager.renameWallpaper(id: item.id, newName: vm.heroEditingName)
                    vm.showHeroRename = false
                }
                .keyboardShortcut(.defaultAction)
                .disabled(vm.heroEditingName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
        .frame(width: 244)
    }

    // MARK: – Empty State Placeholder
    @ViewBuilder
    private var emptyListPlaceholder: some View {
        VStack(spacing: 10) {
            Spacer().frame(height: 24)
            Image(systemName: "film.stack")
                .font(.system(size: 34))
                .foregroundStyle(Color.secondary.opacity(0.45))
            Text("No wallpapers in library")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(manager.isDarkMode ? Color(white: 0.9) : Color(red: 0.2, green: 0.22, blue: 0.25))
            Text("Drop an MP4 video file here or click + above to import.")
                .font(.system(size: 12))
                .foregroundStyle(Color.secondary)

            Button(action: { manager.importFromLocalFile() }) {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("Import Video File")
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(manager.isDarkMode ? Color(red: 0.45, green: 0.75, blue: 1.0) : Color(red: 0.1, green: 0.45, blue: 0.95))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(manager.isDarkMode ? Color(red: 0.14, green: 0.22, blue: 0.36) : Color(red: 0.92, green: 0.95, blue: 1.0))
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            Spacer().frame(height: 24)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: – Drag & Drop Overlay
    @ViewBuilder
    private var dragDropOverlay: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "arrow.down.doc.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(Color(red: 0.1, green: 0.5, blue: 0.95))

                Text("Drop video to import wallpaper")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)

                Text("Supports MP4, MOV, M4V, and WEBM")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.12, green: 0.14, blue: 0.18).opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.blue.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    )
            )
            .shadow(color: Color.black.opacity(0.2), radius: 16)
        }
        .animation(.easeInOut(duration: 0.2), value: vm.isDraggingOver)
    }

    // MARK: – Helpers
    private var lockScreenTimeFormatted: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm"
        return formatter.string(from: Date())
    }

    private var lockScreenDateFormatted: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter.string(from: Date())
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url {
                    Task { @MainActor in
                        manager.importDroppedFile(from: url)
                    }
                }
            }
        }
        return true
    }
}
