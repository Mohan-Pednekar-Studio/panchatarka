import SwiftUI
import PuzzleMechanics

/// Shared native polish: press feedback, puzzle headings, difficulty chips
/// and the solved moment. Presentation only; no game or save state.
struct PanchaPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

struct PanchaPuzzleHeader: View {
    let family: PracticeFamily
    var title: String? = nil
    var subtitle: String? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = PanchaPalette(scheme)
        VStack(spacing: 4) {
            Image(systemName: family.symbol)
                .font(.title2)
                .foregroundStyle(palette.ink)
                .frame(width: 76, height: 52)
                .background(palette.tint, in: BanyanLeaf())
                .overlay { BanyanLeaf().strokeBorder(palette.accent, lineWidth: 1.5) }
                .accessibilityHidden(true)
            Text(title ?? family.name)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(family.regionalName).font(.headline).foregroundStyle(palette.gold)
            Text(subtitle ?? family.description).font(.subheadline).foregroundStyle(palette.muted)
        }
        .multilineTextAlignment(.center)
    }
}

struct PanchaDifficultyBar: View {
    private let levels: [Difficulty]
    private let selected: Difficulty
    private let disabled: Bool
    private let choose: (Difficulty) -> Void
    @Environment(\.colorScheme) private var scheme

    init<Levels: Sequence>(levels: Levels, selected: Difficulty, disabled: Bool,
                           choose: @escaping (Difficulty) -> Void) where Levels.Element == Difficulty {
        self.levels = Array(levels)
        self.selected = selected
        self.disabled = disabled
        self.choose = choose
    }

    var body: some View {
        let palette = PanchaPalette(scheme)
        HStack(spacing: 4) {
            ForEach(levels) { level in
                let active = level == selected
                Button { choose(level) } label: {
                    Text(Self.title(level))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(active ? palette.accent : Color.clear, in: Capsule())
                        .foregroundStyle(active ? palette.surface : palette.ink)
                        .contentShape(Capsule())
                }
                .buttonStyle(PanchaPressStyle())
                .accessibilityAddTraits(active ? [.isSelected] : [])
                .disabled(disabled)
            }
        }
        .padding(4)
        .background(palette.tint, in: Capsule())
        .opacity(disabled ? 0.6 : 1)
    }

    private static func title(_ level: Difficulty) -> String {
        switch level {
        case .beginner: "Beginner"
        case .easy: "Easy"
        case .medium: "Medium"
        case .hard: "Hard"
        case .expert: "Expert"
        }
    }
}

struct PanchaSolvedCard: View {
    @State private var shown = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = PanchaPalette(scheme)
        VStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44))
                .foregroundStyle(palette.gold)
                .scaleEffect(shown || reduceMotion ? 1 : 0.4)
                .accessibilityHidden(true)
            Text("Solved!").font(.system(.title2, design: .serif).weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(palette.tint, in: RoundedRectangle(cornerRadius: 16))
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.55)) {
                shown = true
            }
        }
    }
}

extension View {
    /// Buzz only when a board on screen turns solved, not when a solved
    /// board is reopened (the previous value is then nil).
    func panchaSolvedFeedback(_ solved: Bool?) -> some View {
        sensoryFeedback(trigger: solved) { old, new in
            old == false && new == true ? .success : nil
        }
    }
}
