#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'hdiutil detach -quiet -force "$tmp/card" 2>/dev/null || true; rm -rf "$tmp"' EXIT
# A small exFAT disk stands in for a memory card.
mkdir "$tmp/card"
hdiutil create -quiet -size 10m -fs ExFAT -volname TESTCARD "$tmp/card.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$tmp/card" "$tmp/card.dmg"
swiftc -D TESTING -parse-as-library -target "$(uname -m)-apple-macos13.0" Sources/*.swift Tests/check.swift -o "$tmp/check"
sign="$PWD/scripts/sign.swift"
(
    cd "$tmp"
    mkdir Resources
    export PHOTOSHRINK_RELEASE_KEY="$tmp/test.key"
    swift "$sign" --setup
    cp Resources/release.pub .
    echo fixture > archive.zip
    swift "$sign" archive.zip
)
"$tmp/check" "$tmp/archive.zip" "$tmp/card"
