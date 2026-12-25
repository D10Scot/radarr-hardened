#!/bin/sh
# Fetch the pinned upstream source and fail closed unless it is what the Dockerfile pins.
#   fetch-source.sh <git-url> <tag> <commit> <release-branch> <dest>
# 1. the tag must still resolve to the pinned commit (T1: upstream tag re-pointed);
# 2. the commit must be an ancestor of (or equal to) the upstream release branch. Upstream tags develop and
#    pre-release builds in the same four-part format as stable releases, and Renovate cannot tell a tag with no
#    release from a stable one, so this keeps develop-only code out (see docs/known-defects.md UD-003).
set -eu
url=${1:?git url}; tag=${2:?tag}; commit=${3:?commit}; branch=${4:?release branch}; dest=${5:?dest}
case "${commit}" in *[!0-9a-f]*|"") echo "fetch-source: APP_COMMIT is not 40 hex: ${commit}" >&2; exit 1;; esac
[ "${#commit}" -eq 40 ] || { echo "fetch-source: APP_COMMIT is not 40 hex: ${commit}" >&2; exit 1; }
git clone -q --depth 1 --branch "${tag}" "${url}" "${dest}"
cd "${dest}"
head=$(git rev-parse HEAD)
if [ "${head}" != "${commit}" ]; then
  echo "fetch-source: tag ${tag} resolves to ${head}, not the pinned APP_COMMIT ${commit} (tag re-pointed or wrong pin)" >&2
  exit 1
fi
since=$(( $(git show -s --format=%ct HEAD) - 86400 ))
# git refuses a shallow fetch that selects no commits (the case when the pinned commit is newer than anything on the
# branch). Any other fetch failure looks the same from the exit code, so tell them apart by the branch tip's commit date.
# git's own error is never hidden.
if ! git fetch -q --no-tags --shallow-since="@${since}" origin "${branch}"; then
  if ! git fetch -q --no-tags --depth 1 origin "${branch}"; then
    echo "fetch-source: could not fetch upstream ${branch} (git's error is above): nothing is known about ${commit}" >&2
    exit 1
  fi
  tip=$(git show -s --format=%ct FETCH_HEAD)
  if [ "${tip}" -ge "${since}" ]; then
    echo "fetch-source: the history fetch of upstream ${branch} failed (git's error is above) although it has recent commits" >&2
    exit 1
  fi
  echo "fetch-source: upstream ${branch} has no commits since ${tag}'s commit date, so ${commit} cannot be on ${branch}" >&2
  exit 1
fi
if ! git merge-base --is-ancestor "${commit}" FETCH_HEAD; then
  echo "fetch-source: ${commit} (${tag}) is not on upstream ${branch}: a develop-only or pre-release build is not accepted" >&2
  exit 1
fi
echo "fetch-source: ${tag} = ${commit}, on ${branch}"
