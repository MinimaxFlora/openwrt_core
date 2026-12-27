# AGENTS.md

Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) first.

## Hard rules

- This repository only serves the kmod feed at kmod.tatalvpai.vip.
  The OTA API site (api.tatalvpai.vip) lives in
  `MinimaxFlora/OpenWrt-Action`; never publish it from here, and never
  publish the kmod feed from OpenWrt-Action; it deploys to
  Cloudflare Pages from here.
- The only source of kmod archives is `MinimaxFlora/OpenWrt-Action`:
  its fixed `kmod-snapshot` release (`x86_64-7.4-<vermagic>-r1.tar.gz`)
  and `kmod-mediatek_filogic` release
  (`mediatek_filogic-7.4-<vermagic>-r1.tar.gz`), dash instead of tilde.
  Both targets accumulate in the same feed root; the vermagic hash in
  each folder name keeps them apart. Do not build, sign, or hand-edit
  kmod packages here; signing happens in OpenWrt-Action with its
  `APK_PRIVATE_KEY` secret.
- Version folders on the `kmod` branch are named by the exact kernel
  package version (`7.4~<vermagic>-r1`, tilde kept) and accumulate:
  never delete old kernel folders, routers on older firmware need
  them. Deleting one folder is the manual way to force a republish.
- `scripts/extract-kmod.py` validation (single version folder,
  `packages.adb` present, no unsafe paths or links) must stay in the
  sync path; a malformed archive must fail before touching the branch.
- A missing release for either target is a wait state, not an error:
  sync the other target, and exit 0 with `published=false` only when
  both releases are missing.
- Comments are English only, one concise line explaining why, not
  what. Preserve copyright, license, and security headers.
- All five READMEs change together with the same section order and
  fully translated text. One shared banner, `assets/banner.jpg`.
- Batch changes locally, verify, then push once. No empty commits.

## Verify

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```
