import AVFoundation
import Combine
import Foundation
import MediaPlayer

final class AudioPlayerManager: ObservableObject {
    @Published private(set) var currentSong: Song?
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published var errorMessage: String?

    private let playlistStore: PlaylistStore
    private let player: AVPlayer
    private var timeObserverToken: Any?
    private var itemEndObserver: NSObjectProtocol?
    private var itemFailedObserver: NSObjectProtocol?
    private var itemStatusObservation: NSKeyValueObservation?
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?
    private var wasPlayingBeforeInterruption = false

    init(playlistStore: PlaylistStore) {
        self.playlistStore = playlistStore
        self.player = AVPlayer()
        self.player.automaticallyWaitsToMinimizeStalling = true

        configureAudioSession()
        configureRemoteCommands()
        observeAudioSessionEvents()
        observePeriodicTime()
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        removeItemObservers()
        if let observer = interruptionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = routeChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Playback Controls

    /// Plays the specified song from the beginning.
    func play(song: Song) {
        errorMessage = nil

        guard let url = song.playbackURL(songsDirectory: playlistStore.songsDirectory) else {
            errorMessage = "Cannot locate audio source for \"\(song.title)\"."
            stop()
            return
        }

        if song.source == .localFile && !FileManager.default.fileExists(atPath: url.path) {
            errorMessage = "The local MP3 file for \"\(song.title)\" is missing."
            stop()
            return
        }

        activateAudioSession()
        removeItemObservers()

        currentSong = song
        currentTime = 0
        duration = 0
        isLoading = true
        isPlaying = true

        let item = AVPlayerItem(url: url)
        observeItem(item)

        player.replaceCurrentItem(with: item)
        player.play()
        updateNowPlayingInfo()
    }

    /// Stops playback completely. Music is no longer played.
    func stop() {
        removeItemObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        isLoading = false
        currentTime = 0
        duration = 0
        updateNowPlayingInfo()
    }

    /// Stops the current song and immediately starts playing the next song in the list
    /// (wrapping from the last song back to the first song).
    func skipToNext() {
        guard let next = playlistStore.nextSong(after: currentSong?.id) else {
            stop()
            currentSong = nil
            return
        }
        play(song: next)
    }

    /// Handles removal of songs from the playlist; stops playback if the current song was removed.
    func handleSongsRemoved() {
        guard let activeSong = currentSong else { return }
        if !playlistStore.songs.contains(where: { $0.id == activeSong.id }) {
            stop()
            currentSong = nil
        }
    }

    // MARK: - AVAudioSession

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
        } catch {
            errorMessage = "Audio setup error: \(error.localizedDescription)"
        }
    }

    private func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            errorMessage = "Could not activate audio session: \(error.localizedDescription)"
        }
    }

    // MARK: - Observers

    private func observeItem(_ item: AVPlayerItem) {
        itemEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            self?.skipToNext()
        }

        itemFailedObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] notification in
            guard let self = self else { return }
            let underlyingError = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            self.errorMessage = underlyingError?.localizedDescription ?? "Playback interrupted."
            self.stop()
        }

        itemStatusObservation = item.observe(\.status, options: [.new]) { [weak self] observedItem, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch observedItem.status {
                case .readyToPlay:
                    self.isLoading = false
                    let seconds = observedItem.duration.seconds
                    if seconds.isFinite && seconds > 0 {
                        self.duration = seconds
                    }
                    self.updateNowPlayingInfo()
                case .failed:
                    let reason = observedItem.error?.localizedDescription ?? "Unable to play this MP3."
                    self.errorMessage = "Failed to play \"\(self.currentSong?.title ?? "song")\": \(reason)"
                    self.stop()
                case .unknown:
                    break
                @unknown default:
                    break
                }
            }
        }
    }

    private func removeItemObservers() {
        if let observer = itemEndObserver {
            NotificationCenter.default.removeObserver(observer)
            itemEndObserver = nil
        }
        if let observer = itemFailedObserver {
            NotificationCenter.default.removeObserver(observer)
            itemFailedObserver = nil
        }
        itemStatusObservation?.invalidate()
        itemStatusObservation = nil
    }

    private func observePeriodicTime() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            guard let self = self, self.isPlaying else { return }
            let elapsed = time.seconds
            if elapsed.isFinite && elapsed >= 0 {
                self.currentTime = elapsed
            }
            if let itemDuration = self.player.currentItem?.duration.seconds,
               itemDuration.isFinite && itemDuration > 0 {
                self.duration = itemDuration
            }
            if self.player.timeControlStatus == .playing {
                self.isLoading = false
            }
            self.updateNowPlayingInfo()
        }
    }

    private func observeAudioSessionEvents() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            guard let self = self,
                  let userInfo = notification.userInfo,
                  let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                return
            }

            switch type {
            case .began:
                self.wasPlayingBeforeInterruption = self.isPlaying
                self.player.pause()
            case .ended:
                let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if self.wasPlayingBeforeInterruption && options.contains(.shouldResume) && self.isPlaying {
                    self.activateAudioSession()
                    self.player.play()
                }
                self.wasPlayingBeforeInterruption = false
            @unknown default:
                break
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            guard let self = self,
                  let userInfo = notification.userInfo,
                  let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
                return
            }

            if reason == .oldDeviceUnavailable && self.isPlaying {
                self.stop()
            }
        }
    }

    // MARK: - Lock Screen / Control Center

    private func configureRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()

        commandCenter.playCommand.isEnabled = true
        commandCenter.playCommand.addTarget { [weak self] _ in
            guard let self = self else { return .commandFailed }
            if let song = self.currentSong ?? self.playlistStore.songs.first {
                self.play(song: song)
                return .success
            }
            return .noActionableNowPlayingItem
        }

        commandCenter.pauseCommand.isEnabled = true
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            self?.stop()
            return .success
        }

        commandCenter.stopCommand.isEnabled = true
        commandCenter.stopCommand.addTarget { [weak self] _ in
            self?.stop()
            return .success
        }

        commandCenter.nextTrackCommand.isEnabled = true
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            guard let self = self, !self.playlistStore.songs.isEmpty else {
                return .noActionableNowPlayingItem
            }
            self.skipToNext()
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let song = currentSong else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: "MyMusic",
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
