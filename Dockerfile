# The build results are only copied in (docs/deploy.md §3):
#   dart compile exe --target-os linux --target-arch x64 server/bin/<name>.dart \
#     -o server/build/image/<name>          (server and admin)
#   tool/build_parse_worker.sh
#   cd app && flutter build web --release --no-web-resources-cdn
FROM debian:trixie-20261123-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS infisical

# Needs an Infisical server from v0.150.0.
ADD --checksum=sha256:375dc2128b547196cddd5559f3d44bf6de9a1f61ec351bd32e96c898eafba440 \
  https://github.com/Infisical/cli/releases/download/v0.46.1/cli_0.46.1_linux_amd64.tar.gz /cli.tar.gz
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
