#!/bin/zsh
# Compiles the language pack sources in LanguagePacks/ into build/LanguagePacks/*.kcpack plus index.json.
# build-app.sh runs it to build every pack into the app; upload the folder to a pack server only to offer
# newer versions or extra languages (see LanguagePacks/README.md).
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -z "${DEVELOPER_DIR:-}" ] && ! swift --version >/dev/null 2>&1 && [ -d /Library/Developer/CommandLineTools ]; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi
swift build -c release --product kcpack >/dev/null
"$(swift build -c release --show-bin-path)/kcpack" build LanguagePacks "${1:-build/LanguagePacks}"
