#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

if [[ -n "${SFT_NOTARY_PROFILE:-}" && -z "${SFT_SIGN_IDENTITY:-}" ]]; then
    printf 'A Developer ID Application signing identity is required for notarization.\n' >&2
    exit 1
fi

bash build-app.sh --universal
app="dist/Super Fast Translator.app"
archive_name="Super-Fast-Translator-macOS.zip"
archive="dist/$archive_name"
staging="$(mktemp -d)"
cleanup() {
    rm -f "$staging/submission.zip" "$staging/notarized.zip"
    rmdir "$staging"
}
trap cleanup EXIT
ditto -c -k --norsrc --keepParent "$app" "$staging/submission.zip"

if [[ -n "${SFT_NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$staging/submission.zip" --keychain-profile "$SFT_NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
    ditto -c -k --norsrc --keepParent "$app" "$staging/notarized.zip"
    cp "$staging/notarized.zip" "$archive"
else
    cp "$staging/submission.zip" "$archive"
fi

(cd dist && shasum -a 256 "$archive_name" > "$archive_name.sha256")
printf '%s\n' "$archive"
