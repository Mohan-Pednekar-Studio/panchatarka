import SwiftUI

@main
struct PanchaTarkaApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 12) {
                Text("PanchaTarka").font(.largeTitle.bold())
                Text("पंचतर्क").font(.title)
                Text("Development scaffold").font(.footnote).foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
