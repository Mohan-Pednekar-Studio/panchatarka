import SwiftUI

/// The time, which is also its own pause button.
struct PanchaClockBar: View {
    @Binding var clock: PracticeClock

    var body: some View {
        // A board solved before there was a clock has no time to show.
        if clock.started || !clock.finished { button }
    }

    private var button: some View {
        Button {
            PanchaFeel.play(.toggle)
            if clock.paused { clock.play(at: Date()) } else { clock.pause(at: Date()) }
        } label: {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Label(PracticeClock.text(clock.elapsed(at: context.date)),
                      systemImage: clock.paused ? "play.fill" : "pause.fill")
                    .monospacedDigit()
            }
            .frame(minHeight: 30)
        }
        .buttonStyle(.bordered)
        .disabled(!clock.started || clock.finished)
        .accessibilityHint(clock.paused ? "Resumes the puzzle" : "Pauses the puzzle")
    }
}

private struct PanchaClockKeeper<Moves: Equatable>: ViewModifier {
    struct Tick: Equatable {
        let puzzle: String?
        let moves: Moves
        let solved: Bool
    }

    @Binding var clock: PracticeClock
    let family: PracticeFamily
    let tick: Tick
    let covered: Bool
    @Environment(\.scenePhase) private var scenePhase

    private var key: String { "panchatarka.practice.clock.\(family.rawValue).v1" }

    func body(content: Content) -> some View {
        content
            .onChange(of: tick, initial: true) { old, new in
                guard let puzzle = new.puzzle else { return }
                if clock.puzzle != puzzle {
                    clock = .load(key: key, puzzle: puzzle)
                } else if old.puzzle == new.puzzle, old.moves != new.moves {
                    clock.play(at: Date())
                }
                if new.solved { clock.finish(at: Date()) }
            }
            .onChange(of: clock) { _, value in
                if !value.puzzle.isEmpty { value.save(key: key) }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { clock.pause(at: Date()) }
            }
            .onChange(of: covered) { _, isCovered in
                if isCovered { clock.pause(at: Date()) }
            }
            .onDisappear {
                clock.pause(at: Date())
                if !clock.puzzle.isEmpty { clock.save(key: key) }
            }
    }
}

extension View {
    /// Runs the clock for a practice screen: `moves` is whatever changes when
    /// the player plays, `covered` is true while something hides the board.
    func panchaClock<Moves: Equatable>(_ clock: Binding<PracticeClock>, family: PracticeFamily,
                                       puzzle: String?, moves: Moves, solved: Bool,
                                       covered: Bool) -> some View {
        modifier(PanchaClockKeeper(clock: clock, family: family,
                                   tick: .init(puzzle: puzzle, moves: moves, solved: solved),
                                   covered: covered))
    }

    /// A paused board stays hidden until the player resumes.
    func panchaPaused(_ clock: Binding<PracticeClock>) -> some View {
        let paused = clock.wrappedValue.paused
        return opacity(paused ? 0 : 1)
            .allowsHitTesting(!paused)
            .accessibilityHidden(paused)
            .overlay {
                if paused {
                    Button("Resume") {
                        PanchaFeel.play(.toggle)
                        clock.wrappedValue.play(at: Date())
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
    }
}
