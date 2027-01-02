# Native platform pilot (not shipped)

The current protected source has one iPhone/iPad app XcodeGen target, an
internal-only TestFlight workflow and a separate native Nightly validation
workflow for that iOS app. The Android build is separately validated;
its unsigned package proof is not an install receipt. The production browser
experience is separately maintained. The pilot adds four source-only native
targets without changing the active iOS build, release profile or platform
claims in product metadata.

| Platform | Previously verified distribution | Pilot | Admission required |
| --- | --- | --- | --- |
| iPhone / iPad | Prior Dev 43 on source b8d583eb (also manually assigned to Nightly; not native-validation evidence) | unchanged | existing queue and Nightly validation |
| macOS | no native Mac build verified | PanchaTarkaMac local practice | Xcode 27 compile, signing, platform version, TestFlight |
| tvOS | no Apple TV build verified | PanchaTarkaTV remote-focus native practice | as above; remote and TV icon verification |
| visionOS | no native Vision build verified | PanchaTarkaVision windowed native practice | as above; gaze/pinch and layered icon verification |
| watchOS | no Watch app | PanchaTarkaWatch (provisional watchOS 26, 3×3 Beginner) | companion embed, icon and wrist-first validation |
| Android | protected unsigned package proof | unchanged | test-signed private device install proof |
| Web | independently deployed | unchanged | browser verification |

The pilot offers Bhadra Ganita and Sarvatobhadra in Beginner and Easy,
with genuine pinned PuzzleMechanics generation/replay, select and enter,
clear, undo, opt-in incorrect-entry Check/removal, first-encounter and repeatable How to play,
confirmed same-board Restart, next-board generation, and confirmed replacement.
Restarts clear entries and undo history without changing seed/givens or the
practice namespace. Rule acknowledgement is separate by family and scope.
Check is above the board. It reports only the number of incorrect player
entries and explicitly says that removal adds zero seconds in this untimed
practice. Keeping entries never changes the board. Confirmed removal clears
only incorrect entries as one undoable edit, retaining the seed/givens and
save namespace. Home cards use two columns from 700 points; accessibility
text forces a single column, and board/control side-by-side also requires a
viewport at least 700 points wide and wider than tall, plus actual width fit.
Leaving during restoration/generation abandons the ticket without writing;
a retained view reloads on return. No new haptic is added for informational
rules navigation, Check choice or the confirmed local restart in this untimed pilot.
The Watch pilot deliberately uses only a real 3×3 Beginner Magic Square,
with Crown-adjustable value and explicit previous/next/enter buttons; no
claim that it supports the 4×4 family or phone progression. Its own Watch
namespace is separate from the other platform pilots.
Shared-rule scope: this isolated pilot is explicitly untimed, so clock,
pause/resume and time penalties do not apply. It has no progression, streak,
wallet, achievement, tutorial reward or competitive systems. Difficulty
unlocking, Notes, Hint/Reveal, shared celebration and Settings audio/haptics
are not implemented in this source-only local pilot and remain parity gaps;
there is no new app-owned haptic/sound for the Check flow. The Watch crown
retains its standard system feedback.
It is not complete parity with the iOS daily, collection, other puzzle
families or social/commerce features. Device-local practice has its own
save namespace; it never writes daily, rewards or existing phone practice.
No ads, Game Center, provider SDK, cloud sync or IAP is linked. Local
registration, media artwork and native launch/focus are not validated
merely by source syntax and Linux model tests.

## Next source-only compile evidence

The existing signed Dev caller is `testflight.yml` and selects only
`ios/PanchaTarka.xcodeproj`, scheme `PanchaTarka`, `ios/project.yml` and the
shared workflow at `f94708a8439c9cb66b80c72b8edef6189c176ba4`. That archive
uses `generic/platform=iOS` and checks `iphoneos`; merely merging this pilot
cannot build or install a Mac, TV, Vision or Watch target. The existing iOS
project has no Watch target/dependency, and the separate pilot Watch target
has `SKIP_INSTALL: YES`. The Nightly caller also generates only the iOS
project and runs the fresh iPhone UI test against a pinned signed Dev. Neither
workflow invokes the pilot. The source-only platform probe below is not
attached to any workflow, so merging it cannot dispatch a new Mac job.

| Probe | Scheme | Xcode 27 SDK | Unsigned destination |
|---|---|---|---|
| `macos` | `PanchaTarkaMac` | `macosx` | `generic/platform=macOS` |
| `tvos` | `PanchaTarkaTV` | `appletvsimulator` | `generic/platform=tvOS Simulator` |
| `visionos` | `PanchaTarkaVision` | `xrsimulator` | `generic/platform=visionOS Simulator` |
| `watchos` | `PanchaTarkaWatch` | `watchsimulator` | `generic/platform=watchOS Simulator` |

After separately reviewed admission, an existing **single centrally granted
post-merge Mac job** can invoke precisely one selected probe after normal
primary work, from a **disposable clean checkout** of the exact admitted SHA (a separate checkout within
the same job if iOS XcodeGen generated untracked plists). The caller verifies
its lease and attempt; the script checks its SHA, clean checkout, Xcode/SDK
27 and the empty output directory, rejects a pre-existing ignored pilot project or generated Info.plists, and passes the selected SDK explicitly to XcodeBuild. It does not itself authorize admission.
XcodeGen generates the ignored project/plists in this disposable checkout;
compiled output, result bundle and log go outside it. A zero exit from
XcodeBuild alone is insufficient: the probe requires a fresh nonempty result
bundle and log, plus a regular nonempty executable Mach-O at the exact
platform product path. Both product-name settings in the pilot spec are
`PanchaTarka`, so each expected wrapper is `PanchaTarka.app`, never a scheme
name or a first-match app. The Mac executable is under
`DerivedData/Build/Products/Release/PanchaTarka.app/Contents/MacOS/PanchaTarka`;
for TV, Vision and Watch simulators it is under
`DerivedData/Build/Products/Release-{appletvsimulator,xrsimulator,watchsimulator}/PanchaTarka.app/PanchaTarka`.
No symlink in these exact output paths or inside the result bundle is
accepted. The unsigned compile proof does not claim a runnable device app.
The script never installs XcodeGen or another tool. It requires the selected
runner to already have XcodeGen and the relevant SDK available.

```sh
# Example only inside a separately approved existing admitted job:
mkdir -p "$RUNNER_TEMP/pancha-macos-compile"
bash tools/validate-platform-pilot.sh macos "$ADMITTED_SHA" "$RUNNER_TEMP/pancha-macos-compile"
```

Do not run probes during PR checks, dispatch them directly, add parallel Mac
jobs, or alter an in-flight lease. A missing SDK or failed compile must be a
separate visible pilot failure; it must not erase a successful primary iOS
receipt or suppress a valid iPhone Nightly. Integration into an existing Mac
job requires its own exact protected caller/workflow review and approval;
the current shared signed caller has no platform-probe parameter. The local
Linux mock tests check arguments and fail-closed behavior only. Native
compilation, installation and TestFlight availability remain unverified.

Use visible controls on each platform: select both families/levels; focus
or click a writable cell; enter, undo, clear and check; solve and reopen;
relaunch and verify same local inputs; cancel replacement; verify contrast,
overscan, accessibility and macOS resizing. Inspect the supplied platform-specific icon, TV Top Shelf and vision layers
in the actual Xcode 27 asset compiler and native platform UI before archive validation.
For Apple TV, verify standard focus moves from each board tile to number
buttons and back using a real remote. For Vision, verify interaction using
gaze and pinch, not an immersive scene or a mobile compatibility claim.

The three targets intentionally retain the existing product bundle identifier
for one App Store Connect multi-platform app record. The owner must approve
any new platform record/capability/signing change. Apple's
[Add platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms)
guidance explains the shared Apple ID, SKU and bundle ID. Do not create new
identities as a shortcut. Watch declares the canonical iPhone companion and an independent local practice
experience. The provisional watchOS 26 minimum applies only to this new pilot.
Before distribution, add its reviewed companion embed/settings to the real phone
project, verify the dedicated watchkitapp identity with signing, and test the
smallest supported wrist display and Crown with a visible solve.

The four standalone pilot schemes select separate native icon catalogs, using
the existing PanchaTarka banyan and wordmark artwork. Mac supplies all native
app icon sizes, Watch supplies an opaque 1024px icon with circular-mask margin,
TV supplies independently rendered landscape home/store layers and both static
Top Shelf assets at 1x/2x, and Vision uses an opaque back and transparent front
with circular safe margin. All assets are checked in; optional offline refresh
requires Inkscape (PNG dithering flag) and Pillow via
`python3 tools/generate-platform-icons.py`, not a build step. Local Node checks
verify target isolation, actual raster dimensions/colour type, transparent
foreground occupancy and safe margins; visual/rendered native actool and
physical platform validation remain outstanding. [Apple asset catalog guidance](https://developer.apple.com/documentation/Xcode/configuring-your-app-icon)
and [Top Shelf guidance](https://developer.apple.com/design/human-interface-guidelines/top-shelf)
describe these platform formats.

The Mac, TV and Vision schemes still need Apple app platform records under the
existing bundle identity, suitable signing/provisioning and target-specific
internal archive/export, upload and exact platform membership receipts. Watch
needs the approved iPhone companion embed, dedicated Watch signing identity
and actual icon/companion archive verification. Compatible iPhone/iPad binaries on Mac
or Vision are not evidence of native pilot delivery. No platform record,
credential, signing, capability or group change is made by this probe.

No new Mac workflow or runner reservation is introduced in this pilot.
After exact source and independent review are green, extend the existing
immutable queue with a common per-platform native validation and
internal-only upload/receipt path, one granted candidate at a time.
Do not publish or submit to App Review. Only report shipped after the
matching platform build is available in the authorized TestFlight group.
