#!/usr/bin/env bash
# Dedicated generated branch only. No force, no native deployment, no external token.
set -euo pipefail
site=$(realpath "$1")
source_sha="$2"
run_id="$3"
attempt="$4"
[[ "$source_sha" =~ ^[a-f0-9]{40}$ ]]
[[ "$(git rev-parse HEAD)" == "$source_sha" ]]
receipt="$(realpath "$(dirname "${BASH_SOURCE[0]}")/web-production-receipt.mjs")"
node "$receipt" verify "$site" "$source_sha" "$run_id" "$attempt" >/dev/null
# Require a current main candidate, not a PR, experimental ref or stale workflow.
git fetch --no-tags origin refs/heads/main
if [[ "$(git rev-parse FETCH_HEAD)" != "$source_sha" ]]; then
  echo 'Superseded source; a fresh main proof is required'; exit 0
fi
branch=web-production
tmp=$(mktemp -d)
worktree="$tmp/tree"
cleanup(){ git worktree remove --force "$worktree" >/dev/null 2>&1 || true; rm -rf "$tmp"; }
trap cleanup EXIT
rc=0
git ls-remote --exit-code origin "refs/heads/$branch" >"$tmp/ref" || rc=$?
if [[ "$rc" == 0 ]]; then
  git fetch --no-tags origin "refs/heads/$branch"
  git worktree add --detach "$worktree" FETCH_HEAD
  [[ "$(git -C "$worktree" ls-tree --name-only HEAD)" == public ]] || { echo 'Unrecognized hosting branch root' >&2; exit 1; }
  previous=$(node "$receipt" verify "$worktree/public")
  if [[ "$previous" == "$source_sha" ]]; then
    node -e 'const fs=require("node:fs");let a=JSON.parse(fs.readFileSync(process.argv[1])),b=JSON.parse(fs.readFileSync(process.argv[2]));if(JSON.stringify(a.files)!==JSON.stringify(b.files))process.exit(1)' "$site/release-features.json" "$worktree/public/release-features.json" || { echo 'Different bytes for already deployed source' >&2; exit 1; }
    echo 'Already published this exact artifact'; exit 0
  fi
  git cat-file -e "$previous^{commit}"
  git merge-base --is-ancestor "$previous" "$source_sha" || { echo 'Deployment source histories diverged or regressed' >&2; exit 1; }
  git -C "$worktree" rm -r --ignore-unmatch -- .
elif [[ "$rc" == 2 ]]; then
  git worktree add --detach --no-checkout "$worktree" "$source_sha"
  git -C "$worktree" switch --orphan panchatarka-web-bootstrap
else
  echo 'Cannot determine hosting branch' >&2; exit "$rc"
fi
mkdir -p "$worktree/public"
cp -a "$site/." "$worktree/public/"
node "$receipt" verify "$worktree/public" "$source_sha" "$run_id" "$attempt" >/dev/null
git -C "$worktree" add --all
git -C "$worktree" -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' commit -m "Deploy checked PanchaTarka production web $source_sha"
# Recheck main after staging; a moving main cannot publish stale source.
git fetch --no-tags origin refs/heads/main
if [[ "$(git rev-parse FETCH_HEAD)" != "$source_sha" ]]; then
  echo 'Superseded before publishing; a fresh main proof is required'; exit 0
fi
git -C "$worktree" push origin "HEAD:refs/heads/$branch"
