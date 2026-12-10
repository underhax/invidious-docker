FROM quay.io/invidious/invidious:master@sha256:9136717b847262b9486e1c253233ebb0554633ce59ce80713006934ce78cba19 AS invidious-donor

FROM quay.io/invidious/invidious-companion:latest@sha256:1af9181595a226338ee3133cce04b34af4fd6491de12928496ec4df3067a181a AS companion-donor

FROM golang:1.27.5-alpine3.25@sha256:373193bcdbf03ded14f4fce730caddd5fd877bebf719d7829c50a75589e45c8d AS go-builder

WORKDIR /build

COPY go.mod ./
COPY init/ ./init/
COPY probe/ ./probe/

RUN --mount=from=invidious-donor,source=/invidious,target=/mnt/invidious \
    --mount=from=companion-donor,source=/,target=/mnt/companion \
    mkdir -p /out/invidious/etc/ssl \
             /out/invidious/invidious \
             /out/invidious/var/run/postgresql \
             /out/invidious/var/run/companion \
             /out/invidious/tmp \
             /out/companion/etc/ssl \
             /out/companion/usr \
             /out/companion/var/tmp/youtubei.js \
             /out/companion/tmp \
             /out/usr/local/bin && \
    chmod 0755 /out/invidious/etc /out/invidious/etc/ssl \
               /out/invidious/invidious /out/invidious/var /out/invidious/var/run \
               /out/companion/etc /out/companion/etc/ssl \
               /out/companion/usr /out/usr /out/usr/local /out/usr/local/bin && \
    chmod 0700 /out/invidious/var/run/postgresql \
               /out/invidious/var/run/companion \
               /out/companion/var/tmp/youtubei.js \
               /out/companion/tmp && \
    chmod 1777 /out/invidious/tmp && \
    cp /etc/ssl/certs/ca-certificates.crt /out/invidious/etc/ssl/cert.pem && \
    cp /etc/ssl/certs/ca-certificates.crt /out/companion/etc/ssl/cert.pem && \
    chmod 0444 /out/invidious/etc/ssl/cert.pem \
               /out/companion/etc/ssl/cert.pem && \
    cp -R /mnt/invidious/assets \
          /mnt/invidious/locales \
          /mnt/invidious/config \
          /mnt/invidious/invidious \
          /out/invidious/invidious/ && \
    chmod 0555 /out/invidious/invidious/invidious && \
    cp /mnt/companion/etc/nsswitch.conf /out/companion/etc/nsswitch.conf && \
    chmod 0444 /out/companion/etc/nsswitch.conf && \
    cp -R /mnt/companion/etc/ld.so.conf.d /out/companion/etc/ld.so.conf.d && \
    for libdir in lib lib64; do \
      if [ -d "/mnt/companion/usr/${libdir}" ]; then \
        cp -RL "/mnt/companion/usr/${libdir}" "/out/companion/usr/${libdir}" && \
        ln -s "usr/${libdir}" "/out/companion/${libdir}"; \
      fi; \
    done && \
    CGO_ENABLED=0 go build -ldflags="-s -w" -trimpath -o /out/usr/local/bin/init ./init && \
    CGO_ENABLED=0 go build -ldflags="-s -w" -trimpath -o /out/usr/local/bin/probe ./probe

FROM scratch AS companion

COPY --from=go-builder /out/companion/ /
COPY --from=companion-donor --chmod=0555 /app/invidious_companion /app/invidious_companion
COPY --from=companion-donor --chmod=0444 /app/config/config.example.toml /app/config/config.example.toml
COPY --from=go-builder --chmod=0555 /out/usr/local/bin/init /usr/local/bin/init
COPY --from=go-builder --chmod=0555 /out/usr/local/bin/probe /usr/local/bin/probe

WORKDIR /app

ENTRYPOINT ["/usr/local/bin/init", "/app/invidious_companion"]

FROM scratch AS invidious

COPY --from=go-builder /out/invidious/ /
COPY --from=go-builder --chmod=0555 /out/usr/local/bin/init /usr/local/bin/init
COPY --from=go-builder --chmod=0555 /out/usr/local/bin/probe /usr/local/bin/probe

WORKDIR /invidious

ENTRYPOINT ["/usr/local/bin/init"]
