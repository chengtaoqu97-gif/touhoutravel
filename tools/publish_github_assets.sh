#!/usr/bin/env bash
# Upload large release binaries directly to GitHub Releases via an ephemeral
# GitHub Actions staging branch (split into 45 MiB chunks, SHA-256 verified,
# uploaded with ${{ github.token }}, and immediately deleted after completion).
#
# Usage:
#   ./tools/publish_github_assets.sh <tag> <file1> [file2 ...]
# Example:
#   ./tools/publish_github_assets.sh v0.55.0 dist/release-v0.55.0/TouhouTravel-v0.55.0-*
set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <release-tag> <file1> [file2 ...]" >&2
  exit 1
fi

TAG="$1"
shift
FILES=("$@")
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ORIGIN_URL="$(git -C "$REPO_ROOT" remote get-url origin)"
REPO_SLUG="$(gh repo view --json nameWithOwner --jq .nameWithOwner)"
STAMP="$(date +%Y%m%d%H%M%S)"
BRANCH="publish/assets-${TAG}-${STAMP}"
WT="$(mktemp -d)"

cleanup() {
  rm -rf "$WT"
  git -C "$REPO_ROOT" push origin --delete "$BRANCH" >/dev/null 2>&1 || true
}
trap cleanup EXIT

mkdir -p "$WT/parts" "$WT/.github/workflows"
: > "$WT/SHA256SUMS.verify"
MANIFEST_NAMES=()

for src in "${FILES[@]}"; do
  if [[ ! -f "$src" ]]; then
    echo "ERROR: File not found: $src" >&2
    exit 1
  fi
  base="$(basename "$src")"
  MANIFEST_NAMES+=("$base")
  sha="$(sha256sum "$src" | awk '{print $1}')"
  echo "${sha}  ${base}" >> "$WT/SHA256SUMS.verify"
  size="$(stat -c%s "$src")"
  if (( size > 47185920 )); then
    split -b 45M -d -a 2 "$src" "$WT/parts/${base}.part"
  else
    cp "$src" "$WT/parts/${base}.part00"
  fi
done

cat > "$WT/.github/workflows/publish-assets.yml" <<EOF
name: Publish ${TAG} release assets
on:
  push:
    branches: ['${BRANCH}']
permissions:
  contents: write
jobs:
  upload:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 1
      - name: Reassemble, verify SHA-256, and upload to ${TAG}
        env:
          GH_TOKEN: \${{ github.token }}
        run: |
          set -euo pipefail
          mkdir -p out
          while read -r sha name; do
            cat parts/"\${name}".part* > "out/\${name}"
            echo "\${sha}  out/\${name}" | sha256sum -c -
          done < SHA256SUMS.verify
          gh release upload "${TAG}" --repo "${REPO_SLUG}" --clobber out/*
EOF

git -C "$WT" init -b "$BRANCH" >/dev/null
git -C "$WT" config user.name "$(git -C "$REPO_ROOT" config user.name)"
git -C "$WT" config user.email "$(git -C "$REPO_ROOT" config user.email)"
git -C "$WT" add -A
git -C "$WT" commit -q -m "Stage ${TAG} assets for direct GitHub Release upload"
git -C "$WT" remote add origin "$ORIGIN_URL"
echo "Pushing ephemeral staging branch ${BRANCH} (${#FILES[@]} files)..."
git -C "$WT" push --force origin "$BRANCH"

RUN_ID=""
for _ in $(seq 1 15); do
  RUN_ID="$(gh run list --branch "$BRANCH" -L 1 --json databaseId --jq '.[0].databaseId // empty')"
  [[ -n "$RUN_ID" ]] && break
  sleep 2
done
if [[ -z "$RUN_ID" ]]; then
  echo "ERROR: Timed out waiting for GitHub Actions run on ${BRANCH}" >&2
  exit 1
fi

echo "Watching GitHub Actions run ${RUN_ID}..."
gh run watch "$RUN_ID" --exit-status
echo "All ${#FILES[@]} assets uploaded directly to GitHub Release ${TAG}!"
gh release view "$TAG" --json assets --jq '.assets[] | "\(.name) (\(.size) bytes) -> \(.url)"'
