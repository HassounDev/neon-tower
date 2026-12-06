#!/bin/sh
# Xcode build phase "Firebase config" (docs/FIREBASE_ARCHITECTURE.md §1),
# same approach as Muslim Prayer.
#
# Copies the per-environment Firebase client config into the app:
#   ios/Firebase/dev/GoogleService-Info.plist   (Debug and Profile builds)
#   ios/Firebase/prod/GoogleService-Info.plist  (Release builds)
# FIREBASE_ENV=dev|prod overrides the choice (Codemagic sets it per
# workflow). The files are git-ignored and injected by CI. Without a file the
# app is built without Firebase: it starts normally, Firebase stays
# unavailable and nothing can be purchased.
set -e

case "${CONFIGURATION}" in
  Debug* | Profile*) ENV=dev ;;
  *) ENV=prod ;;
esac
if [ -n "${FIREBASE_ENV}" ]; then ENV="${FIREBASE_ENV}"; fi

SRC="${PROJECT_DIR}/Firebase/${ENV}/GoogleService-Info.plist"
DEST="${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/GoogleService-Info.plist"

if [ ! -f "${SRC}" ]; then
  echo "note: Firebase not configured for '${ENV}' (${SRC} missing); building without Firebase."
  rm -f "${DEST}"
  exit 0
fi
cp "${SRC}" "${DEST}"
echo "note: Firebase config '${ENV}' copied into the app."
