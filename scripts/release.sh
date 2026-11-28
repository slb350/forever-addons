#!/usr/bin/env bash
set -euo pipefail

LOCAL_ONLY=0
if [ "${1:-}" = "--local" ]; then
  LOCAL_ONLY=1
fi

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

DIST_DIR="$ROOT/dist"
mkdir -p "$DIST_DIR"

ZIPS=()
ADDON_LINES=()
for dir in */; do
  name="${dir%/}"
  toc="$name/$name.toc"
  if [ -f "$toc" ]; then
    zip_path="$DIST_DIR/$name.zip"
    zip -r -q -X -FS "$zip_path" "$name" \
      -x "$name/tests/*" "$name/tests" \
         "$name/.luacheckrc" \
         "*/.DS_Store" "*/._*" "*/Thumbs.db" \
         "*.bak" "*.tmp"
    ZIPS+=("$zip_path")
    notes="$(awk '/^##[[:space:]]*Notes:/ { sub(/^##[[:space:]]*Notes:[[:space:]]*/, ""); print; exit }' "$toc" | tr -d '\r' | sed 's/[[:space:]]*$//')"
    if [ -n "$notes" ]; then
      ADDON_LINES+=("- \`$name.zip\` — $notes")
    else
      ADDON_LINES+=("- \`$name.zip\` — extract into \`World of Warcraft/_forever_/Interface/AddOns/\`")
    fi
  fi
done

if [ "${#ZIPS[@]}" -eq 0 ]; then
  echo "release.sh: no addon folders found (expected <AddonName>/<AddonName>.toc)" >&2
  exit 1
fi

echo "Built release zips: ${ZIPS[*]}"

if [ "$LOCAL_ONLY" -eq 1 ]; then
  exit 0
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "release.sh: gh CLI not found; skipping GitHub release upload" >&2
  exit 0
fi

if ! git remote get-url origin >/dev/null 2>&1; then
  echo "release.sh: no git remote 'origin'; skipping GitHub release upload" >&2
  exit 0
fi

SHA="$(git rev-parse --short HEAD)"
SUBJECT="$(git log -1 --pretty=%s)"
ADDON_LIST="$(printf '%s\n' "${ADDON_LINES[@]}")"
NOTES="$(cat <<EOF
Latest WoW Forever addon builds (commit \`$SHA\`: $SUBJECT).

### Downloads
Extract any zip into \`World of Warcraft/_forever_/Interface/AddOns/\`:

$ADDON_LIST

Restart WoW Forever after installing a new addon folder; \`/reload\` picks up updates.
EOF
)"

git push -q origin HEAD
git tag -f latest HEAD
git push -q -f origin refs/tags/latest

if gh release view latest >/dev/null 2>&1; then
  gh release upload latest "${ZIPS[@]}" --clobber >/dev/null
  gh release edit latest --title "Latest Addons" --notes "$NOTES" --latest >/dev/null
else
  gh release create latest "${ZIPS[@]}" --title "Latest Addons" --notes "$NOTES" --latest >/dev/null
fi

URL="$(gh release view latest --json url -q .url)"
echo "Published GitHub release: $URL"
