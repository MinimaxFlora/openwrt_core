# AI quickstart

This repository serves one thing: the signed kmod feed at
https://kmod.tatalvpai.vip/ for ZeroWrt x86_64 firmware. It does not
build firmware or sign packages.

| Path | Purpose |
| --- | --- |
| `.github/workflows/sync.yml` | Dispatch/manual sync from the OpenWrt-Action `kmod-snapshot` release; deploys to Cloudflare Pages when changed. |
| `.github/workflows/qc.yml` | Lint and tests on push/PR; never publishes. |
| `scripts/sync-kmod.sh` | Download, validate, accumulate on the `kmod` branch, push. |
| `scripts/extract-kmod.py` | Archive validation and safe extraction. |
| `.github/pages/` | Directory-listing assets (shared with OpenWrt-Action). |
| `.github/keys/key-build.pem` | Public feed key served at the site root. |
| `tests/run.sh` | Fixture tests: extract, sync, idempotency, missing release. |

Branches: `main` holds the sync machinery; `kmod` holds the
accumulated feed site and is what Cloudflare Pages deploys. The OTA
API site (api.tatalvpai.vip) belongs to OpenWrt-Action; the two
sites are hosted separately.
