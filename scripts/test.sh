#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh

# cfprefsd can write a test domain back up to 10 seconds after the test removed it, so sweep again in the background.
sweep() { rm -f "$HOME"/Library/Preferences/io.github.chase5ws.baredesk.{test,tests}.*.plist; }
trap 'sweep; (sleep 15; sweep) >/dev/null 2>&1 &' EXIT

# swift-testing's macro plugin lives outside the default search path under the Command Line Tools.
if [ "$USING_CLT" = 1 ]; then
    swift test -Xswiftc -plugin-path -Xswiftc "$CLT/usr/lib/swift/host/plugins/testing" "$@"
else
    swift test "$@"
fi
