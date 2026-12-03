#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

fail() {
    printf 'Isolate release: %s\n' "$1" >&2
    exit 1
}

plist_value() {
    /usr/bin/plutil -extract "$1" raw -o - "$2"
}

[[ $(/usr/bin/uname -s) == Darwin ]] || fail 'Packaging requires macOS.'
info_plist=Resources/Info.plist
version="$(plist_value CFBundleShortVersionString "$info_plist")"
minimum_os="$(plist_value LSMinimumSystemVersion "$info_plist")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Unsupported version: $version"
tag="v$version"
[[ $# -le 1 && ${1:-$tag} == "$tag" ]] || fail "Expected tag $tag from $info_plist."

releases="$root/dist/releases"
/bin/mkdir -p "$releases"
stage="$(/usr/bin/mktemp -d "$releases/.stage.XXXXXXXX")"
mountpoint="$stage/mounted"
mounted=false

cleanup() {
    if $mounted && ! /usr/bin/hdiutil detach "$mountpoint"; then
        printf 'Isolate release: Detach %s before removing the staging directory.\n' "$mountpoint" >&2
        return 1
    fi
    /bin/rm -rf -- "$stage"
}

trap cleanup EXIT
trap 'exit 1' HUP INT TERM

check_app() {
    local app="$1"
    local executable="$app/Contents/MacOS/Isolate"
    local plist="$app/Contents/Info.plist"
    local arch built_minimum
    local shortcut_resources="$app/Contents/Resources/KeyboardShortcuts_KeyboardShortcuts.bundle"

    [[ -x "$executable" && -s "$app/Contents/Resources/Isolate.icns" ]] || fail "Incomplete app bundle at $app"
    [[ -s "$shortcut_resources/Contents/Resources/en.lproj/Localizable.strings" ||
       -s "$shortcut_resources/en.lproj/Localizable.strings" ]] ||
        fail "Missing shortcut recorder resources at $app"
    /usr/bin/cmp Vendor/KeyboardShortcuts/license "$app/Contents/Resources/KeyboardShortcuts-LICENSE.txt" ||
        fail "Missing original KeyboardShortcuts licence at $app"
    [[ $(plist_value CFBundleShortVersionString "$plist") == "$version" &&
       $(plist_value LSMinimumSystemVersion "$plist") == "$minimum_os" &&
       $(plist_value LSUIElement "$plist") == true ]] || fail "Unexpected app metadata at $app"
    case "$(/usr/bin/lipo -archs "$executable")" in
        'arm64 x86_64'|'x86_64 arm64') ;;
        *) fail "Expected arm64 and x86_64 in the executable at $app" ;;
    esac
    for arch in arm64 x86_64; do
        built_minimum="$(/usr/bin/vtool -arch "$arch" -show-build "$executable" | /usr/bin/awk '$1 == "minos" {print $2}')"
        [[ "$built_minimum" == "$minimum_os" ]] || fail "$arch targets macOS $built_minimum instead of $minimum_os."
    done
    ./Scripts/check-sparkle.sh "$app"
}

output="$stage/output"
image="$stage/image"
expanded="$stage/expanded"
/bin/mkdir -p "$output" "$image" "$expanded" "$mountpoint"
app="$output/Isolate.app"
base="Isolate-$tag-universal"
dmg="$output/$base.dmg"
zip="$output/$base.zip"

./Scripts/test.sh
./Scripts/build.sh --universal "$app"
check_app "$app"

# If notarization is added, staple the app before copying it into either format.
/usr/bin/ditto "$app" "$image/Isolate.app"
/bin/ln -s /Applications "$image/Applications"
/bin/cp Resources/InstallerLayout.dsstore "$image/.DS_Store"
/usr/bin/hdiutil create -srcfolder "$image" -volname Isolate -fs HFS+ -format UDZO "$dmg"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$zip"

/usr/bin/hdiutil verify "$dmg"
/usr/bin/hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mountpoint" "$dmg"
mounted=true
[[ -L "$mountpoint/Applications" && $(/usr/bin/readlink "$mountpoint/Applications") == /Applications ]] || fail 'The Applications shortcut is missing.'
/usr/bin/cmp Resources/InstallerLayout.dsstore "$mountpoint/.DS_Store"
check_app "$mountpoint/Isolate.app"
/usr/bin/hdiutil detach "$mountpoint"
mounted=false

/usr/bin/ditto -x -k "$zip" "$expanded"
check_app "$expanded/Isolate.app"

(
    cd "$output"
    /usr/bin/shasum -a 256 "$base.dmg" "$base.zip" > SHA256SUMS.txt
    /usr/bin/shasum -a 256 -c SHA256SUMS.txt
)

/usr/bin/swift Scripts/PublishBundle.swift "$output" "$releases/$tag" Isolate.app
printf 'Validated release artifacts at %s\n' "$releases/$tag"
