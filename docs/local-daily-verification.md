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
