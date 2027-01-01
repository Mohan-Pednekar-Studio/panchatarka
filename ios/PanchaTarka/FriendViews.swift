import CryptoKit
import GameKit
import PuzzleMechanics
import SwiftUI

/// The Friends card in the collection. Friendly play lives here, not in a
/// league or arena tab.
struct FriendsEntryRow: View {
    @State private var open = false
    @Environment(\.colorScheme) private var scheme
    private var center: FriendCenter { .shared }

    var body: some View {
        if FriendCenter.enabled {
            let palette = PanchaPalette(scheme)
            let waiting = center.items.filter(\.needsMe).count
            Button { open = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "person.2.fill")
                        .font(.title3).foregroundStyle(palette.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Friends").font(.headline)
                        Text(waiting == 0 ? "Challenge a Game Center friend"
                             : waiting == 1 ? "1 challenge waiting" : "\(waiting) challenges waiting")
                            .font(.subheadline).foregroundStyle(waiting == 0 ? palette.muted : palette.gold)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.forward").font(.caption.weight(.semibold))
                        .foregroundStyle(palette.muted).accessibilityHidden(true)
                }
                .padding(.vertical, 10).padding(.horizontal, 12)
                .background(palette.tint, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(PanchaPressStyle())
            .sheet(isPresented: $open) { FriendsView() }
        }
    }
}

extension View {
    /// Signs in at launch so challenges arrive, and opens Friends when a Game
    /// Center notification is tapped.
    func panchaFriends() -> some View { modifier(FriendsHost()) }
}

private struct FriendsHost: ViewModifier {
    @State private var open = false

    func body(content: Content) -> some View {
        content
            .task { FriendCenter.shared.authenticate() }
            .onChange(of: FriendCenter.shared.showRequested) { _, requested in
                guard requested else { return }
                FriendCenter.shared.showRequested = false
                // A Friends screen already on show has the fresh list.
                if FriendCenter.topViewController()?.presentingViewController == nil { open = true }
            }
            .sheet(isPresented: $open) { FriendsView() }
    }
}

/// One attempt to open: a new challenge to a friend, or an answer to one.
private enum FriendAttempt: Identifiable {
    case challenge(friend: String, name: String, family: PracticeFamily, difficulty: Difficulty, scope: SocialAccountScope)
    case reply(FriendCenter.Item)

    var id: String {
        switch self {
        case .challenge(let friend, _, _, _, _): "challenge-" + friend
        case .reply(let item): "reply-" + item.id
        }
    }
    var scope: SocialAccountScope {
        switch self {
        case .challenge(_, _, _, _, let scope): scope
        case .reply(let item): item.scope
        }
    }
    /// Only the account which started a run can reopen it. Hashed, so no
    /// player identifier is written to preferences.
    var saveKey: String {
        let input = "\(scope.identity.utf8.count):\(scope.identity)\(id)"
        let digest = SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
        return "panchatarka.friend.run.v1." + digest
    }
    var savedRun: FriendRun.Saved? {
        UserDefaults.standard.data(forKey: saveKey).flatMap { try? JSONDecoder().decode(FriendRun.Saved.self, from: $0) }
    }
}

private struct FriendPick: Identifiable {
    let id: String
    let name: String
}

@MainActor private struct FriendsView: View {
    private var center: FriendCenter { .shared }
    @State private var attempt: FriendAttempt?
    @State private var picking: FriendPick?
    @State private var chosen: FriendAttempt?
    @State private var note: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if !center.isSignedIn {
                    Section {
                        Text("Sign in to Game Center to play with friends.").font(.subheadline)
                        if center.signInScreen != nil {
                            Button("Sign in to Game Center") { center.presentSignIn() }
                        } else {
                            Text("If no sign-in appears, turn on Game Center in the Settings app.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } else if center.isRestricted {
                    Text("Playing with others is turned off for this Game Center account.").font(.subheadline)
                } else {
                    challengeSection
                    friendsSection
                    Section("Signed in as \(center.playerName)") {
                        Text("Friendly only: times are compared between the two of you, with no ranking or reward.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Friends")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .refreshable { await center.refresh() }
            .task {
                center.authenticate()
                center.presentSignIn()
                await center.loadFriends(asking: false)
                await center.refresh()
            }
            .onChange(of: center.accountRevision) { _, _ in
                attempt = nil; picking = nil; chosen = nil; note = nil
            }
            .sheet(item: $picking, onDismiss: { attempt = chosen; chosen = nil }) { friend in
                ChallengeSetup(name: friend.name) { family, difficulty in
                    if let scope = center.accountScope {
                        chosen = .challenge(friend: friend.id, name: friend.name, family: family,
                                            difficulty: difficulty, scope: scope)
                    }
                    picking = nil
                }
            }
            .fullScreenCover(item: $attempt) { FriendRunScreen(attempt: $0) }
        }
    }

    @ViewBuilder private var challengeSection: some View {
        Section("Challenges") {
            if center.loadFailed {
                Button("Couldn’t load challenges. Try again") { Task { await center.refresh() } }
            }
            if center.items.isEmpty && !center.loadFailed {
                Text("No challenges yet.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(center.items) { item in
                ChallengeRow(item: item) { attempt = .reply(item) }
                    .swipeActions {
                        Button(item.challenge.isFinished ? "Clear" : item.sentByMe ? "Withdraw" : "Decline",
                               role: .destructive) { Task { await center.remove(item) } }
                    }
            }
            if center.unreadable > 0 {
                Text("Some challenges need the same app version on both devices. Update PanchaTarka.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var friendsSection: some View {
        Section("Challenge a friend") {
            switch center.friendsAccess {
            case .notAsked:
                Button("Show my Game Center friends") { Task { await center.loadFriends(asking: true) } }
            case .refused:
                Text("Friends are hidden. Allow them for PanchaTarka in the Settings app.")
                    .font(.subheadline).foregroundStyle(.secondary)
            case .failed:
                Button("Couldn’t load friends. Try again") { Task { await center.loadFriends(asking: true) } }
            case .unknown:
                ProgressView()
            case .allowed:
                ForEach(center.friends, id: \.gamePlayerID) { friend in
                    Button { challenge(friend) } label: {
                        Label(friend.displayName, systemImage: "person.circle.fill")
                    }
                }
                if center.friends.isEmpty {
                    Text("No Game Center friends yet.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Button {
                note = center.addFriend() ? nil : "Couldn’t open the friend request. Add friends in Settings, under Game Center."
            } label: {
                Label("Add a friend", systemImage: "person.badge.plus")
            }
            if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
        }
    }

    /// An unsent run with this friend comes back first, so a puzzle cannot be
    /// swapped after it has been seen.
    private func challenge(_ friend: GKPlayer) {
        guard let scope = center.accountScope else { return }
        let probe = FriendAttempt.challenge(friend: friend.gamePlayerID, name: friend.displayName,
                                            family: .magic, difficulty: .beginner, scope: scope)
        if probe.savedRun != nil { attempt = probe }
        else { picking = FriendPick(id: friend.gamePlayerID, name: friend.displayName) }
    }
}

@MainActor private struct ChallengeRow: View {
    let item: FriendCenter.Item
    let play: () -> Void

    var body: some View {
        let identity = item.challenge.puzzle
        VStack(alignment: .leading, spacing: 4) {
            Text(item.sentByMe ? "To \(item.opponentName)" : "From \(item.opponentName)").font(.headline)
            Text("\(identity.family.name) · \(identity.difficulty.rawValue.capitalized)")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(status).font(.subheadline)
            if item.needsMe {
                Button("Play", action: play).buttonStyle(.borderedProminent)
            }
        }
    }

    private var status: String {
        let challenge = item.challenge
        let sender = describe(challenge.creatorResult)
        if let reply = challenge.responderResult {
            let mine = item.sentByMe ? sender : describe(reply)
            let theirs = item.sentByMe ? describe(reply) : sender
            let verdict = challenge.winner.map { $0 == item.scope.identity ? "You won" : "They won" } ?? "A tie"
            return "\(verdict). You: \(mine). Them: \(theirs)."
        }
        if item.withdrawn { return "Withdrawn." }
        let refused = item.game.participants.contains { $0.status == .declined || $0.matchOutcome == GKTurnBasedMatch.Outcome.quit }
        if refused || item.game.status == .ended { return "Declined or expired." }
        if item.sentByMe { return "Waiting for them. You: \(sender)." }
        return "Their time: \(sender)."
    }

    private func describe(_ result: FriendChallenge.Result) -> String {
        result.solved ? clock(result.seconds) : "not solved"
    }
}

private func clock(_ seconds: Int) -> String {
    Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
}

@MainActor private struct ChallengeSetup: View {
    let name: String
    let start: (PracticeFamily, Difficulty) -> Void
    @State private var family = PracticeFamily.magic
    @State private var difficulty = Difficulty.beginner
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Challenge \(name)") {
                    Picker("Puzzle", selection: $family) {
                        // Only families with a shared board can be sent.
                        ForEach(PracticeFamily.allCases.filter { !$0.dailySupported.isEmpty }) { Text($0.name).tag($0) }
                    }
                    Picker("Level", selection: $difficulty) {
                        ForEach(family.dailySupported, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                    }
                }
                Section {
                    Button("Choose this puzzle") { start(family, difficulty) }
                } footer: {
                    Text("You play first, without hints. Then your time goes to them.")
                }
            }
            .onChange(of: family) { _, new in
                if !new.dailySupported.contains(difficulty) { difficulty = new.dailySupported.first ?? .beginner }
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

@MainActor private struct FriendRunScreen: View {
    let attempt: FriendAttempt
    private var center: FriendCenter { .shared }
    @State private var run: FriendRun?
    @State private var preparing = false
    @State private var failed: String?
    @State private var sending = false
    @State private var sent = false
    @State private var confirmGiveUp = false
    @State private var rules = false
    @Environment(\.dismiss) private var dismiss

    private var family: PracticeFamily {
        if let run { return run.identity.family }
        switch attempt {
        case .challenge(_, _, let family, _, _): return family
        case .reply(let item): return item.challenge.puzzle.family
        }
    }
    private var difficulty: Difficulty {
        if let run { return run.identity.difficulty }
        switch attempt {
        case .challenge(_, _, _, let difficulty, _): return difficulty
        case .reply(let item): return item.challenge.puzzle.difficulty
        }
    }

    var body: some View {
        NavigationStack {
            PracticePage {
                VStack(spacing: 14) {
                    PanchaPuzzleHeader(family: family, subtitle: "Friend challenge", level: difficulty) {
                        PanchaHeaderTool(symbol: "questionmark", label: "How to play") { rules = true }
                    }
                    if let run {
                        if let result = run.result { finished(result) } else { board(run) }
                    } else if preparing {
                        ProgressView("Preparing the puzzle…")
                    } else {
                        startCard
                    }
                    if let failed { Text(failed).font(.subheadline).multilineTextAlignment(.center) }
                }
            }
            .panchaSolvedFeedback(run.map { $0.result?.solved == true })
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if run != nil && run?.result == nil {
                    ToolbarItem(placement: .confirmationAction) { Button("Give up") { confirmGiveUp = true } }
                }
            }
            .confirmationDialog("Give up?", isPresented: $confirmGiveUp, titleVisibility: .visible) {
                Button("Give up", role: .destructive) { giveUp() }
                Button("Keep playing", role: .cancel) {}
            } message: {
                Text("This attempt ends without a solve.")
            }
            .sheet(isPresented: $rules) {
                NavigationStack {
                    ScrollView { Text(family.boardRules).padding(20) }
                        .navigationTitle("How to play")
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { rules = false } } }
                }.presentationDetents([.medium, .large])
            }
            .onChange(of: center.accountRevision) { _, _ in dismiss() }
            .task { restore() }
        }
    }

    private var startCard: some View {
        VStack(spacing: 10) {
            Text("The timer starts with the puzzle and keeps running, even if you leave. No hints.")
                .font(.subheadline).multilineTextAlignment(.center)
            if case .reply(let item) = attempt {
                let theirs = item.challenge.creatorResult
                Text(theirs.solved ? "Time to beat: \(clock(theirs.seconds))" : "They didn’t solve it.")
                    .font(.headline.monospacedDigit())
            }
            Button("Start") { Task { await start() } }
                .buttonStyle(.borderedProminent).controlSize(.large)
        }
    }

    private func board(_ run: FriendRun) -> some View {
        VStack(spacing: 14) {
            TimelineView(.periodic(from: run.started, by: 1)) { context in
                Text(clock(run.elapsed(at: context.date)))
                    .font(.title3.monospacedDigit().weight(.semibold))
                    .accessibilityLabel("Time, \(clock(run.elapsed(at: context.date)))")
            }
            DailyBoardRenderer(state: run.state, revision: run.revision,
                               notesKey: "panchatarka.friend.notes", notesBoard: "\(attempt.saveKey).\(run.identity.seed)",
                               disabled: false, perform: perform)
            PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { perform(.undo) }
                .disabled(!run.state.canUndo)
        }
    }

    private func finished(_ result: FriendChallenge.Result) -> some View {
        VStack(spacing: 10) {
            if result.solved {
                PanchaSolvedCard(title: "Solved in \(clock(result.seconds))")
            } else {
                Text("Not solved").font(.title3.weight(.semibold))
            }
            if case .reply(let item) = attempt, sent {
                let theirs = item.challenge.creatorResult
                Text(theirs.solved ? "Their time: \(clock(theirs.seconds))" : "They didn’t solve it.")
                    .font(.headline.monospacedDigit())
            }
            if sent {
                Text("Sent.").font(.subheadline)
                Button("Done") { dismiss() }.buttonStyle(.borderedProminent)
            } else if sending {
                ProgressView("Sending…")
            } else {
                Button("Send to \(opponent)") { Task { await send() } }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                if case .challenge = attempt {
                    Button("Don’t send") { discard() }.frame(minHeight: 44)
                }
            }
        }
    }

    private var opponent: String {
        switch attempt {
        case .challenge(_, let name, _, _, _): name
        case .reply(let item): item.opponentName
        }
    }

    private func restore() {
        guard run == nil, center.isCurrent(attempt.scope), let saved = attempt.savedRun else { return }
        guard let restored = FriendRun.restore(saved) else {
            // Never sent, and no longer playable after an app update.
            UserDefaults.standard.removeObject(forKey: attempt.saveKey)
            failed = "Your saved attempt was from an earlier app version and was cleared."
            return
        }
        run = restored
    }

    private func start() async {
        guard !preparing, run == nil, center.isCurrent(attempt.scope) else { return }
        // A run already on disk keeps its board and clock.
        if attempt.savedRun != nil { restore(); return }
        preparing = true
        failed = nil
        defer { preparing = false }
        let family = self.family, difficulty = self.difficulty
        // A reply rebuilds the sender's recipe; a new challenge draws one.
        var recipe: LocalDailyPayload.Identity?
        if case .reply(let item) = attempt { recipe = item.challenge.puzzle }
        let board = await Task.detached(priority: .userInitiated) { [recipe] () -> LocalDailyPayload? in
            if let recipe { return recipe.board() }
            return LocalDailyPayload.generate(family: family, difficulty: difficulty,
                                              seed: UInt64.random(in: 1...UInt64.max))
        }.value
        guard center.isCurrent(attempt.scope), run == nil else { return }
        guard let board, let started = FriendRun(board: board, started: Date()) else {
            failed = "This puzzle could not be prepared."
            return
        }
        run = started
        keep()
    }

    private func perform(_ move: LocalDailyMove) {
        guard center.isCurrent(attempt.scope), var next = run, next.play(move, at: Date()) else { return }
        run = next
        keep()
        if next.result != nil { Task { await send() } }
    }

    private func giveUp() {
        guard var next = run, next.result == nil else { return }
        next.giveUp(at: Date())
        run = next
        keep()
        // A new challenge you gave up on is yours to send or drop.
        if case .reply = attempt { Task { await send() } }
    }

    private func discard() {
        guard case .challenge = attempt, !sent, !sending else { return }
        UserDefaults.standard.removeObject(forKey: attempt.saveKey)
        dismiss()
    }

    private func keep() {
        guard let run, let data = try? JSONEncoder().encode(run.saved) else { return }
        UserDefaults.standard.set(data, forKey: attempt.saveKey)
    }

    private func send() async {
        guard !sending, !sent, let run, let result = run.result, center.isCurrent(attempt.scope) else { return }
        sending = true
        failed = nil
        // Held here: the screen may be closed before the send finishes.
        let key = attempt.saveKey
        let delivered: Bool
        switch attempt {
        case .challenge(let friend, _, _, _, let scope):
            await center.loadFriends(asking: false)
            delivered = await center.send(
                FriendChallenge(puzzle: run.identity, creator: scope.identity, result: result),
                to: friend, scope: scope)
        case .reply(let item):
            delivered = await center.answer(item, with: result)
        }
        sending = false
        sent = delivered
        if delivered {
            // A finished answer stays saved, so a stale match can't be replayed.
            if case .challenge = attempt { UserDefaults.standard.removeObject(forKey: key) }
        } else {
            failed = "Couldn’t send. Your result is kept; try again."
        }
    }
}
