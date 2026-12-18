import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "cloud.sun.fill")
                .symbolRenderingMode(.multicolor)
                .font(.largeTitle)
                .accessibilityHidden(true)

            Text("Tartu Weather")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)

            if let stationURL = URL(string: "https://meteo.physic.ut.ee/") {
                Link(destination: stationURL) {
                    Label("University of Tartu Weather Station", systemImage: "arrow.up.right.square")
                }
                .accessibilityIdentifier("weatherStationLink")
            }
        }
        .multilineTextAlignment(.center)
        .padding()
    }
}

#Preview {
    ContentView()
}
