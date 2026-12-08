-- Pinne: per-element flyout listing the known totems, shown on mouseover.
--   Left-click:  cast that totem (the button keeps its assigned totem)
--   Right-click: make it the button's assigned totem
--
-- Works in combat through secure snippets (SecureHandlerWrapScript): showing
-- and hiding the flyout, and re-pointing the main button's spell, run in the
-- game's restricted environment. Snippets were broken on early Forever builds
-- (fixed in 1.60.1.70009), so they are probed first; if they
-- don't work the flyout falls back to out-of-combat only.
---@class Pinne
local ns = select(2, ...)
local Widgets = ns.Widgets

---@class Pinne.Flyout
local Flyout = {}
ns.Flyout = Flyout

local SIZE = 30
local SPACING = 4
local INSET = 5
-- Invisible margin around the drawn list (sides and top) that still counts as
-- being over the flyout, so a slightly off mouse path doesn't close it. Part of
-- the frame itself, so the secure hide checks and auto-hide see it too.
local MARGIN = 14

-- ---------------------------------------------------------------------------
-- Snippet probe
-- ---------------------------------------------------------------------------
local function ProbeSnippets()
	if not (SecureHandlerWrapScript and SecureHandlerExecute) then return false end
	-- Can't probe in combat (e.g. /reload mid-fight); current builds support them.
	if InCombatLockdown() then return true end
	local ok, probe = pcall(CreateFrame, "Frame", nil, UIParent, "SecureHandlerBaseTemplate")
	if not ok or not probe then return false end
	pcall(SecureHandlerExecute, probe, [[ self:SetAttribute("pinne-probe", 1) ]])
	return probe:GetAttribute("pinne-probe") == 1
end

Flyout.secure = ProbeSnippets()

-- ---------------------------------------------------------------------------
-- Snippets (restricted environment: self = wrapped frame, owner = flyout)
-- ---------------------------------------------------------------------------
-- Auto-hide closes the flyout once the mouse has been off it and the main
-- button for a moment, even if a leave event was missed.
local SHOW_ON_ENTER = [[
	if (owner:GetAttribute("count") or 0) > 0 then
		owner:Show()
		owner:RegisterAutoHide(0.3)
		owner:AddToAutoHide(owner:GetFrameRef("main"))
	end
]]
local HIDE_IF_LEFT = [[
	if not owner:IsUnderMouse(true) and not owner:GetFrameRef("main"):IsUnderMouse(true) then
		owner:Hide()
	end
]]
-- Flyout button click. Right: assign. Left: the cast totem is now down, so
-- the active-icon click layer (casts/dismisses the active totem when it isn't
-- the assigned one) follows it. Insecure code can't touch that layer in combat.
local FLYOUT_CLICK = [[
	local main, active = owner:GetFrameRef("main"), owner:GetFrameRef("active")
	local spell = self:GetAttribute("spell1")
	if button == "RightButton" then
		main:SetAttribute("spell1", spell)
		if active:GetAttribute("spell1") == spell then active:Hide() end
		if not down then owner:Hide() end -- on release, so the release isn't sent elsewhere
	elseif button == "LeftButton" then
		active:SetAttribute("spell1", spell)
		if spell == main:GetAttribute("spell1") then active:Hide() else active:Show() end
	end
]]
-- Main button click: casts the assigned totem or dismisses the slot's totem;
-- either way no other totem is left in the slot.
local MAIN_CLICK = [[
	owner:GetFrameRef("active"):Hide()
]]
-- Active-icon click layer: after a dismiss, nothing is left to click.
local ACTIVE_CLICK_PRE = [[ return nil, true ]]
local ACTIVE_CLICK_POST = [[
	if button == "RightButton" then self:Hide() end
]]

-- ---------------------------------------------------------------------------
-- Flyout buttons
-- ---------------------------------------------------------------------------
local function OnButtonEnter(fb)
	GameTooltip:SetOwner(fb, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(ns.Spells:HighestKnownRank(fb.spellID) or fb.spellID)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("|cffffffffLeft-click:|r Cast", 0.8, 0.8, 0.8)
	GameTooltip:AddLine("|cffffffffRight-click:|r Set as button's totem", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

local function OnButtonPostClick(fb, button)
	local slot = fb.main.slot.id
	if button == "LeftButton" then
		ns.Range:MarkPending(slot, fb.spellID)
	elseif button == "RightButton" then
		ns.TotemBar:Assign(slot, fb.spellID)
		if not Flyout.secure and not InCombatLockdown() then fb.main.flyout:Hide() end
	end
end

local function CreateFlyoutButton(f, index)
	local fb = CreateFrame("Button", f:GetName() .. "Button" .. index, f, "SecureActionButtonTemplate")
	Widgets.SkinActionButton(fb, SIZE)
	fb:RegisterForClicks("AnyUp", "AnyDown")
	fb:SetAttribute("type1", "spell")
	fb.main = f.main

	-- Marks the button's currently assigned totem.
	fb.selected = fb:CreateTexture(nil, "OVERLAY")
	fb.selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	fb.selected:SetBlendMode("ADD")
	fb.selected:SetAllPoints()
	fb.selected:Hide()

	-- Insecure scripts first: WrapScript wraps whatever handler is set.
	fb:SetScript("OnEnter", OnButtonEnter)
	fb:SetScript("OnLeave", GameTooltip_Hide)
	fb:SetScript("PostClick", OnButtonPostClick)

	if Flyout.secure then
		SecureHandlerWrapScript(fb, "OnClick", f, FLYOUT_CLICK)
		SecureHandlerWrapScript(fb, "OnLeave", f, HIDE_IF_LEFT)
	else
		fb:HookScript("OnLeave", function()
			if not InCombatLockdown() and not f:IsMouseOver() and not f.main:IsMouseOver() then f:Hide() end
		end)
	end
	return fb
end

-- ---------------------------------------------------------------------------
-- Flyout frame per bar button
-- ---------------------------------------------------------------------------
local function Tick(f, elapsed)
	f.throttle = (f.throttle or 0) + elapsed
	if f.throttle < 0.2 then return end
	f.throttle = 0
	for _, fb in ipairs(f.buttons) do
		if fb:IsShown() then Widgets.ApplyManaTint(fb.icon, fb.spellID) end
	end
end

function Flyout:Attach(b)
	-- Not combined with BackdropTemplate: with several templates the last
	-- one's OnLoad replaces the others', which would skip the secure handler
	-- setup. The backdrop lives on a plain child frame instead.
	local template = Flyout.secure and "SecureHandlerEnterLeaveTemplate" or nil
	local f = CreateFrame("Frame", b:GetName() .. "Flyout", b, template)
	f.dir = "UP"
	-- Above other HUD elements (e.g. the default swing timer).
	f:SetFrameStrata("DIALOG")
	f:SetFrameLevel(b:GetFrameLevel() + 10)
	f:EnableMouse(true)
	f:SetAttribute("count", 0)
	f:Hide()
	f.main = b
	f.buttons = {}
	b.flyout = f

	local bg = CreateFrame("Frame", nil, f, "BackdropTemplate")
	f.bg = bg
	bg:SetFrameLevel(f:GetFrameLevel())
	bg:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	bg:SetBackdropColor(0, 0, 0, 0.8)
	bg:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r, TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b)
	Flyout:Arrange(b)

	f:HookScript("OnShow", function()
		Flyout:UpdateCooldowns(b)
		Flyout:UpdateSelection(b)
	end)
	f:SetScript("OnUpdate", Tick)

	if Flyout.secure then
		SecureHandlerSetFrameRef(f, "main", b)
		SecureHandlerSetFrameRef(f, "active", b.activeClick)
		SecureHandlerWrapScript(b, "OnClick", f, MAIN_CLICK)
		SecureHandlerWrapScript(b.activeClick, "OnClick", f, ACTIVE_CLICK_PRE, ACTIVE_CLICK_POST)
		f:SetAttribute("_onleave", (HIDE_IF_LEFT:gsub("owner", "self")))
		SecureHandlerWrapScript(b, "OnEnter", f, SHOW_ON_ENTER)
		SecureHandlerWrapScript(b, "OnLeave", f, HIDE_IF_LEFT)
	else
		b:HookScript("OnEnter", function()
			if not InCombatLockdown() and f:GetAttribute("count") > 0 then f:Show() end
		end)
		local function hideIfLeft()
			if not InCombatLockdown() and not f:IsMouseOver() and not b:IsMouseOver() then f:Hide() end
		end
		b:HookScript("OnLeave", hideIfLeft)
		f:SetScript("OnLeave", hideIfLeft)
	end
end

-- Rebuilds the list from the known totems. Out of combat only (secure attributes).
function Flyout:Refresh(b)
	local f = b.flyout
	if not f then return end
	local known = ns.Spells:KnownForSlot(b.slot.id)
	for i, id in ipairs(known) do
		local fb = f.buttons[i] or CreateFlyoutButton(f, i)
		f.buttons[i] = fb
		fb.spellID = id
		fb:SetAttribute("spell1", ns.Spells:GetCastValue(id))
		fb.icon:SetTexture(ns.Spells:GetIcon(id))
		Widgets.ApplyStyleAs(Widgets.FlyoutStyle(), fb, fb.border, SIZE, fb.icon)
		fb:Show()
	end
	for i = #known + 1, #f.buttons do f.buttons[i]:Hide() end
	f:SetAttribute("count", #known)
	if #known == 0 then f:Hide() end
	self:Arrange(b)
	self:UpdateSelection(b)
end

-- The flyout opens from the button's side dir ("UP", "DOWN", "LEFT" or
-- "RIGHT"), the list growing away from the button. Out of combat only.
-- Per direction: the flyout's point on the button side, the button's point,
-- and the unit step away from the button.
local SIDES = {
	UP    = { "BOTTOM", "TOP",    0,  1 },
	DOWN  = { "TOP",    "BOTTOM", 0, -1 },
	LEFT  = { "RIGHT",  "LEFT",  -1,  0 },
	RIGHT = { "LEFT",   "RIGHT",  1,  0 },
}

function Flyout:SetDirection(b, dir)
	if not b.flyout then return end
	b.flyout.dir = SIDES[dir] and dir or "UP"
	self:Arrange(b)
end

function Flyout:Arrange(b)
	local f = b.flyout
	if not f then return end
	local side = SIDES[f.dir] or SIDES.UP
	local near, far, dx, dy = side[1], side[2], side[3], side[4]
	local n = f:GetAttribute("count") or 0
	local cross = SIZE + INSET * 2 + MARGIN * 2
	local length = n > 0 and (INSET * 2 + n * SIZE + (n - 1) * SPACING + MARGIN) or 1

	f:ClearAllPoints()
	f:SetPoint(near, b, far, 0, 0)
	if dx == 0 then f:SetSize(cross, length) else f:SetSize(length, cross) end

	-- Margin on every side but the one touching the button.
	local l, r, t, btm = MARGIN, MARGIN, MARGIN, MARGIN
	if near == "BOTTOM" then btm = 0 elseif near == "TOP" then t = 0
	elseif near == "LEFT" then l = 0 else r = 0 end
	f.bg:ClearAllPoints()
	f.bg:SetPoint("TOPLEFT", f, "TOPLEFT", l, -t)
	f.bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -r, btm)

	for i = 1, n do
		local fb = f.buttons[i]
		local d = INSET + (i - 1) * (SIZE + SPACING)
		fb:ClearAllPoints()
		fb:SetPoint(near, f, near, d * dx, d * dy)
	end
end

function Flyout:ApplyStyle(b)
	local f = b.flyout
	if not f then return end
	for _, fb in ipairs(f.buttons) do Widgets.ApplyStyleAs(Widgets.FlyoutStyle(), fb, fb.border, SIZE, fb.icon) end
end

-- Highlights the assigned totem. Insecure, safe in combat.
function Flyout:UpdateSelection(b)
	local f = b.flyout
	if not f then return end
	for _, fb in ipairs(f.buttons) do
		fb.selected:SetShown(fb.spellID == b.spellID)
	end
end

function Flyout:UpdateCooldowns(b)
	local f = b.flyout
	if not (f and f:IsShown()) then return end
	for _, fb in ipairs(f.buttons) do
		if fb:IsShown() then Widgets.UpdateSpellCooldown(fb.cooldown, fb.spellID) end
	end
end
