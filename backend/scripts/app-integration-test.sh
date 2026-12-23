#!/bin/zsh
# Runs the app's library client (KeyCoachCore) against the local Supabase stack.
set -euo pipefail
cd "$(dirname "$0")/.."
eval "$(supabase status --agent no -o env 2>/dev/null | grep -E '^(API_URL|PUBLISHABLE_KEY)=')"
cd ..
KEYCOACH_LIBRARY_TEST_URL="$API_URL" KEYCOACH_LIBRARY_TEST_KEY="$PUBLISHABLE_KEY" ./scripts/test.sh --filter liveLibrary
