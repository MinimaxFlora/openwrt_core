<p align="center">
  <img src="assets/banner.jpg" alt="openwrt_core" width="100%">
</p>

<p align="center">
  ZeroWrt용 서명된 커널 모듈 피드, https://kmod.tatalvpai.vip/ 에서 제공
</p>

<p align="center">
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/sync.yml/badge.svg" alt="Sync"></a>
  <a href="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml"><img src="https://github.com/MinimaxFlora/openwrt_core/actions/workflows/qc.yml/badge.svg" alt="QC"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinimaxFlora/openwrt_core" alt="License"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · <a href="README_zh_TW.md">繁體中文</a> · <a href="README_en.md">English</a> · <a href="README_ja.md">日本語</a> · 한국어
</p>

## ℹ️ 소개

이 저장소는 [MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action)이
빌드하는 ZeroWrt x86_64, mediatek_filogic, qualcommax_ipq60xx_6m 및 qualcommax_ipq60xx 펌웨어용 서명된 apk
커널 모듈(kmod) 피드를
게시합니다. 피드는 2단계 구조로, 첫 단계는 타깃(`x86_64/`, `mediatek_filogic/`, `qualcommax_ipq60xx_6m/` 또는
`qualcommax_ipq60xx/`), 두 번째 단계는 정확한 커널 버전
(`7.4~<vermagic>-r1`)에 대응하며, vermagic 해시가 펌웨어 커널과 완전히
일치할 때만 설치할 수 있습니다. 이전 커널 폴더는 절대 삭제되지 않으므로
오래된 펌웨어의 라우터도 계속 사용할 수 있습니다.

> [!WARNING]
> **kmod는 실행 중인 커널의 vermagic와 정확히 일치해야 합니다.** 일치하지 않는 모듈은 설치가 거부됩니다. 6m 기기는 전용 `qualcommax_ipq60xx_6m` 피드를 사용하며 표준 `qualcommax_ipq60xx`과 섞어 쓰지 마세요.

## 🔧 동작 방식

1. OpenWrt-Action의 펌웨어 빌드는 커널 vermagic이 바뀔 때마다 kmod
   인덱스에 서명하고 `<target>-7.4-<vermagic>-r1.tar.gz`(`x86_64-...`
   또는 `mediatek_filogic-...`, `qualcommax_ipq60xx_6m-...`, `qualcommax_ipq60xx-...`)를 유일한 고정 `kmod-snapshot`
   릴리스에 업로드합니다. 이전 커널 아카이브는 그 릴리스에 남아
   절대 삭제되지 않습니다.
2. 이 저장소의 **Sync kmod feed** 워크플로(OpenWrt-Action 게시 직후
   dispatch로 실행하거나 수동으로 실행)가 릴리스 안의 모든 아카이브를
   다운로드해 각각 검증하고, 버전 폴더를 타깃별로 `kmod` 브랜치에
   누적하며(추가 또는 같은 이름으로 교체만 하고 삭제하지 않습니다)
   공개 키와 디렉터리 목록 사이트를 생성합니다.
3. Cloudflare Pages가 `kmod` 브랜치를 https://kmod.tatalvpai.vip/ 에서
   제공합니다.

OTA 업데이트 인덱스는 OpenWrt-Action 저장소에 있습니다
(https://api.tatalvpai.vip/). 호스팅을 분리해 두 도메인이
서로 간섭하지 않습니다.

> [!IMPORTANT]
> 이전 버전 폴더는 영구히 유지되며, 오래된 펌웨어의 라우터가 여전히 그곳에서 설치합니다. **`kmod` 브랜치 내용을 수동으로 삭제하지 마세요.** 동기화 워크플로는 추가 또는 같은 이름 업데이트만 수행합니다.

## 📥 사용법

```sh
wget https://kmod.tatalvpai.vip/key-build.pem
mv key-build.pem /etc/apk/keys
echo "https://kmod.tatalvpai.vip/$(cat /etc/zerowrt-kmod-target 2>/dev/null || (. /etc/openwrt_release; echo $DISTRIB_TARGET | tr / _))/$(awk '/^P:kernel$/{f=1} f&&/^V:/{print substr($0,3); exit}' /lib/apk/db/installed)/packages.adb" >> /etc/apk/repositories.d/customfeeds.list
apk update
```

ZeroWrt 펌웨어는 첫 부팅 시 키와 피드 URL을 미리 설정하므로, 수동
설정은 다른 OpenWrt 빌드에서만 필요합니다.

> [!NOTE]
> ZeroWrt 펌웨어는 첫 부팅 시 공개 키와 피드 URL이 미리 설정되어 있습니다. 위의 수동 절차는 다른 OpenWrt 펌웨어에만 필요합니다.

## 🛠️ 개발

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

[docs/README.md](docs/README.md)와 [AGENTS.md](AGENTS.md)를 참조하세요.

## 📄 라이선스

MIT, [LICENSE](LICENSE)를 참조하세요.
