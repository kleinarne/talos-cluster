# forgejo (custom, TC-pattern)

Custom chart for the v5 cluster, modeled structurally on the TrueCharts
gitea chart (charts/stable/gitea), adapted for Forgejo per the decision
recorded in the v5 migration: all charts follow TrueCharts chart
development guidelines.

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

## Build requirement (important)

The chart depends on the TC `common` library. Flux does not resolve chart
dependencies for GitRepository-sourced charts, so the dependency must be
vendored before Flux can render it:

    helm dep build kubernetes/charts/forgejo

and the resulting `kubernetes/charts/forgejo/charts/common-32.15.0.tgz`
committed. Re-run after bumping the dependency version in Chart.yaml.

## Verification on first apply

- init containers complete (forgejo image ships bash/nc; scripts come from
  the chart secret mounted at /usr/sbin)
- app.ini at /data/gitea/conf/app.ini contains the four stable secrets
- `forgejo doctor check` clean after restore
