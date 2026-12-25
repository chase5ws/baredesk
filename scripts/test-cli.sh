#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source scripts/env.sh
swift build >/dev/null
BIN="$(swift build --show-bin-path)/stilldesk"

RUN_ID="$$.$RANDOM"
export STILLDESK_WM_DOMAIN="io.github.chase5ws.baredesk.clitest.wm.${RUN_ID}"
export STILLDESK_DOCK_DOMAIN="io.github.chase5ws.baredesk.clitest.dock.${RUN_ID}"
export STILLDESK_STATE_SUITE="io.github.chase5ws.baredesk.clitest.state.${RUN_ID}"

TMP_DIR="$(mktemp -d)"

cleanup() {
    defaults delete "$STILLDESK_WM_DOMAIN" >/dev/null 2>&1 || true
    defaults delete "$STILLDESK_DOCK_DOMAIN" >/dev/null 2>&1 || true
    defaults delete "$STILLDESK_STATE_SUITE" >/dev/null 2>&1 || true
    rm -f "$HOME/Library/Preferences/${STILLDESK_WM_DOMAIN}.plist" \
          "$HOME/Library/Preferences/${STILLDESK_DOCK_DOMAIN}.plist" \
          "$HOME/Library/Preferences/${STILLDESK_STATE_SUITE}.plist"
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

assert_json() {
    local json="$1"
    local expected_clean="$2"
    local expected_dock="$3"
    local expected_version="$4"
    python3 - "$json" "$expected_clean" "$expected_dock" "$expected_version" <<'PY'
import json, sys
data = json.loads(sys.argv[1])
assert set(data.keys()) == {"clean", "dockHidden", "wallpapers", "version"}, f"Unexpected keys: {data.keys()}"
assert data["clean"] is (sys.argv[2] == "true"), f"clean mismatch: {data}"
assert data["dockHidden"] is (sys.argv[3] == "true"), f"dockHidden mismatch: {data}"
assert isinstance(data["wallpapers"], int) and not isinstance(data["wallpapers"], bool), f"wallpapers not int: {data}"
assert data["version"] == sys.argv[4], f"version mismatch: {data}"
PY
}

assert_exit() {
    local expected_code="$1"
    shift
    local err_file="$TMP_DIR/stderr.txt"
    set +e
    "$BIN" "$@" >/dev/null 2>"$err_file"
    local actual_code=$?
    set -e
    if [[ "$actual_code" -ne "$expected_code" ]]; then
        echo "FAIL: expected exit $expected_code for '$*', got $actual_code" >&2
        cat "$err_file" >&2
        exit 1
    fi
    if [[ "$expected_code" -ne 0 && ! -s "$err_file" ]]; then
        echo "FAIL: expected stderr output for '$*'" >&2
        exit 1
    fi
}

VERSION_OUT="$("$BIN" --version)"
[[ "$VERSION_OUT" == "0.2.0" ]] || { echo "FAIL: unexpected version '$VERSION_OUT'" >&2; exit 1; }

HELP_OUT="$("$BIN" --help)"
[[ "$HELP_OUT" == *"Usage: stilldesk"* ]] || { echo "FAIL: unexpected help output" >&2; exit 1; }

STATUS_OUT="$("$BIN" status)"
[[ "$STATUS_OUT" == *"Clean Desktop: off"* ]] || { echo "FAIL: unexpected status output" >&2; exit 1; }

JSON_INITIAL="$("$BIN" status --json)"
assert_json "$JSON_INITIAL" "false" "false" "0.2.0"

"$BIN" clean on
assert_json "$("$BIN" status --json)" "true" "false" "0.2.0"

"$BIN" clean on
assert_json "$("$BIN" status --json)" "true" "false" "0.2.0"

"$BIN" clean off
assert_json "$("$BIN" status --json)" "false" "false" "0.2.0"

"$BIN" dock hide
assert_json "$("$BIN" status --json)" "false" "true" "0.2.0"

"$BIN" dock show
assert_json "$("$BIN" status --json)" "false" "false" "0.2.0"

assert_exit 1 wallpaper set "/nonexistent/stilldesk-missing-${RUN_ID}.png"

set +e
REMEMBER_OUT="$("$BIN" wallpaper remember 2>&1)"
REMEMBER_CODE=$?
set -e
if [[ "$REMEMBER_CODE" -eq 0 ]]; then
    python3 - "$("$BIN" status --json)" <<'PY'
import json, sys
data = json.loads(sys.argv[1])
assert data["wallpapers"] >= 1, f"Expected >= 1 remembered wallpaper: {data}"
PY
elif [[ "$REMEMBER_CODE" -eq 1 && "$REMEMBER_OUT" == *"Could not read current wallpapers"* ]]; then
    :
else
    echo "FAIL: unexpected wallpaper remember result ($REMEMBER_CODE): $REMEMBER_OUT" >&2
    exit 1
fi

assert_exit 2 unknown-command
assert_exit 2 status --unknown
assert_exit 2 clean
assert_exit 2 clean maybe
assert_exit 2 dock
assert_exit 2 dock toggle
assert_exit 2 wallpaper
assert_exit 2 wallpaper set
assert_exit 2 wallpaper invalid

echo "CLI tests passed."
