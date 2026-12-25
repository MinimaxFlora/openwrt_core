# Architecture

## Why a separate repository

GitHub Pages allows one site (and one custom domain) per repository.
OpenWrt-Action serves the OTA update index at api.tatalvpai.vip, so
the kmod feed at kmod.tatalvpai.vip needs its own repository. The
firmware build still produces and signs the modules; this repository
only republishes them.

## Sync chain

```text
OpenWrt-Action build (manual)
        |  new vermagic only
        v
kmod-snapshot release: x86_64-7.4-<vermagic>-r1.tar.gz
        |  repository_dispatch sync / hourly poll / push / manual
        v
scripts/sync-kmod.sh
        |  validate archive, accumulate 7.4~<vermagic>-r1/ on kmod branch
        v
GitHub Pages (kmod branch) -> https://kmod.tatalvpai.vip/
```

Right after publishing, OpenWrt-Action sends a `repository_dispatch`
event (`event-type: sync`, like sbwml) so this sync runs immediately;
the hourly poll stays as a fallback for a missed dispatch or a
missing dispatch token, and a manual **Sync kmod feed** run also
publishes immediately.
Unchanged polls commit nothing and skip the Pages deploy. A missing
`kmod-snapshot` release (no firmware build has published kmods yet)
exits successfully without publishing.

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

Old kernel folders accumulate forever; deleting one is the manual way
to force OpenWrt-Action to republish that vermagic.
