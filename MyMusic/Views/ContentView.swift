import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var playlistStore: PlaylistStore
    @EnvironmentObject private var playerManager: AudioPlayerManager

    @State private var isShowingFileImporter = false
    @State private var isShowingAddURLSheet = false
    @State private var importErrorMessage: String?

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if playlistStore.songs.isEmpty {
                    emptyStateView
                } else {
                    songListView
                }

                PlayerControlsBar()
            }
            .navigationTitle("MyMusic")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !playlistStore.songs.isEmpty {
                        EditButton()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(action: { isShowingFileImporter = true }) {
                            Label("Add MP3 from iPhone", systemImage: "folder.badge.plus")
                        }

                        Button(action: { isShowingAddURLSheet = true }) {
                            Label("Add MP3 URL", systemImage: "link.badge.plus")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("Add song")
                }
            }
            .fileImporter(
                isPresented: $isShowingFileImporter,
                allowedContentTypes: [UTType.mp3],
                allowsMultipleSelection: true
            ) { result in
                handleFileImport(result)
            }
            .sheet(isPresented: $isShowingAddURLSheet) {
                AddURLSheet()
                    .environmentObject(playlistStore)
            }
            .alert(
                "Playback Error",
                isPresented: Binding(
                    get: { playerManager.errorMessage != nil },
                    set: { if !$0 { playerManager.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    playerManager.errorMessage = nil
                }
            } message: {
                Text(playerManager.errorMessage ?? "")
            }
            .alert(
                "Import Error",
                isPresented: Binding(
                    get: { importErrorMessage != nil },
                    set: { if !$0 { importErrorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    importErrorMessage = nil
                }
            } message: {
                Text(importErrorMessage ?? "")
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Subviews

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()

            Image(systemName: "music.note.list")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("Your Song List is Empty")
                .font(.headline)

            Text("Add MP3 files stored on your iPhone or paste an MP3 URL to start non-stop listening.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(spacing: 10) {
                Button(action: { isShowingFileImporter = true }) {
                    Label("Add MP3 from iPhone", systemImage: "folder.badge.plus")
                        .frame(maxWidth: 240)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)

                Button(action: { isShowingAddURLSheet = true }) {
                    Label("Add MP3 URL", systemImage: "link.badge.plus")
                        .frame(maxWidth: 240)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var songListView: some View {
        List {
            ForEach(Array(playlistStore.songs.enumerated()), id: \.element.id) { index, song in
                SongRowView(
                    index: index + 1,
                    song: song,
                    isSelected: playerManager.currentSong?.id == song.id,
                    isPlaying: playerManager.currentSong?.id == song.id && playerManager.isPlaying
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    playerManager.play(song: song)
                }
            }
            .onDelete { offsets in
                playlistStore.removeSongs(at: offsets)
                playerManager.handleSongsRemoved()
            }
            .onMove { source, destination in
                playlistStore.moveSongs(from: source, to: destination)
            }
        }
        .listStyle(.plain)
    }

    // MARK: - Actions

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            var errors: [String] = []
            for url in urls {
                do {
                    try playlistStore.addLocalFile(from: url)
                } catch {
                    errors.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            if !errors.isEmpty {
                importErrorMessage = errors.joined(separator: "\n")
            }
        case .failure(let error):
            importErrorMessage = error.localizedDescription
        }
    }
}

private struct SongRowView: View {
    let index: Int
    let song: Song
    let isSelected: Bool
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                if isPlaying {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundColor(.accentColor)
                } else if isSelected {
                    Image(systemName: "music.note")
                        .foregroundColor(.accentColor)
                } else {
                    Text("\(index)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
            }
            .frame(width: 24)

            VStack(alignment: .leading, spacing: 3) {
                Text(song.title)
                    .font(.body)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundColor(isSelected ? .accentColor : .primary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: song.source == .localFile ? "doc.fill" : "link")
                        .font(.caption2)
                    Text(song.sourceSubtitle)
                        .font(.caption)
                        .lineLimit(1)
                }
                .foregroundColor(.secondary)
            }

            Spacer()

            if isPlaying {
                Text("Playing")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.accentColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}
