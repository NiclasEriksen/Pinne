-- BlizzardBar.lua: Call of the Elements programmed with the bar's totems, and Blizzard's totem bar hidden
-- (left alone in Edit Mode, given back when the option is off).
return function(test, H)
    -- Call of the Elements' four action slots (page 1, multi-cast bar 13: actions 145..148).
    local function Set(c)
        local out = {}
        for slot = 1, 4 do out[slot] = tostring(c.multicast[144 + slot]) end
        return table.concat(out, ",")
    end

    test("Call of the Elements gets the bar's totems, each at the highest rank the slot takes", function()
        local w, c = H.Setup()
        H.eq(Set(c), "10438,10408,10463,10614")
        local writes = c.multicastWrites
        c.ns.TotemBar:Assign(2, 8075)
        H.eq(Set(c), "10438,25361,10463,10614")
        H.eq(c.multicastWrites, writes + 1, "only the changed slot")
        c:Fire("UPDATE_MULTI_CAST_ACTIONBAR")
        H.eq(c.multicastWrites, writes + 1, "already right: nothing written")
    end)

    test("assigning in combat: Call of the Elements follows when combat ends", function()
        local w, c = H.Setup()
        c:EnterCombat()
        c:Hover(c:Button(2))
        c:FlyoutButton(2, 8075):Click("RightButton", false)
        H.eq(Set(c), "10438,10408,10463,10614")
        c:LeaveCombat()
        H.eq(Set(c), "10438,25361,10463,10614")
    end)

    test("turned off: not written; no bar index or API: nothing", function()
        local w, c = H.Setup({ saved = { PinneCharDB = { syncTotemSet = false } } })
        H.eq(Set(c), "nil,nil,nil,nil")
        c.ns.BlizzardBar:SetSyncTotemSet(true)
        H.eq(Set(c), "10438,10408,10463,10614")
        local w2 = H.World()
        local c2 = w2:AddClient("Kari Berg", { multicast = false })
        w2:Settle()
        H.eq(c2.multicastWrites, nil)
        c.mcIndex = nil
        c.multicast = {}
        c.ns.BlizzardBar:SyncTotemSet()
        H.eq(Set(c), "nil,nil,nil,nil")
    end)

    test("a slot that takes none of the totem's ranks, or nothing at all, is left alone", function()
        local w, c = H.Setup({ known = { 8071, 5394 } })
        H.eq(Set(c), "nil,8071,5394,nil")
        c.ns.char.assigned[2] = 8075 -- (not known: the slot doesn't list it)
        c.ns.BlizzardBar:SyncTotemSet()
        H.eq(Set(c), "nil,8071,5394,nil")
        -- The slot's current action, secret: written anyway.
        c.multicast[146] = nil
        c.env.GetActionInfo = function() return "spell", H.SECRET end
        c.ns.TotemBar:RefreshSpells()
        H.eq(Set(c), "nil,8071,5394,nil")
    end)

    test("Blizzard's totem bar: hidden, again whenever Blizzard shows it; in Edit Mode it stays", function()
        local w, c = H.Setup()
        local bar = c.env.MultiCastActionBarFrame
        H.no(bar:IsShown())
        bar:UpdateShownState()
        H.no(bar:IsShown(), "hidden again")
        bar:SetIsInEditMode(true)
        bar:UpdateShownState()
        w:Run(0.1)
        H.ok(bar:IsShown(), "Edit Mode: left alone")
        bar:SetIsInEditMode(false)
        w:Run(0.1)
        H.no(bar:IsShown())
    end)

    test("Blizzard's bar in combat: made invisible, hidden properly when combat ends", function()
        local w, c = H.Setup()
        local bar = c.env.MultiCastActionBarFrame
        c:EnterCombat()
        bar:UpdateShownState()
        H.ok(bar:IsShown())
        H.eq(bar:GetAlpha(), 0)
        c:LeaveCombat()
        H.no(bar:IsShown())
        H.eq(bar:GetAlpha(), 1)
    end)

    test("the option off gives the bar back (in combat: when it ends)", function()
        local w, c = H.Setup()
        local bar = c.env.MultiCastActionBarFrame
        c.ns.BlizzardBar:SetHidden(false)
        H.ok(bar:IsShown())
        c.ns.BlizzardBar:SetHidden(true)
        c:EnterCombat()
        c.ns.BlizzardBar:SetHidden(false)
        H.no(bar:IsShown())
        c:LeaveCombat()
        H.ok(bar:IsShown())
        -- Off then on again within one fight: still hidden after it.
        c:EnterCombat()
        c.ns.BlizzardBar:SetHidden(true)
        c.ns.BlizzardBar:SetHidden(false)
        c.ns.BlizzardBar:SetHidden(true)
        c:LeaveCombat()
        H.no(bar:IsShown())
        c.ns.BlizzardBar:SetHidden(false)
        -- A bar without Blizzard's update method: shown by us.
        c.ns.BlizzardBar:SetHidden(true)
        rawset(bar, "UpdateShownState", false) -- (reads as no method)
        c.ns.BlizzardBar:SetHidden(false)
        H.ok(bar:IsShown())
    end)

    test("not a shaman: Blizzard's bar left alone", function()
        local w, c = H.Setup({ class = "WARRIOR", known = {} })
        H.eq(c.env.MultiCastActionBarFrame.updates, nil)
        c:Fire("SPELLS_CHANGED")
        c:Fire("UPDATE_MULTI_CAST_ACTIONBAR")
        H.ok(c.env.MultiCastActionBarFrame:IsShown())
    end)

    test("no Blizzard bar at all", function()
        local w, c = H.Setup({ patch = function(env) env.MultiCastActionBarFrame = nil end })
        c.ns.BlizzardBar:SetHidden(false)
        c.ns.BlizzardBar:SetHidden(true)
    end)
end
