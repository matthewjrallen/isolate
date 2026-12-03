#!/bin/bash
set +x
set -euo pipefail
umask 077

root="$(cd "$(dirname "$0")/.." && pwd)"
absolute_path() {
    if [[ "$1" == /* ]]; then printf '%s\n' "$1"; else printf '%s/%s\n' "$PWD" "$1"; fi
}
archive="$(absolute_path "$1")"
notes="$(absolute_path "$2")"
download_prefix="${3%/}/"
output="$(absolute_path "$4")"
previous=""
if [[ -n ${5:-} ]]; then previous="$(absolute_path "$5")"; fi
expected_feed="${6:-}"

fail() { printf 'Isolate appcast: %s\n' "$1" >&2; exit 1; }

signing_key="${SPARKLE_PRIVATE_KEY:-}"
unset SPARKLE_PRIVATE_KEY
key_args=(--account "${SPARKLE_KEY_ACCOUNT:-com.isolate.macos}")
if [[ -n "$signing_key" ]]; then
    # Sparkle 2.10 uses a 32-byte seed. Its CLI may print malformed key input.
    [[ "$signing_key" =~ ^[A-Za-z0-9+/]{43}=$ ]] || fail 'The signing secret is not a Sparkle 2.10 seed.'
    key_args=(--ed-key-file -)
fi

tool_dir="$("$root/Scripts/sparkle-tools.sh")"
run_signer() {
    local tool="$1"
    shift
    if [[ -n "$signing_key" ]]; then
        printf '%s\n' "$signing_key" | "$tool_dir/bin/$tool" "${key_args[@]}" "$@" 2>/dev/null
    else
        "$tool_dir/bin/$tool" "${key_args[@]}" "$@"
    fi
}

stage="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/isolate-appcast.XXXXXXXX")"
trap '/bin/rm -rf -- "$stage"' EXIT
trap 'exit 1' HUP INT TERM
cd "$stage"
/bin/mkdir archives bundle
name="${archive##*/}"
[[ "$name" =~ ^Isolate-v[0-9]+\.[0-9]+\.[0-9]+-universal\.zip$ ]] || fail 'Expected a stable Isolate ZIP.'
/bin/cp "$archive" "archives/$name"
/bin/cp "$notes" "archives/${name%.zip}.md"
/usr/bin/ditto -x -k "archives/$name" bundle
plist=bundle/Isolate.app/Contents/Info.plist
public_key="$(/usr/bin/plutil -extract SUPublicEDKey raw -o - "$plist")"
build="$(/usr/bin/plutil -extract CFBundleVersion raw -o - "$plist")"
version="$(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$plist")"
minimum="$(/usr/bin/plutil -extract LSMinimumSystemVersion raw -o - "$plist")"
[[ "$name" == "Isolate-v$version-universal.zip" ]] || fail 'The ZIP name does not match its app version.'
if [[ -n "$expected_feed" && $(/usr/bin/plutil -extract SUFeedURL raw -o - "$plist") != "$expected_feed" ]]; then
    fail 'The ZIP points to a different update feed.'
fi
[[ $(/usr/bin/plutil -extract SUVerifyUpdateBeforeExtraction raw -o - "$plist") == true &&
   $(/usr/bin/plutil -extract SURequireSignedFeed raw -o - "$plist") == true &&
   $(/usr/bin/plutil -extract SUSignedFeedFailureExpirationInterval raw -o - "$plist") == 0 ]] || fail 'The app must require archive and feed signatures.'

signature="$(run_signer sign_update -p "archives/$name")" || fail 'Could not sign the update ZIP.'
[[ "$signature" =~ ^[A-Za-z0-9+/]{86}==$ ]] || fail 'The signer did not return an EdDSA signature.'
/usr/bin/swift "$root/Scripts/VerifyUpdateSignature.swift" "$public_key" "$signature" "archives/$name"

run_signer generate_appcast --maximum-deltas 0 --embed-release-notes \
    --download-url-prefix "$download_prefix" -o generated.xml archives >/dev/null || fail 'Sparkle could not generate the appcast.'
if [[ -n "$previous" ]]; then
    run_signer sign_update --verify "$previous" >/dev/null || fail 'The previous feed failed signature verification.'
fi

length="$(/usr/bin/stat -f %z "archives/$name")"
result="$(/usr/bin/python3 "$root/Scripts/merge-appcasts.py" generated.xml "$previous" appcast.xml \
    "$download_prefix$name" "$length" "$signature" "$build" "$version" "$minimum")"
if [[ "$result" == current ]]; then
    /bin/cp "$previous" "$output"
else
    run_signer sign_update appcast.xml >/dev/null || fail 'Could not sign the appcast.'
    run_signer sign_update --verify appcast.xml >/dev/null || fail 'Sparkle could not verify the appcast signature.'
    /bin/mv appcast.xml "$output"
fi
