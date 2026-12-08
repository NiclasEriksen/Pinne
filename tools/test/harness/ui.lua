-- What a player does: the bar's buttons and flyouts, the mouse, slash commands, the options window, and what
-- they're told (c.printed).
local H, P = ...
local Client = H.Client

-- The bar's button for a totem slot (1 Fire, 2 Earth, 3 Water, 4 Air).
function Client:Button(slot)
    for _, b in ipairs(self.ns.TotemBar.buttons) do
        if b.slot.id == slot then return b end
    end
    error("no button for slot " .. tostring(slot))
end

-- The mouse moves onto a frame (OnEnter), or off what it was over (OnLeave).
-- (as the client: the mouse is already over the new frame when the old one's OnLeave runs)
function Client:Hover(f)
    local old = self.mouse
    self.mouse = f
    if old and old ~= f then old:Run("OnLeave") end
    f:Run("OnEnter")
end
function Client:Unhover()
    local f = self.mouse
    self.mouse = nil
    if f then f:Run("OnLeave") end
end

-- The flyout's buttons in view: their spell ids, nearest the bar first.
function Client:FlyoutSpells(slot)
    local out = {}
    for _, fb in ipairs(self:Button(slot).flyout.buttons) do
        if fb:IsShown() then out[#out + 1] = fb.spellID end
    end
    return out
end
-- The flyout's button for a totem (any rank id).
function Client:FlyoutButton(slot, id)
    for _, fb in ipairs(self:Button(slot).flyout.buttons) do
        if fb.spellID == id and fb:IsShown() then return fb end
    end
    error("no flyout button for " .. tostring(id))
end

-- A slash command as typed: "/pinne lock" (or without the /pinne: "lock").
function Client:Slash(text)
    if not text:find("^/") then text = "/pinne " .. text end
    local cmd, rest = text:match("^(/%S+)%s*(.-)$")
    for key, fn in pairs(self.env.SlashCmdList) do
        for i = 1, 9 do
            local alias = rawget(self.env, "SLASH_" .. key .. i)
            if not alias then break end
            if alias:lower() == cmd:lower() then return fn(rest) end
        end
    end
    error("no slash command " .. cmd)
end

-- Printed lines (colors and the "Pinne:" tag left out) since a mark: c:Mark() then c:Said().
function Client:Mark() self.mark = #self.printed end
local function Plain(s) return (P.StripColors(s):gsub("^Pinne: ", "")) end
function Client:Said(text)
    local out = {}
    for i = (self.mark or 0) + 1, #self.printed do
        local line = Plain(self.printed[i])
        if not text or line:find(text, 1, true) then out[#out + 1] = line end
    end
    return out
end

------------------------------------------------------------------------------
-- The options window
------------------------------------------------------------------------------
function Client:ShowCategory(id)
    local cat = assert(self.categories[id], "no settings category " .. tostring(id))
    self.env.SettingsPanel:Show()
    for _, other in ipairs(self.categories) do
        if other ~= cat then other.panel:Hide() end
    end
    cat.panel:Show()
end
function Client:HideSettings()
    self.env.SettingsPanel:Hide()
    for _, cat in ipairs(self.categories) do cat.panel:Hide() end
end
-- Pinne's page, as the player opens it (Options > AddOns > Pinne).
function Client:OpenSettings()
    for _, cat in ipairs(self.categories) do
        if cat.name == "Pinne" then return self:ShowCategory(cat.id) end
    end
    error("Pinne has no settings category")
end
-- A widget on the settings page by its label: a checkbox's text, a button's, a slider's or dropdown's name.
function Client:Setting(label)
    local page = rawget(self.env, "PinneSettingsPanel")
    local found
    local function Walk(f)
        local fs = rawget(f, "Text") or rawget(f, "fontString")
        local text = fs and fs.text
        if (f.kind == "CheckButton" or f.kind == "Button") and text == label then found = found or f end
        if f.name == label then found = found or f end
        for _, ch in ipairs(f.children) do Walk(ch) end
    end
    Walk(page)
    return assert(found, "no setting " .. label)
end
-- All text on the settings page (labels, headers, dropdown texts), joined with " | ".
function Client:SettingsText()
    local page = rawget(self.env, "PinneSettingsPanel")
    local out = {}
    local function Walk(f)
        for _, r in ipairs(f.regions) do
            if r.ftype == "FontString" and r.plain and r.plain ~= "" then out[#out + 1] = r.plain end
        end
        for _, ch in ipairs(f.children) do Walk(ch) end
    end
    Walk(page)
    return table.concat(out, " | ")
end
