#!/bin/sh
# Builds the iPhone and iPad app, exports a signed .ipa locally using manual
# signing (aligned with project.yml: Apple Distribution / HomePort CI Store),
# and uploads it to App Store Connect via xcrun altool.
#
#   APP_STORE_CONNECT_KEY=/path/to/AuthKey_<key id>.p8 \
#   APP_STORE_CONNECT_ISSUER=<issuer id> scripts/release-ios.sh
#
# Or, when AuthKey_<key id>.p8 already lives in ~/.appstoreconnect/private_keys
# (or API_PRIVATE_KEYS_DIR):
#
#   APP_STORE_CONNECT_KEY_ID=<key id> \
#   APP_STORE_CONNECT_ISSUER=<issuer id> scripts/release-ios.sh
#
# Set SKIP_UPLOAD=1 to archive and export the .ipa without uploading.
set -eu

cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

TEAM=$(sed -n 's/^DEVELOPMENT_TEAM *= *//p' Config/Signing.xcconfig | head -1)
[ -n "$TEAM" ] || { echo "Set DEVELOPMENT_TEAM in Config/Signing.xcconfig first." >&2; exit 1; }

EXPORT_OPTIONS="${EXPORT_OPTIONS:-ExportOptions.homeport.plist}"
[ -f "$EXPORT_OPTIONS" ] || { echo "Missing export options plist: $EXPORT_OPTIONS" >&2; exit 1; }

ALTOOL_KEY_ID=""
ALTOOL_KEY_DIR=""
if [ "${SKIP_UPLOAD:-0}" != "1" ]; then
    [ -n "${APP_STORE_CONNECT_ISSUER:-}" ] || {
        echo "Set APP_STORE_CONNECT_ISSUER (or SKIP_UPLOAD=1 for local export only)." >&2
        exit 1
    }
    if [ -n "${APP_STORE_CONNECT_KEY:-}" ]; then
        [ -f "$APP_STORE_CONNECT_KEY" ] || {
            echo "APP_STORE_CONNECT_KEY names no file: $APP_STORE_CONNECT_KEY" >&2
            exit 1
        }
        ALTOOL_KEY_DIR="$(cd "$(dirname "$APP_STORE_CONNECT_KEY")" && pwd)"
        key_file="$(basename "$APP_STORE_CONNECT_KEY")"
        ALTOOL_KEY_ID="${key_file#AuthKey_}"
        ALTOOL_KEY_ID="${ALTOOL_KEY_ID%.p8}"
    elif [ -n "${APP_STORE_CONNECT_KEY_ID:-}" ]; then
        ALTOOL_KEY_ID="$APP_STORE_CONNECT_KEY_ID"
    else
        echo "Set APP_STORE_CONNECT_KEY or APP_STORE_CONNECT_KEY_ID (or SKIP_UPLOAD=1)." >&2
        exit 1
    fi
fi

echo "Archiving (manual signing)..."
xcodebuild archive \
    -project OpenScreens.xcodeproj -scheme "OpenScreens iOS" -configuration Release \
    -destination "generic/platform=iOS" \
    -archivePath "$WORK/OpenScreens.xcarchive" \
    -clonedSourcePackagesDirPath "${CLONED_SOURCE_PACKAGES_DIR:-$WORK/packages}" \
    -quiet

echo "Exporting .ipa with $EXPORT_OPTIONS..."
xcodebuild -exportArchive \
    -archivePath "$WORK/OpenScreens.xcarchive" \
    -exportOptionsPlist "$EXPORT_OPTIONS" \
    -exportPath "$WORK/export"

IPA=$(find "$WORK/export" -maxdepth 1 -name '*.ipa' | head -n 1)
[ -n "$IPA" ] && [ -f "$IPA" ] || { echo "No .ipa produced in $WORK/export." >&2; exit 1; }
echo "Exported: $IPA"

if [ "${SKIP_UPLOAD:-0}" = "1" ]; then
    echo "SKIP_UPLOAD=1 set; skipping App Store Connect upload."
    exit 0
fi

echo "Uploading to App Store Connect via altool..."
if [ -n "$ALTOOL_KEY_DIR" ]; then
    API_PRIVATE_KEYS_DIR="$ALTOOL_KEY_DIR" xcrun altool --upload-app \
        -f "$IPA" -t ios \
        --apiKey "$ALTOOL_KEY_ID" --apiIssuer "$APP_STORE_CONNECT_ISSUER"
else
    xcrun altool --upload-app \
        -f "$IPA" -t ios \
        --apiKey "$ALTOOL_KEY_ID" --apiIssuer "$APP_STORE_CONNECT_ISSUER"
fi

echo "Uploaded. The build appears in TestFlight once Apple has processed it."
