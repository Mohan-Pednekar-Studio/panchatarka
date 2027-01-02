import Foundation
import PuzzleMechanics

/// The initial native navigation catalog. Every family below has a local,
/// engine-backed practice implementation. This is not a daily schedule or
/// a progression/unlock manifest.
enum PracticeFamily: String, CaseIterable, Hashable, Identifiable, Codable, Sendable {
    case magic, pandiagonal, hunt, loop, knight, relay, mill, meru, pretwa, dashGuti, terhuchu, baghBandi, vaiLungThlan, chakravyuha

    var id: Self { self }

    /// Generated from config/puzzle-catalogue.json by tools/generate-puzzle-catalogue.mjs.
    /// Families still on internal builds only; not in the public profile.
    static let internalPreview: Set<Self> = [.meru, .pretwa, .dashGuti, .terhuchu, .baghBandi, .vaiLungThlan, .chakravyuha]
    static let cataloguePublicBands: [Self: [Difficulty]] = [.magic: [.beginner, .easy, .medium, .hard, .expert], .pandiagonal: [.beginner, .easy, .medium, .hard], .hunt: [.beginner, .easy, .medium], .loop: [.beginner, .easy], .knight: [.beginner, .easy, .medium, .hard], .relay: [.beginner, .easy, .medium], .mill: [.beginner, .easy, .medium]]
    // Exact qualified preview bands used to generate the other platform selectors.
    static let cataloguePreviewBands: [Self: [Difficulty]] = [.meru: [.beginner, .easy], .pretwa: [.beginner, .easy, .medium], .dashGuti: [.beginner, .easy, .medium], .terhuchu: [.beginner, .easy, .medium], .baghBandi: [.beginner, .easy], .vaiLungThlan: [.beginner, .easy, .medium], .chakravyuha: [.beginner]]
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
        case .dashGuti: "Dash Guti"
        case .terhuchu: "Terhüchü"
        case .baghBandi: "Bagh Bandi"
        case .vaiLungThlan: "Vai Lung Thlan"
        case .chakravyuha: "Chakravyuha"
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
        case .dashGuti: "वाराणसी"
        case .terhuchu: "Nagaland"
        case .baghBandi: "Bengal"
        case .vaiLungThlan: "Mizoram"
        case .chakravyuha: "Haryana"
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
        case .dashGuti: "Two-triangle capture tactics"
        case .terhuchu: "Angami Naga capture tactics"
        case .baghBandi: "Trap the tigers"
        case .vaiLungThlan: "Mizo seed capture"
        case .chakravyuha: "Ring maze"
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
        case .dashGuti: "hourglass"
        case .terhuchu: "square.grid.2x2"
        case .baghBandi: "pawprint"
        case .vaiLungThlan: "circle.grid.2x2"
        case .chakravyuha: "target"
        }
    }

    /// The capture-by-leaping board behind a family, if it is one.
    var leapGame: LeapGame? {
        switch self {
        case .pretwa: .pretwa
        case .dashGuti: .dashGuti
        case .terhuchu: .terhuchu
        default: nil
        }
    }

    init(_ game: LeapGame) {
        switch game {
        case .pretwa: self = .pretwa
        case .dashGuti: self = .dashGuti
        case .terhuchu: self = .terhuchu
        }
    }

    /// What ties a board to its place, no stronger than the source read.
    var note: String {
        switch self {
        case .pretwa: "H.J.R. Murray's 1952 history of board games records Pretwa as a game from Bihar."
        case .dashGuti: "Board researchers reported finding Dash Guti boards only at Sheetala Ghat in Varanasi, Uttar Pradesh."
        case .terhuchu: "J.H. Hutton recorded Terhüchü among the Angami Nagas of Nagaland in 1921. He leaves some rules open: here capturing is optional, one stone a turn, and each side starts on its two nearest rows."
        case .baghBandi: "Bagh Bandi is said to come from Lower Bengal."
        case .vaiLungThlan: "Vai Lung Thlan is a seed game played by the Mizo people."
        case .chakravyuha: "Named for the Chakravyuha, the ringed battle formation of the Mahabharata's war at Kurukshetra, in today's Haryana. It was a formation, not a historical puzzle; this maze is our own."
        case .pandiagonal: "A square of this kind is carved at the Parshvanatha temple in Khajuraho, Madhya Pradesh."
        case .mill: "Boards for this game are carved at Vadnagar in Gujarat, Gudimallam in Andhra Pradesh and Ellora in Maharashtra."
        case .hunt: "A tigers-and-goats board is carved at the Kailasa temple in Ellora, Maharashtra."
        case .knight: "In Mysore, Karnataka, Krishnaraja Wodeyar III composed knight's tours, including a magic tour dated 1852."
        case .relay: "Telugu speakers play this family of sowing games as Vamana Guntalu."
        case .magic, .loop, .meru: ""
        }
    }

    /// Roman-script equivalents of geographic labels, for keyboards without
    /// the regional script. Search only; never change the displayed label or ID.
    var searchAliases: [String] {
        switch self {
        case .pretwa: ["Bihar"]
        case .dashGuti: ["Varanasi"]
        default: []
        }
    }

    /// Filter the real catalogue by its existing Roman, regional-script and
    /// English names. No engine identity, route or save is changed by search.
    static func matching(_ query: String, locale: Locale = .current) -> [Self] {
        let terms = searchTerms(query, locale: locale)
        guard !terms.isEmpty else { return available }
        return available.filter { family in
            let categories = PracticeTrail.allCases.filter { $0.families.contains(family) }.map(\.name)
            let names = ([family.name, family.regionalName, family.description] + family.searchAliases + categories).joined(separator: " ")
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
        case .patterns: [.loop, .chakravyuha]
        case .strategy: [.hunt, .knight, .mill, .pretwa, .dashGuti, .terhuchu, .baghBandi]
        case .seeds: [.relay, .vaiLungThlan]
        }
    }
}
