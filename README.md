<p align="center">
  <img src="assets/banner.jpg" alt="openwrt_core" width="100%">
</p>

<p align="center">
  Signed kernel-module feed for ZeroWrt, served at https://kmod.tatalvpai.vip/
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml/badge.svg" alt="Sync"></a>
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml/badge.svg" alt="QC"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/openwrt_core" alt="License"></a>
</p>

<p align="center">
  <a href="README_zh.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · English · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

## About

This repository publishes the signed apk kernel-module (kmod) feed for
the ZeroWrt x86_64 and mediatek_filogic firmware built by
[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action).
Each folder on the feed is one exact kernel version
(`7.4~<vermagic>-r1`); modules only install on a kernel with the
identical vermagic hash. Old kernel folders are kept so routers on
older firmware keep working.

## How it works

1. A firmware build in OpenWrt-Action signs the kmod index and uploads
   `x86_64-7.4-<vermagic>-r1.tar.gz` to its fixed `kmod-snapshot`
   release, or `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` to its fixed
   `kmod-mediatek_filogic` release, whenever the kernel vermagic
   changes.
2. The **Sync kmod feed** workflow here (dispatched by OpenWrt-Action
   right after publishing, or manually) downloads both archives
   (either may be absent), validates each one, and accumulates the
   version folders on the `kmod` branch with the public key and a
   directory-listing site.
3. Cloudflare Pages serves the `kmod` branch at
   https://kmod.tatalvpai.vip/.

The OTA update index lives in OpenWrt-Action instead
(https://api.tatalvpai.vip/); separate hosting keeps the two
domains independent.

## Usage

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt firmware presets the key and feed URL on first boot, so this
is only needed on other OpenWrt builds.

## Development

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

See [docs/README.md](docs/README.md) and [AGENTS.md](AGENTS.md).

## License

MIT, see [LICENSE](LICENSE).
