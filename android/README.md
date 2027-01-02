# PanchaTarka Android internal development

Android local practice uses the neutral engine. Sarvatobhadra (सर्वतोभद्र) is a 4×4 practice board with two mechanically supported levels, real clues and rule conflicts, and a native generator/evaluator. A separate internal non-exported Android graph Activity implements Aadu Puli Attam and Pulli Kolam with the existing graph mechanics. No account, commerce, competitive scoring or provider state is implemented. Bhadra Ganita (भद्रगणित, Magic Square) now has a normal visible internal development route using the separate schema-2 adapter and private family record. Turagapada (तुरगपद, Knight’s Tour) also has a normal visible internal route with its own schema-2 family record. Pallanguzhi (பல்லாங்குழி, seed-sowing tactics) has a separate visible internal route using the real schema-2 tactical session and family record. Navakankari (ಸಾಲು ಮನೆ ಆಟ, Nine Men’s Morris placement tactics) also has an independent visible internal route. Meru Prastara (मेरु प्रस्तार, Number Pyramid) adds an eighth visible Android practice route: five centered rows, fifteen stones, accessible values and normal keyboard entry from 1 to 144, with a separate private record. The original seven entry points remain. Exact package/device validation is required for changes. The local practice resumes its last accepted board across Activity recreation and
relaunch through private local storage; this behavior is implemented but still
requires actual Android storage and device verification.

## Engine provenance and local build

PuzzleCore revision `eaee8d111b322d4e0e63c318075edf1d2ac93ba7` from `Mohan-Pednekar-Studio/puzzlecore` is pinned separately for this Android slice. The engine's existing `practice_wire_v1_handle` and JNI `handlePractice(byte[])` are used without exposing its solution, writing a duplicate solver or using the older board protocol. Requests preserve seed identity as canonical unsigned decimal. Each practice Activity serializes its mechanics work on a dedicated background executor and accepts a candidate entry only after the engine returns a matching practice identity and the private storage boundary verifies the commit. The Android source/package identities are unchanged. The V2 C/JNI interfaces are separately pinned and audited; Bhadra, Turagapada, Pallanguzhi and Navakankari use the existing schema-2 adapter and separate private input-only family stores. Sarvatobhadra and graph practice keep their original V1 wire. No accounts, purchases, provider integrations or public release are enabled.

For a pre-provisioned Linux Android toolchain matching PuzzleCore's reviewed release: official Swift 6.4.4 host, exact verified Android SDK bundle and NDK r30 (30.0.16248370), API 26; Android SDK platform 35 and AGP 8.7.3's compatible Gradle/JDK are also required. Start from a clean checked-out engine revision and a fresh existing scratch directory containing its already verified `swift-sdks` directory, then run:

```sh
export ANDROID_NDK_HOME=/path/to/installed/ndk/30.0.16248370
bash android/tools/prepare-engine.sh /path/to/PuzzleCore /path/to/scratch
cd android
gradle :app:assembleDebug
```

The upstream cross-link probe builds arm64-v8a and x86_64; the staging script calls the exact pinned upstream closure/16 KiB ELF auditor and copies only the audited runtime dependencies into ignored `app/build/puzzlecore`. It also copies the exact small Java bridge from the engine checkout. Pre-build checks verify all prepared hashes and reject stale, missing or extra staged native objects. No generated binaries are checked into Git. No installer, licensing, credentials or upload action is included.

Before asserting Android usability: assemble the local APK, inspect its packaged native ABI closure and ZIP alignment with official SDK tools, then test cold startup and both levels on emulator/physical Android, screen reader, rotation, memory and release shrinker behavior. Do not publish or enable release automation on host evidence.

## Linux host proof

Run `bash android/tools/host-smoke.sh ENGINE JNI_INCLUDE JNI_PLATFORM_INCLUDE EMPTY_SCRATCH` with a clean exact engine checkout, compatible host Swift compiler, C compiler, official OpenJDK 21 `jni.h` and platform `jni_md.h`, and Java runtime exposing `jdk.compiler`. It builds actual C and JNI host libraries; the typed test-only Swift oracle produces fixture solutions into scratch, never into the Android app. The Python C test and the same Java transport the Activity uses exercise both levels, deterministic replay, rule conflicts, wrong-given rejection, completion, and unsigned seed precision. Host proof is not Android SDK compilation, an APK, emulator/device proof, or release readiness.


## Deliberate unsigned Ubuntu package proof

The `Android consumer package proof` workflow runs on PRs from the same
repository that change its workflow, Android application source/resources,
Gradle build definitions, Android tooling or the graph host contract test,
or on explicit manual dispatch. Documentation-only and iOS-only changes do
not run this proof. Its standard Ubuntu runner must already provide
API 35, SDK build tools 34.0.0 and 35.0.0, the actual neutral engine's
NDK r30 and Java 17. Gradle 8.9 or a compatible installed 8.x is preferred.
When the standard runner supplies Gradle 9.x instead, the workflow obtains
the official Gradle 8.9 binary-only distribution into disposable scratch at
`https://services.gradle.org/distributions/gradle-8.9-bin.zip`, verifies the
published [SHA-256](https://gradle.org/release-checksums/)
`d725d707bfabd4dfdc958c624003b3c80accc03f7037b5122c4b1d0ef15cecab`
before unpacking/executing, and performs no system installation. It stops on
missing Android SDK/NDK/JDK, never installing them or accepting licenses.
AGP 8.7.3 remains unchanged; see [its compatibility table](https://developer.android.com/build/releases/agp-8-7-0-release-notes).
It uses the neutral engine's exact reviewed cross-link workflow inputs (engine
`eaee8d111b322d4e0e63c318075edf1d2ac93ba7`, its
`.github/workflows/android-mechanics-probe.yml` Git blob
`827b741bd2558e9b1233e34e557d7723959edb94`), including the checksummed
official Swift SDK and digest-pinned image. Public Maven dependencies for the
existing pinned AGP are fetched on the disposable runner if absent; no
dependency, plaintext app binary or cache is uploaded. The default path
retains no binary.

Only this proof passes `-PunsignedConsumerProof=true`; the property rejects
any requested tasks other than the single `:app:assembleDebug` invocation.
It disables debug signing for that invocation and selecting the runner's already verified r30 for AGP
packaging instead of its older, unavailable default NDK. Ordinary debug and
release configuration are unchanged. The workflow inspects the unsigned APK from the exact checked-out
consumer SHA: both native ABIs must match the audited closure, all packaged
ELF objects must retain 16 KiB load alignment and expected exports, and all
native ZIP entries must be stored/uncompressed. It runs the official SDK
[zipalign verification](https://developer.android.com/tools/zipalign)
with 16 KiB page alignment; it does not modify or publish the APK.
The ordinary proof rejects signatures, does not expose a credential, does not
install additional SDKs or accept new licenses, and uploads nothing. An emulator or
physical-device launch would need a separately authorized signed development
package and verified runtime toolchain. Static packaging remains distinct from
device execution, runtime page-size proof and release readiness.


## Optional encrypted device-test handoff (not a release)

Default off. Only a deliberate first-attempt manual dispatch by the owner,
on the protected canonical main ref and exact requested commit, can enter
the optional handoff. Its unsigned package proof still runs unchanged before
an ephemeral seven-day debug-only signer is generated. No Play/Apple key,
Firebase credential, account, environment secret, paid runner, license
acceptance or automatic test is involved. No other job or trigger is added.
The approved budget is one ordinary Ubuntu job, existing 30-minute timeout;
do not rerun or repeatedly dispatch without explicit review.

On a private receiving machine (never the public repo or workflow), generate
a fresh RSA-3072 encryption recipient certificate and private key:

```sh
umask 077
openssl req -x509 -newkey rsa:3072 -keyout recipient.key -out recipient.pem \
  -days 1 -subj '/CN=PanchaTarka private device-test recipient'
openssl x509 -in recipient.pem -outform DER -out recipient.der
sha256sum recipient.der
base64 -w0 recipient.der
```

Pass only the DER base64 and its lowercase SHA-256 fingerprint, alongside
the exact reviewed full main commit, to the manual encrypted option. The
recipient private key never enters GitHub or any other service. The handoff
checks the canonical certificate, owner/ref/attempt/source, signs separately
with v2/v3 (API26+) using a throwaway debug-only key, checks actual APK
signature and certificate fingerprint, 16 KiB alignment, package/API/permission
identity, all ZIP member names, bytes and compression methods; its receipt
records the unsigned/signed APK hashes, package, source, engine, run/attempt
and recipient certificate fingerprint. The temporary signing key, plaintext
APK and bundle are removed from ephemeral runner scratch; the only uploaded
file is the CMS envelope, one-day retention. Public repository artifacts
remain publicly downloadable: **ciphertext is not private storage.** CMS
AuthEnvelopedData encrypts with AES-256-GCM and wraps the random content key
to RSA-3072 using RSA-OAEP with SHA-256/MGF1-SHA256. This protects encrypted
contents but does not authenticate the sender; verify the exact canonical
GitHub run, source, attempt, artifact ID and outer artifact SHA-256 first.

After obtaining and verifying the exact artifact ZIP, require its only file
to be `panchatarka-device-test.cms`. Decrypt in private disposable scratch
using OpenSSL 3, never using partially decrypted output when the command
fails (delete it instead):

```sh
umask 077
openssl cms -decrypt -binary -inform DER -in panchatarka-device-test.cms \
  -recip recipient.pem -inkey recipient.key -out private-payload.zip
```

Read the inner archive only after successful authenticated decryption, with
exact expected members `panchatarka-device-test.apk` and `receipt.json`,
without arbitrary paths or duplicate entries. Verify receipt source, engine,
run/attempt, signer and recipient fingerprint against the approved run;
verify signed SHA-256/size and APK package/SDK/permission identity, signature
with `apksigner verify --verbose --print-certs`, and alignment with
`zipalign -c -P 16 -v 4` on an authorized installed Android toolchain. This
local receiving-machine verification is separate from runner proof. Remove
the decrypted bundle and recipient key when no longer needed; a debug APK
signed with an ephemeral key is not an upgrade path for future Play versions.
No upload or actual device test is part of this workflow. Those are separate
authorized operations. A successful encrypted transport is not device,
release, or runtime proof.

The existing cheap Linux scaffold gate repeats the real OpenSSL regression
at 1 MiB, including valid/wrong recipient, altered tag, exact source/owner
gates, ZIP payload parity and strict v2/v3 single-signer report requirements.
For the observed 135,229,450-byte APK size, run the same test with
`PANCHA_CRYPTO_FULL_SIZE=1`. These tests do not pretend to sign or install
a real APK without the Android SDK.


## Durable local practice contract

This section describes the independent Sarvatobhadra V1 record; graph and
Bhadra family records are described below. No daily/league, account, commercial,
cloud or cross-platform state is involved. A version-1 private
`getNoBackupFilesDir()` [native storage](https://developer.android.com/reference/android/content/Context#getNoBackupFilesDir())
record is limited to 192 bytes: canonical difficulty, unsigned decimal seed and
16 accepted entries (0 means blank), plus a fixed family/version header and a
derived SHA-256 checksum for accidental corruption detection. No separate
givens, stored solution, reward, solved flag, provider ID or name is recorded.
The engine's recipe 1 is implied by the format; any incompatible future recipe
must use a new record version and reviewed migration. This checksum is not
authentication against a hostile modified client.

The app uses Android's [AtomicFile](https://developer.android.com/reference/android/util/AtomicFile)
under a single process-wide serial executor (the platform API itself does not
provide locking). A new board or edit must first be accepted by the real
mechanics, compare against the currently committed record, sync its bytes,
complete the platform atomic rename, and pass exact read-back comparison before
a change is displayed. A second Activity observing stale progress cannot
silently overwrite a newer accepted practice. If a commit fails, including a
snapshot comparison conflict or uncertain post-finish read-back, the displayed
board becomes read-only: difficulty selection, board, keypad and Clear are
disabled. The visible Reload saved practice button reads the actual committed
record and re-evaluates it through the real engine before enabling writes again;
reopening the app performs the same safe restore. Never retry a write against
the stale accepted snapshot. If the reload cannot read storage or the engine
cannot establish the saved state, it remains blocked and the stale board is
cleared. A surviving legacy `.bak` after AtomicFile's recovery attempt is
unavailable/recoverable data, not an empty practice. Android API 26's
[AtomicFile implementation](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-8.0.0_r1/core/java/android/util/AtomicFile.java)
can leave its backup after a failed rename; neither base nor backup is
manually removed by the app. On restore, the actual generated givens and evaluated givens must
match, and locked entries must remain unchanged. UI-only selection state
does not persist. The engine recomputes rule conflicts and solved state; a
restored solved grid does not award any progress or reward.

Malformed, oversized, truncated or checksummed-but-incompatible records
are not displayed, partially adopted or erased on startup. Only an actual
codec rejection or a contradiction between the stored locked entries and
real generated clues enables an explicit new-difficulty choice. A transient
read error, engine error, or unexpected engine response is not evidence of
corruption and keeps all writes fenced. A genuinely rejected record is
replaced only after the player's new puzzle is validated and committed.
No normal launch silently discards it. The single executor spans Activity recreation so an
already-enqueued valid edit commits before the next instance reads it. A
process death before a move has been committed leaves the previous accepted
record (or the fully committed next version); no in-memory pending edit is
counted as accepted.

The existing host smoke script now also compiles and runs
`PracticeRecordSmoke.java`, using the same real neutral JNI interface. It
checks the pure recovery gate (writes blocked before/after uncertain commit
until reconciliation) and all four base/legacy-backup-presence cases, as well as
the exact bounded codec, checksum failures including valid-looking
corruption, unsupported versions, strict seed/range/count constraints,
defensive entry copies, actual generation/replay with both levels and engine
rejection of a validly encoded changed locked clue. This evidence is for the
host codec and actual host mechanics transport only. It does not establish
Android AtomicFile semantics, process-death behavior, UI or release readiness.

For an actual isolated device, repeat the visible UI smoke and, after an
accepted entry, use the visible Android app-info Force stop control to
terminate the app, then relaunch from its icon. Compare all 16 rendered cells,
given/conflict labels and editable state before/after relaunch. Repeat after an
accepted Clear and after switching difficulty. Confirm no saved state is shown
before successful engine revalidation. The practice-only file must not restore
onto another device or require account/cloud access. An interrupted-storage
failure/corruption regression requires a separately authorized non-production
instrumented Android test, not a hidden player-data alteration. Until this
device/storage evidence exists, report it as unverified.

## Graph practice and remaining parity preparation

The pinned neutral Android JNI `PracticeWire` recipe 1 supports only three current families:
Sarvatobhadra, Aadu Puli Attam (`huntGraph`), and Pulli Kolam (`loopTree`),
each Beginner/Easy. The graph request adapter and host tests prove real generation,
legal player move, deterministic hunt opponent, loop solved/locked-link behavior
and exact input replay for both graph routes. The original square Activity and its record remain separate. The graph Activity has visible board controls and private atomic persistence; actual device/relaunch proof remains required. A canonical input-only graph record codec now provides independent family/version/seed-bound bytes and separate fixed file names, checksummed corruption detection, family-mismatch rejection, defensive input copies, and actual JNI evaluation after encode/decode. A checksummed invalid move or changed locked link is still an engine rejection. The graph Activity replays the input codec and validates actual engine results before committing; bounded corrupt records require explicit replacement against their exact observed bytes, whereas unavailable/oversized records are not overwritten. The existing square record remains independent.

The separate versioned schema-2 practice wire now supports Bhadra Ganita,
Turagapada, Pallanguzhi and Navakankari. All four now have internal visible routes;
none is publicly released.
The legacy generation-only PuzzleWire response returns a solution and cannot
evaluate interactive input; do not repurpose it as a Java solver or reconstruct
rules outside the shared mechanics. No public Android parity or distribution claim.


### Device-independent graph session host proof

For the production response parser and input session, `host-graph-session-smoke.sh` accepts an exact clean engine checkout, original API26 `org/json` source directory from [Android's Apache-licensed platform libcore](https://android.googlesource.com/platform/libcore/+/android-8.0.0_r1/json/src/main/java/org/json/), a successful `host-smoke.sh` output directory and empty scratch directory. It checks all six pinned original platform JSON source SHA-256s before compilation (no automatic dependency downloads). The same production Java graph parser/session then evaluates actual JNI state, verifies exact family/seed/recipe/difficulty and error payload rejection, actual move/undo, locked-link rejection, terminal solved loop, and exact input-only encode/reopen in both bands. This is Linux host JVM evidence. The application Java sources also compile against the official AOSP API35 public SDK stubs (all resulting app class files target Java 17); this is not a Gradle APK, Android `AtomicFile` runtime, screen layout or device proof.

Before enabling graph routes in a distributed build, verify the exact unsigned APK compile/package and separately verify visible interaction, screen-reader focus, compact rendering, relaunch/rotation and independent family files on an Android development device. No signed release or public Android parity is claimed.

### Schema-2 input-only replay foundation

The four additional practice families have an independent local replay envelope
for the pinned schema-2 JNI adapter (Bhadra Ganita: Beginner/Easy;
Turagapada: Beginner/Easy/Medium/Hard; Pallanguzhi and Navakankari:
Beginner/Easy). A canonical ASCII record stores schema, family, exact recipe,
difficulty, accepted unsigned seed and typed input vector/history, with SHA-256
for accidental corruption detection. It contains no board projection, separate
givens/solution, outcome, reward, game save or provider identifier. The numeric
input vector includes the locked entries required by the replay API, which are
checked against freshly generated givens. The fixed separate family storage names are
`magic-square-practice-v2`, `knights-tour-practice-v2`,
`relay-sowing-practice-v2`, and `mill-placement-practice-v2`; no files
are opened or written by this codec. V1 records remain unchanged.

Decoding is bounded and exact but is not proof of engine acceptance. Restore
must regenerate and evaluate the exact accepted seed, preserve identity and
inputs, and reject changed givens, invalid history or unavailable mechanics
without silently starting a new puzzle. The future persistence caller must
preserve observed bytes until an explicit recovery decision and must commit
atomically before presenting an accepted candidate.

The existing `host-extra-practice-smoke.sh` exercises the real V2 JNI codec
and replay in all ten supported routes, including a calibrated seed different
from the requested root, edited/terminal state, malformed records and valid
checksums over incompatible inputs. This is Linux JVM evidence only; it does
not activate routes, create storage or establish Android device/relaunch proof.

### Schema-2 atomic practice persistence boundary

The Android-only `ExtraPracticeStore` and `ExtraPracticeAtomicFile.openPrivate`
provide a private no-backup, per-family persistence boundary. Bhadra's normal
internal development Activity supplies its own Magic family and actual no-backup
directory; Turagapada, Pallanguzhi and Navakankari supply their own Knight, Relay and Mill families respectively. None is publicly released.
Callers must use the boundary
off the UI thread. The process-wide lock serializes independent store instances
within the app's single writer process; it is not a multi-process/distributed
lock. No directory creation or fallback is performed.

A load returns confirmed absence, exact bounded structurally malformed
bytes (opaque to the caller), or engine-restored state. A valid-checksum
record refused by the engine, an unavailable engine, oversized or unreadable
bytes, or incomplete AtomicFile recovery is a failure, not permission to
replace. Existing records are not automatically reset. A future explicit
new-puzzle/recovery decision must use the matching observed snapshot and an
actual verified initial session. An ordinary progress commit retains the
same accepted seed, band, recipe and family; its candidate is re-evaluated
through JNI. Only after exact compare-and-swap, checked sync, platform atomic
completion and exact byte read-back may the returned verified session be
presented. A failed write/readback cannot be adopted; any attempted commit
consumes its observation and requires a fresh load before retrying.

The existing host script also exercises this coordinator with genuine JNI
replay and temporary host files using checked sync and atomic rename,
with an actual round trip for all ten routes, a focused numeric failure/CAS
matrix (concurrent stale observations, errors before and after rename, silent
no-write, failed verification, explicit corruption replacement and
oversized/unavailable data), and a checksummed illegal tactical history. The
hard Knight storage case reuses the fixture's accepted seed; the adapter test
separately proves the calibrated root-to-accepted-seed transition. The Android
adapter compiles against API35 public
stubs. Host atomic-file evidence is not Android AtomicFile runtime behavior;
an isolated Android device and relaunch/interruption proof is still required.

### Bhadra Ganita (भद्रगणित) internal Android practice route

The player-facing Bhadra Ganita Activity and its worker-only coordinator
prepare normal Beginner/Easy practice using the actual calibrated 3×3–5×5
geometry, target/difficulty, visible selection and numeric keypad, distinct
clue/conflict text and accessible cell descriptions, clear, explicit
replacement confirmation and reload recovery. The coordinator accepts only
actual engine-generated, replay-validated observations and candidates whose
persistence has been atomically verified. Uncertain commits fence the board
until a successful reload, and a recreated Activity restores the private
family record rather than Bundle or cached inputs.

The normal internal Android launcher “More puzzles” menu now includes Bhadra
Ganita · भद्रगणित · Magic Square and opens the same non-exported Activity
with no intent extras. The route is non-exported and independent. No concealed
navigation, hidden test UI, storage migration, provider integration or public
release activation is introduced. This is a development route, not device proof.

The host suite checks both bands using real V2 JNI, temporary host atomic
rename, normal editable input/clear (including larger calibrated Easy
geometry), actual solved Beginner board, locked and no-op rejection, explicit
new/damaged record replacement, stale screen CAS, uncertain commit/reload and
unavailable engine. API35 stub compilation verifies the actual Activity Java.

Before publishing or distributing outside isolated development, use the normal
visible Bhadra Ganita route in a separately reviewed development build. Verify
real unsigned packaging and physical-device compact
layout (320dp width, portrait/landscape; all 3×3–5×5 geometry), touch targets,
TalkBack focus and labels for clues, selection and conflicts, visible input
and clear, both bands and a genuine solved terminal board. Use the ordinary
new-puzzle confirmation, Back, rotation and app-info Force stop/relaunch to
verify independent durable practice. Test interrupted-write/recovery with
isolated data, never genuine player data; stale or uncertain save must not
become editable until reload. Verify Sarvatobhadra, Aadu Puli Attam and Pulli
Kolam are still independent. Host proof is not device/rendering, APK delivery
or public Android parity.

### Turagapada (तुरगपद) internal Android practice route

The numeric worker boundary is now shared by Bhadra Ganita and Turagapada.
The Turagapada coordinator does not change the existing Bhadra Activity or route. Turagapada uses
the pinned schema-2 recipe 2 numbered knight's-tour mechanics (modern numeric
adaptation inspired by the documented tradition, not a claim of originality).
It supports the same on-demand Beginner/Easy/Medium/Hard bands as the native
practice, using actual calibrated 5×5/6×6 geometry and accepted seed. Expert
remains excluded from interactive admission, as it is on native. No Java
solver, generated solution, inherited game save or provider integration.

The prepared controller uses the existing separate `knights-tour-practice-v2`
input-only family file. It rejects mismatched family stores at construction,
keeps locked clues, actual engine conflicts, legal symbol input, filled/unused
palette and a bounded 128-edit transient undo history. The palette is derived
from committed entries; the engine remains authoritative for puzzle validity
and solved status. An ignored no-op does not commit. Undo itself is a genuine
engine-evaluated atomic input commit, not a UI rollback. History is not saved
(or migrated across platforms), matches the native session-only policy, and is
cleared on reload/new practice or uncertain commit. No edits/undo on an
unavailable, unreconciled or solved board. A decoded malformed record needs
explicit replacement; a refused replay, unavailable engine or oversized data
stays fenced. The coordinator only exposes snapshots returned by actual
replay-verified persistence. The non-exported Knight Activity is reachable directly from the normal More puzzles menu without intent extras.

The host harness uses actual JNI for all four Knight bands, including root
seed advancement, duplicate and consecutive-value knight-move conflicts,
locked/unknown/no-op rejection, explicit replacement fences, palette,
committed edit/undo and reload. Genuine host temporary files verify
same-directory family isolation from Magic, stale coordinator CAS,
uncertain undo/readback and explicit malformed recovery. The bounded
history policy is tested independently for the exact 128-entry bound and
LIFO order without hundreds of engine replays. Real committed input/undo
calls exercise integration; no test-only control is added to either Activity. Bhadra's existing real host test also still drives
the shared boundary, including its solved terminal state.

The internal Knight Activity presents four level choices, a fixed-width
52dp-per-cell horizontally scrollable board, and a separate four-column
keypad in the vertical page scroll. Visible selected-square coordinates and
used-number markers complement engine conflict markers and locked clues.
Clear, undo, reload, and explicit replacement confirmation use the same
worker-only committed record boundary. No public release, CI workflow,
provider or permission change is made. Host proof remains distinct from the
actual UI.

Before distribution, verify compact 5×5/6×6 layout, horizontal board and
vertical keypad scrolling, TalkBack (including selected square and used
numbers), every level, actual conflicts and a solved board, undo/clear,
rotation/force-stop/relaunch and independent family progress with normal
player-visible controls. Confirm the existing Bhadra and three V1 routes
remain usable. No physical proof is claimed here.

### Pallanguzhi (பல்லாங்குழி) internal Android practice route

The ordinary More puzzles menu opens the non-exported Relay Activity with
the existing independent V2 `relay-sowing-practice-v2` private no-backup file.
The modern two-row relay-sowing tactical adaptation matches the documented
native rules: choose a nonempty legal pit in the player's row, relay around
the ring, capture beyond an empty pit, and collect the additional target
within one or two turns. The engine owns the deterministic opponent and
all legal moves, captured seed counts, turn limits and terminal outcomes;
there is no Java simulation or exported answer. No historical reconstruction
or exclusive originality claim is made.

The internal screen provides Beginner/Easy, visible how-to-play rules, the
committed target/captured totals/remaining turns, aligned opponent (reversed)
and player seven-pit rows on one horizontal scroll surface, 56dp pit widths,
readable seed counts, visibly labelled Sow choices, and a normal accessible
Choose pit list for direct legal input without horizontal scrolling. The
list dispatches the same player action and checks current legal admission.
The real engine response includes the completed player move and any
opponent response; it is displayed only after exact atomic verification.
No invented intermediate animation/turn is shown.

The worker-only tactical coordinator is limited to the existing Relay and
Mill schema-2 contracts: exact family ownership, confirmed new/damaged
record replacement, input validation via legal projection, CAS, checked
readback and fresh reload on uncertainty. The existing native tactical
undo rule allows a failed or ongoing attempt with committed history to be
undone via exact input replay; a won puzzle stays terminal. Undo persists
the shortened history, including after a relaunch. No numeric undo history
or shared save is imported. Navakankari uses the same shared boundary with its own Mill family store and separate visible Activity.

The actual host JNI regression drives both existing tactical families in
both supported bands, including actual legal failed/winning paths, replay
after recreation, undo, win freeze, family isolation, stale CAS, uncertain
undo, explicit malformed recovery and unavailable-engine fencing. Host
atomic rename is not Android AtomicFile or rendering proof. Before
distribution, validate the exact unsigned package and separately verify
the ordinary route, both bands, both scroll orientations and alternative
pit list at compact width/large text, TalkBack pit/seed/action labels,
actual opponent response, failed/won outcome, undo, explicit new puzzle
confirmation, rotation/force-stop/relaunch, and independence from the five
other visible family routes. No Android device or public-release claim.

### Navakankari (ಸಾಲು ಮನೆ ಆಟ) internal Android practice route

The ordinary More puzzles menu opens the non-exported Mill Activity, using
the same exact worker-only TacticalPracticeCoordinator as Pallanguzhi with
the independent `mill-placement-practice-v2` private no-backup file. No
new rule/solver or copied game save is introduced. The contemporary
placement practice starts from a reachable position and seeks one new
mill in one or two placements. The actual opponent response (including a
capture if applicable), legal points, victory/failure and completed-line
projection all come from the existing V2 engine.

The board uses the native ring/site index convention (outer, middle,
inner, clockwise from top left), with 24 independent 48dp visible
intersection controls on a 384dp fixed surface. The three radii are
156/104/52dp; minimum touch-target spacing is proved independently. The
two-axis point geometry is display only; Canvas draws the actual 16
engine-provided line triples and actual completed line, not a separate
hard-coded winning rule. The board scrolls horizontally at compact width,
centers within wider available space, and keeps direction stable across
locales. Distinct stone symbols, text legend, named accessible point
labels and a normal Select intersection list of actual legal points permit
use without narrow point targeting or horizontal scrolling. The same
worker admission and atomic replay gate handles both controls.

Beginner/Easy, how-to-play, actual remaining placement count/outcome,
explicit replacement/reload and durable replay undo on failed or ongoing
attempts match the existing tactical boundary. A won board stays terminal.
The actual JNI host geometry smoke proves 24 unique labels, no overlapping
48dp target rectangles, all actual engine lines aligned with display
coordinates, and a real completed line on both bands. The existing tactical
host tests prove legal input, actual failed/won sequences, durable undo,
family isolation and uncertain-write fencing. These are not Android
rendering/device or runtime AtomicFile proof.

Before distribution validate the exact unsigned package and separately
exercise the ordinary Navakankari route, compact/landscape/large-text
point layout, actual line and winning highlight, accessibility, selection
list and real board controls, both bands, actual opponent response,
failed/won state, undo, explicit replacement, Force stop/relaunch, and
independence of all seven family records. The source has all seven
practice entry points, not proven full Android parity or public delivery.

Meru Prastara shares the input-only schema-2 numeric session, durable CAS and undo boundary. Its distinct `pyramid` response contains engine-owned sum triples, immutable clues and conflict/completion results; it never treats the triangle as a square or embeds a solver. The Android host smoke now includes both pyramid bands, independently checks uniqueness with test-only base-digit enumeration, actual solve/conflict and record restore. Existing 10 prior family-band routes remain unchanged; the expanded 12-route tests must execute against the final protected engine pin before delivery.

Pretwa, Dash Guti and Terhüchü share one visible Android capture board, with engine-owned points, lines/circles, legal destination controls, separate records, typed hop history and durable replay/undo. Source adds three families × Beginner/Easy/Medium. Numbered canvas points match the visible spatial/occupancy labels on the move buttons. The optional board guide lists every point, its current stone and its drawn connections; the engine still provides the legal destination set. Native generation and replay run off the UI thread. The existing twelve schema-2 family-band tests remain separate; nine new actual JNI route tests check public geometry/point descriptions, legal moves, continuation, real terminal boards, record isolation and recovery. These are host/package proofs, not physical Android execution.

Bagh Bandi (বাঘ বন্দি), Vai Lung Thlan and Chakravyuha extend the same local-only engine-backed practice to six more calibrated family-band routes. Bagh Bandi shares the numbered board and optional spatial guide with goat-pile counts and tiger occupancy; the actual engine supplies each legal move. Vai Lung Thlan presents both visible seed-count rows and actual eligible player pits. Chakravyuha presents the public open passages, path, current cell and legal steps, with an optional numbered ring/sector map guide for nonvisual navigation. Its admitted Beginner band is the only existing calibrated route, not a placeholder for unimplemented levels. Input-only replay, explicit replacement, private atomic commits, undo and record isolation stay intact. The Android-only pin is the protected PuzzleCore 56729799 revision; iOS, web and Nightly source are unchanged. Host tests cover the six new routes and retain all 21 prior V2 routes; neither physical-device testing nor package distribution is implied.

The three regional additions expose repeatable How to play and an automatically shown first-encounter rules dialog, with a separate private seen marker per family. They disclose untimed play and show a confirmed Restart beside the rules action. Restart replays the same original board with empty input history, verifies the original visible state and commits through the same observed-byte CAS boundary; no replacement, record schema, identity or namespace change is used. The visible seed rows label the sowing direction and rules explain the automatic opponent reply. Tiger rules explain the automatic tiger reply, including leap captures. Prior families retain their original behavior.
