#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for name in WHT_UPLOAD_KEYSTORE WHT_UPLOAD_KEY_ALIAS WHT_UPLOAD_STORE_PASSWORD WHT_UPLOAD_KEY_PASSWORD; do
  if [[ -z "${!name:-}" ]]; then
    printf 'Internal signing requires %s.\n' "$name" >&2
    exit 1
  fi
done
lock=.wht-app002-release-lock
mkdir "$lock"
trap 'rmdir "$lock"' EXIT
export WHT_INTERNAL_TESTING=true
unset WHT_ADMOB_APP_ID
flutter build appbundle --release --dart-define=WHT_INTERNAL_TESTING=true
mkdir -p build/play-upload
cp build/app/outputs/bundle/release/app-release.aab build/play-upload/work-hours-tracker-1.0.0-internal.aab
shasum -a 256 build/play-upload/work-hours-tracker-1.0.0-internal.aab
