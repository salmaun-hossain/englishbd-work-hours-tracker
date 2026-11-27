#!/usr/bin/env bash
set -euo pipefail
unset WHT_INTERNAL_TESTING

cd "$(dirname "$0")/.."
required=(
  WHT_ADMOB_APP_ID WHT_HOME_BANNER WHT_HISTORY_BANNER WHT_REWARDED_AD_UNIT
  WHT_REPORT_NATIVE WHT_SESSION_INTERSTITIAL
  WHT_VERIFY_URL WHT_GRANT_PUBLIC_KEY WHT_UPLOAD_KEYSTORE WHT_UPLOAD_KEY_ALIAS
  WHT_UPLOAD_STORE_PASSWORD WHT_UPLOAD_KEY_PASSWORD
)
for name in "${required[@]}"; do
  if [[ -z "${!name:-}" ]]; then
    printf 'Release configuration requires %s.\n' "$name" >&2
    exit 1
  fi
done
ads=("$WHT_HOME_BANNER" "$WHT_HISTORY_BANNER" "$WHT_REWARDED_AD_UNIT" "$WHT_REPORT_NATIVE" "$WHT_SESSION_INTERSTITIAL")
for ad in "${ads[@]}"; do
  if [[ ! "$ad" =~ ^ca-app-pub-[0-9]{16}/[0-9]{10}$ || "$ad" == ca-app-pub-3940256099942544/* ]]; then
    printf 'A verified production ad unit is required for each placement.\n' >&2
    exit 1
  fi
done
if [[ $(printf '%s\n' "${ads[@]}" | sort -u | wc -l | tr -d ' ') != "${#ads[@]}" ]]; then
  printf 'Ad units must be unique to each placement.\n' >&2
  exit 1
fi
if [[ "$WHT_VERIFY_URL" != https://* || ! -f "$WHT_UPLOAD_KEYSTORE" ]]; then
  printf 'Use the HTTPS verifier and a readable upload keystore.\n' >&2
  exit 1
fi

lock=.wht-app002-release-lock
if ! mkdir "$lock"; then
  printf 'An APP-002 release build is already running.\n' >&2
  exit 1
fi
trap 'rmdir "$lock"' EXIT

defines=(
  "--dart-define=WHT_HOME_BANNER=$WHT_HOME_BANNER"
  "--dart-define=WHT_HISTORY_BANNER=$WHT_HISTORY_BANNER"
  "--dart-define=WHT_REWARDED_AD_UNIT=$WHT_REWARDED_AD_UNIT"
  "--dart-define=WHT_REPORT_NATIVE=$WHT_REPORT_NATIVE"
  "--dart-define=WHT_SESSION_INTERSTITIAL=$WHT_SESSION_INTERSTITIAL"
  "--dart-define=WHT_VERIFY_URL=$WHT_VERIFY_URL"
  "--dart-define=WHT_GRANT_PUBLIC_KEY=$WHT_GRANT_PUBLIC_KEY"
)
flutter build appbundle --release "${defines[@]}"
flutter build apk --release "${defines[@]}"
shasum -a 256 build/app/outputs/bundle/release/app-release.aab build/app/outputs/flutter-apk/app-release.apk
