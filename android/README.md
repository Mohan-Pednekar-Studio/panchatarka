# PanchaTarka Android internal development

This is the first bounded Android consumer slice. Sarvatobhadra (सर्वतोभद्र) is a 4×4 living practice board with two mechanically supported levels, real clues and rule conflicts, and a native generator/evaluator. No account, commerce, competitive scoring or provider state is implemented. The remaining puzzle families are not presented as playable here. This development UI preserves accepted entries across Activity recreation only; durable cross-launch progression is a subsequent change.

## Engine provenance and local build

PuzzleCore revision `f8bcdc6a8be4d811017706b774f4b05a1a41607a` from `mohanpednekar/puzzlecore` is pinned separately for this Android slice. The engine's existing `practice_wire_v1_handle` and JNI `handlePractice(byte[])` are used without exposing its solution, writing a duplicate solver or using the older board protocol. Requests preserve seed identity as canonical unsigned decimal. The app limits mechanics work to a single background thread and accepts a candidate entry only after the engine returns a matching practice identity. The Android source/package identities are unchanged.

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

The optional `Android consumer package proof` workflow runs only on a PR
that changes its workflow file (same-repository branches only), or on an
explicit manual dispatch. Its standard Ubuntu runner must already provide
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
`f8bcdc6a8be4d811017706b774f4b05a1a41607a`, its
`.github/workflows/android-mechanics-probe.yml` Git blob
`e984d13283cd1770a2c184e710507212f4917ae8`), including the checksummed
official Swift SDK and digest-pinned image. Public Maven dependencies for the
existing pinned AGP are fetched on the disposable runner if absent; no
dependency, app binary or cache is uploaded.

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
The proof rejects signatures, does not expose a credential, doesn't install
additional SDKs or accept new licenses, and uploads nothing. An emulator or
physical-device launch would need a separately authorized signed development
package and verified runtime toolchain. Static packaging remains distinct from
device execution, runtime page-size proof and release readiness.
