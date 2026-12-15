import Foundation

enum SongSource: String, Codable, Equatable {
    case localFile
    case remoteURL
}

struct Song: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var source: SongSource
    /// Relative filename inside the app's Documents/Songs directory (for local MP3s).
    var fileName: String?
    /// Absolute HTTP/HTTPS URL string (for remote MP3s).
    var remoteURLString: String?
    var dateAdded: Date

    init(
        id: UUID = UUID(),
        title: String,
        source: SongSource,
        fileName: String? = nil,
        remoteURLString: String? = nil,
        dateAdded: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.source = source
        self.fileName = fileName
        self.remoteURLString = remoteURLString
        self.dateAdded = dateAdded
    }

    /// Resolves the playable URL for either a locally stored MP3 or a remote MP3 URL.
    func playbackURL(songsDirectory: URL) -> URL? {
        switch source {
        case .localFile:
            guard let fileName = fileName, !fileName.isEmpty else { return nil }
            return songsDirectory.appendingPathComponent(fileName)
        case .remoteURL:
            guard let remoteURLString = remoteURLString else { return nil }
            return URL(string: remoteURLString)
        }
    }

    /// Short human-readable subtitle for display in the song list.
    var sourceSubtitle: String {
        switch source {
        case .localFile:
            return "On iPhone"
        case .remoteURL:
            if let str = remoteURLString, let host = URL(string: str)?.host, !host.isEmpty {
                return host
            }
            return "Stream URL"
        }
    }

    /// Derives a clean song title from a file or remote URL.
    static func defaultTitle(from url: URL) -> String {
        let lastComponent = url.deletingPathExtension().lastPathComponent
        let decoded = lastComponent.removingPercentEncoding ?? lastComponent
        let cleaned = decoded
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleaned.isEmpty && cleaned != "/" {
            return cleaned
        }
        return url.host ?? "Untitled Song"
    }
}
