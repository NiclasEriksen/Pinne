# Pinne

A World of Warcraft (WoW: Forever) addon focused purely on totem management.

## Status
Initial scaffolding: totem bar (4 element slots with durations), minimap button, placeholder settings.

## Commands
- `/pinne` – open settings
- `/pinne lock` / `/pinne unlock` – lock or unlock the totem bar
- `/pinne reset` – reset bar position
- `/pinne minimap` – toggle the minimap button

## Files
- `Core.lua` – namespace, saved variables, event dispatch, slash commands
- `Totems.lua` – totem slot data and `GetTotemInfo` wrapper (secret-value safe)
- `TotemBar.lua` – the totem bar frame
- `Minimap.lua` – minimap button
- `Settings.lua` – options panel (Options > AddOns > Pinne)
