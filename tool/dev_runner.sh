#!/usr/bin/env bash
# Dev runner for yandex_id_login.
#
# Runs on the developer's Mac and executes ONLY the project scripts listed
# below when a request file appears in .dev_runner/. It lets an assistant that
# has no Flutter/Xcode toolchain trigger the local checks.
#
#   check dart|android|ios|publish|all  -> tool/check.sh <scope>
#   app test|android|ios|all            -> tool/check_app.sh <scope>
#                                          (an app that uses the package)
#   scaffold                            -> tool/scaffold.sh (one-time flutter create)
#   doctor                              -> tool/doctor.sh   (toolchain versions)
#
# Request format (.dev_runner/request, one line):  <id> <command> [scope]
# Result:  .dev_runner/status  ->  "<id> running" | "<id> done <exit> <seconds>"
#          .dev_runner/log/<id>.log  (full output)
#
# Start:  bash tool/dev_runner.sh        Stop:  Ctrl+C
set -u
cd "$(dirname "$0")/.."

DIR=".dev_runner"
mkdir -p "$DIR/log"
current=""

cleanup() {
  if [ -n "$current" ]; then echo "$current aborted" > "$DIR/status"; fi
  rm -f "$DIR/heartbeat"
  echo
  echo "dev_runner stopped."
  exit 0
}
trap cleanup INT TERM

echo "dev_runner started in $(pwd)"
echo "Waiting for requests. Press Ctrl+C to stop."

while true; do
  date +%s > "$DIR/heartbeat"
  if [ -f "$DIR/request" ]; then
    req="$(head -n 1 "$DIR/request" | tr -d '\r')"
    rm -f "$DIR/request"
    id="$(printf '%s\n' "$req" | awk '{print $1}')"
    cmd="$(printf '%s\n' "$req" | awk '{print $2}')"
    arg="$(printf '%s\n' "$req" | awk '{print $3}')"

    case "$id" in
      '' | *[!A-Za-z0-9_-]*)
        echo "[$(date +%H:%M:%S)] ignored malformed request"
        sleep 1
        continue
        ;;
    esac

    script=""
    scope=""
    case "$cmd" in
      check)
        case "$arg" in
          dart | android | ios | publish | all)
            script="tool/check.sh"
            scope="$arg"
            ;;
        esac
        ;;
      app)
        case "$arg" in
          test | android | ios | all)
            script="tool/check_app.sh"
            scope="$arg"
            ;;
        esac
        ;;
      scaffold) script="tool/scaffold.sh" ;;
      doctor) script="tool/doctor.sh" ;;
    esac

    if [ -z "$script" ] || [ ! -f "$script" ]; then
      echo "$id rejected" > "$DIR/status"
      echo "[$(date +%H:%M:%S)] #$id rejected: $cmd $arg"
      sleep 1
      continue
    fi

    current="$id"
    echo "$id running" > "$DIR/status"
    echo
    echo "[$(date +%H:%M:%S)] #$id: $script $scope"
    started="$(date +%s)"
    if [ -n "$scope" ]; then
      bash "$script" "$scope" 2>&1 | tee "$DIR/log/$id.log"
    else
      bash "$script" 2>&1 | tee "$DIR/log/$id.log"
    fi
    code="${PIPESTATUS[0]}"
    elapsed="$(($(date +%s) - started))"
    echo "$id done $code $elapsed" > "$DIR/status"
    current=""
    echo "[$(date +%H:%M:%S)] #$id finished: exit $code, ${elapsed}s"
  fi
  sleep 1
done
