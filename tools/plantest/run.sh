#!/usr/bin/env bash
# Compiles TrainingPlan.swift with stubs and prints the plan.
# Usage: tools/plantest/run.sh        -> app defaults (padel, Monday, every other week)
#        tools/plantest/run.sh 2      -> every Wednesday (0 = Mon … 6 = Sun, -1 = none)
#        tools/plantest/run.sh 0 1    -> every other Monday, starting in week 2 (parity 0/1)
set -euo pipefail
cd "$(dirname "$0")"
OUT="$(mktemp -d)"
swiftc Stubs.swift ../../LaufTracker/TrainingPlan.swift main.swift -o "$OUT/plantest"
"$OUT/plantest" ${@+"$@"}
