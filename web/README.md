# PanchaTarka public solo web build

The public root `/` is a lightweight informational landing page without a game worker or launch modal. `/web/` describes browser and home-screen/PWA options honestly; it does not launch the game. `/play/` is the only playable preview. The slashless `/web` and `/play` paths canonicalize to their own slash versions, and local game saves retain the same origin entitlement. `/ios/` and `/android/` describe the actual not-yet-public platform releases without store/beta links. Slashless and legacy index paths resolve to their respective pages. A top-level 404 page prevents SPA fallback for unknown routes. No service worker is registered.

This is a minimal static game: seven existing native practice families, exactly their presently supported on-demand difficulty bands, local browser saves, undo, confirmed same-puzzle Restart, a dismissible testing-only/progress-transfer notice shown once each page launch, and freely visible basic rules. No accounts, payments, ads, cloud save, multiplayer or competition. No daily feature in this public profile. This is not a PWA service worker or hosted gameplay API.

`config/release-profiles.json` is the explicit public capability/puzzle-band profile and documents the current internal Dev distinction. The web build consumes it for a generated Swift allowlist and the visible browser difficulty selector; a mismatch fails the build. The separate local-only iOS Public configuration validates this same manifest against the actual native engine route bands, then offers local practice directly with no daily state or route. Internal Dev retains its existing Today, Explore and Collection experience. Android route availability and device-verification status are tracked separately in [the Android practice guide](../android/README.md); do not infer full public Android parity from this web or iOS proof. No public native distribution workflow is enabled. Internal daily remains available and no source is removed. Unimplemented commerce, ads, accounts, sync, multiplayer and competition remain off in both profiles today; their future internal use must be deliberately enabled, never inferred by the web shell.

## Engine and static build

- `prepare.mjs` creates an ignored Swift package by copying the eight existing pure practice model files from iOS source into the package. They are not revised or forked. The package uses the exact neutral `PuzzleMechanics` pin in product.json. The web bridge serializes visible state and input-only native snapshots, not answers. All moves and replay use the existing engine/session implementations. Browser RNG chooses fresh seeds; no catalog of hardcoded production seeds. Corrupt or cross-band snapshots fail closed; explicit New replaces a saved board only after confirmation. Local storage failure is visibly reported.
- Build in Linux using the exact Swift 6.4.4 WebAssembly SDK and same pinned JavaScriptKit/WASI shim pattern used by the existing global game. No Mac runner, server or external gameplay service. The static user interface itself is vanilla JS, HTML and CSS. The browser worker initializes the WebAssembly engine and performs generation/edits off the UI thread.
- `node prepare.mjs host` and `swift build --package-path .build-work/host -c release` compile the pure host bridge. `node --test tests/host.test.mjs` verifies real moves, replay, corrupt-save rejection, and actual solve from visible clues. An explicitly supplied local exact source path is permitted only in the isolated host-test mode, not the WASM build.
- `node prepare.mjs wasm`; from `.build-work/wasm`, run `swift package --swift-sdk swift-6.4.4-RELEASE_wasm js -c release`; from web, run `node build-static.mjs`. The generated WASI shim is bundled locally; a worker does not depend on document import maps. The raw Swift WASM is larger than the static hosting limit. Deterministic gzip with bounded opaque binary parts proves exact decompression and per-part SHA-256 before the raw file is removed; the worker passes the verified decompressed Response directly into the existing Swift JavaScriptKit bridge. Never publish an incomplete directory or a raw oversized WASM.
- `npm ci --ignore-scripts`, `npx playwright install --with-deps chromium`, `npx playwright test` prove the per-launch notice, all seven actual generated browser routes and save reload through visible controls against the **WASM** artifact. The dev-only test dependency is not shipped. The Linux workflow uploads a static artifact only after both host and actual WASM browser proofs pass. The separately gated publishing job described below is disabled by default.

Restart beside the puzzle title clears only the active puzzle’s player inputs and undo history, using its existing native model and exact accepted recipe/seed. It never generates a replacement or follows an unsubmitted chooser selection. The separate New puzzle action still replaces a saved practice only on confirmation. Host checks exercise every admitted family/band and normal browser interaction verifies confirmation, cancellation and reload; the isolated internal profile uses the same controls and its existing portable model’s restart.

No release identity, signing, native source, Android installation, or provider state is changed. This web copy must not be called shipped or available until the actual WASM archive, browser proof, static artifact contents, and chosen public hosting are verified. Local host/DOM proof cannot establish WASM runtime availability or actual visual rendering.

## Static production hosting

After protected main integration, the existing Linux web proof seals the actual browser-tested artifact with `release-features.json`: product, production-only capabilities, source commit SHA, proof run/attempt, every static file's byte count and SHA-256. Schema 2 requires landing assets, exact route canonicalization and the nested game tree; an existing schema 1 receipt is accepted only for previous-deployment verification, never as the new candidate. Assets over the free Pages 25 MiB limit, mismatched bytes/profile, missing or mismatched compressed WASM and unexpected paths fail closed. A receipt is not evidence of a live deployment.

Publishing requires the exact canonical repository ID, main push/manual run, all proof checks green, independent read-only admission of exact protected main CI (workflow 473225668, scaffold and engine-practice), and `PANCHATARKA_PUBLIC_WEB_READY=true` (repository variable, deliberately unset until hosting is approved/connected). The dedicated publishing job alone receives `contents: write` via its built-in GitHub token; it verifies the artifact and current main, serializes publishing and updates only `web-production` (root `public/`), with no force push or PAT. A superseded or not-yet-green proof does not publish; use a fresh workflow dispatch against current main once its push CI is green if necessary. Existing branch contents, receipt, history and same-source artifact identity are validated before replacement.

Connect the separate free Cloudflare Pages project to `web-production`, build command empty, output directory `public`, no preview branches, paid services, Workers, backend, secrets or native signing. Confirm actual provider build and public source receipt/hash before attaching the custom domain or claiming availability. Publishing the PR itself does not change hosting state or native release configuration.

### Isolated full-catalogue internal web test

This is not a deployment or production receipt. It uses the same native
portable practice model, exact pinned PuzzleCore, and browser controls as the
released shell, with an explicit internal profile and separate local save keys.
The public build still exposes only the configured released families.

```sh
node prepare-internal.mjs host
swift build --package-path .build-work/internal-host -c release
node --test tests/internal-host.test.mjs
node prepare-internal.mjs wasm
(cd .build-work/internal-wasm && swift package --swift-sdk swift-6.4.4-RELEASE_wasm js -c release)
node build-static.mjs --internal
npx playwright test --config playwright.internal.config.mjs
```

The output is `.build-work/internal-dist`, never `web/dist`. Its profile
marker makes it ineligible for the ordinary production receipt. The internal
engine obtains its catalogue from the same product families and neutral
engine capability inventory as other internal platforms; no duplicate
generators, rules, solutions or difficulty tables are implemented in JS.
