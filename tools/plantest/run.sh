#!/usr/bin/env bash
# Kompiliert TrainingPlan.swift mit Stubs und druckt den Plan.
# Aufruf: tools/plantest/run.sh                → Standard der App (Padel, Mo, alle 2 Wochen)
#         tools/plantest/run.sh 2              → jede Woche Mittwoch (0 = Mo … 6 = So, -1 = keiner)
#         tools/plantest/run.sh 0 1            → alle 2 Wochen Montag, ab Woche 2 (Parität 0/1)
set -euo pipefail
cd "$(dirname "$0")"
OUT="$(mktemp -d)"
swiftc Stubs.swift ../../LaufTracker/TrainingPlan.swift main.swift -o "$OUT/plantest"
"$OUT/plantest" ${@+"$@"}
