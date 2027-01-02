#!/usr/bin/env bash
# Optional host-only schema-2 JNI adapter smoke. No Android project build,
# network or installations. Supply a clean exact reviewed PuzzleCore ABI
# source checkout, Apache API26 org.json sources and its actual host libraries.
set -euo pipefail
engine="$(realpath "${1:?Reviewed PuzzleCore source required}")"
json="$(realpath "${2:?Original API26 org/json sources required}")"
host="$(realpath "${3:?Existing actual host JNI library directory required}")"
out="$(realpath "${4:?Empty scratch classes directory required}")"
android="$(cd "$(dirname "$0")/.." && pwd)"
test "$(git -C "$engine" rev-parse HEAD)" = eaee8d111b322d4e0e63c318075edf1d2ac93ba7
test -z "$(git -C "$engine" status --porcelain --untracked-files=all)"
test -z "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)"
# Bind actual reviewed engine and native boundary bytes, not a mutable tag.
test "$(git -C "$engine" hash-object Sources/PuzzleMechanics/PracticeWireV2.swift)" = 525cd6ec9c1b91206824e9d3f6fa24165560b21a
test "$(git -C "$engine" hash-object Sources/PuzzleMechanicsC/WireABI.swift)" = e4058c49e3048eaf9094fc11be242ec8dd9e2a9d
test "$(git -C "$engine" hash-object interop/jni/puzzle_mechanics_jni.c)" = 78a5a66599ec8fcabd5877fcaae1d7c50587825a
test "$(git -C "$engine" hash-object interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java)" = 994e97f053164c0a7ee88b7b71193bf284f074ae
(
  cd "$json"
  sha256sum --strict -c <<'CHECKSUMS'
a2cc5e4bf64bfe3edd73c6a14409f3200640454051d9947ee79f16a2396a19b1  JSON.java
dd2e3db3deb9cd2b6b2b2d8e945c84a71ae9e353b9da1d3047bf1ea0dca9ea54  JSONArray.java
2c3ef7315003a16886ec43588534c0bac2371e052a30574065afb01579de1faf  JSONException.java
ea0e722f977844ee4c21da140b054150c3300520682dc16ce2332e196d7c6e9b  JSONObject.java
c3e7c8cf9195e01a6851fb9b9fdf1c6c57801778e20400f858def1ac65ebff77  JSONStringer.java
ea70c92288cf8810b3077a68449ebbffdcafbcc28fc5fe20421e5dd3fd956ef7  JSONTokener.java
CHECKSUMS
)
test -s "$host/libPuzzleMechanics.so" && test -s "$host/libPuzzleMechanicsC.so" && test -s "$host/libpuzzle_mechanics_jni.so"
export LD_LIBRARY_PATH="$host:${LD_LIBRARY_PATH:-}"
src="$android/app/src/main/java/com/mohanpednekar/panchatarka"
if command -v javac >/dev/null; then compile=(javac); else compile=(java -m jdk.compiler/com.sun.tools.javac.Main); fi
"${compile[@]}" -d "$out" "$json/JSON.java" "$json/JSONArray.java" "$json/JSONException.java" \
  "$json/JSONObject.java" "$json/JSONStringer.java" "$json/JSONTokener.java" \
  "$engine/interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java" \
  "$src/GraphPracticeTransport.java" "$src/GraphPracticeRecord.java" "$src/GraphPracticeBoard.java" "$src/GraphPracticeSession.java" "$src/SquarePracticeTransport.java" "$src/PracticeRecord.java" "$src/RegionalPracticeRules.java" "$src/ProductPracticeBands.java" "$src/StrictGraphJson.java" "$src/ExtraPracticeWire.java" "$src/ExtraPracticeBoard.java" "$src/ExtraPracticeSession.java" "$src/ExtraPracticeRecord.java" "$src/ExtraPracticeStore.java" "$src/NumericPracticeCoordinator.java" "$src/MagicPracticeCoordinator.java" "$src/KnightPracticeCoordinator.java" "$src/TacticalPracticeCoordinator.java" "$src/LeapPracticeCoordinator.java" "$src/LeapBoardGuide.java" "$src/MillBoardGeometry.java" \
  "$android/tools/NativeExpandedPublicBandsSmoke.java" "$android/tools/NativeExtraPracticeSmoke.java" "$android/tools/NativeExtraPracticeStoreSmoke.java" "$android/tools/NativeMagicPracticeCoordinatorSmoke.java" "$android/tools/NativeKnightPracticeCoordinatorSmoke.java" "$android/tools/NativeTacticalPracticeCoordinatorSmoke.java" "$android/tools/NativeMillBoardGeometrySmoke.java" "$android/tools/NativeLeapPracticeSmoke.java" "$android/tools/NativeRegionalPracticeSmoke.java"
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeExtraPracticeSmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeExtraPracticeStoreSmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeMagicPracticeCoordinatorSmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeKnightPracticeCoordinatorSmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeTacticalPracticeCoordinatorSmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeMillBoardGeometrySmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeLeapPracticeSmoke
java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeRegionalPracticeSmoke

java -Xcheck:jni -Djava.library.path="$host" -cp "$out" com.mohanpednekar.panchatarka.NativeExpandedPublicBandsSmoke
