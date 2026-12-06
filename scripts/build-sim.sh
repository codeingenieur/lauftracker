#!/usr/bin/env bash
# Compile check without an iPhone and without signing: builds LaufTracker for the iOS Simulator.
# Usage: scripts/build-sim.sh
set -euo pipefail
cd "$(dirname "$0")/.."

xcodebuild \
  -project LaufTracker.xcodeproj \
  -scheme LaufTracker \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build \
  -quiet \
  build

echo "✅ Simulator build succeeded"
