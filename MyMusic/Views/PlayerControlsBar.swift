import SwiftUI

struct PlayerControlsBar: View {
    @EnvironmentObject private var playlistStore: PlaylistStore
    @EnvironmentObject private var playerManager: AudioPlayerManager

    var body: some View {
        VStack(spacing: 10) {
            // Current song info + progress
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    if playerManager.isLoading {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: playerManager.isPlaying ? "speaker.wave.2.fill" : "music.note")
                            .foregroundColor(playerManager.isPlaying ? .accentColor : .secondary)
                    }

                    Text(statusTitle)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)

                    Spacer()

                    if playerManager.duration > 0 {
                        Text("\(formatTime(playerManager.currentTime)) / \(formatTime(playerManager.duration))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }
                }

                if playerManager.isPlaying || playerManager.currentTime > 0 {
                    ProgressView(
                        value: min(playerManager.currentTime, max(playerManager.duration, 1)),
                        total: max(playerManager.duration, 1)
                    )
                    .tint(.accentColor)
                }
            }

            // Primary controls: Stop, Skip, Remove Selected
            HStack(spacing: 10) {
                Button(action: {
                    playerManager.stop()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "stop.fill")
                        Text("Stop")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!playerManager.isPlaying)

                Button(action: {
                    playerManager.skipToNext()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "forward.end.fill")
                        Text("Skip")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.accentColor)
                .disabled(playlistStore.songs.isEmpty)

                if let selectedSong = playerManager.currentSong {
                    Button(action: {
                        playlistStore.removeSong(selectedSong)
                        playerManager.handleSongsRemoved()
                    }) {
                        Image(systemName: "trash")
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                    .accessibilityLabel("Remove selected song")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(UIColor.secondarySystemBackground))
        .overlay(
            Divider(),
            alignment: .top
        )
    }

    private var statusTitle: String {
        if let song = playerManager.currentSong {
            return playerManager.isPlaying ? song.title : "\(song.title) (Stopped)"
        }
        return playlistStore.songs.isEmpty ? "No songs added" : "Tap a song to play"
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let totalSeconds = Int(seconds)
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
