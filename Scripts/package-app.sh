#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
configuration=${1:-release}
output_root=${2:-.build/packages}

if [ -n "${STOWROW_SIGN_IDENTITY:-}" ] || [ -n "${STOWROW_NOTARY_PROFILE:-}" ]; then
    : "${STOWROW_SIGN_IDENTITY:?Set your personal Developer ID Application identity}"
    : "${STOWROW_NOTARY_PROFILE:?Set the notarytool keychain profile name}"
fi

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/stowrow-package.XXXXXX")
package_dir=
trap 'rm -rf "$work_dir"; [ -z "$package_dir" ] || rm -rf "$package_dir"' EXIT

app="$work_dir/StowRow.app"
Scripts/build-app.sh "$configuration" "$app" >&2
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
if ! printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    printf 'Invalid StowRow version: %s\n' "$version" >&2
    exit 1
fi

mkdir -p "$output_root"
output_root=$(cd "$output_root" && pwd -P)
package_dir=$(mktemp -d "$output_root/v$version.XXXXXX")
archive_name="StowRow-v$version-macos-arm64.zip"
archive="$package_dir/$archive_name"

if [ -n "${STOWROW_NOTARY_PROFILE:-}" ]; then
    /usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$work_dir/submission.zip"
    xcrun notarytool submit "$work_dir/submission.zip" --keychain-profile "$STOWROW_NOTARY_PROFILE" --wait >&2
    xcrun stapler staple "$app" >&2
    xcrun stapler validate "$app" >&2
    /usr/sbin/spctl --assess --type execute "$app" >&2
fi
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
/usr/bin/ditto -x -k "$archive" "$work_dir/unpacked"
unpacked_app="$work_dir/unpacked/StowRow.app"
/usr/bin/codesign --verify --strict "$unpacked_app"
/usr/bin/lipo -verify_arch arm64 "$unpacked_app/Contents/MacOS/StowRow"
"$unpacked_app/Contents/MacOS/StowRow" --self-check >&2

(
    cd "$package_dir"
    /usr/bin/shasum -a 256 "$archive_name" > SHA256SUMS
)
package_dir=
printf '%s\n' "$archive"
