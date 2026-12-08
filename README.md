# Pinne

Totem management for the shaman, for World of Warcraft: Forever. One bar, one button per element, and only what
helps you keep the right totems down.

- **Cast and dismiss**: left-click (or its keybind) casts the element's totem at your highest rank, right-click
  dismisses it. Hover a button for its **flyout** of every totem of that element you know: left-click one to cast
  it, right-click to make it the button's totem. All of it works in combat.
- **Timers that keep working in combat**: a bar and a countdown on each button, drawn by the game itself (yellow
  at 10 seconds, red at 5). The cooldown sweep shows on the button too. If another totem of the element is down,
  it shows in a small icon beside the button, which casts it again or dismisses it.
- **Out of range** (red) and **out of mana** (blue), and a flash on each tick of totems that pulse (Tremor,
  the cleansing totems, Healing Stream, Mana Spring, Magma, Earthbind, Mana Tide). Range isn't known inside
  instances, where the game hides your position.
- **Recommended totems** glow on the bar and in the flyout when they're needed: Poison or Disease Cleansing while
  you or a party member has one; Tremor when a fear is coming (a fear cast seen, a mob or boss known to fear,
  learned as you play), when you're feared, charmed or asleep, or when a party member is crowd-controlled during
  a fear threat.
- **Ten layouts**: a row (expanding up or down), a column (left or right), a 2x2 square, a star, a WASD, and
  two "eyes". Flyouts open outward from each button and the spacing slider spreads the layout. The order of the
  elements is yours to set.
- **Four button styles**: Blizzard, Plain, Shadow and Round. Timer bars and keybind text can be turned off, and
  the bar can fade out of combat while no totem is down.
- **Call of the Elements** is kept set to your bar's totems, and Blizzard's own totem bar is hidden (both
  optional).

Settings are under Options > AddOns > Pinne, keybindings under Key Bindings > AddOns > Pinne.

```
/pinne                  open the settings
/pinne lock | unlock    lock or unlock the bar (unlocked, drag it by its edge)
/pinne reset            put the bar back where it started
/pinne minimap          show or hide the minimap button
/pinne fear [reset]     how many fear casters have been learned (reset: forget them)
```

Development: `tools/check.sh` (lint, types, tests); see CLAUDE.md.
