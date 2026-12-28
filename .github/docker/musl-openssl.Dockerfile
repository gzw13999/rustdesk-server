# Used by Cross.toml so the upstream build.yaml can stay unchanged.
# CROSS_BASE_IMAGE is the default cross image for the target being built.
ARG CROSS_BASE_IMAGE
FROM $CROSS_BASE_IMAGE
COPY .github/scripts/cross-musl-openssl-prebuild.sh /tmp/cross-musl-openssl-prebuild.sh
RUN bash /tmp/cross-musl-openssl-prebuild.sh
# Do not set a global OPENSSL_DIR. hbbs build.rs links OpenSSL for the host
# gnu target, and a musl library from another architecture cannot be linked
# into that host binary. The pkg-config wrapper installed above exposes the
# musl OpenSSL only when TARGET is a musl triple. Target-specific
# OPENSSL_STATIC keeps the musl link static without forcing the host build
# onto a static distro library.
ENV X86_64_UNKNOWN_LINUX_MUSL_OPENSSL_STATIC=1 \
    AARCH64_UNKNOWN_LINUX_MUSL_OPENSSL_STATIC=1 \
    ARMV7_UNKNOWN_LINUX_MUSLEABIHF_OPENSSL_STATIC=1 \
    I686_UNKNOWN_LINUX_MUSL_OPENSSL_STATIC=1
