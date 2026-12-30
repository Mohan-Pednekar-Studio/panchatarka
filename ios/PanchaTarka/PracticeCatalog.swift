/// The initial native navigation catalog. Every family below has a local,
/// engine-backed practice implementation. This is not a daily schedule or
/// a progression/unlock manifest.
enum PracticeFamily: String, CaseIterable, Hashable, Identifiable, Codable, Sendable {
    case magic, pandiagonal, hunt, loop, knight, relay, mill

    var id: Self { self }

    var name: String {
        switch self {
        case .magic: "Bhadra Ganita"
        case .pandiagonal: "Sarvatobhadra"
        case .hunt: "Aadu Puli Attam"
        case .loop: "Pulli Kolam"
        case .knight: "Turagapada"
        case .relay: "Pallanguzhi"
        case .mill: "Navakankari"
        }
    }

    var regionalName: String {
        switch self {
        case .magic: "भद्रगणित"
        case .pandiagonal: "सर्वतोभद्र"
        case .hunt: "ஆடு புலி ஆட்டம்"
        case .loop: "புள்ளிக் கோலம்"
        case .knight: "तुरगपद"
        case .relay: "பல்லாங்குழி"
        case .mill: "ಸಾಲು ಮನೆ ಆಟ"
        }
    }

    var description: String {
        switch self {
        case .magic: "Magic Square"
        case .pandiagonal: "Pandiagonal Magic Square"
        case .hunt: "Goat & Tiger"
        case .loop: "Single-loop practice"
        case .knight: "Knight’s Tour"
        case .relay: "Seed-sowing tactics"
        case .mill: "Nine Men’s Morris placement tactics"
        }
    }

    var symbol: String {
        switch self {
        case .magic: "square.grid.3x3"
        case .pandiagonal: "square.grid.4x3.fill"
        case .hunt: "triangle"
        case .loop: "point.topleft.down.to.point.bottomright.curvepath"
        case .knight: "figure.equestrian.sports"
        case .relay: "circle.grid.3x3"
        case .mill: "square.on.square"
        }
    }

    /// Five static practice shortcuts; no day schedule or completion promise.
    static let featured: [Self] = [.magic, .pandiagonal, .loop, .knight, .relay]
}

enum PracticeTrail: String, CaseIterable, Hashable, Identifiable {
    case numbers, patterns, strategy, seeds

    var id: Self { self }

    var name: String {
        switch self {
        case .numbers: "Numbers"
        case .patterns: "Patterns"
        case .strategy: "Strategy"
        case .seeds: "Seed games"
        }
    }

    var families: [PracticeFamily] {
        switch self {
        case .numbers: [.magic, .pandiagonal]
        case .patterns: [.loop]
        case .strategy: [.hunt, .knight, .mill]
        case .seeds: [.relay]
        }
    }
}
