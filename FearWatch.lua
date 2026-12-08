-- Pinne: is a fear coming? Drives the proactive Tremor Totem recommendation.
--
-- A "fear threat" is active when:
--   * a hostile unit was seen casting a fear-type spell in the last 30 seconds
--   * the current target is a mob previously seen casting one (learned)
--   * the current boss encounter was previously seen to fear (learned)
--
-- Learning is automatic and saved account-wide (PinneDB.fear). Everything is
-- read defensively: in combat, and in instances (where mob identity is hidden),
-- many of these values can be secret and are then simply skipped.
---@class Pinne
local ns = select(2, ...)

---@class Pinne.FearWatch
local FearWatch = {}
ns.FearWatch = FearWatch

local THREAT_WINDOW = 30 -- seconds after a fear cast

-- Fear, charm and sleep effects Tremor Totem breaks, cast by players and NPCs.
local FEAR_SPELL_IDS = {
	5782, 6213, 6215,           -- Fear
	5484, 17928,                -- Howl of Terror
	8122, 8124, 10888, 10890,   -- Psychic Scream
	5246,                       -- Intimidating Shout
	6358,                       -- Seduction
	6605,                       -- Terrifying Screech
	16508,                      -- Intimidating Roar
	18431,                      -- Bellowing Roar
	19408,                      -- Panic
	7399,                       -- Terrify
}
local fearIDs, fearNames = {}, {}
for _, id in ipairs(FEAR_SPELL_IDS) do fearIDs[id] = true end

-- Localized names of the spells above, so NPC variants with other IDs match too.
local function BuildNames()
	wipe(fearNames)
	for _, id in ipairs(FEAR_SPELL_IDS) do
		local name = ns.Spells:GetName(id)
		if name then fearNames[name] = true end
	end
end

local threatUntil = 0
local encounterID

local function Store()
	ns.db.fear = ns.db.fear or { npcs = {}, encounters = {} }
	return ns.db.fear
end

-- NPC ID from a unit's GUID, or nil (secret, player, or no unit).
local function NpcID(unit)
	local ok, guid = pcall(UnitGUID, unit)
	if not ok or ns.IsSecret(guid) or type(guid) ~= "string" then return nil end
	local kind, id = guid:match("^(%a+)%-[^-]*%-[^-]*%-[^-]*%-[^-]*%-(%d+)%-")
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end

local function IsHostile(unit)
	local ok, hostile = pcall(UnitCanAttack, "player", unit)
	return ok and not ns.IsSecret(hostile) and hostile
end

local function IsFearSpell(unit, spellID)
	if spellID and not ns.IsSecret(spellID) and fearIDs[spellID] then return true end
	-- Name fallback: the unit's current cast or channel.
	for _, fn in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		if fn then
			local ok, name = pcall(fn, unit)
			if ok and not ns.IsSecret(name) and name and fearNames[name] then return true end
		end
	end
	return false
end

local function Changed()
	if ns.Recommend then ns.Recommend:Update() end
end

local function OnCast(_, unit, _, spellID)
	if ns.IsSecret(unit) or not unit or unit == "player" or not IsHostile(unit) then return end
	if not IsFearSpell(unit, spellID) then return end

	threatUntil = GetTime() + THREAT_WINDOW
	C_Timer.After(THREAT_WINDOW + 0.1, Changed)

	-- Learn who fears.
	local store = Store()
	local npc = NpcID(unit)
	if npc and not store.npcs[npc] then
		local ok, name = pcall(UnitName, unit)
		store.npcs[npc] = (ok and not ns.IsSecret(name) and name) or true
	end
	if encounterID then store.encounters[encounterID] = true end
	Changed()
end

local function TargetFears()
	if not UnitExists("target") or not IsHostile("target") then return false end
	local ok, dead = pcall(UnitIsDead, "target")
	if ok and not ns.IsSecret(dead) and dead then return false end
	local npc = NpcID("target")
	return npc ~= nil and Store().npcs[npc] ~= nil
end

-- Is a fear expected right now?
function FearWatch:IsThreat()
	if not ns.db then return false end
	if GetTime() < threatUntil then return true end
	if encounterID and Store().encounters[encounterID] then return true end
	return TargetFears()
end

-- How many mobs/encounters have been learned (for settings / slash output).
function FearWatch:LearnedCounts()
	local store = Store()
	local npcs, encounters = 0, 0
	for _ in pairs(store.npcs) do npcs = npcs + 1 end
	for _ in pairs(store.encounters) do encounters = encounters + 1 end
	return npcs, encounters
end

function FearWatch:Forget()
	ns.db.fear = { npcs = {}, encounters = {} }
	Changed()
end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------
ns:OnInit(function()
	if not ns.isShaman then return end
	BuildNames()
	ns:RegisterEvent("UNIT_SPELLCAST_START", OnCast)
	ns:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", OnCast)
	ns:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", OnCast)
	ns:RegisterEvent("PLAYER_TARGET_CHANGED", Changed)
	ns:RegisterEvent("ENCOUNTER_START", function(_, id)
		encounterID = (not ns.IsSecret(id) and type(id) == "number") and id or nil
		Changed()
	end)
	ns:RegisterEvent("ENCOUNTER_END", function()
		encounterID = nil
		Changed()
	end)
	ns:RegisterEvent("SPELLS_CHANGED", BuildNames)
end)
