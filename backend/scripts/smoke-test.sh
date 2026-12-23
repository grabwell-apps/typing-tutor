#!/bin/zsh
# Checks the test library's access rules against the local Supabase stack (`supabase start` first).
# Keys are read from `supabase status` each run; nothing is stored.
set -euo pipefail
cd "$(dirname "$0")/.."
eval "$(supabase status --agent no -o env 2>/dev/null | grep -E '^(API_URL|PUBLISHABLE_KEY|ANON_KEY|SECRET_KEY)=')"
T="$API_URL/rest/v1/library_texts"
fail=0
check() { # name, expected, actual
  if [[ "$2" == "$3" ]]; then print "ok   $1"; else print "FAIL $1 (expected $2, got $3)"; fail=1; fi
}
count() { /opt/homebrew/bin/python3 -I -c 'import json,sys; print(len(json.load(sys.stdin)))'; }

# The query the app sends.
q="select=slug,title,level,category,language,body,updated_at&published=eq.true&order=level.asc,title.asc&limit=500"

check "publishable key reads published texts" 11 "$(curl -s "$T?$q" -H "apikey: $PUBLISHABLE_KEY" | count)"
check "legacy anon key reads published texts" 11 "$(curl -s "$T?$q" -H "apikey: $ANON_KEY" -H "Authorization: Bearer $ANON_KEY" | count)"
check "language filter (en)" 10 "$(curl -s "$T?$q&language=eq.en" -H "apikey: $PUBLISHABLE_KEY" | count)"
check "drafts stay hidden even when asked for" 0 \
  "$(curl -s "$T?select=slug&slug=eq.draft-not-published" -H "apikey: $PUBLISHABLE_KEY" | count)"
check "public key cannot insert" 401 "$(curl -s -o /dev/null -w '%{http_code}' -X POST "$T" -H "apikey: $PUBLISHABLE_KEY" \
  -H 'Content-Type: application/json' -d '{"slug":"x","title":"x","level":"beginner","body":"'"$(printf 'word %.0s' {1..20})"'"}')"
check "public key cannot update" 401 "$(curl -s -o /dev/null -w '%{http_code}' -X PATCH "$T?slug=eq.night-sky" \
  -H "apikey: $PUBLISHABLE_KEY" -H 'Content-Type: application/json' -d '{"title":"changed"}')"
check "public key cannot delete" 401 "$(curl -s -o /dev/null -w '%{http_code}' -X DELETE "$T?slug=eq.night-sky" -H "apikey: $PUBLISHABLE_KEY")"
check "secret key sees the draft (RLS does the hiding)" 1 \
  "$(curl -s "$T?select=slug&slug=eq.draft-not-published" -H "apikey: $SECRET_KEY" | count)"
check "bad level is rejected by the table" 400 "$(curl -s -o /dev/null -w '%{http_code}' -X POST "$T" -H "apikey: $SECRET_KEY" \
  -H 'Content-Type: application/json' -d '{"slug":"bad-level","title":"x","level":"expert","body":"'"$(printf 'word %.0s' {1..20})"'"}')"
exit $fail
