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

/// What the run screen opens: a new challenge, or an attempt in a match.
private enum FriendAttempt: Identifiable {
    case new(friend: String, name: String, family: PracticeFamily, difficulty: Difficulty, scope: SocialAccountScope)
    case match(FriendCenter.Item)

    var id: String {
        switch self {
        case .new(let friend, _, _, _, _): "new-" + friend
        case .match(let item): "match-" + item.id
        }
    }
    var scope: SocialAccountScope {
        switch self {
        case .new(_, _, _, _, let scope): scope
        case .match(let item): item.scope
        }
    }
}

/// This device's moves in an attempt. The clock itself lives in the match.
private enum FriendRunStore {
    /// Hashed, so no player identifier is written to preferences.
    private static func digest(_ item: FriendCenter.Item) -> String {
        let input = "\(item.scope.identity.utf8.count):\(item.scope.identity)\(item.id)"
        return SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    static func runKey(_ item: FriendCenter.Item) -> String { "panchatarka.friend.run.v1." + digest(item) }
    static func notesKey(_ item: FriendCenter.Item) -> String { "panchatarka.friend.notes.v1." + digest(item) }

    static func load(_ item: FriendCenter.Item) -> FriendRun.Saved? {
        UserDefaults.standard.data(forKey: runKey(item)).flatMap { try? JSONDecoder().decode(FriendRun.Saved.self, from: $0) }
    }
    static func save(_ run: FriendRun, for item: FriendCenter.Item) {
        guard let data = try? JSONEncoder().encode(run.saved) else { return }
        UserDefaults.standard.set(data, forKey: runKey(item))
    }
    static func clear(_ item: FriendCenter.Item) {
        UserDefaults.standard.removeObject(forKey: runKey(item))
        UserDefaults.standard.removeObject(forKey: notesKey(item))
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
                        chosen = .new(friend: friend.id, name: friend.name, family: family,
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
            if center.items.isEmpty && center.unreadable.isEmpty && !center.loadFailed {
                Text("No challenges yet.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(center.items) { item in
                let verified = center.isFriend(item.challenge.counterpart(of: item.scope.identity))
                // Only once the list is known not to include them, not while it loads.
                let stranger = !verified && center.friendsSettled
                    && (center.friendsAccess == .allowed || center.friendsAccess == .refused)
                ChallengeRow(item: item, name: center.opponentName(item), verified: verified) { attempt = .match(item) }
                    .swipeActions {
                        // A started attempt of your own is finished or given up, never redrawn.
                        if !item.unsent || stranger {
                            Button(item.challenge.isFinished ? "Clear" : item.sentByMe ? "Withdraw" : "Decline",
                                   role: .destructive) { Task { await center.remove(item) } }
                        }
                    }
            }
            ForEach(center.unreadable) { match in
                Text("A challenge this app can’t open, often from another app version. Update on both devices, or swipe to remove it.")
                    .font(.caption).foregroundStyle(.secondary)
                    .swipeActions {
                        Button("Remove", role: .destructive) { Task { await center.remove(match) } }
                    }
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

    /// An unsent attempt for this friend comes back first, so a puzzle cannot
    /// be swapped after it has been seen.
    private func challenge(_ friend: GKPlayer) {
        if let item = center.unsentItem(for: friend.gamePlayerID) { attempt = .match(item) }
        else { picking = FriendPick(id: friend.gamePlayerID, name: friend.displayName) }
    }
}

@MainActor private struct ChallengeRow: View {
    let item: FriendCenter.Item
    let name: String
    /// Until the other player is a confirmed friend, nothing about the
    /// challenge is shown and it cannot be played.
    let verified: Bool
    let play: () -> Void

    var body: some View {
        if verified {
            details
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("A challenge").font(.headline)
                Text("Allow friend access and stay Game Center friends to open it, or swipe to remove it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var details: some View {
        let identity = item.challenge.puzzle
        return VStack(alignment: .leading, spacing: 4) {
            Text(item.sentByMe ? "To \(name)" : "From \(name)").font(.headline)
            Text("\(identity.family.name) · \(identity.difficulty.rawValue.capitalized)")
                .font(.subheadline).foregroundStyle(.secondary)
            Text(status).font(.subheadline)
            if item.needsMe {
                Button(item.myStart == nil ? "Play" : "Finish your attempt", action: play)
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var status: String {
        let challenge = item.challenge
        if let first = challenge.creatorResult, let reply = challenge.responderResult {
            let mine = describe(item.sentByMe ? first : reply)
            let theirs = describe(item.sentByMe ? reply : first)
            let verdict = challenge.winner.map { $0 == item.scope.identity ? "You won" : "They won" } ?? "A tie"
            return "\(verdict). You: \(mine). Them: \(theirs)."
        }
        if item.withdrawn { return "Withdrawn." }
        let refused = item.game.participants.contains { $0.status == .declined || $0.matchOutcome == GKTurnBasedMatch.Outcome.quit }
        if refused || item.game.status == .ended { return "Declined or expired." }
        guard let first = challenge.creatorResult else { return "Not sent yet. Your clock is running." }
        if item.sentByMe { return "Waiting for them. You: \(describe(first))." }
        return "Their time: \(describe(first))."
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
    /// The match holding this attempt, once it has started.
    @State private var item: FriendCenter.Item?
    @State private var run: FriendRun?
    @State private var preparation: Task<Void, Never>?
    @State private var preparing = false
    @State private var failed: String?
    @State private var sending = false
    @State private var sent = false
    @State private var confirmGiveUp = false
    @State private var rules = false
    @Environment(\.dismiss) private var dismiss

    private var match: FriendCenter.Item? {
        if let item { return item }
        if case .match(let item) = attempt { return item }
        return nil
    }
    private var family: PracticeFamily {
        if let match { return match.challenge.puzzle.family }
        if case .new(_, _, let family, _, _) = attempt { return family }
        return .magic
    }
    private var difficulty: Difficulty {
        if let match { return match.challenge.puzzle.difficulty }
        if case .new(_, _, _, let difficulty, _) = attempt { return difficulty }
        return .beginner
    }
    private var opponent: String {
        if case .new(_, let name, _, _, _) = attempt { return name }
        return match.map { center.opponentName($0) } ?? "your friend"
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
                Text("\(opponent) will see that you didn’t solve it.")
            }
            .sheet(isPresented: $rules) {
                NavigationStack {
                    ScrollView { Text(family.boardRules).padding(20) }
                        .navigationTitle("How to play")
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { rules = false } } }
                }.presentationDetents([.medium, .large])
            }
            .onChange(of: center.accountRevision) { _, _ in dismiss() }
            // Reopen an attempt this device already holds.
            .task {
                if let match, FriendRunStore.load(match) != nil, match.needsMe { prepare() }
            }
            // A puzzle still being prepared must not start a clock unseen.
            .onDisappear { preparation?.cancel() }
        }
    }

    private var startCard: some View {
        VStack(spacing: 10) {
            Text(match?.myStart == nil
                 ? "One attempt, no hints. The timer starts with the puzzle and keeps running, even if you leave."
                 : "Your timer is already running.")
                .font(.subheadline).multilineTextAlignment(.center)
            if let match, !match.sentByMe, let theirs = match.challenge.creatorResult {
                Text(theirs.solved ? "Time to beat: \(clock(theirs.seconds))" : "They didn’t solve it.")
                    .font(.headline.monospacedDigit())
            }
            Button("Start", action: prepare)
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
            if let match {
                DailyBoardRenderer(state: run.state, revision: run.revision,
                                   notesKey: FriendRunStore.notesKey(match), notesBoard: match.id,
                                   disabled: false, perform: perform)
            }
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
            if sent, let match, !match.sentByMe, let theirs = match.challenge.creatorResult {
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
            }
        }
    }

    private func prepare() {
        guard !preparing, run == nil, center.isCurrent(attempt.scope) else { return }
        preparing = true
        failed = nil
        preparation = Task { @MainActor in
            defer { preparing = false }
            await open()
        }
    }

    /// Builds the board first, then records the start in the match, and only
    /// then shows the board.
    private func open() async {
        let family = self.family, difficulty = self.difficulty
        let existing = match?.challenge.puzzle
        var board = await build(existing, family: family, difficulty: difficulty)
        guard !Task.isCancelled, center.isCurrent(attempt.scope), let prepared = board else {
            if !Task.isCancelled { failed = "This puzzle could not be prepared." }
            return
        }
        let opened: FriendCenter.Item?
        if let match {
            opened = await center.start(match)
        } else if case .new(let friend, _, _, _, let scope) = attempt {
            opened = await center.begin(prepared.identity, to: friend, scope: scope)
        } else {
            opened = nil
        }
        guard let opened, let started = opened.myStart else {
            failed = "Couldn’t open this challenge. Check you are online and still Game Center friends, then try again."
            return
        }
        // An attempt begun on another device keeps its own puzzle.
        if opened.challenge.puzzle != prepared.identity {
            board = await build(opened.challenge.puzzle, family: family, difficulty: difficulty)
        }
        // Nothing is awaited between this check and showing the board.
        guard center.maySee(opened) else {
            failed = "Couldn’t open this challenge. Check you are still Game Center friends."
            return
        }
        guard let board,
              let resumed = FriendRun.resume(FriendRunStore.load(opened), board: board, started: started) else {
            failed = "This puzzle could not be prepared."
            return
        }
        item = opened
        run = resumed
        FriendRunStore.save(resumed, for: opened)
    }

    private func build(_ recipe: LocalDailyPayload.Identity?, family: PracticeFamily,
                       difficulty: Difficulty) async -> LocalDailyPayload? {
        await Task.detached(priority: .userInitiated) { () -> LocalDailyPayload? in
            if let recipe { return recipe.board() }
            return LocalDailyPayload.generate(family: family, difficulty: difficulty,
                                              seed: UInt64.random(in: 1...UInt64.max))
        }.value
    }

    private func perform(_ move: LocalDailyMove) {
        guard center.isCurrent(attempt.scope), let item, var next = run, next.play(move, at: Date()) else { return }
        run = next
        FriendRunStore.save(next, for: item)
        PanchaFeel.playLanded(move)
        if next.result?.solved == true { PanchaFeel.play(.solved) }
        if next.result != nil { Task { await send() } }
    }

    private func giveUp() {
        guard let item, var next = run, next.result == nil else { return }
        next.giveUp(at: Date())
        run = next
        FriendRunStore.save(next, for: item)
        Task { await send() }
    }

    private func send() async {
        guard !sending, !sent, let item, let result = run?.result, center.isCurrent(attempt.scope) else { return }
        sending = true
        failed = nil
        let delivered = await center.submit(result, for: item)
        sending = false
        sent = delivered
        if delivered { FriendRunStore.clear(item) }
        else { failed = "Couldn’t send. Your result is kept. Check you are online and still Game Center friends, then try again." }
    }
}
