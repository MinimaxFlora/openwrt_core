# Architecture

## Why a separate repository

OpenWrt-Action serves the OTA update index at api.tatalvpai.vip, so
the kmod feed at kmod.tatalvpai.vip lives in its own repository and
deploys to Cloudflare Pages. The
firmware build still produces and signs the modules; this repository
only republishes them.

## Sync chain

```text
OpenWrt-Action build (manual)
        |  new vermagic only
        v
kmod-snapshot release (one release, every arch and kernel version):
  x86_64-7.4-<vermagic>-r1.tar.gz
  mediatek_filogic-7.4-<vermagic>-r1.tar.gz
  qualcommax_ipq60xx_6m-7.4-<vermagic>-r1.tar.gz
  qualcommax_ipq60xx-7.4-<vermagic>-r1.tar.gz
  ... old kernel archives stay in the release, never deleted
        |  repository_dispatch sync / manual
        v
scripts/sync-kmod.sh
        |  validate every archive, accumulate <target>/7.4~<vermagic>-r1/
        |  on the kmod branch (add or refresh same name, never delete)
        v
Cloudflare Pages (kmod branch) -> https://kmod.tatalvpai.vip/
```

Right after publishing, OpenWrt-Action sends a `repository_dispatch`
event (`event-type: sync`, like sbwml) so this sync runs immediately;
a manual **Sync kmod feed** run also publishes immediately.
Unchanged syncs commit nothing and skip the Cloudflare Pages deploy.
A missing `kmod-snapshot` release (no kmods published yet) exits
successfully without publishing; one architecture absent from the
release just syncs the other.

## Feed layout

```text
key-build.pem                  public apk key
x86_64/
  7.4~<vermagic>-r1/
    packages.adb               signed apk index
    index.json
    kmod-*.apk
mediatek_filogic/
  7.4~<vermagic>-r1/
    packages.adb
    index.json
    kmod-*.apk
qualcommax_ipq60xx_6m/
  7.4~<vermagic>-r1/
    packages.adb
    index.json
    kmod-*.apk
qualcommax_ipq60xx/
  7.4~<vermagic>-r1/
    packages.adb
    index.json
    kmod-*.apk
index.html                     generated directory listing (every level)
CNAME                          kmod.tatalvpai.vip
```

The first level is the target, the second the exact kernel version.
Old kernel folders accumulate forever under their target; sync only
adds new folders or refreshes the same target/version, and deleting
one folder by hand is the manual way to force a republish of that
vermagic. Root-level version folders from the pre-target layout are
x86_64 and migrate under `x86_64/` (moved, not deleted) on sync.
