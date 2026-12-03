#!/bin/bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# Sparkle's checksum-verified SwiftPM distribution also contains its official tools.
destination="$root/.build/artifacts/sparkle/Sparkle"

has_tools() {
    [[ -x "$destination/bin/generate_keys" && -x "$destination/bin/generate_appcast" && -x "$destination/bin/sign_update" ]]
}

if ! has_tools; then
    (cd "$root" && /usr/bin/swift package --force-resolved-versions resolve) >&2
fi
if ! has_tools; then
    printf 'The pinned Sparkle distribution does not contain its signing tools.\n' >&2
    exit 1
fi
printf '%s\n' "$destination"
