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
        let entries: [Int?]
        let solved: Bool
        /// Restart changes the moves without being one.
        let restarts: Int
        let hints: Int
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
                } else if old.puzzle == new.puzzle {
                    if old.restarts != new.restarts {
                        clock.forgetLatest()
                    } else if old.moves != new.moves {
                        clock.move(from: old.entries, to: new.entries,
                                   free: old.hints != new.hints, at: Date())
                    }
                }
                if new.solved { clock.finish(at: Date()) }
            }
            .onChange(of: clock) { _, value in
                if !value.puzzle.isEmpty { value.save(key: key) }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { stop() }
            }
            .onChange(of: covered) { _, isCovered in
                if isCovered { clock.pause(at: Date()) }
            }
            .onDisappear { stop() }
    }

    /// Pause and save at once, without waiting for the next view update.
    private func stop() {
        var stopped = clock
        stopped.pause(at: Date())
        if !stopped.puzzle.isEmpty { stopped.save(key: key) }
        clock = stopped
    }
}

extension View {
    /// Runs the clock for a practice screen: `moves` is whatever changes when
    /// the player plays, `entries` what Undo or Erase could take back, `covered` is true while something hides the board.
    func panchaClock<Moves: Equatable>(_ clock: Binding<PracticeClock>, family: PracticeFamily,
                                       puzzle: String?, moves: Moves, entries: [Int?], solved: Bool,
                                       restarts: Int, hints: Int = 0, covered: Bool) -> some View {
        modifier(PanchaClockKeeper(clock: clock, family: family,
                                   tick: .init(puzzle: puzzle, moves: moves, entries: entries, solved: solved,
                                               restarts: restarts, hints: hints),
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
