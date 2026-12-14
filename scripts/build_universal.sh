#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_NAME="FocusDial"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
ZIP_PATH="$DIST_DIR/$APP_NAME-Universal.zip"
DMG_PATH="$DIST_DIR/$APP_NAME-Universal.dmg"
DMG_STAGE="$DIST_DIR/dmg-staging"

echo "==> Building Universal Binary (arm64 + x86_64)..."
cd "$ROOT_DIR"

UNIVERSAL_BIN=""
if swift build -c release --arch arm64 --arch x86_64; then
    CANDIDATE="$ROOT_DIR/.build/apple/Products/Release/$APP_NAME"
    if [[ -f "$CANDIDATE" ]]; then
        UNIVERSAL_BIN="$CANDIDATE"
    fi
fi

if [[ -z "$UNIVERSAL_BIN" ]]; then
    echo "==> Building arm64 and x86_64 slices separately and combining with lipo..."
    swift build -c release --arch arm64
    ARM_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
    swift build -c release --arch x86_64
    X86_DIR="$(swift build -c release --arch x86_64 --show-bin-path)"

    mkdir -p "$DIST_DIR"
    UNIVERSAL_BIN="$DIST_DIR/${APP_NAME}-universal"
    lipo -create "$ARM_DIR/$APP_NAME" "$X86_DIR/$APP_NAME" -output "$UNIVERSAL_BIN"
fi

echo "==> Verifying architectures with lipo..."
LIPO_OUT="$(lipo -info "$UNIVERSAL_BIN")"
echo "$LIPO_OUT"
if [[ "$LIPO_OUT" != *"arm64"* ]] || [[ "$LIPO_OUT" != *"x86_64"* ]]; then
    echo "ERROR: Binary is not Universal (missing arm64 or x86_64): $LIPO_OUT" >&2
    exit 1
fi

echo "==> Assembling $APP_NAME.app bundle..."
rm -rf "$APP_BUNDLE" "$DMG_STAGE" "$ZIP_PATH" "$DMG_PATH"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$UNIVERSAL_BIN" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

echo "==> Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate_icon.swift" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

echo "==> Ad-hoc signing app bundle..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> Creating Universal ZIP archive..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "==> Creating Universal DMG installer..."
mkdir -p "$DMG_STAGE"
cp -R "$APP_BUNDLE" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH"
rm -rf "$DMG_STAGE"

echo "==> Final artifact summary:"
ls -lh "$ZIP_PATH" "$DMG_PATH"
lipo -info "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
