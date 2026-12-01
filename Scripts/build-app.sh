#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
configuration=${1:-debug}
swift build --configuration "$configuration"
bin_dir=$(swift build --configuration "$configuration" --show-bin-path)
app="${2:-.build/StowRow.app}"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin_dir/StowRow" "$app/Contents/MacOS/StowRow"
install -m 644 Support/Info.plist "$app/Contents/Info.plist"
install -m 644 Support/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
install -m 644 LICENSE "$app/Contents/Resources/LICENSE"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
printf '%s\n' "$app"
