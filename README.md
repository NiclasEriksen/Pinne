# Pinne

A World of Warcraft (WoW: Forever) addon focused purely on totem management.

## Features
- Totem bar with one button per element (Earth, Fire, Water, Air)
  - Left-click / keybind: cast the totem assigned to that element (highest known rank)
  - Right-click: dismiss that element's totem
  - Mouseover: flyout with that element's known totems (works in combat)
    - Left-click a totem: cast it once
    - Right-click a totem: make it the button's totem
  - If the active totem isn't the button's totem, it's shown with its timer above the button
- Totem lifetime: bar under each button plus countdown text, drawn by the game's
  engine timers so it keeps working in combat (yellow at 10s, red at 5s)
- Spell cooldown sweep on each button
- Recommended totems glow when needed: Poison and Disease Cleansing (you or party
  poisoned/diseased), Tremor (fear casts seen, learned fear casters and bosses, you feared,
  party crowd-controlled during a fear threat). See TESTING.md for what's still unverified.
- Out of mana (blue) and out of totem range (red) tints
- Programs Call of the Elements with the bar's totems, and hides Blizzard's totem bar (both optional)
- Keybindings under Key Bindings > AddOns > Pinne
- Settings under Options > AddOns > Pinne

## Commands
- `/pinne` – open settings
- `/pinne lock` / `/pinne unlock` – lock or unlock the totem bar
- `/pinne reset` – reset bar position
- `/pinne minimap` – toggle the minimap button
- `/pinne fear` / `/pinne fear reset` – show or forget learned fear casters

## Files
- `Core.lua` – namespace, saved variables, events, combat deferral, slash commands
- `Totems.lua` – totem slot state, engine duration objects, countdown text binding
- `Spells.lua` – totem spell database (Forever rank lists) and known-spell queries
- `Range.lua` – distance to your totems, measured from where each was dropped
- `Widgets.lua` – shared action-button look, cooldown and mana helpers
- `Flyout.lua` – mouseover totem list (secure snippets for combat)
- `TotemBar.lua` – the totem bar
- `FearWatch.lua` – fear threat detection and learned fear casters for Tremor
- `Recommend.lua` – recommended totem glows (engine aura containers)
- `BlizzardBar.lua` – Call of the Elements programming, hiding Blizzard's totem bar
- `Minimap.lua` – minimap button
- `Settings.lua` – options panel
- `Bindings.xml` – keybinding definitions

## Notes
- Spells are identified by ID, not name: some names are encrypted on Forever.
- Range uses your position, which the game hides inside instances; there it is unknown.
