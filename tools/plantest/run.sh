#!/usr/bin/env bash
# Kompiliert TrainingPlan.swift mit Stubs und druckt den Plan. Aufruf: tools/plantest/run.sh [Tennistag 0–6, -1 = keiner]
set -euo pipefail
cd "$(dirname "$0")"
OUT="$(mktemp -d)"
swiftc Stubs.swift ../../LaufTracker/TrainingPlan.swift main.swift -o "$OUT/plantest"
TENNIS="${1:-2}"
if [ "$TENNIS" = "-1" ]; then "$OUT/plantest" none; else "$OUT/plantest" "$TENNIS"; fi
