# addon-ci

Shared CI for 42nd Design's World of Warcraft addons. Every addon repo calls one reusable workflow, so a
fix or a new check here reaches all of them.

## What it checks

1. **luacheck** over every tracked `.lua` file, using the addon's `.luacheckrc`. Catches syntax errors,
   misspelled or unlisted WoW API names, and unused variables.
2. **Smoke test** (`smoke/run.lua`). Loads the files listed in the TOC (including `<Script>` and
   `<Include>` in XML) against a fake client (`smoke/wow.lua`), then plays through `ADDON_LOADED`, login,
   zoning, entering and leaving combat, showing each options panel, and every slash command with `""`,
   `"help"` and an unknown argument. It runs once per class. Any Lua error fails the build.
3. **The addon's own tests**, if it sets `test-command`.

The fake client knows the common API (units, timers, frames, Settings, string helpers, bag and mail
constants). Any other CamelCase global (`GetFoo`, `C_Bar`) is a stub: you can call it (it returns nil),
index it, and concatenate it. Any other ALL_CAPS global is nil, as a missing constant or optional addon
(`CUSTOM_CLASS_COLORS`) is in game. `LibStub` starts nil so embedded libraries load for real. So the smoke test finds the
addon's own runtime errors, such as a nil field in a slash command or an error on one class's code path.
It can't tell you the addon *behaves* right in game. For that, write scenario tests (see ForeverTrack's
`tests/run.lua`) and test in game.

## Templates

`templates/` holds the standard files for a new addon repo: `check.yml` and `release.yml` (for
`.github/workflows/`), `luacheckrc` (`.luacheckrc`) and `pkgmeta` (`.pkgmeta`). Replace `MyAddon`.

## Add it to an addon

1. Copy `templates/check.yml` to `.github/workflows/check.yml`.
2. Copy `templates/luacheckrc` to `.luacheckrc` and list the WoW API the addon reads.
3. Make the release wait for it: see `templates/release-gate.md`.
4. Push. Fix what it finds.

Inputs (all optional): `toc`, `classes`, `smoke`, `smoke-setup`, `test-command`, `pip-packages`,
`working-directory`, `ci-ref`. See the top of `.github/workflows/check.yml`.

## When the fake isn't enough

Put a `tests/smoke_setup.lua` in the addon repo. It runs before the addon loads, with the fake client as
the global `AddonCI`:

```lua
AddonCI.player.class = "MAGE"           -- also: name, realm, level, faction, money, combat
AddonCI.noStub.Auctionator = true       -- make an optional dependency absent (nil, not a stub)
GetNumTrackingTypes = function() return 2 end   -- replace any API
AddonCI.afterSmoke = function()         -- extra steps after the standard run
  AddonCI.fire("BAG_UPDATE", 0)
  AddonCI.advance(5)
end
```

Helpers: `AddonCI.fire(event, ...)`, `AddonCI.advance(seconds)` runs due timers, `AddonCI.printed` holds
the addon's chat output, `AddonCI.panels` the registered options panels.

## Run it locally

```sh
lua path/to/addon-ci/smoke/run.lua MyAddon.toc DRUID [tests/smoke_setup.lua]
luacheck $(git ls-files '*.lua')
```

## Versions

Addons call `@v1`. For a change that could break an addon's CI, tag `v2` and move addons over one at a
time. For a fix, move the `v1` tag: `git tag -f v1 && git push -f origin v1`.

## License

MIT © 42nd Design LLC.
