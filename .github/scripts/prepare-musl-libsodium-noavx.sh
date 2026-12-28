#!/usr/bin/env bash
# Build static musl libsodium without AVX/AVX2/AVX-512 implementations.
set -euo pipefail

PREFIX="${1:?prefix directory required}"
IMAGE="ghcr.io/cross-rs/x86_64-unknown-linux-musl:main"

docker pull "${IMAGE}" >/dev/null

SRC_DIR=""
CRATE_FILE=""
for cargo_home in "${CARGO_HOME:-}" "${HOME}/.cargo" /usr/local/cargo; do
  if [[ -n "${cargo_home}" && -d "${cargo_home}/registry/src" ]]; then
    SRC_DIR="$(find "${cargo_home}/registry/src" -maxdepth 2 -type d -name 'libsodium-sys-*' | head -n 1)"
    if [[ -n "${SRC_DIR}" ]]; then
      break
    fi
  fi
  if [[ -z "${CRATE_FILE}" && -n "${cargo_home}" && -d "${cargo_home}/registry/cache" ]]; then
    CRATE_FILE="$(find "${cargo_home}/registry/cache" -name 'libsodium-sys-*.crate' | head -n 1)"
  fi
done
if [[ -z "${SRC_DIR}" && -n "${CRATE_FILE}" ]]; then
  EXTRACT_DIR="$(mktemp -d)"
  tar -C "${EXTRACT_DIR}" -xzf "${CRATE_FILE}"
  SRC_DIR="$(find "${EXTRACT_DIR}" -maxdepth 1 -type d -name 'libsodium-sys-*' | head -n 1)"
fi
if [[ -z "${SRC_DIR}" || ! -d "${SRC_DIR}/libsodium" ]]; then
  echo "libsodium-sys sources not found; run cargo fetch first" >&2
  exit 1
fi

WORKDIR="$(mktemp -d)"
cleanup() { rm -rf "${WORKDIR}" || sudo rm -rf "${WORKDIR}"; }
trap cleanup EXIT

docker run --rm \
  -v "${SRC_DIR}/libsodium:/src:ro" \
  -v "${WORKDIR}:/work" \
  -v "${PREFIX}:/out" \
  -w /work \
  "${IMAGE}" \
  bash -lc '
    set -euo pipefail
    cp -a /src/. /work/
    export CC=x86_64-unknown-linux-musl-gcc
    ./configure --host=x86_64-unknown-linux-musl --disable-asm --disable-pie --enable-shared=no --prefix=/out
    find . -name Makefile -exec sed -i "s/-DHAVE_AVXINTRIN_H=1//g; s/-DHAVE_AVX2INTRIN_H=1//g; s/-DHAVE_AVX512FINTRIN_H=1//g" {} +
    make -j"$(nproc)"
    make install
  '
