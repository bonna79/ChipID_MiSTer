#!/bin/sh
# Copy the official ALTCHIP_ID IP source from the Quartus install into rtl/.
# Usage: tools/fetch_altchip_id.sh [quartus_root_dir]
set -e
DEST="$(dirname "$0")/../rtl/altchip_id.v"
[ -f "$DEST" ] && { echo "rtl/altchip_id.v already present"; exit 0; }
ROOT="${1:-${QUARTUS_ROOTDIR:-$(dirname "$(dirname "$(command -v quartus_sh)")")}}"
# QUARTUS_ROOTDIR points to .../quartus; the IP library is in ../ip
for base in "$ROOT/.." "$ROOT" /opt /usr/local; do
  F=$(find "$base" -type f -name altchip_id.v -path '*altchip_id*' 2>/dev/null | head -n 1)
  [ -n "$F" ] && break
done
if [ -z "$F" ]; then
  echo "ERROR: altchip_id.v not found in the Quartus install." >&2
  echo "Slim Docker images may lack ip/altera - use a '-heavy' image." >&2
  exit 1
fi
cp "$F" "$DEST"
echo "Copied $F -> rtl/altchip_id.v"
