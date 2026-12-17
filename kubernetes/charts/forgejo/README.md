# forgejo (TrueCharts gitea-chart parity)

Forgejo chart for the v5 cluster, kept byte-close to the TrueCharts
gitea chart (charts/stable/gitea, common-2026 / common 32.x). The goal
is that anything TrueCharts does to their charts (common migrations,
automated tooling, schema changes) applies to this chart the same way,
and that the chart would be accepted upstream if submitted.

## Design

- Structurally identical to the TC gitea chart: common dependency from
  oci://oci.trueforge.org/truecharts, postgres + memcached enabled by
  default, metrics ServiceMonitor enabled, admin credentials rendered
  through the forgejo-env configmap, chartContext-based route handling.
- Only forgejo-necessary renames: `forgejo` CLI in the init scripts,
  forgejo image, `2-configure-forgejo` container, `forgejo.*` defines.
- No chart-specific secret management: forgejo owns SECRET_KEY,
  INTERNAL_TOKEN, LFS_JWT_SECRET and the oauth2 JWT secret. To pin them
  (e.g. during a v4 data migration), use `customConfig`, the
  TrueCharts mechanism for arbitrary app.ini sections/keys:

```yaml
customConfig:
  - name: security
    keys:
      - name: SECRET_KEY
        value: "<from the old app.ini>"
  - name: oauth2
    keys:
      - name: JWT_SECRET
        value: "<from the old app.ini>"
```

- The ldap/oauth helper defines are kept although TC gitea currently
  references them without defining them (latent upstream bug).

## Repo integration

Published to the Garage OCI registry by the publish-charts pipeline and
consumed via kubernetes/repositories/oci/forgejo.yaml, like every other
OCI chart in this repo. Do NOT vendor dependencies here: the pipeline
runs `helm dep build` before packaging and bumps the chart patch
version on every change so tags stay immutable.

## Parity TODO (before any actual submission)

- Image tag needs digest pinning (17.0.1-rootless@sha256:...) like TC
  charts do.
- icon.webp (150x150) and icon-small.webp (32x32) must be added to the
  chart root; Chart.yaml icon points at the upstream logo meanwhile.
- Port 10037 is gitea's port. TrueCharts requires unique ports across
  their repo; pick an unused one before submitting.

## Open items

- External SSH access: envoy TCPRoute on envoy-external for port 22.
- Broker in-cluster TLS path: internal route for the git. hostname on
  envoy-internal (replaces v4's internal-ingress hairpin workaround).
