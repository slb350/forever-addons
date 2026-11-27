#!/usr/bin/env bash
set -euo pipefail

LOCAL_ONLY=0
CUSTOM_TAG=""
for arg in "$@"; do
  case "$arg" in
    --local)
      LOCAL_ONLY=1
      ;;
    *)
      CUSTOM_TAG="$arg"
      ;;
  esac
done

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

DIST_DIR="$ROOT/dist"
mkdir -p "$DIST_DIR"

ZIPS=()
ADDON_LINES=()
for dir in */; do
  name="${dir%/}"
  if [ -f "$name/$name.toc" ]; then
    zip_path="$DIST_DIR/$name.zip"
    zip -r -q -X -FS "$zip_path" "$name" \
      -x "$name/tests/*" "$name/tests" \
         "$name/.luacheckrc" \
         "*/.DS_Store" "*/._*" "*/Thumbs.db" \
         "*.bak" "*.tmp"
    ver="$(awk -F': *' '/^##[[:space:]]*Version:/ {print $2; exit}' "$name/$name.toc" | tr -d '\r')"
    ZIPS+=("$zip_path")
    if [ -n "$ver" ]; then
      ADDON_LINES+=("- \`$name.zip\` (v$ver) — extract into \`World of Warcraft/_forever_/Interface/AddOns/\`")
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
  echo "release.sh: gh CLI not found; cannot publish GitHub release" >&2
  exit 1
fi

if ! git remote get-url origin >/dev/null 2>&1; then
  echo "release.sh: no git remote 'origin'; cannot publish GitHub release" >&2
  exit 1
fi

git fetch --tags -q origin || true

if [ -n "$CUSTOM_TAG" ]; then
  TAG="$CUSTOM_TAG"
else
  DATE_PREFIX="v$(date -u +%Y.%m.%d)"
  N=1
  while git rev-parse -q --verify "refs/tags/${DATE_PREFIX}.${N}" >/dev/null 2>&1; do
    N=$((N + 1))
  done
  TAG="${DATE_PREFIX}.${N}"
fi

SHA="$(git rev-parse --short HEAD)"
SUBJECT="$(git log -1 --pretty=%s)"
ADDON_LIST="$(printf '%s\n' "${ADDON_LINES[@]}")"
NOTES="$(cat <<EOF
WoW Forever addon release \`$TAG\` (commit \`$SHA\`: $SUBJECT).

### Downloads
$ADDON_LIST

Restart WoW Forever after installing a new addon folder; \`/reload\` picks up updates.
EOF
)"

git push -q origin HEAD
git tag "$TAG" HEAD
git push -q origin "refs/tags/$TAG"

gh release create "$TAG" "${ZIPS[@]}" --title "$TAG — $SUBJECT" --notes "$NOTES" --latest >/dev/null

URL="$(gh release view "$TAG" --json url -q .url)"
echo "Published GitHub release: $URL"
