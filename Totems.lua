-- Pinne: totem data and state queries.
-- Detection approach mirrors ForeverTotems/ShamanPower: read all four slots via
-- GetTotemInfo on PLAYER_TOTEM_UPDATE (the event's slot argument is unreliable
-- on Forever) and guard against Midnight secret values in combat.
local _, ns = ...

local Totems = {}
ns.Totems = Totems

-- WoW totem slots: 1=Fire, 2=Earth, 3=Water, 4=Air
Totems.SLOTS = {
	{ id = 1, key = "FIRE",  name = "Fire",  color = { 1.00, 0.45, 0.10 }, icon = "Interface\\Icons\\Spell_Fire_SearingTotem" },
	{ id = 2, key = "EARTH", name = "Earth", color = { 0.65, 0.45, 0.20 }, icon = "Interface\\Icons\\Spell_Nature_StoneSkinTotem" },
	{ id = 3, key = "WATER", name = "Water", color = { 0.20, 0.55, 1.00 }, icon = "Interface\\Icons\\Spell_Nature_ManaRegenTotem" },
	{ id = 4, key = "AIR",   name = "Air",   color = { 0.70, 0.85, 1.00 }, icon = "Interface\\Icons\\Spell_Nature_InvisibilityTotem" },
}

-- Default display order on the bar (by slot id).
Totems.ORDER = { 2, 1, 3, 4 }

-- Returns a table describing the totem in a slot, or nil if empty/unknown.
-- { name, startTime, duration, icon, remaining }
function Totems:GetSlotInfo(slot)
	if not GetTotemInfo then return nil end
	local ok, haveTotem, name, startTime, duration, icon = pcall(GetTotemInfo, slot)
	if not ok then return nil end
	if ns.IsSecret(haveTotem) or ns.IsSecret(startTime) or ns.IsSecret(duration) then
		return nil -- unreadable in combat on Midnight-restricted clients
	end
	if not haveTotem or not duration or duration <= 0 then return nil end
	local remaining = (startTime + duration) - GetTime()
	if remaining <= 0 then return nil end
	return {
		name = name,
		startTime = startTime,
		duration = duration,
		icon = icon,
		remaining = remaining,
	}
end

-- Shared format for remaining time.
function Totems.FormatTime(sec)
	if sec >= 60 then
		return ("%d:%02d"):format(sec / 60, sec % 60)
	end
	return ("%d"):format(sec)
end

-- TODO: totem spell database (per element), cooldown tracking
-- (C_Spell.GetSpellCooldown), and party range checks.
