#!/usr/bin/env bash
# Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
# Package "MacBasilisk V3X.app" into a drag-to-install DMG for distribution.
#
#   ./Scripts/make-dmg.sh            # builds the app, then writes ./dist/MacBasilisk-V3X.dmg
#                                     # plus a versioned copy, e.g. ./dist/MacBasilisk-V3X-0.1.5.dmg
#
# Both files have identical contents. "MacBasilisk-V3X.dmg" is the canonical name everything downloads
# by: the website and README/CONTRIBUTING through GitHub's /releases/latest/download/<name>
# shortcut, and the in-app updater from /releases/download/v<version>/<name>, the exact release
# it announced. Both only work if the filename is the same on every release, so it must keep
# this exact name. The versioned copy
# is just so the filename is self-describing for anyone browsing the Releases page directly;
# attach both as separate assets on the GitHub release.
#
# The app is unsigned/self-signed (no paid Apple Developer ID), so macOS Gatekeeper will
# warn on first launch. That is expected; see the "Install" section in README.md for the
# installation instructions to put in the release notes.
set -euo pipefail

cd "$(dirname "$0")/.."

APP="MacBasilisk V3X.app"
VOLNAME="MacBasilisk V3X"
OUT_DIR="dist"
OUT_DMG="${OUT_DIR}/MacBasilisk-V3X.dmg"

echo "▸ Building ${APP}…"
./Scripts/build-app.sh

# The app's own version: "0.8.0-dev" for any build but release.sh's (build-app.sh), so a test
# DMG is never named like the release.
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${APP}/Contents/Info.plist")"
if BETA="$(/usr/libexec/PlistBuddy -c 'Print :MacBasiliskPrerelease' "${APP}/Contents/Info.plist" 2>/dev/null)"; then
    VERSION="${VERSION}-${BETA}"
fi
VERSIONED_DMG="${OUT_DIR}/MacBasilisk-V3X-${VERSION}.dmg"

echo "▸ Staging DMG contents…"
STAGE="$(mktemp -d)"
cp -R "${APP}" "${STAGE}/"
ln -s /Applications "${STAGE}/Applications"

mkdir -p "${OUT_DIR}"
rm -f "${OUT_DMG}" "${VERSIONED_DMG}"

echo "▸ Writing ${OUT_DMG}…"
hdiutil create -volname "${VOLNAME}" -srcfolder "${STAGE}" -ov -format UDZO "${OUT_DMG}"
cp "${OUT_DMG}" "${VERSIONED_DMG}"

rm -rf "${STAGE}"

echo "✓ Built ${OUT_DMG} and ${VERSIONED_DMG}"
echo "  This app is unsigned/self-signed — first launch will trigger a Gatekeeper warning."
echo "  Include signing status, SHA-256 and installation instructions with the release."
