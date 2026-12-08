# One container, several WireGuard tunnels: Alpine + the official wireproxy binary.
# Build it on the Docker host (docker compose build).
FROM ghcr.io/windtf/wireproxy:latest AS wp
FROM alpine:3.21
RUN apk add --no-cache curl ca-certificates tini tor
COPY --from=wp /usr/bin/wireproxy /usr/bin/wireproxy
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && adduser -D -H -u 10001 egress
USER egress
ENTRYPOINT ["/sbin/tini", "--", "/entrypoint.sh"]
