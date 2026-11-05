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

-- Button decoration (the quickslot border). Off: no border, and icons are
-- cropped a little, since default icons have their own edge baked in.
-- Textures only, so this is safe in combat.
-- (Alpha, not Hide: a button may re-show its normal texture on state changes.)
function Widgets.ApplyDecoration(on, border, ...)
	if border then border:SetAlpha(on and 1 or 0) end
	for i = 1, select("#", ...) do
		local icon = select(i, ...)
		if icon then
			if on then icon:SetTexCoord(0, 1, 0, 1) else icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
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
	local on = not ns.char or ns.char.bar.decorated
	Widgets.ApplyDecoration(on, nil, texture)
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
