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
3. **Type check** (`scripts/typecheck.sh`), if the addon has a `.luarc.json`. Runs
   [LuaLS](https://github.com/LuaLS/lua-language-server) against Ketho's WoW API and FrameXML annotations
   (the rules his VS Code "WoW API" extension shows, without VS Code) plus `annotations/forever.lua`:
   unknown API and fields, wrong argument types and counts, deprecated calls, unchecked nils.
4. **The addon's own tests**, if it sets `test-command`.

The fake client knows the common API (units, timers, frames, Settings, string helpers, bag and mail
constants). Any other CamelCase global (`GetFoo`, `C_Bar`) is a stub: you can call it (it returns nil),
index it, and concatenate it. Any other ALL_CAPS global is nil, as a missing constant or optional addon
(`CUSTOM_CLASS_COLORS`) is in game. `LibStub` starts nil so embedded libraries load for real. So the smoke test finds the
addon's own runtime errors, such as a nil field in a slash command or an error on one class's code path.
It can't tell you the addon *behaves* right in game. For that, write scenario tests (see ForeverTrack's
`tests/run.lua`) and test in game.

## Templates

`templates/` holds the standard files for a new addon repo: `check.yml` and `release.yml` (for
`.github/workflows/`), `luacheckrc` (`.luacheckrc`), `luarc.json` (`.luarc.json`) and `pkgmeta`
(`.pkgmeta`). Replace `MyAddon`.

## Add it to an addon

1. Copy `templates/check.yml` to `.github/workflows/check.yml`.
2. Copy `templates/luacheckrc` to `.luacheckrc` and list the WoW API the addon reads.
3. Copy `templates/luarc.json` to `.luarc.json`, add `.addon-ci` to `.gitignore`, and list other addons'
   globals the addon reads (`Auctionator`, `TSM_API`) in its `"diagnostics.globals"`.
4. Make the release wait for it: see `templates/release-gate.md`.
5. Push. Fix what it finds.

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

Install the tools once, at the versions CI uses (no sudo; Linux, WSL or macOS):

```sh
path/to/addon-ci/scripts/setup-tools.sh
```

That puts `lua` (5.1), `luarocks`, `luacheck`, `lua-language-server` and `addon-python` (a Python with
lupa) in `~/.local/bin`, and the WoW API annotations in this checkout's `vendor/`. Then, in the addon:

```sh
luacheck $(git ls-files '*.lua')
path/to/addon-ci/scripts/typecheck.sh
lua path/to/addon-ci/smoke/run.lua MyAddon.toc DRUID [tests/smoke_setup.lua]
```

`typecheck.sh` links `.addon-ci` to this checkout the first time, so `.luarc.json` finds the
annotations. The same link gives any LSP editor (Neovim, Zed, Helix, JetBrains, VS Code) the same
diagnostics as CI.

### The type check

- **Forever API.** The annotations follow retail. When an addon uses classic-era API that Forever still
  has (`GetSpellInfo`, `GetContainerNumSlots`, `InterfaceOptions_AddCategory`), declare it in
  `annotations/forever.lua` so every addon gets it.
- **False positives.** LuaLS infers types from first assignments, so a total that starts at `0` and turns
  `nil`, or a `frame` that starts `nil` and is built later, needs a `---@type` annotation. For a real
  exception, put a reason above `---@diagnostic disable-next-line: <code>`.
- **Upgrading.** The LuaLS version and the annotation commits are pinned at the top of
  `scripts/setup-tools.sh`. Bump them on purpose, run every addon, then move the tag.

## Versions

Addons call `@v1`. For a change that could break an addon's CI, tag `v2` and move addons over one at a
time. For a fix, move the `v1` tag: `git tag -f v1 && git push -f origin v1`.

## License

MIT © 42nd Design LLC.
