<p align="center">
  <img src="assets/banner.jpg" alt="openwrt_core" width="100%">
</p>

<p align="center">
  ZeroWrt 簽名核心模組來源，服務位址 https://kmod.tatalvpai.vip/
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml/badge.svg" alt="Sync"></a>
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml/badge.svg" alt="QC"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/openwrt_core" alt="License"></a>
</p>

<p align="center">
  <a href="README_zh.md">简体中文</a> · 繁體中文 · <a href="README.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

## 關於

本儲存庫發布 ZeroWrt x86_64 與 mediatek_filogic 韌體的簽名 apk
核心模組（kmod）來源，韌體由
[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action)
編譯。來源裡每個資料夾對應一個精確核心版本（`7.4~<vermagic>-r1`），只有
vermagic hash 與韌體核心完全一致才能安裝。舊核心資料夾會保留，舊韌體的
路由器仍可使用。

## 工作方式

1. OpenWrt-Action 的韌體編譯在核心 vermagic 變化時簽名 kmod 索引，並把
   `x86_64-7.4-<vermagic>-r1.tar.gz` 上傳到它固定的 `kmod-snapshot`
   release，或把 `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` 上傳到它
   固定的 `kmod-mediatek_filogic` release。
2. 本儲存庫的 **Sync kmod feed** 工作流程（OpenWrt-Action 發布後立即
   dispatch 觸發，或手動觸發）下載兩個壓縮包（任一可缺失）、逐個驗證後
   把版本資料夾累積到 `kmod` 分支，並生成公鑰與目錄列表網站。
3. Cloudflare Pages 把 `kmod` 分支發布到 https://kmod.tatalvpai.vip/。

OTA 更新索引在 OpenWrt-Action 儲存庫（https://api.tatalvpai.vip/）；
兩個網站分開託管，兩個網域互不影響。

## 使用方法

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt 韌體首次開機已預置公鑰和來源位址，只有其他 OpenWrt 韌體才需要手動加入。

## 開發

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

詳見 [docs/README.md](docs/README.md) 與 [AGENTS.md](AGENTS.md)。

## 授權

MIT，見 [LICENSE](LICENSE)。
