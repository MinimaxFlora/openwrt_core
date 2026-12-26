#!/usr/bin/env bash
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root" || exit 1

pass=0
fail=0
check() {
    local name="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "ok - $name"
        pass=$((pass + 1))
    else
        echo "FAIL - $name"
        fail=$((fail + 1))
    fi
}
contains() { grep -Fq -- "$2" "$1"; }
not_contains() { ! grep -Fq -- "$2" "$1"; }

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

make_archive() {
    local version="$1" dest="$2"
    local stage="$tmp_dir/stage-$version"
    mkdir -p "$stage/$version"
    echo signed-index >"$stage/$version/packages.adb"
    echo apk >"$stage/$version/kmod-foo.apk"
    tar -zcf "$dest" -C "$stage" "$version"
}

extract_fixture() {
    local archive="$tmp_dir/x86_64-7.4-abc123-r1.tar.gz"
    make_archive "7.4~abc123-r1" "$archive"
    [[ "$(python3 scripts/extract-kmod.py "$archive" "$tmp_dir/out")" == "7.4~abc123-r1" ]] || return 1
    test -f "$tmp_dir/out/7.4~abc123-r1/packages.adb"
}
check "extract accepts a valid kmod archive" extract_fixture

extract_rejects() {
    local stage="$tmp_dir/evil"
    mkdir -p "$stage/7.4~abc123-r1"
    echo x >"$stage/7.4~abc123-r1/no-index.apk"
    tar -zcf "$tmp_dir/evil.tar.gz" -C "$stage" "7.4~abc123-r1"
    ! python3 scripts/extract-kmod.py "$tmp_dir/evil.tar.gz" "$tmp_dir/evil-out" >/dev/null 2>&1 || return 1
    python3 - "$tmp_dir/evil-path.tar.gz" <<'PY'
import io
import sys
import tarfile

with tarfile.open(sys.argv[1], "w:gz") as tar:
    data = b"x"
    info = tarfile.TarInfo("../7.4~abc123-r1/packages.adb")
    info.size = len(data)
    tar.addfile(info, io.BytesIO(data))
PY
    ! python3 scripts/extract-kmod.py "$tmp_dir/evil-path.tar.gz" "$tmp_dir/evil-out2" >/dev/null 2>&1
}
check "extract rejects missing index and unsafe paths" extract_rejects

sync_fixture() {
    local bin="$tmp_dir/fakebin"
    local bare="$tmp_dir/remote.git"
    local archive="$tmp_dir/release/x86_64-7.4-abc123-r1.tar.gz"
    mkdir -p "$bin" "$(dirname "$archive")"
    make_archive "7.4~abc123-r1" "$archive"
    cat >"$bin/gh" <<FAKE
#!/usr/bin/env bash
if [[ "\$1" == "api" ]]; then
    [[ "\${FAKE_GH_RESULT:-ok}" == "ok" ]] && exit 0
    echo "gh: Not Found (HTTP 404)" >&2
    exit 1
fi
while [[ \$# -gt 0 ]]; do
    if [[ "\$1" == "--dir" ]]; then
        cp "$archive" "\$2/"
    fi
    shift
done
FAKE
    chmod +x "$bin/gh"
    git init -q --bare "$bare"
    local out="$tmp_dir/sync-out"
    : >"$out"
    PATH="$bin:$PATH" GH_TOKEN=test GITHUB_REPOSITORY=MinimaxFlora/openwrt_core \
        REMOTE_URL="$bare" GITHUB_OUTPUT="$out" \
        bash scripts/sync-kmod.sh >/dev/null || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "version=7.4~abc123-r1" "$out" || return 1
    git --git-dir="$bare" ls-tree -r --name-only kmod >"$tmp_dir/tree" || return 1
    grep -qx "7.4~abc123-r1/packages.adb" "$tmp_dir/tree" || return 1
    grep -qx "key-build.pem" "$tmp_dir/tree" || return 1
    grep -qx "index.html" "$tmp_dir/tree" || return 1
    grep -qx "favicon.ico" "$tmp_dir/tree" || return 1
    ! grep -qx "browse.css" "$tmp_dir/tree" || return 1
    ! grep -qx "browse.js" "$tmp_dir/tree" || return 1
    ! git --git-dir="$bare" show kmod:index.html | grep -Fq 'href="browse.css"' || return 1
    ! git --git-dir="$bare" show kmod:index.html | grep -Fq 'href="browse.js"' || return 1
    [[ "$(git --git-dir="$bare" show kmod:CNAME)" == "kmod.tatalvpai.vip" ]] || return 1
    git --git-dir="$bare" show kmod:index.html | grep -q "kmod.tatalvpai.vip/key-build.pem" || return 1
    : >"$out"
    PATH="$bin:$PATH" GH_TOKEN=test GITHUB_REPOSITORY=MinimaxFlora/openwrt_core \
        REMOTE_URL="$bare" GITHUB_OUTPUT="$out" \
        bash scripts/sync-kmod.sh >/dev/null || return 1
    grep -qx "changed=false" "$out" || return 1
    : >"$out"
    PATH="$bin:$PATH" FAKE_GH_RESULT=missing GH_TOKEN=test \
        GITHUB_REPOSITORY=MinimaxFlora/openwrt_core REMOTE_URL="$bare" \
        GITHUB_OUTPUT="$out" bash scripts/sync-kmod.sh >/dev/null || return 1
    grep -qx "published=false" "$out"
}
check "sync publishes, is idempotent, and tolerates a missing release" sync_fixture

pages_index_fixture() {
    local site="$tmp_dir/pages-site"
    mkdir -p "$site/7.4~abc123-r1"
    echo signed-index >"$site/7.4~abc123-r1/packages.adb"
    echo pem >"$site/key-build.pem"
    echo css >"$site/browse.css"
    echo js >"$site/browse.js"
    : >"$site/.nojekyll"
    echo kmod.tatalvpai.vip >"$site/CNAME"
    echo ico >"$site/favicon.ico"
    python3 .github/pages/make_index.py "$site" kmod.tatalvpai.vip kmod \
        >/dev/null || return 1
    grep -Fq 'href="key-build.pem"' "$site/index.html" || return 1
    grep -Fq 'href="7.4~abc123-r1/"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.css"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.js"' "$site/index.html" || return 1
    ! grep -Fq 'href=".nojekyll"' "$site/index.html" || return 1
    ! grep -Fq 'href="CNAME"' "$site/index.html" || return 1
    ! grep -Fq 'href="favicon.ico"' "$site/index.html" || return 1
    grep -Fq '<style>' "$site/index.html" || return 1
    grep -Fq '<script>' "$site/index.html" || return 1
    grep -Fq 'href="/favicon.ico"' "$site/index.html"
}
check "pages index hides listing assets but inlines css and js" pages_index_fixture
check "sync does not copy listing css" not_contains scripts/sync-kmod.sh "pages/browse.css"
check "sync does not copy listing js" not_contains scripts/sync-kmod.sh "pages/browse.js"
check "sync drops stale listing assets" contains scripts/sync-kmod.sh "rm -f \"\$site/browse.css\" \"\$site/browse.js\""
check "sync downloads from kmod-snapshot" contains scripts/sync-kmod.sh "kmod-snapshot"
check "sync source is OpenWrt-Action" contains scripts/sync-kmod.sh "MinimaxFlora/OpenWrt-Action"
check "feed domain is fixed" contains scripts/sync-kmod.sh "kmod.tatalvpai.vip"
check "workflow has no schedule" not_contains .github/workflows/sync.yml "schedule:"
check "workflow deploys to Cloudflare Pages" contains .github/workflows/sync.yml "pages deploy . --project-name=kmod"
check "workflow listens for sync dispatch" contains .github/workflows/sync.yml "types: [sync]"
check "workflow deploys the kmod branch" contains .github/workflows/sync.yml "ref: kmod"
check "no api site in this repository" not_contains .github/workflows/sync.yml "api.tatalvpai.vip"
check "feed key exists" test -s .github/keys/key-build.pem
check "banner exists" test -s assets/banner.jpg

echo
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
