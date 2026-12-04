# Crane Cloud (Uganda) node — Xray VLESS+WS
# Multi-stage: official Xray image has no shell, so copy the binary into Alpine.
FROM ghcr.io/xtls/xray-core:latest AS official

FROM alpine:3.20
RUN apk add --no-cache ca-certificates tzdata
COPY --from=official /usr/local/bin/xray /usr/local/bin/xray
COPY --from=official /usr/local/share/xray/ /usr/local/share/xray/
COPY config.json /etc/xray/config.json
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh /usr/local/bin/xray
EXPOSE 8080
ENTRYPOINT ["/entrypoint.sh"]
