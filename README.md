# github-action-terraform

Two composite actions that check Terraform code in our Terraform repositories, released together:

- [`tflint`](tflint/action.yml) runs TFLint, pinned and checksum-verified, on every directory below its working
  directory, as `tflint --recursive` does locally;
- [`validate`](validate/action.yml) runs `terraform init` without backend, `terraform validate` and `terraform test`
  in one directory.

Each calling repository keeps a short workflow of its own: its directories, `terraform fmt` as a plain step,
placeholders its providers need, runner, permissions and timeouts, and the job that carries its required check name. The
actions touch no backend or state; `terraform test` runs the test files' `run` blocks, which apply by default (see
[validate](#validate)).

## Lifecycle copies

Copied from [github-actions-template](https://github.com/nephosolutions/github-actions-template), which is their
canonical source: a change to one of them is made there first.

| File | What it does |
|------|--------------|
| `.github/workflows/pull-request.yaml` | Job **Pull Request Check**: the pull request's title is a Conventional Commit (or GitHub's `Revert "…"`), its description has a *Why* and a *What* section and at least 30 characters besides them. Bots are exempt from the description check, not the title check. |
| `.github/workflows/lint.yaml` | Jobs **actionlint** (lints the workflows) and **YAML Lint** (lints every YAML file against `.yamllint`), each running a NephoSolutions action pinned by SHA: [github-action-actionlint](https://github.com/nephosolutions/github-action-actionlint) and [github-action-yamllint](https://github.com/nephosolutions/github-action-yamllint), which hold the tools' pinned versions and checksums. The actionlint action needs `curl`, `tar`, `sha256sum` and `shellcheck` on the runner and fails without them, so it can't run in a `container:` job. |
| `.github/workflows/release.yaml` | Job **Release Please**: opens the release pull request and tags `vX.Y.Z`, as the repository's own release App. Skipped on template repositories. |
| `.github/dependabot.yml` | Weekly grouped update of the action pins, prefix `deps`, a 7-day cooldown except for `nephosolutions/*`. |
| `.github/CODEOWNERS` | `@nephosolutions/github-actions-maintainers` owns everything. |
| `.github/pull_request_template.md` | The *Why* and *What* sections the Pull Request Check asks for. |
| `.github/actionlint.yaml` | Declares the `ubuntu-26.04` runner label. Keep it: actionlint 1.7.12 reports the label as unknown without it, which fails the required `actionlint` check. |
| `.yamllint`, `.editorconfig` | Linter and editor settings. |
| `release-please-config.json`, `.release-please-manifest.json` | One package at the root, tags `vX.Y.Z` from 1.0.0, one `CHANGELOG.md`. `.github` is excluded, so a change to this repository's own CI cuts no release. |
| `REUSE.toml`, `LICENSES/Apache-2.0.txt` | Copyright and license of the files without an SPDX header (this README, the pull request template, the two JSON files, the `CHANGELOG.md` release-please creates), and the license text where [REUSE](https://reuse.software) looks for it. `LICENSE` holds the same text for GitHub. |

`Pull Request Check`, `actionlint` and `YAML Lint` are required checks on `main`, with `TFLint` and `Validate` from
[Tests](#tests), set in the organization's repository settings (managed as code). They are the job names, so rename a
job there first.

## Release App

The release job (`.github/workflows/release.yaml`) runs release-please as a GitHub App of this repository's own,
never with `GITHUB_TOKEN`:

- **Why an App:** a pull request opened with `GITHUB_TOKEN` doesn't start its checks until a maintainer approves them,
  so the release pull request's required checks would wait. And the tag ruleset below rejects tags from anyone else.
- **Why one per repository:** an App's private key can mint a token for every repository the App is installed on.
  With a shared App, anyone who can change a workflow in one repository could tag a release in another.

What the job needs:

1. **The App:** installed only on this repository, webhook off, with these repository permissions and no access to
   anything else:

   | Permission | Access | Used for |
   |------------|--------|----------|
   | Contents | Read and write | The release commit, tags and releases |
   | Pull requests | Read and write | The release pull request |
   | Issues | Read and write | release-please's labels (`autorelease: pending` / `tagged`) |
   | Metadata | Read-only | Always required |

   Deliberately no **Workflows** permission: with it, a leaked token could add a workflow that grants itself any
   `GITHUB_TOKEN` scope, OIDC included. release-please doesn't need it. The job requests exactly the three permissions
   above for its token, so an App without one of them fails when the token is created.
2. **The client ID** as the repository variable `RELEASE_PLEASE_CLIENT_ID`. It isn't secret.
3. **The private key** as the secret `RELEASE_PLEASE_PRIVATE_KEY` of an environment named `release` that only `main`
   may deploy from, admins included. Never as a repository secret: that reaches workflows on any branch, so anyone
   with push could mint an App token there.
4. **A ruleset covering all tags** (creation, update, deletion) whose only bypass actor besides admins is the App, so
   only merged code releases.

Until all of this is set up, the job fails on every push to `main` with a pointer to this section.

Maintainers in the nephosolutions organization follow its internal runbook for this setup.

## Usage

Pin the commit SHA of a release, with its version as a comment. A tag can be moved and a branch moves on its own; a
SHA runs exactly the code that was reviewed and released. Take the SHA of a `vX.Y.Z` tag from the releases, not a
commit in between:

```sh
git ls-remote https://github.com/nephosolutions/github-action-terraform.git refs/tags/v1.0.0
```

Both actions live in subdirectories of this repository and share its releases, so a caller uses the same SHA for
both: `nephosolutions/github-action-terraform/tflint@<sha>` and `nephosolutions/github-action-terraform/validate@<sha>`.

Give the calling workflow `permissions: {}` and each job `contents: read`; the actions need nothing more. Check out
the code first (`actions/checkout` with `persist-credentials: false`).

```yaml
permissions: {}

jobs:
  lint:
    name: Lint
    runs-on: ubuntu-26.04
    timeout-minutes: 15
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          persist-credentials: false

      - uses: hashicorp/setup-terraform@<sha> # vX.Y.Z
        with:
          terraform_version: 1.17.3
          terraform_wrapper: false

      - name: terraform fmt
        run: terraform fmt -check -diff -recursive

      - uses: nephosolutions/github-action-terraform/tflint@<sha> # v1.0.0

  validate:
    name: Validate ${{ matrix.root }}
    runs-on: ubuntu-26.04
    timeout-minutes: 20
    permissions:
      contents: read
    strategy:
      fail-fast: false
      matrix:
        root: [terraform]
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          persist-credentials: false

      - uses: nephosolutions/github-action-terraform/validate@<sha> # v1.0.0
        with:
          working-directory: ${{ matrix.root }}
          terraform-version: 1.17.3
          tf-token-app-terraform-io: ${{ secrets.TF_API_TOKEN }}
```

A matrix reports one check per directory. To keep one required check name that doesn't change with the directories,
add a job that `needs` the others, runs `if: always()` and fails when any of them failed or was cancelled, and
require that job.

### tflint

`tflint --init --recursive`, then `tflint --recursive`, in `working-directory`: TFLint's own behaviour, the same as a
local run, with no configuration of the action's.

**Each directory has its own configuration.** `--recursive` runs TFLint in each directory as `--chdir` does, and
there it reads only that directory's `.tflint.hcl`, or, without one, TFLint's built-in defaults (the `terraform`
ruleset with its `recommended` preset). A `.tflint.hcl` higher up, at the repository root say, doesn't apply to the
directories below it. A directory that needs other rules (a provider's ruleset, say) carries its own `.tflint.hcl`; to
share one file, symlink it into each such directory.

`--recursive` lints every directory below `working-directory` that holds Terraform files. It skips hidden
directories and doesn't follow symlinked directories: a module that is symlinked into several roots is linted once,
where it lives. A directory that shouldn't be linted with the others (legacy code, say) is left out by calling the
action once for each directory that should, each with its own `working-directory`.

The plugin cache is keyed on all `.tflint.hcl` files below `working-directory`. TFLint itself is pinned in
[`tflint/action.yml`](tflint/action.yml) with its checksum; Dependabot doesn't see that pin, so a new TFLint version is
a pull request here that changes both.

**Plugins come from public repositories.** On a cache miss, `tflint --init` downloads the plugins through the GitHub
API. The action gives it the job's own token as `GITHUB_TOKEN`, so the requests don't count against GitHub's low limit
for anonymous ones. That token is read-only and reaches only the calling repository, and no setting gives it access to
another one: a private repository's Actions access setting shares its actions and workflows, not its releases. So the
action can't install a ruleset from a private repository. Should one be needed, there are three ways: a token from a
GitHub App installed on that repository with `contents: read` only, created in the calling job and passed through an
input added for it (a minor release); making the ruleset's repository public; or a step before the action that puts the
plugin into `~/.tflint.d/plugins`, which `tflint --init` then leaves alone, skipping the checks of TFLint's own
download.

### validate

`terraform init -backend=false -input=false`, `terraform validate` and `terraform test` in `working-directory`, with
`terraform-version` installed. `terraform test` without test files reports `0 passed, 0 failed` and succeeds.

**`terraform test` applies by default.** A `run` block without `command = plan` applies its configuration and destroys
it again at the end, with whatever credentials the job holds. Mock the providers (`mock_provider`) or set
`command = plan` in the test files, and give the job no real credentials: placeholders only, as below.

**`lockfile`:** `readonly` (the default) passes `-lockfile=readonly`: init fails unless the committed
`.terraform.lock.hcl` already records every provider, with its checksums. That keeps a pull request from bringing in
a provider, or a provider version, that nobody reviewed in the lock file. `update` leaves the flag out, so init may
add providers to the lock file: it **allows unlocked providers in that repository's CI**. Use it only in a module
repository, which commits no lock file because its callers lock the providers.

**`tf-token-app-terraform-io`:** a token that reads modules from the private module registry on `app.terraform.io`. The
input is named after the environment variable Terraform reads it from, `TF_TOKEN_app_terraform_io`, which only the
`terraform init` step receives; `validate`, `test` and TFLint never see it. Pass it as a secret, by name
(`tf-token-app-terraform-io: ${{ secrets.TF_API_TOKEN }}`); if the calling job is in a reusable workflow, its caller
passes that secret by name too, never with `secrets: inherit`. A value from anywhere else (a token-exchange step's
output, say) must be masked where it's produced, by that step calling `::add-mask::` on it: the runner logs a step's
inputs and environment before the step runs, so masking inside this action would come too late. Leave it out when the
code uses no private modules. Never set `TF_TOKEN_app_terraform_io` in the job's `env:` instead: every step would see
it, and the action, which sets that variable for `init` from this input, can't keep it from `validate` and `test`.

Environment variables that only provider configurations read (placeholders for arguments that only the real runs
set, for example) belong to the calling job's `env:`; the action passes nothing of its own to them.

### Keeping the pin current

Dependabot's `github-actions` ecosystem proposes the next release's SHA and rewrites the version comment. Give it a
cooldown for third-party actions and exclude `nephosolutions/*` from it, so our own releases arrive without waiting:

```yaml
cooldown:
  default-days: 7
  exclude:
    - nephosolutions/*
```

## Interface

What callers depend on. Changing any of it incompatibly (a removed or renamed input or output, a new required input,
more permissions, a changed default) is a major release.

| Action | Input | Default | |
|--------|-------|---------|---|
| `tflint` | `working-directory` | `.` | The directory to lint recursively. |
| `validate` | `working-directory` | `.` | The Terraform root or module. |
| `validate` | `terraform-version` | (none, required) | An exact version, `X.Y.Z`. Anything else fails. |
| `validate` | `lockfile` | `readonly` | `readonly` or `update`. Anything else fails. |
| `validate` | `tf-token-app-terraform-io` | empty | The private module registry's token, from a secret. |

| Item | Value |
|------|-------|
| Outputs | none |
| Permissions the caller must grant | `contents: read`, for the checkout |
| Runner | `ubuntu-26.04` (Linux amd64: the TFLint checksum is for `linux_amd64`) |

## Tests

[`.github/workflows/test.yaml`](.github/workflows/test.yaml) runs both actions from the pull request
(`uses: ./tflint`, `uses: ./validate`) on their fixtures in `tests/`, with the public registry only and no token:

- **TFLint** lints `tests/tflint`, a root with its own `.tflint.hcl` and a local module with TFLint's defaults.
- **Validate** runs `tests/validate` with `lockfile: update`, which must pass. The fixture commits no lock file, so
  the next run, with `lockfile: readonly`, must fail; so must a run with an empty `terraform-version`. Both failures
  are asserted inside the job, which passes.

`TFLint` and `Validate` are required checks on `main`, next to `Pull Request Check`, `actionlint` and `YAML Lint`.

## Versions

The repository is released as a whole by [release-please](https://github.com/googleapis/release-please): tags
`vX.Y.Z` from 1.0.0 on, one `CHANGELOG.md`. Pull requests are squash-merged, so the pull request's title is the
commit message release-please reads; the Pull Request Check makes sure it's a Conventional Commit.

| Commit | Release | Use for |
|--------|---------|---------|
| `feat:` | minor | a new optional input or output, new behaviour that passes what passed before |
| `fix:` | patch | a fix |
| `deps:` | patch | updates of what callers run. Dependabot uses this prefix, so callers receive security fixes. |
| `feat!:`, `fix!:` or a `BREAKING CHANGE:` footer | major | an incompatible change of the [Interface](#interface) |
| `ci:`, `docs:`, `chore:`, `refactor:`, `style:`, `test:`, `build:` | none | the rest; not listed in the changelog |

**Dependabot `deps` bumps:** a bump of the pins in `tflint/` or `validate/` releases a patch, so callers receive it.
A bump of this repository's own CI in `.github` cuts no release.

**No release loops:** the actions use no other NephoSolutions action. Otherwise a release of one would be proposed to
the other, whose release would be proposed back, and so on.

### Reviewing a Dependabot pull request

The diff shows only the new SHA and version comment. Open the compare link in the pull request's description (or
`https://github.com/<owner>/<repo>/compare/<old-sha>...<new-sha>`) and read what changed in the action itself, and its
release notes; for a major update, check what callers must change. Never auto-merge the update of an action or
workflow that receives a secret or `id-token: write`.

## Contributing

- Branch off `main` and open a pull request with a Conventional Commit title and the template's *Why* and *What*.
  `main` takes changes only through a pull request that passes the required checks and has a code owner's approval
  of its last push; a new push dismisses earlier approvals. Pull requests are squash-merged. Admins can bypass the
  rules, but only through a pull request, where the bypass stays visible.
- Pin every action to a full commit SHA with its version as a comment, and run jobs on a fixed runner image
  (`ubuntu-26.04`), not `ubuntu-latest`.
- Give every workflow `permissions: {}` at the top, and each job only what it needs.
- Pass values into `run:` scripts through `env:`, never as `${{ }}` expressions inside the script.
- No job fails as its intended result: a negative test asserts the expected failure inside a job that itself
  succeeds, so every check on a pull request is green when the change is right. An action's test runs it in a step
  with `continue-on-error: true` and checks that step's `outcome`, after a run of the same action that passes.
- Never `pull_request_target`, and never `workflow_run` with secrets: both run with the base repository's secrets on
  code a pull request can influence.
- Run `actionlint` and `yamllint .` before pushing, the same as CI: errors fail, warnings (line length) only show.
  `.yamllint` exempts `.github/workflows/` from `line-length`: pinned `uses:` lines don't fit 120 characters, and
  actionlint checks those files.
