-- Pinne: Blizzard's own totem bar (MultiCastActionBarFrame).
--
-- 1. Programs its first page, Call of the Elements, with the totems assigned
--    in Pinne, so casting Call of the Elements drops the same four totems.
-- 2. Optionally hides the bar, since Pinne replaces it.
--
-- Both touch protected Blizzard frames/actions, so they only run out of combat.
---@class Pinne
local ns = select(2, ...)
local Spells = ns.Spells

---@class Pinne.BlizzardBar
local BlizzardBar = {}
ns.BlizzardBar = BlizzardBar

local CALL_OF_THE_ELEMENTS_PAGE = 1
local SLOTS_PER_PAGE = 4

local function HaveSetAPI()
	return type(SetMultiCastSpell) == "function" and type(GetMultiCastTotemSpells) == "function"
		and C_ActionBar and type(C_ActionBar.GetMultiCastBarIndex) == "function"
end

-- Action slot for a page and totem slot (1=Fire 2=Earth 3=Water 4=Air), per
-- Blizzard: buttonID + (multiCastBarIndex - 1) * 12, buttonID = (page - 1) * 4 + slot.
local function ActionSlot(page, slot)
	local ok, barIndex = pcall(C_ActionBar.GetMultiCastBarIndex)
	if not ok or not barIndex or ns.IsSecret(barIndex) or barIndex < 1 then return nil end
	return (page - 1) * SLOTS_PER_PAGE + slot + (barIndex - 1) * (NUM_ACTIONBAR_BUTTONS or 12)
end

-- The ID the slot accepts for a totem: the totem bar lists the ranks the player
-- would cast, so match against the totem's ranks, highest first. nil = the slot
-- doesn't take it (e.g. no totem for that element known yet).
local function ResolveForSlot(slot, spellID)
	local allowed = {}
	local any = false
	for _, id in ipairs({ GetMultiCastTotemSpells(slot) }) do
		allowed[id] = true
		any = true
	end
	if not any then return nil end
	local ranks = Spells:RanksOf(spellID)
	if not ranks then return nil end
	for i = #ranks, 1, -1 do
		if allowed[ranks[i]] then return ranks[i] end
	end
	return nil
end

-- Writes each slot's totem into Call of the Elements. spells: [slot] = spell ID.
-- Our own writes fire bar events synchronously; `writing` lets us ignore them.
local writing = false
local function WriteSet(spells)
	writing = true
	for slot = 1, 4 do
		local want = spells[slot]
		local action = ActionSlot(CALL_OF_THE_ELEMENTS_PAGE, slot)
		local id = want and action and ResolveForSlot(slot, want)
		if id then
			local kind, current = GetActionInfo(action)
			local same = kind == "spell" and not ns.IsSecret(current) and Spells:BaseOf(current) == Spells:BaseOf(id)
			if not same then pcall(SetMultiCastSpell, action, id) end
		end
	end
	writing = false
end

-- Keeps Call of the Elements equal to what Pinne's buttons cast.
function BlizzardBar:SyncTotemSet()
	if not ns.char or not ns.char.syncTotemSet or not HaveSetAPI() then return end
	ns:RunOutOfCombat("BlizzardBar:SyncTotemSet", function()
		local spells = {}
		for _, b in ipairs(ns.TotemBar.buttons) do
			spells[b.slot.id] = b.spellID
		end
		WriteSet(spells)
	end)
end

-- ---------------------------------------------------------------------------
-- Hiding the bar
--
-- Blizzard shows the bar from UpdateShownState (whenever totems change); a
-- secure post-hook hides it again. A frame holding action buttons can't be
-- hidden in combat, so there it only goes invisible, and is hidden properly
-- when combat ends. Left alone in Edit Mode so it can still be positioned.
-- ---------------------------------------------------------------------------
local hooked, hiddenByUs, applying

function BlizzardBar:ApplyHiding()
	local bar = MultiCastActionBarFrame
	if not bar or applying or not ns.char then return end
	applying = true
	if not hooked and type(bar.UpdateShownState) == "function" then
		hooked = true
		hooksecurefunc(bar, "UpdateShownState", function() BlizzardBar:ApplyHiding() end)
		if type(bar.SetIsInEditMode) == "function" then
			hooksecurefunc(bar, "SetIsInEditMode", function()
				C_Timer.After(0, function() BlizzardBar:ApplyHiding() end)
			end)
		end
	end

	if ns.char.hideBlizzardBar and not bar.isInEditMode then
		if InCombatLockdown() then
			bar:SetAlpha(0)
			ns:RunOutOfCombat("BlizzardBar:ApplyHiding", function() BlizzardBar:ApplyHiding() end)
		else
			bar:SetAlpha(1)
			if bar:IsShown() then bar:Hide() end
		end
		hiddenByUs = true
	elseif hiddenByUs then
		-- Give the bar back: Blizzard's own rule decides whether it shows.
		hiddenByUs = nil
		bar:SetAlpha(1)
		-- (in combat: once it ends, unless hiding was turned back on meanwhile)
		ns:RunOutOfCombat("BlizzardBar:ApplyHiding", function()
			if ns.char.hideBlizzardBar then return BlizzardBar:ApplyHiding() end
			if type(bar.UpdateShownState) == "function" then
				pcall(bar.UpdateShownState, bar)
			else
				bar:Show()
			end
		end)
	end
	applying = nil
end

function BlizzardBar:SetHidden(hidden)
	ns.char.hideBlizzardBar = hidden
	self:ApplyHiding()
end

function BlizzardBar:SetSyncTotemSet(enabled)
	ns.char.syncTotemSet = enabled
	self:SyncTotemSet()
end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	if not ns.isShaman then return end
	BlizzardBar:ApplyHiding()
	BlizzardBar:SyncTotemSet()
end)
ns:RegisterEvent("SPELLS_CHANGED", function()
	if not ns.isShaman then return end
	BlizzardBar:ApplyHiding()
end)
-- The bar (and its index) can become available after login.
ns:RegisterEvent("UPDATE_MULTI_CAST_ACTIONBAR", function()
	if not ns.isShaman or writing then return end
	BlizzardBar:SyncTotemSet()
end)
