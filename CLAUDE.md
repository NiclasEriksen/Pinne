# Pinne

A shaman totem addon for **World of Warcraft: Forever** (interface 16001, client 1.60.1, Mainline engine, **Lua 5.1**):
one secure button per element, flyouts, engine-drawn timers, range and mana tints, recommended totems, ten
layouts and four button styles. Its tooling and release procedure follow Proff and Dyreparken (`../Proff`,
`../Dyreparken`, their CLAUDE.md).

**Before writing WoW API code, read `docs/FOREVER_API.md`** (and through it Dyreparken's, the client's reference):
secret values, combat lockdown, totem timers, loss of control, aura containers. When you learn something new
about the client, add it there with the date and build.

## Status

- 2026-11 (before release): totem bar, flyout, engine timers, cooldowns, range, recommendations (FearWatch for
  Tremor), settings, Blizzard bar hiding and Call of the Elements; button styles (Blizzard, Plain, Shadow, Round);
  ten layouts with element order; timer bar and keybind toggles.
- 2026-12-08: release tooling (this file, tools/, .github/, .pkgmeta), the test harness and specs.
- TESTING.md lists what's implemented but not yet seen working in game.

## Working rules

- **Never touch a protected frame from insecure code in combat.** Secure buttons, the flyout frames and the bar
  (it holds them) change only out of combat: `ns:RunOutOfCombat(key, fn)` runs now or when combat ends (the same
  key replaces an earlier one). In combat only the secure snippets (Flyout.lua) change them.
- **Secret values**: guard every client read with `ns.IsSecret`; pass secrets only to widgets. Totem state in
  combat comes from duration objects and what we saw cast (Totems.lua, Range.lua).
- **Spells by id, never by name** (names can be encrypted, and collide).
- Aura containers' engine buttons are forbidden after they show an aura: set up in `initializeFrame` only.
- Comments explain *why* (game quirks, decisions), not what.
- Commit a change once the user confirms it works in game (they say so); untested work stays uncommitted, or is
  listed in TESTING.md.

## Verify

- `tools/check.sh` runs the TOC↔file check, a Lua 5.1 syntax check (luajit), a scan for 5.2+ syntax, luacheck (its
  config from the harness's stubs, `tools/lint_config.lua`: a client API must be stubbed before lint takes it; one
  read only behind an existence check goes in its OPTIONAL list), the Lua language server headless (fields and
  arguments: `ns.Totems:Qurey()`; `tools/types.lua` writes `tools/types/ns.lua`), and the tests with a coverage floor
  (**every addon file ≥ 95%**). `tools/check.sh --quick` skips coverage.
- `luajit tools/test/run.lua <filter>` while working (`--coverage`, `--missed=TotemBar`). The harness
  (`tools/test/harness.lua`, read its header first) simulates the client: secure buttons and snippets, combat
  lockdown (a protected frame changed from insecure code in combat is an error), totems and their timers,
  cooldowns, aura containers, loss of control, units, the options window. `w.quirks` asks what Forever might do
  differently (secret casts, encrypted names, missing methods or templates, no aura containers...).
- The game can't run from here. For in-game checks, ask the user, and record findings in docs/FOREVER_API.md.

## Release

- **Commit subjects are the changelog**: one line a player could read (what changed for them, not how), or starting
  with `Tests:`, `Tidy-up:`, `Notes:`, `Docs:` or `Developer probe` for what players don't see (left out).
  `tools/changelog.sh` prints what players will read since the newest tag; `tools/changelog.sh --draft vX.Y.Z`
  writes `COMMIT.md` to edit (reword, merge, drop), and when committed it is that tag's changelog word for word.
- Push a tag `vX.Y.Z` (release), `vX.Y.Z-betaN` or `vX.Y.Z-alphaN` on main. `.github/workflows/release.yml` runs the
  checks, refuses a tag not on main or not newer than the last, then BigWigsMods/packager@v2 uploads to CurseForge
  (WoW Forever, 1.60.1, from Interface 16001) and makes a GitHub release.
- Repository secrets: `CF_API_KEY` (a CurseForge API token) and `CF_PROJECT_ID` (passed as `-p`, kept out of the TOC).
- The TOC's Version is `dev` for a checkout (`#@debug@`) and the tag for a package (`#@non-debug@`).
- `.pkgmeta` leaves the dev files out of the zip: tools, docs, CLAUDE.md, README.md, TESTING.md, COMMIT.md, .claude,
  .luarc.json, .github, .githooks. `Media/` ships (the style textures; `tools/make_textures.py` makes them).
- A `pre-push` hook (`.githooks/`, enabled per clone with `git config core.hooksPath .githooks`) runs
  `tools/check.sh --quick` on each pushed branch's newest commit (the full check for a tag) in a temporary worktree.
  CI (`.github/workflows/check.yml`) runs the full check on every push.
- Saved variables: `PinneDB` (account: minimap button, learned fear casters) and `PinneCharDB` (per character:
  everything else). A new default goes in `ns.defaults` (Core.lua, merged in at login); a changed meaning needs a
  conversion in Core's ADDON_LOADED (see the old `decorated` → `style`).

## Layout

```
Core.lua         namespace, saved variables and defaults, events, RunOutOfCombat, slash commands
Totems.lua       slot state (readable or secret), duration objects, engine countdown text and colours
Spells.lua       totem spell database (Forever's rank lists, pulse intervals), known-spell queries
Range.lua        distance to your totems from where each was dropped; casts seen in combat
Widgets.lua      the action button look, button styles (overlay, masks, swipe), cooldown and mana helpers
Flyout.lua       mouseover totem list, secure snippets for combat, direction per layout
TotemBar.lua     the bar: buttons, active icon, timers, tints, pulse, fade, layouts and order
BlizzardBar.lua  Call of the Elements programming, hiding Blizzard's totem bar
FearWatch.lua    fear threat: casts seen, learned fear casters and encounters
Recommend.lua    recommended totem glows (engine aura containers; the Tremor gate)
Minimap.lua      minimap button
Settings.lua     the options page (scrollable sections)
Media/           style textures (tools/make_textures.py)
tools/test/      harness (harness.lua + harness/), specs (spec/*.lua), runner (run.lua)
```
