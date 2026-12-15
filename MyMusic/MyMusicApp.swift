import SwiftUI

@main
struct MyMusicApp: App {
    @StateObject private var playlistStore: PlaylistStore
    @StateObject private var playerManager: AudioPlayerManager

    init() {
        let store = PlaylistStore()
        _playlistStore = StateObject(wrappedValue: store)
        _playerManager = StateObject(wrappedValue: AudioPlayerManager(playlistStore: store))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(playlistStore)
                .environmentObject(playerManager)
        }
    }
}
