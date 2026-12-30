import SwiftUI

@main
struct PanchaTarkaApp: App {
    var body: some Scene {
        WindowGroup {
            // Keep the same simple internal preview at ordinary sizes, but let
            // larger text and short landscape windows scroll instead of clip.
            ViewThatFits(in: .vertical) {
                PreviewContent()
                    .fixedSize(horizontal: false, vertical: true)
                ScrollView {
                    PreviewContent()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct PreviewContent: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("PanchaTarka")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            Text("पंचतर्क")
                .font(.title)
            Text("Development preview. Puzzles are not available yet.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding()
    }
}
