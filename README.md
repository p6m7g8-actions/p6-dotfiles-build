# p6m7g8-actions/p6df-build

- [p6m7g8-actions/p6df-build](#p6m7g8-actionsp6df-build)
  - [Usage](#usage)

## Usage

```yaml
      - name: Build
        uses: p6m7g8-actions/p6df-build@main
        with:
          gh_token: ${{ secrets.GITHUB_TOKEN }}
```

For a private module whose `ModuleDeps` include private repos that
`GITHUB_TOKEN` cannot read, set `deps_optional: "true"` so a failed
dependency clone warns instead of failing the build.
If the module's `t/` tests need those dependencies, also set `test: "false"`,
since the Test step runs against whatever was cloned.

```yaml
      - name: Build
        uses: p6m7g8-actions/p6df-build@main
        with:
          gh_token: ${{ secrets.GITHUB_TOKEN }}
          deps_optional: "true"
```
