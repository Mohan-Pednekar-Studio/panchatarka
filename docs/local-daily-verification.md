# Local daily verification

The daily screen is not wired; local practice and its saves remain independent. The pure persistence adapter returns conditional byte-CAS commands with monotonically increasing revisions. A future durable backend must compare and replace atomically, then reopen/replay the admitted record after success or conflict. Resolve the pinned timezone from the authoritative profile record before opening a day; never repin silently on travel.

Routine Linux PR checks run focused daily and persistence adapter tests. The heavier coverage probe is explicitly opt-in:

```sh
PANCHATARKA_FULL_DAILY_COVERAGE=1 swift test --jobs 2 --filter LocalDailyCoverageTests
```

It exercises 14 consecutive pinned IST civil days for each eligible Beginner/Easy band, actual generation and replay twice, comparing accepted board payloads and JSON ledger round trips, all seven families represented. It logs requested/accepted seed and recipe, fails on any missing or unqualified board and skips normally. No Mac required. Sample coverage is not proof all future dates work: a generation miss keeps the slate unavailable rather than substituting a lower band.

A changed engine pin, family list, selection algorithm or calibration requires deliberate version/admission migration. Stored days with incompatible admission records must not be silently overwritten.

## Local file backend (not connected to native UI)

`LocalDailyFileStore` implements the adapter's byte-CAS contract using a fixed `PanchaTarkaLocalDaily-v1` child of an existing app-private parent directory. It accepts only canonical profile/daily keys, encodes them as a single bounded reversible hex filename and verifies a versioned key-bound checksummed envelope plus the record's own day/band identity. Missing files are distinct from malformed, unsafe or corrupt records. A process-wide lock serializes CAS even across backend instances in the same process; a complete private temporary file is synchronized and atomically renamed. The backend never consults practice save keys or app state. A partial uncommitted staging file is ignored on reopen and no unrelated directory entries are swept.

Focused tests run against isolated temporary directories and cover reopen, simulated interruption before rename, successful actual solved-board persistence, stale-editor CAS race, checksum/key mismatch, path traversal and symlink rejection. These are process-local and simulated-interruption proofs, not guarantees about simultaneous independent processes, App Groups, remote sync, hostile modification or power-loss persistence. Native UI wiring and its iOS sandbox integration remain separate.

## Typed app-side coordinator (not connected to native UI)

`LocalDailyCoordinator` accepts a caller-supplied app-private parent and explicit clock. It resolves first-use timezone by CAS, rereads the authoritative winner, and keeps existing profile immutable. It prepares the actual five-board slate off the UI executor and caches only the pinned civil day's supported bands, then persists/reopens admission before exposing a ready session. Each typed session token contains the exact admission and committed revision; snapshots contain existing typed player state, not solution or completion flags. Each record rereads/replays durable state, rejects stale day or mismatched board, handles identical persisted duplicate idempotently, and reports stale conflicting edits without merging arbitrary moves. An uncertain CAS error is reconciled by actual reread: no saved-byte proof means no success. If day changes during I/O, no old-day ready/completion is returned; a late old-key atomic write cannot credit a new day. Local wall-clock trust is limited; none of this is competitive or cross-device authority.

Tests exercise actual isolated file backend, first-pin/admission races, real typed engine inputs across all seven families, reopening, duplicate/invalid/stale edits, simulated pre/post-commit CAS failures and rollover during I/O. Native board adapters, UI, streak/repair rules, account sync, and commerce remain separate.

## Pure daily board adapters (no native surface activation)

`LocalDailyBoardAdapter` restores a committed ready slot only when its exact accepted family, recipe, difficulty and seed match the admission receipt and existing engine replay. Seven typed move/undo routes delegate to existing session logic, never practice generation or saving. An action returns an immutable candidate board and base revision without changing committed presentation. On coordinator response, keep candidate transient undo state and actual tactical transition only for a saved/unchanged higher revision whose authoritative payload exactly matches; otherwise reload real replay or mark unavailable. Conflict never animates/credits a rejected candidate. Numeric/loop undo remains transient on restore as in practice; tactical inputs reconstruct actual undo where supported.

Focused tests exercise every actual Easy family through move, candidate adoption, undo and restore across civil days, real tactical transitions, malformed receipt and wrong-family rejection, stale-token/conflict reconciliation, and a real file-backed coordinator candidate/undo/reopen round trip. No user-facing daily UI is present in this slice.
