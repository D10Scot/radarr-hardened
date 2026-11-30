# ffprobe (bundled binary)

`/app/radarr/bin/ffprobe` is a statically linked FFmpeg `ffprobe`, version 9.0.2, delivered inside the NuGet package
`Openur.FFprobeStatic 9.0.2.508` (pinned by hash in `locks/`). Radarr runs it as a child process to read media file
information.

- **Licence:** GNU Lesser General Public License, version 3 or later. This was observed from the binary itself
  (`ffprobe -L`), and its configure line has `--enable-version3` and neither `--enable-gpl` nor `--enable-nonfree`
  (`ffprobe -version`). The licence text is [LGPL-3.0.txt](LGPL-3.0.txt) and, because LGPL-3.0 supplements GPL-3.0,
  the GPL text is in `/usr/share/doc/radarr/LICENSE`.
- **Statically linked library:** dav1d (AV1 decoder), BSD-2-Clause, see [dav1d-COPYING.txt](dav1d-COPYING.txt). That text
  is dav1d's current `COPYING`; the exact dav1d version the Openur build linked is not published.
- **Corresponding source (written offer):** the FFmpeg source for this binary is the FFmpeg `n9.0.2` tag,
  <https://github.com/FFmpeg/FFmpeg/tree/n9.0.2> (FFmpeg source tarballs and git are public). The build recipe is the
  `Openur/ffprobe-static-build` repository, <https://github.com/Openur/ffprobe-static-build>. The image is not
  modified by D10Scot. To obtain the source from us instead, open an issue at
  <https://github.com/D10Scot/radarr-hardened/issues>; we will provide it for at least three years from the date the
  image was published. You may replace `ffprobe` with your own build of the same source, as LGPL-3.0 section 4 permits:
  mount your binary over `/app/radarr/bin/ffprobe`.
