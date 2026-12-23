#!/bin/zsh
# Packages a built app for installing without the source: build/release/GrabwellTypingTutor-<version>.dmg (the app and a link to
# Applications), INSTALL.txt and SHA256SUMS.txt. Run ./scripts/build-app.sh first; the version is the one it built.
set -euo pipefail
cd "$(dirname "$0")/.."
APP_NAME="Grabwell Typing Tutor"
FILE_NAME=GrabwellTypingTutor   # no spaces: download addresses stay plain
APP="build/$APP_NAME.app"
[ -d "$APP" ] || { echo "No $APP: run ./scripts/build-app.sh first" >&2; exit 1; }
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
codesign --verify --deep "$APP"

OUT=build/release
NAME="$FILE_NAME-$VERSION"
rm -rf "$OUT"; mkdir -p "$OUT"

cat > "$OUT/INSTALL.txt" <<NOTES
$APP_NAME $VERSION: installing

1. Open $NAME.dmg and drag $APP_NAME to Applications.
2. The app is signed ad hoc (not by an Apple Developer ID), so the first time macOS refuses to open it. Either:
   - open it once, then System Settings › Privacy & Security › "Open Anyway"; or
   - in Terminal: xattr -dr com.apple.quarantine "/Applications/$APP_NAME.app"
3. Every typing language is already inside the app (Settings › Language › "Practise typing in"); nothing else to download.
Requires macOS 14 or later, on a Mac of the same kind it was built on ($(uname -m)).
NOTES

# Disk image: the app (copied with ditto so signatures and attributes stay intact), Applications, the notes.
STAGE=$(mktemp -d "/tmp/$FILE_NAME-dmg.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
cp "$OUT/INSTALL.txt" "$STAGE/INSTALL.txt"
hdiutil create -quiet -volname "$APP_NAME $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -imagekey zlib-level=9 \
  "$OUT/$NAME.dmg"
hdiutil verify -quiet "$OUT/$NAME.dmg"
(cd "$OUT" && shasum -a 256 "$NAME.dmg" INSTALL.txt > SHA256SUMS.txt)
echo "packaged $OUT/$NAME.dmg"
