<p align="center">
  <img src="assets/banner.jpg" alt="openwrt_core" width="100%">
</p>

<p align="center">
  ZeroWrt 签名内核模块源，服务地址 https://kmod.tatalvpai.vip/
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml/badge.svg" alt="Sync"></a>
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml/badge.svg" alt="QC"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/openwrt_core" alt="License"></a>
</p>

<p align="center">
  简体中文 · <a href="README_zh_TW.md">繁體中文</a> · <a href="README_en.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

## ℹ️ 关于

本仓库发布 ZeroWrt x86_64、mediatek_filogic、qualcommax_ipq60xx_6m 与 qualcommax_ipq60xx 固件的签名 apk
内核模块（kmod）源，固件由
[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action)
编译。源是两层结构：第一层是架构（`x86_64/`、`mediatek_filogic/`、`qualcommax_ipq60xx_6m/` 或 `qualcommax_ipq60xx/`），
第二层对应一个精确内核版本（`7.4~<vermagic>-r1`），只有 vermagic hash
与固件内核完全一致才能安装。旧内核文件夹永不删除，旧固件的路由器仍可
使用。

> [!WARNING]
> **kmod 必须与运行内核的 vermagic 完全对应**，版本不一致的模块会被拒绝安装。6m 设备使用单独的 `qualcommax_ipq60xx_6m` 源，不要与标准版 `qualcommax_ipq60xx` 混用。

## 🔧 工作方式

1. OpenWrt-Action 的固件编译在内核 vermagic 变化时签名 kmod 索引，并把
   `<target>-7.4-<vermagic>-r1.tar.gz`（`x86_64-...` 或
   `mediatek_filogic-...`、`qualcommax_ipq60xx_6m-...`、`qualcommax_ipq60xx-...`）上传到它唯一固定的 `kmod-snapshot`
   release。旧内核压缩包保留在该 release 里，永不删除。
2. 本仓库的 **Sync kmod feed** 工作流（OpenWrt-Action 发布后立即
   dispatch 触发，或手动触发）下载 release 里的全部压缩包、逐个校验后
   把版本文件夹按架构累积到 `kmod` 分支（只新增或同名更新，永不删除），
   并生成公钥与目录列表站点。
3. Cloudflare Pages 把 `kmod` 分支发布到 https://kmod.tatalvpai.vip/。

OTA 更新索引在 OpenWrt-Action 仓库（https://api.tatalvpai.vip/）；
两个站点分开托管，两个域名互不影响。

> [!IMPORTANT]
> 旧版本文件夹永久保留，旧固件的路由器仍要靠它装包。**不要手动删除 `kmod` 分支里的内容**，同步工作流只新增或同名更新。

## 📥 使用方法

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(cat /etc/zerowrt-kmod-target 2>/dev/null || (. /etc/openwrt_release; echo $DISTRIB_TARGET | tr / _))/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt 固件首启已预置公钥和源地址，只有其他 OpenWrt 固件才需要手动添加。

> [!NOTE]
> ZeroWrt 固件首启已预置公钥与源地址，上面的手动添加只适用于其他 OpenWrt 固件。

## 🛠️ 开发

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

详见 [docs/README.md](docs/README.md) 与 [AGENTS.md](AGENTS.md)。

## 📄 许可证

MIT，见 [LICENSE](LICENSE)。
