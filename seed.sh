#!/usr/bin/env bash
# Seed one demo post so judges see a living logbook, not an empty page.
# Run after deploy.sh succeeds. Testnet only.
set -euo pipefail
cd "$(dirname "$0")"

ADDR="g1rsrfd75tm69594270rn7pre7wzw6u9sskyf92u"
PKG="gno.land/r/$ADDR/rondalog"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"

call() {
  local func="$1"; shift
  local args=()
  for a in "$@"; do args+=(-args "$a"); done
  { cat .keys/pass.txt; echo; } | tools/gnokey maketx call \
    -home "$PWD/.keys" \
    -pkgpath "$PKG" -func "$func" "${args[@]}" \
    -gas-fee 10000ugnot -gas-wanted 10000000 \
    -broadcast \
    -chainid onyx-1 -remote "$REMOTE" \
    -insecure-password-stdin \
    rondalog
  sleep 3
}

call CreatePost "Kos Melati" "Bekasi, Gate 2" "Dimas"
call CheckIn "1" "On duty, gate locked, all quiet"
call Report "1" "2" "Knocking from locked room 7 at 02.47"
call Resolve "2" "Checked with owner, all clear"
call Handover "1" "Keys in drawer, room 7 quiet since 03.10"

echo "Seeded. Page: https://onyx.testnets.gno.land/r/$ADDR/rondalog"
