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
  <a href="README.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · English · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

## ℹ️ About

This repository publishes the signed apk kernel-module (kmod) feed for
the ZeroWrt x86_64, mediatek_filogic, qualcommax_ipq60xx_6m, and qualcommax_ipq60xx firmware built by
[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action).
The feed is two levels deep: target (`x86_64/` or
`mediatek_filogic/`, `qualcommax_ipq60xx_6m/`, `qualcommax_ipq60xx/`), then one exact kernel version
(`7.4~<vermagic>-r1`); modules only install on a kernel with the
identical vermagic hash. Old kernel folders are never deleted, so
routers on older firmware keep working.

> [!WARNING]
> **Kmods must match the running kernel's vermagic exactly**; mismatched modules are refused. 6m devices use their own `qualcommax_ipq60xx_6m` feed — never mix it with the standard `qualcommax_ipq60xx`.

## 🔧 How it works

1. A firmware build in OpenWrt-Action signs the kmod index and uploads
   `<target>-7.4-<vermagic>-r1.tar.gz` (`x86_64-...` or
   `mediatek_filogic-...`, `qualcommax_ipq60xx_6m-...`, `qualcommax_ipq60xx-...`) to its one fixed `kmod-snapshot` release
   whenever the kernel vermagic changes. Old kernel archives stay in
   that release; they are never deleted.
2. The **Sync kmod feed** workflow here (dispatched by OpenWrt-Action
   right after publishing, or manually) downloads every archive in
   the release, validates each one, and accumulates the version
   folders under their target on the `kmod` branch (adding new ones
   or refreshing the same name, never deleting) with the public key
   and a directory-listing site.
3. Cloudflare Pages serves the `kmod` branch at
   https://kmod.tatalvpai.vip/.

The OTA update index lives in OpenWrt-Action instead
(https://api.tatalvpai.vip/); separate hosting keeps the two
domains independent.

> [!IMPORTANT]
> Old version folders are kept forever; routers on older firmware still install from them. **Never delete content on the `kmod` branch by hand** — the sync workflow only adds or refreshes in place.

## 📥 Usage

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(cat /etc/zerowrt-kmod-target 2>/dev/null || (. /etc/openwrt_release; echo $DISTRIB_TARGET | tr / _))/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt firmware presets the key and feed URL on first boot, so this
is only needed on other OpenWrt builds.

> [!NOTE]
> ZeroWrt firmware presets the public key and feed URL on first boot; the manual steps above are only for other OpenWrt firmware.

## 🛠️ Development

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

See [docs/README.md](docs/README.md) and [AGENTS.md](AGENTS.md).

## 📄 License

MIT, see [LICENSE](LICENSE).
