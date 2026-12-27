# github-workflows

Reusable GitHub Actions workflows for the repositories of [steled](https://github.com/steled).

| Workflow | What it does | Inputs |
|---|---|---|
| `renovate.yml` | self-hosted Renovate for the calling repository | `runner`, `log-level`, `config-file`, `pre-script`; secret `token` |
| `commitlint.yml` | Conventional Commits check | `node-version` |
| `changes.yml` | says whether relevant files changed | `paths`, `force`, `ref` |
| `ci-go-helm.yml` | lint, Helm lint and tests for a Go app with a chart | `chart-path`, `hostname`, `ref` |
| `semver-tag.yml` | tags the next version from the commits | `paths`, `scheme`, `breaking-footer`, `dry-run` |
| `release-image-chart.yml` | image and chart to GHCR, GitHub release, version references | `tag`, `chart-path`, `dry-run`, `helm-docs-version`; secret `bot-token` |
| `terraform.yml` | `terraform fmt`, TFLint, terraform-docs | `transcrypt`, `terraform-init`, `recursive`; secret `transcrypt-password` |

## Usage

Pin the full commit SHA and name the version, Renovate keeps both up to date:

```yaml
jobs:
  renovate:
    uses: steled/github-workflows/.github/workflows/renovate.yml@<commit-sha> # v1.0.0
    secrets:
      token: ${{ secrets.RENOVATE_TOKEN }}
```

Complete callers are in [examples](examples).

## Rules

- **No tag and no release without green tests.** `semver-tag.yml` and `release-image-chart.yml`
  do not test anything, call them only with `needs` on the tests.
- A called workflow cannot have more permissions than the calling job grants.
- The check name of a called job is `<calling job> / <called job>`. Make only the caller's own
  `✅ CI` job a required check.

## Versions

Every change of a shared workflow, script or default config on `main` is tagged once CI passed.
`fix` raises the patch, `feat` the minor, `!` the major version. Callers automerge patches only.

## Development

```bash
bash tests/test-scripts.sh
actionlint
```
