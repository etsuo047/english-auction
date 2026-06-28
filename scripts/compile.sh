#!/usr/bin/env bash
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")"/.. && pwd)"
SOLC="${SOLC:-solc}"
OUT="$ROOT/build"

if ! command -v "$SOLC" >/dev/null 2>&1; then
  printf '%s\n' 'solc not found; install solc 0.8.20 or newer' >&2
  exit 1
fi

mkdir -p "$OUT"
"$SOLC" --version
"$SOLC" --bin --abi "$ROOT/EnglishAuction.sol" -o "$OUT" --overwrite
printf 'wrote artifacts to %s\n' "$OUT"
