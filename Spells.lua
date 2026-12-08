-- Pinne: totem spell database and "what does the player know" queries.
--
-- Everything is keyed by spell ID, never by name: on WoW: Forever some spell
-- names are encrypted (GetSpellInfo returns nil for a real spell), and names
-- collide (Flametongue Totem vs Flametongue Weapon). Rank lists are Forever's
-- own (it stops at the level 60 ranks).
-- Spells that don't exist on this client simply never report as known.
---@class Pinne
local ns = select(2, ...)

---@class Pinne.Spells
local Spells = {}
ns.Spells = Spells

-- [slot] = list of totems. id = rank 1 (the totem's identity); ranks = all ranks, lowest first.
-- pulse = seconds between the totem's periodic effects (classic spell data), for the tick pulse.
-- Slots: 1=Fire, 2=Earth, 3=Water, 4=Air
Spells.BY_SLOT = {
	[1] = { -- Fire
		{ id = 3599,  ranks = { 3599, 6363, 6364, 6365, 10437, 10438 } },  -- Searing Totem
		{ id = 8190,  ranks = { 8190, 10585, 10586, 10587 }, pulse = 2 }, -- Magma Totem
		{ id = 8227,  ranks = { 8227, 8249, 10526, 16387 } },              -- Flametongue Totem
		{ id = 8181,  ranks = { 8181, 10478, 10479 } },                    -- Frost Resistance Totem
		{ id = 1535,  ranks = { 1535, 8498, 8499, 11314, 11315 } },        -- Fire Nova Totem (not on Forever)
		{ id = 30706 },                                                     -- Totem of Wrath
		{ id = 2894 },                                                      -- Fire Elemental Totem
	},
	[2] = { -- Earth
		{ id = 8071,  ranks = { 8071, 8154, 8155, 10406, 10407, 10408 } }, -- Stoneskin Totem
		{ id = 8075,  ranks = { 8075, 8160, 8161, 10442, 25361 } },        -- Strength of Earth Totem
		{ id = 5730,  ranks = { 5730, 6390, 6391, 6392, 10427, 10428 } },  -- Stoneclaw Totem
		{ id = 2484, pulse = 3 },                                           -- Earthbind Totem
		{ id = 8143, pulse = 4 },                                           -- Tremor Totem
		{ id = 2062 },                                                      -- Earth Elemental Totem
	},
	[3] = { -- Water
		{ id = 5394,  ranks = { 5394, 6375, 6377, 10462, 10463 }, pulse = 2 }, -- Healing Stream Totem
		{ id = 5675,  ranks = { 5675, 10495, 10496, 10497 }, pulse = 2 }, -- Mana Spring Totem
		{ id = 16190, ranks = { 16190, 17354, 17359, 1325256 }, pulse = 3 }, -- Mana Tide Totem
		{ id = 8184,  ranks = { 8184, 10537, 10538 } },                    -- Fire Resistance Totem
		{ id = 8166, pulse = 5 },                                           -- Poison Cleansing Totem
		{ id = 8170, pulse = 5 },                                           -- Disease Cleansing Totem
	},
	[4] = { -- Air
		{ id = 8512,  ranks = { 8512, 10613, 10614 } },                    -- Windfury Totem
		{ id = 8835,  ranks = { 8835, 10627, 25359 } },                    -- Grace of Air Totem
		{ id = 10595, ranks = { 10595, 10600, 10601 } },                   -- Nature Resistance Totem
		{ id = 15107, ranks = { 15107, 15111, 15112 } },                   -- Windwall Totem
		{ id = 8177 },                                                      -- Grounding Totem
		{ id = 6495 },                                                      -- Sentry Totem
		{ id = 3738 },                                                      -- Wrath of Air Totem
		-- Tranquil Air Totem (25908) left out: present in data but unobtainable on Forever.
	},
}

-- Non-element totem spells that affect every slot.
Spells.TOTEMIC_CALL = 437009   -- Forever: brings your totems to you (was Totemic Projection)
Spells.TOTEMIC_RECALL = 36936  -- returns all totems

-- Lookups: any rank ID -> totem entry / slot
local entryByRank, slotByRank = {}, {}
for slot, list in pairs(Spells.BY_SLOT) do
	for _, entry in ipairs(list) do
		entry.ranks = entry.ranks or { entry.id }
		for _, rankID in ipairs(entry.ranks) do
			entryByRank[rankID] = entry
			slotByRank[rankID] = slot
		end
	end
end

-- Seconds between a totem's periodic effects (any rank ID), or nil.
function Spells:PulseOf(spellID)
	local entry = type(spellID) == "number" and not ns.IsSecret(spellID) and entryByRank[spellID]
	return entry and entry.pulse or nil
end

-- Slot a totem spell (any rank) belongs to, or nil.
function Spells:SlotOf(spellID)
	if type(spellID) ~= "number" or ns.IsSecret(spellID) then return nil end
	return slotByRank[spellID]
end

-- All ranks of a totem (by any rank ID), lowest first, or nil.
function Spells:RanksOf(spellID)
	local entry = type(spellID) == "number" and entryByRank[spellID]
	return entry and entry.ranks or nil
end

-- Rank 1 ID (the totem's identity) of any rank, or nil.
function Spells:BaseOf(spellID)
	if type(spellID) ~= "number" or ns.IsSecret(spellID) then return nil end
	local entry = entryByRank[spellID]
	return entry and entry.id
end

-- ---------------------------------------------------------------------------
-- Known spells (cached; cleared on SPELLS_CHANGED)
-- ---------------------------------------------------------------------------
local knownCache = {}

local function KnowsExact(id)
	for _, fn in ipairs({ IsSpellKnown, IsPlayerSpell }) do
		local ok, known = pcall(fn, id)
		if ok and not ns.IsSecret(known) and known then return true end
	end
	return false
end

-- Highest known rank ID of a totem (by rank 1 ID or any rank), or nil if unknown.
function Spells:HighestKnownRank(id)
	local entry = entryByRank[id]
	if not entry then return nil end
	local cached = knownCache[entry.id]
	if cached == nil then
		cached = false
		for i = #entry.ranks, 1, -1 do
			if KnowsExact(entry.ranks[i]) then cached = entry.ranks[i]; break end
		end
		knownCache[entry.id] = cached
	end
	return cached or nil
end

function Spells:IsKnown(id) return self:HighestKnownRank(id) ~= nil end

-- Known totems for a slot, as a list of rank 1 IDs in database order.
function Spells:KnownForSlot(slot)
	local out = {}
	for _, entry in ipairs(self.BY_SLOT[slot] or {}) do
		if self:IsKnown(entry.id) then out[#out + 1] = entry.id end
	end
	return out
end

-- ---------------------------------------------------------------------------
-- Display helpers
-- ---------------------------------------------------------------------------
function Spells:GetName(id)
	local name
	if C_Spell and C_Spell.GetSpellName then
		name = C_Spell.GetSpellName(id)
	elseif GetSpellInfo then
		name = GetSpellInfo(id)
	end
	if type(name) == "string" and name ~= "" and not ns.IsSecret(name) then return name end
	return nil
end

function Spells:GetIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then
		local tex = C_Spell.GetSpellTexture(id)
		if tex then return tex end
	end
	if GetSpellInfo then
		local _, _, tex = GetSpellInfo(id)
		return tex
	end
end

-- What to put in a secure button's "spell" attribute. The plain name casts the
-- highest known rank; the ID is the fallback when the name is encrypted.
function Spells:GetCastValue(id)
	local rank = self:HighestKnownRank(id)
	if not rank then return nil end
	return self:GetName(rank) or rank
end

ns:RegisterEvent("SPELLS_CHANGED", function()
	wipe(knownCache)
end)
