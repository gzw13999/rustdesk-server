#!/usr/bin/env bash
# Build a static musl OpenSSL into $PREFIX. Pass --no-asm for the compatibility build.
set -euo pipefail

PREFIX="${1:?prefix directory required}"
shift
NO_ASM=0
if [[ "${1:-}" == "--no-asm" ]]; then
  NO_ASM=1
fi

IMAGE="ghcr.io/cross-rs/x86_64-unknown-linux-musl:main"
OPENSSL_VERSION="3.5.10"
OPENSSL_SHA256="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03"
OPENSSL_URL="https://www.openssl.org/source/openssl-${OPENSSL_VERSION}.tar.gz"

docker pull "${IMAGE}" >/dev/null

find_openssl_src() {
  local cargo_home
  for cargo_home in "${CARGO_HOME:-}" "${HOME}/.cargo" /usr/local/cargo; do
    if [[ -n "${cargo_home}" && -d "${cargo_home}/registry/src" ]]; then
      find "${cargo_home}/registry/src" -maxdepth 2 -type d -name 'openssl-src-*' | head -n 1
      return 0
    fi
  done
}

SRC_DIR=""
OPENSSL_SRC="$(find_openssl_src || true)"
WORKDIR="$(mktemp -d)"
cleanup() { rm -rf "${WORKDIR}" || sudo rm -rf "${WORKDIR}"; }
trap cleanup EXIT

if [[ -n "${OPENSSL_SRC}" && -d "${OPENSSL_SRC}/openssl" ]]; then
  SRC_DIR="${OPENSSL_SRC}/openssl"
else
  # cargo fetch only extracts crates in the lockfile. openssl-src is pulled in
  # solely by openssl-sys/vendored, which this project does not enable.
  echo "Downloading OpenSSL ${OPENSSL_VERSION} sources"
  curl -fsSL "${OPENSSL_URL}" -o "${WORKDIR}/openssl.tar.gz"
  echo "${OPENSSL_SHA256}  ${WORKDIR}/openssl.tar.gz" | sha256sum -c -
  tar -C "${WORKDIR}" -xzf "${WORKDIR}/openssl.tar.gz"
  SRC_DIR="${WORKDIR}/openssl-${OPENSSL_VERSION}"
fi

docker run --rm \
  -v "${SRC_DIR}:/src:ro" \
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
