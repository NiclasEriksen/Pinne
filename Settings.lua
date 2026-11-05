-- Pinne: settings panel, registered in the game's Options > AddOns.
-- Functional options only; layout/appearance options come later.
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

local function CreateHeader(text, anchor, yOffset)
	local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yOffset or -20)
	fs:SetText(text)
	return fs
end

local function CreateCheckbox(label, tooltip, onClick)
	local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	cb.text = cb.text or cb.Text
	cb.text:SetFontObject("GameFontHighlight")
	cb.text:SetText(label)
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

-- Slider in the default options style. format(value) gives the label text.
local function CreateSlider(name, minV, maxV, step, lowText, highText, format, onChange)
	local slider = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
	slider:SetWidth(200)
	slider:SetMinMaxValues(minV, maxV)
	slider:SetValueStep(step)
	slider:SetObeyStepOnDrag(true)
	-- The template's labels: keyed children on newer clients, named globals on older ones.
	local function part(key) return slider[key] or _G[name .. key] end
	if part("Low") then part("Low"):SetText(lowText) end
	if part("High") then part("High"):SetText(highText) end
	function slider:SetLabel(value)
		local text = part("Text")
		if text then text:SetText(format(value)) end
	end
	slider:SetScript("OnValueChanged", function(self, value, userInput)
		value = math.floor(value / step + 0.5) * step
		self:SetLabel(value)
		if userInput then onChange(value) end
	end)
	return slider
end

-- ---------------------------------------------------------------------------
-- Left column: General
-- ---------------------------------------------------------------------------
local generalHeader = CreateHeader("General", subtitle)

local lockCheck = CreateCheckbox("Lock totem bar", "Prevents the totem bar from being moved. While unlocked, the bar is highlighted blue and can be dragged by its edge.",
	function(checked) ns.TotemBar:SetLocked(checked) end)
lockCheck:SetPoint("TOPLEFT", generalHeader, "BOTTOMLEFT", -2, -8)

local minimapCheck = CreateCheckbox("Show minimap button", "Shows the Pinne button around the minimap.",
	function(checked) ns.Minimap:SetShown(checked) end)
minimapCheck:SetPoint("TOPLEFT", lockCheck, "BOTTOMLEFT", 0, -4)

local rangeCheck = CreateCheckbox("Show when out of totem range",
	"Tints a totem's icon red when you are further than 30 yards from where it was placed. "
	.. "Not available inside instances, where the game hides your position.",
	function(checked) ns.char.showRange = checked end)
rangeCheck:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 0, -4)

-- ---------------------------------------------------------------------------
-- Left column: Bar
-- ---------------------------------------------------------------------------
local barHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
barHeader:SetPoint("TOPLEFT", rangeCheck, "BOTTOMLEFT", 2, -20) -- +2: checkboxes sit 2px left of headers
barHeader:SetText("Bar")

local backgroundCheck = CreateCheckbox("Show background",
	"Shows a background behind the totem bar.",
	function(checked) ns.TotemBar:SetShowBackground(checked) end)
backgroundCheck:SetPoint("TOPLEFT", barHeader, "BOTTOMLEFT", -2, -8)

local bordersCheck = CreateCheckbox("Show button borders",
	"Draws the default action button border around Pinne's buttons and icons.",
	function(checked) ns.TotemBar:SetDecorated(checked) end)
bordersCheck:SetPoint("TOPLEFT", backgroundCheck, "BOTTOMLEFT", 0, -4)

local scaleSlider = CreateSlider("PinneScaleSlider", 0.5, 2.0, 0.05, "50%", "200%",
	function(v) return ("Bar Scale: %d%%"):format(v * 100 + 0.5) end,
	function(v) ns.TotemBar:SetScale(v) end)
scaleSlider:SetPoint("TOPLEFT", bordersCheck, "BOTTOMLEFT", 4, -24)

local spacingSlider = CreateSlider("PinneSpacingSlider", 0, 20, 1, "0", "20",
	function(v) return ("Button Spacing: %d"):format(v) end,
	function(v) ns.TotemBar:SetSpacing(v) end)
spacingSlider:SetPoint("TOPLEFT", scaleSlider, "BOTTOMLEFT", 0, -32)

local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
resetButton:SetSize(160, 22)
resetButton:SetText("Reset Bar Position")
resetButton:SetPoint("TOPLEFT", spacingSlider, "BOTTOMLEFT", -4, -24)
resetButton:SetScript("OnClick", function() ns.TotemBar:ResetPosition() end)

-- ---------------------------------------------------------------------------
-- Left column: Recommended totems
-- ---------------------------------------------------------------------------
local recommendHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
recommendHeader:SetPoint("TOPLEFT", resetButton, "BOTTOMLEFT", 0, -20)
recommendHeader:SetText("Recommended Totems")

local recommendNote = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
recommendNote:SetPoint("TOPLEFT", recommendHeader, "BOTTOMLEFT", 0, -6)
recommendNote:SetWidth(290)
recommendNote:SetJustifyH("LEFT")
recommendNote:SetText("A totem glows when it's needed and isn't already down.")

local recommendChecks = {}
do
	local options = {
		{ key = "fear",    label = "Tremor Totem when a fear is coming",
		  tip = "When a hostile is seen casting a fear, when you target a mob or pull a boss previously seen fearing "
			.. "(learned automatically), or when you are feared. Party members' crowd control counts during a fear threat. "
			.. "/pinne fear shows or resets what has been learned." },
		{ key = "poison",  label = "Poison Cleansing Totem on poison",
		  tip = "When you or a party member has a poison." },
		{ key = "disease", label = "Disease Cleansing Totem on disease",
		  tip = "When you or a party member has a disease." },
	}
	local anchor, first = recommendNote, true
	for _, opt in ipairs(options) do
		local cb = CreateCheckbox(opt.label, opt.tip, function(checked) ns.Recommend:SetEnabled(opt.key, checked) end)
		cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", first and -2 or 0, first and -6 or -4)
		cb.key = opt.key
		recommendChecks[#recommendChecks + 1] = cb
		anchor, first = cb, false
	end
end

-- ---------------------------------------------------------------------------
-- Right column: Totems (which totem each element's button casts)
-- ---------------------------------------------------------------------------
local RIGHT_COLUMN = 330
local totemsHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
totemsHeader:SetPoint("TOP", generalHeader, "TOP")
totemsHeader:SetPoint("LEFT", panel, "LEFT", RIGHT_COLUMN, 0)
totemsHeader:SetText("Totems")

local totemsNote = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
totemsNote:SetPoint("TOPLEFT", totemsHeader, "BOTTOMLEFT", 0, -6)
totemsNote:SetWidth(280)
totemsNote:SetJustifyH("LEFT")
totemsNote:SetText("The totem each button casts. Only totems you know are listed.")

local dropdowns = {}

local function DropdownText(slot)
	local Spells = ns.Spells
	local assigned = ns.char.assigned[slot]
	local id = (assigned and Spells:IsKnown(assigned)) and assigned or Spells:KnownForSlot(slot)[1]
	if not id then return "|cff808080None known|r" end
	return Spells:GetName(id) or ("Spell " .. id)
end

local function CreateTotemDropdown(slotInfo, anchor, first)
	local label = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetWidth(60)
	label:SetJustifyH("LEFT")
	label:SetText(slotInfo.name)
	local c = slotInfo.color
	label:SetTextColor(c[1], c[2], c[3])
	if first then
		label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -18)
	else
		label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
	end

	local dd = CreateFrame("Frame", "PinneTotemDropdown" .. slotInfo.name, panel, "UIDropDownMenuTemplate")
	dd:SetPoint("LEFT", label, "RIGHT", -8, -2)
	UIDropDownMenu_SetWidth(dd, 200)
	-- Note: UIDropDownMenu_Initialize runs this immediately, before saved
	-- variables are loaded, so it must cope with ns.char being nil.
	UIDropDownMenu_Initialize(dd, function(_, level)
		if not ns.char then return end
		local Spells = ns.Spells
		local known = Spells:KnownForSlot(slotInfo.id)
		local info = UIDropDownMenu_CreateInfo()
		if #known == 0 then
			info.text = "None known"
			info.disabled = true
			info.notCheckable = true
			UIDropDownMenu_AddButton(info, level)
			return
		end
		local current = ns.char.assigned[slotInfo.id]
		for _, id in ipairs(known) do
			info.text = Spells:GetName(id) or ("Spell " .. id)
			info.icon = Spells:GetIcon(id)
			info.checked = (id == current)
			info.func = function()
				ns.TotemBar:Assign(slotInfo.id, id)
				UIDropDownMenu_SetText(dd, DropdownText(slotInfo.id))
			end
			UIDropDownMenu_AddButton(info, level)
		end
	end)
	dd.slot = slotInfo.id
	dropdowns[#dropdowns + 1] = dd
	return label
end

local lastTotemRow = totemsNote
for i, slotId in ipairs(ns.Totems.ORDER) do
	lastTotemRow = CreateTotemDropdown(ns.Totems.SLOTS[slotId], lastTotemRow, i == 1)
end

local combatNote = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
combatNote:SetPoint("TOPLEFT", lastTotemRow, "BOTTOMLEFT", 0, -16)
combatNote:SetText("Changes made in combat apply when combat ends.")

-- ---------------------------------------------------------------------------
-- Right column: Blizzard UI
-- ---------------------------------------------------------------------------
local blizzardHeader = CreateHeader("Blizzard UI", combatNote, -24)

local hideBlizzardCheck = CreateCheckbox("Hide Blizzard's totem bar",
	"Hides the game's own totem bar (with Call of the Elements), since Pinne replaces it. "
	.. "It stays visible in Edit Mode so it can still be positioned.",
	function(checked) ns.BlizzardBar:SetHidden(checked) end)
hideBlizzardCheck:SetPoint("TOPLEFT", blizzardHeader, "BOTTOMLEFT", -2, -8)

local syncSetCheck = CreateCheckbox("Program Call of the Elements",
	"Keeps Call of the Elements set to the totems on Pinne's buttons, so casting it drops the same four totems.",
	function(checked) ns.BlizzardBar:SetSyncTotemSet(checked) end)
syncSetCheck:SetPoint("TOPLEFT", hideBlizzardCheck, "BOTTOMLEFT", 0, -4)

-- ---------------------------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------------------------
function SettingsPanel_:Refresh()
	-- Nothing to show if saved variables or the bar failed to load.
	if not ns.db or not (ns.TotemBar and ns.TotemBar.IsLocked) then return end
	version:SetText(ns.version)
	lockCheck:SetChecked(ns.TotemBar:IsLocked())
	minimapCheck:SetChecked(ns.Minimap:IsShown())
	rangeCheck:SetChecked(ns.char.showRange)
	backgroundCheck:SetChecked(ns.char.bar.showBackground)
	bordersCheck:SetChecked(ns.char.bar.decorated)
	for _, cb in ipairs(recommendChecks) do cb:SetChecked(ns.char.recommend[cb.key]) end
	scaleSlider:SetValue(ns.char.bar.scale)
	scaleSlider:SetLabel(ns.char.bar.scale)
	spacingSlider:SetValue(ns.char.bar.spacing)
	spacingSlider:SetLabel(ns.char.bar.spacing)
	hideBlizzardCheck:SetChecked(ns.char.hideBlizzardBar)
	syncSetCheck:SetChecked(ns.char.syncTotemSet)
	for _, dd in ipairs(dropdowns) do
		UIDropDownMenu_SetText(dd, DropdownText(dd.slot))
	end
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
		if not pcall(Settings.OpenToCategory, category:GetID()) then
			pcall(Settings.OpenToCategory, category)
		end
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
