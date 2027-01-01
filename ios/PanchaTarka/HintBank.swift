import Foundation

/// The player's Leaves: what a hint costs when ads have not been bought off.
/// The same shape as Puzzall's Photon Core, with PanchaTarka's own save.
struct HintBank: Codable, Equatable, Sendable {
    static let capacity = 10
    static let perHint = 1
    static let perVideo = 5
    static let refill: TimeInterval = 3600

    private(set) var stored: Int
    private(set) var since: Date

    init(stored: Int = capacity, since: Date) {
        self.stored = max(stored, 0)
        self.since = since
    }

    /// One Leaf grows back each hour, up to capacity. A clock set backwards
    /// gives nothing.
    func settled(at now: Date) -> HintBank {
        guard now >= since else { return self }
        guard stored < Self.capacity else { return HintBank(stored: stored, since: now) }
        let gained = Int(min(now.timeIntervalSince(since) / Self.refill, Double(Self.capacity - stored)))
        let balance = stored + gained
        return HintBank(stored: balance, since: balance >= Self.capacity
                        ? now : since.addingTimeInterval(Double(gained) * Self.refill))
    }

    func spending(at now: Date) -> HintBank? {
        let bank = settled(at: now)
        guard bank.stored >= Self.perHint else { return nil }
        return HintBank(stored: bank.stored - Self.perHint, since: bank.since)
    }

    /// A hint that could not be applied gives its Leaf back.
    func refunding(at now: Date) -> HintBank {
        let bank = settled(at: now)
        return HintBank(stored: bank.stored + Self.perHint, since: bank.since)
    }

    /// Earned Leaves are kept above capacity until spent.
    func earning(_ leaves: Int, at now: Date) -> HintBank {
        let bank = settled(at: now)
        return HintBank(stored: bank.stored + leaves, since: bank.since)
    }

    func earningVideo(at now: Date) -> HintBank { earning(Self.perVideo, at: now) }
}
