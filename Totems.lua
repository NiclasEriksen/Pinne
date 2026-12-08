-- Pinne: totem data and state queries.
-- Reads all four slots via GetTotemInfo on PLAYER_TOTEM_UPDATE (the event's slot argument is unreliable
-- on Forever) and guard against Midnight secret values in combat.
---@class Pinne
local ns = select(2, ...)

---@class Pinne.Totems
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

-- Engine timer pipeline (Midnight API, present on Forever): the game hands us a
-- duration object for a totem slot and draws sweeps/text from it itself, so it
-- keeps working in combat when GetTotemInfo's values are secret.
Totems.HAS_DURATION_OBJECTS = GetTotemDuration ~= nil
	and CreateFrame("Cooldown").SetCooldownFromDurationObject ~= nil

-- Duration object for a slot, or nil. Safe to call in combat; the object may
-- wrap secret values, so only pass it to widget APIs, never inspect it.
function Totems:GetSlotDuration(slot)
	if not GetTotemDuration then return nil end
	local ok, d = pcall(GetTotemDuration, slot)
	if ok then return d end
	return nil
end

-- Reads a slot. Returns a state table:
--   secret     true when the values cannot be inspected (combat restriction)
--   active     true/false when readable; nil when secret
--   icon       texture (may be secret; only pass to SetTexture)
--   name, startTime, duration, remaining  (only when readable and active)
function Totems:Query(slot)
	local state = { secret = false, active = false }
	if not GetTotemInfo then return state end
	local ok, haveTotem, name, startTime, duration, icon = pcall(GetTotemInfo, slot)
	if not ok then return state end
	state.icon = icon
	if ns.IsSecret(haveTotem) or ns.IsSecret(startTime) or ns.IsSecret(duration) then
		state.secret = true
		state.active = nil
		return state
	end
	if not haveTotem or not duration or duration <= 0 then return state end
	local remaining = (startTime + duration) - GetTime()
	if remaining <= 0 then return state end
	state.active = true
	state.name = name
	state.startTime = startTime
	state.duration = duration
	state.remaining = remaining
	return state
end

-- ---------------------------------------------------------------------------
-- Which totem is in a slot (as a rank 1 spell ID from Spells.lua)
--
-- Readable: matched by icon against the slot's totems. Secret (combat): the
-- last totem we saw cast into the slot (Range.lua feeds this from cast
-- events and clicks on our own buttons).
-- ---------------------------------------------------------------------------
local tracked = {}  -- [slot] = rank 1 spell ID
local dropTime = {} -- [slot] = GetTime() when we saw it cast

function Totems:SetTracked(slot, spellID)
	tracked[slot] = spellID
	dropTime[slot] = spellID and GetTime() or nil
end

-- When the slot's totem went down: readable start time, else the time we saw
-- it cast (combat). nil if unknown. Pass the state from Totems:Query.
function Totems:GetStartTime(slot, state)
	if state.active == false then return nil end
	if state.active and state.startTime then
		dropTime[slot] = state.startTime -- carries into combat, when it turns secret
		return state.startTime
	end
	return dropTime[slot]
end

local function MatchIcon(slot, icon)
	if not icon or icon == "" then return nil end
	for _, entry in ipairs(ns.Spells.BY_SLOT[slot] or {}) do
		if ns.Spells:GetIcon(entry.id) == icon then return entry.id end
	end
	return nil
end

-- Rank 1 spell ID of the totem in the slot, or nil if empty/unknown.
-- Pass the state from Totems:Query.
function Totems:GetActiveSpell(slot, state)
	if state.active == false then
		tracked[slot] = nil
		dropTime[slot] = nil
		return nil
	end
	if state.active then
		local id = MatchIcon(slot, state.icon)
		if id then tracked[slot] = id end
		return id or tracked[slot]
	end
	return tracked[slot] -- secret
end

-- Countdown text the game writes into a FontString from a duration object
-- (C_DurationUtil text binding). Returns a binder or nil if unsupported.
local formatter
local function GetFormatter()
	if formatter ~= nil then return formatter or nil end
	formatter = false
	local S = C_StringUtil
	if not (S and S.CreateNumericRuleFormatter) then return nil end
	local ok, f = pcall(S.CreateNumericRuleFormatter)
	if not (ok and f and f.AddBreakpoint) then return nil end
	local R = Enum and Enum.NumericRuleFormatRounding or {}
	local down = R.Down or 2
	if not pcall(f.AddBreakpoint, f, { threshold = 0, step = 1, rounding = down, format = "%d" }) then return nil end
	pcall(f.AddBreakpoint, f, { threshold = 60, format = "%d:%02d",
		components = { { div = 60, step = 1, rounding = down }, { mod = 60, step = 1, rounding = down } } })
	formatter = f
	return f
end

-- Countdown colour thresholds (seconds remaining).
Totems.WARN_SECONDS = 10   -- yellow at or below
Totems.URGENT_SECONDS = 5  -- red at or below
Totems.COLORS = {
	normal = { 1, 1, 1 },
	warn   = { 1, 0.82, 0 },
	urgent = { 1, 0.2, 0.2 },
}

function Totems.GetTimeColor(remaining)
	local c = Totems.COLORS
	if remaining <= Totems.URGENT_SECONDS then return c.urgent end
	if remaining <= Totems.WARN_SECONDS then return c.warn end
	return c.normal
end

-- The same thresholds as a step curve over RemainingDuration, so the game can
-- colour engine-written text even when the remaining time is secret. A step
-- curve takes the colour of the last point at or below the input; the small
-- offsets make "at or below N seconds" inclusive like GetTimeColor.
local colorCurve
local function GetColorCurve()
	if colorCurve ~= nil then return colorCurve or nil end
	colorCurve = false
	local CU = C_CurveUtil
	if not (CU and CU.CreateColorCurve and CreateColor) then return nil end
	local ok, curve = pcall(CU.CreateColorCurve)
	if not (ok and curve) then return nil end
	pcall(curve.SetType, curve, Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step or 1)
	local c = Totems.COLORS
	local eps = 0.0001
	if not (pcall(curve.AddPoint, curve, 0, CreateColor(c.urgent[1], c.urgent[2], c.urgent[3], 1))
		and pcall(curve.AddPoint, curve, Totems.URGENT_SECONDS + eps, CreateColor(c.warn[1], c.warn[2], c.warn[3], 1))
		and pcall(curve.AddPoint, curve, Totems.WARN_SECONDS + eps, CreateColor(c.normal[1], c.normal[2], c.normal[3], 1))) then
		return nil
	end
	colorCurve = curve
	return curve
end

function Totems:BindCountdownText(fontString, d)
	local D = C_DurationUtil
	if not (fontString and d and D and D.CreateDurationTextBinding) then return false end
	local binding = fontString.pinneBinding
	if binding == nil then
		local ok, made = pcall(D.CreateDurationTextBinding)
		if ok and made and pcall(made.SetFontString, made, fontString) then
			if made.SetExpiredText then pcall(made.SetExpiredText, made, "") end
			local f = GetFormatter()
			if f and made.SetFormatter then pcall(made.SetFormatter, made, f) end
			local curve = GetColorCurve()
			local prop = Enum and Enum.DurationTextBindingProperty
				and Enum.DurationTextBindingProperty.RemainingDuration
			if curve and prop and made.SetTextColorCurve then
				pcall(made.SetTextColorCurve, made, curve, prop)
			end
			binding = made
		else
			binding = false
		end
		fontString.pinneBinding = binding
	end
	if not binding then return false end
	if not pcall(binding.SetDuration, binding, d) then return false end
	pcall(binding.SetEnabled, binding, true)
	return true
end

function Totems:UnbindCountdownText(fontString)
	local binding = fontString and fontString.pinneBinding
	if binding then pcall(binding.SetEnabled, binding, false) end
end

-- Shared format for remaining time.
function Totems.FormatTime(sec)
	if sec >= 60 then
		return ("%d:%02d"):format(sec / 60, sec % 60)
	end
	return ("%d"):format(sec)
end

-- TODO: totem spell database (per element), cooldown tracking
-- (C_Spell.GetSpellCooldownDuration), and party range checks.
