# The build results are only copied in (docs/deploy.md §3):
#   dart compile exe --target-os linux --target-arch x64 server/bin/<name>.dart \
#     -o server/build/image/<name>          (server and admin)
#   cd app && flutter build web --release --no-web-resources-cdn
FROM debian:trixie-20261123-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS infisical

# Newer versions need a newer Infisical server.
ADD --checksum=sha256:9dacf87265ba2fe31ef3885379d9470c50c8961aee2d95078c3f6f5c9738a92d \
  https://github.com/Infisical/cli/releases/download/v0.43.98/cli_0.43.98_linux_amd64.tar.gz /cli.tar.gz
RUN tar --no-same-owner -xzf /cli.tar.gz -C /usr/local/bin infisical

FROM debian:trixie-20261123-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

RUN apt-get update \
  && apt-get upgrade -y \
  && apt-get install -y --no-install-recommends ca-certificates \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --system --uid 10001 vektor

COPY --from=infisical /usr/local/bin/infisical /usr/local/bin/infisical
COPY --chmod=755 server/image/vektor-admin /usr/local/bin/vektor-admin
COPY --chmod=755 server/image/entrypoint.sh server/image/with_secrets.sh /app/
COPY --chmod=755 server/build/image/server server/build/image/admin /app/bin/
COPY server/migrations/ /app/migrations/
COPY app/build/web/ /app/web/

USER vektor
STOPSIGNAL SIGTERM
ENTRYPOINT ["/app/entrypoint.sh"]
