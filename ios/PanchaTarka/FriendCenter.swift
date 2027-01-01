import GameKit
import Observation
import UIKit

/// Game Center sign-in, friends and friend challenges, adapted from Puzzall's
/// `GameCenter` and `TurnMatches`. Internal Dev only: the public build never
/// signs in.
@MainActor
@Observable
final class FriendCenter {
    static let shared = FriendCenter()

#if PANCHATARKA_PUBLIC
    static let enabled = false
#else
    static let enabled = true
#endif

    enum FriendsAccess: Equatable { case unknown, notAsked, allowed, refused, failed }

    /// A challenge carried by one Game Center turn-based match.
    struct Item: Identifiable {
        let game: GKTurnBasedMatch
        let challenge: FriendChallenge
        let scope: SocialAccountScope

        var id: String { game.matchID }
        var sentByMe: Bool { challenge.creator == scope.identity }
        var myStart: Date? { challenge.started(by: scope.identity) }
        /// The sender took it back: Game Center forfeits only their side.
        var withdrawn: Bool {
            !challenge.isFinished && game.participants.contains {
                $0.player?.gamePlayerID == challenge.creator && $0.matchOutcome == GKTurnBasedMatch.Outcome.quit
            }
        }
        /// I have an attempt to start or finish.
        var needsMe: Bool {
            guard !withdrawn, game.status != .ended, challenge.result(of: scope.identity) == nil,
                  sentByMe || challenge.creatorResult != nil,
                  game.currentParticipant?.player?.gamePlayerID == scope.identity else { return false }
            // Declined here, but not yet cleared from Game Center.
            return !game.participants.contains {
                $0.player?.gamePlayerID == scope.identity && $0.status == .declined
            }
        }
        /// My own challenge that the friend has not received yet.
        var unsent: Bool { sentByMe && needsMe }
    }

    /// A match this version cannot open, kept so it can still be removed.
    struct Unreadable: Identifiable {
        let game: GKTurnBasedMatch
        let data: Data
        let scope: SocialAccountScope
        var id: String { game.matchID }
    }

    private(set) var isSignedIn = false
    private(set) var playerName = ""
    /// Children's and managed accounts may not play with others.
    private(set) var isRestricted = false
    /// Game Center's sign-in screen, held until the player opens Friends.
    private(set) var signInScreen: UIViewController?
    /// Observable generation, not a persisted or displayed identifier.
    private(set) var accountRevision: UInt64 = 0
    private(set) var friends: [GKPlayer] = []
    private(set) var friendsAccess = FriendsAccess.unknown
    private(set) var items: [Item] = []
    private(set) var loadFailed = false
    private(set) var unreadable: [Unreadable] = []
    /// Set when a Game Center notification asks for the Friends screen.
    var showRequested = false

    @ObservationIgnored private var started = false
    /// Observed, so rows redraw when a friend read starts and lands.
    private var friendsFence = SocialReadFence()
    @ObservationIgnored private var matchFence = SocialReadFence()
    @ObservationIgnored private let listener = FriendTurnListener()
    /// Friends and matches being written, so two screens cannot act twice.
    @ObservationIgnored private var busy: Set<String> = []

    private init() {}

    static var actualAccount: String? {
        let player = GKLocalPlayer.local
        return player.isAuthenticated && !player.gamePlayerID.isEmpty ? player.gamePlayerID : nil
    }
    var accountScope: SocialAccountScope? {
        SocialAccountScope(identity: Self.actualAccount, revision: accountRevision)
    }
    func isCurrent(_ scope: SocialAccountScope) -> Bool {
        scope.matches(identity: Self.actualAccount, revision: accountRevision)
    }

    /// Signs in quietly when the player already is. Safe to call again.
    func authenticate() {
        guard Self.enabled, !started,
              ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        started = true
        GKLocalPlayer.local.authenticateHandler = { controller, _ in
            Task { @MainActor in
                FriendCenter.shared.signInScreen = controller
                if controller == nil { FriendCenter.shared.accountChanged() }
                else { FriendCenter.shared.syncIdentity() }
            }
        }
    }

    func presentSignIn() {
        guard let signInScreen, signInScreen.presentingViewController == nil else { return }
        Self.topViewController()?.present(signInScreen, animated: true)
    }

    private func syncIdentity() {
        let key = Self.actualAccount
        matchFence.update(identity: key)
        if friendsFence.update(identity: key) {
            accountRevision &+= 1
            friends = []; friendsAccess = .unknown
            items = []; loadFailed = false; unreadable = []; showRequested = false
        }
        isSignedIn = key != nil
        isRestricted = isSignedIn && GKLocalPlayer.local.isMultiplayerGamingRestricted
        playerName = isSignedIn ? GKLocalPlayer.local.displayName : ""
    }

    private func accountChanged() {
        syncIdentity()
        GKLocalPlayer.local.unregisterAllListeners()
        guard isSignedIn else { return }
        GKLocalPlayer.local.register(listener)
        Task {
            await loadFriends(asking: false)
            await refresh()
        }
    }

    /// Friend names are read only after the player allows it. A late answer
    /// for a signed-out or switched account is discarded. True only when this
    /// call itself read the current list; a superseded call returns false.
    @discardableResult
    func loadFriends(asking: Bool) async -> Bool {
        syncIdentity()
        guard let token = friendsFence.begin(identity: Self.actualAccount) else { return false }
        guard let access = await friendsPermission() else {
            guard friendsFence.apply(token, actualIdentity: Self.actualAccount) else { return false }
            friends = []; friendsAccess = .failed
            return false
        }
        guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return false }
        friendsAccess = access
        guard access == .allowed || (access == .notAsked && asking) else {
            guard friendsFence.apply(token, actualIdentity: Self.actualAccount) else { return false }
            friends = []
            return false
        }
        do {
            let loaded = try await GKLocalPlayer.local.loadFriends()
            guard friendsFence.apply(token, actualIdentity: Self.actualAccount) else { return false }
            friends = loaded.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
            friendsAccess = .allowed
            return true
        } catch {
            let permission = await friendsPermission()
            guard friendsFence.apply(token, actualIdentity: Self.actualAccount) else { return false }
            friends = []
            friendsAccess = permission == .refused ? .refused : .failed
            return false
        }
    }

    private func friendsPermission() async -> FriendsAccess? {
        guard let status = try? await GKLocalPlayer.local.loadFriendsAuthorizationStatus() else { return nil }
        switch status {
        case .authorized: return .allowed
        case .notDetermined: return .notAsked
        case .denied, .restricted: return .refused
        @unknown default: return nil
        }
    }

    /// Apple's own friend request screen.
    func addFriend() -> Bool {
        guard isSignedIn, let top = Self.topViewController() else { return false }
        do {
            try GKLocalPlayer.local.presentFriendRequestCreator(from: top)
            return true
        } catch {
            return false
        }
    }

    /// The newest friend read has landed.
    var friendsSettled: Bool { friendsFence.isSettled }

    /// On the newest friend list. For what is shown; every write checks again.
    func isFriend(_ id: String) -> Bool {
        friendsSettled && friendsAccess == .allowed && friends.contains { $0.gamePlayerID == id }
    }

    /// The last look before a board is shown, with no wait after it.
    func maySee(_ item: Item) -> Bool {
        currentFriend(item.challenge.counterpart(of: item.scope.identity), scope: item.scope) != nil
    }

    /// This player from the friend list as it stands: nil while a newer read is
    /// pending, when friend access is off, or when play is restricted.
    private func currentFriend(_ id: String, scope: SocialAccountScope) -> GKPlayer? {
        guard isCurrent(scope), friendsFence.isSettled, friendsAccess == .allowed,
              !GKLocalPlayer.local.isMultiplayerGamingRestricted else { return nil }
        return friends.first { $0.gamePlayerID == id }
    }

    /// A name is shown only for a confirmed friend.
    func opponentName(_ item: Item) -> String {
        let id = item.challenge.counterpart(of: item.scope.identity)
        guard isFriend(id) else { return "A player" }
        return friends.first { $0.gamePlayerID == id }?.displayName ?? "A friend"
    }

    /// An attempt of mine this friend has not received yet.
    func unsentItem(for friend: String) -> Item? {
        items.first { $0.unsent && $0.challenge.invitee == friend }
    }

    /// True only when this call's own, complete list is now on show. A later
    /// refresh supersedes an earlier one, whose caller must not trust `items`.
    @discardableResult
    func refresh() async -> Bool {
        syncIdentity()
        guard let scope = accountScope, let token = matchFence.begin(identity: scope.identity) else { return false }
        do {
            let games = try await GKTurnBasedMatch.loadMatches()
            var loaded: [(Date, Item)] = []
            var skipped: [Unreadable] = []
            var incomplete = false
            for game in games where game.participants.contains(where: { $0.player?.gamePlayerID == scope.identity }) {
                guard matchFence.accepts(token, actualIdentity: Self.actualAccount) else { return false }
                // A failed read is not an unreadable match, but the list is then
                // partial: no new attempt may be started from it.
                let stored: Data?
                do { stored = try await game.loadMatchData() } catch { incomplete = true; continue }
                let data = stored ?? Data()
                // One that names other players than its match is not playable either.
                guard let challenge = try? FriendChallenge.decode(data),
                      admits(challenge, in: game, scope: scope) else {
                    skipped.append(Unreadable(game: game, data: data, scope: scope))
                    continue
                }
                // A friend's challenge appears once their attempt is sent.
                guard challenge.creator == scope.identity || challenge.creatorResult != nil else { continue }
                let last = game.participants.compactMap(\.lastTurnDate).max() ?? challenge.creatorStarted
                loaded.append((last, Item(game: game, challenge: challenge, scope: scope)))
            }
            guard isCurrent(scope), matchFence.apply(token, actualIdentity: Self.actualAccount) else { return false }
            items = loaded.sorted { $0.0 > $1.0 }.map(\.1)
            unreadable = skipped
            loadFailed = incomplete
            return !incomplete
        } catch {
            guard isCurrent(scope), matchFence.apply(token, actualIdentity: Self.actualAccount) else { return false }
            loadFailed = true
            return false
        }
    }

    /// The match and its data as Game Center holds them now.
    private func latest(_ matchID: String, scope: SocialAccountScope) async -> Item? {
        guard let game = try? await GKTurnBasedMatch.load(withID: matchID), owns(game, scope: scope),
              let data = try? await game.loadMatchData(),
              let challenge = try? FriendChallenge.decode(data),
              admits(challenge, in: game, scope: scope) else { return nil }
        return Item(game: game, challenge: challenge, scope: scope)
    }

    private func admits(_ challenge: FriendChallenge, in game: GKTurnBasedMatch, scope: SocialAccountScope) -> Bool {
        challenge.admits(local: scope.identity, participants: game.participants.map { $0.player?.gamePlayerID })
    }

    /// Friends-only, read afresh: the account may play with others and this
    /// player is on its friend list now. Anything unconfirmed is nil.
    private func verifiedFriend(_ id: String, scope: SocialAccountScope) async -> GKPlayer? {
        var read = await loadFriends(asking: true)
        // A routine read can supersede this one, so ask once more.
        if !read { read = await loadFriends(asking: false) }
        return read ? currentFriend(id, scope: scope) : nil
    }

    private func mayPlay(_ item: Item) async -> Bool {
        await verifiedFriend(item.challenge.counterpart(of: item.scope.identity), scope: item.scope) != nil
    }

    /// Accepts a match made in code, which still counts its recipient as
    /// invited until then.
    private func accepted(_ item: Item) async -> GKTurnBasedMatch? {
        let scope = item.scope
        guard item.game.participants.contains(where: {
            $0.player?.gamePlayerID == scope.identity && $0.status == .invited
        }) else { return item.game }
        guard maySee(item), let game = try? await item.game.acceptInvite(), owns(game, scope: scope) else { return nil }
        return game
    }

    /// Creates the match and records my start in it before any board is shown.
    /// Returns the attempt this friend is already waiting on, if there is one.
    func begin(_ puzzle: LocalDailyPayload.Identity, to friend: String, scope: SocialAccountScope) async -> Item? {
        guard isCurrent(scope), friend != scope.identity, busy.insert(friend).inserted else { return nil }
        defer { busy.remove(friend) }
        // Never create from a partial or superseded list: it could hide an
        // attempt this friend is already waiting on. Both reads must be the
        // newest and complete at the moment of the lookup, with no wait between
        // that and asking Game Center for a match.
        var chosen: GKPlayer?
        for _ in 0..<3 where chosen == nil {
            guard await verifiedFriend(friend, scope: scope) != nil else { return nil }
            guard await refresh(), matchFence.isSettled, !loadFailed else { continue }
            chosen = currentFriend(friend, scope: scope)
        }
        guard let player = chosen else { return nil }
        // Nothing was awaited since the check above, so the list is the same.
        if let item = unsentItem(for: friend) { return item }
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.recipients = [player]
        request.inviteMessage = "Can you beat my time?"
        var created: GKTurnBasedMatch?
        do {
            let game = try await GKTurnBasedMatch.find(for: request)
            created = game
            guard owns(game, scope: scope) else { return nil }
            let others = game.participants.filter { $0.player?.gamePlayerID != scope.identity }
            guard others.count == 1, others.allSatisfy({ $0.player == nil || $0.player?.gamePlayerID == friend }) else {
                return nil
            }
            // Permission or the friendship may have changed while Game Center
            // made the match.
            guard await verifiedFriend(friend, scope: scope) != nil,
                  currentFriend(friend, scope: scope) != nil, owns(game, scope: scope) else {
                await quit(game, data: Data(), scope: scope)
                return nil
            }
            let challenge = FriendChallenge(puzzle: puzzle, creator: scope.identity, invitee: friend, started: Date())
            try await game.saveCurrentTurn(withMatch: try challenge.encoded())
            // The clock is running, so show the board before reading the list.
            Task { await refresh() }
            return Item(game: game, challenge: challenge, scope: scope)
        } catch {
            if let created, owns(created, scope: scope) { await quit(created, data: Data(), scope: scope) }
            return nil
        }
    }

    /// Opens my attempt in an existing match. A friend's first start is
    /// written to the match before the board is shown.
    func start(_ item: Item) async -> Item? {
        let scope = item.scope
        guard isCurrent(scope), !isRestricted, busy.insert(item.id).inserted else { return nil }
        defer { busy.remove(item.id) }
        // `maySee` repeats each awaited check with no wait before acting on it.
        guard let current = await latest(item.id, scope: scope), current.needsMe,
              await mayPlay(current), maySee(current) else { return nil }
        if current.myStart != nil { return current }
        guard let game = await accepted(current), await mayPlay(current), maySee(current) else { return nil }
        var challenge = current.challenge
        do {
            try challenge.begin(by: scope.identity, at: Date())
            try await game.saveCurrentTurn(withMatch: try challenge.encoded())
        } catch {
            return nil
        }
        Task { await refresh() }
        return Item(game: game, challenge: challenge, scope: scope)
    }

    /// Records my result: the creator passes the turn, the friend ends the
    /// match. Safe to repeat, because a recorded result is never replaced.
    func submit(_ result: FriendChallenge.Result, for item: Item) async -> Bool {
        let scope = item.scope
        guard isCurrent(scope), busy.insert(item.id).inserted else { return false }
        defer { busy.remove(item.id) }
        guard let current = await latest(item.id, scope: scope) else { return false }
        if current.challenge.result(of: scope.identity) != nil { return true }
        guard current.needsMe, await mayPlay(current), maySee(current),
              let game = await accepted(current), await mayPlay(current), maySee(current) else { return false }
        var challenge = current.challenge
        do {
            try challenge.record(result, by: scope.identity)
            if current.sentByMe {
                let others = game.participants.filter { $0.player?.gamePlayerID != scope.identity }
                try await game.endTurn(withNextParticipants: others, turnTimeout: GKTurnTimeoutDefault,
                                       match: try challenge.encoded())
            } else {
                for participant in game.participants {
                    if let winner = challenge.winner {
                        participant.matchOutcome = participant.player?.gamePlayerID == winner ? .won : .lost
                    } else {
                        participant.matchOutcome = .tied
                    }
                }
                try await game.endMatchInTurn(withMatch: try challenge.encoded())
            }
        } catch {
            return false
        }
        await refresh()
        return true
    }

    /// Declines, withdraws or clears a challenge.
    func remove(_ item: Item) async {
        guard owns(item.game, scope: item.scope) else { return }
        await quit(item.game, data: (try? item.challenge.encoded()) ?? Data(), scope: item.scope)
        await refresh()
    }

    func remove(_ match: Unreadable) async {
        guard owns(match.game, scope: match.scope) else { return }
        await quit(match.game, data: match.data, scope: match.scope)
        await refresh()
    }

    private func owns(_ game: GKTurnBasedMatch, scope: SocialAccountScope) -> Bool {
        isCurrent(scope) && game.participants.contains { $0.player?.gamePlayerID == scope.identity }
    }

    private func quit(_ game: GKTurnBasedMatch, data: Data, scope: SocialAccountScope) async {
        guard owns(game, scope: scope) else { return }
        let invited = game.participants.contains {
            $0.player?.gamePlayerID == scope.identity && $0.status == .invited
        }
        if invited {
            try? await game.declineInvite()
        } else if game.status != .ended {
            if game.currentParticipant?.player?.gamePlayerID == scope.identity {
                // Only my side quits, so declining never reads as the sender withdrawing.
                for participant in game.participants where participant.matchOutcome == GKTurnBasedMatch.Outcome.none {
                    participant.matchOutcome = participant.player?.gamePlayerID == scope.identity ? .quit : .tied
                }
                try? await game.endMatchInTurn(withMatch: data)
            } else {
                try? await game.participantQuitOutOfTurn(with: .quit)
            }
        }
        guard isCurrent(scope) else { return }
        try? await game.remove()
    }

    static func topViewController() -> UIViewController? {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        var top = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
}

/// Apple's callbacks arrive off the main actor, so each hops over with plain values.
final class FriendTurnListener: NSObject, GKLocalPlayerListener {
    func player(_ player: GKPlayer, receivedTurnEventFor match: GKTurnBasedMatch, didBecomeActive: Bool) {
        let key = player.gamePlayerID
        Task { @MainActor in
            guard FriendCenter.actualAccount == key else { return }
            if didBecomeActive { FriendCenter.shared.showRequested = true }
            await FriendCenter.shared.refresh()
        }
    }

    func player(_ player: GKPlayer, matchEnded match: GKTurnBasedMatch) {
        let key = player.gamePlayerID
        Task { @MainActor in
            guard FriendCenter.actualAccount == key else { return }
            await FriendCenter.shared.refresh()
        }
    }
}
