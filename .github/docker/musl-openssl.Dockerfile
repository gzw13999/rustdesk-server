# Used by Cross.toml so the upstream build.yaml can stay unchanged.
# CROSS_BASE_IMAGE is the default cross image for the target being built.
ARG CROSS_BASE_IMAGE
FROM $CROSS_BASE_IMAGE
COPY .github/scripts/cross-musl-openssl-prebuild.sh /tmp/cross-musl-openssl-prebuild.sh
RUN bash /tmp/cross-musl-openssl-prebuild.sh
# cross 0.2.5 passes `-e OPENSSL_DIR` for every Cross.toml passthrough entry.
# When the host variable is unset, Docker clears the image value. pkg-config
# still finds this musl OpenSSL, and a host OPENSSL_DIR from build-linux wins.
ENV OPENSSL_DIR=/opt/openssl-musl \
    OPENSSL_LIB_DIR=/opt/openssl-musl/lib \
    OPENSSL_INCLUDE_DIR=/opt/openssl-musl/include \
    OPENSSL_STATIC=1 \
    PKG_CONFIG_PATH=/opt/openssl-musl/lib/pkgconfig
