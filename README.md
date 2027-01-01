# p6m7g8-actions/p6-dotfiles-build

- [p6m7g8-actions/p6-dotfiles-build](#p6m7g8-actionsp6-dotfiles-build)
  - [Usage](#usage)

## Usage

```yaml
      - name: Build
        uses: p6m7g8-actions/p6-dotfiles-build@main
        with:
          gh_token: ${{ secrets.GITHUB_TOKEN }}
```

Module dependencies from `p6m7g8-dotfiles` are cloned to `./<repo>`, which is where
the Test step's `P6_DFZ_SRC_P6M7G8_DOTFILES_DIR=.` resolves them. Deps from
any other owner are cloned to `./<owner>/<repo>`, so two deps that share a
repo name do not collide.

For a private module whose dependencies include private repos that
`GITHUB_TOKEN` cannot read, set `deps_optional: "true"` so a failed
dependency clone warns instead of failing the build.
If the module's `t/` tests need those dependencies, also set `test: "false"`,
since the Test step runs against whatever was cloned.

```yaml
      - name: Build
        uses: p6m7g8-actions/p6-dotfiles-build@main
        with:
          gh_token: ${{ secrets.GITHUB_TOKEN }}
          deps_optional: "true"
```

## Credential file name check

After checkout, the action lists the module's tracked files and its untracked,
non-ignored files and flags credential-like **names** (paths only, file contents
are never read or printed): basename `credentials*`, `*.tfrc.json`, `auth.json`,
`oauth_creds.json`, `id_*`, `*.pem`, `.npmrc`, or any path with a `cli/cache/`
segment. Cloned dependencies are separate git repos and are not inspected.

The `credential_check` input selects the mode:

- `warn` (default): print `::warning file=...::` annotations, never fail.
- `enforce`: print `::error file=...::` annotations and fail the build on a match.
- `off`: skip the check.

```yaml
      - name: Build
        uses: p6m7g8-actions/p6-dotfiles-build@main
        with:
          gh_token: ${{ secrets.GITHUB_TOKEN }}
          credential_check: warn
```
