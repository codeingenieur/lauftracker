#!/usr/bin/env bash
# Runs every style check: swift-format, SwiftLint and (if installed) the Python PEP 8/257 checkers.
# Usage: scripts/lint.sh          check only
#        scripts/lint.sh --fix    let swift-format and SwiftLint fix what they can, then check
# SwiftLint: brew install swiftlint · Python: pip install pycodestyle pydocstyle
set -uo pipefail
cd "$(dirname "$0")/.."

SWIFT_DIRS=(LaufTracker Shared ShareExtension tools)
status=0

if [ "${1:-}" = "--fix" ]; then
  swift format -i -r --parallel "${SWIFT_DIRS[@]}"
  command -v swiftlint >/dev/null && swiftlint lint --fix --quiet
fi

echo "▸ swift-format"
swift format lint -r --strict "${SWIFT_DIRS[@]}" || status=1

echo "▸ SwiftLint"
if command -v swiftlint >/dev/null; then
  swiftlint lint --quiet --strict || status=1
else
  echo "  skipped – install with: brew install swiftlint"
fi

echo "▸ Python (PEP 8 / PEP 257)"
if command -v pycodestyle >/dev/null && command -v pydocstyle >/dev/null; then
  pycodestyle tools/ || status=1
  pydocstyle --convention=pep257 tools/ || status=1
else
  echo "  skipped – install with: pip install pycodestyle pydocstyle"
fi

if [ "$status" -eq 0 ]; then echo "✅ All checks passed"; else echo "❌ Style issues found"; fi
exit "$status"
