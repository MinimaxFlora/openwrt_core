# AGENTS.md

Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) first.

## Hard rules

- This repository only serves the kmod feed at kmod.tatalvpai.vip.
  The OTA API site (api.tatalvpai.vip) lives in
  `MinimaxFlora/OpenWrt-Action`; never publish it from here, and never
  publish the kmod feed from OpenWrt-Action; it deploys to
  Cloudflare Pages from here.
- The only source of kmod archives is `MinimaxFlora/OpenWrt-Action`:
  its one fixed `kmod-snapshot` release, holding every architecture
  and kernel version as `<target>-7.4-<vermagic>-r1.tar.gz`
  (`x86_64-...`, `mediatek_filogic-...`,
  `qualcommax_ipq60xx_6m-...`, and `qualcommax_ipq60xx-...`, dash
  instead of tilde; the 6m variant is its own target because fixed
  vermagic hides its kernel config split from the standard one).
  Sync every archive in it, old kernel versions included; never drop
  an old asset. Do not build, sign, or hand-edit kmod packages here;
  signing happens in OpenWrt-Action with its `APK_PRIVATE_KEY`
  secret.
- The `kmod` branch is two levels deep: `<target>/<version>/`, where
  the version folder is the exact kernel package version
  (`7.4~<vermagic>-r1`, tilde kept). Version folders only accumulate:
  add new ones or refresh the same target/version in place, never
  delete an old kernel folder, routers on older firmware need them.
  Root-level version folders predate this layout, are x86_64, and
  migrate under `x86_64/` (moved, not deleted) on the next sync.
  Deleting one folder is the manual way to force a republish.
- `scripts/extract-kmod.py` validation (single version folder,
  `packages.adb` present, no unsafe paths or links) must stay in the
  sync path; a malformed archive must fail before touching the branch.
- A missing `kmod-snapshot` release is a wait state, not an error:
  exit 0 with `published=false`. One architecture absent from the
  release just syncs the other.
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
