# Custom chart registry (Garage OCI)

Custom charts (kubernetes/charts/) are published to the Garage OCI registry
by .github/workflows/publish-charts.yaml and consumed exactly like TrueCharts
charts: via an OCIRepository per chart (kubernetes/repositories/oci/) and a
pinned tag that the publish pipeline bumps in the same commit it publishes.

## One-time setup

1. **Garage bucket**: create a bucket for charts (e.g. `charts`) on the
   Garage instance. Garage serves the OCI distribution API per bucket on the
   same host as the S3 endpoint. Create a dedicated key pair with read/write
   on that bucket for publishing, and (optionally) a read-only pair for
   cluster pulls.

2. **GitHub repo secrets** (Settings -> Secrets and variables -> Actions):
   - `GARAGE_OCI_REGISTRY` - Garage host, e.g. `garage.example.com`
   - `GARAGE_OCI_BUCKET` - bucket name
   - `GARAGE_OCI_USER` - publishing access key
   - `GARAGE_OCI_PASSWORD` - matching secret key

3. **Cluster pull secret**: create the pull secret Flux uses to authenticate
   the OCIRepository (referenced as `forgejo-oci-auth` in
   kubernetes/repositories/oci/forgejo.yaml):

       kubectl -n flux-system create secret docker-registry forgejo-oci-auth \
         --docker-server=oci://<garage-host> \
         --docker-username=<read-only-access-key> \
         --docker-password=<read-only-secret-key>

   or keep it GitOps-managed: add a SOPS-encrypted equivalent under
   kubernetes/config/ (type kubernetes.io/dockerconfigjson).

4. **cluster-secrets**: add `GARAGE_OCI_CHARTS_URL = oci://<garage-host>/<bucket>`.

## The loop

- Merge a PR touching kubernetes/charts/** -> pipeline bumps the chart patch
  version, runs helm dep build, packages, pushes the immutable tag, and bumps
  the OCIRepository tag in the same commit -> Flux deploys it.
- Renovate bumps the common dependency in Chart.yaml -> merging that PR
  re-enters the same pipeline automatically.
- App version (image tag) updates: renovate's docker manager on the chart's
  values.yaml image.tag also lands as a PR into the chart source; the merge
  republishes.
