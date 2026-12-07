-- Pinne: shared button pieces for the bar and the flyouts.
local _, ns = ...

local Widgets = {}
ns.Widgets = Widgets

-- Default action button look: icon, quickslot border, pushed/highlight, cooldown.
function Widgets.SkinActionButton(b, size)
	b:SetSize(size, size)

	b.icon = b:CreateTexture(nil, "BACKGROUND", nil, 1)
	b.icon:SetAllPoints()

	local normal = b:CreateTexture(nil, "ARTWORK")
	normal:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	normal:SetSize(size * 64 / 36, size * 64 / 36)
	normal:SetPoint("CENTER", 0, -1)
	b:SetNormalTexture(normal)
	b.border = normal
	b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

	b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cooldown:SetAllPoints()
	b.cooldown:SetDrawEdge(false)
end

-- ---------------------------------------------------------------------------
-- Button styles
-- ---------------------------------------------------------------------------
--   blizzard  the default action button border (quickslot art)
--   plain     no border; icons cropped a little, since default icons have
--             their own edge baked in
--   shadow    cropped icons with slightly rounded corners and a soft black
--             shadow on both sides of the edge
-- Textures only, so styles can change in combat.
Widgets.STYLES = { "blizzard", "plain", "shadow" }
Widgets.STYLE_NAMES = { blizzard = "Blizzard", plain = "Plain", shadow = "Shadow" }

local MEDIA = "Interface\\AddOns\\" .. ns.name .. "\\Media\\"
local SHADOW_TEXTURE = MEDIA .. "shadow.png"
local MASK_TEXTURE = MEDIA .. "mask.png"
local SHADOW_SCALE = 4 / 3 -- shadow.png: the icon spans the middle 3/4

function Widgets.GetStyle()
	local style = ns.char and ns.char.bar.style
	return Widgets.STYLE_NAMES[style] and style or "blizzard"
end

local function Crop(icon, cropped)
	if cropped then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else icon:SetTexCoord(0, 1, 0, 1) end
end

-- Hides or shows the shadow of a frame styled with ApplyStyle.
function Widgets.SetShadowShown(frame, shown)
	if frame.pinneShadow then frame.pinneShadow:SetShown(shown and true or false) end
end

-- frame: the square the icons fill. border: its quickslot border texture, if
-- any. size: frame's size (defaults to its current width). ...: icon textures.
function Widgets.ApplyStyle(frame, border, size, ...)
	local style = Widgets.GetStyle()
	-- Alpha, not Hide: a button may re-show its normal texture on state changes.
	if border then border:SetAlpha(style == "blizzard" and 1 or 0) end

	local shadow = style == "shadow"
	if shadow and not frame.pinneShadow then
		local t = frame:CreateTexture(nil, "OVERLAY", nil, -8) -- above the icons, below text
		t:SetTexture(SHADOW_TEXTURE)
		t:SetVertexColor(0, 0, 0)
		t:SetPoint("CENTER")
		frame.pinneShadow = t
		local m = frame:CreateMaskTexture()
		m:SetTexture(MASK_TEXTURE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		m:SetAllPoints(frame)
		frame.pinneMask = m
	end
	if frame.pinneShadow then
		local s = (size or frame:GetWidth()) * SHADOW_SCALE
		frame.pinneShadow:SetSize(s, s)
		frame.pinneShadow:SetShown(shadow)
	end

	for i = 1, select("#", ...) do
		local icon = select(i, ...)
		if icon then
			Crop(icon, style ~= "blizzard")
			if frame.pinneMask and icon.pinneMasked ~= shadow then
				if shadow then icon:AddMaskTexture(frame.pinneMask) else icon:RemoveMaskTexture(frame.pinneMask) end
				icon.pinneMasked = shadow
			end
		end
	end
end

-- SetTexture accepts secret values; pcall in case this client doesn't.
function Widgets.SetIconSafe(texture, icon)
	if not pcall(texture.SetTexture, texture, icon) then texture:SetTexture(nil) end
	Widgets.ReapplyCrop(texture)
end

-- Setting a texture may reset its cropping; call after changing an icon.
function Widgets.ReapplyCrop(texture)
	Crop(texture, Widgets.GetStyle() ~= "blizzard")
end

-- Spell cooldown on a Cooldown frame, ignoring the global cooldown.
-- spellID: any totem ID; the highest known rank is used.
function Widgets.UpdateSpellCooldown(cooldown, spellID)
	local id = spellID and ns.Spells:HighestKnownRank(spellID)
	if not id then
		cooldown:Clear()
		return
	end
	-- Engine path (secret-safe). true: ignore the global cooldown.
	if C_Spell and C_Spell.GetSpellCooldownDuration and cooldown.SetCooldownFromDurationObject then
		local ok, d = pcall(C_Spell.GetSpellCooldownDuration, id, true)
		if ok and d then
			pcall(cooldown.SetCooldownFromDurationObject, cooldown, d, true)
			return
		end
	end
	-- Readable fallback.
	local start, duration
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = C_Spell.GetSpellCooldown(id)
		if info then start, duration = info.startTime, info.duration end
	elseif GetSpellCooldown then
		start, duration = GetSpellCooldown(id)
	end
	if ns.IsSecret(start) or ns.IsSecret(duration) then return end
	if start and duration and duration > 1.5 then
		cooldown:SetCooldown(start, duration)
	else
		cooldown:Clear()
	end
end

-- true = not enough mana, false = fine, nil = unknown (secret).
local IsSpellUsable = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
function Widgets.LacksMana(spellID)
	local id = spellID and ns.Spells:HighestKnownRank(spellID)
	if not id or not IsSpellUsable then return nil end
	local ok, _, noMana = pcall(IsSpellUsable, id)
	if not ok or ns.IsSecret(noMana) then return nil end
	return noMana and true or false
end

Widgets.MANA_TINT = { 0.5, 0.5, 1.0 }   -- default action bar out-of-mana blue
Widgets.RANGE_TINT = { 0.8, 0.1, 0.1 }  -- default action bar out-of-range red

-- Applies the mana tint to a texture; unknown leaves it as it was.
function Widgets.ApplyManaTint(texture, spellID)
	local noMana = Widgets.LacksMana(spellID)
	if noMana == true then
		texture:SetVertexColor(unpack(Widgets.MANA_TINT))
	elseif noMana == false then
		texture:SetVertexColor(1, 1, 1)
	end
end
