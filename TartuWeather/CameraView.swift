import SwiftUI
import WidgetKit

struct CameraView: View {
    let refreshID: Int
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = CameraView.makeStore()
    @State private var picture: CameraPicture?
    @State private var showingVideo = false
    @State private var opened: CameraPicture?
    @State private var failed = false
    @State private var now = Date.now

    private static func makeStore() -> CameraStore {
        #if DEBUG
        if ProcessInfo.processInfo.environment["WEATHER_UI_SCENARIO"] == "camera" {
            return CameraStore(directory: .temporaryDirectory.appending(path: UUID().uuidString)) { url in
                guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
                else { throw URLError(.badServerResponse) }
                if url.pathExtension == "jpg" {
                    let bytes = await MainActor.run {
                        UIGraphicsImageRenderer(size: CGSize(width: 160, height: 120)).jpegData(withCompressionQuality: 1) {
                            UIColor.blue.setFill()
                            $0.fill(CGRect(x: 0, y: 0, width: 160, height: 120))
                        }
                    }
                    return (bytes, response)
                }
                return (Data(#"{"frame":"20261217111510-test"}"#.utf8), response)
            }
        }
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
                Button {
                    opened = picture
                } label: {
                    Image(decorative: picture.image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open webcam image")
                .accessibilityIdentifier("openCamera")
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
            Button("24-hour time-lapse", systemImage: "play.circle") {
                showingVideo = true
            }
            .accessibilityIdentifier("openVideo")
        }
        .sheet(isPresented: $showingVideo) { DayVideoView() }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: .rect(cornerRadius: 20))
        .fullScreenCover(item: $opened) { snapshot in
            CameraViewer(picture: snapshot)
        }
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
            guard let picture else { return }
            let frame = picture.frame
            if ProcessInfo.processInfo.environment["WEATHER_UI_SCENARIO"] == nil,
               await store.publishThumbnail(picture) {
                WidgetCenter.shared.reloadTimelines(ofKind: WeatherTimeline.kind)
            }
            now = .now
            if !frame.isStale(at: now) {
                try? await Task.sleep(for: .seconds(frame.expiry.timeIntervalSince(now) + 0.1))
                if !Task.isCancelled { now = .now }
            }
        }
    }
}

struct CameraViewer: View {
    let picture: CameraPicture
    @Environment(\.dismiss) private var dismiss
    @State private var zoom: CGFloat = 1
    @State private var offset = CGSize.zero
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag = CGSize.zero

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let scale = limitedZoom(zoom * pinch)
                Image(decorative: picture.image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .scaleEffect(scale)
                    .offset(position(in: proxy.size, scale: scale, translation: drag))
                    .contentShape(Rectangle())
                    .gesture(MagnifyGesture()
                        .updating($pinch) { value, state, _ in state = value.magnification }
                        .onEnded { value in
                            zoom = limitedZoom(zoom * value.magnification)
                            offset = position(in: proxy.size, scale: zoom, translation: .zero)
                        })
                    .simultaneousGesture(DragGesture()
                        .updating($drag) { value, state, _ in state = value.translation }
                        .onEnded { value in
                            offset = position(in: proxy.size, scale: zoom, translation: value.translation)
                        })
                    .onTapGesture(count: 2) {
                        zoom = zoom == 1 ? 2 : 1
                        offset = .zero
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Weather station webcam")
                    .accessibilityValue(Text(scale, format: .percent.precision(.fractionLength(0))))
                    .accessibilityIdentifier("cameraImage")
            }
            .clipped()
            .background(.black)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .accessibilityIdentifier("closeCamera")
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Reset zoom", systemImage: "arrow.counterclockwise") {
                        zoom = 1
                        offset = .zero
                    }
                    .disabled(zoom == 1)
                    .accessibilityIdentifier("resetCamera")
                    ShareLink(item: picture, preview: SharePreview("Weather station webcam",
                        image: Image(decorative: picture.image, scale: 1))) {
                        Label("Share webcam image", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("shareCamera")
                }
            }
            .labelStyle(.iconOnly)
        }
    }

    private func limitedZoom(_ value: CGFloat) -> CGFloat {
        min(8, max(1, value))
    }

    private func position(in size: CGSize, scale: CGFloat, translation: CGSize) -> CGSize {
        // Only allow panning along axes where the fitted image exceeds the viewport.
        let width = CGFloat(picture.image.width)
        let height = CGFloat(picture.image.height)
        let fit = min(size.width / width, size.height / height) * scale
        let x = max(0, (width * fit - size.width) / 2)
        let y = max(0, (height * fit - size.height) / 2)
        return CGSize(width: min(x, max(-x, offset.width + translation.width)),
                      height: min(y, max(-y, offset.height + translation.height)))
    }
}
