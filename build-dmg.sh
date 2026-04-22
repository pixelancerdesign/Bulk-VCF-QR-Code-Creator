#!/bin/zsh
set -e

PROJ="$(cd "$(dirname "$0")" && pwd)"
ICONS_SRC="$PROJ/Sources/VCFQRGenerator/Assets.xcassets/AppIcon.appiconset"
ENTITLEMENTS="$PROJ/app.entitlements"
DIST="$PROJ/dist"
APP="$DIST/VCF QR Generator.app"

# ── 1. Build both architectures ──────────────────────────────────────────────
echo "▶ Building arm64…"
swift build -c release --arch arm64 --package-path "$PROJ"

echo "▶ Building x86_64…"
swift build -c release --arch x86_64 --package-path "$PROJ"

echo "▶ Creating universal binary…"
lipo -create \
  "$PROJ/.build/arm64-apple-macosx/release/VCFQRGenerator" \
  "$PROJ/.build/x86_64-apple-macosx/release/VCFQRGenerator" \
  -output "$PROJ/.build/VCFQRGenerator-universal"

# ── 2. Assemble .app bundle ───────────────────────────────────────────────────
echo "▶ Assembling .app bundle…"
rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$PROJ/.build/VCFQRGenerator-universal" "$APP/Contents/MacOS/VCFQRGenerator"
chmod +x "$APP/Contents/MacOS/VCFQRGenerator"

cp "$PROJ/Sources/VCFQRGenerator/Info.plist" "$APP/Contents/Info.plist"

# ── 3. App icon (.icns) ───────────────────────────────────────────────────────
echo "▶ Building .icns…"
ICONSET_DIR=$(mktemp -d)/AppIcon.iconset
mkdir -p "$ICONSET_DIR"
cp "$ICONS_SRC/icon_16.png"   "$ICONSET_DIR/icon_16x16.png"
cp "$ICONS_SRC/icon_32.png"   "$ICONSET_DIR/icon_16x16@2x.png"
cp "$ICONS_SRC/icon_32.png"   "$ICONSET_DIR/icon_32x32.png"
cp "$ICONS_SRC/icon_64.png"   "$ICONSET_DIR/icon_32x32@2x.png"
cp "$ICONS_SRC/icon_128.png"  "$ICONSET_DIR/icon_128x128.png"
cp "$ICONS_SRC/icon_256.png"  "$ICONSET_DIR/icon_128x128@2x.png"
cp "$ICONS_SRC/icon_256.png"  "$ICONSET_DIR/icon_256x256.png"
cp "$ICONS_SRC/icon_512.png"  "$ICONSET_DIR/icon_256x256@2x.png"
cp "$ICONS_SRC/icon_512.png"  "$ICONSET_DIR/icon_512x512.png"
cp "$ICONS_SRC/icon_1024.png" "$ICONSET_DIR/icon_512x512@2x.png"
iconutil -c icns "$ICONSET_DIR" -o "$APP/Contents/Resources/AppIcon.icns"

# ── 4. Bundled resources ──────────────────────────────────────────────────────
# Place the resource bundle in Contents/Resources/ — the standard codesign-safe
# location for macOS app bundles. Our code uses Bundle.appResources (not the
# SPM-generated Bundle.module) which correctly looks here first, so the app
# finds its resources on any machine without any hardcoded paths.
cp -R "$PROJ/.build/arm64-apple-macosx/release/VCFQRGenerator_VCFQRGenerator.bundle" \
      "$APP/Contents/Resources/VCFQRGenerator_VCFQRGenerator.bundle"

# ── 5. Code sign ─────────────────────────────────────────────────────────────
#
#  We sign ad-hoc (no Developer ID).  This means macOS Gatekeeper will show a
#  warning on other machines on first launch.  The user must:
#    • Right-click the app → Open   (first time only), OR
#    • System Settings → Privacy & Security → Open Anyway
#
#  To distribute without that prompt you need an Apple Developer ID ($99/year)
#  and to run `xcrun notarytool` after signing.
#
echo "▶ Code signing (ad-hoc)…"
# Note: --options runtime (Hardened Runtime) is intentionally omitted here.
# Hardened Runtime is designed for Developer ID–signed builds; combining it
# with ad-hoc signing causes unpredictable behaviour on other machines.
# Re-enable it (and add notarization) once you have an Apple Developer ID.
codesign --force --deep \
  --sign - \
  "$APP"

# Strip quarantine so the app opens without prompts when distributed
# via AirDrop, USB, Slack, email, etc. (browser downloads re-add it).
xattr -cr "$APP"

# ── 6. Verify the bundle ─────────────────────────────────────────────────────
echo "▶ Verifying bundle…"
codesign -dv "$APP" 2>&1 | grep -E "Identifier|Format|Signature|CodeDirectory"
lipo -info "$APP/Contents/MacOS/VCFQRGenerator"

# ── 7. Create DMG ─────────────────────────────────────────────────────────────
echo "▶ Creating DMG…"
DMG_STAGING=$(mktemp -d)
cp -R "$APP" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"

hdiutil create \
  -volname "VCF QR Generator" \
  -srcfolder "$DMG_STAGING" \
  -ov -format UDZO \
  "$DIST/VCF QR Generator.dmg"
rm -rf "$DMG_STAGING"

# Strip quarantine from the DMG itself (helps for non-browser transfer)
xattr -cr "$DIST/VCF QR Generator.dmg"

echo ""
echo "✅  $DIST/VCF QR Generator.dmg"
echo ""
echo "⚠️  First-launch note for other machines:"
echo "   Right-click the app → Open  (Gatekeeper bypass, one-time only)"
echo "   Or: System Settings → Privacy & Security → Open Anyway"
echo ""
open "$DIST"
