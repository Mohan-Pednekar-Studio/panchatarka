import SwiftUI
import PuzzleMechanics

private enum DailySurfaceFailure: Error, Equatable { case unavailable, expired }

@MainActor final class DailyHubModel: ObservableObject {
    enum Phase {
        case loading
        case ready(DailyPresentation)
        case unavailable(String)
    }

    static let bands: [Difficulty] = [.beginner, .easy, .medium]
    @Published private(set) var band: Difficulty = .beginner
    @Published private(set) var phase: Phase = .loading
    @Published private(set) var initialRefreshFinished = false
    private var serviceTask: Task<LocalDailyCoordinator, Error>?
    private var newest: DailyPresentation?
    private let garden = DailyGardenStore.shared
    private var refreshID = UUID()

    private func service() async throws -> LocalDailyCoordinator {
        if let serviceTask { return try await serviceTask.value }
        let task = Task.detached(priority: .userInitiated) {
            let parent = try FileManager.default.url(for: .applicationSupportDirectory,
                                                      in: .userDomainMask,
                                                      appropriateFor: nil, create: true)
            return try LocalDailyCoordinator(parentDirectory: parent, clock: { Date() })
        }
        serviceTask = task
        do { return try await task.value }
        catch { serviceTask = nil; throw error }
    }

    private func validate(_ ready: LocalDailyReadySession) async throws -> DailyPresentation {
        // Restore all five actual typed boards off MainActor. Receipt replay,
        // especially numeric qualification, is not visual layout work.
        guard let presentation = await Task.detached(priority: .userInitiated, operation: {
            DailyPresentation(ready)
        }).value else { throw DailySurfaceFailure.unavailable }
        try checkCurrent(presentation)
        return presentation
    }

    private func checkCurrent(_ presentation: DailyPresentation) throws {
        let admitted = presentation.session.token.admission
        guard LocalDailyCalendar(timeZoneID: admitted.day.timeZoneID)?.day(at: Date()) == admitted.day
        else { throw DailySurfaceFailure.expired }
    }

    private func publish(_ presentation: DailyPresentation) throws {
        try checkCurrent(presentation)
        let ready = presentation.session
        if ready.completedCount == ready.boards.count {
            garden.finish(ready.token.admission.difficulty, on: ready.token.admission.day)
        }
        guard band == ready.token.admission.difficulty else { return }
        if let newest, newest.session.token.admission == ready.token.admission,
           newest.session.token.revision > ready.token.revision {
            try checkCurrent(newest)
            phase = .ready(newest)
            return
        }
        newest = presentation
        phase = .ready(presentation)
    }

    func selectBand(_ next: Difficulty) {
        guard Self.bands.contains(next), next != band else { return }
        // Never leave a tappable leaf from the previous band while the new
        // task starts. The existing task(id:) still owns preparation.
        phase = .loading
        band = next
    }

    func refresh() async {
        let id = UUID(), requested = band
        refreshID = id
        phase = .loading
        do {
            let coordinator = try await service()
            let ready = try await coordinator.openDay(proposedZoneID: TimeZone.current.identifier,
                                                      difficulty: requested)
            let presentation = try await validate(ready)
            guard !Task.isCancelled, refreshID == id, band == requested else { return }
            try publish(presentation)
            if case .ready = phase { initialRefreshFinished = true }
        } catch {
            guard !Task.isCancelled, refreshID == id, band == requested else { return }
            phase = .unavailable(Self.message(error))
            initialRefreshFinished = true
        }
    }

    var secondsUntilRollover: Double? {
        guard case .ready(let presentation) = phase,
              let zone = TimeZone(identifier: presentation.session.token.admission.day.timeZoneID) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = Date()
        guard let end = calendar.dateInterval(of: .day, for: now)?.end else { return nil }
        return max(1, end.timeIntervalSince(now) + 0.25)
    }

    func open(slot: LocalDailySlot) async throws -> LocalDailyBoardAdapter {
        let coordinator = try await service()
        let ready = try await coordinator.openDay(proposedZoneID: TimeZone.current.identifier,
                                                  difficulty: slot.difficulty)
        guard ready.token.admission.day == slot.day else { throw DailySurfaceFailure.expired }
        let presentation = try await validate(ready)
        guard let adapter = presentation.adapters.first(where: { $0.slot == slot }) else { throw DailySurfaceFailure.unavailable }
        try publish(presentation)
        return adapter
    }

    func record(_ candidate: LocalDailyCandidate) async throws -> LocalDailyCoordinator.RecordResult {
        let coordinator = try await service()
        let result = try await coordinator.record(candidate.board, from: candidate.baseToken)
        switch result {
        case .saved(let ready), .unchanged(let ready), .conflict(let ready):
            let presentation = try await validate(ready)
            try publish(presentation)
        }
        return result
    }

    static func expired(_ error: Error) -> Bool {
        (error as? DailySurfaceFailure) == .expired ||
        (error as? LocalDailyCoordinator.Failure) == .dayRolledOver
    }

    static func message(_ error: Error) -> String {
        if expired(error) { return "A new day has begun. Return to Today." }
        if let failure = error as? LocalDailyCoordinator.Failure {
            switch failure {
            case .invalidBoard: return "That move is not available."
            case .unsupportedBand: return "No daily set at this difficulty."
            case .generationUnavailable: return "Today’s puzzles could not be prepared."
            case .corruptProfile, .corruptRecord: return "The saved daily could not be opened."
            default: return "Daily progress is unavailable. Try again."
            }
        }
        return "Daily progress is unavailable. Try again."
    }
}

/// One Today selector feeds the same model whether it occupies the page
/// fallback or the system's native bottom accessory.
@MainActor struct DailyDifficultyPicker: View {
    @ObservedObject var model: DailyHubModel
    var compactOnly = false

    var body: some View {
        PanchaDifficultyBar(levels: DailyHubModel.bands, selected: model.band,
                            disabled: false, compactOnly: compactOnly) { model.selectBand($0) }
    }
}

@MainActor private struct DailyDifficultyAccessory: View {
    @ObservedObject var model: DailyHubModel
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        // The contracted inline accessory is a single 44-point-target menu.
        // An undefined placement uses that same compact, safe presentation.
        DailyDifficultyPicker(model: model, compactOnly: placement != .expanded)
    }
}

@MainActor struct DailyDifficultyAccessoryModifier: ViewModifier {
    @ObservedObject var model: DailyHubModel
    let enabled: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: enabled) {
                DailyDifficultyAccessory(model: model)
            }
        } else {
            content
        }
    }
}

/// Keeps one measured heading and one existing body (including the adaptive
/// split) mounted. We give the body the same width it had in the natural
/// stack; only its vertical position can change when there is spare room.
private struct DailyTodayLayout: Layout {
    let viewportHeight: CGFloat

    private func width(for proposal: ProposedViewSize, subviews: Subviews) -> CGFloat {
        if let width = proposal.width, width.isFinite { return width }
        return subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
    }

    private func metrics(width: CGFloat, viewport: CGFloat, subviews: Subviews) -> PanchaTodayBalance {
        let child = ProposedViewSize(width: width, height: nil)
        return PanchaTodayBalance(viewport: Double(viewport),
                                  header: Double(subviews[0].sizeThatFits(child).height),
                                  body: Double(subviews[1].sizeThatFits(child).height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let availableWidth = width(for: proposal, subviews: subviews)
        let plan = metrics(width: availableWidth, viewport: viewportHeight, subviews: subviews)
        return CGSize(width: availableWidth, height: CGFloat(plan.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let plan = metrics(width: bounds.width, viewport: min(viewportHeight, bounds.height), subviews: subviews)
        let child = ProposedViewSize(width: bounds.width, height: nil)
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: child)
        subviews[1].place(at: CGPoint(x: bounds.minX, y: bounds.minY + CGFloat(plan.bodyOffset)),
                          anchor: .topLeading, proposal: child)
    }
}

private struct DailyTodayBalancedContent<Heading: View, BodyContent: View>: View {
    let balancesViewport: Bool
    let heading: Heading
    let bodyContent: BodyContent
    @Environment(\.panchaViewportHeight) private var viewportHeight
    @Environment(\.panchaWindow) private var window

    init(balancesViewport: Bool, @ViewBuilder heading: () -> Heading,
         @ViewBuilder content: () -> BodyContent) {
        self.balancesViewport = balancesViewport
        self.heading = heading()
        self.bodyContent = content()
    }

    var body: some View {
        let layout = balancesViewport && !window.wide
            ? AnyLayout(DailyTodayLayout(viewportHeight: viewportHeight))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
        layout {
            heading
            bodyContent
        }
    }
}

@MainActor struct DailyTodayView: View {
    @ObservedObject var model: DailyHubModel
    let showCollection: () -> Void
    let showsPageDifficulty: Bool
    @ObservedObject private var garden = DailyGardenStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme
    @Environment(\.panchaLaunchDestination) private var launchDestination
    @Environment(\.panchaLaunchTreeHidden) private var launchHidden
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        PracticePage(verticalPadding: 4, adapts: true, measuresViewport: !showsPageDifficulty) {
            DailyTodayBalancedContent(balancesViewport: !showsPageDifficulty) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 8) {
                        PanchaBrandTitle(compact: true).environment(\.panchaLaunchLanding, true).frame(maxWidth: .infinity)
                        PanchaSettingsGear()
                    }
                    if showsPageDifficulty {
                        DailyDifficultyPicker(model: model)
                    }
                }
            } content: {
                PanchaSplit(landscapeOnly: false, spacing: 8) {
                    dailyContent
                } second: {
                    Button(action: showCollection) {
                        HStack {
                            Label("Practice puzzles", systemImage: "books.vertical").font(.headline)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                        }
                        .padding(12).frame(minHeight: 52)
                        .background(palette.tint, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }.buttonStyle(PanchaPressStyle())
                    .accessibilityHint("Opens the separate local practice collection")
                    PanchaRemoveAdsRow()
                }
            }
        }
        .task(id: model.band) {
            let band = model.band
            await model.refresh()
            while !Task.isCancelled && model.band == band {
                // Check the pinned midnight, and at least once a minute
                // while visible to handle local clock changes/resume.
                let delay = min(model.secondsUntilRollover ?? 60, 60)
                do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
                catch { return }
                guard !Task.isCancelled, model.band == band else { return }
                if case .ready(let p) = model.phase,
                   LocalDailyCalendar(timeZoneID: p.session.token.admission.day.timeZoneID)?.day(at: Date()) != p.session.token.admission.day {
                    await model.refresh()
                }
            }
        }
        .onChange(of: scenePhase) { _, active in
            if active == .active { Task { await model.refresh() } }
        }
    }

    @ViewBuilder private var dailyContent: some View {
        switch model.phase {
        case .loading:
            ProgressView("Preparing daily puzzles…").frame(maxWidth: .infinity).padding(.vertical, 24)
        case .unavailable(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text(message).font(.subheadline)
                Button("Retry") { Task { await model.refresh() } }
                    .buttonStyle(.borderedProminent).frame(minHeight: 44)
            }.frame(maxWidth: .infinity, alignment: .leading)
        case .ready(let presentation):
            if typeSize.isAccessibilitySize {
                dailyList(presentation)
            } else {
                ViewThatFits(in: .horizontal) {
                    banyan(presentation).frame(minWidth: 280)
                    dailyList(presentation)
                }
            }
            DailyGardenCard(garden: garden.garden, level: presentation.session.token.admission.difficulty,
                            day: presentation.session.token.admission.day)
        }
    }

    private func dailyList(_ p: DailyPresentation) -> some View {
        VStack(spacing: 8) {
            ForEach(p.session.boards, id: \.slot) { board in
                NavigationLink(value: board.slot) {
                    HStack {
                        Image(systemName: board.slot.family.symbol).frame(width: 44, height: 44)
                        Text(board.slot.family.name).font(.headline)
                        Spacer(minLength: 4)
                        Image(systemName: p.completed.contains(board.slot) ? "checkmark.seal.fill" : "chevron.right")
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                .accessibilityLabel(label(board, p))
                Divider()
            }
            progress(p)
        }
    }

    private func banyan(_ p: DailyPresentation) -> some View {
        let boards = p.session.boards
        return VStack(spacing: 8) {
            leaf(boards[0], p)
            HStack(alignment: .top, spacing: 28) { leaf(boards[1], p); leaf(boards[2], p) }
            HStack(alignment: .top, spacing: 32) { leaf(boards[3], p); leaf(boards[4], p) }
            progress(p).padding(.bottom, 8)
        }
        .padding(.top, 4)
        .background {
            BanyanGrowth(palette: palette, summary: garden.garden.summary(
                today: DailyGarden.number(p.session.token.admission.day)))
                .accessibilityHidden(true)
        }
        .background {
            BanyanArtwork(palette: palette)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                    if PanchaLaunchLayout.isValid(frame) { launchDestination?.tree = frame }
                }
                .onDisappear { launchDestination?.tree = .null }
                .opacity(launchHidden ? 0 : 1)
                .accessibilityHidden(true)
        }
    }

    private func progress(_ p: DailyPresentation) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(p.session.boards.indices, id: \.self) { i in
                    Capsule()
                        .fill(i < p.session.completedCount ? palette.gold : palette.line)
                        .frame(width: 22, height: 6)
                }
            }
            .accessibilityHidden(true)
            Text("\(p.session.completedCount) / \(p.session.boards.count) solved")
                .font(.subheadline.weight(.semibold)).monospacedDigit()
                .foregroundStyle(palette.gold)
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
    }

    private func leaf(_ board: LocalDailyBoard, _ p: DailyPresentation) -> some View {
        let done = p.completed.contains(board.slot)
        return NavigationLink(value: board.slot) {
            VStack(spacing: 6) {
                Image(systemName: board.slot.family.symbol)
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(done ? palette.surface : palette.ink)
                    .frame(width: 76, height: 58)
                    .background(done ? palette.accent : palette.surface, in: BanyanLeaf())
                    .overlay { BanyanLeaf().strokeBorder(palette.accent, lineWidth: 1.5) }
                    .overlay(alignment: .topTrailing) {
                        if done {
                            Image(systemName: "checkmark.seal.fill").foregroundStyle(palette.accent)
                                .padding(3).background(palette.surface, in: Circle())
                        }
                    }
                Text(board.slot.family.name).font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center).padding(4)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 7))
            }.frame(maxWidth: 152, minHeight: 44)
        }.buttonStyle(PanchaPressStyle()).accessibilityLabel(label(board, p))
    }

    private func label(_ board: LocalDailyBoard, _ p: DailyPresentation) -> String {
        board.slot.family.name + ", " + (p.completed.contains(board.slot) ? "solved" : "not solved")
    }
}

@MainActor struct DailyBoardScreen: View {
    let slot: LocalDailySlot
    @ObservedObject var model: DailyHubModel
    @State private var adapter: LocalDailyBoardAdapter?
    @State private var busy = false
    @State private var expired = false
    @State private var requiresReload = false
    @State private var note: String?
    @State private var rules = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var garden = DailyGardenStore.shared

    private var setFinished: Bool {
        garden.garden.isFinished(slot.difficulty, on: DailyGarden.number(slot.day))
    }

    /// What finishing earned, or how close the set is.
    private var solvedDetail: String? {
        if setFinished {
            let streak = garden.garden.summary(today: DailyGarden.number(slot.day)).streak
            let days = streak == 1 ? "Your streak has started." : "\(streak) days in a row."
            guard DailyGardenStore.paysInLeaves else { return days }
            return "+\(DailyGarden.setLeaves) Leaves. " + days
        }
        guard case .ready(let p) = model.phase, p.session.token.admission.difficulty == slot.difficulty,
              p.session.token.admission.day == slot.day else { return nil }
        let left = p.session.boards.count - p.session.completedCount
        return left == 1 ? "Just 1 left to finish today’s five." : "\(left) left to finish today’s five."
    }

    var body: some View {
        PracticePage(adapts: true) {
            VStack(spacing: 14) {
                PanchaPuzzleHeader(family: slot.family, subtitle: "Daily", level: slot.difficulty) {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { rules = true }
                }
                if let adapter {
                    playArea(adapter)
                } else if busy {
                    ProgressView("Opening daily puzzle…")
                }
                if busy && adapter != nil { ProgressView("Saving…") }
                if let note { Text(note).font(.subheadline).multilineTextAlignment(.center) }
                if expired { Button("Return to Today") { dismiss() }.frame(minHeight: 44) }
                else if !busy && (requiresReload || (adapter == nil && note != nil)) { Button("Reload puzzle") { Task { await load() } }.frame(minHeight: 44) }
            }
        }
        .toolbar {
            if let adapter, PanchaHintTool.isAvailable {
                ToolbarItem(placement: .topBarTrailing) {
                    PanchaHintTool(next: { self.adapter?.state.hint }, apply: performHint)
                        .disabled(adapter.isComplete || busy || expired || requiresReload)
                }
            }
        }
        .panchaSolvedFeedback(adapter?.isComplete)
        .task(id: slot) {
            await load()
            while !Task.isCancelled && !expired {
                let delay = pinnedDayCheckDelay
                do { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
                catch { return }
                if expireIfNeeded() { await model.refresh(); return }
            }
        }
        .onChange(of: scenePhase) { _, active in
            if active == .active {
                Task { @MainActor in
                    if expireIfNeeded() { await model.refresh() }
                    else if !busy { await load() }
                }
            }
        }
        .panchaFirstRules(slot.family, isPresented: $rules)
        .sheet(isPresented: $rules) {
            NavigationStack {
                ScrollView { Text(slot.family.boardRules).padding(20) }
                    .navigationTitle("How to play")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { rules = false } } }
            }.presentationDetents([.medium, .large])
        }
    }

    private func playArea(_ adapter: LocalDailyBoardAdapter) -> some View {
        PanchaSplit(spacing: 14) {
            DailyBoardRenderer(state: adapter.state, revision: adapter.token.revision,
                               notesKey: "panchatarka.daily.notes.\(slot.family.rawValue).\(slot.difficulty.rawValue)",
                               notesBoard: "\(slot.day.year)-\(slot.day.month)-\(slot.day.day)-\(slot.requestedSeed)",
                               disabled: busy || expired || requiresReload, nativeCheckToolbar: true,
                               perform: { perform($0) })
        } second: {
            if adapter.isComplete {
                PanchaSolvedCard(title: setFinished ? "All five solved!" : "Solved!", detail: solvedDetail,
                                 nextTitle: "Back to Today", next: { dismiss() })
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { perform(.undo) }
                    .disabled(!adapter.canUndo || busy || expired || requiresReload)
            }
        }
    }

    /// Read the pinned civil day, never a fresh device-selected zone.
    private var pinnedDayCheckDelay: Double {
        guard let zone = TimeZone(identifier: slot.day.timeZoneID) else { return 1 }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = Date()
        guard let end = calendar.dateInterval(of: .day, for: now)?.end else { return 1 }
        return min(60, max(0.1, end.timeIntervalSince(now) + 0.1))
    }

    @discardableResult
    private func expireIfNeeded() -> Bool {
        guard LocalDailyCalendar(timeZoneID: slot.day.timeZoneID)?.day(at: Date()) == slot.day else {
            expired = true
            requiresReload = true
            note = "A new day has begun. Return to Today."
            return true
        }
        return expired
    }

    private func load() async {
        guard !busy else { return }
        if expireIfNeeded() { await model.refresh(); return }
        busy = true; note = nil
        defer { busy = false }
        do {
            let opened = try await model.open(slot: slot)
            guard !expireIfNeeded() else { return }
            adapter = opened; requiresReload = false
        }
        catch { expired = DailyHubModel.expired(error); requiresReload = true; note = DailyHubModel.message(error) }
    }

    /// Returning from a full-screen video reloads the board, and `perform`
    /// ignores moves while busy, so wait rather than lose a hint. A move that
    /// still does not land (save failed, day rolled over) costs nothing.
    private func performHint(_ move: LocalDailyMove) {
        Task { @MainActor in
            while busy { try? await Task.sleep(for: .milliseconds(50)) }
            let before = adapter?.board
            perform(move, feel: false) // The hint tool already played its cue.
            while busy { try? await Task.sleep(for: .milliseconds(50)) }
            if adapter?.board == before { HintWallet.shared.refundHint() }
        }
    }

    private func perform(_ move: LocalDailyMove, feel: Bool = true) {
        guard !busy, !expireIfNeeded(), !requiresReload, let original = adapter else { return }
        busy = true; note = nil
        Task { @MainActor in
            defer { busy = false }
            guard let candidate = await Task.detached(priority: .userInitiated, operation: {
                original.candidate(move)
            }).value else { note = "That move is not available."; return }
            guard !expireIfNeeded() else { await model.refresh(); return }
            do {
                let result = try await model.record(candidate)
                let adoption = await Task.detached(priority: .userInitiated) {
                    original.reconcile(candidate, with: result)
                }.value
                guard !expireIfNeeded() else { await model.refresh(); return }
                switch adoption {
                case .kept(let committed, _):
                    if feel { PanchaFeel.playLanded(move) }
                    if reduceMotion { adapter = committed }
                    else { withAnimation(.easeInOut(duration: 0.22)) { adapter = committed } }
                case .reloaded(let current):
                    adapter = current; note = "Saved board reloaded."
                case .unavailable:
                    expired = true; note = "This daily board is no longer available."
                    await model.refresh()
                }
            } catch {
                expired = DailyHubModel.expired(error)
                requiresReload = true
                note = DailyHubModel.message(error)
                if expired { await model.refresh() }
                // Keep the last committed board. Retry via actual reopen.
            }
        }
    }
}

extension PracticeFamily {
    /// Rules for the shared daily and friend-challenge boards.
    var boardRules: String {
        switch self {
        case .magic: "Use every number once. Each row, column and diagonal must total the same target."
        case .pandiagonal: "Use each number from 1 to 16 exactly once. Each row, column and wrapping diagonal must total 34."
        case .hunt: "Move a tiger along a line to an empty neighboring point. To capture a goat, jump over it to an empty point on the same straight line. The defender automatically makes a legal goat move."
        case .loop: "Connect every dot in one connected pattern without a cycle. A clue gives the number of joins touching that dot. Tap a gap to cycle joined, separated, or unknown. Complete the boundary to form one closed loop."
        case .knight: "Use each number once. Consecutive numbers must be a knight’s move apart. The last and first need not connect."
        case .relay: "Choose a nonempty pit in your row. Drop each seed into the next pit along the ring, continuing on the opposite row. After the last seed, lift the seeds in the following pit and relay again. If that pit is empty, collect the seeds in the pit after it and end your turn."
        case .mill: "Place a stone on an empty intersection and form three stones along a single marked side or connecting spoke. The opponent responds and may capture. Diagonal lines do not count."
        case .meru: "Each stone is the sum of the two stones below it."
        case .pretwa, .dashGuti, .terhuchu: "Leap over a neighbouring stone to capture it."
        case .baghBandi: "Move the goats until neither tiger can move."
        case .vaiLungThlan: "Sow a pit to capture seeds."
        case .chakravyuha: "Find the way to the centre."
        }
    }
}
