#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d /private/tmp/Reel.XXXXXXXX)
app="$tmp/Reel.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp -X Info.plist "$app/"
cp -X Reel.icns "$app/Resources/"
cp -X LICENSE "$app/Resources/LICENSE.txt"
cp -X NOTICE.md "$app/Resources/"
swiftc -module-cache-path "${TMPDIR:-/tmp}/ReelCache" -target arm64-apple-macosx27.0 *.swift -o "$app/MacOS/Reel"
codesign --force --sign - "$tmp/Reel.app"
codesign --verify --strict "$tmp/Reel.app"
ditto -ck --keepParent --norsrc "$tmp/Reel.app" ../Reel.zip
ditto --noextattr --norsrc "$tmp/Reel.app" ../Reel.app
codesign --verify ../Reel.app
