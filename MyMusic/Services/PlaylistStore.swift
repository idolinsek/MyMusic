import AVFoundation
import Foundation

enum PlaylistError: LocalizedError, Equatable {
    case invalidURL
    case unsupportedScheme
    case fileAccessDenied
    case fileCopyFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Please enter a valid MP3 URL."
        case .unsupportedScheme:
            return "Only http:// and https:// URLs are supported."
        case .fileAccessDenied:
            return "Could not access the selected MP3 file."
        case .fileCopyFailed(let reason):
            return "Could not import the MP3 file: \(reason)"
        }
    }
}

final class PlaylistStore: ObservableObject {
    @Published private(set) var songs: [Song] = []

    let baseDirectory: URL
    let songsDirectory: URL
    private let playlistFileURL: URL
    private let fileManager: FileManager

    init(baseDirectory: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let docs = baseDirectory ?? fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.baseDirectory = docs
        self.songsDirectory = docs.appendingPathComponent("Songs", isDirectory: true)
        self.playlistFileURL = docs.appendingPathComponent("playlist.json")

        ensureDirectoriesExist()
        load()
    }

    // MARK: - Adding Songs

    /// Imports a local MP3 file selected from the iPhone file store into the app's Documents/Songs folder.
    @discardableResult
    func addLocalFile(from pickedURL: URL) throws -> Song {
        let didStartAccessing = pickedURL.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                pickedURL.stopAccessingSecurityScopedResource()
            }
        }

        ensureDirectoriesExist()

        let fileExtension = pickedURL.pathExtension.isEmpty ? "mp3" : pickedURL.pathExtension.lowercased()
        let songID = UUID()
        let destinationFileName = "\(songID.uuidString).\(fileExtension)"
        let destinationURL = songsDirectory.appendingPathComponent(destinationFileName)

        do {
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.copyItem(at: pickedURL, to: destinationURL)
        } catch {
            if !didStartAccessing && !fileManager.isReadableFile(atPath: pickedURL.path) {
                throw PlaylistError.fileAccessDenied
            }
            throw PlaylistError.fileCopyFailed(error.localizedDescription)
        }

        let title = extractTitle(fromLocalFile: destinationURL, fallbackURL: pickedURL)
        let song = Song(
            id: songID,
            title: title,
            source: .localFile,
            fileName: destinationFileName
        )

        songs.append(song)
        save()
        return song
    }

    /// Adds a remote MP3 URL (e.g. pasted from clipboard) to the playlist.
    @discardableResult
    func addRemoteURL(_ rawURLString: String, customTitle: String? = nil) throws -> Song {
        let trimmed = rawURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else {
            throw PlaylistError.invalidURL
        }
        guard scheme == "http" || scheme == "https" else {
            throw PlaylistError.unsupportedScheme
        }
        guard let host = url.host, !host.isEmpty else {
            throw PlaylistError.invalidURL
        }

        let trimmedTitle = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let title = trimmedTitle.isEmpty ? Song.defaultTitle(from: url) : trimmedTitle

        let song = Song(
            title: title,
            source: .remoteURL,
            remoteURLString: url.absoluteString
        )

        songs.append(song)
        save()
        return song
    }

    // MARK: - Removing & Reordering Songs

    func removeSong(_ song: Song) {
        guard let index = songs.firstIndex(of: song) else { return }
        removeSongs(at: IndexSet(integer: index))
    }

    func removeSongs(at offsets: IndexSet) {
        for index in offsets {
            guard songs.indices.contains(index) else { continue }
            let song = songs[index]
            deleteLocalFileIfNeeded(for: song)
        }
        songs.remove(atOffsets: offsets)
        save()
    }

    func moveSongs(from source: IndexSet, to destination: Int) {
        songs.move(fromOffsets: source, toOffset: destination)
        save()
    }

    // MARK: - Non-Stop Next-Song Logic

    /// Returns the next song in the list, wrapping from the last song back to the first song.
    func nextSong(after currentSongID: UUID?) -> Song? {
        guard !songs.isEmpty else { return nil }
        guard let currentSongID = currentSongID,
              let currentIndex = songs.firstIndex(where: { $0.id == currentSongID }) else {
            return songs.first
        }
        let nextIndex = (currentIndex + 1) % songs.count
        return songs[nextIndex]
    }

    // MARK: - Persistence

    private func ensureDirectoriesExist() {
        if !fileManager.fileExists(atPath: songsDirectory.path) {
            try? fileManager.createDirectory(at: songsDirectory, withIntermediateDirectories: true)
        }
    }

    private func load() {
        guard fileManager.fileExists(atPath: playlistFileURL.path),
              let data = try? Data(contentsOf: playlistFileURL),
              let decoded = try? JSONDecoder().decode([Song].self, from: data) else {
            songs = []
            return
        }
        songs = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(songs) else { return }
        try? data.write(to: playlistFileURL, options: [.atomic])
    }

    private func deleteLocalFileIfNeeded(for song: Song) {
        guard song.source == .localFile,
              let fileURL = song.playbackURL(songsDirectory: songsDirectory),
              fileManager.fileExists(atPath: fileURL.path) else {
            return
        }
        try? fileManager.removeItem(at: fileURL)
    }

    private func extractTitle(fromLocalFile localURL: URL, fallbackURL: URL) -> String {
        let asset = AVURLAsset(url: localURL)
        let titleItems = AVMetadataItem.metadataItems(
            from: asset.commonMetadata,
            filteredByIdentifier: .commonIdentifierTitle
        )
        if let metadataTitle = titleItems.first?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
           !metadataTitle.isEmpty {
            return metadataTitle
        }
        return Song.defaultTitle(from: fallbackURL)
    }
}
