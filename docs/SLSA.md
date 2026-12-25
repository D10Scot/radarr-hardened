# SLSA statement

- **Mode:** S (source build). Upstream Radarr is public GPL-3.0 source whose toolchain DHI ships exactly (SDK 10.0.405 equals
  upstream's `global.json`; Node 24 is the version upstream CI uses). DHI has no radarr image (Mode W impossible). Mode R
  would repackage unsigned tarballs that embed a self-contained .NET runtime DHI cannot patch, which is strictly weaker.
- **SLSA claim:** Designed for L3, not observed: the published image's signature, provenance and SBOMs verify, but claiming L3 is the repository owner's decision, not yet made.
  What has been verified is listed below.
- **Verified on the first published image** (2026-12-25, `ghcr.io/d10scot/radarr@sha256:2f92169f974e4c328ee68b3b6a3219f377d8b6fcbb31b2873ab02a5f9c66d1e3`,
  build run [51797127411](https://github.com/D10Scot/radarr-hardened/actions/runs/51797127411)):
  - cosign signature on the index;
  - SLSA provenance on the index: signer `D10Scot/hardened-images/.github/workflows/publish-image.yml` at
    `d51fee34dd3a6a018070d9a54e611533af68d0ba`, source ref `refs/heads/main`, source digest
    `20ac0a6d854b2826d9bc9a8bb44d34226f759044`, GitHub-hosted runner;
  - SPDX SBOM attestations on the amd64 and arm64 manifests;
  - anonymous pull.
- **Upstream assurance:** DHI base images (`dotnet` SDK, `node` dev, `aspnetcore` runtime) are checked on every build against their
  SLSA Build L3 provenance and verification summary (see the `verify-bases` job summary). The upstream project is pinned by
  commit (`APP_COMMIT`; the build fails if tag `APP_VERSION` stops resolving to it, or if the commit is not on upstream
  `master`). Upstream signs neither tags nor commits, publishes no checksum file or GitHub attestation for its release
  assets, and builds on Azure Pipelines: upstream source integrity is "pinned commit" only, and upstream makes no SLSA claim.
  NuGet packages install from our committed `locks/` with `--locked-mode` (content hashes), and npm packages from upstream's
  `yarn.lock` (integrity hashes); both are build-time trust, not SLSA claims.
- **What is outside our build boundary:** three prebuilt native binaries arrive inside NuGet packages and are only
  hash-pinned, not built by us: `ffprobe` (`Openur.FFprobeStatic`), `libMono.Unix.so` (`Openur.Mono.Unix`) and
  `libe_sqlite3.so` (`SourceGear.sqlite3`). See known-defects UD-004. The L3 claim covers our build of the source and the image
  assembly, not those binaries' own provenance.
- **Why not a higher mode:** Mode S is the highest.
- **Deviations:** see [known-defects.md](known-defects.md).

Signing and attestation happen only inside `D10Scot/hardened-images/.github/workflows/publish-image.yml`,
on GitHub-hosted runners, keyless via GitHub OIDC. This repository can influence the build only
through the declared inputs of that workflow.
