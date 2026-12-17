---
title: Changelog
pagefind: false
---

## [forgejo-2.0.0] (2026-12-17)

### Change

- Rework to strict TrueCharts gitea-chart parity (common-2026 / common 32.x conventions)
- BREAKING: removed `configSecrets` (pin app.ini secrets via `customConfig` instead)
- BREAKING: postgres + memcached dependencies enabled by default
