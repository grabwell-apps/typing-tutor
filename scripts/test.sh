#!/bin/zsh
# Runs the unit tests. If Xcode is installed but not set up yet (licence not accepted),
# falls back to the Command Line Tools and points the compiler at their Swift Testing plugin.
set -euo pipefail
cd "$(dirname "$0")/.."
CLT=/Library/Developer/CommandLineTools
if [ -z "${DEVELOPER_DIR:-}" ] && ! swift --version >/dev/null 2>&1 && [ -d $CLT ]; then
  export DEVELOPER_DIR=$CLT
fi
if [ "${DEVELOPER_DIR:-}" = "$CLT" ]; then
  swift test -Xswiftc -plugin-path -Xswiftc $CLT/usr/lib/swift/host/plugins/testing "$@"
else
  swift test "$@"
fi
