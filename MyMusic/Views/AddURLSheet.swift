import SwiftUI
import UIKit

struct AddURLSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var playlistStore: PlaylistStore

    @State private var urlText: String = ""
    @State private var titleText: String = ""
    @State private var validationError: String?

    var body: some View {
        NavigationView {
            Form {
                Section(
                    header: Text("MP3 URL"),
                    footer: Text("Copy an MP3 link from Safari or another app, then tap Paste from Clipboard.")
                ) {
                    TextField("https://example.com/song.mp3", text: $urlText)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)

                    Button(action: pasteFromClipboard) {
                        HStack {
                            Image(systemName: "doc.on.clipboard")
                            Text("Paste from Clipboard")
                        }
                    }
                }

                Section(header: Text("Song Title (Optional)")) {
                    TextField("Auto-detected from URL", text: $titleText)
                }

                if let error = validationError {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("Add MP3 URL")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        addSong()
                    }
                    .disabled(urlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                prefillFromClipboardIfURL()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func prefillFromClipboardIfURL() {
        guard urlText.isEmpty,
              let copied = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: copied),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return
        }
        urlText = copied
    }

    private func pasteFromClipboard() {
        validationError = nil
        if let copied = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
           !copied.isEmpty {
            urlText = copied
        } else {
            validationError = "Clipboard is empty."
        }
    }

    private func addSong() {
        validationError = nil
        do {
            try playlistStore.addRemoteURL(urlText, customTitle: titleText)
            dismiss()
        } catch {
            validationError = error.localizedDescription
        }
    }
}
