import Foundation
import AVFoundation
import AppKit
import SwiftUI
import Combine
import UniformTypeIdentifiers

enum AppTab: String, CaseIterable, Identifiable {
    case desktop = "Desktop"
    case lockScreen = "Lock Screen"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .desktop: return "display"
        case .lockScreen: return "lock.fill"
        }
    }
}

// MARK: – Display Status Definition
enum WallpaperDisplayStatus: Equatable {
    case inactive
    case builtIn
    case external
    case all

    var isActive: Bool {
        self != .inactive
    }

    var badgeText: String {
        switch self {
        case .inactive: return ""
        case .builtIn: return "Active · Built-in display"
        case .external: return "Active · External monitor"
        case .all: return "Active · All monitors"
        }
    }

    var buttonTitle: String {
        switch self {
        case .inactive: return "Set Display"
        case .builtIn, .external, .all: return "Change Display"
        }
    }

    var currentTarget: DisplayTarget? {
        switch self {
        case .builtIn: return .builtIn
        case .external: return .external
        case .all: return .all
        case .inactive: return nil
        }
    }
}

/// Central state manager for MotionDrop with multi-monitor support, persistence, shuffle, and lock screen management.
@MainActor
final class WallpaperManager: ObservableObject {

    static weak var shared: WallpaperManager?

    // MARK: – Navigation
    @Published var selectedTab: AppTab = .desktop

    // MARK: – Published UI & Playback State
    @Published var wallpapers: [WallpaperItem] = [] {
        didSet { saveData() }
    }

    // Per-display active wallpaper IDs
    @Published var builtInWallpaperID: UUID? {
        didSet { saveData() }
    }
    @Published var externalWallpaperID: UUID? {
        didSet { saveData() }
    }
    @Published var activeWallpaperID: UUID? {
        didSet { saveData() }
    }
    @Published var lockScreenWallpaperID: UUID? {
        didSet { saveData() }
    }

    @Published var displayTarget: DisplayTarget = .all {
        didSet { saveData() }
    }
    @Published var isPlaying: Bool = true {
        didSet { saveData() }
    }
    @Published var isLooping: Bool = true {
        didSet { saveData() }
    }
    @Published var isSoundOn: Bool = false {
        didSet { saveData() }
    }
    @Published var isImporting: Bool = false
    @Published var importError: String?
    @Published var showURLSheet: Bool = false
    @Published var showSettings: Bool = false
    @Published var showAddMenu: Bool = false

    // MARK: – Shuffle Configuration
    @Published var isShuffleEnabled: Bool = false {
        didSet {
            updateShuffleTimer()
            saveData()
        }
    }
    @Published var shuffleIntervalMinutes: Int = 15 {
        didSet {
            customShuffleMinutesString = "\(shuffleIntervalMinutes)"
            updateShuffleTimer()
            saveData()
        }
    }
    @Published var customShuffleMinutesString: String = "15"
    private var shuffleTimer: Timer?

    // MARK: – Appearance
    @Published var isDarkMode: Bool = UserDefaults.standard.bool(forKey: "isDarkMode") {
        didSet {
            UserDefaults.standard.set(isDarkMode, forKey: "isDarkMode")
            saveData()
        }
    }

    var colorScheme: ColorScheme {
        isDarkMode ? .dark : .light
    }

    // MARK: – Paths & Controllers
    private let storageDirectory: URL
    private let thumbnailsDirectory: URL
    private let dataFileURL: URL
    private let desktopController = DesktopWallpaperController()

    // MARK: – Init
    init() {
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        let appDir = appSupport.appendingPathComponent("MotionDrop", isDirectory: true)
        storageDirectory = appDir.appendingPathComponent("Wallpapers", isDirectory: true)
        thumbnailsDirectory = appDir.appendingPathComponent("Thumbnails", isDirectory: true)
        dataFileURL = appDir.appendingPathComponent("wallpapers.json")

        try? FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: thumbnailsDirectory, withIntermediateDirectories: true)

        Self.shared = self

        loadData()

        // Resume playback on respective screens
        resumeScreenPlayback()
    }

    private func resumeScreenPlayback() {
        if let builtIn = builtInWallpaper {
            let url = fileURL(for: builtIn)
            desktopController.setBuiltInVideo(url: url, looping: isLooping, muted: !isSoundOn)
        }
        if let external = externalWallpaper {
            let url = fileURL(for: external)
            desktopController.setExternalVideo(url: url, looping: isLooping, muted: !isSoundOn)
        }
        if !isPlaying {
            desktopController.setPlaying(false)
        }
    }

    // MARK: – Computed Properties
    var builtInWallpaper: WallpaperItem? {
        wallpapers.first { $0.id == builtInWallpaperID }
    }

    var externalWallpaper: WallpaperItem? {
        wallpapers.first { $0.id == externalWallpaperID }
    }

    var activeWallpaper: WallpaperItem? {
        wallpapers.first { $0.id == activeWallpaperID } ?? builtInWallpaper ?? externalWallpaper ?? wallpapers.first
    }

    var lockScreenWallpaper: WallpaperItem? {
        wallpapers.first { $0.id == lockScreenWallpaperID }
    }

    var totalStorageSize: Int64 {
        wallpapers.reduce(0) { $0 + $1.fileSize }
    }

    var formattedTotalSize: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: totalStorageSize)
    }

    var currentDisplaySummary: String {
        let hasBuiltIn = (builtInWallpaperID != nil)
        let hasExternal = (externalWallpaperID != nil)

        if hasBuiltIn && hasExternal {
            if builtInWallpaperID == externalWallpaperID {
                return "All monitors"
            } else {
                return "Independent displays"
            }
        } else if hasBuiltIn {
            return "Built-in display"
        } else if hasExternal {
            return "External monitor"
        } else {
            return "All monitors"
        }
    }

    /// Evaluates the true real-time display status of a wallpaper across connected monitors.
    func displayStatus(for wallpaper: WallpaperItem) -> WallpaperDisplayStatus {
        let isBuiltIn = (builtInWallpaperID == wallpaper.id)
        let isExternal = (externalWallpaperID == wallpaper.id)

        if isBuiltIn && isExternal {
            return .all
        } else if isBuiltIn {
            return .builtIn
        } else if isExternal {
            return .external
        } else {
            return .inactive
        }
    }

    func fileURL(for item: WallpaperItem) -> URL {
        storageDirectory.appendingPathComponent(item.fileName)
    }

    func thumbURL(for item: WallpaperItem) -> URL? {
        guard let name = item.thumbnailFileName else { return nil }
        return thumbnailsDirectory.appendingPathComponent(name)
    }

    // MARK: – Actions: Activation & Multi-Display Routing
    func activateWallpaper(_ item: WallpaperItem, target: DisplayTarget? = nil) {
        let chosenTarget = target ?? item.displayTarget
        setDisplayTarget(for: item, target: chosenTarget)
    }

    func setDisplayTarget(for item: WallpaperItem, target: DisplayTarget) {
        if let idx = wallpapers.firstIndex(where: { $0.id == item.id }) {
            wallpapers[idx].displayTarget = target
        }

        activeWallpaperID = item.id
        self.displayTarget = target
        isPlaying = true
        let url = fileURL(for: item)

        switch target {
        case .builtIn:
            // If this wallpaper was previously active on external monitor only, clear external
            if externalWallpaperID == item.id {
                externalWallpaperID = nil
                desktopController.setExternalVideo(url: nil, looping: isLooping, muted: !isSoundOn)
            }
            builtInWallpaperID = item.id
            desktopController.setBuiltInVideo(url: url, looping: isLooping, muted: !isSoundOn)

        case .external:
            // If this wallpaper was previously active on built-in display only, clear built-in
            if builtInWallpaperID == item.id {
                builtInWallpaperID = nil
                desktopController.setBuiltInVideo(url: nil, looping: isLooping, muted: !isSoundOn)
            }
            externalWallpaperID = item.id
            desktopController.setExternalVideo(url: url, looping: isLooping, muted: !isSoundOn)

        case .all:
            builtInWallpaperID = item.id
            externalWallpaperID = item.id
            desktopController.setAllDisplaysVideo(url: url, looping: isLooping, muted: !isSoundOn)
        }

        saveData()
    }

    func setDisplayTarget(_ target: DisplayTarget) {
        if let active = activeWallpaper {
            setDisplayTarget(for: active, target: target)
        } else {
            self.displayTarget = target
            saveData()
        }
    }

    func renameWallpaper(id: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let index = wallpapers.firstIndex(where: { $0.id == id }) {
            withAnimation(.easeInOut(duration: 0.15)) {
                wallpapers[index].name = trimmed
            }
            saveData()
        }
    }

    func togglePlayPause() {
        isPlaying.toggle()
        desktopController.setPlaying(isPlaying)
        saveData()
    }

    func toggleSound() {
        isSoundOn.toggle()
        desktopController.setMuted(!isSoundOn)
        saveData()
    }

    func toggleDarkMode() {
        isDarkMode.toggle()
    }

    func deactivateWallpaper() {
        activeWallpaperID = nil
        builtInWallpaperID = nil
        externalWallpaperID = nil
        isPlaying = false
        desktopController.stop()
        saveData()
    }

    func deleteWallpaper(_ item: WallpaperItem) {
        withAnimation(.easeInOut(duration: 0.2)) {
            if builtInWallpaperID == item.id {
                builtInWallpaperID = nil
                desktopController.setBuiltInVideo(url: nil, looping: isLooping, muted: !isSoundOn)
            }
            if externalWallpaperID == item.id {
                externalWallpaperID = nil
                desktopController.setExternalVideo(url: nil, looping: isLooping, muted: !isSoundOn)
            }
            if activeWallpaperID == item.id {
                activeWallpaperID = wallpapers.first(where: { $0.id != item.id })?.id
            }
            if lockScreenWallpaperID == item.id {
                lockScreenWallpaperID = nil
            }

            let vUrl = fileURL(for: item)
            try? FileManager.default.removeItem(at: vUrl)
            if let tUrl = thumbURL(for: item) {
                try? FileManager.default.removeItem(at: tUrl)
            }

            wallpapers.removeAll { $0.id == item.id }

            if builtInWallpaperID == nil && externalWallpaperID == nil, let next = wallpapers.first {
                activateWallpaper(next, target: .all)
            }

            saveData()
        }
    }

    func toggleLooping() {
        isLooping.toggle()
        desktopController.setLooping(isLooping)
        saveData()
    }

    func stopDesktopPlayback() {
        desktopController.stop()
    }

    // MARK: – Lock Screen Assignment
    func assignLockScreenWallpaper(_ item: WallpaperItem) {
        lockScreenWallpaperID = item.id
        for i in wallpapers.indices {
            wallpapers[i].isLockScreen = (wallpapers[i].id == item.id)
        }
        saveData()

        Task {
            await applyLockScreenImageToMacOS(for: item)
        }
    }

    private func applyLockScreenImageToMacOS(for item: WallpaperItem) async {
        let videoURL = fileURL(for: item)
        guard FileManager.default.fileExists(atPath: videoURL.path) else { return }

        let lockImageURL = storageDirectory.appendingPathComponent("lockscreen_current.png")
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 3840, height: 2160)

        do {
            let (cgImage, _) = try await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600))
            let rep = NSBitmapImageRep(cgImage: cgImage)
            if let pngData = rep.representation(using: .png, properties: [:]) {
                try pngData.write(to: lockImageURL, options: .atomic)
                for screen in NSScreen.screens {
                    try? NSWorkspace.shared.setDesktopImageURL(lockImageURL, for: screen, options: [:])
                }
            }
        } catch {
            if let (cgImage, _) = try? await generator.image(at: .zero) {
                let rep = NSBitmapImageRep(cgImage: cgImage)
                if let pngData = rep.representation(using: .png, properties: [:]) {
                    try? pngData.write(to: lockImageURL, options: .atomic)
                    for screen in NSScreen.screens {
                        try? NSWorkspace.shared.setDesktopImageURL(lockImageURL, for: screen, options: [:])
                    }
                }
            }
        }
    }

    // MARK: – Shuffle Engine
    func setShuffle(enabled: Bool, intervalMinutes: Int? = nil) {
        isShuffleEnabled = enabled
        if let interval = intervalMinutes, interval > 0 {
            shuffleIntervalMinutes = interval
            customShuffleMinutesString = "\(interval)"
        }
        updateShuffleTimer()
        saveData()
    }

    func setCustomShuffleMinutes(_ minutes: Int) {
        guard minutes > 0 else { return }
        shuffleIntervalMinutes = minutes
        customShuffleMinutesString = "\(minutes)"
        if isShuffleEnabled {
            updateShuffleTimer()
        }
        saveData()
    }

    func updateShuffleTimer() {
        shuffleTimer?.invalidate()
        shuffleTimer = nil

        guard isShuffleEnabled, wallpapers.count > 1 else { return }

        let intervalSeconds = Double(max(1, shuffleIntervalMinutes)) * 60.0
        shuffleTimer = Timer.scheduledTimer(withTimeInterval: intervalSeconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.advanceShuffle()
            }
        }
    }

    func advanceShuffle() {
        guard wallpapers.count > 1 else { return }
        let currentIndex = wallpapers.firstIndex(where: { $0.id == activeWallpaperID }) ?? -1
        let nextIndex = (currentIndex + 1) % wallpapers.count
        let nextWallpaper = wallpapers[nextIndex]
        activateWallpaper(nextWallpaper)
    }

    // MARK: – Drag & Drop Import
    func importDroppedFile(from url: URL) {
        let ext = url.pathExtension.lowercased()
        let validExts = ["mp4", "mov", "m4v", "webm", "avi", "mkv"]
        guard validExts.contains(ext) else {
            importError = "Please drop an MP4, MOV, or WEBM video file."
            return
        }
        Task { @MainActor in
            await self.importVideo(from: url)
        }
    }

    // MARK: – Import: Local File
    func importFromLocalFile() {
        let panel = NSOpenPanel()
        panel.title = "Import Video Wallpaper"
        panel.allowedContentTypes = [
            .movie,
            .mpeg4Movie,
            .quickTimeMovie,
            UTType(filenameExtension: "avi") ?? .movie,
            UTType(filenameExtension: "mkv") ?? .movie,
            UTType(filenameExtension: "webm") ?? .movie
        ]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        panel.begin { [weak self] response in
            guard response == .OK else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                for url in panel.urls {
                    await self.importVideo(from: url)
                }
            }
        }
    }

    func importVideo(from sourceURL: URL) async {
        isImporting = true
        importError = nil
        defer { isImporting = false }

        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessing { sourceURL.stopAccessingSecurityScopedResource() } }

        do {
            let asset = AVURLAsset(url: sourceURL)
            let (w, h) = await extractResolution(from: asset)

            let fileID = UUID()
            let ext = sourceURL.pathExtension.isEmpty ? "mp4" : sourceURL.pathExtension.lowercased()
            let destFileName = "\(fileID.uuidString).\(ext)"
            let destURL = storageDirectory.appendingPathComponent(destFileName)

            let originalName = sourceURL.deletingPathExtension().lastPathComponent
            let format = ext.uppercased()

            let resourceValues = try? sourceURL.resourceValues(forKeys: [.fileSizeKey])
            let fileSize = Int64(resourceValues?.fileSize ?? 0)

            try FileManager.default.copyItem(at: sourceURL, to: destURL)

            let thumbFileName = "\(fileID.uuidString)_thumb.png"
            let thumbDestURL = thumbnailsDirectory.appendingPathComponent(thumbFileName)
            await generateAndSaveThumbnail(for: destURL, to: thumbDestURL)

            let item = WallpaperItem(
                id: fileID,
                name: prettifyName(originalName),
                fileName: destFileName,
                thumbnailFileName: FileManager.default.fileExists(atPath: thumbDestURL.path) ? thumbFileName : nil,
                fileSize: fileSize,
                width: w,
                height: h,
                format: format,
                descriptionText: "",
                displayTarget: self.displayTarget
            )

            withAnimation {
                wallpapers.append(item)
                activateWallpaper(item)
            }

            saveData()
        } catch {
            importError = error.localizedDescription
        }
    }

    // MARK: – Import: URL
    func importVideo(fromURLString urlString: String) async {
        isImporting = true
        importError = nil
        defer { isImporting = false }

        guard let sourceURL = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = sourceURL.scheme?.lowercased(),
              ["http", "https"].contains(scheme)
        else {
            importError = "Please enter a valid HTTP or HTTPS video URL."
            return
        }

        do {
            var request = URLRequest(url: sourceURL)
            request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15", forHTTPHeaderField: "User-Agent")

            let (tempLocalURL, response) = try await URLSession.shared.download(for: request)

            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                throw NSError(domain: "MotionDrop", code: http.statusCode, userInfo: [
                    NSLocalizedDescriptionKey: "Server returned error status code: \(http.statusCode)"
                ])
            }

            let fileID = UUID()
            var ext = sourceURL.pathExtension.lowercased()
            if ext.isEmpty || !["mp4", "mov", "m4v", "webm"].contains(ext) {
                ext = "mp4"
            }
            let destFileName = "\(fileID.uuidString).\(ext)"
            let destURL = storageDirectory.appendingPathComponent(destFileName)

            try? FileManager.default.removeItem(at: destURL)
            try FileManager.default.moveItem(at: tempLocalURL, to: destURL)

            let asset = AVURLAsset(url: destURL)
            let (w, h) = await extractResolution(from: asset)

            let attr = try? FileManager.default.attributesOfItem(atPath: destURL.path)
            let fileSize = (attr?[.size] as? NSNumber)?.int64Value ?? 0

            guard fileSize > 1000 else {
                try? FileManager.default.removeItem(at: destURL)
                throw NSError(domain: "MotionDrop", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "Downloaded file is too small or invalid."
                ])
            }

            let thumbFileName = "\(fileID.uuidString)_thumb.png"
            let thumbDestURL = thumbnailsDirectory.appendingPathComponent(thumbFileName)
            await generateAndSaveThumbnail(for: destURL, to: thumbDestURL)

            let rawName = sourceURL.deletingPathExtension().lastPathComponent
            let cleanTitle = rawName.isEmpty ? "Web Wallpaper" : prettifyName(rawName)

            let item = WallpaperItem(
                id: fileID,
                name: cleanTitle,
                fileName: destFileName,
                thumbnailFileName: FileManager.default.fileExists(atPath: thumbDestURL.path) ? thumbFileName : nil,
                fileSize: fileSize,
                width: w,
                height: h,
                format: ext.uppercased(),
                descriptionText: "",
                displayTarget: self.displayTarget
            )

            withAnimation {
                wallpapers.append(item)
                activateWallpaper(item)
            }

            saveData()
        } catch {
            importError = "Download error: \(error.localizedDescription)"
        }
    }

    // MARK: – Thumbnail Generator
    private func generateAndSaveThumbnail(for videoURL: URL, to destinationURL: URL) async {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 480, height: 270)

        do {
            let (cgImage, _) = try await generator.image(at: CMTime(seconds: 0.5, preferredTimescale: 600))
            let rep = NSBitmapImageRep(cgImage: cgImage)
            if let pngData = rep.representation(using: .png, properties: [:]) {
                try pngData.write(to: destinationURL)
            }
        } catch {
            do {
                let (cgImage, _) = try await generator.image(at: .zero)
                let rep = NSBitmapImageRep(cgImage: cgImage)
                if let pngData = rep.representation(using: .png, properties: [:]) {
                    try pngData.write(to: destinationURL)
                }
            } catch {
                // Non-critical
            }
        }
    }

    // MARK: – Persistence
    func saveData() {
        let data = AppData(
            wallpapers: wallpapers,
            activeWallpaperID: activeWallpaperID,
            builtInWallpaperID: builtInWallpaperID,
            externalWallpaperID: externalWallpaperID,
            lockScreenWallpaperID: lockScreenWallpaperID,
            displayTarget: displayTarget,
            isPlaying: isPlaying,
            isLooping: isLooping,
            isSoundOn: isSoundOn,
            isDarkMode: isDarkMode,
            isShuffleEnabled: isShuffleEnabled,
            shuffleIntervalMinutes: shuffleIntervalMinutes
        )
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let encoded = try encoder.encode(data)
            try encoded.write(to: dataFileURL, options: .atomic)

            let backupURL = dataFileURL.deletingPathExtension().appendingPathExtension("json.bak")
            try? encoded.write(to: backupURL, options: .atomic)
        } catch {
            print("Failed to save wallpapers: \(error)")
        }
    }

    private func loadData() {
        var data: Data?
        if let primaryData = try? Data(contentsOf: dataFileURL) {
            data = primaryData
        } else {
            let backupURL = dataFileURL.deletingPathExtension().appendingPathExtension("json.bak")
            data = try? Data(contentsOf: backupURL)
        }
        guard let data = data else { return }

        do {
            let appData = try JSONDecoder().decode(AppData.self, from: data)
            self.wallpapers = appData.wallpapers.map { item in
                var copy = item
                copy.descriptionText = ""
                return copy
            }

            self.builtInWallpaperID = appData.builtInWallpaperID
            self.externalWallpaperID = appData.externalWallpaperID

            // Fallback for legacy data files that only stored activeWallpaperID
            if self.builtInWallpaperID == nil && self.externalWallpaperID == nil, let active = appData.activeWallpaperID {
                self.builtInWallpaperID = active
                self.externalWallpaperID = active
            }

            self.activeWallpaperID = appData.activeWallpaperID ?? self.builtInWallpaperID ?? self.externalWallpaperID
            self.lockScreenWallpaperID = appData.lockScreenWallpaperID ?? appData.wallpapers.first(where: { $0.isLockScreen })?.id
            self.displayTarget = appData.displayTarget ?? .all
            self.isPlaying = appData.isPlaying ?? true
            self.isLooping = appData.isLooping ?? true
            self.isSoundOn = appData.isSoundOn ?? false
            if let dark = appData.isDarkMode {
                self.isDarkMode = dark
            }
            self.isShuffleEnabled = appData.isShuffleEnabled ?? false
            self.shuffleIntervalMinutes = appData.shuffleIntervalMinutes ?? 15
            self.customShuffleMinutesString = "\(self.shuffleIntervalMinutes)"

            if self.isShuffleEnabled {
                self.startShuffleTimerDirectly()
            }
        } catch {
            print("Failed to decode wallpapers: \(error)")
        }
    }

    private func startShuffleTimerDirectly() {
        guard wallpapers.count > 1 else { return }
        let intervalSeconds = Double(max(1, shuffleIntervalMinutes)) * 60.0
        shuffleTimer?.invalidate()
        shuffleTimer = Timer.scheduledTimer(withTimeInterval: intervalSeconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.advanceShuffle()
            }
        }
    }

    // MARK: – Helpers
    private func extractResolution(from asset: AVAsset) async -> (Int, Int) {
        do {
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard let track = tracks.first else { return (1920, 1080) }

            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let transformed = size.applying(transform)
            return (Int(abs(transformed.width)), Int(abs(transformed.height)))
        } catch {
            return (1920, 1080)
        }
    }

    private func prettifyName(_ name: String) -> String {
        name
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .localizedCapitalized
    }
}

// MARK: – Persistent Storage Structure
struct AppData: Codable {
    var wallpapers: [WallpaperItem] = []
    var activeWallpaperID: UUID?
    var builtInWallpaperID: UUID?
    var externalWallpaperID: UUID?
    var lockScreenWallpaperID: UUID?
    var displayTarget: DisplayTarget? = .all
    var isPlaying: Bool? = true
    var isLooping: Bool? = true
    var isSoundOn: Bool? = false
    var isDarkMode: Bool? = false
    var isShuffleEnabled: Bool? = false
    var shuffleIntervalMinutes: Int? = 15

    enum CodingKeys: String, CodingKey {
        case wallpapers, activeWallpaperID, builtInWallpaperID, externalWallpaperID, lockScreenWallpaperID, displayTarget, isPlaying, isLooping, isSoundOn, isDarkMode, isShuffleEnabled, shuffleIntervalMinutes
    }

    init(
        wallpapers: [WallpaperItem] = [],
        activeWallpaperID: UUID? = nil,
        builtInWallpaperID: UUID? = nil,
        externalWallpaperID: UUID? = nil,
        lockScreenWallpaperID: UUID? = nil,
        displayTarget: DisplayTarget? = .all,
        isPlaying: Bool? = true,
        isLooping: Bool? = true,
        isSoundOn: Bool? = false,
        isDarkMode: Bool? = false,
        isShuffleEnabled: Bool? = false,
        shuffleIntervalMinutes: Int? = 15
    ) {
        self.wallpapers = wallpapers
        self.activeWallpaperID = activeWallpaperID
        self.builtInWallpaperID = builtInWallpaperID
        self.externalWallpaperID = externalWallpaperID
        self.lockScreenWallpaperID = lockScreenWallpaperID
        self.displayTarget = displayTarget
        self.isPlaying = isPlaying
        self.isLooping = isLooping
        self.isSoundOn = isSoundOn
        self.isDarkMode = isDarkMode
        self.isShuffleEnabled = isShuffleEnabled
        self.shuffleIntervalMinutes = shuffleIntervalMinutes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.wallpapers = try c.decodeIfPresent([WallpaperItem].self, forKey: .wallpapers) ?? []
        self.activeWallpaperID = try c.decodeIfPresent(UUID.self, forKey: .activeWallpaperID)
        self.builtInWallpaperID = try c.decodeIfPresent(UUID.self, forKey: .builtInWallpaperID)
        self.externalWallpaperID = try c.decodeIfPresent(UUID.self, forKey: .externalWallpaperID)
        self.lockScreenWallpaperID = try c.decodeIfPresent(UUID.self, forKey: .lockScreenWallpaperID)
        self.displayTarget = try c.decodeIfPresent(DisplayTarget.self, forKey: .displayTarget) ?? .all
        self.isPlaying = try c.decodeIfPresent(Bool.self, forKey: .isPlaying) ?? true
        self.isLooping = try c.decodeIfPresent(Bool.self, forKey: .isLooping) ?? true
        self.isSoundOn = try c.decodeIfPresent(Bool.self, forKey: .isSoundOn) ?? false
        self.isDarkMode = try c.decodeIfPresent(Bool.self, forKey: .isDarkMode) ?? false
        self.isShuffleEnabled = try c.decodeIfPresent(Bool.self, forKey: .isShuffleEnabled) ?? false
        self.shuffleIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .shuffleIntervalMinutes) ?? 15
    }
}
