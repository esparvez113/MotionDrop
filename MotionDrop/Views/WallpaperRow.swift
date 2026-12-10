import SwiftUI
import AppKit

final class WallpaperRowViewModel: ObservableObject {
    @Published var thumbnail: NSImage?
    @Published var isHovered: Bool = false
    @Published var showDisplayMenu: Bool = false
    @Published var showRenamePopover: Bool = false
    @Published var editingName: String = ""
}

/// A single row in the wallpapers list with display selector, lock screen assignment, and inline rename.
struct WallpaperRow: View {
    @EnvironmentObject var manager: WallpaperManager
    let wallpaper: WallpaperItem
    let status: WallpaperDisplayStatus
    let isSelected: Bool
    let fileURL: URL
    let thumbURL: URL?
    var isLockScreenMode: Bool = false
    let onSelect: () -> Void
    let onActivateWithTarget: (DisplayTarget) -> Void
    var onAssignLockScreen: (() -> Void)? = nil
    let onRename: (String) -> Void
    let onDelete: () -> Void

    @StateObject private var vm = WallpaperRowViewModel()

    var isAssignedLockScreen: Bool {
        manager.lockScreenWallpaperID == wallpaper.id
    }

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            thumbnailView
                .frame(width: 58, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(manager.isDarkMode ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 0.5)
                )

            // Titles + Pencil Icon + Status Badges
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(wallpaper.name)
                        .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(manager.isDarkMode ? Color(white: 0.94) : Color(red: 0.1, green: 0.1, blue: 0.12))
                        .lineLimit(1)

                    // Pencil icon to edit wallpaper name
                    Button(action: {
                        vm.editingName = wallpaper.name
                        vm.showRenamePopover = true
                    }) {
                        Image(systemName: "pencil")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundStyle(manager.isDarkMode ? Color(white: 0.75) : Color(red: 0.52, green: 0.54, blue: 0.6))
                            .frame(width: 18, height: 18)
                            .background(
                                Circle()
                                    .fill(manager.isDarkMode ? Color.white.opacity(0.08) : Color.primary.opacity(0.04))
                            )
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $vm.showRenamePopover, arrowEdge: .top) {
                        renamePopover
                    }
                    .help("Edit wallpaper name")

                    if status.isActive {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color(red: 0.05, green: 0.65, blue: 0.35))
                                .frame(width: 5, height: 5)
                            Text(status.badgeText)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(manager.isDarkMode ? Color(red: 0.45, green: 0.75, blue: 1.0) : Color(red: 0.05, green: 0.45, blue: 0.95))
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(manager.isDarkMode ? Color(red: 0.12, green: 0.28, blue: 0.48) : Color(red: 0.88, green: 0.94, blue: 1.0))
                        )
                    }

                    if isAssignedLockScreen {
                        HStack(spacing: 3) {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 8))
                            Text("Lock Screen")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(Color.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.orange.opacity(0.14))
                        )
                    }
                }

                Text(wallpaper.metadataString)
                    .font(.system(size: 11.5))
                    .foregroundStyle(manager.isDarkMode ? Color(white: 0.6) : Color(red: 0.45, green: 0.47, blue: 0.52))
            }

            Spacer()

            // Mode-specific Actions
            HStack(spacing: 10) {
                if isLockScreenMode {
                    // Lock Screen Assign Button
                    Button(action: { onAssignLockScreen?() }) {
                        HStack(spacing: 5) {
                            Image(systemName: isAssignedLockScreen ? "checkmark.circle.fill" : "lock.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text(isAssignedLockScreen ? "Current Lock Screen" : "Set as Lock Screen")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(isAssignedLockScreen ? Color.green : (manager.isDarkMode ? Color(red: 0.45, green: 0.75, blue: 1.0) : Color(red: 0.05, green: 0.45, blue: 0.95)))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isAssignedLockScreen ? Color.green.opacity(0.12) : (manager.isDarkMode ? Color(red: 0.14, green: 0.22, blue: 0.36) : Color(red: 0.92, green: 0.95, blue: 1.0)))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(isAssignedLockScreen ? Color.green.opacity(0.4) : (manager.isDarkMode ? Color(red: 0.24, green: 0.38, blue: 0.62) : Color(red: 0.78, green: 0.86, blue: 0.98)), lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Assign this wallpaper to the macOS Lock Screen")
                } else {
                    // Clearly visible display selector button
                    Button(action: { vm.showDisplayMenu.toggle() }) {
                        HStack(spacing: 5) {
                            Image(systemName: status.isActive ? "display" : "plus")
                                .font(.system(size: 11.5, weight: .bold))
                            Text(status.buttonTitle)
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(manager.isDarkMode ? Color(red: 0.45, green: 0.75, blue: 1.0) : Color(red: 0.05, green: 0.45, blue: 0.95))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(manager.isDarkMode ? Color(red: 0.14, green: 0.22, blue: 0.36) : Color(red: 0.92, green: 0.95, blue: 1.0))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(manager.isDarkMode ? Color(red: 0.24, green: 0.38, blue: 0.62) : Color(red: 0.78, green: 0.86, blue: 0.98), lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $vm.showDisplayMenu, arrowEdge: .bottom) {
                        displayOptionsPopover
                    }
                    .help("Select which display to show this wallpaper on")
                }

                // Delete button
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(manager.isDarkMode ? Color(red: 1.0, green: 0.45, blue: 0.45) : Color(red: 0.94, green: 0.35, blue: 0.35))
                        .frame(width: 28, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(manager.isDarkMode ? Color.red.opacity(0.18) : Color.red.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)
                .help("Delete wallpaper")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    (isSelected || status.isActive || (isLockScreenMode && isAssignedLockScreen))
                        ? (manager.isDarkMode ? Color(red: 0.14, green: 0.22, blue: 0.34) : Color(red: 0.94, green: 0.97, blue: 1.0))
                        : (vm.isHovered
                            ? (manager.isDarkMode ? Color(white: 0.22) : Color(red: 0.97, green: 0.98, blue: 0.99))
                            : (manager.isDarkMode ? Color(red: 0.16, green: 0.16, blue: 0.18) : Color.white))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(
                    isSelected
                        ? (manager.isDarkMode ? Color.blue.opacity(0.6) : Color.blue.opacity(0.35))
                        : (manager.isDarkMode ? Color.white.opacity(0.06) : Color.black.opacity(0.04)),
                    lineWidth: isSelected ? 1.5 : 0.5
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                vm.isHovered = hovering
            }
        }
        .task {
            vm.thumbnail = await ThumbnailCache.shared.thumbnail(for: fileURL, customThumbURL: thumbURL)
        }
    }

    // MARK: – Rename Popover
    private var renamePopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Edit Wallpaper Name")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Color.primary)

            TextField("Wallpaper Name", text: $vm.editingName)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))
                .frame(width: 220)
                .onSubmit {
                    submitRename()
                }

            HStack {
                Button("Cancel") {
                    vm.showRenamePopover = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Save") {
                    submitRename()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(vm.editingName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
        .frame(width: 244)
    }

    private func submitRename() {
        let trimmed = vm.editingName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            onRename(trimmed)
            vm.showRenamePopover = false
        }
    }

    // MARK: – Display Target Popover
    @ViewBuilder
    private var displayOptionsPopover: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Show on display:")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 2)

            ForEach(DisplayTarget.allCases) { target in
                Button(action: {
                    vm.showDisplayMenu = false
                    onActivateWithTarget(target)
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: target.iconName)
                            .font(.system(size: 12))
                            .frame(width: 18)
                            .foregroundStyle(status.currentTarget == target ? Color.blue : Color.secondary)

                        Text(target.title)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.primary)

                        Spacer()

                        if status.currentTarget == target {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color.blue)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .frame(width: 220)
    }

    // MARK: – Thumbnail
    @ViewBuilder
    private var thumbnailView: some View {
        if let thumb = vm.thumbnail {
            Image(nsImage: thumb)
                .resizable()
                .scaledToFill()
                .frame(width: 58, height: 38)
                .clipped()
        } else {
            Rectangle()
                .fill(Color(white: 0.92))
                .frame(width: 58, height: 38)
                .overlay {
                    ProgressView()
                        .scaleEffect(0.5)
                }
        }
    }
}
