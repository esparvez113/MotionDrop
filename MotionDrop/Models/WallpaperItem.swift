import Foundation

/// Represents a single video wallpaper.
struct WallpaperItem: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var fileName: String
    var thumbnailFileName: String?
    var fileSize: Int64
    var width: Int
    var height: Int
    var format: String
    var addedDate: Date
    var descriptionText: String
    var displayTarget: DisplayTarget
    var playbackPosition: Double
    var isLockScreen: Bool

    init(
        id: UUID = UUID(),
        name: String,
        fileName: String,
        thumbnailFileName: String? = nil,
        fileSize: Int64,
        width: Int,
        height: Int,
        format: String,
        addedDate: Date = Date(),
        descriptionText: String = "",
        displayTarget: DisplayTarget = .all,
        playbackPosition: Double = 0.0,
        isLockScreen: Bool = false
    ) {
        self.id = id
        self.name = name
        self.fileName = fileName
        self.thumbnailFileName = thumbnailFileName
        self.fileSize = fileSize
        self.width = width
        self.height = height
        self.format = format
        self.addedDate = addedDate
        self.descriptionText = descriptionText
        self.displayTarget = displayTarget
        self.playbackPosition = playbackPosition
        self.isLockScreen = isLockScreen
    }

    enum CodingKeys: String, CodingKey {
        case id, name, fileName, thumbnailFileName, fileSize, width, height, format, addedDate, descriptionText, displayTarget, playbackPosition, isLockScreen
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Wallpaper"
        self.fileName = try container.decodeIfPresent(String.self, forKey: .fileName) ?? ""
        self.thumbnailFileName = try container.decodeIfPresent(String.self, forKey: .thumbnailFileName)
        self.fileSize = try container.decodeIfPresent(Int64.self, forKey: .fileSize) ?? 0
        self.width = try container.decodeIfPresent(Int.self, forKey: .width) ?? 1920
        self.height = try container.decodeIfPresent(Int.self, forKey: .height) ?? 1080
        self.format = try container.decodeIfPresent(String.self, forKey: .format) ?? "MP4"
        self.addedDate = try container.decodeIfPresent(Date.self, forKey: .addedDate) ?? Date()
        self.descriptionText = try container.decodeIfPresent(String.self, forKey: .descriptionText) ?? ""
        self.displayTarget = try container.decodeIfPresent(DisplayTarget.self, forKey: .displayTarget) ?? .all
        self.playbackPosition = try container.decodeIfPresent(Double.self, forKey: .playbackPosition) ?? 0.0
        self.isLockScreen = try container.decodeIfPresent(Bool.self, forKey: .isLockScreen) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(fileName, forKey: .fileName)
        try container.encodeIfPresent(thumbnailFileName, forKey: .thumbnailFileName)
        try container.encode(fileSize, forKey: .fileSize)
        try container.encode(width, forKey: .width)
        try container.encode(height, forKey: .height)
        try container.encode(format, forKey: .format)
        try container.encode(addedDate, forKey: .addedDate)
        try container.encode(descriptionText, forKey: .descriptionText)
        try container.encode(displayTarget, forKey: .displayTarget)
        try container.encode(playbackPosition, forKey: .playbackPosition)
        try container.encode(isLockScreen, forKey: .isLockScreen)
    }

    /// Formatted file size string (e.g. "42.8 MB")
    var formattedSize: String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.includesUnit = true
        formatter.isAdaptive = true
        return formatter.string(fromByteCount: fileSize)
    }

    /// e.g. "3840 × 2160"
    var formattedResolution: String {
        "\(width) × \(height)"
    }

    /// e.g. "3840 × 2160 · 42.8 MB"
    var metadataString: String {
        "\(formattedResolution) · \(formattedSize)"
    }
}
