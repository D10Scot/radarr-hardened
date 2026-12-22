# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# renovate: datasource=github-tags depName=Radarr/Radarr versioning=loose
ARG APP_VERSION=v7.1.2.11103
ARG APP_COMMIT=20851c9cdf742c91a2d2d44a025ff0bf5d86273b

# Stage 1: fetch the pinned upstream source. Fails unless the tag still resolves to APP_COMMIT and the commit is on
# upstream master (not develop-only). Upstream signs neither tags nor commits, so the pinned commit is the integrity root.
FROM dhi.io/node:24-debian13-dev@sha256:b9990c7e1497a64a023bd19e879fe7b7756b6677e96519187d391c528223d6e6 AS src
ARG APP_VERSION
ARG APP_COMMIT
COPY scripts/fetch-source.sh /usr/local/bin/fetch-source.sh
RUN sh /usr/local/bin/fetch-source.sh https://github.com/Radarr/Radarr.git "${APP_VERSION}" "${APP_COMMIT}" master /src

# Stage 2: the React UI. yarn v1 ships in the DHI node image; the install is frozen to upstream's yarn.lock (every entry
# carries an integrity hash) and runs no dependency install scripts.
FROM dhi.io/node:24-debian13-dev@sha256:b9990c7e1497a64a023bd19e879fe7b7756b6677e96519187d391c528223d6e6 AS ui
WORKDIR /src
COPY --from=src /src/ /src/
COPY scripts/collect-notices.sh /usr/local/bin/collect-notices.sh
RUN yarn install --frozen-lockfile --ignore-scripts --network-timeout 120000 \
 && yarn run build --env production \
 && test -f _output/UI/index.html \
 && find _output/UI -name '*.js.map' -delete \
 && sh /usr/local/bin/collect-notices.sh npm node_modules /out/notices

# Stage 3: the .NET app, framework-dependent for the native arch (no self-contained runtime: .NET runtime patches then
# arrive through the DHI aspnetcore base digest). Upstream has no NuGet lockfile, so locks/<rid>/ holds ours
# (scripts/gen-lock.sh), restored with --locked-mode (each package's content hash is verified).
FROM dhi.io/dotnet:10.0.405-sdk-debian13@sha256:4a734644e31c0578132757a39745e93f9df036e2715db8e26dfa0382e6786e71 AS build
ARG TARGETARCH
ARG APP_VERSION
ARG APP_COMMIT
# NUGET_CERT_REVOCATION_MODE=offline: the build egress policy refuses the CRL/OCSP hosts and online checks only timed out
# (docs/known-defects.md KD-011).
ENV NUGET_CERT_REVOCATION_MODE=offline
ENV DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_CLI_HOME=/tmp/dotnet NUGET_PACKAGES=/nuget
WORKDIR /src
COPY --from=src /src/ /src/
COPY locks/ /locks/
COPY scripts/collect-notices.sh /usr/local/bin/collect-notices.sh
# EnableAnalyzers=false is upstream's own switch: StyleCop reads $(SolutionDir)stylecop.json, which does not exist when a
# project is built on its own. AssemblyVersion and AssemblyConfiguration are what upstream's build.sh UpdateVersionNumber sets.
RUN case "${TARGETARCH}" in amd64) rid=linux-x64;; arm64) rid=linux-arm64;; *) echo "unsupported TARGETARCH ${TARGETARCH}" >&2; exit 1;; esac \
 && cp -R "/locks/${rid}/." /src/src/ \
 && props="-p:EnableAnalyzers=false -p:AssemblyVersion=${APP_VERSION#v} -p:AssemblyConfiguration=master" \
 && for p in src/NzbDrone.Console/Radarr.Console.csproj src/NzbDrone.Mono/Radarr.Mono.csproj; do \
      dotnet restore "${p}" -r "${rid}" --locked-mode ${props} \
        || { echo "NuGet restore failed, see the NU error above: NU1004 or NU1403 means locks/ is stale (run scripts/gen-lock.sh), NU19xx is a NuGet audit finding" >&2; exit 1; }; \
      dotnet publish "${p}" --no-restore -c Release -f net10.0 -r "${rid}" --self-contained false ${props} -o /out/app/radarr/bin; \
    done \
 && rm -f /out/app/radarr/bin/*.xml \
 && test -x /out/app/radarr/bin/Radarr && test -f /out/app/radarr/bin/Radarr.Mono.dll \
 && sh /usr/local/bin/collect-notices.sh nuget /nuget /out/notices
COPY --from=ui /src/_output/UI/ /out/app/radarr/bin/UI/
# UpdateMethod=docker disables the in-app updater; DeploymentInfoProvider reads ../package_info only when the binary
# directory is named bin.
RUN printf 'PackageVersion=%s\nPackageAuthor=[D10Scot](https://github.com/D10Scot/radarr-hardened)\nUpdateMethod=docker\nBranch=master\n' "${APP_VERSION#v}" > /out/app/radarr/package_info \
 && chmod -R go-w,a+rX /out/app \
 && mkdir -p /out/rootfs/config /out/rootfs/movies /out/rootfs/downloads \
 && test "${#APP_COMMIT}" -eq 40 \
 && printf 'Radarr %s, commit %s\nUpstream source: https://github.com/Radarr/Radarr/tree/%s\nBuild recipe and lockfiles: https://github.com/D10Scot/radarr-hardened\nffprobe source offer: /usr/share/doc/radarr/notices/ffprobe.md\n' \
      "${APP_VERSION}" "${APP_COMMIT}" "${APP_COMMIT}" > /out/SOURCE

FROM dhi.io/aspnetcore:10.0-debian13@sha256:e6e78047cc75887e73e2bf5f46be890244da32f93fff9c5f6bb2afe459f49fd0
ARG APP_VERSION
ARG APP_COMMIT
LABEL org.opencontainers.image.source="https://github.com/D10Scot/radarr-hardened" \
      org.opencontainers.image.title="radarr" \
      org.opencontainers.image.licenses="GPL-3.0" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${APP_COMMIT}"
COPY --from=build /out/app/ /app/
COPY --from=build --chown=99:100 /out/rootfs/ /
COPY --from=build /out/SOURCE /usr/share/doc/radarr/SOURCE
COPY --from=build /src/LICENSE /usr/share/doc/radarr/LICENSE
COPY --from=build /out/notices/ /usr/share/doc/radarr/third-party/
COPY --from=ui /out/notices/ /usr/share/doc/radarr/third-party-frontend/
COPY --from=ui /src/yarn.lock /usr/share/doc/radarr/third-party-frontend/yarn.lock
COPY notices/ /usr/share/doc/radarr/notices/
USER 99:100
ENV DOTNET_EnableDiagnostics=0 ASPNETCORE_HTTP_PORTS=
EXPOSE 7878
ENTRYPOINT ["/app/radarr/bin/Radarr", "-nobrowser", "-data=/config"]
