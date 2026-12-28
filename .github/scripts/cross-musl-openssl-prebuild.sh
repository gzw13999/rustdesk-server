#!/usr/bin/env bash
# Install host OpenSSL for build scripts, then a static musl OpenSSL for the target.
# The upstream musl images ship neither library.
set -euo pipefail

PREFIX="${OPENSSL_MUSL_PREFIX:-/opt/openssl-musl}"
OPENSSL_VERSION="3.5.10"
OPENSSL_SHA256="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03"
OPENSSL_URL="https://www.openssl.org/source/openssl-${OPENSSL_VERSION}.tar.gz"

find_musl_cc() {
  local candidate
  for candidate in "$@"; do
    if command -v "${candidate}" >/dev/null; then
      printf '%s\n' "${candidate}"
      return 0
    fi
  done
  return 1
}

# cross 0.2.5 images use the linux-musl names. Newer :main images use the
# full Rust target triple in the compiler name.
if MUSL_CC="$(find_musl_cc x86_64-linux-musl-gcc x86_64-unknown-linux-musl-gcc)"; then
  OPENSSL_TARGET="linux-x86_64"
elif MUSL_CC="$(find_musl_cc aarch64-linux-musl-gcc aarch64-unknown-linux-musl-gcc)"; then
  OPENSSL_TARGET="linux-aarch64"
elif MUSL_CC="$(find_musl_cc arm-linux-musleabihf-gcc armv7-unknown-linux-musleabihf-gcc arm-unknown-linux-musleabihf-gcc)"; then
  OPENSSL_TARGET="linux-armv4"
elif MUSL_CC="$(find_musl_cc i686-linux-musl-gcc i686-unknown-linux-musl-gcc)"; then
  OPENSSL_TARGET="linux-x86"
else
  echo "musl compiler not found" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install --assume-yes --no-install-recommends libssl-dev pkg-config perl make ca-certificates curl

REAL_PKG_CONFIG="$(command -v pkg-config)"
cat > /usr/local/bin/pkg-config <<EOF
#!/bin/sh
# Host build scripts compile for x86_64-unknown-linux-gnu and must keep using
# the distro OpenSSL. Only musl target builds should see the static library in
# ${PREFIX}. A caller that already set OPENSSL_DIR, such as build-linux, does
# not need this wrapper.
case "\${TARGET:-}" in
  x86_64-unknown-linux-musl|aarch64-unknown-linux-musl|armv7-unknown-linux-musleabihf|i686-unknown-linux-musl)
    export PKG_CONFIG_PATH="${PREFIX}/lib/pkgconfig:${PREFIX}/lib64/pkgconfig\${PKG_CONFIG_PATH:+:\${PKG_CONFIG_PATH}}"
    ;;
esac
exec "${REAL_PKG_CONFIG}" "\$@"
EOF
chmod +x /usr/local/bin/pkg-config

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
