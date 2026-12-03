#!/bin/bash
set +x
set -euo pipefail
umask 077

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
fail() { printf 'Isolate release: %s\n' "$1" >&2; exit 1; }

tag="$1"
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Only stable version tags can publish updates.'
[[ -n ${SPARKLE_PRIVATE_KEY:-} ]] || fail 'SPARKLE_PRIVATE_KEY is missing.'
: "${GH_TOKEN:?}"

repo="${GITHUB_REPOSITORY:?}"
signing_key="$SPARKLE_PRIVATE_KEY"
unset SPARKLE_PRIVATE_KEY

feed="https://raw.githubusercontent.com/$repo/stable/appcast.xml"
[[ $(/usr/bin/plutil -extract SUFeedURL raw -o - Resources/Info.plist) == "$feed" ]] ||
    fail 'The configured feed must point to this repository’s stable branch.'

repo_api="repos/$repo"
feed_api="$repo_api/contents/appcast.xml"
[[ $(gh api "$repo_api" --jq '.private') == false ]] || fail 'The repository must allow public downloads.'

directory="$root/dist/releases/$tag"
base="Isolate-$tag-universal"
names=("$base.dmg" "$base.zip" SHA256SUMS.txt)
files=("$directory/${names[0]}" "$directory/${names[1]}" "$directory/${names[2]}")
(cd "$directory" && /usr/bin/shasum -a 256 -c SHA256SUMS.txt)

work="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/isolate-publish.XXXXXXXX")"
trap '/bin/rm -rf -- "$work"' EXIT
trap 'exit 1' HUP INT TERM
previous=""
blob=""
stable_exists=false
if gh api "$repo_api/git/ref/heads/stable" >/dev/null 2>"$work/branch.error"; then
    stable_exists=true
    if gh api "$feed_api?ref=stable" >"$work/previous.json" 2>"$work/previous.error"; then
        blob="$(/usr/bin/python3 -c 'import json, sys; print(json.load(sys.stdin)["sha"])' < "$work/previous.json")"
        previous="$work/previous.xml"
        /usr/bin/python3 -c 'import base64, json, sys; sys.stdout.buffer.write(base64.b64decode(json.load(sys.stdin)["content"]))' \
            < "$work/previous.json" > "$previous"
    elif ! /usr/bin/grep -q 'HTTP 404)' "$work/previous.error"; then
        fail 'Could not read the existing stable feed. No release was published.'
    fi
elif ! /usr/bin/grep -q 'HTTP 404)' "$work/branch.error"; then
    fail 'Could not inspect the stable branch. No release was published.'
fi

download_prefix="https://github.com/$repo/releases/download/$tag"
candidate="$work/appcast.xml"
SPARKLE_PRIVATE_KEY="$signing_key" ./Scripts/make-appcast.sh "${files[1]}" \
    "$root/Resources/ReleaseNotes.md" "$download_prefix" "$candidate" "$previous" "$feed"
unset signing_key

state="$(gh api --paginate "$repo_api/releases?per_page=100" \
    --jq ".[] | select(.tag_name == \"$tag\") | if .prerelease then \"prerelease\" elif .draft then \"draft\" else \"published\" end")"
case "$state" in
    '') gh release create "$tag" "${files[@]}" --repo "$repo" --draft --verify-tag \
            --title "Isolate $tag" --notes-file Resources/ReleaseNotes.md ;;
    draft) gh release upload "$tag" "${files[@]}" --repo "$repo" --clobber ;;
    published) ;; # Compare the existing public assets below before advancing the feed.
    *) fail "Refusing to replace an unexpected release state for $tag." ;;
esac
if [[ "$state" != published ]]; then
    gh release edit "$tag" --repo "$repo" --draft=false --verify-tag
fi

for name in "${names[@]}"; do
    /usr/bin/curl --fail --silent --show-error --location --retry 3 \
        --proto '=https' --proto-redir '=https' "$download_prefix/$name" -o "$work/verified-asset"
    /usr/bin/cmp "$directory/$name" "$work/verified-asset" || fail "Public release asset differs: $name. Rerun with the original package artifact."
done

if [[ -n "$previous" ]] && /usr/bin/cmp -s "$previous" "$candidate"; then
    printf 'The signed stable feed already advertises %s.\n' "$tag"
elif [[ "$stable_exists" == false ]]; then
    # Bootstrap the feed-only branch with the signed file in its first commit.
    /usr/bin/python3 - "$candidate" > "$work/tree.json" <<'PY'
from pathlib import Path
import json
import sys

content = Path(sys.argv[1]).read_text(encoding="utf-8")
json.dump(dict(tree=[dict(path="appcast.xml", mode="100644", type="blob", content=content)]), sys.stdout)
PY
    tree="$(gh api --method POST "$repo_api/git/trees" --input "$work/tree.json" --jq '.sha')"
    commit="$(gh api --method POST "$repo_api/git/commits" -f tree="$tree" -f message='Publish signed Isolate appcast' --jq '.sha')"
    gh api --method POST "$repo_api/git/refs" -f ref=refs/heads/stable -f sha="$commit" >/dev/null
    printf 'Published the first signed stable feed for %s.\n' "$tag"
else
    /usr/bin/python3 - "$candidate" "$blob" > "$work/update.json" <<'PY'
from base64 import b64encode
from pathlib import Path
import json
import sys

candidate, blob = sys.argv[1:]
payload = dict(branch="stable", message="Publish signed Isolate appcast", content=b64encode(Path(candidate).read_bytes()).decode("ascii"))
if blob:
    payload["sha"] = blob
json.dump(payload, sys.stdout)
PY
    # Replacing the feed is the final publication step. GitHub rejects a stale file SHA.
    gh api --method PUT "$feed_api" --input "$work/update.json" >/dev/null
    printf 'Published the signed stable feed for %s.\n' "$tag"
fi
