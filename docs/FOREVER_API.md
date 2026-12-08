# World of Warcraft: Forever, addon API notes (Pinne)

**The client's reference is Dyreparken's `../Dyreparken/docs/FOREVER_API.md`** (Proff's notes point there too).
Read it before writing WoW API code: secret values, missing APIs, combat lockdown. This file keeps what Pinne
relies on and what's still to be probed. Add findings with the date and build; one that matters to every addon
goes in Dyreparken's doc too.

## From Dyreparken's notes, the parts Pinne leans on

- **Client**: product `wowf`, client 1.60.1, `## Interface: 16001`. The modern engine with Classic-like content:
  retail-style API, Classic globals mostly missing. Probe for an API, never check version numbers.
- **Lua 5.1**: no `goto`, `//`, bitwise operators. `tools/check.sh` greps for 5.2+ syntax.
- **Secret values**: in combat many values throw on comparison, arithmetic, indexing or printing. Guard every
  value read from the client with `ns.IsSecret` (Core.lua). Passing a secret to a widget (`SetTexture`) is fine.
- **Missing**: `GetSpellInfo` (use `C_Spell`), `UnitAura` (auras are secret in combat anyway). The harness's
  `H.MISSING` (tools/test/harness/base.lua) lists them; 01_core checks the stub client lacks them too.
- **Registering an unknown event throws**: Core's `ns:RegisterEvent` pcalls the registration.
- **Settings**: `Settings.RegisterCanvasLayoutCategory` / `RegisterAddOnCategory` work. Opening the options window
  from addon code taints it (Blizzard's Keybindings page then gets blocked); `C_SettingsUtil.OpenSettingsPanel`
  opens it untainted (Settings.lua).

## Totem timers (verified in game, 2026-11-05)

- `GetTotemDuration(slot)`, `issecretvalue` and `Cooldown:SetCooldownFromDurationObject` exist.
- `GetTotemInfo` is secret in combat; the duration object keeps working there (bars, sweeps and text drawn by the
  engine from it). Engine-written text survives a `/reload` mid-combat.
- `Enum.DurationTextBindingProperty` = { RemainingDuration=0, RemainingPercent=1, ElapsedDuration=2,
  ElapsedPercent=3, TotalDuration=4, StartTime=5, EndTime=6 }. A `C_CurveUtil` step colour curve on
  RemainingDuration is in **seconds**; `RemainingPercent` on bindings runs 0..100 (ShamanPower's finding).
- `C_StringUtil.CreateNumericRuleFormatter` breakpoints give "4:34" / "17".
- `PLAYER_TOTEM_UPDATE`'s slot argument is unreliable: every slot is read again.
- Some spell names are encrypted (`C_Spell.GetSpellName` gives nil for a real spell): everything is keyed by
  spell id; a secure button's spell is the name, or the id when the name is hidden.

## Loss of control (Tremor)

- Since build 70790 the **player's own** loss-of-control `locType` and `displayText` read secret, in the open world
  too, while `priority` stays readable: fear and polymorph 5, a root 1 (ShamanPower's probe, 2026-11-06 / 10-02).
  Recommend.lua shows Tremor for a hidden kind only at priority 5 or more; stuns read 5 too and can't be told
  apart from a fear.

## Aura containers (Recommend.lua)

- `CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")` (after loading
  `Blizzard_AuraContainer`): the engine shows a button while the unit has a matching aura, with no Lua reads, so it
  works in combat on party members. The only fear-related filter is `CROWD_CONTROL` (stuns and roots too).
- The engine's aura buttons become **forbidden** once they show a secret aura: style them in `initializeFrame`,
  never touch them after. Lua only shows and hides the containers.

## Still assumed (unverified)

- A `/reload` in combat: the addon's loading (through `ADDON_LOADED` and `PLAYER_LOGIN`) can still set up its
  secure buttons; lockdown applies from `PLAYER_ENTERING_WORLD`. The harness models it so (frames.lua).
- A totem expiring or destroyed in combat resets its button (`PLAYER_TOTEM_UPDATE` with secret values).
- TESTING.md lists what's implemented but not yet seen working in game.
