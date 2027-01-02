<p align="center">
  <img src="assets/banner.jpg" alt="openwrt_core" width="100%">
</p>

<p align="center">
  ZeroWrt 向け署名済みカーネルモジュールフィード。https://kmod.tatalvpai.vip/ で配信
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml/badge.svg" alt="Sync"></a>
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml/badge.svg" alt="QC"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/openwrt_core" alt="License"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README_en.md">English</a> · 日本語 · <a href="README_ko.md">한국어</a>
</p>

## ℹ️ 概要

このリポジトリは、[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action)
がビルドする ZeroWrt x86_64、mediatek_filogic、qualcommax_ipq60xx_6m、qualcommax_ipq60xx ファームウェア向けの
署名済み apk
カーネルモジュール（kmod）フィードを公開します。フィードは 2 階層で、
1 階層目がターゲット（`x86_64/`、`mediatek_filogic/`、`qualcommax_ipq60xx_6m/`、`qualcommax_ipq60xx/`）、2 階層目が
正確なカーネルバージョン（`7.4~<vermagic>-r1`）に対応し、vermagic ハッシュが
ファームウェアのカーネルと完全に一致する場合にのみインストールできます。
古いカーネルのフォルダーは決して削除されないため、古いファームウェアの
ルーターでも使い続けられます。

> [!WARNING]
> **kmod は実行中カーネルの vermagic と完全に一致する必要があります**。一致しないモジュールはインストールを拒否されます。6m デバイスは専用の `qualcommax_ipq60xx_6m` フィードを使い、標準版 `qualcommax_ipq60xx` と混用しないでください。

## 🔧 仕組み

1. OpenWrt-Action のファームウェアビルドは、カーネルの vermagic が変わるたびに
   kmod インデックスへ署名し、`<target>-7.4-<vermagic>-r1.tar.gz`
   （`x86_64-...`、`mediatek_filogic-...`、`qualcommax_ipq60xx_6m-...`、`qualcommax_ipq60xx-...`）を唯一の固定
   `kmod-snapshot` リリースへアップロードします。古いカーネルの
   アーカイブはそのリリースに残り、決して削除されません。
2. このリポジトリの **Sync kmod feed** ワークフロー（OpenWrt-Action の
   公開直後に dispatch で起動、または手動で起動）がリリース内の全
   アーカイブをダウンロードしてそれぞれ検証し、バージョンフォルダーを
   ターゲットごとに `kmod` ブランチへ蓄積（追加または同名更新のみで、
   削除はしません）して、公開鍵とディレクトリ一覧サイトを生成します。
3. Cloudflare Pages が `kmod` ブランチを https://kmod.tatalvpai.vip/ で配信します。

OTA 更新インデックスは OpenWrt-Action 側にあります
（https://api.tatalvpai.vip/）。ホスティングを分けることで、
2 つのドメインが干渉しません。

> [!IMPORTANT]
> 古いバージョンフォルダーは永久に保持され、古いファームウェアのルーターが今もそこからインストールします。**`kmod` ブランチの内容を手作業で削除しないでください**。同期ワークフローは追加または同名更新のみを行います。

## 📥 使い方

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(cat /etc/zerowrt-kmod-target 2>/dev/null || (. /etc/openwrt_release; echo $DISTRIB_TARGET | tr / _))/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt ファームウェアは初回起動時に鍵とフィード URL を設定済みのため、
手動設定が必要なのは他の OpenWrt ビルドだけです。

> [!NOTE]
> ZeroWrt ファームウェアは初回起動時に公開鍵とフィード URL を設定済みです。上記の手動手順は他の OpenWrt ファームウェア専用です。

## 🛠️ 開発

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

[docs/README.md](docs/README.md) と [AGENTS.md](AGENTS.md) を参照してください。

## 📄 ライセンス

MIT。[LICENSE](LICENSE) を参照してください。
