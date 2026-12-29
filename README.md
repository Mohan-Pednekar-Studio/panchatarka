# PanchaTarka • पंचतर्क

An India-focused logic puzzle game for players everywhere. A sister game to PentaStellar, with distinctly Indian puzzle traditions, original storytelling and the living banyan as the visual and progression motif.

This is a development scaffold, not a playable game or a product release. No public distribution, purchases, cloud or competitive provider integrations are enabled. The native developer shells are deliberately minimal; visual direction and gameplay will be designed separately rather than copied from PentaStellar.

- `ios/`: native SwiftUI shell; generate using XcodeGen and run in a simulator.
- `android/`: native Android shell; build using compatible Gradle and Android SDK.
- `config/product.json`: product identity and isolated namespaces.
- `docs/PRODUCT.md`: product architecture and launch gates.
- Shared puzzle engine: [PuzzleCore](https://github.com/mohanpednekar/puzzlecore). Pin a reviewed commit when the neutral engine boundary and Android bridge are ready.

Local scaffold checks: `node --test tools/scaffold.test.mjs`.

Publicly visible source; not open-source licensed. See [LICENSE](LICENSE).
