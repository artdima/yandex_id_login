#!/usr/bin/env bash
# Prints the toolchain versions used for local checks.
set -u
cd "$(dirname "$0")/.."

section() { echo; echo "=== $*"; }

section "macOS"; sw_vers 2>&1
section "flutter"; flutter --version 2>&1
section "flutter config"; flutter config --list 2>&1 | grep -i -E "swift|cocoapods" || echo "(no swift/cocoapods settings listed)"
section "xcode"; xcodebuild -version 2>&1
section "java"; java -version 2>&1
section "iPhone simulators"; xcrun simctl list devices available 2>&1 | grep -E "^ +iPhone" | head -n 5
section "git"; git --version; git config user.name; git config user.email
