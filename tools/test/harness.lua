-- Test harness: a simulated WoW: Forever client running Pinne (Proff's tools/test/harness, itself Dyreparken's,
-- reshaped for a combat addon: no guild or network; secure buttons, combat lockdown, totems and auras instead).
--
--   local w, c = H.Setup()                    -- a world and a logged-in level 60 shaman, past login
--   c:Button(2):Click("LeftButton")           -- the Earth button: casts its totem (secure action, as the client)
--   c:EnterCombat() / c:LeaveCombat()         -- PLAYER_REGEN_DISABLED, lockdown, ... PLAYER_REGEN_ENABLED
--   w:Run(5)                                  -- time passes: timers, OnUpdate scripts, totems expiring
--   c:Afflict("party1", { dispel = "Poison" })  -- an aura (the engine's aura containers react, no Lua reads)
--   c:Loc({ locType = "FEAR" })               -- your loss of control
--   c:Mob("target", { npc = 1234, hostile = true }); c:MobCasts("target", 5782)
--   c:Slash("lock")                           -- /pinne lock
--   c:OpenSettings(); c:Setting("Show keybinds"):Click()
--   c:Reload()                                -- logout and login, SavedVariables kept
--
-- How the client answers (w.quirks; each a question about what Forever might do):
--   readableTotems = true   GetTotemInfo is readable in combat (default: secret in combat)
--   secretCasts = true      UNIT_SPELLCAST_SUCCEEDED's spell id is secret (default: readable for the player)
--   encrypted = { [id] = true }  that spell's name is hidden (C_Spell.GetSpellName gives nil)
--   noMethods = { ["Kind.Method"] = true }  a widget method the client lacks (reads nil, as the client's)
--   missingTemplates = { name = true }  a template the client lacks (CreateFrame throws)
--   noAuraContainers = true  CreateFrame("AuraContainer") throws
--   instance = true         UnitPosition answers nothing (inside an instance)
--   secretLoc = "type" | "all"   loss-of-control kind secret (priority readable) | everything secret
--
-- Each client has its own global environment (setfenv): its files, SavedVariables and frames are separate.
-- `c.ns` is the addon namespace, `c.env` its globals. Stubs follow the real client: an unknown event or frame
-- method throws, a protected frame changed from insecure code in combat is blocked (an error, as
-- ADDON_ACTION_BLOCKED), reads of globals the stubs lack are recorded (c.missingGlobals; 01_core checks), and the
-- runner fails a test whose client hit a Lua error or broke H.Invariants (a stray global).
--
-- Parts in tools/test/harness/, loaded in this order (each `local H, P = ...`):
--   base.lua      the TOC, Load (compiled once), NewEnv, known events, H.MISSING, the spells' data
--   frames.lua    frame and region stubs (CreateFrame), by widget type; protection and secure snippets
--   blizzard.lua  Blizzard's templates (secure buttons, sliders, dropdowns, aura containers), H.Dropdown
--   world.lua     World: clock, timers, OnUpdate (H.World, H.Setup)
--   client.lua    Client: login, reload, SavedVariables, combat, invariants; BuildEnv runs env/*.lua
--   ui.lua        what a player does: buttons, flyouts, slash commands, settings, what was printed
--   assert.lua    H.eq, H.ok, H.no, H.match
local H, P = {}, {}
P.dir = (debug.getinfo(1, "S").source:match("^@(.-)[^/]*$") or "") .. "harness/"
for _, part in ipairs({ "base", "frames", "blizzard", "world", "client", "ui", "assert" }) do
    assert(loadfile(P.dir .. part .. ".lua"))(H, P)
end
return H
