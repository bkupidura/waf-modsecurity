# GeoIP DB fetch
FROM curlimages/curl:8.11.1 AS geoip
RUN curl -fsSL 'https://github.com/P3TERX/GeoLite.mmdb/releases/latest/download/GeoLite2-Country.mmdb' \
        -o /tmp/GeoLite2-Country.mmdb

# xcaddy build
FROM caddy:2-builder AS builder
ENV CGO_ENABLED=0 GOFLAGS=-trimpath
RUN xcaddy build \
      --with github.com/corazawaf/coraza-caddy/v2 \
      --with github.com/mholt/caddy-ratelimit@5625512f24f6f59d6f64fb3aafe5eecff0b286db \
      --with github.com/davidscarth/caddy-geoip@v1.2.0

# record component versions
RUN <<'EOF'
set -eu
info="$(go version -m /usr/bin/caddy)"
ver() { echo "$info" | awk -v m="$1" '($1=="mod"||$1=="dep"){p=$2;sub(/\/v[0-9]+$/,"",p);if(p==m){print $3;exit}}'; }
mkdir -p /out/etc/caddy-waf
cat > /out/etc/caddy-waf/versions.json <<JSON
{
  "built_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "go": "$(go env GOVERSION)",
  "caddy": "$(ver github.com/caddyserver/caddy)",
  "coraza_caddy": "$(ver github.com/corazawaf/coraza-caddy)",
  "coraza": "$(ver github.com/corazawaf/coraza)",
  "owasp_crs": "$(ver github.com/corazawaf/coraza-coreruleset)",
  "caddy_ratelimit": "$(ver github.com/mholt/caddy-ratelimit)",
  "caddy_geoip": "$(ver github.com/davidscarth/caddy-geoip)",
}
JSON
cat /out/etc/caddy-waf/versions.json
EOF

# prepare distroless
FROM gcr.io/distroless/static-debian12:nonroot AS serve
LABEL org.opencontainers.image.authors="Bartosz Kupidura <bartosz@spof.pl>"
COPY --from=builder /usr/bin/caddy             /usr/bin/caddy
COPY --from=builder /out/etc/caddy-waf/         /etc/caddy-waf/
COPY --from=geoip   /tmp/GeoLite2-Country.mmdb  /usr/share/GeoIP/GeoLite2-Country.mmdb

ENTRYPOINT ["/usr/bin/caddy", "run", "--config", "/etc/caddy/caddy.json"]
