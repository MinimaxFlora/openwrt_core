#!/usr/bin/env bash
# Sync the kmod release archives into the kmod Pages branch.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source_repo="${SOURCE_REPO:-MinimaxFlora/OpenWrt-Action}"
site_branch="${SITE_BRANCH:-kmod}"
domain="${FEED_DOMAIN:-kmod.tatalvpai.vip}"
: "${GH_TOKEN:?GH_TOKEN is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"
remote_url="${REMOTE_URL:-https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git}"

emit() {
    echo "$1=$2"
    if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
        echo "$1=$2" >>"$GITHUB_OUTPUT"
    fi
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# One fixed release holds every architecture and every kernel version;
# old archives stay in it, so all of them sync on every run.
release_tag="kmod-snapshot"
arches=("x86_64" "mediatek_filogic" "qualcommax_ipq60xx_6m" "qualcommax_ipq60xx")
# A missing release means no kmods were published yet; that is a wait
# state, not a failure worth turning the workflow red.
if ! output="$(gh api --silent "repos/$source_repo/releases/tags/$release_tag" 2>&1)"; then
    if grep -q "404" <<<"$output"; then
        echo "::notice::$source_repo has no $release_tag release yet; nothing to sync"
        emit changed false
        emit published false
        exit 0
    fi
    echo "error: release check failed for $release_tag: $output" >&2
    exit 1
fi

mkdir -p "$work/download"
gh release download "$release_tag" --repo "$source_repo" \
    --pattern "x86_64-*.tar.gz" --pattern "mediatek_filogic-*.tar.gz" \
    --pattern "qualcommax_ipq60xx_6m-*.tar.gz" \
    --pattern "qualcommax_ipq60xx-*.tar.gz" \
    --dir "$work/download"

# Validate every archive before touching the branch, so a malformed
# release can never half-publish.
entries=()
shopt -s nullglob
for arch in "${arches[@]}"; do
    for archive in "$work/download/$arch"-*.tar.gz; do
        archive_name="$(basename "$archive")"
        if [[ ! "$archive_name" =~ ^$arch-([0-9]+\.[0-9]+)-([0-9a-f]+)-(r[0-9]+)\.tar\.gz$ ]]; then
            echo "error: unexpected archive name: $archive_name" >&2
            exit 1
        fi
        expected="${BASH_REMATCH[1]}~${BASH_REMATCH[2]}-${BASH_REMATCH[3]}"
        extract_dir="$work/extract/${archive_name%.tar.gz}"
        mkdir -p "$extract_dir"
        version="$(python3 "$repo_root/scripts/extract-kmod.py" "$archive" "$extract_dir")"
        # The folder inside must be the kernel the file name promises,
        # or routers would fetch modules for the wrong vermagic.
        if [[ "$version" != "$expected" ]]; then
            echo "error: $archive_name holds $version, expected $expected" >&2
            exit 1
        fi
        echo "syncing $arch kmod feed for kernel $version"
        entries+=("$arch/$version")
    done
done
if [[ "${#entries[@]}" -eq 0 ]]; then
    echo "error: no kmod archives in $release_tag" >&2
    exit 1
fi

site="$work/site"
if git clone -q --depth 1 --branch "$site_branch" "$remote_url" "$site" 2>/dev/null; then
    echo "cloned existing $site_branch branch"
else
    mkdir -p "$site"
    git -C "$site" init -q -b "$site_branch"
    git -C "$site" remote add origin "$remote_url"
fi

for arch in "${arches[@]}"; do
    mkdir -p "$site/$arch"
done
# Root-level version folders predate the per-arch layout and are x86_64;
# move them under x86_64/ instead of deleting, old firmware needs them.
for dir in "$site"/*/; do
    name="$(basename "$dir")"
    if [[ "$name" =~ ^[0-9]+\.[0-9]+~[0-9a-f]+-r[0-9]+$ ]]; then
        if [[ -d "$site/x86_64/$name" ]]; then
            # Already migrated or synced: that copy wins and the root
            # one is a stale duplicate of content that stays published.
            rm -rf "${site:?}/${name:?}"
        else
            mv "$dir" "$site/x86_64/$name"
        fi
        echo "migrated $name to x86_64/$name"
    fi
done
# Old kernel folders stay forever: only add new ones or refresh the
# same arch/version in place, never delete another version.
for entry in "${entries[@]}"; do
    arch="${entry%%/*}"
    version="${entry#*/}"
    rm -rf "${site:?}/${arch:?}/${version:?}"
    cp -a "$work/extract/$arch-${version/\~/-}/$version" "$site/$arch/"
done
# Accumulated folders absent from the release get fresh clone mtimes
# every run; pin them so their listings stay byte-identical.
for arch in "${arches[@]}"; do
    for dir in "$site/$arch"/*/; do
        entry="$arch/$(basename "$dir")"
        synced=false
        for known in "${entries[@]}"; do
            [[ "$known" == "$entry" ]] && synced=true
        done
        if [[ "$synced" == false ]]; then
            find "$dir" -exec touch -d @946684800 {} +
        fi
    done
done
cp "$repo_root/.github/keys/key-build.pem" "$site/"
# Listing CSS/JS are inlined into index.html; drop stale copies.
rm -f "$site/browse.css" "$site/browse.js"
cp "$repo_root/.github/pages/favicon.ico" "$site/"
printf '%s\n' "$domain" >"$site/CNAME"
# Asset and folder mtimes would otherwise change the listing on every
# sync (index.html creation bumps folders) and defeat the check below.
touch -r "$site/${entries[0]}/packages.adb" "$site/key-build.pem" \
    "$site/favicon.ico" "$site/x86_64" "$site/mediatek_filogic" \
    "$site/qualcommax_ipq60xx_6m" "$site/qualcommax_ipq60xx"
# A target with no published version yet leaves its glob unmatched.
for adb in "$site"/x86_64/*/packages.adb "$site"/mediatek_filogic/*/packages.adb \
    "$site"/qualcommax_ipq60xx_6m/*/packages.adb \
    "$site"/qualcommax_ipq60xx/*/packages.adb; do
    [[ -e "$adb" ]] || continue
    touch -r "$adb" "$(dirname "$adb")"
done
: >"$site/.nojekyll"
python3 "$repo_root/.github/pages/make_index.py" "$site" "$domain" kmod

cd "$site"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git add -A
if git diff --cached --quiet; then
    echo "feed unchanged"
    emit changed false
    emit published true
    emit version "${entries[*]}"
    exit 0
fi
git commit -q -m "kmod: ${entries[*]}"
git push -q origin "$site_branch"
emit changed true
emit published true
emit version "${entries[*]}"
