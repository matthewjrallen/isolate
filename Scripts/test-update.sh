#!/bin/bash
set -euo pipefail
umask 077

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)"
bundle="${1:-$root/dist/releases/v$version/Isolate.app}"
old_version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$bundle/Contents/Info.plist")"
old_build="$(/usr/bin/plutil -extract CFBundleVersion raw -o - "$bundle/Contents/Info.plist")"
[[ "$old_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$old_build" =~ ^[1-9][0-9]*$ ]]
new_version="${old_version%.*}.$((10#${old_version##*.} + 1))"
tools="$(./Scripts/sparkle-tools.sh)"
unset SPARKLE_PRIVATE_KEY
export SPARKLE_KEY_ACCOUNT=com.isolate.macos.update-test
key="$("$tools/bin/generate_keys" --account "$SPARKLE_KEY_ACCOUNT" -p)"
stage="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/isolate-update-test.XXXXXXXX")"
identifier="com.isolate.macos.sparkle-test.$$"
server=""
cleanup() {
    if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || true; wait "$server" 2>/dev/null || true; fi
    /usr/bin/defaults delete "$identifier" 2>/dev/null || true
    /bin/rm -rf -- "$stage"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

/bin/mkdir -p "$stage/http" "$stage/Applications" "$stage/new" "$stage/archives"
/usr/bin/python3 - "$stage/http" "$stage/port" >/dev/null 2>&1 <<'PY' &
from functools import partial
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import sys
with ThreadingHTTPServer(("127.0.0.1", 0), partial(SimpleHTTPRequestHandler, directory=sys.argv[1])) as server:
    Path(sys.argv[2]).write_text(str(server.server_port))
    server.serve_forever()
PY
server=$!
for _ in {1..50}; do [[ -s "$stage/port" ]] && break; sleep 0.1; done
base="http://127.0.0.1:$(cat "$stage/port")"

old="$stage/Applications/Isolate.app"
new="$stage/new/Isolate.app"
for test_app in "$old" "$new"; do
    /usr/bin/ditto "$bundle" "$test_app"
    plist="$test_app/Contents/Info.plist"
    /usr/bin/plutil -replace CFBundleIdentifier -string "$identifier" "$plist"
    /usr/bin/plutil -replace SUFeedURL -string "$base/appcast.xml" "$plist"
    /usr/bin/plutil -replace SUPublicEDKey -string "$key" "$plist"
    /usr/bin/plutil -replace IsolateLoopbackUpdateTest -bool YES "$plist"
    /usr/bin/plutil -replace SUEnableAutomaticChecks -bool NO "$plist"
    /usr/bin/plutil -replace NSAppTransportSecurity -json '{"NSAllowsLocalNetworking":true}' "$plist"
done
/usr/bin/plutil -replace CFBundleVersion -string "$((old_build + 1))" "$new/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleShortVersionString -string "$new_version" "$new/Contents/Info.plist"
/usr/bin/codesign --force --sign - --timestamp=none "$old"
/usr/bin/codesign --force --sign - --timestamp=none "$new"

name="Isolate-v$new_version-universal.zip"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$new" "$stage/archives/$name"
printf 'Isolated update fixture.\n' > "$stage/notes.md"
./Scripts/make-appcast.sh "$stage/archives/$name" "$stage/notes.md" "$base" "$stage/http/appcast.xml"
./Scripts/make-appcast.sh "$stage/archives/$name" "$stage/notes.md" "$base" "$stage/retry.xml" "$stage/http/appcast.xml"
/usr/bin/cmp "$stage/http/appcast.xml" "$stage/retry.xml"
/bin/cp "$stage/archives/$name" "$stage/http/$name"

frameworks="$old/Contents/Frameworks"
swiftc -parse-as-library -module-cache-path "$root/.build/update-smoke-modules" -F "$frameworks" -framework Sparkle \
    -Xlinker -rpath -Xlinker "$frameworks" Scripts/UpdateSmoke.swift -o "$stage/driver"

"$stage/driver" "$old" probe
/usr/bin/python3 - "$stage/http/$name" <<'PY'
import sys
with open(sys.argv[1], 'r+b') as archive:
    archive.seek(256)
    old = archive.read(1)
    archive.seek(256)
    archive.write(bytes([old[0] ^ 1]))
PY
"$stage/driver" "$old" invalid-archive
/bin/cp "$stage/archives/$name" "$stage/http/$name"
"$stage/driver" "$old" install
"$stage/driver" "$old" current
kill "$server"
wait "$server" 2>/dev/null || true
server=""
"$stage/driver" "$old" network
