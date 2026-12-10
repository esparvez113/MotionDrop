import SwiftUI

final class URLImportViewModel: ObservableObject {
    @Published var urlString: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
}

/// Sheet presented when the user selects "Add URL".
struct URLImportSheet: View {
    @EnvironmentObject var manager: WallpaperManager
    @Environment(\.dismiss) private var dismiss

    @StateObject private var vm = URLImportViewModel()

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Image(systemName: "link.badge.plus")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.accentColor)

                Text("Add wallpaper from URL")
                    .font(.system(size: 16, weight: .semibold))

                Text("Paste a direct link to an MP4, MOV, or WEBM video")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            TextField("https://example.com/wallpaper.mp4", text: $vm.urlString)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))
                .frame(width: 400)
                .onSubmit {
                    submit()
                }

            if let err = vm.errorMessage {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 11))
                    Text(err)
                        .font(.system(size: 12))
                }
                .foregroundStyle(.red)
            }

            if vm.isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Downloading video…")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Add Wallpaper") {
                    submit()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(vm.urlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || vm.isLoading)
            }
        }
        .padding(28)
        .frame(minWidth: 460)
    }

    private func submit() {
        let trimmed = vm.urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        Task { @MainActor in
            vm.isLoading = true
            vm.errorMessage = nil
            await manager.importVideo(fromURLString: trimmed)

            if let error = manager.importError {
                vm.errorMessage = error
            } else {
                dismiss()
            }
            vm.isLoading = false
        }
    }
}
