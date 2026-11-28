#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
swift build
bin_dir=$(swift build --show-bin-path)
app=".build/StowRow.app"

mkdir -p "$app/Contents/MacOS"
install -m 755 "$bin_dir/StowRow" "$app/Contents/MacOS/StowRow"
install -m 644 Support/Info.plist "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
printf '%s\n' "$app"
