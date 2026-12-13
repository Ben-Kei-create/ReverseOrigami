#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ $# == 0 ]]; then
  export CAPTURE_ROOT=$(mktemp -d)
  trap 'Scripts/capture.sh clean' EXIT
  for stage in build boot shoot; do Scripts/capture.sh "$stage"; done
  exit 0
fi
out=${CAPTURE_ROOT:?}
if [[ "$1" == build ]]; then
  xcodebuild -project Oriversi.xcodeproj -scheme Oriversi -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$out" ONLY_ACTIVE_ARCH=YES ARCHS="$(uname -m)" build
  exit 0
fi
if [[ "$1" == boot ]]; then
  device=$(xcrun simctl create OriversiCapture com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro)
  echo "$device" > "$out/device"
  xcrun simctl bootstatus "$device" -b
  exit 0
fi
[[ -f "$out/device" ]] || exit 1
device=$(cat "$out/device")
if [[ "$1" == clean ]]; then
  xcrun simctl shutdown "$device" || true
  xcrun simctl delete "$device"
  exit 0
fi
[[ "$1" == shoot ]] || exit 1
app="$out/Build/Products/Debug-iphonesimulator/Oriversi.app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
xcrun simctl install "$device" "$app"
mkdir -p Screenshots
for scene in home duel endless lesson shop fold; do
  SIMCTL_CHILD_ORIVERSI_CAPTURE=$scene xcrun simctl launch --terminate-running-process "$device" "$bundle"
  sleep 10
  xcrun simctl io "$device" screenshot "Screenshots/$scene.png"
  xcrun simctl terminate "$device" "$bundle"
done
