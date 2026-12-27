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

# Vermagic folders from every target share one feed root; the hash in
# each folder name keeps targets from colliding.
sources=("kmod-snapshot:x86_64" "kmod-mediatek_filogic:mediatek_filogic")
versions=()
for source in "${sources[@]}"; do
    release_tag="${source%%:*}"
    prefix="${source#*:}"
    # A missing release means that target published no kmods yet; that
    # is a wait state, not a failure worth turning the workflow red.
    if ! output="$(gh api --silent "repos/$source_repo/releases/tags/$release_tag" 2>&1)"; then
        if grep -q "404" <<<"$output"; then
            echo "::notice::$source_repo has no $release_tag release yet; skipping $prefix"
            continue
        fi
        echo "error: release check failed for $release_tag: $output" >&2
        exit 1
    fi

    mkdir -p "$work/download-$prefix"
    gh release download "$release_tag" --repo "$source_repo" \
        --pattern "$prefix-*.tar.gz" --dir "$work/download-$prefix"
    shopt -s nullglob
    archives=("$work/download-$prefix/$prefix"-*.tar.gz)
    if [[ "${#archives[@]}" -ne 1 ]]; then
        echo "error: expected exactly one $prefix kmod archive in $release_tag, got ${#archives[@]}" >&2
        exit 1
    fi
    archive_name="$(basename "${archives[0]}")"
    if [[ ! "$archive_name" =~ ^$prefix-[0-9]+\.[0-9]+-[0-9a-f]+-r[0-9]+\.tar\.gz$ ]]; then
        echo "error: unexpected archive name: $archive_name" >&2
        exit 1
    fi

    mkdir -p "$work/extract-$prefix"
    version="$(python3 "$repo_root/scripts/extract-kmod.py" "${archives[0]}" "$work/extract-$prefix")"
    echo "syncing $prefix kmod feed for kernel $version"
    versions+=("$prefix:$version")
done

if [[ "${#versions[@]}" -eq 0 ]]; then
    echo "::notice::no kmod release published yet; nothing to sync"
    emit changed false
    emit published false
    exit 0
fi

site="$work/site"
if git clone -q --depth 1 --branch "$site_branch" "$remote_url" "$site" 2>/dev/null; then
    echo "cloned existing $site_branch branch"
else
    mkdir -p "$site"
    git -C "$site" init -q -b "$site_branch"
    git -C "$site" remote add origin "$remote_url"
fi

# Old kernel folders stay: routers on older firmware still need them.
version_names=()
for entry in "${versions[@]}"; do
    prefix="${entry%%:*}"
    version="${entry#*:}"
    version_names+=("$version")
    rm -rf "${site:?}/${version:?}"
    cp -a "$work/extract-$prefix/$version" "$site/"
done
cp "$repo_root/.github/keys/key-build.pem" "$site/"
# Listing CSS/JS are inlined into index.html; drop stale copies.
rm -f "$site/browse.css" "$site/browse.js"
cp "$repo_root/.github/pages/favicon.ico" "$site/"
printf '%s\n' "$domain" >"$site/CNAME"
# Asset mtimes would otherwise change the listing on every sync.
touch -r "$site/${version_names[0]}/packages.adb" "$site/key-build.pem" \
    "$site/favicon.ico"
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
    emit version "${version_names[*]}"
    exit 0
fi
git commit -q -m "kmod: ${version_names[*]}"
git push -q origin "$site_branch"
emit changed true
emit published true
emit version "${version_names[*]}"
