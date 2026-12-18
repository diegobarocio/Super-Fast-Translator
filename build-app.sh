#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
build_args=(-c release)
case "${1:-}" in
    --universal) build_args+=(--arch arm64 --arch x86_64) ;;
    '') ;;
    *) printf 'Usage: bash build-app.sh [--universal]\n' >&2; exit 1 ;;
esac
swift build "${build_args[@]}"
binary_dir="$(swift build "${build_args[@]}" --show-bin-path)"
app="dist/Super Fast Translator.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp LICENSE "$app/Contents/Resources/LICENSE"
cp "$binary_dir/SuperFastTranslator" "$app/Contents/MacOS/SuperFastTranslator"
# Debug symbols can contain absolute paths from the build machine.
xcrun strip -S "$app/Contents/MacOS/SuperFastTranslator"

if [[ -n "${SFT_VERSION:-}" ]]; then
    [[ "$SFT_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { printf 'Expected a version like 0.1.0.\n' >&2; exit 1; }
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $SFT_VERSION" "$app/Contents/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $SFT_VERSION" "$app/Contents/Info.plist"
fi

if [[ -n "${SFT_SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SFT_SIGN_IDENTITY" "$app"
else
    codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
