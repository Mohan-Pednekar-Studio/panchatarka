import Foundation

/// The initial native navigation catalog. Every family below has a local,
/// engine-backed practice implementation. This is not a daily schedule or
/// a progression/unlock manifest.
enum PracticeFamily: String, CaseIterable, Hashable, Identifiable, Codable, Sendable {
    case magic, pandiagonal, hunt, loop, knight, relay, mill, meru, pretwa

    var id: Self { self }

    /// Families still on internal builds only; not in the public profile.
    static let internalPreview: Set<Self> = [.meru, .pretwa]
    static var publicCases: [Self] { allCases.filter { !internalPreview.contains($0) } }
    /// What this build lists.
    static var available: [Self] {
        #if PANCHATARKA_PUBLIC
        publicCases
        #else
        allCases
        #endif
    }

    var name: String {
        switch self {
        case .magic: "Bhadra Ganita"
        case .pandiagonal: "Sarvatobhadra"
        case .hunt: "Aadu Puli Attam"
        case .loop: "Pulli Kolam"
        case .knight: "Turagapada"
        case .relay: "Pallanguzhi"
        case .mill: "Navakankari"
        case .meru: "Meru Prastara"
        case .pretwa: "Pretwa"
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
        case .meru: "मेरु प्रस्तार"
        case .pretwa: "बिहार"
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
        case .meru: "Number pyramid"
        case .pretwa: "Circle-board capture tactics"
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
        case .meru: "triangle.tophalf.filled"
        case .pretwa: "circle.circle"
        }
    }

    /// Filter the real catalogue by its existing Roman, regional-script and
    /// English names. No engine identity, route or save is changed by search.
    static func matching(_ query: String, locale: Locale = .current) -> [Self] {
        let terms = searchTerms(query, locale: locale)
        guard !terms.isEmpty else { return available }
        return available.filter { family in
            let categories = PracticeTrail.allCases.filter { $0.families.contains(family) }.map(\.name)
            let names = ([family.name, family.regionalName, family.description] + categories).joined(separator: " ")
            let haystack = searchTerms(names, locale: locale).joined(separator: " ")
            return terms.allSatisfy { haystack.contains($0) }
        }
    }

    private static func searchTerms(_ value: String, locale: Locale) -> [String] {
        let folded = value.precomposedStringWithCanonicalMapping
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: locale)
            .replacingOccurrences(of: "’", with: "")
            .replacingOccurrences(of: "'", with: "")
        let separators = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters).union(.symbols)
        return folded.components(separatedBy: separators).filter { !$0.isEmpty }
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
        case .numbers: [.magic, .pandiagonal, .meru]
        case .patterns: [.loop]
        case .strategy: [.hunt, .knight, .mill, .pretwa]
        case .seeds: [.relay]
        }
    }
}
