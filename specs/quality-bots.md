# Quality bots

## Goal

Two bots that act on pull requests without becoming a second gate: Reviewdog
posts RuboCop offenses on the diff and on every pushed commit, and self-hosted
Renovate keeps `Gemfile.lock` and the workflow actions current. `ruby bin/ci`
stays the only thing that can fail a merge.

## Non-goals

- No second linter: `bin/ci` already runs RuboCop, Brakeman, bundler-audit and
  importmap audit. Reviewdog only re-reports RuboCop findings where a reviewer
  reads them.
- No `reviewdog/action-setup` step; `reviewdog/action-rubocop` installs the
  reviewdog binary itself.
- No Dockerfile or Node manager; the Dockerfile has no dependency worth
  tracking until the dead yarn lines are removed.
- No app, schema, route or test change.

## Acceptance checks

```
ruby bin/ci                                                # exit 0, unchanged
ruby -ryaml -e "YAML.load_file('.github/workflows/reviewdog.yml')"   # exit 0
ruby -ryaml -e "YAML.load_file('.github/workflows/renovate.yml')"    # exit 0
ruby -rjson -e "JSON.parse(File.read('renovate.json'))"              # exit 0
ruby bin/rubocop                                            # 43 files, no offenses
```

## Files expected to change

- `.github/workflows/reviewdog.yml` — new; runs on `push` and `pull_request`,
  reports through `github-pr-review` on a pull request and `github-pr-check` on
  a push, never fails the run.
- `.github/workflows/renovate.yml` — new; weekly schedule, `RENOVATE_TOKEN`.
- `renovate.json` — new; repo-level config, bundler and github-actions managers.
- `.github/workflows/ci.yml` — drop the two placeholder steps that ran Reviewdog
  setup and Renovate with no arguments on every push.
- `.github/dependabot.yml` — deleted; Renovate replaces it.
- `AGENTS.md` — stack table and §4 note point at Renovate, not Dependabot.

## Impact

- `push` and `pull_request` events now run two extra jobs. Both are independent
  of `bin/ci`. A pull request from a branch in this repository fires the push
  job too, so it runs twice.
- Renovate needs a repository secret `RENOVATE_TOKEN`: a classic PAT with `repo`
  and `workflow` scope, because the `github-actions` manager rewrites files under
  `.github/workflows`. Without it the scheduled job fails and opens no PRs.
- Removing Dependabot means no dependency PRs until that secret exists.
- Reviewdog needs `pull-requests: write` for inline comments and `checks: write`
  for the commit check run. A fork PR gets a read-only token and the reviewer
  step fails; nothing is annotated.
- Nothing at runtime changes: no migration, no deploy, no route.

## Risks

- Two bot checks outside `bin/ci` can rot unnoticed. Each workflow is validated
  by parsing it, and their failure is visible in the Actions tab, not in the gate.
- Renovate's first run pins every `uses:` to a commit SHA via
  `helpers:pinGitHubActionDigests`, so expect one large actions PR.
- `fail_level: none` on Reviewdog is deliberate: a second red X for an offense
  `bin/ci` already reported teaches nobody anything.
