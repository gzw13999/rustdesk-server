#!/usr/bin/env bash
# Install host OpenSSL for build scripts, then a static musl OpenSSL for the target.
# The upstream musl images ship neither library.
set -euo pipefail

PREFIX="${OPENSSL_MUSL_PREFIX:-/opt/openssl-musl}"
OPENSSL_VERSION="3.5.10"
OPENSSL_SHA256="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03"
OPENSSL_URL="https://www.openssl.org/source/openssl-${OPENSSL_VERSION}.tar.gz"

if command -v x86_64-linux-musl-gcc >/dev/null; then
  MUSL_CC="x86_64-linux-musl-gcc"
  OPENSSL_TARGET="linux-x86_64"
elif command -v aarch64-linux-musl-gcc >/dev/null; then
  MUSL_CC="aarch64-linux-musl-gcc"
  OPENSSL_TARGET="linux-aarch64"
elif command -v arm-linux-musleabihf-gcc >/dev/null; then
  MUSL_CC="arm-linux-musleabihf-gcc"
  OPENSSL_TARGET="linux-armv4"
elif command -v i686-linux-musl-gcc >/dev/null; then
  MUSL_CC="i686-linux-musl-gcc"
  OPENSSL_TARGET="linux-x86"
else
  echo "musl compiler not found" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install --assume-yes --no-install-recommends libssl-dev pkg-config perl make ca-certificates curl

WORKDIR="$(mktemp -d)"
trap 'rm -rf "${WORKDIR}"' EXIT

curl -fsSL "${OPENSSL_URL}" -o "${WORKDIR}/openssl.tar.gz"
echo "${OPENSSL_SHA256}  ${WORKDIR}/openssl.tar.gz" | sha256sum -c -
tar -C "${WORKDIR}" -xzf "${WORKDIR}/openssl.tar.gz"

cd "${WORKDIR}/openssl-${OPENSSL_VERSION}"
CC="${MUSL_CC}" ./Configure "${OPENSSL_TARGET}" no-shared no-dso no-tests --prefix="${PREFIX}" --openssldir="${PREFIX}/ssl"
make -j"$(nproc)"
make install_sw

if [[ -d "${PREFIX}/lib64" && ! -e "${PREFIX}/lib" ]]; then
  ln -s lib64 "${PREFIX}/lib"
fi

test -f "${PREFIX}/include/openssl/ssl.h"
test -f "${PREFIX}/lib/libssl.a" -o -f "${PREFIX}/lib64/libssl.a"
