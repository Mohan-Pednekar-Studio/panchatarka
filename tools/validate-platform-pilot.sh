#!/usr/bin/env bash
# Source-only, unsigned compile probe for one explicitly selected platform.
# Invoke only inside an existing, separately reviewed and centrally admitted
# post-merge Mac job, never from PR CI or a new direct dispatch. The caller
# authenticates admission; the source check here does not grant queue authority.
# Use a disposable clean checkout: XcodeGen writes its ignored project/plists here.
set -euo pipefail
if [[ $# != 3 ]]; then
  echo 'Usage: validate-platform-pilot.sh <macos|tvos|visionos|watchos> <admitted-sha> <empty-output-directory>' >&2
  exit 2
fi
platform="$1"
expected="$2"
output="$3"
case "$platform" in
  macos) scheme=PanchaTarkaMac; sdk=macosx; destination='generic/platform=macOS' ;;
  tvos) scheme=PanchaTarkaTV; sdk=appletvsimulator; destination='generic/platform=tvOS Simulator' ;;
  visionos) scheme=PanchaTarkaVision; sdk=xrsimulator; destination='generic/platform=visionOS Simulator' ;;
  watchos) scheme=PanchaTarkaWatch; sdk=watchsimulator; destination='generic/platform=watchOS Simulator' ;;
  *) echo 'Unsupported platform' >&2; exit 2 ;;
esac
[[ "$expected" =~ ^[0-9a-f]{40}$ ]] || { echo 'Exact admitted SHA required' >&2; exit 2; }
root="$(cd "$(dirname "$0")/.." && pwd -P)"
[[ "$(git -C "$root" rev-parse HEAD)" == "$expected" ]] || { echo 'Checkout differs from admitted SHA' >&2; exit 1; }
[[ -z "$(git -C "$root" status --porcelain --untracked-files=normal)" ]] || { echo 'Clean admitted checkout required' >&2; exit 1; }
project="$root/ios/PanchaTarkaPlatformPilot.xcodeproj"
# Ignored generated files are invisible to the ordinary clean-checkout guard.
# Reject even a dangling symlink instead of consuming stale generation output.
if [[ -e "$project" || -L "$project" ]]; then
  echo 'Disposable checkout must not contain a pre-existing pilot project' >&2; exit 1
fi
for plist in "$root/ios/PlatformPilot/"*-Info.plist; do
  if [[ -e "$plist" || -L "$plist" ]]; then
    echo 'Disposable checkout must not contain generated pilot Info.plists' >&2; exit 1
  fi
done
[[ "$(uname -s)" == Darwin ]] || { echo 'Apple SDK compile requires existing admitted Mac job' >&2; exit 1; }
[[ "$output" == /* && -d "$output" ]] || {
  echo 'Existing absolute empty output directory required' >&2; exit 2;
}
output="$(cd "$output" && pwd -P)"
# Bash glob includes dotfiles, works on the stock macOS shell as well as Linux.
shopt -s nullglob dotglob
for entry in "$output"/*; do
  echo 'Output directory is not empty' >&2; exit 2
done
shopt -u nullglob dotglob
# Keep compiled output outside the disposable admitted source checkout.
# XcodeGen itself will create the ignored project and Info.plists inside it.
case "$output/" in "$root/"*) echo 'Output directory must be outside source' >&2; exit 2 ;; esac
command -v xcodegen >/dev/null
version="$(xcodebuild -version)"
printf '%s\n' "$version"
[[ "$(printf '%s\n' "$version" | head -n 1)" =~ ^Xcode\ 27([.][0-9]+)*$ ]] || { echo 'Xcode 27 is required' >&2; exit 1; }
sdk_version="$(xcrun --sdk "$sdk" --show-sdk-version)"
[[ "$sdk_version" =~ ^27([.][0-9]+)*$ ]] || { echo "SDK 27 unavailable for $platform" >&2; exit 1; }
(
  cd "$root/ios"
  xcodegen generate --spec platform-pilot.yml
)
[[ -f "$project/project.pbxproj" && ! -L "$project" && ! -L "$project/project.pbxproj" ]] || {
  echo 'Fresh XcodeGen project not produced' >&2; exit 1;
}
# Deliberately build, do not archive, sign, export, install, upload or promote.
# One path per invocation, with a separately visible platform-specific result.
xcodebuild -project "$project" -scheme "$scheme" \
  -configuration Release -sdk "$sdk" -destination "$destination" \
  -derivedDataPath "$output/DerivedData" -resultBundlePath "$output/platform-compile.xcresult" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build | tee "$output/platform-compile.log"
printf 'Unsigned %s compile only: %s (%s SDK %s). No delivery or device claim.\n' "$platform" "$expected" "$sdk" "$sdk_version"
