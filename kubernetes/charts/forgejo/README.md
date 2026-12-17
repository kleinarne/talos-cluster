# forgejo (custom, TC-pattern)

Custom chart for the v5 cluster, modeled structurally on the TrueCharts
gitea chart (charts/stable/gitea), adapted for Forgejo. Published to the
Garage OCI registry by the publish-charts pipeline and consumed via
kubernetes/repositories/oci/forgejo.yaml, like every other OCI chart in
this repo. Do NOT vendor dependencies here: the pipeline runs
`helm dep build` before packaging, and it bumps the chart patch version
on every change so tags stay immutable.

## Deviations from the TC gitea chart (all deliberate, see migration notes)

- Image and CLI: `code.forgejo.org/forgejo/forgejo:<tag>-rootless`, scripts
  call the `forgejo` CLI. Container env keeps the `GITEA_*` naming: forgejo
  images honor them for compatibility and the rootless entrypoint expects
  them.
- Defaults to sqlite3 (`PATH = /data/forgejo.db`, the forgejo rootless
  default) and memory cache/session. Postgres/memcached dependencies remain
  available (`dependencies.postgresql/.memcached`) but are disabled.
- `configSecrets` renders SECRET_KEY / INTERNAL_TOKEN / LFS_JWT_SECRET /
  oauth2 JWT_SECRET verbatim into app.ini. The TC gitea chart does not manage
  these; we must, because a restore from v4 requires stable values
  (rotating them locks DB-encrypted data, LFS, and oauth2 tokens).
- `admin.existingSecret` is the primary admin mechanism; the secret must
  contain `GITEA_ADMIN_USERNAME` / `GITEA_ADMIN_PASSWORD` and is consumed
  by the 2-configure-forgejo init container. `passwordMode: keepUpdated`
  re-syncs the password every boot.

## Verification on first apply

- init containers complete (forgejo image ships bash/nc; scripts come from
  the chart secret mounted at /usr/sbin)
- app.ini at /data/gitea/conf/app.ini contains the four stable secrets
- `forgejo doctor check` clean after restore

## Open items

- External SSH access: envoy TCPRoute on envoy-external for port 22.
- Broker in-cluster TLS path: internal route for the git. hostname on
  envoy-internal (replaces v4's internal-ingress hairpin workaround).
