import Foundation
import PuzzleMechanics

/// Validate the single shared public web/native capability contract against
/// the actual existing native routes. Unknown/missing fields or a band drift
/// fail closed. Internal Dev does not use this public admission policy.
enum NativePublicProfile {
    private struct Manifest: Decodable {
        let schemaVersion: Int
        let `public`: [String: Bool]
        let publicPractice: [String: [Difficulty]]
    }

    static func isAdmitted(bundle: Bundle) -> Bool {
        guard let url = bundle.url(forResource: "release-profiles", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return false }
        return isAdmitted(data: data)
    }

    static func isAdmitted(data: Data) -> Bool {
        guard let manifest = try? JSONDecoder().decode(Manifest.self, from: data),
              manifest.schemaVersion == 1 else { return false }
        let required: [String: Bool] = [
            "soloPractice": true, "localSaves": true, "daily": false,
            "commerce": false, "advertising": false, "accounts": false,
            "cloudSync": false, "multiplayer": false, "liveCompetition": false
        ]
        guard manifest.public == required else { return false }
        let routeBands: [String: [Difficulty]] = [
            PracticeFamily.magic.rawValue: MagicSquareSession.supported,
            PracticeFamily.pandiagonal.rawValue: PandiagonalSession.supported,
            PracticeFamily.hunt.rawValue: HuntPracticeGenerator.supportedDifficulties,
            PracticeFamily.loop.rawValue: LoopPracticeGenerator.supportedDifficulties,
            PracticeFamily.knight.rawValue: KnightPracticeState.supported,
            PracticeFamily.relay.rawValue: RelaySowingPracticeGenerator.supportedDifficulties,
            PracticeFamily.mill.rawValue: MillPlacementGenerator.supportedDifficulties
        ]
        return Set(routeBands.keys) == Set(PracticeFamily.publicCases.map(\.rawValue))
            && manifest.publicPractice == routeBands
            && routeBands == Dictionary(uniqueKeysWithValues: PracticeFamily.cataloguePublicBands.map { ($0.key.rawValue,$0.value) })
    }
}
