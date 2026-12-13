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
if [ -n "${STOWROW_SIGN_IDENTITY:-}" ]; then
    /usr/bin/codesign --force --options runtime --timestamp --sign "$STOWROW_SIGN_IDENTITY" "$app"
    /usr/bin/codesign --verify -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
else
    /usr/bin/codesign --force --sign - "$app"
fi
/usr/bin/codesign --verify --strict "$app"
printf '%s\n' "$app"
