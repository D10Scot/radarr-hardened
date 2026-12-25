# radarr-hardened

- **Mode:** S (source build)
- **SLSA claim:** Designed for L3, not observed: the published image's signature, provenance and SBOMs verify, but claiming L3 is the repository owner's decision, not yet made.
- **Image:** `ghcr.io/d10scot/radarr`

Hardened, rebuilt-from-source packaging of [Radarr/Radarr](https://github.com/Radarr/Radarr), built by the
central pipeline in [D10Scot/hardened-images](https://github.com/D10Scot/hardened-images).
Runs as `99:100` on a read-only root filesystem with all capabilities dropped, on a DHI ASP.NET Core runtime with
no shell and no package manager. Radarr is built framework-dependent from the pinned upstream commit
(upstream signs nothing, so the commit is the integrity root), with a committed NuGet lockfile and upstream's `yarn.lock`.

## Status

The first image was published from `main` at `20ac0a6` (build run [51797127411](https://github.com/D10Scot/radarr-hardened/actions/runs/51797127411), amd64 and arm64):

`ghcr.io/d10scot/radarr@sha256:2f92169f974e4c328ee68b3b6a3219f377d8b6fcbb31b2873ab02a5f9c66d1e3`

It was tagged `latest`, `7.1.2.11103` and `7.1.2.11103-20ac0a6`. On 2026-12-25 its signature, provenance and per-platform
SPDX SBOMs verified, and it could be pulled anonymously. A later build moves the `latest` and version tags, so pin and
verify by digest. The repository owner accepted Radarr v7.1.2.11103 on 2026-12-25 and waived the rest of its 7-day release
age.

## Run

```bash
docker run -d --name radarr \
  --read-only \
  -v radarr-config:/config \
  -v /path/to/movies:/movies \
  -v /path/to/downloads:/downloads \
  --tmpfs /tmp:size=256m,mode=1777 \
  --cap-drop ALL \
  --security-opt no-new-privileges=true \
  --user 99:100 \
  --memory 1g \
  -p 127.0.0.1:7878:7878 \
  ghcr.io/d10scot/radarr:latest
```

Compose equivalent:

```yaml
services:
  radarr:
    image: ghcr.io/d10scot/radarr:latest   # pin by digest
    read_only: true
    user: "99:100"
    mem_limit: 1g
    cap_drop: [ALL]
    security_opt: ["no-new-privileges=true"]
    tmpfs:
      - /tmp:size=256m,mode=1777
    volumes:
      - radarr-config:/config
      - /path/to/movies:/movies
      - /path/to/downloads:/downloads
    ports: ["127.0.0.1:7878:7878"]
volumes:
  radarr-config:
```

**Set up a login before you expose the port.** A new install has no login, and `GET /initialize.json` returns the API
key to anyone who can reach port 7878. That key gives full control of Radarr. Keep the `127.0.0.1` binding shown above
until you have set up authentication (Settings, General, Security).

**Memory limit.** The examples set a 1 GiB limit because the bundled ImageSharp version can allocate a size declared
inside a crafted animated WebP poster ([known defects](docs/known-defects.md) UD-002). The limit bounds what that can
take from the host; it does not fix the flaw. Raise it if normal use needs more.

**Telemetry is on by default.** Upstream Radarr sends usage and error information, with errors going to
`sentry.servarr.com`. To turn it off, set the environment variable `RADARR__LOG__ANALYTICSENABLED=false`
([known defects](docs/known-defects.md) UD-006).

Keep `/config` on its own volume: it holds the sqlite databases and backups, so it must not share a directory with the library
or the download path. `/movies` and `/downloads` only pre-create ownership for a fresh volume: mount your library and download paths wherever your
existing Radarr configuration expects them. Set `TZ` as usual. Verify before running: [docs/VERIFY.md](docs/VERIFY.md).

## How patches arrive

The central, self-hosted Renovate (shared preset `renovate/image.json`) is designed to open pull requests for base digests,
the upstream version and GitHub Actions. It first ran on this repository on 2026-12-25; no update pull request from it has
been observed yet ([known defects](docs/known-defects.md) KD-003). Base digest bumps are meant to automerge once the required
checks are green. **An upstream version bump needs `scripts/gen-lock.sh` first** (upstream has no NuGet lockfile; KD-004).
Minor, major and Action bumps wait for review. .NET runtime fixes arrive as DHI ASP.NET Core base digest bumps. The workflows
schedule a rebuild (Mondays 03:00 UTC) and a rescan (Mondays 05:00 UTC) each week; neither has run on schedule yet.

## Differences from the upstream image

- No shell, `curl` or `jq` in the image. **Custom Script connections that use a shebang interpreter cannot run.**
- The in-app updater is disabled (`UpdateMethod=docker`); update by pulling a new image.
- Runs as `99:100` (Unraid `nobody:users`), read-only root filesystem, no capabilities. `/tmp` must be a tmpfs.
- No `HEALTHCHECK`: the app has no probe mode ([known defects](docs/known-defects.md) KD-001). Probe `GET /ping` on 7878.
- Framework-dependent .NET build (upstream's release tarball is self-contained).
- Three prebuilt native binaries (`ffprobe`, `libMono.Unix.so`, `libe_sqlite3.so`) come from NuGet and are outside our build
  boundary ([known defects](docs/known-defects.md) UD-004).

## Licence and source

The packaging in this repository is GPL-3.0 ([LICENSE](LICENSE)), matching upstream.
Upstream [Radarr/Radarr](https://github.com/Radarr/Radarr) is GPL-3.0 (Copyright Team Radarr). This image is a binary
distribution of it, so the GPL-3.0 obligations apply:

- **Corresponding Source.** The exact upstream source of the Radarr code in a given image is the Radarr git tag in the OCI
  label `org.opencontainers.image.version` at the commit in the label `org.opencontainers.image.revision`
  (`https://github.com/Radarr/Radarr/commit/<revision>`). The scripts, Dockerfile and lockfiles used to build the image are this
  repository at the image's tag `<version>-<shortsha>`. This repository and upstream's are public, so the source is offered
  from the same place as the binary (GPL-3.0 section 6(d)).
- **Licence text and notices.** The GPL-3.0 text ships at `/usr/share/doc/radarr/LICENSE`. Bundled NuGet packages' licence
  and `.nuspec` files are under `/usr/share/doc/radarr/third-party/`, and bundled npm packages' licence files and
  `yarn.lock` under `/usr/share/doc/radarr/third-party-frontend/`.
- **ffprobe (LGPL-3.0-or-later)** and its statically linked dav1d (BSD-2-Clause) and glibc (LGPL-2.1-or-later): licence texts and a written source offer are in
  `/usr/share/doc/radarr/notices/` ([notices/ffprobe.md](notices/ffprobe.md)). `ffprobe` is a separate executable that you may replace.
- `/usr/share/doc/radarr/SOURCE` in the image names the upstream commit and this repository.
- ImageSharp is under the Six Labors Split License, which grants Apache-2.0 terms to anyone consuming it "for use in
  software licensed under an Open Source or Source Available license" (text of the licence in the package).
