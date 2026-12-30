# Local daily verification

The daily screen is not wired; local practice and its saves remain independent. The pure persistence adapter returns conditional byte-CAS commands with monotonically increasing revisions. A future durable backend must compare and replace atomically, then reopen/replay the admitted record after success or conflict. Resolve the pinned timezone from the authoritative profile record before opening a day; never repin silently on travel.

Routine Linux PR checks run focused daily and persistence adapter tests. The heavier coverage probe is explicitly opt-in:

```sh
PANCHATARKA_FULL_DAILY_COVERAGE=1 swift test --jobs 2 --filter LocalDailyCoverageTests
```

It exercises 14 consecutive pinned IST civil days for each eligible Beginner/Easy band, actual generation and replay twice, comparing accepted board payloads and JSON ledger round trips, all seven families represented. It logs requested/accepted seed and recipe, fails on any missing or unqualified board and skips normally. No Mac required. Sample coverage is not proof all future dates work: a generation miss keeps the slate unavailable rather than substituting a lower band.

A changed engine pin, family list, selection algorithm or calibration requires deliberate version/admission migration. Stored days with incompatible admission records must not be silently overwritten.
