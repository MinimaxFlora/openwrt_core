# openwrt_core — ZeroWrt kmods 源

把 [ZeroWrt](https://github.com/MinimaxFlora/ZeroWrt) 构建出的内核模块同步成一个可直接
给 `apk` 用的源，站点：**https://kmod.tatalvpai.vip/**

## 它做什么

```
ZeroWrt 构建
  └─ release "kmod-snapshot"：x86_64-<内核版本>~<vermagic>-r1.tar.gz
       └─ 本仓库 workflow（repository_dispatch: sync / 手动）
            ├─ 下载该 tarball，解到 25.12/targets/x86/64/
            ├─ 校验每个内核目录里有 packages.adb
            ├─ generate_index.py 生成 Caddy 风格列表页
            └─ 强推 kmod 分支 → GitHub Pages
```

## 站点布局

```
/
├─ index.html
├─ favicon.ico
└─ 25.12/targets/x86/64/
   └─ 6.12.112~946ca38f89a6f46ad5abc7df4327b90d-r1/
      ├─ packages.adb     ← 签名索引，apk 读这个
      ├─ index.json
      └─ *.apk
```

每次同步都会**整棵替换** `kmod` 分支，只保留当前内核那一份目录，不会越积越多。

## 域名

GitHub Pages 无法为 `kmod.tatalvpai.vip` 签发证书（一直卡在 `authorization_created`），
所以 Pages 用默认域名 `minimaxflora.github.io/openwrt_core`，对外由 Cloudflare Worker
把 `kmod.tatalvpai.vip/*` 反代过去。

Cloudflare 侧配置：

- DNS：`kmod` → CNAME `minimaxflora.github.io`，**代理开启**（橙云）
- Worker `kmod-proxy`：把请求转到 `https://minimaxflora.github.io/openwrt_core<path>`
- 路由：`kmod.tatalvpai.vip/*` → `kmod-proxy`

## 固件怎么用

`default-settings` 的 `zzz-default-settings` 会写：

```sh
sed -i '/targets/d' /etc/apk/repositories.d/distfeeds.list
echo "https://kmod.tatalvpai.vip/25.12/targets/x86/64/$(grep kernel /etc/apk/world | awk -F= '{print $2}')/packages.adb" >> /etc/apk/repositories.d/distfeeds.list
```

`grep kernel /etc/apk/world` = `6.12.112~<vermagic>-r1`，正好等于目录名。

公钥在 `/etc/apk/keys/public-key.pem`，和插件源 `opkg.tatalvpai.vip` 是同一把，
不用单独导入。

## 手动触发

```bash
gh workflow run openwrt_core.yml --repo MinimaxFlora/openwrt_core --ref main
# 或
curl -fsS -X POST -H "Authorization: Bearer $TOKEN" \
  https://api.github.com/repos/MinimaxFlora/openwrt_core/actions/workflows/openwrt_core.yml/dispatches \
  -d '{"ref":"main"}'
```

## 验证

```bash
curl -fsSLo /tmp/pub.pem https://opkg.tatalvpai.vip/key-build.pem
mkdir -p /tmp/k && cp /tmp/pub.pem /tmp/k/
curl -fsSLo /tmp/packages.adb \
  "https://kmod.tatalvpai.vip/25.12/targets/x86/64/<dir>/packages.adb"
apk verify --keys-dir /tmp/k /tmp/packages.adb     # -> OK
apk adbdump /tmp/packages.adb | grep -c '^  - name:'
```

## 文件

| 文件 | 说明 |
| --- | --- |
| `.github/workflows/openwrt_core.yml` | 下载 → 解包 → 生成页面 → 推 `kmod` 分支 |
| `generate_index.py` | Caddy 风格列表页生成器（含中文使用说明） |
| `pages/` | `browse.css`、`browse.js`、`favicon.ico` |
