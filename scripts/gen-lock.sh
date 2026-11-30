#!/usr/bin/env bash
# Regenerate locks/ (NuGet packages.lock.json for the published projects) for the APP_VERSION/APP_COMMIT pinned in the
# Dockerfile. Upstream Radarr commits no NuGet lockfile; without ours `dotnet restore --locked-mode` cannot verify package
# content hashes. Run this on every upstream version bump (a Renovate bump PR fails the locked restore until you do) and
# commit the result. Needs docker logged in to dhi.io; run it with a throwaway DOCKER_CONFIG, e.g.
#   export DOCKER_CONFIG=$(mktemp -d); security find-generic-password -s dhi-ci-token -w | docker login dhi.io -u d10scot --password-stdin
#   scripts/gen-lock.sh
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(sed -n 's/^ARG APP_VERSION=//p' Dockerfile)
commit=$(sed -n 's/^ARG APP_COMMIT=//p' Dockerfile)
sdk=$(sed -n 's#^FROM \(dhi.io/dotnet:[^ ]*\) AS build$#\1#p' Dockerfile)
[ -n "${version}" ] && [ -n "${commit}" ] && [ -n "${sdk}" ] || { echo "gen-lock: cannot read pins from Dockerfile" >&2; exit 1; }
case "$(uname -m)" in arm64|aarch64) native=linux-arm64; other=linux-x64;; x86_64) native=linux-x64; other=linux-arm64;; *) echo "unsupported host" >&2; exit 1;; esac
work=$(mktemp -d); trap 'rm -rf "${work}"' EXIT
sh scripts/fetch-source.sh https://github.com/Radarr/Radarr.git "${version}" "${commit}" master "${work}/src"
props="-p:EnableAnalyzers=false -p:AssemblyVersion=${version#v} -p:AssemblyConfiguration=master"
# Restore runs natively so the SDK-bundled apphost pack is used and no unverified pack is downloaded. A cross-RID restore adds
# the host RID as a second target; the per-RID targets were observed identical, so the other arch's lock is derived by renaming.
docker run --rm -v "${work}/src:/src" -w /src -e DOTNET_CLI_HOME=/tmp -e NUGET_PACKAGES=/tmp/nuget --entrypoint bash "${sdk}" -c "
  set -e
  for p in src/NzbDrone.Console/Radarr.Console.csproj src/NzbDrone.Mono/Radarr.Mono.csproj; do
    dotnet restore \$p -r ${native} --use-lock-file ${props}
  done"
rm -rf "locks/${native}" "locks/${other}"
for f in $(cd "${work}/src/src" && find . -name packages.lock.json | sort); do
  jq -e --arg rid "net10.0/${native}" '.dependencies | keys == ["net10.0", $rid]' "${work}/src/src/${f}" >/dev/null \
    || { echo "gen-lock: ${f} does not have exactly the net10.0 and ${native} targets" >&2; exit 1; }
  mkdir -p "locks/${native}/$(dirname "${f}")" "locks/${other}/$(dirname "${f}")"
  cp "${work}/src/src/${f}" "locks/${native}/${f}"
  sed "s#net10.0/${native}#net10.0/${other}#" "${work}/src/src/${f}" > "locks/${other}/${f}"
done
echo "gen-lock: wrote locks/${native} and locks/${other} for ${version}"
