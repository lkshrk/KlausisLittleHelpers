#!/usr/bin/env bash
# release.sh - tag a new KlausisLittleHelpers release and push its tag once CI has passed the branch.
# Usage: ./scripts/release.sh major|minor|patch|v1.2.3
# The branch goes first: when CI fails there is no tag, so the version can be used again.
set -euo pipefail

usage() {
  echo "Usage: $0 major|minor|patch|X.Y.Z" >&2
  exit 1
}

[[ $# -ne 1 ]] && usage

INPUT="$1"
BRANCH=""

ensure_release_branch_current() {
  BRANCH=$(git symbolic-ref --short HEAD 2>/dev/null || echo "")
  if [[ -z "$BRANCH" ]]; then
    echo "Error: must be on a branch, not detached HEAD." >&2
    exit 1
  fi

  if git diff --quiet && git diff --cached --quiet; then
    git pull --ff-only origin "$BRANCH"
  else
    git fetch origin "$BRANCH"
    if ! git merge-base --is-ancestor "refs/remotes/origin/${BRANCH}" HEAD; then
      echo "Error: ${BRANCH} is behind or diverged from origin/${BRANCH}." >&2
      echo "Pull/rebase before including local changes in a release." >&2
      exit 1
    fi
  fi
}

verify_release_branch_still_current() {
  git fetch origin "$BRANCH"
  if ! git merge-base --is-ancestor "refs/remotes/origin/${BRANCH}" HEAD; then
    echo "Error: origin/${BRANCH} changed while preparing the release." >&2
    echo "Pull/rebase, rerun the release script, and create the tag from the updated branch." >&2
    exit 1
  fi
}

commit_remaining_changes() {
  if git diff --quiet && git diff --cached --quiet; then
    return
  fi

  echo "Uncommitted changes remain:"
  git status --short
  echo

  read -r -p "Include these changes in a release prep commit? [y/N] " INCLUDE_CHANGES
  case "${INCLUDE_CHANGES}" in
    [Yy]|[Yy][Ee][Ss])
      read -r -p "Commit message [chore: prepare release]: " RELEASE_COMMIT_MESSAGE
      RELEASE_COMMIT_MESSAGE="${RELEASE_COMMIT_MESSAGE:-chore: prepare release}"
      git add -u
      git commit -m "$RELEASE_COMMIT_MESSAGE"
      ;;
    *)
      echo "Aborted. Commit, include, or stash changes before releasing." >&2
      exit 1
      ;;
  esac
}

wait_for_ci() {
  local sha run="" conclusion="" id="" waited=0 poll="${KLH_CI_POLL:-20}"
  sha="$1"
  echo "Waiting for CI on ${sha:0:8}."
  while [[ "$waited" -le 1800 ]]; do
    run=$(gh run list --workflow check.yml --event push --commit "$sha" --limit 1 \
      --json status,conclusion,databaseId --jq '.[] | "\(.status) \(.conclusion) \(.databaseId)"' 2>/dev/null || true)
    if [[ "$run" == completed* ]]; then
      read -r _ conclusion id <<< "$run"
      [[ "$conclusion" == success ]] && return 0
      echo "Error: CI ended with ${conclusion}; nothing was tagged." >&2
      echo "See gh run view ${id} --log-failed. Fix it, or run gh run rerun ${id} --failed, then run this script again." >&2
      return 1
    fi
    sleep "$poll"
    waited=$((waited + (poll > 0 ? poll : 1)))
  done
  echo "Error: CI did not finish within 30 minutes; nothing was tagged. Run this script again once it has passed." >&2
  return 1
}

command -v gh >/dev/null || { echo "Error: gh is needed to wait for CI." >&2; exit 1; }

ensure_release_branch_current
commit_remaining_changes

# Re-check origin before tagging so concurrent updates fail without leaving an unpushable tag.
verify_release_branch_still_current

CURRENT=$(git describe --tags --abbrev=0 --match '[0-9]*.[0-9]*.[0-9]*' 2>/dev/null || echo "0.0.0")
IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT"

VERSION=""
case "$INPUT" in
  major)
    MAJOR=$((MAJOR + 1)); MINOR=0; PATCH=0 ;;
  minor)
    MINOR=$((MINOR + 1)); PATCH=0 ;;
  patch)
    PATCH=$((PATCH + 1)) ;;
  v[0-9]*.[0-9]*.[0-9]*)
    VERSION="${INPUT#v}" ;;
  [0-9]*.[0-9]*.[0-9]*)
    VERSION="$INPUT" ;;
  *)
    echo "Error: unrecognised argument '$INPUT'" >&2
    usage ;;
esac

[[ -z "$VERSION" ]] && VERSION="${MAJOR}.${MINOR}.${PATCH}"

if git rev-parse -q --verify "refs/tags/${VERSION}" >/dev/null; then
  echo "Error: local tag ${VERSION} already exists." >&2
  exit 1
fi

if git ls-remote --exit-code --tags origin "refs/tags/${VERSION}" >/dev/null 2>&1; then
  echo "Error: remote tag ${VERSION} already exists." >&2
  exit 1
fi

echo "Current tag : ${CURRENT}"
echo "New tag     : ${VERSION}"
echo "Branch      : ${BRANCH}"
echo

read -r -p "Push ${BRANCH} and tag it ${VERSION} once CI passes? [y/N] " CONFIRM
case "${CONFIRM}" in
  [Yy]|[Yy][Ee][Ss]) ;;
  *) echo "Aborted."; exit 0 ;;
esac

RELEASE_SHA=$(git rev-parse HEAD)
git push origin "${BRANCH}"
wait_for_ci "$RELEASE_SHA"
git tag -a "${VERSION}" -m "Release ${VERSION}" "$RELEASE_SHA"
git push origin "refs/tags/${VERSION}"

REPO=$(git remote get-url origin | sed -E 's#.*github\.com[:/](.*)$#\1#; s#\.git$##')
echo
echo "OK: pushed ${VERSION}."
echo "  The release workflow will publish it now: CI has passed this commit."
echo "  https://github.com/${REPO}/actions"
