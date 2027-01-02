#!/usr/bin/env bash
set -uo pipefail
# No grep -q on pipes: its early exit SIGPIPEs the producer under pipefail.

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
    local version="$1" dest="$2" content="${3:-apk}"
    local stage="$tmp_dir/stage-$version-$content"
    mkdir -p "$stage/$version"
    echo signed-index >"$stage/$version/packages.adb"
    echo "$content" >"$stage/$version/kmod-foo.apk"
    tar -zcf "$dest" -C "$stage" "$version"
}

# Every archive lives in the one kmod-snapshot release, old ones included.
make_release() {
    local releases="$1" archive="$2" version="$3" content="${4:-apk}"
    mkdir -p "$releases/kmod-snapshot"
    make_archive "$version" "$releases/kmod-snapshot/$archive" "$content"
}

setup_fake_gh() {
    local bin="$1"
    mkdir -p "$bin"
    cat >"$bin/gh" <<'FAKE'
#!/usr/bin/env bash
# FAKE_RELEASE_DIR holds <tag>/<archive>; FAKE_MISSING lists absent tags.
if [[ "$1" == "api" ]]; then
    tag="${3##*/}"
    for missing in ${FAKE_MISSING:-}; do
        if [[ "$missing" == "$tag" ]]; then
            echo "gh: Not Found (HTTP 404)" >&2
            exit 1
        fi
    done
    exit 0
fi
tag="$3"
patterns=()
dir=""
shift 3
while [[ $# -gt 0 ]]; do
    case "$1" in
    --pattern)
        patterns+=("$2")
        shift 2
        ;;
    --dir)
        dir="$2"
        shift 2
        ;;
    *) shift ;;
    esac
done
shopt -s nullglob
copied=0
for pattern in "${patterns[@]}"; do
    matches=("$FAKE_RELEASE_DIR/$tag"/$pattern)
    if [[ "${#matches[@]}" -gt 0 ]]; then
        cp "${matches[@]}" "$dir/"
        copied=1
    fi
done
[[ "$copied" -eq 1 ]]
FAKE
    chmod +x "$bin/gh"
}

run_sync() {
    local bin="$1" bare="$2" releases="$3" missing="$4" out="$5"
    : >"$out"
    PATH="$bin:$PATH" FAKE_RELEASE_DIR="$releases" FAKE_MISSING="$missing" \
        GH_TOKEN=test GITHUB_REPOSITORY=MinimaxFlora/openwrt_core \
        REMOTE_URL="$bare" GITHUB_OUTPUT="$out" \
        bash scripts/sync-kmod.sh >/dev/null
}

tree() { git --git-dir="$1" ls-tree -r --name-only kmod; }
show() { git --git-dir="$1" show "kmod:$2"; }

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

dual_arch_fixture() {
    local bin="$tmp_dir/dual-bin"
    local bare="$tmp_dir/dual-remote.git"
    local releases="$tmp_dir/dual-releases"
    local out="$tmp_dir/dual-out"
    setup_fake_gh "$bin"
    # Old and new kernel archives of both arches share the one release;
    # every one of them must sync, old assets are never dropped.
    make_release "$releases" x86_64-7.4-abc123-r1.tar.gz "7.4~abc123-r1"
    make_release "$releases" x86_64-7.4-fff000-r1.tar.gz "7.4~fff000-r1"
    make_release "$releases" mediatek_filogic-7.4-111aaa-r1.tar.gz "7.4~111aaa-r1"
    make_release "$releases" mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1"
    # 6m and standard share the vermagic string; only the prefix splits them.
    make_release "$releases" qualcommax_ipq60xx_6m-7.4-222bbb-r1.tar.gz "7.4~222bbb-r1"
    make_release "$releases" qualcommax_ipq60xx-7.4-222bbb-r1.tar.gz "7.4~222bbb-r1"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    grep -qx "version=x86_64/7.4~abc123-r1 x86_64/7.4~fff000-r1 mediatek_filogic/7.4~111aaa-r1 mediatek_filogic/7.4~def456-r1 qualcommax_ipq60xx_6m/7.4~222bbb-r1 qualcommax_ipq60xx/7.4~222bbb-r1" "$out" || return 1
    tree "$bare" >"$tmp_dir/dual-tree" || return 1
    grep -qx "x86_64/7.4~abc123-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "x86_64/7.4~fff000-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "mediatek_filogic/7.4~111aaa-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "mediatek_filogic/7.4~def456-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "key-build.pem" "$tmp_dir/dual-tree" || return 1
    grep -qx "index.html" "$tmp_dir/dual-tree" || return 1
    grep -qx "x86_64/index.html" "$tmp_dir/dual-tree" || return 1
    grep -qx "mediatek_filogic/index.html" "$tmp_dir/dual-tree" || return 1
    grep -qx "qualcommax_ipq60xx_6m/7.4~222bbb-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "qualcommax_ipq60xx_6m/index.html" "$tmp_dir/dual-tree" || return 1
    grep -qx "qualcommax_ipq60xx/7.4~222bbb-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "qualcommax_ipq60xx/index.html" "$tmp_dir/dual-tree" || return 1
    grep -qx "favicon.ico" "$tmp_dir/dual-tree" || return 1
    ! grep -qx "browse.css" "$tmp_dir/dual-tree" || return 1
    ! grep -qx "browse.js" "$tmp_dir/dual-tree" || return 1
    # No version folder may sit at the root any more.
    ! grep -q "^7\.4~" "$tmp_dir/dual-tree" || return 1
    show "$bare" index.html | grep -F 'href="x86_64/"' >/dev/null || return 1
    show "$bare" index.html | grep -F 'href="mediatek_filogic/"' >/dev/null || return 1
    show "$bare" index.html | grep -F 'href="qualcommax_ipq60xx/"' >/dev/null || return 1
    show "$bare" x86_64/index.html | grep -F 'href="7.4~abc123-r1/"' >/dev/null || return 1
    show "$bare" x86_64/index.html | grep -F 'href="7.4~fff000-r1/"' >/dev/null || return 1
    show "$bare" mediatek_filogic/index.html | grep -F 'href="7.4~def456-r1/"' >/dev/null || return 1
    [[ "$(show "$bare" CNAME)" == "kmod.tatalvpai.vip" ]] || return 1
    show "$bare" index.html | grep "kmod.tatalvpai.vip/key-build.pem" >/dev/null || return 1
    show "$bare" index.html | grep "DISTRIB_TARGET" >/dev/null || return 1
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=false" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    # Even if an old archive vanished upstream, its folder stays: sync
    # only adds or refreshes same-named folders, it never deletes.
    rm "$releases/kmod-snapshot/x86_64-7.4-abc123-r1.tar.gz" \
        "$releases/kmod-snapshot/mediatek_filogic-7.4-111aaa-r1.tar.gz"
    make_release "$releases" x86_64-7.4-999000-r1.tar.gz "7.4~999000-r1"
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    tree "$bare" >"$tmp_dir/dual-tree" || return 1
    grep -qx "x86_64/7.4~abc123-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "mediatek_filogic/7.4~111aaa-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "x86_64/7.4~999000-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    # Republishing the same vermagic replaces only that folder.
    make_release "$releases" mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1" apk2
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    [[ "$(show "$bare" "mediatek_filogic/7.4~def456-r1/kmod-foo.apk")" == "apk2" ]] || return 1
    tree "$bare" >"$tmp_dir/dual-tree" || return 1
    grep -qx "x86_64/7.4~abc123-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    # Accumulated folders absent from the release must not churn the
    # listing timestamps into a fresh commit on every sync.
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=false" "$out"
}
check "sync merges both arches and old assets, accumulates, never deletes" dual_arch_fixture

migration_fixture() {
    local bin="$tmp_dir/mig-bin"
    local bare="$tmp_dir/mig-remote.git"
    local releases="$tmp_dir/mig-releases"
    local out="$tmp_dir/mig-out"
    local seed="$tmp_dir/mig-seed"
    setup_fake_gh "$bin"
    make_release "$releases" x86_64-7.4-fff000-r1.tar.gz "7.4~fff000-r1"
    make_release "$releases" mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1"
    git init -q --bare "$bare"
    # Seed the pre-arch layout: old x86 vermagic folders at the root.
    git init -q -b kmod "$seed"
    mkdir -p "$seed/7.4~01d000-r1" "$seed/7.4~abc123-r1"
    echo old-index >"$seed/7.4~01d000-r1/packages.adb"
    echo old-apk >"$seed/7.4~01d000-r1/kmod-foo.apk"
    echo stale >"$seed/7.4~01d000-r1/index.html"
    echo abc-index >"$seed/7.4~abc123-r1/packages.adb"
    # An already-migrated copy of the same version wins over the root one.
    mkdir -p "$seed/x86_64/7.4~abc123-r1"
    echo dest-index >"$seed/x86_64/7.4~abc123-r1/packages.adb"
    echo pem >"$seed/key-build.pem"
    echo css >"$seed/browse.css"
    echo js >"$seed/browse.js"
    git -C "$seed" config user.name test
    git -C "$seed" config user.email test@example.com
    git -C "$seed" add -A
    git -C "$seed" commit -q -m seed
    git -C "$seed" push -q "$bare" kmod
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    tree "$bare" >"$tmp_dir/mig-tree" || return 1
    # Moved, not deleted: content survives under x86_64/, root is clean.
    grep -qx "x86_64/7.4~01d000-r1/packages.adb" "$tmp_dir/mig-tree" || return 1
    grep -qx "x86_64/7.4~abc123-r1/packages.adb" "$tmp_dir/mig-tree" || return 1
    ! grep -q "^7\.4~" "$tmp_dir/mig-tree" || return 1
    [[ "$(show "$bare" "x86_64/7.4~01d000-r1/kmod-foo.apk")" == "old-apk" ]] || return 1
    [[ "$(show "$bare" "x86_64/7.4~abc123-r1/packages.adb")" == "dest-index" ]] || return 1
    grep -qx "x86_64/7.4~fff000-r1/packages.adb" "$tmp_dir/mig-tree" || return 1
    grep -qx "mediatek_filogic/7.4~def456-r1/packages.adb" "$tmp_dir/mig-tree" || return 1
    ! grep -qx "browse.css" "$tmp_dir/mig-tree" || return 1
    ! grep -qx "browse.js" "$tmp_dir/mig-tree" || return 1
    show "$bare" index.html | grep -F 'href="x86_64/"' >/dev/null || return 1
    ! show "$bare" index.html | grep -F 'href="7.4~01d000-r1/"' >/dev/null || return 1
    show "$bare" x86_64/index.html | grep -F 'href="7.4~01d000-r1/"' >/dev/null || return 1
    # The migrated folder listing is regenerated for its new path.
    show "$bare" "x86_64/7.4~01d000-r1/index.html" | grep -F 'href="/x86_64/"' >/dev/null || return 1
    # A second run changes nothing: migration happens exactly once.
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=false" "$out"
}
check "root x86 folders migrate under x86_64/ and stay published" migration_fixture

single_arch_fixture() {
    local bin="$tmp_dir/single-bin"
    local releases="$tmp_dir/single-releases"
    local out="$tmp_dir/single-out"
    setup_fake_gh "$bin"
    make_release "$releases" x86_64-7.4-abc123-r1.tar.gz "7.4~abc123-r1"
    local bare="$tmp_dir/x86-only.git"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    grep -qx "version=x86_64/7.4~abc123-r1" "$out" || return 1
    tree "$bare" >"$tmp_dir/single-tree" || return 1
    grep -qx "x86_64/7.4~abc123-r1/packages.adb" "$tmp_dir/single-tree" || return 1
    grep -qx "mediatek_filogic/index.html" "$tmp_dir/single-tree" || return 1
    ! grep -q "^mediatek_filogic/7\.4~" "$tmp_dir/single-tree" || return 1
    rm "$releases/kmod-snapshot/x86_64-7.4-abc123-r1.tar.gz"
    make_release "$releases" mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1"
    bare="$tmp_dir/mediatek-only.git"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "version=mediatek_filogic/7.4~def456-r1" "$out" || return 1
    tree "$bare" >"$tmp_dir/single-tree" || return 1
    grep -qx "mediatek_filogic/7.4~def456-r1/packages.adb" "$tmp_dir/single-tree" || return 1
    grep -qx "x86_64/index.html" "$tmp_dir/single-tree" || return 1
    ! grep -q "^x86_64/7\.4~" "$tmp_dir/single-tree" || return 1
    bare="$tmp_dir/missing.git"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "kmod-snapshot" "$out" || return 1
    grep -qx "changed=false" "$out" || return 1
    grep -qx "published=false" "$out" || return 1
    ! git --git-dir="$bare" rev-parse -q --verify refs/heads/kmod >/dev/null
}
check "one arch alone syncs, missing release waits" single_arch_fixture

malformed_fixture() {
    local bin="$tmp_dir/bad-bin"
    local bare="$tmp_dir/bad-remote.git"
    local releases="$tmp_dir/bad-releases"
    local out="$tmp_dir/bad-out"
    local stage="$tmp_dir/bad-stage"
    setup_fake_gh "$bin"
    make_release "$releases" x86_64-7.4-abc123-r1.tar.gz "7.4~abc123-r1"
    mkdir -p "$stage/7.4~badbad-r1" "$releases/kmod-snapshot"
    echo x >"$stage/7.4~badbad-r1/no-index.apk"
    tar -zcf "$releases/kmod-snapshot/mediatek_filogic-7.4-badbad-r1.tar.gz" \
        -C "$stage" "7.4~badbad-r1"
    git init -q --bare "$bare"
    ! run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    ! git --git-dir="$bare" rev-parse -q --verify refs/heads/kmod >/dev/null || return 1
    # A folder that disagrees with its archive name is rejected too.
    rm "$releases/kmod-snapshot/mediatek_filogic-7.4-badbad-r1.tar.gz"
    make_release "$releases" mediatek_filogic-7.4-111111-r1.tar.gz "7.4~222222-r1"
    ! run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    ! git --git-dir="$bare" rev-parse -q --verify refs/heads/kmod >/dev/null
}
check "malformed archive fails before touching the branch" malformed_fixture

pages_index_fixture() {
    local site="$tmp_dir/pages-site"
    mkdir -p "$site/x86_64/7.4~abc123-r1" "$site/mediatek_filogic/7.4~def456-r1"
    echo signed-index >"$site/x86_64/7.4~abc123-r1/packages.adb"
    echo signed-index >"$site/mediatek_filogic/7.4~def456-r1/packages.adb"
    echo pem >"$site/key-build.pem"
    echo css >"$site/browse.css"
    echo js >"$site/browse.js"
    : >"$site/.nojekyll"
    echo kmod.tatalvpai.vip >"$site/CNAME"
    echo ico >"$site/favicon.ico"
    python3 .github/pages/make_index.py "$site" kmod.tatalvpai.vip kmod \
        >/dev/null || return 1
    grep -Fq 'href="key-build.pem"' "$site/index.html" || return 1
    grep -Fq 'href="x86_64/"' "$site/index.html" || return 1
    grep -Fq 'href="mediatek_filogic/"' "$site/index.html" || return 1
    grep -Fq 'href="7.4~abc123-r1/"' "$site/x86_64/index.html" || return 1
    grep -Fq 'href="7.4~def456-r1/"' "$site/mediatek_filogic/index.html" || return 1
    grep -Fq 'href="packages.adb"' "$site/x86_64/7.4~abc123-r1/index.html" || return 1
    grep -Fq 'href="/x86_64/"' "$site/x86_64/7.4~abc123-r1/index.html" || return 1
    grep -Fq 'href="/mediatek_filogic/7.4~def456-r1/"' \
        "$site/mediatek_filogic/7.4~def456-r1/index.html" || return 1
    grep -q "DISTRIB_TARGET" "$site/index.html" || return 1
    ! grep -Fq 'href="browse.css"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.js"' "$site/index.html" || return 1
    ! grep -Fq 'href=".nojekyll"' "$site/index.html" || return 1
    ! grep -Fq 'href="CNAME"' "$site/index.html" || return 1
    ! grep -Fq 'href="favicon.ico"' "$site/index.html" || return 1
    grep -Fq '<style>' "$site/index.html" || return 1
    grep -Fq '<script>' "$site/index.html" || return 1
    grep -Fq 'href="/favicon.ico"' "$site/index.html"
}
check "pages index lists arch then kernel folders, hides listing assets" pages_index_fixture
check "sync does not copy listing css" not_contains scripts/sync-kmod.sh "pages/browse.css"
check "sync does not copy listing js" not_contains scripts/sync-kmod.sh "pages/browse.js"
check "sync drops stale listing assets" contains scripts/sync-kmod.sh "rm -f \"\$site/browse.css\" \"\$site/browse.js\""
check "sync downloads from kmod-snapshot" contains scripts/sync-kmod.sh "kmod-snapshot"
check "sync has no second release" not_contains scripts/sync-kmod.sh "kmod-mediatek_filogic"
check "sync downloads both arch patterns" contains scripts/sync-kmod.sh '"mediatek_filogic-*.tar.gz"'
check "sync source is OpenWrt-Action" contains scripts/sync-kmod.sh "MinimaxFlora/OpenWrt-Action"
check "feed domain is fixed" contains scripts/sync-kmod.sh "kmod.tatalvpai.vip"
check "workflow has no schedule" not_contains .github/workflows/sync.yml "schedule:"
check "workflow deploys to Cloudflare Pages" contains .github/workflows/sync.yml "pages deploy . --project-name=kmod"
check "workflow listens for sync dispatch" contains .github/workflows/sync.yml "types: [sync]"
check "workflow deploys the kmod branch" contains .github/workflows/sync.yml "ref: kmod"
check "no api site in this repository" not_contains .github/workflows/sync.yml "api.tatalvpai.vip"
check "feed key exists" test -s .github/keys/key-build.pem
check "banner exists" test -s assets/banner.jpg
for readme in README.md README_zh_TW.md README_en.md README_ja.md README_ko.md; do
    for alert in WARNING IMPORTANT NOTE; do
        check "$readme has $alert alert" contains "$readme" "[!$alert]"
    done
done

echo
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
