#!/usr/bin/env bash
# Kompilier-Check ohne iPhone und ohne Signierung: baut LaufTracker für den iOS-Simulator.
# Aufruf: scripts/build-sim.sh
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

echo "✅ Simulator-Build erfolgreich"
