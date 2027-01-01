/// Copied from PuzzleCore's `SocialReadFence`, which Puzzall uses. PuzzleCore's
/// library also bundles Puzzall's catalog and store data, so this app links only
/// PuzzleMechanics. In-memory identity fencing for social lists: nothing here
/// is persisted, ranked or scored.
struct SocialReadFence: Sendable {
    struct Token: Equatable, Sendable {
        fileprivate let identity: String
        fileprivate let epoch: UInt64
        fileprivate let request: UInt64
    }
    private var identity: String?
    private var epoch: UInt64 = 0
    private var request: UInt64 = 0

    @discardableResult
    mutating func update(identity: String?) -> Bool {
        let normalized = identity.flatMap { $0.isEmpty ? nil : $0 }
        guard normalized != self.identity else { return false }
        self.identity = normalized
        epoch &+= 1
        request &+= 1
        return true
    }
    mutating func begin(identity: String?) -> Token? {
        guard let identity, !identity.isEmpty, identity == self.identity else { return nil }
        request &+= 1
        return Token(identity: identity, epoch: epoch, request: request)
    }
    func accepts(_ token: Token, actualIdentity: String?) -> Bool {
        identity == token.identity && actualIdentity == token.identity &&
            epoch == token.epoch && request == token.request
    }
}

/// Captured before a user action starts. Identity alone is insufficient if an
/// A, B, A sign-in cycle happens in between.
struct SocialAccountScope: Equatable, Sendable {
    let identity: String
    let revision: UInt64

    init?(identity: String?, revision: UInt64) {
        guard let identity, !identity.isEmpty else { return nil }
        self.identity = identity
        self.revision = revision
    }

    func matches(identity: String?, revision: UInt64) -> Bool {
        identity == self.identity && revision == self.revision
    }
}
