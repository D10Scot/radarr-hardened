# ffprobe (bundled binary)

`/app/radarr/bin/ffprobe` is a statically linked FFmpeg `ffprobe`, version 9.1, delivered inside the NuGet package
`Openur.FFprobeStatic 9.1.0.534` (pinned by hash in `locks/`). Radarr runs it as a child process to read media file
information.

- **Licence:** GNU Lesser General Public License, version 3 or later. The binary reports
  "LGPL version 3 or later", and its embedded configure line has `--enable-version3` and neither `--enable-gpl` nor
  `--enable-nonfree` (read from the strings of the `linux-x64` binary). The licence text is
  [LGPL-3.0.txt](LGPL-3.0.txt) and, because LGPL-3.0 supplements GPL-3.0, the GPL text is in
  `/usr/share/doc/radarr/LICENSE`.
- **Statically linked library:** dav1d (AV1 decoder), BSD-2-Clause, see [dav1d-COPYING.txt](dav1d-COPYING.txt). That text
  is dav1d's current `COPYING`. The Openur build recipe sets dav1d 1.5.5.
- **Statically linked C library:** glibc, LGPL-2.1-or-later, see [LGPL-2.1.txt](LGPL-2.1.txt). The build recipe links
  with `-static` in a Debian 13 builder image (`.docker/linux/Dockerfile`, `platforms/linux/build.sh`). The builder is
  published under an unpinned tag, so the exact glibc package version is not known; Debian 13 ships glibc 2.41.
- **Corresponding source (written offer):**
  - FFmpeg: the `n9.1` tag, <https://github.com/FFmpeg/FFmpeg/tree/n9.1>, with the `patches/v9.1_*.patch` files of the
    build recipe.
  - Build recipe: `Openur/ffprobe-static-build` at the commit named in the NuGet package,
    <https://github.com/Openur/ffprobe-static-build/tree/1c1daed5370c87bf1819192fdba765c5c788e8cc>.
  - glibc: Debian's source package for Debian 13, <https://sources.debian.org/src/glibc/>.

  D10Scot does not modify the `ffprobe` binary. To obtain this source from us instead, open an issue at
  <https://github.com/D10Scot/radarr-hardened/issues>; we will provide it for at least three years from the date the
  image was published. You may replace `ffprobe` with your own build of the same source, relinked against a modified
  library if you wish, as LGPL-3.0 section 4 and LGPL-2.1 section 6 permit: mount your binary over
  `/app/radarr/bin/ffprobe`.
