# AI quickstart

This repository serves one thing: the signed kmod feed at
https://kmod.tatalvpai.vip/ for ZeroWrt x86_64,
mediatek_filogic, qualcommax_ipq60xx_6m, and qualcommax_ipq60xx firmware. It does not build firmware or sign
packages.

| Path | Purpose |
| --- | --- |
| `.github/workflows/sync.yml` | Dispatch/manual sync from the OpenWrt-Action `kmod-snapshot` release (four kmod targets, all kernel versions); deploys to Cloudflare Pages when changed. |
| `.github/workflows/qc.yml` | Lint and tests on push/PR; never publishes. |
| `scripts/sync-kmod.sh` | Download, validate, accumulate on the `kmod` branch, push. |
| `scripts/extract-kmod.py` | Archive validation and safe extraction. |
| `.github/pages/` | Directory-listing assets (shared with OpenWrt-Action). |
| `.github/keys/key-build.pem` | Public feed key served at the site root. |
| `tests/run.sh` | Fixture tests: extract, multi-target sync, old-asset retention, root-folder migration, idempotency, missing release. |

Branches: `main` holds the sync machinery; `kmod` holds the
accumulated feed site (`x86_64/<version>/` and
`mediatek_filogic/<version>/`, `qualcommax_ipq60xx_6m/<version>/`, `qualcommax_ipq60xx/<version>/`, old versions never deleted) and is
what Cloudflare Pages deploys. The OTA
API site (api.tatalvpai.vip) belongs to OpenWrt-Action; the two
sites are hosted separately.
