-- Pinne: the totem bar. One secure button per element.
--   Left-click / keybind: cast the totem assigned to that element
--   Right-click:          dismiss that element's totem
--   Mouseover:            flyout with the element's totems (Flyout.lua)
-- Each button shows the spell's cooldown (sweep), the active totem's lifetime
-- (bar under the button + countdown text), mana and range tints. When the
-- active totem isn't the assigned one, it's shown in a small "active" icon
-- above the button instead, and the button shows the assigned totem.
local _, ns = ...
local Totems, Spells, Range, Widgets, Flyout = ns.Totems, ns.Spells, ns.Range, ns.Widgets, ns.Flyout

local TotemBar = {}
ns.TotemBar = TotemBar

local BUTTON_SIZE = 36
local ACTIVE_SIZE = 24
local DEFAULT_SPACING = 6
local PADDING = 8
local LIFEBAR_HEIGHT = 4
local EMPTY_ALPHA = 0.5 -- assigned totem icon while it isn't down

-- ---------------------------------------------------------------------------
-- Container. Holds secure buttons, so it can't be moved, scaled or shown in
-- combat: all of that goes through ns:RunOutOfCombat.
-- ---------------------------------------------------------------------------
local bar = CreateFrame("Frame", "PinneTotemBar", UIParent, "BackdropTemplate")
bar:SetClampedToScreen(true)
bar:SetMovable(true)
bar:SetFrameStrata("MEDIUM")
bar:RegisterForDrag("LeftButton")
bar:SetBackdrop({
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
TotemBar.frame = bar

-- Drag by the bar's edge (not the buttons: dragging those would cast).
bar:SetScript("OnDragStart", function(self)
	if not ns.char.bar.locked and not InCombatLockdown() then self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relativePoint, x, y = self:GetPoint()
	local cfg = ns.char.bar
	cfg.point, cfg.relativePoint, cfg.x, cfg.y = point, relativePoint, x, y
end)

-- ---------------------------------------------------------------------------
-- Buttons
-- ---------------------------------------------------------------------------
local buttons = {}
TotemBar.buttons = buttons

local function BindingCommand(b) return "CLICK " .. b:GetName() .. ":LeftButton" end

-- The totem a button casts: the assigned one if known, else the slot's first
-- known totem, else nil.
local function EffectiveSpell(slot)
	local assigned = ns.char.assigned[slot]
	if assigned and Spells:IsKnown(assigned) then return assigned end
	return Spells:KnownForSlot(slot)[1]
end

local function OnButtonEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if (self.active or self.secret) and not self.mismatch and GameTooltip.SetTotem then
		GameTooltip:SetTotem(self.slot.id)
	end
	if GameTooltip:NumLines() == 0 then
		if self.spellID then
			GameTooltip:SetSpellByID(Spells:HighestKnownRank(self.spellID) or self.spellID)
		else
			local c = self.slot.color
			GameTooltip:SetText(self.slot.name .. " Totem", c[1], c[2], c[3])
			GameTooltip:AddLine("No " .. self.slot.name:lower() .. " totems known", 0.7, 0.7, 0.7)
		end
	end
	GameTooltip:AddLine(" ")
	if self.spellID then
		GameTooltip:AddLine("|cffffffffLeft-click:|r Cast " .. (Spells:GetName(self.spellID) or "totem"), 0.8, 0.8, 0.8)
	end
	GameTooltip:AddLine("|cffffffffRight-click:|r Dismiss totem", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

-- ---------------------------------------------------------------------------
-- Dismiss feedback: the totem's icon flashes red, shrinks and fades.
-- A copy of the icon is animated, since the real one is cleared as soon as
-- the totem is gone.
-- ---------------------------------------------------------------------------
local DISMISS_TIME = 0.35

local function CreateDismissGhost(b)
	local g = CreateFrame("Frame", nil, b)
	g:SetFrameLevel(b:GetFrameLevel() + 6) -- over the active icon, below the flyout
	g:EnableMouse(false)
	g.icon = g:CreateTexture(nil, "ARTWORK")
	g.icon:SetAllPoints()
	g.icon:SetVertexColor(1, 0.35, 0.35)
	g.flash = g:CreateTexture(nil, "OVERLAY")
	g.flash:SetAllPoints()
	g.flash:SetColorTexture(1, 0, 0)
	g.flash:SetBlendMode("ADD")
	g.ring = g:CreateTexture(nil, "OVERLAY", nil, 1)
	g.ring:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
	g.ring:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
	g.ring:SetBlendMode("ADD")
	g.ring:SetVertexColor(1, 0.15, 0.1)
	g.ring:SetPoint("TOPLEFT", -8, 8)
	g.ring:SetPoint("BOTTOMRIGHT", 8, -8)
	g:Hide()

	local anim = g:CreateAnimationGroup()
	local shrink = anim:CreateAnimation("Scale")
	if shrink.SetScaleTo then shrink:SetScaleFrom(1, 1); shrink:SetScaleTo(0.3, 0.3)
	else shrink:SetFromScale(1, 1); shrink:SetToScale(0.3, 0.3) end
	shrink:SetOrigin("CENTER", 0, 0)
	shrink:SetDuration(DISMISS_TIME)
	shrink:SetSmoothing("IN")
	local fade = anim:CreateAnimation("Alpha")
	fade:SetFromAlpha(1); fade:SetToAlpha(0)
	fade:SetStartDelay(DISMISS_TIME * 0.3)
	fade:SetDuration(DISMISS_TIME * 0.7)
	-- Red pulse: flash in, then out.
	for _, t in ipairs({ g.flash, g.ring }) do
		local inA = anim:CreateAnimation("Alpha"); inA:SetTarget(t)
		inA:SetFromAlpha(0); inA:SetToAlpha(t == g.flash and 0.6 or 1); inA:SetDuration(DISMISS_TIME * 0.25)
		local outA = anim:CreateAnimation("Alpha"); outA:SetTarget(t)
		outA:SetFromAlpha(t == g.flash and 0.6 or 1); outA:SetToAlpha(0)
		outA:SetStartDelay(DISMISS_TIME * 0.25); outA:SetDuration(DISMISS_TIME * 0.75)
	end
	anim:SetScript("OnFinished", function() g:Hide() end)
	g.anim = anim
	return g
end

-- Called on a right-click (PreClick) of the button or its active-totem icon. Plays only
-- if the slot holds a totem: readable state out of combat; in combat (secret)
-- the totem we saw dropped, which is forgotten here so a second click on the
-- now empty slot doesn't play again.
local function PlayDismiss(b)
	if b.active == false or (b.active == nil and not b.activeSpell) then return end
	local now = GetTime()
	if b.lastDismiss and now - b.lastDismiss < DISMISS_TIME then return end -- down + up clicks
	b.lastDismiss = now

	local target = b.mismatch and b.activeIcon or b
	local g = b.dismissGhost
	g:ClearAllPoints()
	g:SetAllPoints(target)
	Widgets.SetIconSafe(g.icon, Totems:Query(b.slot.id).icon)
	g.flash:SetAlpha(0)
	g.ring:SetAlpha(0)
	g.anim:Stop()
	g:Show()
	g.anim:Play()

	if b.active == nil then Totems:SetTracked(b.slot.id, nil) end
	Range:ClearDrop(b.slot.id)
end

-- Small icon above the button for an active totem that isn't the assigned one.
-- Two parts: the visual (plain frame, shown/hidden freely, also in combat) and
-- a secure click layer for right-click-to-dismiss. The click layer is
-- protected, so it can only follow the visual out of combat; during combat it
-- stays enabled above every button (see PLAYER_REGEN_DISABLED below).
local function CreateActiveIcon(b)
	local a = CreateFrame("Frame", nil, b)
	a:SetSize(ACTIVE_SIZE, ACTIVE_SIZE)
	a:SetPoint("BOTTOM", b, "TOP", 0, 4)
	a:SetFrameLevel(b:GetFrameLevel() + 3) -- below the flyout (+10)
	a.icon = a:CreateTexture(nil, "BACKGROUND")
	a.icon:SetAllPoints()
	a.border = a:CreateTexture(nil, "ARTWORK")
	a.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	a.border:SetSize(ACTIVE_SIZE * 64 / 36, ACTIVE_SIZE * 64 / 36)
	a.border:SetPoint("CENTER", 0, -1)
	a.timer = a:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	a.timer:SetPoint("BOTTOM", a, "BOTTOM", 0, 1)
	a:Hide()

	local click = CreateFrame("Button", b:GetName() .. "Active", b, "SecureActionButtonTemplate")
	click:SetSize(ACTIVE_SIZE, ACTIVE_SIZE)
	click:SetPoint("BOTTOM", b, "TOP", 0, 4)
	click:SetFrameLevel(b:GetFrameLevel() + 4)
	click:RegisterForClicks("AnyUp", "AnyDown")
	click:SetAttribute("type2", "destroytotem")
	click:SetAttribute("totem-slot2", b.slot.id)
	click:SetScript("OnEnter", function(self)
		if not b.mismatch then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if GameTooltip.SetTotem then GameTooltip:SetTotem(b.slot.id) end
		GameTooltip:AddLine("|cffffffffRight-click:|r Dismiss totem", 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	click:SetScript("OnLeave", GameTooltip_Hide)
	click:SetScript("PreClick", function(_, button)
		if button == "RightButton" then PlayDismiss(b) end
	end)
	click:Hide()
	b.activeClick = click
	return a
end

local function CreateSlotButton(slotInfo)
	local b = CreateFrame("Button", "PinneTotemButton" .. slotInfo.name, bar, "SecureActionButtonTemplate")
	Widgets.SkinActionButton(b, BUTTON_SIZE)
	b:RegisterForClicks("AnyUp", "AnyDown") -- the template picks one per ActionButtonUseKeyDown
	b.slot = slotInfo

	-- Right-click dismisses this element's totem (secure, works in combat).
	b:SetAttribute("type2", "destroytotem")
	b:SetAttribute("totem-slot2", slotInfo.id)

	-- Icon layers. Bottom: the totem the button casts, dimmed. Top (b.icon from
	-- SkinActionButton): the live totem; empty when none is down, so the dim one
	-- shows through without testing (possibly secret) state.
	b.placeholder = b:CreateTexture(nil, "BACKGROUND", nil, 0)
	b.placeholder:SetAllPoints()

	-- Totem lifetime: bar under the button plus countdown text.
	b.lifeBar = CreateFrame("StatusBar", nil, b)
	b.lifeBar:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -3)
	b.lifeBar:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -3)
	b.lifeBar:SetHeight(LIFEBAR_HEIGHT)
	b.lifeBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	b.lifeBar:SetStatusBarColor(unpack(slotInfo.color))
	b.lifeBar:SetMinMaxValues(0, 1)
	b.lifeBar.bg = b.lifeBar:CreateTexture(nil, "BACKGROUND")
	b.lifeBar.bg:SetAllPoints()
	b.lifeBar.bg:SetColorTexture(0, 0, 0, 0.6)
	b.lifeBar:Hide()

	-- Text above the cooldown swipe.
	local overlay = CreateFrame("Frame", nil, b)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(b.cooldown:GetFrameLevel() + 1)
	b.timer = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.timer:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
	b.hotkey = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
	b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -1, -3)

	b.activeIcon = CreateActiveIcon(b)
	b.dismissGhost = CreateDismissGhost(b)

	-- Insecure scripts before Flyout:Attach, which wraps OnEnter/OnLeave.
	b:SetScript("PostClick", function(self, button)
		if button == "LeftButton" then Range:MarkPending(self.slot.id, self.spellID) end
	end)
	-- PreClick: before the dismiss, while the slot still reports its totem.
	b:SetScript("PreClick", function(self, button)
		if button == "RightButton" then PlayDismiss(self) end
	end)
	b:SetScript("OnEnter", OnButtonEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)

	local ok, err = pcall(Flyout.Attach, Flyout, b)
	if not ok then
		ns:Print("|cffff4040flyout unavailable for %s:|r %s", slotInfo.name, tostring(err))
	end

	_G["BINDING_NAME_" .. BindingCommand(b)] = "Cast " .. slotInfo.name .. " Totem"
	return b
end

for i, slotId in ipairs(Totems.ORDER) do
	buttons[i] = CreateSlotButton(Totems.SLOTS[slotId])
end
BINDING_HEADER_PINNE = "Pinne"

-- Positions the buttons with the configured spacing. Out of combat only.
local function Layout(spacing)
	for i, b in ipairs(buttons) do
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", bar, "TOPLEFT", PADDING + (i - 1) * (BUTTON_SIZE + spacing), -PADDING)
	end
	bar:SetSize(PADDING * 2 + #buttons * BUTTON_SIZE + (#buttons - 1) * spacing,
		PADDING * 2 + BUTTON_SIZE + 3 + LIFEBAR_HEIGHT)
end
Layout(DEFAULT_SPACING)

local function ButtonForSlot(slot)
	for _, b in ipairs(buttons) do
		if b.slot.id == slot then return b end
	end
end

-- ---------------------------------------------------------------------------
-- Totem lifetime (engine timers; see Totems.lua)
-- ---------------------------------------------------------------------------
local Dir = Enum and Enum.StatusBarTimerDirection
local Interp = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate

local function ClearTimerText(fs)
	Totems:UnbindCountdownText(fs)
	fs:SetText("")
end

local function UpdateTotem(b)
	local slot = b.slot.id
	local state = Totems:Query(slot)
	local d = Totems.HAS_DURATION_OBJECTS and Totems:GetSlotDuration(slot) or nil
	local a = b.activeIcon

	b.secret = state.secret
	b.active = state.active
	b.duration = state.duration
	b.expires = state.active and (state.startTime + state.duration) or nil
	b.activeSpell = Totems:GetActiveSpell(slot, state)
	b.mismatch = (b.activeSpell and b.spellID and b.activeSpell ~= b.spellID) and true or false
	if not InCombatLockdown() then b.activeClick:SetShown(b.mismatch) end

	if state.active == false then
		-- Known empty.
		b.icon:SetTexture(nil)
		b.lifeBar:Hide()
		ClearTimerText(b.timer)
		ClearTimerText(a.timer)
		a:Hide()
		b.engineTimer, b.engineText, b.timerText = false, false, nil
		return
	end

	-- Where the active totem is drawn: the button, or the small icon above it.
	local target = b.mismatch and a or b
	if b.mismatch then
		b.icon:SetTexture(nil)
		b.lifeBar:Hide()
		ClearTimerText(b.timer)
		a:Show()
	else
		ClearTimerText(a.timer)
		a:Hide()
	end
	Widgets.SetIconSafe(target.icon, state.icon)
	b.timerText = target.timer

	-- Lifetime bar (button only): engine-driven when possible, else OnUpdate.
	b.engineTimer = false
	if not b.mismatch then
		if d and Dir and b.lifeBar.SetTimerDuration then
			b.engineTimer = pcall(b.lifeBar.SetTimerDuration, b.lifeBar, d, Interp, Dir.RemainingTime) and true or false
		end
		if not b.engineTimer then b.lifeBar:SetMinMaxValues(0, 1) end
		b.lifeBar:SetShown(b.engineTimer or state.active)
	end

	-- Countdown text: written and coloured by the game when possible,
	-- else our own (readable values only).
	b.engineText = false
	if d and Totems:BindCountdownText(target.timer, d) then
		b.engineText = true
	else
		Totems:UnbindCountdownText(target.timer)
		if not state.active then target.timer:SetText("") end
	end
end

function TotemBar:UpdateTotems()
	for _, b in ipairs(buttons) do UpdateTotem(b) end
	if ns.Recommend then ns.Recommend:Update() end
end

-- ---------------------------------------------------------------------------
-- Assigned spell
-- ---------------------------------------------------------------------------
-- Visual side: safe in combat.
local function ApplySpellVisuals(b, spellID)
	b.spellID = spellID
	if spellID then
		b.placeholder:SetTexture(Spells:GetIcon(spellID) or b.slot.icon)
		b.placeholder:SetDesaturated(false)
	else
		b.placeholder:SetTexture(b.slot.icon)
		b.placeholder:SetDesaturated(true)
	end
	b.placeholder:SetAlpha(EMPTY_ALPHA)
	Widgets.ReapplyCrop(b.placeholder)
	Flyout:UpdateSelection(b)
	Widgets.UpdateSpellCooldown(b.cooldown, spellID)
	UpdateTotem(b)
end

-- Secure side: out of combat only.
local function ApplySpellAttributes(b)
	b:SetAttribute("type1", b.spellID and "spell" or nil)
	b:SetAttribute("spell1", b.spellID and Spells:GetCastValue(b.spellID) or nil)
end

function TotemBar:RefreshSpells()
	ns:RunOutOfCombat("TotemBar:RefreshSpells", function()
		for _, b in ipairs(buttons) do
			ApplySpellVisuals(b, EffectiveSpell(b.slot.id))
			ApplySpellAttributes(b)
			Flyout:Refresh(b)
		end
		ns.BlizzardBar:SyncTotemSet()
	end)
end

-- Assign a totem to a slot's button. In combat the flyout's secure snippet has
-- already re-pointed the button's spell; here we only save it and update visuals.
function TotemBar:Assign(slot, spellID)
	ns.char.assigned[slot] = spellID
	local b = ButtonForSlot(slot)
	if not b then return end
	if InCombatLockdown() then
		if Flyout.secure then ApplySpellVisuals(b, spellID) end
		self:RefreshSpells() -- deferred: makes attributes match the saved choice
	else
		ApplySpellVisuals(b, EffectiveSpell(slot))
		ApplySpellAttributes(b)
		ns.BlizzardBar:SyncTotemSet()
	end
	if ns.Recommend then ns.Recommend:Update() end
	if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
end

-- ---------------------------------------------------------------------------
-- Cooldowns, tints, keybind text
-- ---------------------------------------------------------------------------
function TotemBar:UpdateCooldowns()
	for _, b in ipairs(buttons) do
		Widgets.UpdateSpellCooldown(b.cooldown, b.spellID)
		Flyout:UpdateCooldowns(b)
	end
end

local function UpdateTints(b)
	Widgets.ApplyManaTint(b.placeholder, b.spellID)
	-- Range: on whichever icon shows the live totem.
	local live = b.mismatch and b.activeIcon.icon or b.icon
	local other = b.mismatch and b.icon or b.activeIcon.icon
	other:SetVertexColor(1, 1, 1)
	if ns.char.showRange and Range:InRange(b.slot.id) == false then
		live:SetVertexColor(unpack(Widgets.RANGE_TINT))
	else
		live:SetVertexColor(1, 1, 1)
	end
end

local function UpdateHotkey(b)
	local key = GetBindingKey(BindingCommand(b))
	local text = ""
	if key then
		local ok, short = pcall(GetBindingText, key, true)
		text = (ok and short) or key
	end
	b.hotkey:SetText(text)
end

function TotemBar:UpdateHotkeys()
	for _, b in ipairs(buttons) do UpdateHotkey(b) end
end

-- ---------------------------------------------------------------------------
-- Ticker: fallback timers (readable values only) and tints
-- ---------------------------------------------------------------------------
local textThrottle, tintThrottle = 0, 0
bar:SetScript("OnUpdate", function(_, elapsed)
	textThrottle = textThrottle + elapsed
	tintThrottle = tintThrottle + elapsed

	if textThrottle >= 0.1 then
		textThrottle = 0
		local now = GetTime()
		for _, b in ipairs(buttons) do
			if b.active then
				local remaining = b.expires - now
				if remaining > 0 then
					if not b.engineText and b.timerText then
						b.timerText:SetText(Totems.FormatTime(remaining))
						b.timerText:SetTextColor(unpack(Totems.GetTimeColor(remaining)))
					end
					if not b.engineTimer and not b.mismatch then
						b.lifeBar:SetValue(remaining / b.duration)
					end
				else
					UpdateTotem(b)
				end
			end
		end
	end

	if tintThrottle >= 0.2 then
		tintThrottle = 0
		for _, b in ipairs(buttons) do UpdateTints(b) end
	end
end)

-- ---------------------------------------------------------------------------
-- Position / lock / scale (out of combat only)
-- ---------------------------------------------------------------------------
function TotemBar:ApplyPosition()
	ns:RunOutOfCombat("TotemBar:ApplyPosition", function()
		local cfg = ns.char.bar
		bar:ClearAllPoints()
		bar:SetPoint(cfg.point, UIParent, cfg.relativePoint, cfg.x, cfg.y)
		bar:SetScale(cfg.scale)
	end)
end

function TotemBar:ResetPosition()
	local d = ns.defaults.char.bar
	local cfg = ns.char.bar
	cfg.point, cfg.relativePoint, cfg.x, cfg.y = d.point, d.relativePoint, d.x, d.y
	self:ApplyPosition()
end

function TotemBar:SetScale(scale)
	ns.char.bar.scale = scale
	self:ApplyPosition()
end

-- Background: purely the "Show background" option.
local function ApplyBackground()
	local a = ns.char.bar.showBackground and 1 or 0
	bar:SetBackdropColor(0, 0, 0, 0.6 * a)
	bar:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r, TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b, a)
end

-- While unlocked: a blue highlight showing the bar can be dragged (separate
-- from the background, so the background option always does what it says).
bar.moveOverlay = bar:CreateTexture(nil, "BORDER")
bar.moveOverlay:SetAllPoints()
bar.moveOverlay:SetColorTexture(0.1, 0.5, 0.8, 0.35)
bar.moveOverlay:Hide()

function TotemBar:SetLocked(locked)
	ns.char.bar.locked = locked
	bar.moveOverlay:SetShown(not locked)
	ns:RunOutOfCombat("TotemBar:SetLocked", function()
		bar:EnableMouse(not locked)
	end)
	if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
end

function TotemBar:SetShowBackground(show)
	ns.char.bar.showBackground = show
	ApplyBackground()
end

function TotemBar:SetDecorated(on)
	ns.char.bar.decorated = on
	for _, b in ipairs(buttons) do
		Widgets.ApplyDecoration(on, b.border, b.icon, b.placeholder)
		Widgets.ApplyDecoration(on, b.activeIcon.border, b.activeIcon.icon)
		Flyout:ApplyDecoration(b, on)
	end
	if ns.Recommend then ns.Recommend:ApplyDecoration(on) end
end

function TotemBar:SetSpacing(spacing)
	ns.char.bar.spacing = spacing
	ns:RunOutOfCombat("TotemBar:Layout", function() Layout(spacing) end)
end

function TotemBar:IsLocked() return ns.char.bar.locked end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------
ns:OnInit(function()
	if not ns.isShaman then
		bar:Hide()
		return
	end
	TotemBar:ApplyPosition()
	TotemBar:SetSpacing(ns.char.bar.spacing)
	TotemBar:SetShowBackground(ns.char.bar.showBackground)
	TotemBar:SetDecorated(ns.char.bar.decorated)
	TotemBar:SetLocked(ns.char.bar.locked)
	TotemBar:UpdateHotkeys()
end)

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	TotemBar:RefreshSpells() -- the spellbook is ready by now
	TotemBar:UpdateTotems()
end)
ns:RegisterEvent("SPELLS_CHANGED", function() TotemBar:RefreshSpells() end)
-- The slot argument is unreliable on Forever; refresh every slot.
ns:RegisterEvent("PLAYER_TOTEM_UPDATE", function() TotemBar:UpdateTotems() end)
-- Duration objects are fixed spans: re-fetch whenever cooldowns change.
ns:RegisterEvent("SPELL_UPDATE_COOLDOWN", function() TotemBar:UpdateCooldowns() end)
ns:RegisterEvent("UPDATE_BINDINGS", function() TotemBar:UpdateHotkeys() end)
-- Fires just before combat lockdown: the last chance to show protected frames.
-- Active-icon click layers stay enabled through combat, since a different
-- totem may go down mid-fight and they can't be shown then.
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
	if not ns.isShaman then return end
	for _, b in ipairs(buttons) do b.activeClick:Show() end
end)
-- Secret values clear after combat; resync.
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	TotemBar:UpdateTotems()
	TotemBar:UpdateCooldowns()
end)
