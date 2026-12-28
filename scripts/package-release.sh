#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

RAW_VERSION="${1:-${CHRONO_VERSION:-1.0.0}}"
VERSION="${RAW_VERSION#v}"
BUILD_NUMBER="${CHRONO_BUILD_NUMBER:-1}"

APP_NAME="Chrono"
APP_BUNDLE="${ROOT_DIR}/dist/${APP_NAME}.app"
RELEASE_DIR="${ROOT_DIR}/dist/release"
ZIP_NAME="${APP_NAME}-${VERSION}-macOS-universal.zip"
DMG_NAME="${APP_NAME}-${VERSION}-macOS-universal.dmg"

CHRONO_VERSION="${VERSION}" CHRONO_BUILD_NUMBER="${BUILD_NUMBER}" bash "${ROOT_DIR}/scripts/build-app.sh"

echo "Preparing release directory at ${RELEASE_DIR}..."
rm -rf "${RELEASE_DIR}"
mkdir -p "${RELEASE_DIR}"

echo "Creating ${ZIP_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${RELEASE_DIR}/${ZIP_NAME}"

STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/chrono-dmg.XXXXXX")"
trap 'rm -rf "${STAGING_DIR}"' EXIT

echo "Staging DMG contents..."
ditto "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
ln -s /Applications "${STAGING_DIR}/Applications"

echo "Creating ${DMG_NAME}..."
hdiutil create \
  -volname "${APP_NAME} ${VERSION}" \
  -srcfolder "${STAGING_DIR}" \
  -ov \
  -format UDZO \
  "${RELEASE_DIR}/${DMG_NAME}"

echo "Generating SHA256SUMS.txt..."
(
  cd "${RELEASE_DIR}"
  shasum -a 256 "${DMG_NAME}" "${ZIP_NAME}" > SHA256SUMS.txt
)

echo "Release packages ready in ${RELEASE_DIR}:"
ls -lh "${RELEASE_DIR}"
