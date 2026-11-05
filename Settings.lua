-- Pinne: placeholder settings panel, registered in the game's Options > AddOns.
local _, ns = ...

local SettingsPanel_ = {}
ns.Settings = SettingsPanel_

local panel = CreateFrame("Frame", "PinneSettingsPanel")
panel.name = "Pinne"
panel:Hide()

-- Header, laid out like Blizzard's own option pages.
local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Pinne")

local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 1)

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
subtitle:SetPoint("RIGHT", -32, 0)
subtitle:SetJustifyH("LEFT")
subtitle:SetText("Totem management: totem bar, durations, range and cooldowns.")

local function CreateCheckbox(label, tooltip, onClick)
	local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	cb.text = cb.text or cb.Text
	cb.text:SetFontObject("GameFontHighlight")
	cb.text:SetText(label)
	cb.tooltipText = label
	cb.tooltipRequirement = tooltip
	cb:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		onClick(self:GetChecked())
	end)
	cb:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(label, 1, 1, 1)
		GameTooltip:AddLine(tooltip, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	cb:SetScript("OnLeave", GameTooltip_Hide)
	return cb
end

local generalHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
generalHeader:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -20)
generalHeader:SetText("General")

local lockCheck = CreateCheckbox("Lock totem bar", "Prevents the totem bar from being moved and hides its background.",
	function(checked) ns.TotemBar:SetLocked(checked) end)
lockCheck:SetPoint("TOPLEFT", generalHeader, "BOTTOMLEFT", -2, -8)

local minimapCheck = CreateCheckbox("Show minimap button", "Shows the Pinne button around the minimap.",
	function(checked) ns.Minimap:SetShown(checked) end)
minimapCheck:SetPoint("TOPLEFT", lockCheck, "BOTTOMLEFT", 0, -4)

local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
resetButton:SetSize(160, 22)
resetButton:SetText("Reset Bar Position")
resetButton:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 2, -12)
resetButton:SetScript("OnClick", function() ns.TotemBar:ResetPosition() end)

local placeholder = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
placeholder:SetPoint("TOPLEFT", resetButton, "BOTTOMLEFT", 0, -24)
placeholder:SetText("More options coming soon.")

function SettingsPanel_:Refresh()
	if not ns.db then return end
	version:SetText(ns.version)
	lockCheck:SetChecked(ns.TotemBar:IsLocked())
	minimapCheck:SetChecked(ns.Minimap:IsShown())
end

panel:SetScript("OnShow", function() SettingsPanel_:Refresh() end)

-- ---------------------------------------------------------------------------
-- Registration / opening
-- ---------------------------------------------------------------------------
local category

ns:OnInit(function()
	if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
		category = Settings.RegisterCanvasLayoutCategory(panel, "Pinne")
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end)

function SettingsPanel_:Open()
	if category and Settings.OpenToCategory then
		Settings.OpenToCategory(category:GetID())
	elseif InterfaceOptionsFrame_OpenToCategory then
		InterfaceOptionsFrame_OpenToCategory(panel)
		InterfaceOptionsFrame_OpenToCategory(panel) -- first call may only open the frame
	end
end

function SettingsPanel_:Toggle()
	if SettingsPanel and SettingsPanel:IsShown() and panel:IsVisible() then
		HideUIPanel(SettingsPanel)
	else
		self:Open()
	end
end
