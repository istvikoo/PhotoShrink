#!/bin/zsh
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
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
"$tmp/check" "$tmp/archive.zip"
