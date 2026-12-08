-- Pinne: shared button pieces for the bar and the flyouts.
---@class Pinne
local ns = select(2, ...)

---@class Pinne.Widgets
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
--   round     circular icons in a gold ring (bar only: flyouts use Blizzard)
-- Textures only, so styles can change in combat.
Widgets.STYLES = { "blizzard", "plain", "shadow", "round" }
Widgets.STYLE_NAMES = { blizzard = "Blizzard", plain = "Plain", shadow = "Shadow", round = "Round" }

local MEDIA = "Interface\\AddOns\\" .. ns.name .. "\\Media\\"
local OVERLAY_SCALE = 4 / 3 -- overlay art: the icon spans the middle 3/4
local SQUARE_SWIPE = "Interface\\Buttons\\WHITE8X8"

-- Art per style: overlay drawn over the icon edge, mask shaping the icons,
-- highlight/pushed textures and cooldown swipe.
local STYLE_ART = {
	shadow = { overlay = MEDIA .. "shadow.png", tint = { 0, 0, 0 }, mask = MEDIA .. "mask.png" },
	round  = { overlay = MEDIA .. "round_border.png", mask = MEDIA .. "round_mask.png", circular = true },
}

function Widgets.GetStyle()
	local style = ns.char and ns.char.bar.style
	return Widgets.STYLE_NAMES[style] and style or "blizzard"
end

-- Flyouts keep the square look under the round style.
function Widgets.FlyoutStyle()
	local style = Widgets.GetStyle()
	return style == "round" and "blizzard" or style
end

local function Crop(icon, cropped)
	if cropped then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else icon:SetTexCoord(0, 1, 0, 1) end
end

-- The frame's mask for style (created on first need); nil for unmasked styles.
local function StyleMask(frame, style)
	local art = STYLE_ART[style]
	if not art then return nil end
	if not frame.pinneMask then
		frame.pinneMask = frame:CreateMaskTexture()
		frame.pinneMask:SetAllPoints(frame)
	end
	if frame.pinneMaskFile ~= art.mask then
		frame.pinneMask:SetTexture(art.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		frame.pinneMaskFile = art.mask
	end
	return frame.pinneMask
end

local function SetMasked(frame, masked, texture)
	if not texture or not frame.pinneMask or (texture.pinneMasked or false) == masked then return end
	if masked then texture:AddMaskTexture(frame.pinneMask) else texture:RemoveMaskTexture(frame.pinneMask) end
	texture.pinneMasked = masked
end

-- Shapes extra textures on frame (flashes, animation copies) like its icons,
-- for the current bar style.
function Widgets.ApplyMask(frame, ...)
	local masked = StyleMask(frame, Widgets.GetStyle()) ~= nil
	for i = 1, select("#", ...) do SetMasked(frame, masked, (select(i, ...))) end
end

-- Hides or shows the overlay (shadow / ring) of a frame styled with ApplyStyle.
function Widgets.SetShadowShown(frame, shown)
	if frame.pinneOverlay then frame.pinneOverlay:SetShown(shown and true or false) end
end

local function ApplySwipe(cooldown, circular)
	if not cooldown or (cooldown.pinneCircular or false) == circular then return end
	cooldown.pinneCircular = circular
	pcall(cooldown.SetSwipeTexture, cooldown, circular and STYLE_ART.round.mask or SQUARE_SWIPE)
	pcall(cooldown.SetSwipeColor, cooldown, 0, 0, 0, 0.8)
	if cooldown.SetUseCircularEdge then pcall(cooldown.SetUseCircularEdge, cooldown, circular) end
end

-- frame: the square the icons fill. border: its quickslot border texture, if
-- any. size: frame's size (defaults to its current width). ...: icon textures.
function Widgets.ApplyStyle(frame, border, size, ...)
	return Widgets.ApplyStyleAs(Widgets.GetStyle(), frame, border, size, ...)
end

function Widgets.ApplyStyleAs(style, frame, border, size, ...)
	-- Alpha, not Hide: a button may re-show its normal texture on state changes.
	if border then border:SetAlpha(style == "blizzard" and 1 or 0) end

	local art = STYLE_ART[style]
	if art and not frame.pinneOverlay then
		frame.pinneOverlay = frame:CreateTexture(nil, "OVERLAY", nil, -8) -- above the icons, below text
		frame.pinneOverlay:SetPoint("CENTER")
	end
	local overlay = frame.pinneOverlay
	if overlay then
		if art then
			overlay:SetTexture(art.overlay)
			local tint = art.tint or { 1, 1, 1 }
			overlay:SetVertexColor(tint[1], tint[2], tint[3])
			local s = (size or frame:GetWidth()) * OVERLAY_SCALE
			overlay:SetSize(s, s)
		end
		overlay:SetShown(art ~= nil)
	end

	local masked = StyleMask(frame, style) ~= nil
	for i = 1, select("#", ...) do
		local icon = select(i, ...)
		if icon then
			Crop(icon, style ~= "blizzard")
			SetMasked(frame, masked, icon)
		end
	end
	-- Square hover/pressed art would poke out of a shaped icon.
	if frame:IsObjectType("Button") then
		SetMasked(frame, masked, frame:GetHighlightTexture())
		SetMasked(frame, masked, frame:GetPushedTexture())
	end
	ApplySwipe(frame.cooldown, art ~= nil and art.circular == true)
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
