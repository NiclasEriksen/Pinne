-- Blizzard's UI globals the addon uses: UIParent, the minimap, GameTooltip, dropdown menus, the options window
-- (Settings, C_SettingsUtil), the secure handler functions, keybindings, sounds and colors.
local H, P = ...

return function(c, env)
    local w = c.world
    local function NewFrame(kind, name, parent) return P.NewFrame(c, kind, name, parent) end

    env.UIParent = NewFrame("Frame", "UIParent")
    env.UIParent:SetSize(1920, 1080)
    env.Minimap = NewFrame("Frame", "Minimap", env.UIParent)
    env.Minimap:SetSize(140, 140)
    env.Minimap.center = { 1800, 950 }
    -- The cursor, for dragging the minimap button: c.cursor = { x, y }.
    env.GetCursorPosition = function() return (c.cursor or { 0, 0 })[1], (c.cursor or { 0, 0 })[2] end

    -- GameTooltip: what it says, a line each (tip:Said()).
    local tip = NewFrame("GameTooltip", "GameTooltip", env.UIParent)
    tip.shown = false
    tip.lines = {}
    local G = P.BY_KIND.GameTooltip
    if not G.SetOwner then
        function G:SetOwner(owner, anchor) self.owner, self.anchor, self.lines, self.spell, self.totem = owner, anchor, {}, nil, nil end
        function G:NumLines() return #self.lines end
        function G:SetText(text) self.lines = { tostring(text) } end
        function G:AddLine(text) self.lines[#self.lines + 1] = tostring(text) end
        function G:SetSpellByID(id)
            self.spell = id
            local s = H.SPELLS[id]
            if s then self.lines = { s.name } end
        end
        -- (the totem in your slot: its name)
        function G:SetTotem(slot)
            self.totem = slot
            local t = self.client.totems[slot]
            if t then self.lines = { H.SPELLS[t.id].name } end
        end
        function G:Said() return self.shown and table.concat(self.lines, " | ") or nil end
    end
    env.GameTooltip = tip
    env.GameTooltip_Hide = function() tip:Hide() end

    -- UIDropDownMenu: Initialize runs the menu's function at once (as the client does), and H.Dropdown again
    -- when a test opens it; AddButton keeps a copy of each entry while one is being built.
    env.UIDropDownMenu_Initialize = function(dd, fn)
        dd.initialize = fn
        c.menuBuild = {}
        fn(dd, 1)
        c.menuBuild = nil
    end
    env.UIDropDownMenu_CreateInfo = function() return {} end
    env.UIDropDownMenu_AddButton = function(info)
        if c.menuBuild then c.menuBuild[#c.menuBuild + 1] = H.CopyTable(info) end
    end
    env.UIDropDownMenu_SetText = function(dd, text) dd.Text:SetText(text) end
    env.UIDropDownMenu_SetWidth = function(dd, width) dd.menuWidth = width end

    -- The options window: a canvas category shows the addon's panel in it (retail's Settings).
    env.SettingsPanel = NewFrame("Frame", "SettingsPanel", env.UIParent)
    env.SettingsPanel.shown = false
    c.categories = {}
    if not w.quirks.noSettings then
        env.Settings = {
            RegisterCanvasLayoutCategory = function(panel, name)
                local cat = { panel = panel, name = name, id = #c.categories + 1 }
                function cat:GetID() return self.id end
                c.categories[#c.categories + 1] = cat
                return cat
            end,
            RegisterAddOnCategory = function(cat) cat.registered = true end,
            OpenToCategory = function(id)
                if type(id) ~= "number" then error("OpenToCategory: bad id", 2) end
                c.taintedSettings = true -- (opened from addon code: the window is tainted)
                c:ShowCategory(id)
            end,
        }
        env.C_SettingsUtil = {
            OpenSettingsPanel = function(id) c:ShowCategory(id) end,
            CloseSettingsPanel = function() c:HideSettings() end,
        }
    end
    env.HideUIPanel = function(f) f:Hide() end

    -- The secure handler functions (blizzard.lua runs the snippets).
    env.SecureHandlerWrapScript = function(frame, script, header, pre, post)
        P.WrapScript(c, frame, script, header, pre, post)
    end
    env.SecureHandlerExecute = function(frame, body)
        if w.quirks.brokenSnippets then return end -- (early Forever builds: snippets did nothing)
        P.RunSnippet(c, body, { self = frame })
    end
    env.SecureHandlerSetFrameRef = function(frame, label, ref)
        frame.frameRefs = frame.frameRefs or {}
        frame.frameRefs[label] = ref
    end

    -- Keybindings: c.bindings = { ["CLICK PinneTotemButtonEarth:LeftButton"] = "SHIFT-1" }.
    env.GetBindingKey = function(cmd) return c.bindings[cmd] end
    env.GetBindingText = function(key, short)
        if short then return (key:gsub("SHIFT%-", "s-")) end
        return key
    end

    env.SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_MAINMENU_OPTION_CHECKBOX_OFF = 857 }
    env.PlaySound = function(id) c.sounds = (c.sounds or 0) + 1; c.lastSound = id end
    env.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
    env.TOOLTIP_DEFAULT_COLOR = { r = 1, g = 1, b = 1 }
end
