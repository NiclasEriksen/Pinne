-- Pinne: recommended totems. A totem glows when it's needed right now:
--   Tremor Totem            a fear is expected (FearWatch.lua: fear casts seen,
--                           learned fear casters/encounters), or you are feared,
--                           or a party member is crowd-controlled during a fear threat
--   Poison Cleansing Totem  you or a party member has a poison
--   Disease Cleansing Totem you or a party member has a disease
--
-- The slot's bar button glows, and so does the totem's entry in the flyout,
-- where it can be cast (the button itself still casts its assigned totem).
-- Nothing is shown while the recommended totem is already down.
--
-- In combat, debuffs on other units are secret, so Lua can't see them. So the
-- glow is drawn by the engine: an AuraContainer per unit
-- shows our art whenever that unit carries a matching debuff (poison/disease
-- by dispel type), with no Lua reads. Lua only decides whether a
-- recommendation is allowed to show at all (enabled, known, not already down).
--
-- Tremor: the only fear-related engine filter is CROWD_CONTROL, which also
-- covers stuns and roots. For the player it's gated on loss-of-control info
-- (readable for the player); for party members, on an active fear threat,
-- since their loss-of-control info is secret. A proactive glow (plain Lua
-- frame, no debuff needed) shows during a fear threat too.
---@class Pinne
local ns = select(2, ...)
local Spells = ns.Spells

---@class Pinne.Recommend
local Recommend = {}
ns.Recommend = Recommend

local UNITS = { "player", "party1", "party2", "party3", "party4" }

-- Is the player feared, charmed or asleep? When the kind is secret, a full
-- loss of control (priority 5+) counts as yes and partial ones (roots) as no;
-- fully unreadable counts as yes (the engine still requires a crowd-control
-- debuff to be present).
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
			if ns.IsSecret(t) or ns.IsSecret(text) then
				-- Newer builds hide the player's own kind too, but priority stays
				-- readable: fear/sheep/stun read 5 (full loss of control), roots 1.
				-- Only a full loss of control can be a fear.
				local p = d.priority
				if ns.IsSecret(p) or type(p) ~= "number" or p >= 5 then return true end
			elseif TREMOR_LOC_TYPES[t] or (text ~= nil and (text == sleep or text == horror)) then
				return true
			end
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
-- Visuals
-- ---------------------------------------------------------------------------
-- The engine's aura buttons become forbidden once they show a secret aura:
-- addon code may not touch them, or the textures we put on them, any more.
-- So their art is fixed when they're created. Each unit has one container
-- per mode ("glow": over the bar button, "flyout": over the totem's entry in
-- the flyout), and Lua only shows/hides our own container frames.
local MODES = { "glow", "flyout" }

-- Art for one mode on frame (an engine aura button or our proactive frame).
local function CreateArt(rec, frame)
	local v = { frame = frame }
	-- Pulsing alert glow (the default UI's spell alert art).
	local glow = frame:CreateTexture(nil, "OVERLAY", nil, 1)
	glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -10, 10)
	glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 10, -10)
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
	return v
end

local function InitializeEngineButton(rec, mode, button)
	button:ClearAllPoints()
	button:SetAllPoints(rec.hosts[mode])
	if button.SetMouseClickEnabled then pcall(button.SetMouseClickEnabled, button, false) end
	if button.SetMouseMotionEnabled then pcall(button.SetMouseMotionEnabled, button, false) end
	CreateArt(rec, button)
	-- The engine wants an icon region for the debuff; ours stays invisible.
	local debuffIcon = button:CreateTexture(nil, "BACKGROUND")
	debuffIcon:SetAllPoints(button)
	debuffIcon:SetAlpha(0)
	pcall(button.SetIcon, button, debuffIcon)
end

-- ---------------------------------------------------------------------------
-- Building (out of combat)
-- ---------------------------------------------------------------------------
local function BuildContainer(rec, unit, mode)
	local host = rec.hosts[mode]
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, host, "CustomAuraContainerTemplate")
	if not ok or not container then return nil end
	container:SetAllPoints(host)
	local options = { initializeFrame = function(button) InitializeEngineButton(rec, mode, button) end }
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
	return { container = container, unit = unit, mode = mode }
end

local function BuildContainers(rec, mode)
	for _, unit in ipairs(UNITS) do
		local entry = BuildContainer(rec, unit, mode)
		if entry then rec.containers[#rec.containers + 1] = entry end
	end
end

function Recommend:Build()
	if built or not ns.isShaman or not Available() then return end
	ns:RunOutOfCombat("Recommend:Build", function()
		if built then return end
		for _, rec in ipairs(RECS) do
			local b = ButtonForSlot(rec.slot)
			rec.hosts = {}
			for _, mode in ipairs(MODES) do
				-- The flyout host lives in the flyout: hidden with it, drawn above it.
				local parent = (mode == "flyout") and b.flyout or b
				if parent then
					local host = CreateFrame("Frame", nil, parent)
					host:SetFrameLevel(parent:GetFrameLevel() + 5) -- above the active icon / flyout buttons
					host:EnableMouse(false)
					rec.hosts[mode] = host
				end
			end
			rec.hosts.glow:SetAllPoints(b)
			rec.containers = {}
			for _, mode in ipairs(MODES) do
				if rec.hosts[mode] then BuildContainers(rec, mode) end
			end
			-- Proactive glow: our own frame (never forbidden), shown by Lua.
			if rec.proactive then
				rec.proactiveArt = {}
				for mode in pairs(rec.hosts) do
					local f = CreateFrame("Frame", nil, rec.hosts[mode])
					f:SetAllPoints(rec.hosts[mode])
					f:EnableMouse(false)
					f:Hide()
					rec.proactiveArt[mode] = CreateArt(rec, f)
				end
			end
		end
		built = true
		Recommend:Update()
	end)
end

-- ---------------------------------------------------------------------------
-- Update: placement and whether each recommendation may show (Lua-known state)
-- ---------------------------------------------------------------------------
-- The flyout entry for a rec's totem, if the flyout lists it.
local function FlyoutEntry(rec, b)
	if not b.flyout then return nil end
	for _, fb in ipairs(b.flyout.buttons) do
		if fb.spellID == rec.spellID and fb:IsShown() then return fb end
	end
end

function Recommend:Update()
	if not built then return end
	for _, rec in ipairs(RECS) do
		local b = ButtonForSlot(rec.slot)
		local enabled = ns.char.recommend[rec.key] and Spells:IsKnown(rec.spellID)
		local alreadyDown = b.activeSpell == rec.spellID
		local show = enabled and not alreadyDown

		-- Flyout entries only change out of combat; leave the protected flyout
		-- alone in combat.
		local flyoutHost = rec.hosts.flyout
		if flyoutHost and not InCombatLockdown() then
			local entryButton = FlyoutEntry(rec, b)
			flyoutHost:ClearAllPoints()
			if entryButton then flyoutHost:SetAllPoints(entryButton) end
			flyoutHost:SetShown(entryButton ~= nil)
		end

		for _, entry in ipairs(rec.containers) do
			local on = show and (not rec.gate or rec.gate(entry.unit))
			pcall(entry.container.SetShown, entry.container, on and true or false)
		end
		if rec.proactiveArt then
			local threat = show and ns.FearWatch:IsThreat()
			for _, v in pairs(rec.proactiveArt) do v.frame:SetShown(threat and true or false) end
		end
	end
end

function Recommend:SetEnabled(key, on)
	ns.char.recommend[key] = on
	self:Update()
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
-- Flyout lists change (spells learned): re-anchor the flyout glows.
ns:RegisterEvent("SPELLS_CHANGED", function() C_Timer.After(0, function() Recommend:Update() end) end)
-- The Tremor gate follows the player's loss of control.
for _, event in ipairs({ "LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
	ns:RegisterEvent(event, function() Recommend:Update() end)
end
