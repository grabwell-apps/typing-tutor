#!/bin/zsh
# Builds Grabwell Typing Tutor and wraps it in a double-clickable .app bundle in ./build.
set -euo pipefail
cd "$(dirname "$0")/.."
CONFIG=${1:-release}
# If Xcode is installed but not set up yet (e.g. licence not accepted), fall back to the Command Line Tools.
if [ -z "${DEVELOPER_DIR:-}" ] && ! swift --version >/dev/null 2>&1 && [ -d /Library/Developer/CommandLineTools ]; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi

# Build-time settings come from .env (see .env.example); variables already set in the environment win.
# Only these keys are read, as plain KEY=value lines; the file is never executed.
read_env() { # name
  local name=$1 value=""
  if [ -n "${(P)name:-}" ]; then print -r -- "${(P)name}"; return; fi
  if [ -f .env ]; then
    value=$(grep -E "^[[:space:]]*${name}[[:space:]]*=" .env | tail -1 | sed -E "s/^[^=]*=[[:space:]]*//; s/[[:space:]]+$//; s/^\"(.*)\"$/\1/; s/^'(.*)'$/\1/" || true)
  fi
  print -r -- "$value"
}
LIBRARY_URL=$(read_env TYPING_TUTOR_LIBRARY_URL)
LIBRARY_KEY=$(read_env TYPING_TUTOR_LIBRARY_KEY)
PACKS_URL=$(read_env TYPING_TUTOR_PACKS_URL)
if [ -n "$LIBRARY_KEY" ]; then
  # A secret key would let anyone who opens the app write to the database. Refuse it.
  payload=$(print -r -- "$LIBRARY_KEY" | cut -d. -f2 | tr '_-' '/+')
  while [ $(( ${#payload} % 4 )) -ne 0 ]; do payload="$payload="; done
  if [[ "$LIBRARY_KEY" == sb_secret_* ]] || print -r -- "$payload" | base64 -d 2>/dev/null | grep -q '"service_role"'; then
    print -u2 "error: TYPING_TUTOR_LIBRARY_KEY is a secret (service) key. Use the project's publishable or anon key."
    exit 1
  fi
fi
if [[ ( -n "$LIBRARY_URL" && -z "$LIBRARY_KEY" ) || ( -z "$LIBRARY_URL" && -n "$LIBRARY_KEY" ) ]]; then
  print -u2 "error: set both TYPING_TUTOR_LIBRARY_URL and TYPING_TUTOR_LIBRARY_KEY, or neither."
  exit 1
fi
xml_escape() { print -r -- "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
LIBRARY_PLIST=""
if [ -n "$LIBRARY_URL" ]; then
  LIBRARY_PLIST="  <key>KCLibraryURL</key><string>$(xml_escape "$LIBRARY_URL")</string>
  <key>KCLibraryKey</key><string>$(xml_escape "$LIBRARY_KEY")</string>"
  print "Online test library: $LIBRARY_URL"
else
  print "Online test library: not configured (set TYPING_TUTOR_LIBRARY_URL and TYPING_TUTOR_LIBRARY_KEY in .env)"
fi

if [ -n "$PACKS_URL" ]; then
  if [[ "$PACKS_URL" != https://* && "$PACKS_URL" != http://127.0.0.1* && "$PACKS_URL" != http://localhost* ]]; then
    print -u2 "error: TYPING_TUTOR_PACKS_URL must be https (plain http only for 127.0.0.1 or localhost)."
    exit 1
  fi
  LIBRARY_PLIST="$LIBRARY_PLIST
  <key>KCPacksURL</key><string>$(xml_escape "$PACKS_URL")</string>"
  print "Language packs: $PACKS_URL"
elif [ -n "$LIBRARY_URL" ]; then
  print "Language packs: $LIBRARY_URL/storage/v1/object/public/language-packs"
else
  print "Language packs: no server (install from file only; set TYPING_TUTOR_PACKS_URL in .env)"
fi

APP_NAME="Grabwell Typing Tutor"
EXECUTABLE=GrabwellTypingTutor
swift build -c "$CONFIG" --product TypingTutor
BIN="$(swift build -c "$CONFIG" --show-bin-path)/TypingTutor"
APP="build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$EXECUTABLE"
# No debug or local symbols in the shipped app (they carry build paths).
strip -S -x "$APP/Contents/MacOS/$EXECUTABLE"
[ -f Packaging/AppIcon.icns ] || { swift scripts/make-icon.swift build/AppIcon.iconset && iconutil -c icns build/AppIcon.iconset -o Packaging/AppIcon.icns; }
cp Packaging/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Every typing language: LanguagePacks/<code>/ -> Resources/LanguagePacks/<code>.kcpack + index.json (about 2 MB).
./scripts/build-packs.sh "$APP/Contents/Resources/LanguagePacks" | tail -1
# Interface translations: Localization/<lang>.json -> <lang>.lproj/Localizable.strings (see scripts/strings.py).
PYTHON=$(command -v /opt/homebrew/bin/python3 || command -v python3)
LANGS=$("$PYTHON" -I scripts/strings.py build "$APP/Contents/Resources")
LOCALIZATIONS=""
for lang in ${=LANGS}; do LOCALIZATIONS="$LOCALIZATIONS<string>$lang</string>"; done
print "Interface languages: $LANGS"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>app.grabwell.typingtutor</string>
  <key>CFBundleExecutable</key><string>$EXECUTABLE</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array>$LOCALIZATIONS</array>
  <key>CFBundleShortVersionString</key><string>0.3.1</string>
  <key>CFBundleVersion</key><string>4</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.education</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <!-- Lets a development build talk to a library running on this Mac over plain http. -->
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
$LIBRARY_PLIST
</dict>
</plist>
PLIST
# Signing: our self-signed "Grabwell Utilities" certificate when this Mac has it (the app keeps its macOS permissions
# and Keychain access across updates), otherwise ad hoc. Setup and backup: ~/.grabwell-signing/README.txt.
SIGN_DIR="${GRABWELL_SIGNING_DIR:-$HOME/.grabwell-signing}"
SIGN_KC="$HOME/Library/Keychains/grabwell-signing.keychain-db"
if [ -f "$SIGN_DIR/keychain-password.txt" ] && [ -f "$SIGN_KC" ]; then
  security unlock-keychain -p "$(cat "$SIGN_DIR/keychain-password.txt")" "$SIGN_KC"
  SIGN_ARGS=(--keychain "$SIGN_KC" --sign "Grabwell Utilities")
else
  SIGN_ARGS=(--sign -)
fi
codesign --force "${SIGN_ARGS[@]}" "$APP" >/dev/null
echo "Built $APP"
