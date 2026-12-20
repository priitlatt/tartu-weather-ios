import WebKit
import SwiftUI

struct DayVideoView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var page: WebPage?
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
                } else if let page {
                    WebView(page)
                        .onChange(of: page.title, initial: true) {
                            if page.title == "media-error" { failed = true }
                        }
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
            .onDisappear { page = nil }
        }
    }

    private func play() async {
        do {
            let video = try await DayVideo.loadForPlayback()
            try Task.checkCancellation()
            // WebKit can decode the station’s VP9 WebM stream on iOS.
            var configuration = WebPage.Configuration()
            configuration.mediaPlaybackBehavior = .allowsInlinePlayback
            let player = WebPage(configuration: configuration)
            page = player
            for try await _ in player.load(html: video.playerHTML, baseURL: video.url.deletingLastPathComponent()) {
                try Task.checkCancellation()
            }
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
