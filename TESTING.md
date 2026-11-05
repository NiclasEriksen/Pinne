# In-game tests still to do

Things that are implemented but not yet verified in-game. Tick them off (or
note what broke) as they get tested.

## Blocked until the totems are learned

These need Tremor Totem, Poison Cleansing Totem and Disease Cleansing Totem.

### Poison / Disease Cleansing recommendation (`Recommend.lua`)
- [ ] You get poisoned/diseased with the cleansing totem **assigned**: the Water button glows.
- [ ] Same with something else assigned: the cleansing totem's icon glows **above** the Water button.
- [ ] A party member gets poisoned/diseased (out of combat and in combat).
- [ ] Glow disappears when the cleansing totem is dropped, and when the debuff is gone.
- [ ] With a non-assigned totem active above the button, the recommendation sits above that icon.
- [ ] Chat does **not** say "recommended totems are unavailable" (aura containers work).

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
- [ ] Active-totem icon above a button: right-click dismisses, in and out of combat.
- [ ] "Show button borders" off/on on bar, flyout, active icon and recommendation icons.
