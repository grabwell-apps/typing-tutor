#!/bin/zsh
# Collects every localizable interface string (SwiftUI text literals and String(localized:)) by compiling with
# the compiler's string extraction, and writes Localization/en.json (key -> English, with source locations).
# With --gaps, also lists English-looking literals in the app that are NOT localizable, for review.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${DEVELOPER_DIR:-}" ] && ! swift --version >/dev/null 2>&1 && [ -d /Library/Developer/CommandLineTools ]; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi
OUT=$(mktemp -d)
swift build --scratch-path .build/strings -Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path \
  -Xswiftc "$OUT" >/dev/null
/opt/homebrew/bin/python3 -I scripts/strings.py collect "$OUT" Localization/en.json ${1:-}
rm -rf "$OUT"
