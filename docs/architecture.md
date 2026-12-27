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
kmod-snapshot release:          x86_64-7.4-<vermagic>-r1.tar.gz
kmod-mediatek_filogic release:  mediatek_filogic-7.4-<vermagic>-r1.tar.gz
        |  repository_dispatch sync / manual
        v
scripts/sync-kmod.sh
        |  validate archives, accumulate 7.4~<vermagic>-r1/ on kmod branch
        v
Cloudflare Pages (kmod branch) -> https://kmod.tatalvpai.vip/
```

Right after publishing, OpenWrt-Action sends a `repository_dispatch`
event (`event-type: sync`, like sbwml) so this sync runs immediately;
a manual **Sync kmod feed** run also publishes immediately.
Unchanged syncs commit nothing and skip the Cloudflare Pages deploy.
A missing release for one target (that target has published no kmods
yet) only skips that target; when both are missing the sync exits
successfully without publishing.

## Feed layout

```text
key-build.pem                  public apk key
7.4~<vermagic>-r1/
  packages.adb                 signed apk index
  index.json
  kmod-*.apk
index.html                     generated directory listing
CNAME                          kmod.tatalvpai.vip
```

Folders from both targets share the root; the vermagic hash
distinguishes them. Old kernel folders accumulate forever; deleting
one is the manual way to force OpenWrt-Action to republish that
vermagic.
