# One PanchaTarka product catalogue

config/puzzle-catalogue.json is the product selection manifest. It preserves
the fourteen native practice families, seven public families and exactly
their existing 24 public family/band pairs and 17 internal-preview pairs (41 total). Target platforms express the
owner's parity goal, not platform release approval.

The generated internalPreview, cataloguePublicBands and cataloguePreviewBands
in PracticeCatalog.swift, publicPractice in config/release-profiles.json, and
Android ProductPracticeBands come from the same manifest. The ordinary
Android public band accessor still excludes previews; the internal transport
and visible regional level buttons use its generated internal selector. Portable Apple and internal WASM selectors intersect the generated public/preview
bands with validated actual neutral routes; the phone preview selectors intersect
that admission with their native supported bands too. A missing, malformed or
unroutable descriptor fails closed without a fallback generation. The independent
Swift test compares the generated preview selection to every actual qualified
shared engine route so an engine update cannot silently leave Android behind. Native Public admission still verifies every generated band
against its actual engine route. The public web preparation and existing
production receipts validate the same profile. Other release switches remain
unchanged; no internal family, provider or commerce feature is enabled in
public.

Run tools/generate-puzzle-catalogue.mjs to regenerate, or --check in CI.
The catalogue specifies product selection, not a second implementation of
mechanics. Native Swift and WASM already use pinned PuzzleMechanics, Android
uses the separate compiled Swift C/JNI pin. Reconcile those pins through
exact fixtures, use the shared engine capability descriptor and actual
renderer coverage reports to close platform gaps. All fourteen families and forty-one internal bands are present in the shared
Mac/TV/Vision/Watch source practice host and isolated internal browser. Native
signing, platform interaction and Android physical device proof remain distinct
release gates; no public preview promotion is implied.
