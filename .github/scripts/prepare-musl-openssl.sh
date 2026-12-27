#!/usr/bin/env bash
# Build a static musl OpenSSL into $PREFIX. Pass --no-asm for the compatibility build.
set -euo pipefail

PREFIX="${1:?prefix directory required}"
shift
NO_ASM=0
if [[ "${1:-}" == "--no-asm" ]]; then
  NO_ASM=1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
IMAGE="ghcr.io/cross-rs/x86_64-unknown-linux-musl:main"

docker pull "${IMAGE}" >/dev/null

# Resolve the vendored OpenSSL sources from the same openssl-src crate the lockfile uses.
SRC_DIR=""
for cargo_home in "${CARGO_HOME:-}" "${HOME}/.cargo" /usr/local/cargo; do
  if [[ -n "${cargo_home}" && -d "${cargo_home}/registry/src" ]]; then
    SRC_DIR="$(find "${cargo_home}/registry/src" -maxdepth 2 -type d -name 'openssl-src-*' | head -n 1)"
    if [[ -n "${SRC_DIR}" ]]; then
      break
    fi
  fi
done
if [[ -z "${SRC_DIR}" ]]; then
  echo "openssl-src sources not found; run cargo fetch first" >&2
  exit 1
fi

WORKDIR="$(mktemp -d)"
cleanup() { rm -rf "${WORKDIR}" || sudo rm -rf "${WORKDIR}"; }
trap cleanup EXIT

docker run --rm \
  -v "${SRC_DIR}/openssl:/src:ro" \
  -v "${WORKDIR}:/work" \
  -v "${PREFIX}:/out" \
  -w /work \
  "${IMAGE}" \
  bash -lc "
    set -euo pipefail
    cp -a /src/. /work/
    args=(linux-x86_64 no-shared no-dso no-tests --prefix=/out --openssldir=/out/ssl)
    if [[ '${NO_ASM}' == '1' ]]; then
      args=(linux-x86_64 no-asm no-shared no-dso no-tests --prefix=/out --openssldir=/out/ssl)
    fi
    ./Configure \"\${args[@]}\"
    make -j\"\$(nproc)\"
    make install_sw
  "

# openssl-sys looks for libraries in lib/ by default; this image installs into lib64/.
if [[ -d "${PREFIX}/lib64" && ! -e "${PREFIX}/lib" ]]; then
  ln -s lib64 "${PREFIX}/lib"
fi
