#!/usr/bin/env bash
# Compile ring assembly through the AVX rewriter, then invoke the musl compiler.
set -euo pipefail

REAL_CC="${MUSL_CC_REAL:-x86_64-unknown-linux-musl-gcc}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REWRITER="${SCRIPT_DIR}/rewrite-ring-avx-asm.pl"

args=()
temps=()
cleanup() {
  if ((${#temps[@]})); then
    rm -f "${temps[@]}"
  fi
}
trap cleanup EXIT

for arg in "$@"; do
  if [[ "${arg}" == *.S ]]; then
    tmp="$(mktemp --suffix=.S)"
    temps+=("${tmp}")
    perl "${REWRITER}" "${arg}" "${tmp}"
    args+=("${tmp}")
  else
    args+=("${arg}")
  fi
done

exec "${REAL_CC}" "${args[@]}"
