# PanchaTarka: Indian Puzzles • पंचतर्क

An India-focused logic puzzle game for players everywhere. A sister game to Puzzall, with distinctly Indian puzzle traditions, original storytelling and the living banyan as the visual and progression motif.

This is an internal development preview, not a public release. iOS includes local Bhadra Ganita (Magic Square), Sarvatobhadra (Pandiagonal Magic Square), Aadu Puli Attam (Goat & Tiger tactical practice), Pulli Kolam-inspired single-loop practice, Turagapada (Knight’s Tour), Pallanguzhi-inspired seed-sowing tactics, and Navakankari placement tactics (plus, in internal builds only, a Meru Prastara-inspired number pyramid, the Pretwa, Dash Guti and Terhüchü capture tactics, Bagh Bandi, Vai Lung Thlan and a Chakravyuha ring maze), each in two to five proof-calibrated difficulty bands; Android remains a non-playable shell while the native bridge is validated. No public distribution, cloud or competitive provider integrations are enabled. The internal iOS build offers hints from a balance that a watched Google test video tops up, with one remove-ads purchase ([monetisation](docs/MONETISATION.md)). The theme and native presentation are specific to PanchaTarka.

- `ios/`: native SwiftUI practice preview, requires iOS/iPadOS 26 or later; generate using XcodeGen and build with Xcode 27. Devices on older OS versions cannot install this new app build.
- `android/`: native Android shell; build using compatible Gradle and Android SDK.
- `config/product.json`: product identity and isolated namespaces.
- `docs/PRODUCT.md`: product architecture and launch gates.
- `docs/puzzle-difficulty-matrix.md`: supported practice difficulty bands.
- Shared puzzle engine: [PuzzleCore](https://github.com/Mohan-Pednekar-Studio/puzzlecore). iOS pins the reviewed neutral PuzzleMechanics target at the exact revision listed in product.json. Android bridge remains separate.

The independent Foundation-based `PanchaPlay` package retains its portable platform requirement for local verification; this is not the app deployment minimum.

Local scaffold checks (and run swift test -c release for the real engine practice): `node --test tools/scaffold.test.mjs`.

Publicly visible source; not open-source licensed. See [LICENSE](LICENSE).

### Local-only public native preparation

The XcodeGen `PanchaTarka Public` scheme uses the dedicated release-style Public configuration and the shared `config/release-profiles.json` admission contract. It opens the real collection and existing solo boards with local saves only; it never instantiates the daily model. The existing `PanchaTarka` Debug/Release scheme used by Internal Dev and its TestFlight workflow is unchanged. Do not install the local Public build over an existing Internal Dev save or distribute it; bundle identity is deliberately unchanged, and actual unsigned/device/archive verification is still pending. See [the Android practice guide](android/README.md) for independently implemented routes and device-verification status; this iOS change establishes no Android parity claim.
