-- Pinne: the totem bar. Four action-button styled slots, one per element.
local _, ns = ...
local Totems = ns.Totems

local TotemBar = {}
ns.TotemBar = TotemBar

local BUTTON_SIZE = 36
local SPACING = 6
local PADDING = 8

-- ---------------------------------------------------------------------------
-- Container (styled like the default UI's dialog boxes when unlocked)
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
bar:SetBackdropColor(0, 0, 0, 0.6)
bar:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r, TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b)
TotemBar.frame = bar

bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
bar.label:SetPoint("BOTTOM", bar, "TOP", 0, 2)
bar.label:SetText("Pinne")

bar:SetScript("OnDragStart", function(self)
	if not ns.char.bar.locked then self:StartMoving() end
end)
bar:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relativePoint, x, y = self:GetPoint()
	local cfg = ns.char.bar
	cfg.point, cfg.relativePoint, cfg.x, cfg.y = point, relativePoint, x, y
end)

-- ---------------------------------------------------------------------------
-- Slot buttons
-- NOTE: plain Buttons for now. When casting is added these become
-- SecureActionButtonTemplate and layout changes must respect combat lockdown.
-- ---------------------------------------------------------------------------
local buttons = {}

local function CreateSlotButton(index, slotInfo)
	local b = CreateFrame("Button", "PinneTotemButton" .. index, bar)
	b:SetSize(BUTTON_SIZE, BUTTON_SIZE)
	b.slot = slotInfo

	-- Empty-slot placeholder: the element's icon, greyed out. The live totem icon
	-- sits on top of it; when no totem is down that texture is empty, so the
	-- placeholder shows through without us having to test (possibly secret) state.
	b.placeholder = b:CreateTexture(nil, "BACKGROUND", nil, 0)
	b.placeholder:SetAllPoints()
	b.placeholder:SetTexture(slotInfo.icon)
	b.placeholder:SetDesaturated(true)
	b.placeholder:SetAlpha(0.4)

	b.icon = b:CreateTexture(nil, "BACKGROUND", nil, 1)
	b.icon:SetAllPoints()

	-- Default action button border
	local normal = b:CreateTexture(nil, "ARTWORK")
	normal:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	normal:SetSize(BUTTON_SIZE * 64 / 36, BUTTON_SIZE * 64 / 36)
	normal:SetPoint("CENTER", 0, -1)
	b:SetNormalTexture(normal)
	b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

	b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cooldown:SetAllPoints()
	b.cooldown:SetReverse(true)
	b.cooldown:SetHideCountdownNumbers(true)

	b.timer = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.timer:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)

	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if (self.active or self.secret) and GameTooltip.SetTotem then
			GameTooltip:SetTotem(self.slot.id)
		else
			local c = self.slot.color
			GameTooltip:SetText(self.slot.name .. " Totem", c[1], c[2], c[3])
			GameTooltip:AddLine("No totem active", 0.7, 0.7, 0.7)
		end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)

	-- Forward drags to the bar so the whole thing can be moved via any button.
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function() bar:GetScript("OnDragStart")(bar) end)
	b:SetScript("OnDragStop", function() bar:GetScript("OnDragStop")(bar) end)

	return b
end

for i, slotId in ipairs(Totems.ORDER) do
	local b = CreateSlotButton(i, Totems.SLOTS[slotId])
	b:SetPoint("LEFT", bar, "LEFT", PADDING + (i - 1) * (BUTTON_SIZE + SPACING), 0)
	buttons[i] = b
end

bar:SetSize(PADDING * 2 + #buttons * BUTTON_SIZE + (#buttons - 1) * SPACING, BUTTON_SIZE + PADDING * 2)

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------
local function SetIcon(b, icon)
	-- SetTexture accepts secret values; pcall in case this client doesn't.
	if not pcall(b.icon.SetTexture, b.icon, icon) then b.icon:SetTexture(nil) end
end

local function UpdateButton(b)
	local slot = b.slot.id
	local state = Totems:Query(slot)
	local d = Totems.HAS_DURATION_OBJECTS and Totems:GetSlotDuration(slot) or nil

	b.secret = state.secret
	b.active = state.active
	b.expires = state.active and (state.startTime + state.duration) or nil

	if state.active == false then
		-- Known empty.
		b.icon:SetTexture(nil)
		b.cooldown:Clear()
		Totems:UnbindCountdownText(b.timer)
		b.timer:SetText("")
		b.cooldown:SetHideCountdownNumbers(true)
		return
	end

	SetIcon(b, state.icon)

	-- Sweep: engine-drawn from the duration object when available (clears
	-- itself when the slot is empty), else from readable numbers.
	if d then
		pcall(b.cooldown.SetCooldownFromDurationObject, b.cooldown, d, true)
	elseif state.active then
		b.cooldown:SetCooldown(state.startTime, state.duration)
	else
		b.cooldown:Clear()
	end

	-- Text: preferably written and coloured by the game from the duration
	-- object (works in and out of combat). Fallbacks: our own text when the
	-- values are readable, else the cooldown widget's built-in numbers.
	b.engineText = false
	if d and Totems:BindCountdownText(b.timer, d) then
		b.engineText = true
		b.cooldown:SetHideCountdownNumbers(true)
	elseif state.active then
		Totems:UnbindCountdownText(b.timer)
		b.cooldown:SetHideCountdownNumbers(true)
	else
		Totems:UnbindCountdownText(b.timer)
		b.timer:SetText("")
		b.cooldown:SetHideCountdownNumbers(false)
	end
end

function TotemBar:Update()
	for _, b in ipairs(buttons) do UpdateButton(b) end
end

local throttle = 0
bar:SetScript("OnUpdate", function(_, elapsed)
	throttle = throttle + elapsed
	if throttle < 0.1 then return end
	throttle = 0
	local now = GetTime()
	for _, b in ipairs(buttons) do
		if b.active then
			local remaining = b.expires - now
			if remaining > 0 then
				if not b.engineText then
					b.timer:SetText(Totems.FormatTime(remaining))
					b.timer:SetTextColor(unpack(Totems.GetTimeColor(remaining)))
				end
			else
				UpdateButton(b)
			end
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Position / lock
-- ---------------------------------------------------------------------------
function TotemBar:ApplyPosition()
	local cfg = ns.char.bar
	bar:ClearAllPoints()
	bar:SetPoint(cfg.point, UIParent, cfg.relativePoint, cfg.x, cfg.y)
	bar:SetScale(cfg.scale)
end

function TotemBar:ResetPosition()
	local d = ns.defaults.char.bar
	local cfg = ns.char.bar
	cfg.point, cfg.relativePoint, cfg.x, cfg.y = d.point, d.relativePoint, d.x, d.y
	self:ApplyPosition()
end

function TotemBar:SetLocked(locked)
	ns.char.bar.locked = locked
	bar:EnableMouse(not locked)
	-- Backdrop and label only visible while unlocked (for positioning).
	local a = locked and 0 or 1
	bar:SetBackdropColor(0, 0, 0, 0.6 * a)
	bar:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r, TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b, a)
	bar.label:SetShown(not locked)
	if ns.Settings and ns.Settings.Refresh then ns.Settings:Refresh() end
end

function TotemBar:IsLocked() return ns.char.bar.locked end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------
ns:OnInit(function()
	TotemBar:ApplyPosition()
	TotemBar:SetLocked(ns.char.bar.locked)
	TotemBar:Update()
end)

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() TotemBar:Update() end)
-- The slot argument is unreliable on Forever; refresh every slot.
ns:RegisterEvent("PLAYER_TOTEM_UPDATE", function() TotemBar:Update() end)
-- Secret values clear after combat; resync.
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() TotemBar:Update() end)
