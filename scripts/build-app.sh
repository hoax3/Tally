#!/usr/bin/env bash
# Build Tally as a proper .app bundle so AppKit/UN/EventKit don't reject the
# bare swift-build executable. Outputs Apps/Tally/build/Tally.app.
#
# Usage:
#   ./scripts/build-app.sh                   # debug build
#   ./scripts/build-app.sh release           # release build
#   ./scripts/build-app.sh debug --open      # build + `open`
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PACKAGE="$REPO_ROOT/Apps/Tally"

CONFIG="${1:-debug}"
OPEN_AFTER=0
for arg in "$@"; do
    if [ "$arg" = "--open" ]; then
        OPEN_AFTER=1
    fi
done

case "$CONFIG" in
    debug|release) ;;
    *) echo "config must be 'debug' or 'release'"; exit 1;;
esac

BUNDLE_DIR="$APP_PACKAGE/build/Tally.app"
PLIST_PATH="$APP_PACKAGE/Sources/Tally/Resources/Info.plist"
ENTITLEMENTS_PATH="$APP_PACKAGE/Sources/Tally/Resources/Tally.entitlements"
ICON_PATH="$APP_PACKAGE/Sources/Tally/Resources/AppIcon.icns"
MENUBAR_ICON_PATH="$APP_PACKAGE/Sources/Tally/Resources/MenuBarIcon.png"
MENUBAR_ICON_2X_PATH="$APP_PACKAGE/Sources/Tally/Resources/MenuBarIcon@2x.png"

echo "→ swift build -c $CONFIG"
(cd "$APP_PACKAGE" && swift build -c "$CONFIG")

ARCH="$(uname -m)"
case "$ARCH" in
    arm64) PLATFORM_DIR="arm64-apple-macosx" ;;
    x86_64) PLATFORM_DIR="x86_64-apple-macosx" ;;
    *) echo "unknown arch: $ARCH"; exit 1;;
esac
EXECUTABLE_PATH="$APP_PACKAGE/.build/$PLATFORM_DIR/$CONFIG/Tally"

if [ ! -f "$EXECUTABLE_PATH" ]; then
    echo "executable not found at $EXECUTABLE_PATH"
    exit 1
fi

echo "→ assembling $BUNDLE_DIR"
rm -rf "$BUNDLE_DIR"
mkdir -p "$BUNDLE_DIR/Contents/MacOS"
mkdir -p "$BUNDLE_DIR/Contents/Resources"

cp "$EXECUTABLE_PATH" "$BUNDLE_DIR/Contents/MacOS/Tally"
cp "$PLIST_PATH" "$BUNDLE_DIR/Contents/Info.plist"
if [ -f "$ICON_PATH" ]; then
    cp "$ICON_PATH" "$BUNDLE_DIR/Contents/Resources/AppIcon.icns"
else
    echo "warning: AppIcon.icns missing at $ICON_PATH"
fi
if [ -f "$MENUBAR_ICON_PATH" ]; then
    cp "$MENUBAR_ICON_PATH" "$BUNDLE_DIR/Contents/Resources/MenuBarIcon.png"
fi
if [ -f "$MENUBAR_ICON_2X_PATH" ]; then
    # Filename contains @2x — copy carefully
    cp "$MENUBAR_ICON_2X_PATH" "$BUNDLE_DIR/Contents/Resources/MenuBarIcon@2x.png"
fi

# Prefer a persistent self-signed identity over ad-hoc so the binary's
# code-signing identity stays stable across builds. That stability lets the
# macOS Keychain ACL recognize the binary across rebuilds, so "Always Allow"
# actually sticks instead of re-prompting on every launch.
#
# To set up the cert: open Keychain Access → menu Certificate Assistant →
# Create a Certificate… → Name "Tally Dev", Identity Type "Self Signed Root",
# Certificate Type "Code Signing". Defaults for everything else.
SIGN_IDENTITY="Tally Dev"
# Try the self-signed cert first; codesign uses it even when find-identity
# filters it out for not being root-trusted. Fall back to ad-hoc if the
# identity isn't present at all.
if codesign --force --deep --sign "$SIGN_IDENTITY" --identifier ai.tally.app "$BUNDLE_DIR" 2>/dev/null; then
    echo "→ signed with '$SIGN_IDENTITY' (stable identity)"
else
    echo "→ ad-hoc signing (no '$SIGN_IDENTITY' cert; keychain ACL won't persist across builds)"
    # Plain ad-hoc signature without hardened runtime. TCC prompts fail more
    # often when '--options runtime' is enabled on ad-hoc signed bundles.
    codesign --force --deep --sign - "$BUNDLE_DIR"
fi

echo "built: $BUNDLE_DIR"
if [ $OPEN_AFTER -eq 1 ]; then
    echo "→ open $BUNDLE_DIR"
    open "$BUNDLE_DIR"
fi
