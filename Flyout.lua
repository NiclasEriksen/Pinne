-- Pinne: per-element flyout listing the known totems, shown on mouseover.
--   Left-click:  cast that totem (the button keeps its assigned totem)
--   Right-click: make it the button's assigned totem
--
-- Works in combat through secure snippets (SecureHandlerWrapScript): showing
-- and hiding the flyout, and re-pointing the main button's spell, run in the
-- game's restricted environment. Snippets were broken on early Forever builds
-- (fixed in 1.60.1.70009, per ShamanPower), so they are probed first; if they
-- don't work the flyout falls back to out-of-combat only.
local _, ns = ...
local Widgets = ns.Widgets

local Flyout = {}
ns.Flyout = Flyout

local SIZE = 30
local SPACING = 4
local INSET = 5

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
local SHOW_ON_ENTER = [[
	if (owner:GetAttribute("count") or 0) > 0 then owner:Show() end
]]
local HIDE_IF_LEFT = [[
	if not owner:IsUnderMouse(true) and not owner:GetFrameRef("main"):IsUnderMouse(true) then
		owner:Hide()
	end
]]
local ASSIGN_ON_RIGHT_CLICK = [[
	if button == "RightButton" then
		owner:GetFrameRef("main"):SetAttribute("spell1", self:GetAttribute("spell1"))
	end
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
		SecureHandlerWrapScript(fb, "OnClick", f, ASSIGN_ON_RIGHT_CLICK)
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
	f:SetPoint("BOTTOM", b, "TOP", 0, 0)
	f:SetWidth(SIZE + INSET * 2)
	f:SetHeight(1)
	f:SetFrameLevel(b:GetFrameLevel() + 10)
	f:EnableMouse(true)
	f:SetAttribute("count", 0)
	f:Hide()
	f.main = b
	f.buttons = {}
	b.flyout = f

	local bg = CreateFrame("Frame", nil, f, "BackdropTemplate")
	bg:SetAllPoints()
	bg:SetFrameLevel(f:GetFrameLevel())
	bg:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	bg:SetBackdropColor(0, 0, 0, 0.8)
	bg:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r, TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b)

	f:HookScript("OnShow", function()
		Flyout:UpdateCooldowns(b)
		Flyout:UpdateSelection(b)
	end)
	f:SetScript("OnUpdate", Tick)

	if Flyout.secure then
		SecureHandlerSetFrameRef(f, "main", b)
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
		Widgets.ApplyDecoration(ns.char.bar.decorated, fb.border, fb.icon)
		fb:ClearAllPoints()
		fb:SetPoint("BOTTOM", f, "BOTTOM", 0, INSET + (i - 1) * (SIZE + SPACING))
		fb:Show()
	end
	for i = #known + 1, #f.buttons do f.buttons[i]:Hide() end
	f:SetHeight(#known > 0 and (INSET * 2 + #known * SIZE + (#known - 1) * SPACING) or 1)
	f:SetAttribute("count", #known)
	if #known == 0 then f:Hide() end
	self:UpdateSelection(b)
end

function Flyout:ApplyDecoration(b, on)
	local f = b.flyout
	if not f then return end
	for _, fb in ipairs(f.buttons) do Widgets.ApplyDecoration(on, fb.border, fb.icon) end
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
