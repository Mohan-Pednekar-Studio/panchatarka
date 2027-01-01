import SwiftUI
import PuzzleMechanics

/// Vai Lung Thlan: take the target number of seeds in the turns shown.
struct SeedCapturePracticeView: View {
    var body: some View {
        PracticeShell(family: .vaiLungThlan, levels: SeedCaptureGenerator.supportedDifficulties,
                      saveKey: SeedCapturePracticeState.saveKey,
                      howToPlay: ["Choose a pit in your row, the lower one. Its seeds drop one by one into the following pits, clockwise, in a single lap.",
                                  "If the last seed lands in an empty pit, you take it, and the seed in each pit behind it while each holds exactly one.",
                                  "Take the target within the turns shown, against every reply. \(PracticeFamily.vaiLungThlan.note) This is a modern solo practice from a position reachable by legal play, not a full game."],
                      generate: { SeedCapturePracticeState.generate(difficulty: $0, seed: $1) }) { game, turn in
            SeedCaptureBoard(game: game, turn: turn)
        }
    }
}

private struct SeedCaptureBoard: View {
    let game: SeedCapturePracticeState
    let turn: PracticeTurn

    var body: some View {
        VStack(spacing: 10) {
            Text("Opponent").font(.caption)
            row(Array(6...11))
            row([5, 4, 3, 2, 1, 0])
            Text("Your row").font(.caption)
        }
        .padding(12)
        .background(PanchaWood.fill.gradient, in: RoundedRectangle(cornerRadius: 18))
        .foregroundStyle(Color.black)
    }

    private func row(_ pits: [Int]) -> some View {
        HStack(spacing: 6) {
            ForEach(pits, id: \.self) { pit in
                pitButton(pit)
            }
        }
    }

    private func pitButton(_ pit: Int) -> some View {
        let count = game.session.seeds[pit]
        let legal = game.session.legal.contains(pit)
        let name = pit < 6 ? "Your pit \(pit + 1)" : "Opponent pit \(pit - 5)"
        return Button { turn.play(.sow(pit: pit)) } label: {
            Text("\(count)")
                .font(.title3.bold().monospacedDigit())
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(PanchaWood.empty, in: Capsule())
                .overlay(Capsule().strokeBorder(legal ? PanchaWood.mine : PanchaWood.line, lineWidth: legal ? 3 : 1))
        }
        .buttonStyle(.plain)
        .disabled(turn.busy || !legal)
        .accessibilityLabel("\(name), \(count) seeds")
    }
}
