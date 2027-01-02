#!/usr/bin/env bash
# Optional host-only production parser/session proof. No Android SDK or app
# dependencies: supply the original Apache-licensed API26 org.json sources
# from Android platform/libcore tag android-8.0.0_r1, and an existing successful
# host-smoke.sh output directory. This script neither downloads nor installs.
set -euo pipefail
engine="$(realpath "${1:?Exact PuzzleCore checkout required}")"
json_sources="$(realpath "${2:?Original API26 org/json source directory required}")"
host="$(realpath "${3:?Successful host-smoke output directory required}")"
out="$(realpath "${4:?Empty scratch classes directory required}")"
android="$(cd "$(dirname "$0")/.." && pwd)"
test "$(git -C "$engine" rev-parse HEAD)" = eaee8d111b322d4e0e63c318075edf1d2ac93ba7
test -z "$(git -C "$engine" status --porcelain --untracked-files=all)"
test -z "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)"
test -s "$host/graph-fixtures.tsv"
(
  cd "$json_sources"
  sha256sum --strict -c <<'CHECKSUMS'
a2cc5e4bf64bfe3edd73c6a14409f3200640454051d9947ee79f16a2396a19b1  JSON.java
dd2e3db3deb9cd2b6b2b2d8e945c84a71ae9e353b9da1d3047bf1ea0dca9ea54  JSONArray.java
2c3ef7315003a16886ec43588534c0bac2371e052a30574065afb01579de1faf  JSONException.java
ea0e722f977844ee4c21da140b054150c3300520682dc16ce2332e196d7c6e9b  JSONObject.java
c3e7c8cf9195e01a6851fb9b9fdf1c6c57801778e20400f858def1ac65ebff77  JSONStringer.java
ea70c92288cf8810b3077a68449ebbffdcafbcc28fc5fe20421e5dd3fd956ef7  JSONTokener.java
CHECKSUMS
)
src="$android/app/src/main/java/com/mohanpednekar/panchatarka"
export LD_LIBRARY_PATH="$host/lib:${LD_LIBRARY_PATH:-}"
java -m jdk.compiler/com.sun.tools.javac.Main -d "$out" \
  "$json_sources/JSON.java" "$json_sources/JSONArray.java" "$json_sources/JSONException.java" \
  "$json_sources/JSONObject.java" "$json_sources/JSONStringer.java" "$json_sources/JSONTokener.java" \
  "$engine/interop/jni/java/com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java" \
  "$src/GraphPracticeTransport.java" "$src/GraphPracticeRecord.java" \
  "$src/ProductPracticeBands.java" "$src/StrictGraphJson.java" "$src/GraphPracticeBoard.java" "$src/GraphPracticeSession.java" "$android/tools/NativeGraphSessionSmoke.java"
java -Xcheck:jni -Djava.library.path="$host/lib" -cp "$out" \
  com.mohanpednekar.panchatarka.NativeGraphSessionSmoke "$host/graph-fixtures.tsv"
