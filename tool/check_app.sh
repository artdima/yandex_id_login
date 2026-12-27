#!/usr/bin/env bash
# Checks an app that uses yandex_id_login through a path dependency. Verifies
# the package inside a real project before a release.
#
# Usage: tool/check_app.sh [test|android|ios|all]
#
#   test     flutter pub get, analyze (errors only), flutter test
#   android  flutter build apk --debug
#   ios      flutter build ios --debug --no-codesign
#   all      test + android + ios
#
# The app directory comes from APP_DIR or the first line of
# .dev_runner/app_dir. Extra arguments for both builds (a flavor, dart
# defines) come from APP_BUILD_ARGS or the first line of
# .dev_runner/app_build_args.
#
# Exit code is 0 only when every requested section passed.
set -u
cd "$(dirname "$0")/.."

SCOPE="${1:-all}"

first_line() {
  if [ -f "$1" ]; then head -n 1 "$1" | tr -d '\r'; fi
}

APP_DIR="${APP_DIR:-$(first_line .dev_runner/app_dir)}"
if [ -z "$APP_DIR" ] || [ ! -f "$APP_DIR/pubspec.yaml" ]; then
  echo "No app to check: '$APP_DIR' has no pubspec.yaml."
  echo "Set APP_DIR or put the app path into .dev_runner/app_dir."
  exit 2
fi

read -r -a BUILD_ARGS <<< "${APP_BUILD_ARGS:-$(first_line .dev_runner/app_build_args)}"

step() {
  echo
  echo "--- $*"
  "$@"
}

app_test() {
  step flutter pub get || return 1
  # The app's own infos and warnings are not this package's business; an
  # error would mean the package broke the app.
  step flutter analyze --no-fatal-infos --no-fatal-warnings || return 1
  step flutter test || return 1
}

app_android() {
  step flutter build apk --debug ${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"} || return 1
}

app_ios() {
  step flutter build ios --debug --no-codesign \
    ${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"} || return 1
}

case "$SCOPE" in
  test) SECTIONS="test" ;;
  android) SECTIONS="android" ;;
  ios) SECTIONS="ios" ;;
  all) SECTIONS="test android ios" ;;
  *)
    echo "Usage: tool/check_app.sh [test|android|ios|all]"
    exit 2
    ;;
esac

cd "$APP_DIR" || exit 2
echo "App: $(pwd)"
if ! grep -q "yandex_id_login" pubspec.yaml; then
  echo "Note: this app does not depend on yandex_id_login (baseline run)."
fi

SUMMARY=""
FAILED=0
for section in $SECTIONS; do
  echo
  echo "=================== app $section"
  "app_$section"
  code=$?
  SUMMARY="$SUMMARY app-$section=$code"
  if [ "$code" -ne 0 ]; then FAILED=1; fi
done

echo
echo "RESULT$SUMMARY"
exit "$FAILED"
