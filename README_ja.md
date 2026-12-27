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
  <a href="README_zh.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README.md">English</a> · 日本語 · <a href="README_ko.md">한국어</a>
</p>

## 概要

このリポジトリは、[MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action)
がビルドする ZeroWrt x86_64 と mediatek_filogic ファームウェア向けの
署名済み apk
カーネルモジュール（kmod）フィードを公開します。フィード内の各フォルダーは
正確なカーネルバージョン（`7.4~<vermagic>-r1`）に対応し、vermagic ハッシュが
ファームウェアのカーネルと完全に一致する場合にのみインストールできます。
古いカーネルのフォルダーは保持されるため、古いファームウェアのルーターでも
使い続けられます。

## 仕組み

1. OpenWrt-Action のファームウェアビルドは、カーネルの vermagic が変わるたびに
   kmod インデックスへ署名し、`x86_64-7.4-<vermagic>-r1.tar.gz` を固定の
   `kmod-snapshot` リリースへ、または
   `mediatek_filogic-7.4-<vermagic>-r1.tar.gz` を固定の
   `kmod-mediatek_filogic` リリースへアップロードします。
2. このリポジトリの **Sync kmod feed** ワークフロー（OpenWrt-Action の
   公開直後に dispatch で起動、または手動で起動）が両方のアーカイブ
   （どちらか一方は無くても構いません）をダウンロードしてそれぞれ検証し、
   バージョンフォルダーを `kmod` ブランチへ蓄積して、公開鍵と
   ディレクトリ一覧サイトを生成します。
3. Cloudflare Pages が `kmod` ブランチを https://kmod.tatalvpai.vip/ で配信します。

OTA 更新インデックスは OpenWrt-Action 側にあります
（https://api.tatalvpai.vip/）。ホスティングを分けることで、
2 つのドメインが干渉しません。

## 使い方

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt ファームウェアは初回起動時に鍵とフィード URL を設定済みのため、
手動設定が必要なのは他の OpenWrt ビルドだけです。

## 開発

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

[docs/README.md](docs/README.md) と [AGENTS.md](AGENTS.md) を参照してください。

## ライセンス

MIT。[LICENSE](LICENSE) を参照してください。
