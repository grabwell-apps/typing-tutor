#!/bin/zsh
# Runs the app's library client (TypingTutorCore) against the local Supabase stack.
set -euo pipefail
cd "$(dirname "$0")/.."
eval "$(supabase status --agent no -o env 2>/dev/null | grep -E '^(API_URL|PUBLISHABLE_KEY)=')"
cd ..
TYPING_TUTOR_LIBRARY_TEST_URL="$API_URL" TYPING_TUTOR_LIBRARY_TEST_KEY="$PUBLISHABLE_KEY" ./scripts/test.sh --filter liveLibrary
