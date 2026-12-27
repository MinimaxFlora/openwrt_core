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
    local version="$1" dest="$2" content="${3:-apk}"
    local stage="$tmp_dir/stage-$version"
    mkdir -p "$stage/$version"
    echo signed-index >"$stage/$version/packages.adb"
    echo "$content" >"$stage/$version/kmod-foo.apk"
    tar -zcf "$dest" -C "$stage" "$version"
}

make_release() {
    local releases="$1" tag="$2" archive="$3" version="$4" content="${5:-apk}"
    mkdir -p "$releases/$tag"
    make_archive "$version" "$releases/$tag/$archive" "$content"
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
pattern=""
dir=""
shift 3
while [[ $# -gt 0 ]]; do
    case "$1" in
    --pattern)
        pattern="$2"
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
matches=("$FAKE_RELEASE_DIR/$tag"/$pattern)
[[ "${#matches[@]}" -gt 0 ]] || exit 1
cp "${matches[@]}" "$dir/"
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

dual_sync_fixture() {
    local bin="$tmp_dir/dual-bin"
    local bare="$tmp_dir/dual-remote.git"
    local releases="$tmp_dir/dual-releases"
    local out="$tmp_dir/dual-out"
    setup_fake_gh "$bin"
    make_release "$releases" kmod-snapshot \
        x86_64-7.4-abc123-r1.tar.gz "7.4~abc123-r1"
    make_release "$releases" kmod-mediatek_filogic \
        mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    grep -qx "version=7.4~abc123-r1 7.4~def456-r1" "$out" || return 1
    git --git-dir="$bare" ls-tree -r --name-only kmod >"$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~abc123-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~def456-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "key-build.pem" "$tmp_dir/dual-tree" || return 1
    grep -qx "index.html" "$tmp_dir/dual-tree" || return 1
    grep -qx "favicon.ico" "$tmp_dir/dual-tree" || return 1
    ! grep -qx "browse.css" "$tmp_dir/dual-tree" || return 1
    ! grep -qx "browse.js" "$tmp_dir/dual-tree" || return 1
    ! git --git-dir="$bare" show kmod:index.html | grep -Fq 'href="browse.css"' || return 1
    ! git --git-dir="$bare" show kmod:index.html | grep -Fq 'href="browse.js"' || return 1
    git --git-dir="$bare" show kmod:index.html | grep -Fq 'href="7.4~abc123-r1/"' || return 1
    git --git-dir="$bare" show kmod:index.html | grep -Fq 'href="7.4~def456-r1/"' || return 1
    [[ "$(git --git-dir="$bare" show kmod:CNAME)" == "kmod.tatalvpai.vip" ]] || return 1
    git --git-dir="$bare" show kmod:index.html | grep -q "kmod.tatalvpai.vip/key-build.pem" || return 1
    run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    grep -qx "changed=false" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    # A newer x86 vermagic accumulates; older folders of both targets stay.
    rm "$releases/kmod-snapshot/x86_64-7.4-abc123-r1.tar.gz"
    make_release "$releases" kmod-snapshot \
        x86_64-7.4-fff000-r1.tar.gz "7.4~fff000-r1"
    run_sync "$bin" "$bare" "$releases" "kmod-mediatek_filogic" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "version=7.4~fff000-r1" "$out" || return 1
    git --git-dir="$bare" ls-tree -r --name-only kmod >"$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~abc123-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~def456-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~fff000-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    # Republishing the same vermagic replaces only that folder.
    make_release "$releases" kmod-mediatek_filogic \
        mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1" apk2
    run_sync "$bin" "$bare" "$releases" "kmod-snapshot" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    [[ "$(git --git-dir="$bare" show "kmod:7.4~def456-r1/kmod-foo.apk")" == "apk2" ]] || return 1
    git --git-dir="$bare" ls-tree -r --name-only kmod >"$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~abc123-r1/packages.adb" "$tmp_dir/dual-tree" || return 1
    grep -qx "7.4~fff000-r1/packages.adb" "$tmp_dir/dual-tree"
}
check "sync merges both targets, is idempotent, and accumulates" dual_sync_fixture

single_target_fixture() {
    local bin="$tmp_dir/single-bin"
    local releases="$tmp_dir/single-releases"
    local out="$tmp_dir/single-out"
    setup_fake_gh "$bin"
    make_release "$releases" kmod-snapshot \
        x86_64-7.4-abc123-r1.tar.gz "7.4~abc123-r1"
    make_release "$releases" kmod-mediatek_filogic \
        mediatek_filogic-7.4-def456-r1.tar.gz "7.4~def456-r1"
    local bare="$tmp_dir/x86-only.git"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "kmod-mediatek_filogic" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    grep -qx "version=7.4~abc123-r1" "$out" || return 1
    git --git-dir="$bare" ls-tree -r --name-only kmod >"$tmp_dir/single-tree" || return 1
    grep -qx "7.4~abc123-r1/packages.adb" "$tmp_dir/single-tree" || return 1
    ! grep -qx "7.4~def456-r1/packages.adb" "$tmp_dir/single-tree" || return 1
    bare="$tmp_dir/mediatek-only.git"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" "kmod-snapshot" "$out" || return 1
    grep -qx "changed=true" "$out" || return 1
    grep -qx "published=true" "$out" || return 1
    grep -qx "version=7.4~def456-r1" "$out" || return 1
    git --git-dir="$bare" ls-tree -r --name-only kmod >"$tmp_dir/single-tree" || return 1
    grep -qx "7.4~def456-r1/packages.adb" "$tmp_dir/single-tree" || return 1
    ! grep -qx "7.4~abc123-r1/packages.adb" "$tmp_dir/single-tree" || return 1
    bare="$tmp_dir/both-missing.git"
    git init -q --bare "$bare"
    run_sync "$bin" "$bare" "$releases" \
        "kmod-snapshot kmod-mediatek_filogic" "$out" || return 1
    grep -qx "changed=false" "$out" || return 1
    grep -qx "published=false" "$out" || return 1
    ! git --git-dir="$bare" rev-parse -q --verify refs/heads/kmod >/dev/null
}
check "one missing release still syncs, both missing waits" single_target_fixture

malformed_mediatek_fixture() {
    local bin="$tmp_dir/bad-bin"
    local bare="$tmp_dir/bad-remote.git"
    local releases="$tmp_dir/bad-releases"
    local out="$tmp_dir/bad-out"
    local stage="$tmp_dir/bad-stage"
    setup_fake_gh "$bin"
    make_release "$releases" kmod-snapshot \
        x86_64-7.4-abc123-r1.tar.gz "7.4~abc123-r1"
    mkdir -p "$stage/7.4~badbad-r1" "$releases/kmod-mediatek_filogic"
    echo x >"$stage/7.4~badbad-r1/no-index.apk"
    tar -zcf "$releases/kmod-mediatek_filogic/mediatek_filogic-7.4-badbad-r1.tar.gz" \
        -C "$stage" "7.4~badbad-r1"
    git init -q --bare "$bare"
    ! run_sync "$bin" "$bare" "$releases" "" "$out" || return 1
    ! git --git-dir="$bare" rev-parse -q --verify refs/heads/kmod >/dev/null
}
check "malformed mediatek archive fails before touching the branch" malformed_mediatek_fixture

pages_index_fixture() {
    local site="$tmp_dir/pages-site"
    mkdir -p "$site/7.4~abc123-r1" "$site/7.4~def456-r1"
    echo signed-index >"$site/7.4~abc123-r1/packages.adb"
    echo signed-index >"$site/7.4~def456-r1/packages.adb"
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
    grep -Fq 'href="7.4~def456-r1/"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.css"' "$site/index.html" || return 1
    ! grep -Fq 'href="browse.js"' "$site/index.html" || return 1
    ! grep -Fq 'href=".nojekyll"' "$site/index.html" || return 1
    ! grep -Fq 'href="CNAME"' "$site/index.html" || return 1
    ! grep -Fq 'href="favicon.ico"' "$site/index.html" || return 1
    grep -Fq '<style>' "$site/index.html" || return 1
    grep -Fq '<script>' "$site/index.html" || return 1
    grep -Fq 'href="/favicon.ico"' "$site/index.html"
}
check "pages index lists every kernel folder, hides listing assets" pages_index_fixture
check "sync does not copy listing css" not_contains scripts/sync-kmod.sh "pages/browse.css"
check "sync does not copy listing js" not_contains scripts/sync-kmod.sh "pages/browse.js"
check "sync drops stale listing assets" contains scripts/sync-kmod.sh "rm -f \"\$site/browse.css\" \"\$site/browse.js\""
check "sync downloads from kmod-snapshot" contains scripts/sync-kmod.sh "kmod-snapshot"
check "sync downloads from kmod-mediatek_filogic" contains scripts/sync-kmod.sh "kmod-mediatek_filogic"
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
