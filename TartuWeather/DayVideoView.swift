import AVKit
import SwiftUI

struct DayVideoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var player: AVPlayer?
    @State private var failed = false

    var body: some View {
        NavigationStack {
            VStack {
                if failed {
                    ContentUnavailableView {
                        Label("Time-lapse unavailable", systemImage: "video.slash")
                            .accessibilityIdentifier("videoError")
                    } description: {
                        Text("The video is missing or can’t be played here. Try the webcam on the weather station website.")
                    }
                } else if let player {
                    VideoPlayer(player: player)
                } else {
                    ProgressView("Loading time-lapse…")
                        .frame(maxHeight: .infinity)
                }
                let language = locale.language.languageCode == "et" ? "et" : "en"
                if let url = URL(string: "https://meteo.physic.ut.ee/\(language)/") {
                    Link(destination: url) {
                        Label("Open weather station webcam", systemImage: "safari")
                    }
                    .accessibilityIdentifier("videoFallback")
                    .padding()
                }
            }
            .navigationTitle("24-hour time-lapse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .accessibilityIdentifier("closeVideo")
                }
            }
            .task { await play() }
            .onDisappear { player?.pause() }
        }
    }

    private func play() async {
        do {
            let video = try await DayVideo.loadForPlayback()
            try Task.checkCancellation()
            let item = AVPlayerItem(url: video.url)
            let playback = AVPlayer(playerItem: item)
            player = playback
            playback.play()
            while item.status == .unknown {
                try await Task.sleep(for: .milliseconds(150))
            }
            if item.status == .failed { throw URLError(.cannotDecodeContentData) }
            for await _ in NotificationCenter.default.notifications(named: AVPlayerItem.failedToPlayToEndTimeNotification, object: item) {
                failed = true
                break
            }
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
