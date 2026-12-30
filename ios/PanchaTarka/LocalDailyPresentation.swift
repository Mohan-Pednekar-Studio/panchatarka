/// Only an actual replayable five-slot session may become presentation state.
struct DailyPresentation: Sendable {
    let session: LocalDailyReadySession
    let completed: Set<LocalDailySlot>
    let adapters: [LocalDailyBoardAdapter]

    init?(_ session: LocalDailyReadySession) {
        guard session.boards.count == LocalDailyPlan.puzzleCount else { return nil }
        let adapters = session.boards.compactMap { LocalDailyBoardAdapter.restore(session, slot: $0.slot) }
        guard adapters.count == LocalDailyPlan.puzzleCount else { return nil }
        let completed = Set(adapters.filter(\.isComplete).map(\.slot))
        guard completed.count == session.completedCount else { return nil }
        self.session = session
        self.completed = completed
        self.adapters = adapters
    }
}

