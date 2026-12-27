# Contributing

Thanks for helping improve openwrt_core. This repository only syncs and serves the signed kmod feed:
GitHub Actions workflows, shell scripts, and documentation. It does not
build firmware or sign packages.

## Before you start

- Read [`docs/ai-quickstart.md`](docs/ai-quickstart.md) for the repository map
  and hard constraints, and [`AGENTS.md`](AGENTS.md) for the rules that must
  not be broken.
- Search [existing issues](https://github.com/MinimaxFlora/openwrt_core/issues)
  before opening a new one.
- Firmware and kmod signing belong in
  [MinimaxFlora/OpenWrt-Action](https://github.com/MinimaxFlora/OpenWrt-Action),
  not here. This repository downloads every archive from its one
  `kmod-snapshot` release.

## Development

- Keep workflow files orchestration-only; put logic in `scripts/`.
- Never delete old kernel-version folders from the `kmod` branch;
  sync only adds folders or refreshes the same target/version.
- Comments are English only, one line, explaining why.
- Update all five READMEs together when user-facing behavior changes, keeping
  the same section order in every language.
- Keep action references on their latest major tags; Dependabot proposes
  updates weekly.

## Verification

Run the full local QC suite before opening a pull request:

```sh
bash tests/run.sh
shellcheck scripts/*.sh tests/*.sh
shfmt -i 4 -d scripts tests
actionlint
yamllint .github/ .yamllint.yml
```

The QC workflow runs the same checks on every push and pull request. It never
publishes the feed.
