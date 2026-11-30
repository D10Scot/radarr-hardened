#!/usr/bin/env bash
# Extra probes beyond /ping (STANDARD 9.3). Runs in the smoke job with IMAGE, CONTAINER and PORTS set, no secrets.
set -euo pipefail
: "${CONTAINER:?}"
# 1. the React UI built in the ui stage is shipped and served (webpack output, not just the API)
body=$(curl -fsSL --max-time 20 http://127.0.0.1:7878/) || { echo "smoke.sh: GET / failed (the built UI is missing or not served)" >&2; exit 1; }
grep -qi '<html' <<<"${body}" || { echo "smoke.sh: GET / did not return the UI html" >&2; exit 1; }
# 2. the bundled ffprobe (a native binary from NuGet) runs under --read-only, cap-drop ALL and uid 99:100
out=$(docker exec "${CONTAINER}" /app/radarr/bin/ffprobe -version 2>&1 | head -1 || true)
grep -q '^ffprobe version' <<<"${out}" || { echo "smoke.sh: ffprobe did not run: ${out}" >&2; exit 1; }
echo "smoke.sh: UI served, ffprobe runs"
