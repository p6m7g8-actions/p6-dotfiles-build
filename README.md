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

### Accepting reviewed hits: `.credential-check-allow`

The default `warn` mode flags template files that only hold placeholder values
(for example a template `auth.json`). To accept such a file on purpose, commit a
`.credential-check-allow` file at the root of the repo being checked. Each entry
is a path glob and a required reason:

```text
# <path glob>  # <reason>
tmpl/example/auth.json  # template with placeholder values, no real credentials
fixtures/*.pem  # test keys generated for the unit tests
```

- The glob is matched as a shell `case` pattern against the full repo-relative
  path, so `*` also matches across `/`.
- The reason after `#` is required and must not be empty.
- Blank lines and lines that start with `#` are ignored.
- A match prints `::notice file=<path>::` with the reason and is not counted.
- A malformed entry (no reason) is ignored and reported with its line number as
  a `::warning` (`warn`) or `::error` (`enforce`, which also fails the build).
- No allow file means no change in behavior. `off` ignores the file.

## Tests

`sh test/credential-names-check.test.sh` builds temporary git repos and checks
the output and exit codes of `bin/credential-names-check.sh`. Set `CHECK_SH` to
pick the shell that runs the script under test (for example `CHECK_SH=dash`).
