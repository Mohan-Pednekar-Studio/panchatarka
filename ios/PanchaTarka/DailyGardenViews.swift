import SwiftUI
import PuzzleMechanics

@MainActor final class DailyGardenStore: ObservableObject {
    static let shared = DailyGardenStore()
    private static let key = "panchatarka.daily.garden.v1"

    @Published private(set) var garden: DailyGarden

    private init() {
        garden = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(DailyGarden.self, from: $0) } ?? DailyGarden()
    }

    /// Buyers get hints free, so a Leaf reward means nothing to them.
    static var paysInLeaves: Bool { PanchaAds.enabled && RemoveAdsStore.shared.status != .owned }

    /// Safe to call on every read of a finished set: it pays once.
    func finish(_ level: Difficulty, on day: LocalDailyDay) {
        var next = garden
        let leaves = next.finish(level, on: DailyGarden.number(day))
        guard leaves > 0, let data = try? JSONEncoder().encode(next) else { return }
        garden = next
        UserDefaults.standard.set(data, forKey: Self.key)
        HintWallet.shared.earn(leaves)
    }
}

/// The streak and what today's five are worth, above the banyan.
struct DailyGardenCard: View {
    let garden: DailyGarden
    let level: Difficulty
    let day: LocalDailyDay
    @ObservedObject private var store = RemoveAdsStore.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = PanchaPalette(scheme)
        let number = DailyGarden.number(day)
        let summary = garden.summary(today: number)
        VStack(alignment: .leading, spacing: 5) {
            Label(headline(summary), systemImage: summary.todayDone ? "flame.fill" : "flame")
                .font(.headline).foregroundStyle(palette.gold)
            Text(garden.goal(level, on: number, leaves: DailyGardenStore.paysInLeaves))
                .font(.subheadline)
            Text(growth(summary)).font(.caption).foregroundStyle(palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(12)
        .background(palette.tint, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func headline(_ s: DailyGarden.Summary) -> String {
        s.streak == 0 ? "No streak yet" : s.streak == 1 ? "1 day in a row" : "\(s.streak) days in a row"
    }

    private func growth(_ s: DailyGarden.Summary) -> String {
        var parts = [s.roots == 1 ? "1 root" : "\(s.roots) roots",
                     s.fruits == 1 ? "1 fruit" : "\(s.fruits) fruits",
                     s.daysToRoot == 1 ? "next root in 1 day" : "next root in \(s.daysToRoot) days"]
        if s.restDays > 0 { parts.append(s.restDays == 1 ? "1 rest day saved" : "\(s.restDays) rest days saved") }
        return parts.joined(separator: " · ")
    }
}

/// What the player has grown, drawn over the banyan: a hanging root per finished
/// week and a fruit per day with all three levels. Counts are in the card's text.
struct BanyanGrowth: View {
    let palette: PanchaPalette
    let summary: DailyGarden.Summary

    var body: some View {
        Canvas { context, size in
            let wood = palette.dark ? Color(red: 0.58, green: 0.42, blue: 0.27) : Color(red: 0.56, green: 0.41, blue: 0.25)
            let fruit = Color(red: 0.75, green: 0.33, blue: 0.20)
            let rootSpots: [CGFloat] = [0.20, 0.80, 0.35, 0.65, 0.06, 0.94, 0.42, 0.58, 0.16, 0.84, 0.31, 0.69]
            for x in rootSpots.prefix(summary.roots) {
                var path = Path()
                path.move(to: CGPoint(x: x * size.width, y: 0.62 * size.height))
                path.addQuadCurve(to: CGPoint(x: x * size.width, y: 0.97 * size.height),
                                  control: CGPoint(x: (x + 0.02) * size.width, y: 0.80 * size.height))
                context.stroke(path, with: .color(wood), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            let fruitSpots: [(CGFloat, CGFloat)] = [
                (0.36, 0.08), (0.65, 0.10), (0.10, 0.30), (0.90, 0.29), (0.30, 0.20),
                (0.72, 0.24), (0.06, 0.52), (0.94, 0.51), (0.40, 0.31), (0.60, 0.33),
                (0.16, 0.24), (0.84, 0.44), (0.38, 0.55), (0.62, 0.56), (0.50, 0.04)
            ]
            for (x, y) in fruitSpots.prefix(summary.fruits) {
                context.fill(Path(ellipseIn: CGRect(x: x * size.width - 5, y: y * size.height - 5,
                                                    width: 10, height: 10)), with: .color(fruit))
            }
        }
    }
}
