#!/usr/bin/env bash
# Deploy RondaLog to the Onyx testnet. Run AFTER the faucet funds the
# deployer address. Testnet only. No real funds.
set -euo pipefail
cd "$(dirname "$0")"

ADDR="g1rsrfd75tm69594270rn7pre7wzw6u9sskyf92u"
PKG="gno.land/r/$ADDR/rondalog"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"

echo "Balance check for $ADDR"
tools/gnokey query "bank/balances/$ADDR" -remote "$REMOTE"

echo "Deploying $PKG"
# Password is read from .keys/pass.txt (testnet burner key only).
{ cat .keys/pass.txt; echo; } | tools/gnokey maketx addpkg \
  -home "$PWD/.keys" \
  -pkgpath "$PKG" \
  -pkgdir rondalog \
  -gas-fee 1000000ugnot -gas-wanted 100000000 \
  -max-deposit 50000000ugnot \
  -broadcast \
  -chainid onyx-1 -remote "$REMOTE" \
  -insecure-password-stdin \
  rondalog

echo "Live page: https://onyx.testnets.gno.land/r/$ADDR/rondalog"
echo "Next: bash seed.sh"
