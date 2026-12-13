#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(mktemp -d)
# Use a disposable simulator so existing games and settings stay untouched.
runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; print(max((r for r in json.load(sys.stdin)["runtimes"] if ".iOS-" in r["identifier"] and r["isAvailable"]),key=lambda r:tuple(map(int,r["version"].split("."))))["identifier"])')
device=$(xcrun simctl create OriversiCapture com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro "$runtime")
trap 'xcrun simctl shutdown "$device" || true; xcrun simctl delete "$device"' EXIT
xcodebuild -project Oriversi.xcodeproj -scheme Oriversi -configuration Debug -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$out" build
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
app="$out/Build/Products/Debug-iphonesimulator/Oriversi.app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
xcrun simctl install "$device" "$app"
mkdir -p Screenshots
for scene in home duel endless lesson; do
  SIMCTL_CHILD_ORIVERSI_CAPTURE=$scene xcrun simctl launch --terminate-running-process "$device" "$bundle"
  sleep 10
  xcrun simctl io "$device" screenshot "Screenshots/$scene.png"
  xcrun simctl terminate "$device" "$bundle"
done
