import SwiftUI
import ServiceManagement

final class SettingsViewModel: ObservableObject {
    @Published var launchAtLogin: Bool = false
    @Published var customMinutesText: String = "15"

    init() {
        if #available(macOS 13.0, *) {
            self.launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Non-critical
            }
        }
    }

    func syncMinutes(from managerMinutes: Int) {
        customMinutesText = "\(managerMinutes)"
    }
}

/// Settings panel for MotionDrop with Appearance, Shuffle intervals, and Login preferences.
struct SettingsView: View {
    @EnvironmentObject var manager: WallpaperManager
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm = SettingsViewModel()

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 18) {
                // Header
                VStack(spacing: 5) {
                    HStack(spacing: 8) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(Color(red: 0.1, green: 0.5, blue: 0.95))
                        Text("MotionDrop")
                            .font(.system(size: 18, weight: .bold))
                    }
                    Text("Preferences")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)

                Divider()

                // Appearance Preferences
                VStack(alignment: .leading, spacing: 10) {
                    Text("Appearance")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)

                    Toggle(isOn: $manager.isDarkMode) {
                        HStack(spacing: 10) {
                            Image(systemName: manager.isDarkMode ? "moon.stars.fill" : "sun.max.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(manager.isDarkMode ? Color.indigo : Color.orange)
                                .frame(width: 18)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Dark Mode")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Switch between dark and light appearance")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .toggleStyle(.switch)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                // Wallpaper Shuffle Section
                VStack(alignment: .leading, spacing: 12) {
                    Text("Wallpaper Shuffle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)

                    Toggle(isOn: $manager.isShuffleEnabled) {
                        HStack(spacing: 10) {
                            Image(systemName: "shuffle")
                                .font(.system(size: 14))
                                .foregroundStyle(Color(red: 0.1, green: 0.5, blue: 0.95))
                                .frame(width: 18)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Shuffle Wallpapers")
                                    .font(.system(size: 13, weight: .medium))
                                Text("Automatically rotate wallpapers on your displays")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .toggleStyle(.switch)

                    if manager.isShuffleEnabled {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Preset intervals:")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)

                            HStack(spacing: 6) {
                                ForEach([5, 15, 30, 60], id: \.self) { mins in
                                    Button(action: {
                                        manager.setShuffle(enabled: true, intervalMinutes: mins)
                                        vm.customMinutesText = "\(mins)"
                                    }) {
                                        Text(mins >= 60 ? "1 hr" : "\(mins)m")
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundStyle(manager.shuffleIntervalMinutes == mins ? Color.white : Color.primary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(
                                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                    .fill(manager.shuffleIntervalMinutes == mins ? Color.blue : (manager.isDarkMode ? Color(white: 0.22) : Color(white: 0.92)))
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            // Custom Interval Field
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Custom interval:")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.secondary)

                                HStack(spacing: 8) {
                                    TextField("15", text: $vm.customMinutesText)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.system(size: 12))
                                        .frame(width: 60)
                                        .onSubmit {
                                            applyCustomMinutes()
                                        }

                                    Text("minutes")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)

                                    Button("Apply") {
                                        applyCustomMinutes()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }

                            HStack(spacing: 5) {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 11))
                                Text("Changes every \(manager.shuffleIntervalMinutes) min (\(manager.wallpapers.count) in library)")
                                    .font(.system(size: 11))
                            }
                            .foregroundStyle(Color.secondary)
                            .padding(.top, 2)
                        }
                        .padding(.leading, 28)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                // General Preferences
                VStack(alignment: .leading, spacing: 12) {
                    Text("General")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)

                    Toggle(isOn: $vm.launchAtLogin) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Launch at login")
                                .font(.system(size: 13, weight: .medium))
                            Text("Automatically resume wallpaper playback on startup")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .onChange(of: vm.launchAtLogin) { _, newValue in
                        vm.setLaunchAtLogin(newValue)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                // Done Button
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.regular)
                .padding(.bottom, 6)
            }
            .padding(24)
        }
        .frame(width: 380, height: 500)
        .onAppear {
            vm.syncMinutes(from: manager.shuffleIntervalMinutes)
        }
    }

    private func applyCustomMinutes() {
        if let val = Int(vm.customMinutesText.trimmingCharacters(in: .whitespacesAndNewlines)), val > 0 {
            manager.setCustomShuffleMinutes(val)
        } else {
            vm.customMinutesText = "\(manager.shuffleIntervalMinutes)"
        }
    }
}
