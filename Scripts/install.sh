#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
source_app="$root/dist/Isolate.app"
applications="$HOME/Applications"
destination="$applications/Isolate.app"

check_running() {
    if /usr/bin/pgrep -u "$UID" -x Isolate >/dev/null; then
        printf 'Isolate is running. Quit it from the menu bar to restore windows before installing.\n' >&2
        exit 1
    elif [[ $? -ne 1 ]]; then
        printf 'Could not verify whether Isolate is running.\n' >&2
        exit 1
    fi
}

if [[ ! -d "$source_app" ]]; then
    printf 'Isolate.app is missing. Run ./Scripts/build.sh first.\n' >&2
    exit 1
fi
if ! /usr/bin/xcrun --find swift >/dev/null 2>&1; then
    printf 'Swift is required for this script. You can also drag Isolate.app into your Applications folder.\n' >&2
    exit 1
fi

check_running
/bin/mkdir -p "$applications"
stage="$(/usr/bin/mktemp -d "$applications/.isolate-install.XXXXXXXX")"
trap '/bin/rm -rf -- "$stage"' EXIT
trap 'exit 1' HUP INT TERM

app="$stage/Isolate.app"
/usr/bin/ditto "$source_app" "$app"
/usr/bin/codesign --verify --strict --test-requirement '= identifier "com.isolate.macos"' "$app"
check_running
/usr/bin/swift "$root/Scripts/PublishBundle.swift" "$app" "$destination"
printf 'Installed %s\n' "$destination"
