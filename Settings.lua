-- Pinne: settings panel, registered in the game's Options > AddOns.
-- One scrollable page in sections: Bar, Buttons, Recommended Totems, General.
---@class Pinne
local ns = select(2, ...)

---@class Pinne.Settings
local SettingsPanel_ = {}
ns.Settings = SettingsPanel_

local panel = CreateFrame("Frame", "PinneSettingsPanel")
panel.name = "Pinne"
panel:Hide()

-- Everything lives on a scroll child, so the page scrolls when it doesn't fit.
local scroll = CreateFrame("ScrollFrame", "PinneSettingsScroll", panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -4)
scroll:SetPoint("BOTTOMRIGHT", -28, 4)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(600, 800)
scroll:SetScrollChild(content)
scroll:HookScript("OnSizeChanged", function(self, width) content:SetWidth(width) end)

local LEFT, RIGHT = 16, 320 -- column x offsets
local SLIDER_WIDTH = 180
local lowest = 0 -- lowest y used, for the scroll height

-- ---------------------------------------------------------------------------
-- Layout helpers: a column is an x and a running y (downwards, negative).
-- ---------------------------------------------------------------------------
local function Column(x, y) return { x = x, y = y } end

-- Puts frame at the column's cursor (nudged by dx/dy) and moves the cursor
-- down by height.
local function Place(col, frame, height, dx, dy)
	frame:SetPoint("TOPLEFT", content, "TOPLEFT", col.x + (dx or 0), col.y + (dy or 0))
	col.y = col.y - height
	lowest = math.min(lowest, col.y)
end

local function Text(template, text)
	local fs = content:CreateFontString(nil, "ARTWORK", template)
	fs:SetJustifyH("LEFT")
	if text then fs:SetText(text) end
	return fs
end

-- Section title with a divider; returns the y below it.
local function Section(title, y)
	local fs = Text("GameFontNormal", title)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, y)
	local line = content:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.15)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -4)
	line:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	return y - 26
end

local function Tooltip(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", GameTooltip_Hide)
end

local function Checkbox(col, label, tooltip, onClick)
	local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
	cb:SetSize(26, 26)
	cb.text = cb.text or cb.Text
	cb.text:SetFontObject("GameFontHighlight")
	cb.text:SetText(label)
	cb:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		onClick(self:GetChecked())
	end)
	Tooltip(cb, label, tooltip)
	Place(col, cb, 26, -4)
	return cb
end

-- Slider in the default options style. format(value) gives the label text.
local function Slider(col, name, minV, maxV, step, lowText, highText, format, onChange)
	local slider = CreateFrame("Slider", name, content, "OptionsSliderTemplate")
	slider:SetWidth(SLIDER_WIDTH)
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
	function slider:Refresh(value)
		self:SetValue(value)
		self:SetLabel(value)
	end
	slider:SetScript("OnValueChanged", function(self, value, userInput)
		value = math.floor(value / step + 0.5) * step
		self:SetLabel(value)
		if userInput then onChange(value) end
	end)
	Place(col, slider, 48, 2, -18)
	return slider
end

-- Dropdown with a label on its left. init(dropdown, level) fills the menu.
local function Dropdown(col, name, label, width, init)
	local fs = Text("GameFontHighlight", label)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", col.x, col.y - 8)
	local dd = CreateFrame("Frame", name, content, "UIDropDownMenuTemplate")
	UIDropDownMenu_SetWidth(dd, width)
	-- UIDropDownMenu_Initialize runs init immediately, before saved variables
	-- are loaded: init must cope with ns.char being nil.
	UIDropDownMenu_Initialize(dd, init)
	Place(col, dd, 32, 74, 0)
	return dd
end

-- Up/down arrow button (scroll bar art).
local function ArrowButton(kind, tooltip, onClick)
	local b = CreateFrame("Button", nil, content)
	b:SetSize(22, 22)
	local base = "Interface\\Buttons\\UI-ScrollBar-Scroll" .. kind .. "Button-"
	b:SetNormalTexture(base .. "Up")
	b:SetPushedTexture(base .. "Down")
	b:SetDisabledTexture(base .. "Disabled")
	b:SetHighlightTexture(base .. "Highlight", "ADD")
	b:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onClick()
	end)
	Tooltip(b, tooltip)
	return b
end

-- ---------------------------------------------------------------------------
-- Header
-- ---------------------------------------------------------------------------
local title = Text("GameFontNormalLarge", "Pinne")
title:SetPoint("TOPLEFT", content, "TOPLEFT", LEFT, -16)

local version = Text("GameFontDisableSmall")
version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 6, 1)

local subtitle = Text("GameFontHighlightSmall", "Totem management: totem bar, durations, range and cooldowns.")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)

local y = -66

-- ---------------------------------------------------------------------------
-- Bar: look and placement
-- ---------------------------------------------------------------------------
y = Section("Bar", y)
local left, right = Column(LEFT, y), Column(RIGHT, y)

local layoutDropdown = Dropdown(left, "PinneLayoutDropdown", "Layout", 160, function(self, level)
	if not ns.char then return end
	local current = ns.TotemBar:GetLayout().key
	local info = UIDropDownMenu_CreateInfo()
	for _, l in ipairs(ns.TotemBar.LAYOUTS) do
		info.text = l.name
		info.checked = (l.key == current)
		info.func = function()
			ns.TotemBar:SetLayout(l.key)
			SettingsPanel_:Refresh()
		end
		UIDropDownMenu_AddButton(info, level)
	end
end)

local styleDropdown = Dropdown(left, "PinneStyleDropdown", "Style", 160, function(self, level)
	if not ns.char then return end
	local Widgets = ns.Widgets
	local current = Widgets.GetStyle()
	local info = UIDropDownMenu_CreateInfo()
	for _, style in ipairs(Widgets.STYLES) do
		info.text = Widgets.STYLE_NAMES[style]
		info.checked = (style == current)
		info.func = function()
			ns.TotemBar:SetStyle(style)
			UIDropDownMenu_SetText(self, Widgets.STYLE_NAMES[style])
		end
		UIDropDownMenu_AddButton(info, level)
	end
end)
left.y = left.y - 4

local scaleSlider = Slider(left, "PinneScaleSlider", 0.5, 2.0, 0.05, "50%", "200%",
	function(v) return ("Scale: %d%%"):format(v * 100 + 0.5) end,
	function(v) ns.TotemBar:SetScale(v) end)

local spacingSlider = Slider(left, "PinneSpacingSlider", 0, 30, 1, "0", "30",
	function(v) return ("Button Spacing: %d"):format(v) end,
	function(v) ns.TotemBar:SetSpacing(v) end)

local lockCheck = Checkbox(right, "Lock totem bar",
	"Prevents the totem bar from being moved. While unlocked, the bar is highlighted blue and can be dragged by its edge.",
	function(checked) ns.TotemBar:SetLocked(checked) end)

local backgroundCheck = Checkbox(right, "Show background", "Shows a background behind the totem bar.",
	function(checked) ns.TotemBar:SetShowBackground(checked) end)

local lifeBarCheck = Checkbox(right, "Show timer bars",
	"Shows a bar beside each button that drains as its totem's time runs out. "
	.. "Without them the buttons sit closer together.",
	function(checked) ns.TotemBar:SetShowLifeBars(checked) end)

local hotkeyCheck = Checkbox(right, "Show keybinds",
	"Shows each button's keybind in its corner. Bind keys under Key Bindings > AddOns > Pinne.",
	function(checked) ns.TotemBar:SetShowHotkeys(checked) end)

local fadeCheck = Checkbox(right, "Fade when idle",
	"Fades the totem bar out of combat while no totem is down. Shows fully again on mouseover "
	.. "and while the bar is unlocked.",
	function(checked) ns.char.bar.fadeIdle = checked end)

local fadeSlider = Slider(right, "PinneFadeSlider", 0, 1, 0.05, "0%", "100%",
	function(v) return ("Idle Opacity: %d%%"):format(v * 100 + 0.5) end,
	function(v) ns.char.bar.idleAlpha = v end)

local resetButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
resetButton:SetSize(SLIDER_WIDTH, 22)
resetButton:SetText("Reset Bar Position")
resetButton:SetScript("OnClick", function() ns.TotemBar:ResetPosition() end)
Place(right, resetButton, 22, 2, 2)

y = math.min(left.y, right.y) - 16

-- ---------------------------------------------------------------------------
-- Buttons: order on the bar, and the totem each one casts
-- ---------------------------------------------------------------------------
y = Section("Buttons", y)
local col = Column(LEFT, y)

local buttonsNote = Text("GameFontHighlightSmall",
	"Where each element sits in the layout, and the totem its button casts. Only totems you know are listed.")
buttonsNote:SetWidth(560)
Place(col, buttonsNote, 22)

local rows = {}

local function TotemText(slot)
	local Spells = ns.Spells
	local assigned = ns.char.assigned[slot]
	local id = (assigned and Spells:IsKnown(assigned)) and assigned or Spells:KnownForSlot(slot)[1]
	if not id then return "|cff808080None known|r" end
	return Spells:GetName(id) or ("Spell " .. id)
end

for i = 1, #ns.Totems.ORDER do
	local row = { index = i }
	rows[i] = row

	row.position = Text("GameFontDisable")
	row.position:SetWidth(90)
	row.position:SetPoint("TOPLEFT", content, "TOPLEFT", col.x, col.y - 8)

	row.up = ArrowButton("Up", "Move up", function() ns.TotemBar:Move(i, -1); SettingsPanel_:Refresh() end)
	row.up:SetPoint("TOPLEFT", content, "TOPLEFT", col.x + 92, col.y - 3)
	row.down = ArrowButton("Down", "Move down", function() ns.TotemBar:Move(i, 1); SettingsPanel_:Refresh() end)
	row.down:SetPoint("LEFT", row.up, "RIGHT", 0, 0)

	row.element = Text("GameFontHighlight")
	row.element:SetWidth(56)
	row.element:SetPoint("TOPLEFT", content, "TOPLEFT", col.x + 144, col.y - 8)

	row.dropdown = CreateFrame("Frame", "PinneTotemDropdown" .. i, content, "UIDropDownMenuTemplate")
	UIDropDownMenu_SetWidth(row.dropdown, 200)
	UIDropDownMenu_Initialize(row.dropdown, function(_, level)
		if not ns.char or not row.slot then return end
		local Spells = ns.Spells
		local slot = row.slot
		local known = Spells:KnownForSlot(slot)
		local info = UIDropDownMenu_CreateInfo()
		if #known == 0 then
			info.text = "None known"
			info.disabled = true
			info.notCheckable = true
			UIDropDownMenu_AddButton(info, level)
			return
		end
		local current = ns.char.assigned[slot]
		for _, id in ipairs(known) do
			info.text = Spells:GetName(id) or ("Spell " .. id)
			info.icon = Spells:GetIcon(id)
			info.checked = (id == current)
			info.func = function()
				ns.TotemBar:Assign(slot, id)
				UIDropDownMenu_SetText(row.dropdown, TotemText(slot))
			end
			UIDropDownMenu_AddButton(info, level)
		end
	end)
	Place(col, row.dropdown, 30, 186, 0)
end

local combatNote = Text("GameFontDisableSmall", "Changes made in combat apply when combat ends.")
Place(col, combatNote, 14, 0, -4)

y = col.y - 16

-- ---------------------------------------------------------------------------
-- Recommended totems
-- ---------------------------------------------------------------------------
y = Section("Recommended Totems", y)
col = Column(LEFT, y)

local recommendNote = Text("GameFontHighlightSmall", "A totem glows when it's needed and isn't already down.")
Place(col, recommendNote, 18)

local recommendChecks = {}
for _, opt in ipairs({
	{ key = "fear",    label = "Tremor Totem when a fear is coming",
	  tip = "When a hostile is seen casting a fear, when you target a mob or pull a boss previously seen fearing "
		.. "(learned automatically), or when you are feared. Party members' crowd control counts during a fear threat. "
		.. "/pinne fear shows or resets what has been learned." },
	{ key = "poison",  label = "Poison Cleansing Totem on poison",
	  tip = "When you or a party member has a poison." },
	{ key = "disease", label = "Disease Cleansing Totem on disease",
	  tip = "When you or a party member has a disease." },
}) do
	local cb = Checkbox(col, opt.label, opt.tip, function(checked) ns.Recommend:SetEnabled(opt.key, checked) end)
	cb.key = opt.key
	recommendChecks[#recommendChecks + 1] = cb
end

y = col.y - 16

-- ---------------------------------------------------------------------------
-- General
-- ---------------------------------------------------------------------------
y = Section("General", y)
left, right = Column(LEFT, y), Column(RIGHT, y)

local rangeCheck = Checkbox(left, "Show when out of totem range",
	"Tints a totem's icon red when you are further than 30 yards from where it was placed. "
	.. "Not available inside instances, where the game hides your position.",
	function(checked) ns.char.showRange = checked end)

local pulseCheck = Checkbox(left, "Pulse on totem ticks",
	"Totems with a repeating effect (Tremor, Poison and Disease Cleansing, Magma, Healing Stream, "
	.. "Mana Spring, Mana Tide, Earthbind) flash each time it triggers. Timed from when the totem went down.",
	function(checked) ns.char.pulse = checked end)

local minimapCheck = Checkbox(left, "Show minimap button", "Shows the Pinne button around the minimap.",
	function(checked) ns.Minimap:SetShown(checked) end)

local hideBlizzardCheck = Checkbox(right, "Hide Blizzard's totem bar",
	"Hides the game's own totem bar (with Call of the Elements), since Pinne replaces it. "
	.. "It stays visible in Edit Mode so it can still be positioned.",
	function(checked) ns.BlizzardBar:SetHidden(checked) end)

local syncSetCheck = Checkbox(right, "Program Call of the Elements",
	"Keeps Call of the Elements set to the totems on Pinne's buttons, so casting it drops the same four totems.",
	function(checked) ns.BlizzardBar:SetSyncTotemSet(checked) end)

content:SetHeight(-lowest + 16)

-- ---------------------------------------------------------------------------
-- Refresh
-- ---------------------------------------------------------------------------
local function RefreshRows()
	local TotemBar, Totems = ns.TotemBar, ns.Totems
	local layout, order = TotemBar:GetLayout(), TotemBar:GetOrder()
	for i, row in ipairs(rows) do
		local slot = order[i]
		local info = Totems.SLOTS[slot]
		row.slot = slot
		row.position:SetText(layout.positions[i])
		row.element:SetText(info.name)
		row.element:SetTextColor(info.color[1], info.color[2], info.color[3])
		row.up:SetEnabled(i > 1)
		row.down:SetEnabled(i < #rows)
		UIDropDownMenu_SetText(row.dropdown, TotemText(slot))
	end
end

function SettingsPanel_:Refresh()
	-- Nothing to show if saved variables or the bar failed to load.
	if not ns.db or not (ns.TotemBar and ns.TotemBar.IsLocked) then return end
	local bar = ns.char.bar
	version:SetText(ns.version)
	UIDropDownMenu_SetText(layoutDropdown, ns.TotemBar:GetLayout().name)
	UIDropDownMenu_SetText(styleDropdown, ns.Widgets.STYLE_NAMES[ns.Widgets.GetStyle()])
	scaleSlider:Refresh(bar.scale)
	spacingSlider:Refresh(bar.spacing)
	lockCheck:SetChecked(ns.TotemBar:IsLocked())
	backgroundCheck:SetChecked(bar.showBackground)
	lifeBarCheck:SetChecked(bar.showLifeBar)
	hotkeyCheck:SetChecked(bar.showHotkeys)
	fadeCheck:SetChecked(bar.fadeIdle)
	fadeSlider:Refresh(bar.idleAlpha)
	RefreshRows()
	for _, cb in ipairs(recommendChecks) do cb:SetChecked(ns.char.recommend[cb.key]) end
	rangeCheck:SetChecked(ns.char.showRange)
	pulseCheck:SetChecked(ns.char.pulse)
	minimapCheck:SetChecked(ns.Minimap:IsShown())
	hideBlizzardCheck:SetChecked(ns.char.hideBlizzardBar)
	syncSetCheck:SetChecked(ns.char.syncTotemSet)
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

-- Opening the options window from addon code taints it: Blizzard's own pages
-- in it (Keybindings) then get blocked, e.g. SetBinding blamed on Pinne.
-- C_SettingsUtil.OpenSettingsPanel opens it from the game side, untainted.
local SettingsUtil = C_SettingsUtil

function SettingsPanel_:Open()
	if category and SettingsUtil and SettingsUtil.OpenSettingsPanel
		and pcall(SettingsUtil.OpenSettingsPanel, category:GetID()) then
		return
	end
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
		if not (SettingsUtil and SettingsUtil.CloseSettingsPanel and pcall(SettingsUtil.CloseSettingsPanel)) then
			HideUIPanel(SettingsPanel)
		end
	else
		self:Open()
	end
end
