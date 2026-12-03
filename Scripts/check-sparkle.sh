#!/bin/bash
set -euo pipefail

app="$1"
executable="$app/Contents/MacOS/Isolate"
framework="$app/Contents/Frameworks/Sparkle.framework"
version="$framework/Versions/Current"

[[ -L "$version" && -L "$framework/Sparkle" ]] || { printf 'Sparkle framework symlinks are missing.\n' >&2; exit 1; }
[[ -s "$app/Contents/Resources/Sparkle-LICENSE.txt" ]] || { printf 'Sparkle license notices are missing.\n' >&2; exit 1; }
/usr/bin/otool -L "$executable" | /usr/bin/awk '/@rpath\/Sparkle\.framework\/Versions\// { found = 1 } END { exit !found }'
/usr/bin/otool -l "$executable" | /usr/bin/awk '/path @executable_path\/\.\.\/Frameworks / { found = 1 } END { exit !found }'
for binary in "$version/Sparkle" "$version/Autoupdate" "$version/Updater.app/Contents/MacOS/Updater" \
    "$version/XPCServices/Installer.xpc/Contents/MacOS/Installer" "$version/XPCServices/Downloader.xpc/Contents/MacOS/Downloader"; do
    [[ -x "$binary" ]] || { printf 'Missing Sparkle executable: %s\n' "$binary" >&2; exit 1; }
    case "$(/usr/bin/lipo -archs "$binary")" in
        'arm64 x86_64'|'x86_64 arm64') ;;
        *) printf 'Sparkle executable is missing a Mac architecture: %s\n' "$binary" >&2; exit 1 ;;
    esac
done
/usr/bin/codesign --verify --deep --strict --all-architectures --test-requirement '= identifier "com.isolate.macos"' "$app"
