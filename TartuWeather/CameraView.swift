import SwiftUI

struct CameraView: View {
    let refreshID: Int
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = CameraView.makeStore()
    @State private var picture: CameraPicture?
    @State private var failed = false
    @State private var now = Date.now

    private static func makeStore() -> CameraStore {
        #if DEBUG
        if ProcessInfo.processInfo.environment["WEATHER_UI_SCENARIO"] != nil {
            return CameraStore(directory: .temporaryDirectory.appending(path: UUID().uuidString)) { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
        #endif
        return CameraStore()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Weather station webcam").font(.headline)
            if let picture {
                Image(decorative: picture.image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 12))
                LabeledContent("Captured") {
                    Text(picture.frame.time, format: .dateTime.day().month().hour().minute())
                        .environment(\.timeZone, SunTimes.stationZone)
                }
                if picture.frame.isStale(at: now) {
                    Label("This image is over 10 minutes old.", systemImage: "exclamationmark.triangle")
                        .accessibilityIdentifier("staleCamera")
                }
            } else if !failed {
                ProgressView("Loading webcam…")
            }
            if failed {
                Text("Couldn’t refresh the webcam.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("cameraError")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: .rect(cornerRadius: 20))
        .task(id: scenePhase == .active ? refreshID : nil) {
            guard scenePhase == .active else { return }
            now = .now
            failed = false
            if picture == nil { picture = await store.cachedPicture() }
            do {
                let latest = try await store.refresh()
                if !Task.isCancelled { picture = latest }
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
        .task(id: picture?.frame.id) {
            guard let frame = picture?.frame else { return }
            now = .now
            if !frame.isStale(at: now) {
                try? await Task.sleep(for: .seconds(frame.expiry.timeIntervalSince(now) + 0.1))
                if !Task.isCancelled { now = .now }
            }
        }
    }
}
