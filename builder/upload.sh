#!/usr/bin/env bash
# Sends what builder/build.sh made to your PS4 over GoldHEN's FTP server (Settings > GoldHEN > Enable FTP Server).
#   builder/upload.sh --host <PS4 address> [--port 2121] [--work ~/ssbu-ps4-work] [--pkg-only | --data-only]
# The game data goes to /data/SSBU (about 23 GB the first time; files already there at the same size are skipped,
# so an interrupted upload carries on), the package to /data/pkg. Close SSBU on the console first.
# From WSL, use the Windows side instead if files do not arrive (docs/BUILDING.md): the upload is plain FTP,
# FileZilla does the same job.
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
HOST="" PORT=2121 WORK="${SSBU_WORK:-$HOME/ssbu-ps4-work}" WHAT=all
while [ $# -gt 0 ]; do
    case "$1" in
        --host) HOST="$2"; shift 2 ;;
        --port) PORT="$2"; shift 2 ;;
        --work) WORK="$2"; shift 2 ;;
        --pkg-only) WHAT=pkg; shift ;;
        --data-only) WHAT=data; shift ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done
[ -n "$HOST" ] || { echo "--host <your PS4's address> is needed" >&2; exit 2; }
OUT="$WORK/out"
if [ "$WHAT" != pkg ]; then
    [ -d "$OUT/data/SSBU" ] || { echo "no $OUT/data/SSBU: run builder/build.sh first" >&2; exit 1; }
    python3 "$REPO/scripts/upload-data.py" "$OUT/data/SSBU" --host "$HOST" --port "$PORT" --dest /data/SSBU
fi
if [ "$WHAT" != data ]; then
    PKG="$(ls -t "$OUT"/SSBU-v*.pkg 2>/dev/null | head -1)"
    [ -n "$PKG" ] || { echo "no package in $OUT" >&2; exit 1; }
    curl -sS --ftp-create-dirs -T "$PKG" "ftp://$HOST:$PORT/data/pkg/$(basename "$PKG")"
    echo "sent $(basename "$PKG") to /data/pkg: install it with GoldHEN's Package Installer"
fi
