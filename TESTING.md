# In-game tests still to do

Things that are implemented but not yet verified in-game. Tick them off (or
note what broke) as they get tested. (The test suite, tools/check.sh, covers
the logic against a simulated client; this list is about the real one.)

## Blocked until the totems are learned

These need Tremor Totem, Poison Cleansing Totem and Disease Cleansing Totem.

### Poison / Disease Cleansing recommendation (`Recommend.lua`)
- [ ] You get poisoned/diseased with the cleansing totem **assigned**: the Water button glows.
- [ ] Same with something else assigned: the Water button still glows, and the cleansing totem's
      entry glows in the flyout; casting it from there works (also in combat).
- [ ] A party member gets poisoned/diseased (out of combat and in combat).
- [ ] Glow disappears when the cleansing totem is dropped, and when the debuff is gone.
- [ ] No recommendation icon floats above the bar any more.
- [ ] Chat does **not** say "recommended totems are unavailable" (aura containers work).
- [ ] No "forbidden object" errors from Recommend.lua in combat, in a group (engine aura
      buttons must never be touched after creation).

### Tremor recommendation (`FearWatch.lua`, `Recommend.lua`)
- [ ] A hostile mob casting a fear (Fear, Psychic Scream, Intimidating Shout, Howl of Terror,
      Terrifying Screech, Panic, Bellowing Roar…) makes Tremor glow, for ~30s after the cast.
      Test both out of combat (first cast of a pull) and mid-combat: enemy cast info may be
      secret in combat on Forever, in which case only the first cast is seen.
- [ ] That mob is learned: `/pinne fear` count goes up; targeting another of the same mob
      later makes Tremor glow before any fear.
- [ ] Inside a dungeon (mob identity is hidden there): does cast detection still work? Does
      learning work? Boss encounters: does a learned fearing boss glow at the pull?
- [ ] You get feared/charmed/slept: Tremor glows (via your loss-of-control info).
- [ ] You get **stunned or rooted** (not feared): Tremor should **not** glow.
- [ ] A party member gets feared during a fear threat: Tremor glows.
- [ ] A party member gets stunned **outside** a fear threat: Tremor should **not** glow.
- [ ] Glow disappears when Tremor Totem is dropped.
- [ ] `/pinne fear reset` forgets learned mobs.

## Not yet tested (no blocker)

- [ ] Flyout in combat: hover opens it, left-click casts, right-click assigns.
- [ ] Call of the Elements: after assigning a totem, casting Call of the Elements drops the new set;
      assigning in combat updates it after combat.
- [ ] Blizzard's totem bar hidden by default; toggle brings it back; visible in Edit Mode.
- [ ] Active-totem icon above a button: left-click recasts that totem, right-click dismisses,
      in and out of combat. In combat after casting another totem from the flyout, the icon is
      clickable right away; after a dismiss, nothing is left to click there.
- [ ] Recommended totem also glows on its entry in the flyout (assigned or not).
- [ ] Right-click assigning in the flyout closes the flyout (in and out of combat).
- [ ] Tick pulse (flash + coloured ring) on Tremor, Poison/Disease Cleansing, Magma, Healing Stream,
      Mana Spring, Mana Tide, Earthbind; in step with the real ticks? (intervals are classic values:
      Magma/Healing Stream/Mana Spring 2s, Earthbind/Mana Tide 3s, Tremor 4s, cleansing 5s).
      Also in combat; setting "Pulse on totem ticks" turns it off.
- [ ] Flyout closes by itself shortly after the mouse leaves it and the button (also in combat).
- [ ] Flyout draws above the default swing timer.
- [ ] Button style dropdown (Blizzard / Plain / Shadow) on bar, flyout and active icon. Shadow: rounded corners, soft shadow inside and outside the edge.
      An old "borders off" setting comes back as Plain.
- [ ] Dismiss animation (red pulse, shrink, fade) on right-click of the button and of the
      active-totem icon above it, in and out of combat. Right-clicking an empty slot plays nothing.
- [ ] Fade when idle (on by default, 50%): out of combat with no totem down the bar fades;
      full again in combat, with a totem down, on mouseover, with a flyout open, and while unlocked.
      Slider changes the faded opacity live; unchecking keeps the bar fully visible.
- [ ] Flyout tolerates an off mouse path: drifting a little past its sides or top while moving up
      to a totem doesn't close it; going clearly away still closes it right away.
- [ ] Settings page scrolls (mouse wheel and scroll bar) and nothing overlaps; all options still work.
- [ ] Each of the 10 layouts (incl. WASD): buttons placed as described, flyouts and active-totem icons open outward
      (star/eyes: each button away from the middle), lifetime bars on the inner side (vertical bars
      drain downward on left/right-expanding buttons, engine timer and fallback). Spacing 0–30 spreads
      them sensibly, nothing overlaps. Flyout mouse tolerance still works for left/right/down flyouts.
- [ ] Button order arrows swap elements; position labels match the layout; totem dropdowns follow
      the element. Changing layout/order in combat applies after combat.
- [ ] Round button style: bar buttons and active-totem icons circular with the gold ring; hover
      highlight, pressed art, cooldown swipe (circular, with edge), tick pulse flash and dismiss
      animation all stay inside the circle. Flyouts keep the square Blizzard look. Switching back to
      other styles restores square swipe/highlight.
- [ ] "Show timer bars" off: no lifetime bars, and every layout closes up the room they took (star,
      eyes, squares, WASD); on again restores them. Toggling in combat hides/shows the bars at once,
      the spacing change follows after combat.
- [ ] "Show keybinds" off hides the keybind text on all buttons (also after rebinding keys); on brings it back.
