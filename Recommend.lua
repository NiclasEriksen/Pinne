-- Pinne: recommended totems. A totem glows when it's needed right now:
--   Tremor Totem            a fear is expected (FearWatch.lua: fear casts seen,
--                           learned fear casters/encounters), or you are feared,
--                           or a party member is crowd-controlled during a fear threat
--   Poison Cleansing Totem  you or a party member has a poison
--   Disease Cleansing Totem you or a party member has a disease
--
-- If the recommended totem is the button's assigned totem, the button glows.
-- Otherwise its icon glows above the button (above the active-totem icon if
-- one is shown). Nothing is shown while the recommended totem is already down.
--
-- In combat, debuffs on other units are secret, so Lua can't see them. As in
-- ShamanPower, the glow is drawn by the engine: an AuraContainer per unit
-- shows our art whenever that unit carries a matching debuff (poison/disease
-- by dispel type), with no Lua reads. Lua only decides whether a
-- recommendation is allowed to show at all (enabled, known, not already down).
--
-- Tremor: the only fear-related engine filter is CROWD_CONTROL, which also
-- covers stuns and roots. For the player it's gated on loss-of-control info
-- (readable for the player); for party members, on an active fear threat,
-- since their loss-of-control info is secret. A proactive glow (plain Lua
-- frame, no debuff needed) shows during a fear threat too.
local _, ns = ...
local Spells, Widgets = ns.Spells, ns.Widgets

local Recommend = {}
ns.Recommend = Recommend

local UNITS = { "player", "party1", "party2", "party3", "party4" }
local ICON_SIZE = 24

-- Is the player feared, charmed or asleep? Unreadable counts as yes (the
-- engine still requires a crowd-control debuff to be present).
local TREMOR_LOC_TYPES = { FEAR = true, FEAR_MECHANIC = true, CHARM = true, POSSESS = true }
local function TremorBreakable()
	local L = C_LossOfControl
	if not (L and L.GetActiveLossOfControlDataCount and L.GetActiveLossOfControlData) then return true end
	local n = L.GetActiveLossOfControlDataCount()
	if ns.IsSecret(n) or type(n) ~= "number" then return true end
	local sleep, horror = _G.LOSS_OF_CONTROL_DISPLAY_SLEEP, _G.LOSS_OF_CONTROL_DISPLAY_HORROR
	for i = 1, n do
		local d = L.GetActiveLossOfControlData(i)
		if d then
			local t, text = d.locType, d.displayText
			if ns.IsSecret(t) or ns.IsSecret(text) then return true end
			if TREMOR_LOC_TYPES[t] or (text ~= nil and (text == sleep or text == horror)) then return true end
		end
	end
	return false
end

local RECS = {
	{ key = "fear",    spellID = 8143, slot = 2, filter = "HARMFUL|CROWD_CONTROL", proactive = true, color = { 0.8, 0.3, 1.0 },
	  -- per unit: may this unit's crowd control count as a fear?
	  gate = function(unit)
		if unit == "player" then return TremorBreakable() end
		return ns.FearWatch:IsThreat()
	  end },
	{ key = "poison",  spellID = 8166, slot = 3, filter = "HARMFUL", dispel = "Poison",  color = { 0.3, 1.0, 0.3 } },
	{ key = "disease", spellID = 8170, slot = 3, filter = "HARMFUL", dispel = "Disease", color = { 0.9, 0.7, 0.3 } },
}
Recommend.RECS = RECS

local available -- nil = not checked yet
local built = false

local function Available()
	if available ~= nil then return available end
	if C_AddOns and C_AddOns.LoadAddOn then pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer") end
	local ok, probe = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
	available = (ok and probe) and true or false
	if probe and probe.Hide then probe:Hide() end
	if not available then
		ns:Print("recommended totems are unavailable: this client has no aura containers.")
	end
	return available
end

local function ButtonForSlot(slot)
	for _, b in ipairs(ns.TotemBar.buttons) do
		if b.slot.id == slot then return b end
	end
end

-- ---------------------------------------------------------------------------
-- Visuals (created by the engine through initializeFrame)
-- ---------------------------------------------------------------------------
local function ApplyVisual(rec, v)
	local iconMode = rec.mode == "icon"
	v.icon:SetAlpha(iconMode and 1 or 0)
	local decorated = not ns.char or ns.char.bar.decorated
	v.border:SetAlpha((iconMode and decorated) and 1 or 0)
	Widgets.ApplyDecoration(decorated, nil, v.icon)
end

local function InitializeVisual(rec, button)
	button:ClearAllPoints()
	button:SetAllPoints(rec.host)
	if button.SetMouseClickEnabled then pcall(button.SetMouseClickEnabled, button, false) end
	if button.SetMouseMotionEnabled then pcall(button.SetMouseMotionEnabled, button, false) end

	local v = {}
	v.icon = button:CreateTexture(nil, "ARTWORK")
	v.icon:SetAllPoints(button)
	v.icon:SetTexture(Spells:GetIcon(rec.spellID))

	v.border = button:CreateTexture(nil, "OVERLAY")
	v.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	v.border:SetPoint("TOPLEFT", button, "TOPLEFT", -ICON_SIZE * 14 / 36, ICON_SIZE * 14 / 36 - 1)
	v.border:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", ICON_SIZE * 14 / 36, -ICON_SIZE * 14 / 36 - 1)

	-- Pulsing alert glow (the default UI's spell alert art).
	local glow = button:CreateTexture(nil, "OVERLAY", nil, 1)
	glow:SetPoint("TOPLEFT", button, "TOPLEFT", -10, 10)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 10, -10)
	glow:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
	glow:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
	glow:SetBlendMode("ADD")
	glow:SetVertexColor(unpack(rec.color))
	local anim = glow:CreateAnimationGroup()
	anim:SetLooping("REPEAT")
	local a1 = anim:CreateAnimation("Alpha"); a1:SetFromAlpha(0.3); a1:SetToAlpha(1); a1:SetDuration(0.4); a1:SetOrder(1)
	local a2 = anim:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(0.3); a2:SetDuration(0.4); a2:SetOrder(2)
	anim:Play()
	v.glow = glow

	-- The engine wants an icon region for the debuff; ours stays invisible.
	local debuffIcon = button:CreateTexture(nil, "BACKGROUND")
	debuffIcon:SetAllPoints(button)
	debuffIcon:SetAlpha(0)
	pcall(button.SetIcon, button, debuffIcon)

	rec.visuals[#rec.visuals + 1] = v
	ApplyVisual(rec, v)
end

-- ---------------------------------------------------------------------------
-- Building (out of combat)
-- ---------------------------------------------------------------------------
local function BuildContainer(rec, unit)
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, rec.host, "CustomAuraContainerTemplate")
	if not ok or not container then return nil end
	container:SetAllPoints(rec.host)
	local options = { initializeFrame = function(button) InitializeVisual(rec, button) end }
	if rec.dispel then
		options.candidateFilters = { includeDispelTypes = { [rec.dispel] = true } }
	end
	if not pcall(container.AddAuraSlot, container, "alert", rec.filter, options) then
		container:Hide()
		return nil
	end
	pcall(container.SetUnit, container, unit)
	pcall(container.SetEnabled, container, true)
	pcall(container.UpdateAllAuras, container)
	container:Hide() -- Update decides
	return container
end

function Recommend:Build()
	if built or not ns.isShaman or not Available() then return end
	ns:RunOutOfCombat("Recommend:Build", function()
		if built then return end
		for _, rec in ipairs(RECS) do
			local b = ButtonForSlot(rec.slot)
			rec.host = CreateFrame("Frame", nil, b)
			rec.host:SetFrameLevel(b:GetFrameLevel() + 5) -- above the active icon, below the flyout
			rec.host:EnableMouse(false)
			rec.visuals = {}
			rec.containers = {}
			for _, unit in ipairs(UNITS) do
				local c = BuildContainer(rec, unit)
				if c then rec.containers[#rec.containers + 1] = { container = c, unit = unit } end
			end
			-- Proactive glow: our own frame with the same art, shown by Lua.
			if rec.proactive then
				rec.proactiveFrame = CreateFrame("Frame", nil, rec.host)
				rec.proactiveFrame:EnableMouse(false)
				InitializeVisual(rec, rec.proactiveFrame)
				rec.proactiveFrame:Hide()
			end
		end
		built = true
		Recommend:Update()
	end)
end

-- ---------------------------------------------------------------------------
-- Update: placement and whether each recommendation may show (Lua-known state)
-- ---------------------------------------------------------------------------
function Recommend:Update()
	if not built then return end
	for _, rec in ipairs(RECS) do
		local b = ButtonForSlot(rec.slot)
		local enabled = ns.char.recommend[rec.key] and Spells:IsKnown(rec.spellID)
		local alreadyDown = b.activeSpell == rec.spellID
		local show = enabled and not alreadyDown

		rec.mode = (b.spellID == rec.spellID) and "glow" or "icon"
		rec.host:ClearAllPoints()
		if rec.mode == "glow" then
			rec.host:SetAllPoints(b)
		else
			rec.host:SetSize(ICON_SIZE, ICON_SIZE)
			rec.host:SetPoint("BOTTOM", b.mismatch and b.activeIcon or b, "TOP", 0, 4)
		end
		for _, v in ipairs(rec.visuals) do ApplyVisual(rec, v) end
		for _, entry in ipairs(rec.containers) do
			local on = show and (not rec.gate or rec.gate(entry.unit))
			entry.container:SetShown(on and true or false)
		end
		if rec.proactiveFrame then
			rec.proactiveFrame:SetShown((show and ns.FearWatch:IsThreat()) and true or false)
		end
	end
end

function Recommend:SetEnabled(key, on)
	ns.char.recommend[key] = on
	self:Update()
end

function Recommend:ApplyDecoration()
	if not built then return end
	for _, rec in ipairs(RECS) do
		for _, v in ipairs(rec.visuals) do ApplyVisual(rec, v) end
	end
end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------
ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	Recommend:Build()
	Recommend:Update()
end)
ns:RegisterEvent("SPELLS_CHANGED", function() Recommend:Update() end)
-- Party slots change who party1-4 are: re-point the containers.
ns:RegisterEvent("GROUP_ROSTER_UPDATE", function()
	if not built then return end
	for _, rec in ipairs(RECS) do
		for _, entry in ipairs(rec.containers) do
			pcall(entry.container.SetUnit, entry.container, entry.unit)
			pcall(entry.container.UpdateAllAuras, entry.container)
		end
	end
end)
-- The Tremor gate follows the player's loss of control.
for _, event in ipairs({ "LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
	ns:RegisterEvent(event, function() Recommend:Update() end)
end
