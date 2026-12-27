#!/usr/bin/env bash
# Local quality gate for yandex_id_login.
#
# Usage: tool/check.sh [dart|android|ios|integration|publish|pana|all]
#
#   dart     format, analyze, unit tests with coverage threshold, example tests
#            (if .dev_runner/apply_format exists, formatting is applied first)
#   android  example debug APK + plugin JVM unit tests
#   ios      example device build (no codesign) + plugin XCTest on a simulator
#            (if .dev_runner/run_integration exists, "integration" runs too)
#   integration  example integration_test on an iPhone simulator: proves the
#            native plugin is registered and answers on the channel
#   publish  flutter pub publish --dry-run
#            (if .dev_runner/run_pana exists, "pana" runs too)
#   pana     scores the package the way pub.dev does; fails when more than
#            PANA_MAX_MISSING points (default 10) of the maximum are lost
#   all      dart + android + ios
#
# Exit code is 0 only when every requested section passed.
set -u
cd "$(dirname "$0")/.."

# A dev runner forwards only the commands it knew when it was started. A
# one-shot .dev_runner/run_app file, holding a tool/check_app.sh scope, lets
# an already running runner check the consumer app instead.
if [ -f .dev_runner/run_app ]; then
  app_scope="$(head -n 1 .dev_runner/run_app | tr -d '\r')"
  rm -f .dev_runner/run_app
  exec bash tool/check_app.sh "$app_scope"
fi

SCOPE="${1:-all}"
COVERAGE_MIN="${COVERAGE_MIN:-90}"
PANA_MAX_MISSING="${PANA_MAX_MISSING:-10}"

step() {
  echo
  echo "--- $*"
  "$@"
}

dart_dirs() {
  for d in lib test example/lib example/test example/integration_test; do
    if [ -d "$d" ]; then printf '%s ' "$d"; fi
  done
}

check_coverage() {
  if [ ! -f coverage/lcov.info ]; then
    echo "coverage/lcov.info not found"
    return 1
  fi
  awk -F: -v min="$COVERAGE_MIN" '
    /^SF:/ { track = ($2 ~ /^lib\//) }
    track && /^LF:/ { lf += $2 }
    track && /^LH:/ { lh += $2 }
    END {
      if (lf == 0) { print "coverage: no executable lines in lib/ - skipped"; exit 0 }
      pct = lh * 100 / lf
      printf "coverage: %.1f%% of lib/ (%d/%d lines), required %d%%\n", pct, lh, lf, min
      exit (pct + 0.0001 < min) ? 1 : 0
    }' coverage/lcov.info
}

check_dart() {
  # Every step runs even if an earlier one failed, so one run reports all problems.
  local failed=0
  step flutter pub get || return 1
  if [ -f .dev_runner/apply_format ]; then
    # One-shot request to apply formatting instead of only checking it.
    rm -f .dev_runner/apply_format
    # shellcheck disable=SC2046
    step dart format $(dart_dirs) || failed=1
  fi
  # shellcheck disable=SC2046
  step dart format --output=none --set-exit-if-changed $(dart_dirs) || failed=1
  step flutter analyze || failed=1
  step flutter test --coverage || failed=1
  step check_coverage || failed=1
  if [ -d example/test ]; then
    (cd example && step flutter test) || failed=1
  fi
  return "$failed"
}

check_android() {
  (cd example && step flutter build apk --debug) || return 1
  (cd example/android && step ./gradlew :yandex_id_login:testDebugUnitTest) || return 1
}

first_iphone_simulator() {
  xcrun simctl list devices available |
    grep -E '^ +iPhone' |
    grep -Eo '[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}' |
    head -n 1
}

check_integration() {
  local device
  device="$(first_iphone_simulator)"
  if [ -z "$device" ]; then
    echo "No available iPhone simulator found"
    return 1
  fi
  echo "Simulator: $device"
  # Booting an already booted simulator fails; that is fine.
  xcrun simctl boot "$device" 2>/dev/null || true
  (cd example && step flutter test integration_test -d "$device") || return 1
}

check_ios() {
  (cd example && step flutter build ios --debug --no-codesign) || return 1
  local device
  device="$(first_iphone_simulator)"
  if [ -z "$device" ]; then
    echo "No available iPhone simulator found"
    return 1
  fi
  echo "Simulator: $device"
  (cd example/ios && step xcodebuild test \
    -workspace Runner.xcworkspace \
    -scheme Runner \
    -destination "platform=iOS Simulator,id=$device" \
    -parallel-testing-enabled NO \
    -only-testing:RunnerTests) || return 1
  if [ -f .dev_runner/run_integration ]; then
    # One-shot request to run the integration smoke test as well.
    rm -f .dev_runner/run_integration
    check_integration || return 1
  fi
}

check_pana() {
  step flutter pub global activate pana || return 1
  step flutter pub global run pana --no-warning \
    --exit-code-threshold "$PANA_MAX_MISSING" . || return 1
}

check_publish() {
  step flutter pub publish --dry-run || return 1
  if [ -f .dev_runner/run_pana ]; then
    # One-shot request to score the package as well.
    rm -f .dev_runner/run_pana
    check_pana || return 1
  fi
}

case "$SCOPE" in
  dart) SECTIONS="dart" ;;
  android) SECTIONS="android" ;;
  ios) SECTIONS="ios" ;;
  integration) SECTIONS="integration" ;;
  publish) SECTIONS="publish" ;;
  pana) SECTIONS="pana" ;;
  all) SECTIONS="dart android ios" ;;
  *)
    echo "Unknown scope: $SCOPE"
    echo "Usage: tool/check.sh [dart|android|ios|integration|publish|pana|all]"
    exit 64
    ;;
esac

SUMMARY=""
FAILED=0
for section in $SECTIONS; do
  echo
  echo "=================== $section"
  "check_$section"
  code=$?
  SUMMARY="$SUMMARY $section=$code"
  if [ "$code" -ne 0 ]; then FAILED=1; fi
done

echo
echo "RESULT$SUMMARY"
exit "$FAILED"
