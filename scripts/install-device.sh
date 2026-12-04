#!/usr/bin/env bash
# Baut LaufTracker (inkl. Teilen-Erweiterung), installiert die App auf dem per Kabel verbundenen
# iPhone und startet sie.
#
# Aufruf:  scripts/install-device.sh
# Optional: TEAM_ID=ABCDE12345 DEVICE_ID=<UDID> scripts/install-device.sh
#
# Voraussetzungen: Apple-ID in Xcode angemeldet, iPhone entsperrt, „Vertrauen“ bestätigt, Entwicklermodus an.
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID="de.tobias.lauftracker"

# --- Team-ID: Umgebung → Projektdatei → Entwicklerzertifikat im Schlüsselbund ---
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
  echo "❌ Keine Team-ID gefunden. In Xcode einmal unter Signing das Team wählen oder TEAM_ID=… setzen." >&2
  exit 1
fi
echo "Team: $TEAM_ID"

# --- Angeschlossenes iPhone finden (UDID für xcodebuild, Identifier für devicectl) ---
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
  echo "❌ Kein gekoppeltes iPhone gefunden. Kabel, Entsperren, „Vertrauen“ und Entwicklermodus prüfen." >&2
  exit 1
fi
echo "Gerät: ${DEVICE_NAME//_/ } ($DEVICE_UDID)"

# --- Bauen ---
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

# --- Installieren & starten ---
xcrun devicectl device install app --device "$DEVICE_IDENT" "$APP"
xcrun devicectl device process launch --device "$DEVICE_IDENT" "$BUNDLE_ID" || \
  echo "ℹ️ App installiert, Start fehlgeschlagen – evtl. iPhone gesperrt oder Entwickler noch nicht vertraut (Einstellungen → Allgemein → VPN & Geräteverwaltung)."

echo "✅ LaufTracker ist auf dem iPhone. Hinweis: Mit kostenloser Apple-ID läuft die App 7 Tage – dann dieses Skript erneut ausführen."
