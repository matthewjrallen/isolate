#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

if [[ "$(uname -s)" != Darwin ]]; then
    printf 'Building Isolate requires macOS.\n' >&2
    exit 1
fi

if ! /usr/bin/xcrun --find swift >/dev/null 2>&1 ||
   ! /usr/bin/xcrun --sdk macosx --show-sdk-path >/dev/null 2>&1; then
    printf 'Apple Command Line Tools with Swift 6 and the macOS 15 SDK or newer are required. See README.md.\n' >&2
    exit 1
fi

for tool in /usr/bin/{codesign,iconutil,plutil,swift}; do
    if [[ ! -x "$tool" ]]; then
        printf 'Missing build tool: %s\n' "$tool" >&2
        exit 1
    fi
done

/usr/bin/plutil -lint Resources/Info.plist
swift_flags=(--configuration release --product Isolate)
if [[ ${1:-} == --universal ]]; then
    swift_flags+=(--arch arm64 --arch x86_64)
    shift
fi
if [[ $# -gt 1 || ${1:-} == -* ]]; then
    printf 'Usage: %s [--universal] [path/to/Isolate.app]\n' "$0" >&2
    exit 1
fi

destination="${1:-$root/dist/Isolate.app}"
/usr/bin/swift build "${swift_flags[@]}"
binary_dir="$(/usr/bin/swift build "${swift_flags[@]}" --show-bin-path)"

output_dir="$(dirname "$destination")"
/bin/mkdir -p "$output_dir"
stage="$(/usr/bin/mktemp -d "$output_dir/.build.XXXXXXXX")"
trap '/bin/rm -rf -- "$stage"' EXIT
trap 'exit 1' HUP INT TERM

app="$stage/Isolate.app"
/bin/mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$stage/Isolate.iconset"
/usr/bin/install -m 755 "$binary_dir/Isolate" "$app/Contents/MacOS/Isolate"
/usr/bin/install -m 644 Resources/Info.plist "$app/Contents/Info.plist"
/usr/bin/swift Scripts/GenerateIcon.swift "$stage/Isolate.iconset"
/usr/bin/iconutil --convert icns --output "$app/Contents/Resources/Isolate.icns" "$stage/Isolate.iconset"

# A Developer ID release would use hardened runtime and timestamped signing here.
/usr/bin/codesign --force --sign - --timestamp=none "$app"
/usr/bin/codesign --verify --strict --all-architectures "$app"
/usr/bin/swift Scripts/PublishBundle.swift "$app" "$destination"
printf 'Built %s\n' "$destination"
