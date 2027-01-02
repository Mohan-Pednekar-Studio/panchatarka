#!/usr/bin/env bash
# Linux host only. Exact upstream sources and valid host Swift/OpenJDK toolchain required.
set -euo pipefail
PIN=eaee8d111b322d4e0e63c318075edf1d2ac93ba7
engine="$(realpath "${1:?PuzzleCore checkout required}")"
jni_include="$(realpath "${2:?official OpenJDK jni.h include dir required}")"
jni_platform="$(realpath "${3:?official OpenJDK platform jni_md.h dir required}")"
out="$(realpath "${4:?empty existing host scratch directory required}")"
android="$(cd "$(dirname "$0")/.." && pwd)"
test "$(git -C "$engine" rev-parse HEAD)" = "$PIN"
test -z "$(git -C "$engine" status --porcelain --untracked-files=all)"
test -z "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)"
test -f "$jni_include/jni.h" && test -f "$jni_platform/jni_md.h"
mkdir -p "$out/lib" "$out/classes"
swiftc -package-name PuzzleCore -emit-library -emit-module -module-name PuzzleMechanics \
  "$engine"/Sources/PuzzleMechanics/*.swift -emit-module-path "$out/lib/PuzzleMechanics.swiftmodule" \
  -o "$out/lib/libPuzzleMechanics.so"
swiftc -package-name PuzzleCore -emit-library -module-name PuzzleMechanicsC -I "$out/lib" -L "$out/lib" \
  -lPuzzleMechanics "$engine/Sources/PuzzleMechanicsC/WireABI.swift" -o "$out/lib/libPuzzleMechanicsC.so"
cc -Wall -Wextra -Werror -shared -fPIC -std=c11 -I "$jni_include" -I "$jni_platform" \
  "$engine/interop/jni/puzzle_mechanics_jni.c" -L "$out/lib" -lPuzzleMechanicsC \
  -Wl,-rpath,'$ORIGIN' -o "$out/lib/libpuzzle_mechanics_jni.so"
export LD_LIBRARY_PATH="$out/lib:${LD_LIBRARY_PATH:-}"
swiftc -I "$out/lib" -L "$out/lib" -lPuzzleMechanics "$android/tools/host-fixtures.swift" -o "$out/fixtures"
"$out/fixtures" > "$out/fixtures.json"
swiftc -I "$out/lib" -L "$out/lib" -lPuzzleMechanics "$android/tools/host-graph-fixtures.swift" -o "$out/graph-fixtures"
"$out/graph-fixtures" > "$out/graph-fixtures.tsv"
python3 "$android/tools/host-practice-smoke.py" "$out/lib/libPuzzleMechanicsC.so" "$out/fixtures.json"
java -m jdk.compiler/com.sun.tools.javac.Main -d "$out/classes" \
  "$engine/interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/ProductPracticeBands.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/SquarePracticeTransport.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/GraphPracticeTransport.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/GraphPracticeRecord.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/PracticeRecord.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/PracticeRecovery.java" \
  "$android/tools/NativeSquareSmoke.java" \
  "$android/app/src/main/java/com/mohanpednekar/panchatarka/StrictGraphJson.java" \
  "$android/tools/StrictGraphJsonSmoke.java" \
  "$android/tools/NativeGraphSmoke.java" \
  "$android/tools/PracticeRecordSmoke.java"
java -Xcheck:jni -Djava.library.path="$out/lib" -cp "$out/classes" \
  com.mohanpednekar.panchatarka.NativeSquareSmoke "$out/fixtures.json"
java -Xcheck:jni -Djava.library.path="$out/lib" -cp "$out/classes" \
  com.mohanpednekar.panchatarka.PracticeRecordSmoke

java -Xcheck:jni -Djava.library.path="$out/lib" -cp "$out/classes" \
  com.mohanpednekar.panchatarka.NativeGraphSmoke "$out/graph-fixtures.tsv"

java -cp "$out/classes" com.mohanpednekar.panchatarka.StrictGraphJsonSmoke
