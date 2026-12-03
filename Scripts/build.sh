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
    printf 'Apple Command Line Tools with Swift 6.2 or newer are required. See README.md.\n' >&2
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
framework="$app/Contents/Frameworks/Sparkle.framework"
sparkle_package="$root/.build/artifacts/sparkle/Sparkle"
sparkle_source="$sparkle_package/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
if [[ ! -d "$sparkle_source" ]]; then
    printf 'The pinned Sparkle framework is missing. Run swift package resolve and retry.\n' >&2
    exit 1
fi
/bin/mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks" "$stage/Isolate.iconset"
/usr/bin/install -m 755 "$binary_dir/Isolate" "$app/Contents/MacOS/Isolate"
/usr/bin/install -m 644 Resources/Info.plist "$app/Contents/Info.plist"
/usr/bin/ditto "$sparkle_source" "$framework"
/usr/bin/install -m 644 "$sparkle_package/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
shortcut_bundle=KeyboardShortcuts_KeyboardShortcuts.bundle
/usr/bin/ditto "$binary_dir/$shortcut_bundle" "$app/Contents/Resources/$shortcut_bundle"
/usr/bin/install -m 644 Vendor/KeyboardShortcuts/license "$app/Contents/Resources/KeyboardShortcuts-LICENSE.txt"
/usr/bin/swift Scripts/GenerateIcon.swift "$stage/Isolate.iconset"
/usr/bin/iconutil --convert icns --output "$app/Contents/Resources/Isolate.icns" "$stage/Isolate.iconset"

plist="$app/Contents/Info.plist"
if [[ -n ${ISOLATE_UPDATE_FEED_URL:-} ]]; then
    /usr/bin/plutil -replace SUFeedURL -string "$ISOLATE_UPDATE_FEED_URL" "$plist"
fi
if [[ -n ${ISOLATE_SPARKLE_PUBLIC_KEY:-} ]]; then
    /usr/bin/plutil -replace SUPublicEDKey -string "$ISOLATE_SPARKLE_PUBLIC_KEY" "$plist"
fi
if [[ ${ISOLATE_REQUIRE_UPDATES:-0} == 1 ]]; then
    public_key="$(/usr/bin/plutil -extract SUPublicEDKey raw -o - "$plist")"
    feed_url="$(/usr/bin/plutil -extract SUFeedURL raw -o - "$plist")"
    if [[ ! "$public_key" =~ ^[A-Za-z0-9+/]{43}=$ || "$feed_url" != https://* ]]; then
        printf 'Release builds require a Sparkle public key and HTTPS feed URL.\n' >&2
        exit 1
    fi
fi

# A Developer ID release would use hardened runtime and timestamped signing here.
sign=(/usr/bin/codesign --force --sign - --timestamp=none)
version="$framework/Versions/Current"
for nested in "$version/Autoupdate" "$version/Updater.app" "$version/XPCServices/Installer.xpc" "$version/XPCServices/Downloader.xpc"; do
    "${sign[@]}" "$nested"
done
"${sign[@]}" "$version"
"${sign[@]}" "$app"
./Scripts/check-sparkle.sh "$app"
/usr/bin/swift Scripts/PublishBundle.swift "$app" "$destination"
printf 'Built %s\n' "$destination"
