-- Blizzard's UI as the addon meets it: the templates it inherits (P.TEMPLATES), the secure layer (secure action
-- buttons, wrapped scripts), the engine's aura containers, and the menu a dropdown opens (H.Dropdown).
local H, P = ...
local T = P.TEMPLATES

local function Text(f, key)
    f[key or "Text"] = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.fontString = f[key or "Text"]
end

------------------------------------------------------------------------------
-- The secure layer
------------------------------------------------------------------------------
-- SecureButton_GetModifiedAttribute, without modifiers: "type1" for the left button, "type2" the right, then "type".
local SUFFIX = { LeftButton = "1", RightButton = "2", MiddleButton = "3" }
local function Attr(f, name, button)
    local s = SUFFIX[button]
    local v = s and f.attributes[name .. s]
    if v == nil then v = f.attributes[name] end
    return v
end
P.ModifiedAttribute = Attr

-- SecureActionButtonTemplate: the click does what its attributes say (client.lua: CastSpell, DestroyTotem).
T.SecureActionButtonTemplate = function(f, c)
    f.protected = true
    f.scripts.OnClick = function(self, button)
        local kind = Attr(self, "type", button)
        if kind == "spell" then
            c:CastSpell(Attr(self, "spell", button))
        elseif kind == "destroytotem" then
            c:DestroyTotem(Attr(self, "totem-slot", button))
        end
    end
end
T.SecureHandlerBaseTemplate = function(f) f.protected = true end
-- Its OnEnter/OnLeave run the `_onenter` / `_onleave` snippets.
T.SecureHandlerEnterLeaveTemplate = function(f, c)
    f.protected = true
    for script, attr in pairs({ OnEnter = "_onenter", OnLeave = "_onleave" }) do
        f.scripts[script] = function(self)
            local body = self.attributes[attr]
            if body then P.RunSnippet(c, body, { self = self }) end
        end
    end
end

-- SecureHandlerWrapScript: the pre snippet runs before the frame's handler (false: it's skipped; a string: the
-- button it sees), the post snippet after, when the pre gave a message (its second value).
function P.WrapScript(c, frame, script, header, pre, post)
    local inner = frame.scripts[script]
    frame.wraps = (frame.wraps or 0) + 1
    frame.scripts[script] = function(self, button, down)
        local vars = { self = self, owner = header, button = button, down = down }
        local r, message = P.RunSnippet(c, pre, vars)
        if r == false then return end
        if type(r) == "string" then button = r end
        if inner then inner(self, button, down) end
        if post and message ~= nil then
            vars.message = message
            P.RunSnippet(c, post, vars)
        end
    end
end

------------------------------------------------------------------------------
-- Plain templates
------------------------------------------------------------------------------
T.BackdropTemplate = function() end
T.CooldownFrameTemplate = function() end
T.UIPanelButtonTemplate = function(f) Text(f) end
T.UICheckButtonTemplate = function(f) Text(f) end
T.UIDropDownMenuTemplate = function(f) Text(f) end
T.UIPanelScrollFrameTemplate = function(f, c) f.ScrollBar = P.NewFrame(c, "Slider", nil, f) end
-- (newer clients' keyed labels; older ones name them <name>Low etc.)
T.OptionsSliderTemplate = function(f)
    f.Low = f:CreateFontString(nil, "ARTWORK")
    f.High = f:CreateFontString(nil, "ARTWORK")
    f.Text = f:CreateFontString(nil, "ARTWORK")
end

------------------------------------------------------------------------------
-- Aura containers (the engine draws them; addon code sets them up and shows/hides the container only)
------------------------------------------------------------------------------
-- A slot shows a button while its unit has an aura that passes its filter: "HARMFUL|CROWD_CONTROL" any crowd
-- control, "HARMFUL" with options.candidateFilters.includeDispelTypes a debuff of those dispel types. Each button
-- is made by the engine and handed to options.initializeFrame once; after that it's forbidden (it shows a secret
-- aura): any addon access throws.
local AC = P.BY_KIND.AuraContainer
T.CustomAuraContainerTemplate = function(f) f.slots = {} end
function AC:AddAuraSlot(name, filter, options)
    if type(filter) ~= "string" then error("AddAuraSlot: bad filter", 2) end
    self.slots[#self.slots + 1] = { name = name, filter = filter, options = options or {} }
end
function AC:SetUnit(unit) self.unit = unit end
function AC:SetEnabled(on) self.enabled = on end
local function Matches(slot, aura)
    if not aura.harmful then return false end
    if slot.filter:find("CROWD_CONTROL", 1, true) then return aura.cc == true end
    local types = slot.options.candidateFilters and slot.options.candidateFilters.includeDispelTypes
    if types then return aura.dispel ~= nil and types[aura.dispel] == true end
    return true
end
-- The engine's update: the slot's button shown while a matching aura is on the unit.
function AC:UpdateAllAuras()
    local c = self.client
    for _, slot in ipairs(self.slots) do
        local on = false
        for _, aura in ipairs(c.auras[self.unit or ""] or {}) do
            if Matches(slot, aura) then on = true end
        end
        if on and not slot.button then
            local b = P.NewFrame(c, "Button", nil, self)
            rawset(b, "SetIcon", function(btn, tex) btn.icon = tex end)
            if slot.options.initializeFrame then slot.options.initializeFrame(b) end
            rawset(b, "forbidden", true)
            slot.button = b
        end
        if slot.button then slot.button.shown = on end
    end
end
-- Is the container drawing its alert now? (shown by the addon, a slot's button shown by the engine)
function AC:Alerting()
    if not self:IsVisible() or not self.enabled then return false end
    for _, slot in ipairs(self.slots) do
        if slot.button and slot.button.shown then return true end
    end
    return false
end

------------------------------------------------------------------------------
-- Dropdowns (UIDropDownMenu): the entries the open menu would show, each { text, checked, icon, disabled,
-- Pick = choose it }.
------------------------------------------------------------------------------
function H.Dropdown(dd)
    local c = dd.client
    c.menuBuild = {}
    dd.initialize(dd, 1)
    local entries = c.menuBuild
    c.menuBuild = nil
    for _, e in ipairs(entries) do
        e.Pick = function()
            assert(not e.disabled, "a disabled entry: " .. tostring(e.text))
            if e.func then e.func() end
        end
    end
    return entries
end
-- The entry with this text.
function H.Entry(dd, text)
    for _, e in ipairs(H.Dropdown(dd)) do if e.text == text then return e end end
    error("no entry " .. tostring(text) .. " in the dropdown")
end
