#!/usr/bin/env bash
# Build, sign, notarize, and package Tally as a release DMG.
#
# Required environment variables:
#   DEVELOPER_ID_APPLICATION  — "Developer ID Application: Your Name (TEAMID)"
#   APPLE_ID                  — Apple ID email for notarytool
#   APP_SPECIFIC_PASSWORD     — app-specific password
#   TEAM_ID                   — 10-character team id
#
# Usage: ./scripts/dist.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PACKAGE="$REPO_ROOT/Apps/Tally"
BUILD_DIR="$APP_PACKAGE/build"
APP_BUNDLE="$BUILD_DIR/Tally.app"
DMG_PATH="$BUILD_DIR/Tally.dmg"
ENTITLEMENTS="$APP_PACKAGE/Sources/Tally/Resources/Tally.entitlements"

require_env() {
  local name="$1"
  if [ -z "${!name:-}" ]; then
    echo "error: $name is not set."
    echo "See script header in scripts/dist.sh for required signing/notarization variables."
    exit 1
  fi
}

require_env DEVELOPER_ID_APPLICATION
require_env APPLE_ID
require_env APP_SPECIFIC_PASSWORD
require_env TEAM_ID

echo "→ release build"
"$REPO_ROOT/scripts/build-app.sh" release

if [ ! -d "$APP_BUNDLE" ]; then
  echo "error: $APP_BUNDLE not found after build"
  exit 1
fi

echo "→ codesign with Developer ID"
codesign --force --deep \
  --sign "$DEVELOPER_ID_APPLICATION" \
  --options runtime \
  --entitlements "$ENTITLEMENTS" \
  --identifier ai.tally.app \
  "$APP_BUNDLE"

ZIP_PATH="$BUILD_DIR/Tally.zip"
echo "→ zip for notarization"
ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "→ notarize"
xcrun notarytool submit "$ZIP_PATH" \
  --apple-id "$APPLE_ID" \
  --password "$APP_SPECIFIC_PASSWORD" \
  --team-id "$TEAM_ID" \
  --wait

echo "→ staple"
xcrun stapler staple "$APP_BUNDLE"

echo "→ create DMG"
rm -f "$DMG_PATH"
hdiutil create -volname "Tally" -srcfolder "$APP_BUNDLE" -ov -format UDZO "$DMG_PATH"

echo "done: $DMG_PATH"
