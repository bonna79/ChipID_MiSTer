#!/bin/sh
# Copy the official ALTCHIP_ID IP source (plain synthesis version) from the
# Quartus install into rtl/.
# Usage: tools/fetch_altchip_id.sh [quartus_root_dir]
#
# The IP folder also holds simulator copies (mentor/, synopsys/, cadence/,
# aldec/) that are IEEE-1735 encrypted and cannot be synthesised: skip them,
# and reject any candidate containing "pragma protect".
set -e
DEST="$(dirname "$0")/../rtl/altchip_id.v"
[ -f "$DEST" ] && ! grep -q "pragma protect" "$DEST" && { echo "rtl/altchip_id.v already present"; exit 0; }
rm -f "$DEST"

ROOT="${1:-${QUARTUS_ROOTDIR:-$(dirname "$(dirname "$(command -v quartus_sh)")")}}"

LIST=$(for base in "$ROOT/.." "$ROOT" /opt; do
  find "$base" -type f -name altchip_id.v 2>/dev/null
done | sort -u)

echo "Candidates:"
echo "$LIST" | sed 's/^/  /'

F=""
for c in $LIST; do
  case "$c" in
    */mentor/*|*/synopsys/*|*/cadence/*|*/aldec/*) continue ;;
  esac
  grep -q "pragma protect" "$c" && continue
  grep -q "module *altchip_id" "$c" || continue
  F="$c"; break
done

if [ -z "$F" ]; then
  echo "ERROR: no plain (unencrypted) altchip_id.v found in the Quartus install." >&2
  echo "Slim Docker images may lack ip/altera - use a '-heavy' image." >&2
  exit 1
fi
cp "$F" "$DEST"
echo "Copied $F -> rtl/altchip_id.v"
