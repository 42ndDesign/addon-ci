In `.github/workflows/release.yml`, run the check before packaging:

```yaml
jobs:
  check:
    uses: ./.github/workflows/check.yml

  release:
    needs: check
    runs-on: ubuntu-latest
    # ...existing steps
```

Add `tests` and `.luacheckrc` to the `ignore:` list in `.pkgmeta` so they stay out of the zip.
