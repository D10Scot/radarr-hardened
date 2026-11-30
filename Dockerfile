# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# renovate: datasource=github-tags depName=Radarr/Radarr versioning=loose
ARG APP_VERSION=v7.0.3.10918
ARG APP_COMMIT=af772b051ac27a0615c7f8b7f78622b6dc183be0

# Stage 1: fetch the pinned upstream source. Fails unless the tag still resolves to APP_COMMIT and the commit is on
# upstream master (not develop-only). Upstream signs neither tags nor commits, so the pinned commit is the integrity root.
FROM dhi.io/node:24-debian13-dev@sha256:9c9d2565d86bd16e4c0d41d0579dd1f8ac21c315dd643b756d57ed434bf4112c AS src
ARG APP_VERSION
ARG APP_COMMIT
COPY scripts/fetch-source.sh /usr/local/bin/fetch-source.sh
RUN sh /usr/local/bin/fetch-source.sh https://github.com/Radarr/Radarr.git "${APP_VERSION}" "${APP_COMMIT}" master /src

# Stage 2: the React UI. yarn v1 ships in the DHI node image; the install is frozen to upstream's yarn.lock (every entry
# carries an integrity hash) and runs no dependency install scripts.
FROM dhi.io/node:24-debian13-dev@sha256:9c9d2565d86bd16e4c0d41d0579dd1f8ac21c315dd643b756d57ed434bf4112c AS ui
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
FROM dhi.io/dotnet:10.0.404-sdk-debian13@sha256:fec03c2ba2c540a9e29f91c77ac3acf9cbe5cf8b3f14f4ab55193af92a159c7f AS build
ARG TARGETARCH
ARG APP_VERSION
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
        || { echo "NuGet restore failed: packages.lock.json is out of date with the pinned source, run scripts/gen-lock.sh" >&2; exit 1; }; \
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
 && mkdir -p /out/rootfs/config /out/rootfs/movies /out/rootfs/downloads

FROM dhi.io/aspnetcore:10.0-debian13@sha256:0f83acf55ac7499c9b46111fac6f8753ffdfec5809e115154866b9ec5311492a
ARG APP_VERSION
ARG APP_COMMIT
LABEL org.opencontainers.image.source="https://github.com/D10Scot/radarr-hardened" \
      org.opencontainers.image.title="radarr" \
      org.opencontainers.image.licenses="GPL-3.0" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${APP_COMMIT}"
COPY --from=build /out/app/ /app/
COPY --from=build --chown=99:100 /out/rootfs/ /
COPY --from=build /src/LICENSE /usr/share/doc/radarr/LICENSE
COPY --from=build /out/notices/ /usr/share/doc/radarr/third-party/
COPY --from=ui /out/notices/ /usr/share/doc/radarr/third-party-frontend/
COPY --from=ui /src/yarn.lock /usr/share/doc/radarr/third-party-frontend/yarn.lock
COPY notices/ /usr/share/doc/radarr/notices/
USER 99:100
ENV DOTNET_EnableDiagnostics=0 ASPNETCORE_HTTP_PORTS=
EXPOSE 7878
ENTRYPOINT ["/app/radarr/bin/Radarr", "-nobrowser", "-data=/config"]
