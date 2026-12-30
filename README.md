# PanchaTarka • पंचतर्क

An India-focused logic puzzle game for players everywhere. A sister game to Puzzall, with distinctly Indian puzzle traditions, original storytelling and the living banyan as the visual and progression motif.

This is an internal development preview, not a public release. iOS includes local Bhadra Ganita (Magic Square), Sarvatobhadra (Pandiagonal Magic Square), Aadu Puli Attam (Goat & Tiger tactical practice), Pulli Kolam-inspired single-loop practice, Turagapada (Knight’s Tour), Pallanguzhi-inspired seed-sowing tactics, and Navakankari placement tactics, each in at least two proof-calibrated difficulty bands; Android remains a non-playable shell while the native bridge is validated. No public distribution, purchases, cloud or competitive provider integrations are enabled. The theme and native presentation are specific to PanchaTarka.

- `ios/`: native SwiftUI practice preview; generate using XcodeGen and run in a simulator.
- `android/`: native Android shell; build using compatible Gradle and Android SDK.
- `config/product.json`: product identity and isolated namespaces.
- `docs/PRODUCT.md`: product architecture and launch gates.
- `docs/puzzle-difficulty-matrix.md`: supported practice difficulty bands.
- Shared puzzle engine: [PuzzleCore](https://github.com/Mohan-Pednekar-Studio/puzzlecore). iOS pins the reviewed neutral PuzzleMechanics target at the exact revision listed in product.json. Android bridge remains separate.

Local scaffold checks (and run swift test -c release for the real engine practice): `node --test tools/scaffold.test.mjs`.

Publicly visible source; not open-source licensed. See [LICENSE](LICENSE).
