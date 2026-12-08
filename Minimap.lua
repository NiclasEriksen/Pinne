-- Pinne: minimap button, styled like the default tracking button.
---@class Pinne
local ns = select(2, ...)

---@class Pinne.Minimap
local MinimapButton = {}
ns.Minimap = MinimapButton

local btn = CreateFrame("Button", "PinneMinimapButton", Minimap)
btn:SetSize(31, 31)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(20, 20)
bg:SetPoint("TOPLEFT", 7, -5)
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(17, 17)
icon:SetPoint("TOPLEFT", 7, -6)
icon:SetTexture(ns.icon)
icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
btn.icon = icon

local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

-- Icon nudges down on press, like Blizzard's minimap buttons.
btn:SetScript("OnMouseDown", function() icon:SetPoint("TOPLEFT", 8, -7) end)
btn:SetScript("OnMouseUp", function() icon:SetPoint("TOPLEFT", 7, -6) end)

local function UpdatePosition()
	local angle = math.rad(ns.db.minimap.angle or 215)
	local radius = (Minimap:GetWidth() / 2) + 5
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

btn:SetScript("OnDragStart", function(self)
	self:LockHighlight()
	self:SetScript("OnUpdate", function()
		local cx, cy = Minimap:GetCenter()
		local scale = Minimap:GetEffectiveScale()
		local mx, my = GetCursorPosition()
		ns.db.minimap.angle = math.deg(math.atan2(my / scale - cy, mx / scale - cx))
		UpdatePosition()
	end)
end)

btn:SetScript("OnDragStop", function(self)
	self:SetScript("OnUpdate", nil)
	self:UnlockHighlight()
end)

btn:SetScript("OnClick", function(_, button)
	if button == "RightButton" then
		ns.TotemBar:SetLocked(not ns.TotemBar:IsLocked())
	else
		ns.Settings:Toggle()
	end
end)

btn:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("Pinne", 1, 1, 1)
	GameTooltip:AddLine(ns.version, NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("|cffffffffLeft-click:|r Open settings", 0.8, 0.8, 0.8)
	GameTooltip:AddLine("|cffffffffRight-click:|r " .. (ns.TotemBar:IsLocked() and "Unlock" or "Lock") .. " totem bar", 0.8, 0.8, 0.8)
	GameTooltip:AddLine("|cffffffffDrag:|r Move this button", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end)
btn:SetScript("OnLeave", GameTooltip_Hide)

function MinimapButton:SetShown(shown)
	ns.db.minimap.hide = not shown
	btn:SetShown(shown)
	if shown then UpdatePosition() end
	if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
end

function MinimapButton:IsShown() return not ns.db.minimap.hide end

ns:OnInit(function()
	MinimapButton:SetShown(not ns.db.minimap.hide)
end)
