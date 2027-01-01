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

Generate and verify only in an approved Xcode 27 Apple environment:

```sh
cd ios
xcodegen generate --spec platform-pilot.yml
xcodebuild -project PanchaTarkaPlatformPilot.xcodeproj -scheme PanchaTarkaMac -destination 'generic/platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project PanchaTarkaPlatformPilot.xcodeproj -scheme PanchaTarkaTV -destination 'generic/platform=tvOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project PanchaTarkaPlatformPilot.xcodeproj -scheme PanchaTarkaVision -destination 'generic/platform=visionOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project PanchaTarkaPlatformPilot.xcodeproj -scheme PanchaTarkaWatch -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Use visible controls on each platform: select both families/levels; focus
or click a writable cell; enter, undo, clear and check; solve and reopen;
relaunch and verify same local inputs; cancel replacement; verify contrast,
overscan, accessibility and macOS resizing. Add the actual platform-specific
app icon/top-shelf/vision layered artwork ahead of archive validation.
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

No new Mac workflow or runner reservation is introduced in this pilot.
After exact source and independent review are green, extend the existing
immutable queue with a common per-platform native validation and
internal-only upload/receipt path, one granted candidate at a time.
Do not publish or submit to App Review. Only report shipped after the
matching platform build is available in the authorized TestFlight group.
