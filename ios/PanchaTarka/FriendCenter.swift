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
        /// The sender took it back: Game Center forfeits only their side.
        var withdrawn: Bool {
            !challenge.isFinished && game.participants.contains {
                $0.player?.gamePlayerID == challenge.creator && $0.matchOutcome == GKTurnBasedMatch.Outcome.quit
            }
        }
        var needsMe: Bool {
            !sentByMe && !withdrawn && !challenge.isFinished && game.status != .ended &&
                // Declined here, but not yet cleared from Game Center.
                !game.participants.contains { $0.player?.gamePlayerID == scope.identity && $0.status == .declined } &&
                game.currentParticipant?.player?.gamePlayerID == scope.identity
        }
        var opponentName: String {
            game.participants.compactMap(\.player)
                .first { $0.gamePlayerID != scope.identity }?.displayName ?? "A friend"
        }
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
    /// Challenges from a newer or older app that this one cannot open.
    private(set) var unreadable = 0
    /// Set when a Game Center notification asks for the Friends screen.
    var showRequested = false

    @ObservationIgnored private var started = false
    @ObservationIgnored private var friendsFence = SocialReadFence()
    @ObservationIgnored private var matchFence = SocialReadFence()
    @ObservationIgnored private let listener = FriendTurnListener()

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
            items = []; loadFailed = false; unreadable = 0; showRequested = false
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
    /// for a signed-out or switched account is discarded.
    func loadFriends(asking: Bool) async {
        syncIdentity()
        guard let token = friendsFence.begin(identity: Self.actualAccount) else { return }
        guard let access = await friendsPermission() else {
            guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
            friends = []; friendsAccess = .failed
            return
        }
        guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
        friendsAccess = access
        guard access == .allowed || (access == .notAsked && asking) else {
            friends = []
            return
        }
        do {
            let loaded = try await GKLocalPlayer.local.loadFriends()
            guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
            friends = loaded.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
            friendsAccess = .allowed
        } catch {
            let permission = await friendsPermission()
            guard friendsFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
            friends = []
            friendsAccess = permission == .refused ? .refused : .failed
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

    func refresh() async {
        syncIdentity()
        guard let scope = accountScope, let token = matchFence.begin(identity: scope.identity) else { return }
        do {
            let games = try await GKTurnBasedMatch.loadMatches()
            var loaded: [(Date, Item)] = []
            var skipped = 0
            for game in games where game.participants.contains(where: { $0.player?.gamePlayerID == scope.identity }) {
                guard matchFence.accepts(token, actualIdentity: Self.actualAccount) else { return }
                guard let data = try? await game.loadMatchData(), !data.isEmpty else { continue }
                let challenge: FriendChallenge
                do { challenge = try FriendChallenge.decode(data) }
                catch { skipped += 1; continue }
                let last = game.participants.compactMap(\.lastTurnDate).max() ?? .distantPast
                loaded.append((last, Item(game: game, challenge: challenge, scope: scope)))
            }
            guard matchFence.accepts(token, actualIdentity: Self.actualAccount), isCurrent(scope) else { return }
            items = loaded.sorted { $0.0 > $1.0 }.map(\.1)
            unreadable = skipped
            loadFailed = false
        } catch {
            guard matchFence.accepts(token, actualIdentity: Self.actualAccount), isCurrent(scope) else { return }
            loadFailed = true
        }
    }

    /// Starts a match with the chosen friend, from the account which played.
    func send(_ challenge: FriendChallenge, to friend: String, scope: SocialAccountScope) async -> Bool {
        guard isCurrent(scope), !isRestricted, challenge.creator == scope.identity, friend != scope.identity,
              let player = friends.first(where: { $0.gamePlayerID == friend }) else { return false }
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.recipients = [player]
        request.inviteMessage = "Can you beat my time?"
        var created: GKTurnBasedMatch?
        do {
            let data = try challenge.encoded()
            let game = try await GKTurnBasedMatch.find(for: request)
            created = game
            guard owns(game, scope: scope) else { return false }
            let others = game.participants.filter { $0.player?.gamePlayerID != scope.identity }
            guard !others.isEmpty, others.allSatisfy({ $0.player == nil || $0.player?.gamePlayerID == friend }) else {
                return false
            }
            try await game.endTurn(withNextParticipants: others, turnTimeout: GKTurnTimeoutDefault, match: data)
            await refresh()
            return true
        } catch {
            if let created, owns(created, scope: scope) { await quit(created, data: Data(), scope: scope) }
            return false
        }
    }

    /// Records my answer and ends the match, as the account that received it.
    func answer(_ item: Item, with result: FriendChallenge.Result) async -> Bool {
        let scope = item.scope
        var game = item.game
        var challenge = item.challenge
        guard owns(game, scope: scope), item.needsMe,
              (try? challenge.answer(result, by: scope.identity)) != nil else { return false }
        // A game made in code still counts its recipient as invited until it's accepted.
        if game.participants.contains(where: { $0.player?.gamePlayerID == scope.identity && $0.status == .invited }) {
            guard let accepted = try? await game.acceptInvite(), owns(accepted, scope: scope) else { return false }
            game = accepted
        }
        guard owns(game, scope: scope), game.currentParticipant?.player?.gamePlayerID == scope.identity else { return false }
        for participant in game.participants {
            if let winner = challenge.winner {
                participant.matchOutcome = participant.player?.gamePlayerID == winner ? .won : .lost
            } else {
                participant.matchOutcome = .tied
            }
        }
        do {
            try await game.endMatchInTurn(withMatch: try challenge.encoded())
            await refresh()
            return true
        } catch {
            return false
        }
    }

    /// Declines, withdraws or clears a challenge.
    func remove(_ item: Item) async {
        guard owns(item.game, scope: item.scope) else { return }
        await quit(item.game, data: (try? item.challenge.encoded()) ?? Data(), scope: item.scope)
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
