# MyMusic

A lightweight, dependency-free native SwiftUI iPhone application for non-stop MP3 playback, compatible with **iPhone 7 (iOS 15.7.4)** and newer iOS devices (deployment target **iOS 15.0**).

## Features

- **Add local MP3 files**: Import MP3 songs directly from the iPhone's file store (Files app / On My iPhone / iCloud Drive). Imported files are copied into the app's local storage so they stay playable offline.
- **Add MP3 URLs**: Paste an MP3 URL copied from Safari or another iPhone app (with one-tap **Paste from Clipboard** and automatic clipboard URL pre-fill).
- **Remove songs**: Swipe left on any song, use **Edit** mode, or tap the trash button in the bottom player bar to remove the currently selected song (local copies are cleaned up automatically).
- **Scrollable playlist on launch**: Opens directly to your saved list of songs. Scroll up and down and tap any song to play it immediately.
- **Stop & Skip controls**:
  - **Stop**: Immediately stops playback.
  - **Skip**: Stops the current song and immediately starts playing the next song in the list.
- **Non-stop automatic looping**: When a song ends, the next song in the list plays automatically. After the last song finishes, playback wraps around to the first song.
- **Background & Lock Screen playback**: Configured with `UIBackgroundModes = audio` and `AVAudioSession` `.playback` category so music continues playing with the screen locked, plus Lock Screen / Control Center controls.

---

## Building & Installing from Windows (No Mac Required)

This repository includes a GitHub Actions workflow (`.github/workflows/build-ipa.yml`) that runs unit tests on an iOS Simulator, compiles the native app in the cloud on macOS (`macos-15`), and packages an unsigned `MyMusic.ipa`.

### Step 1: Build `MyMusic.ipa` on GitHub
1. Push changes to the `main` branch on GitHub (or run **Actions -> Build MyMusic IPA -> Run workflow**).
2. Wait for the **Build MyMusic IPA** workflow to complete (usually 2–4 minutes).
3. Download the **MyMusic-ipa** artifact (or use `gh run download`) to get `build/MyMusic.ipa`.

### Step 2: Install `MyMusic.ipa` onto iPhone 7 from Windows

#### Option A: Sideloadly (Simplest)
1. Install **iTunes** (non-Microsoft Store version) and **iCloud** for Windows if not already installed, plus [Sideloadly](https://sideloadly.io/).
2. Connect your iPhone 7 to your Windows PC via USB and tap **Trust** on the iPhone.
3. Open **Sideloadly**, drag and drop `build/MyMusic.ipa` into the IPA box, enter your Apple ID, and click **Start**.
4. On your iPhone 7, go to **Settings -> General -> VPN & Device Management**, tap your Apple ID, and tap **Trust**.
5. Open **MyMusic** from your Home Screen. *(Note: free Apple ID sideloaded apps expire after 7 days and can be refreshed automatically with Sideloadly's Wi-Fi auto-refresh or by re-running Sideloadly.)*

#### Option B: AltStore (Auto-Refreshes Over Wi-Fi)
1. Install **AltServer** on Windows from [altstore.io](https://altstore.io/) and install AltStore onto your iPhone 7.
2. Transfer `build/MyMusic.ipa` to your iPhone (e.g. via iCloud Drive / Files) and open it in **AltStore** to sign and install.
3. Whenever your iPhone 7 and Windows PC are on the same Wi-Fi network, AltStore refreshes the app automatically before the 7-day limit.
