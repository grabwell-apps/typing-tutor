#!/bin/zsh
# Uploads build/LanguagePacks (index.json and *.kcpack) to the "language-packs" storage bucket.
# Run by the project owner only. Needs SUPABASE_URL and SUPABASE_SERVICE_KEY in the environment; the service key
# stays on this machine and must never go into the app or .env for the app build.
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${SUPABASE_URL:?set SUPABASE_URL (e.g. https://abcd.supabase.co or http://127.0.0.1:54321)}"
: "${SUPABASE_SERVICE_KEY:?set SUPABASE_SERVICE_KEY (service role / secret key)}"
DIR=${1:-build/LanguagePacks}
[ -f "$DIR/index.json" ] || { print -u2 "error: $DIR/index.json missing; run scripts/build-packs.sh first"; exit 1; }
upload() { # file content-type
  curl -fsS -X POST "$SUPABASE_URL/storage/v1/object/language-packs/$(basename "$1")" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_KEY" -H "apikey: $SUPABASE_SERVICE_KEY" \
    -H "x-upsert: true" -H "Content-Type: $2" -H "Cache-Control: max-age=300" --data-binary "@$1" >/dev/null
  print "uploaded $(basename "$1")"
}
# Packs first, the index last, so the index never lists a file that isn't there yet.
for f in "$DIR"/*.kcpack; do upload "$f" application/octet-stream; done
upload "$DIR/index.json" application/json
