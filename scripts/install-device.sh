#!/usr/bin/env bash
# Builds LaufTracker (including the share extension), installs it on the iPhone connected by cable
# and launches it.
#
# Usage:    scripts/install-device.sh
# Optional: TEAM_ID=ABCDE12345 DEVICE_ID=<UDID> scripts/install-device.sh
#
# Requirements: Apple ID signed in to Xcode, iPhone unlocked, "Trust" confirmed, Developer Mode on.
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID="de.tobias.lauftracker"

# --- Team ID: environment -> project file -> development certificate in the keychain ---
TEAM_ID="${TEAM_ID:-}"
if [ -z "$TEAM_ID" ]; then
  TEAM_ID="$(grep -m1 -oE 'DEVELOPMENT_TEAM = [A-Z0-9]{10}' LaufTracker.xcodeproj/project.pbxproj | awk '{print $3}' || true)"
fi
if [ -z "$TEAM_ID" ]; then
  TEAM_ID="$(security find-certificate -c "Apple Development" -p 2>/dev/null \
    | openssl x509 -noout -subject 2>/dev/null \
    | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' || true)"
fi
if [ -z "$TEAM_ID" ]; then
  echo "❌ No team ID found. Pick the team once under Signing in Xcode or set TEAM_ID=…" >&2
  exit 1
fi
echo "Team: $TEAM_ID"

# --- Find the connected iPhone (UDID for xcodebuild, identifier for devicectl) ---
DEVICE_JSON="$(mktemp)"
trap 'rm -f "$DEVICE_JSON"' EXIT
xcrun devicectl list devices --json-output "$DEVICE_JSON" >/dev/null
read -r DEVICE_UDID DEVICE_IDENT DEVICE_NAME < <(python3 - "$DEVICE_JSON" "${DEVICE_ID:-}" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
wanted = sys.argv[2]
for d in data.get("result", {}).get("devices", []):
    hw = d.get("hardwareProperties", {})
    conn = d.get("connectionProperties", {})
    if hw.get("platform") != "iOS" or conn.get("pairingState") != "paired":
        continue
    udid = hw.get("udid", "")
    if wanted and wanted not in (udid, d.get("identifier")):
        continue
    name = d.get("deviceProperties", {}).get("name", "iPhone").replace(" ", "_")
    print(udid, d.get("identifier", udid), name)
    break
PY
) || true
if [ -z "${DEVICE_UDID:-}" ]; then
  echo "❌ No paired iPhone found. Check the cable, unlock it, confirm \"Trust\" and enable Developer Mode." >&2
  exit 1
fi
echo "Device: ${DEVICE_NAME//_/ } ($DEVICE_UDID)"

# --- Build ---
xcodebuild \
  -project LaufTracker.xcodeproj \
  -scheme LaufTracker \
  -configuration Debug \
  -destination "id=$DEVICE_UDID" \
  -derivedDataPath build \
  -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  -quiet \
  build

APP="build/Build/Products/Debug-iphoneos/LaufTracker.app"

# --- Install & launch ---
xcrun devicectl device install app --device "$DEVICE_IDENT" "$APP"
xcrun devicectl device process launch --device "$DEVICE_IDENT" "$BUNDLE_ID" || \
  echo "ℹ️ App installed but launch failed – the iPhone may be locked or the developer not trusted yet (Settings → General → VPN & Device Management)."

echo "✅ LaufTracker is on the iPhone. Note: with a free Apple ID the app runs for 7 days – then run this script again."
