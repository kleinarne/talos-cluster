# Forgejo restore runbook (v4 -> v5)

Manual procedure for restore day. NOT wired into Flux on purpose:
the frozen v4 repo lives at a custom restic path (`s3://<garage>/<bucket-v4>/forgejo`)
created by the v4 hand-rolled ReplicationSource, which the TC-style volsync
integration cannot target. Restore is a one-shot, then ongoing backups run
via the chart's `backup-v5` volsync item (enabled after verification).

Ground truth (verified 2026-12-16 against the live v4 volume and repo):

- Volume root == forgejo `/data` (identity mapping). No re-layout needed.
  The TC-pattern chart mounts its `data` PVC at `/data` directly.
- `repository.ROOT = /data/git/gitea-repositories` matches the TC gitea
  template verbatim - no rename.
- uid/gid 1000 everywhere; restic preserves ownership.
- Repo: 13 snapshots, latest `538f0f01` 2026-12-16 18:02 UTC, ~222 MiB,
  host tag `volsync`, path `/data`.

## Steps

1. Let the chart install once with an empty data PVC (it renders app.ini
   and runs `forgejo migrate` creating a fresh sqlite DB), then scale the
   workload to 0 replicas (`global.stopAll: true` in a temporary values
   change or `kubectl -n forgejo scale deploy forgejo --replicas=0`).

2. Apply `destination.yaml` (this directory). It restores the latest
   snapshot of the frozen repo into the scratch PVC `forgejo-restore-scratch`
   in namespace `forgejo`.

3. Apply `rehydrate.yaml`. The Job rsyncs scratch -> the chart's data PVC
   (`forgejo-data`) with `--delete` AFTER backing up the freshly rendered
   app.ini, then restores it. Ownership is forced to 1000:1000.

4. Delete scratch PVC + job, scale the workload back up.

5. Verify: forgejo boots, admin login works, repos listed, PAT login works,
   `forgejo doctor check` clean. Then enable the `backup-v5` volsync src
   item and drop the temporary changes.

## Timing

Run this AFTER the secrets (`FORGEJO_SECRET_KEY`, `FORGEJO_INTERNAL_TOKEN`,
`FORGEJO_LFS_JWT_SECRET`, `FORGEJO_OAUTH2_JWT_SECRET`) are in cluster-secrets
and the HelmRelease has reconciled with them: app.ini is re-rendered on every
boot, so the restored secrets in the values are the ones that matter.
