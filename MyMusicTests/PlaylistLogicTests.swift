import XCTest
@testable import MyMusic

final class PlaylistLogicTests: XCTestCase {
    private var tempDir: URL!
    private var store: PlaylistStore!

    override func setUpWithError() throws {
        try super.setUpWithError()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MyMusicTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        store = PlaylistStore(baseDirectory: tempDir)
    }

    override func tearDownWithError() throws {
        if let tempDir = tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        store = nil
        try super.tearDownWithError()
    }

    func testAddRemoteURLAndPersistence() throws {
        let song = try store.addRemoteURL("https://example.com/music/Summer%20Track.mp3")
        XCTAssertEqual(song.title, "Summer Track")
        XCTAssertEqual(song.source, .remoteURL)
        XCTAssertEqual(store.songs.count, 1)

        // Reload from disk to verify persistence
        let reloadedStore = PlaylistStore(baseDirectory: tempDir)
        XCTAssertEqual(reloadedStore.songs.count, 1)
        XCTAssertEqual(reloadedStore.songs.first?.id, song.id)
    }

    func testRejectInvalidURL() {
        XCTAssertThrowsError(try store.addRemoteURL("not-a-url")) { error in
            XCTAssertEqual(error as? PlaylistError, .invalidURL)
        }

        XCTAssertThrowsError(try store.addRemoteURL("ftp://example.com/song.mp3")) { error in
            XCTAssertEqual(error as? PlaylistError, .unsupportedScheme)
        }
    }

    func testAddLocalFileAndRemoveCleansUpCopiedFile() throws {
        let sourceFile = tempDir.appendingPathComponent("My_Favorite_Song.mp3")
        try Data("fake-mp3-bytes".utf8).write(to: sourceFile)

        let song = try store.addLocalFile(from: sourceFile)
        XCTAssertEqual(song.source, .localFile)
        XCTAssertEqual(song.title, "My Favorite Song")

        let storedURL = try XCTUnwrap(song.playbackURL(songsDirectory: store.songsDirectory))
        XCTAssertTrue(FileManager.default.fileExists(atPath: storedURL.path))

        store.removeSong(song)
        XCTAssertTrue(store.songs.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: storedURL.path))
    }

    func testNonStopLoopingWrapsFromLastSongToFirst() throws {
        let s1 = try store.addRemoteURL("https://example.com/1.mp3", customTitle: "One")
        let s2 = try store.addRemoteURL("https://example.com/2.mp3", customTitle: "Two")
        let s3 = try store.addRemoteURL("https://example.com/3.mp3", customTitle: "Three")

        XCTAssertEqual(store.nextSong(after: nil)?.id, s1.id)
        XCTAssertEqual(store.nextSong(after: s1.id)?.id, s2.id)
        XCTAssertEqual(store.nextSong(after: s2.id)?.id, s3.id)
        // Last song wraps back to the first song
        XCTAssertEqual(store.nextSong(after: s3.id)?.id, s1.id)
    }

    func testSingleSongLoopsToItself() throws {
        let only = try store.addRemoteURL("https://example.com/only.mp3", customTitle: "Only")
        XCTAssertEqual(store.nextSong(after: only.id)?.id, only.id)
    }
}
