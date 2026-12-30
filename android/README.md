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
