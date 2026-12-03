#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

swift_path="$(/usr/bin/xcrun --find swift)"
testing_plugins="$(dirname "$swift_path")/../lib/swift/host/plugins/testing"
flags=(--disable-xctest)
if [[ -f "$testing_plugins/libTestingMacros.dylib" ]]; then
    # Swift Build may omit this directory with standalone Command Line Tools.
    flags+=(-Xswiftc -plugin-path -Xswiftc "$testing_plugins")
fi
"$swift_path" test "${flags[@]}"
