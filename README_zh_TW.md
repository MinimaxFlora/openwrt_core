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
  <a href="README.md">简体中文</a> · 繁體中文 · <a href="README_en.md">English</a> · <a href="README_ja.md">日本語</a> · <a href="README_ko.md">한국어</a>
</p>

## ℹ️ 關於

本儲存庫發布 ZeroWrt x86_64、mediatek_filogic、qualcommax_ipq60xx_6m 與 qualcommax_ipq60xx 韌體的簽名 apk
核心模組（kmod）來源，韌體由
[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action)
編譯。來源是兩層結構：第一層是架構（`x86_64/`、`mediatek_filogic/`、`qualcommax_ipq60xx_6m/` 或
`qualcommax_ipq60xx/`），第二層對應一個精確核心版本
（`7.4~<vermagic>-r1`），只有 vermagic hash 與韌體核心完全一致才能
安裝。舊核心資料夾永不刪除，舊韌體的路由器仍可使用。

> [!WARNING]
> **kmod 必須與執行核心的 vermagic 完全對應**，版本不一致的模組會被拒絕安裝。6m 裝置使用單獨的 `qualcommax_ipq60xx_6m` 來源，不要與標準版 `qualcommax_ipq60xx` 混用。

## 🔧 工作方式

1. OpenWrt-Action 的韌體編譯在核心 vermagic 變化時簽名 kmod 索引，並把
   `<target>-7.4-<vermagic>-r1.tar.gz`（`x86_64-...` 或
   `mediatek_filogic-...`、`qualcommax_ipq60xx_6m-...`、`qualcommax_ipq60xx-...`）上傳到它唯一固定的 `kmod-snapshot`
   release。舊核心壓縮包保留在該 release 裡，永不刪除。
2. 本儲存庫的 **Sync kmod feed** 工作流程（OpenWrt-Action 發布後立即
   dispatch 觸發，或手動觸發）下載 release 裡的全部壓縮包、逐個驗證後
   把版本資料夾按架構累積到 `kmod` 分支（只新增或同名更新，永不刪除），
   並生成公鑰與目錄列表網站。
3. Cloudflare Pages 把 `kmod` 分支發布到 https://kmod.tatalvpai.vip/。

OTA 更新索引在 OpenWrt-Action 儲存庫（https://api.tatalvpai.vip/）；
兩個網站分開託管，兩個網域互不影響。

> [!IMPORTANT]
> 舊版本資料夾永久保留，舊韌體的路由器仍要靠它裝套件。**不要手動刪除 `kmod` 分支裡的內容**，同步工作流只新增或同名更新。

## 📥 使用方法

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(cat /etc/zerowrt-kmod-target 2>/dev/null || (. /etc/openwrt_release; echo $DISTRIB_TARGET | tr / _))/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt 韌體首次開機已預置公鑰和來源位址，只有其他 OpenWrt 韌體才需要手動加入。

> [!NOTE]
> ZeroWrt 韌體首啟已預置公鑰與來源位址，上面的手動新增只適用於其他 OpenWrt 韌體。

## 🛠️ 開發

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

詳見 [docs/README.md](docs/README.md) 與 [AGENTS.md](AGENTS.md)。

## 📄 授權

MIT，見 [LICENSE](LICENSE)。
