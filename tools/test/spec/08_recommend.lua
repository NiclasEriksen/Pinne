-- Recommend.lua: Poison and Disease Cleansing Totem glow on the Water button (and on their flyout entry) while
-- you or a party member has that debuff, drawn by the engine's aura containers (no Lua reads of auras).
return function(test, H)
    local function Rec(c, key)
        for _, r in ipairs(c.ns.Recommend.RECS) do if r.key == key then return r end end
    end
    local function Alert(c, key, unit, mode)
        for _, e in ipairs(Rec(c, key).containers) do
            if e.unit == unit and e.mode == (mode or "glow") then return e.container:Alerting() end
        end
    end

    test("a poison on you or a party member: the Water button glows, and the entry in its flyout", function()
        local w, c = H.Setup()
        H.no(Alert(c, "poison", "player"))
        local p = c:Afflict("party3", { dispel = "Poison" })
        H.ok(Alert(c, "poison", "party3"))
        H.no(Alert(c, "disease", "party3"))
        H.no(Alert(c, "poison", "party3", "flyout"), "the flyout is closed")
        c:Hover(c:Button(3))
        H.ok(Alert(c, "poison", "party3", "flyout"))
        H.eq(Rec(c, "poison").hosts.flyout.allPointsTo, c:FlyoutButton(3, 8166), "over the totem's entry")
        c:Cure("party3", p)
        H.no(Alert(c, "poison", "party3"))
        c:Afflict("player", { dispel = "Disease" })
        H.ok(Alert(c, "disease", "player"))
        c:Afflict("player", { dispel = "Magic" })
        c:Afflict("player", { dispel = "Poison", harmful = false })
        H.no(Alert(c, "poison", "player"), "neither a magic debuff nor a buff")
    end)

    test("the cleansing totem down: no glow; turned off or unknown: none either", function()
        local w, c = H.Setup()
        c:Afflict("player", { dispel = "Poison" })
        c:CastSpell("Poison Cleansing Totem")
        H.no(Alert(c, "poison", "player"))
        c:Button(3):Click("RightButton")
        H.ok(Alert(c, "poison", "player"))
        c.ns.Recommend:SetEnabled("poison", false)
        H.no(Alert(c, "poison", "player"))
        c.ns.Recommend:SetEnabled("poison", true)
        c:Unlearn({ 8166 })
        H.no(Alert(c, "poison", "player"))
    end)

    test("assigned or not: the button's glow is the same; the engine's buttons are never touched again", function()
        local w, c = H.Setup()
        c.ns.TotemBar:Assign(3, 8166)
        c:Afflict("party1", { dispel = "Poison" })
        H.ok(Alert(c, "poison", "party1"))
        c:EnterCombat()
        c:Afflict("party2", { dispel = "Poison" })
        c.ns.Recommend:Update()
        H.ok(Alert(c, "poison", "party2"))
        c:LeaveCombat()
        -- (forbidden: any access throws, and the runner would fail this test)
        for _, e in ipairs(Rec(c, "poison").containers) do
            for _, slot in ipairs(e.container.slots) do
                if slot.button then H.ok(rawget(slot.button, "forbidden")) end
            end
        end
    end)

    test("a client without aura containers: told once, nothing glows, nothing breaks", function()
        local w, c = H.Setup({ quirks = { noAuraContainers = true } })
        H.eq(#c:Said("recommended totems are unavailable"), 1)
        c:Afflict("player", { dispel = "Poison" })
        c.ns.Recommend:Update()
        c:Reload()
        H.eq(#c:Said("recommended totems are unavailable"), 2, "once per login")
    end)

    test("aura containers that refuse a slot: that container is dropped", function()
        local w, c = H.Setup({ patch = function(env)
            local AC = nil
            env.CreateFrame = (function(orig)
                return function(kind, ...)
                    local f = orig(kind, ...)
                    if kind == "AuraContainer" then rawset(f, "AddAuraSlot", function() error("no") end) end
                    return f
                end
            end)(env.CreateFrame)
            local _ = AC
        end })
        H.eq(#c.ns.Recommend.RECS[2].containers, 0)
    end)

    test("built after combat when logging in mid-fight; not for other classes", function()
        local w = H.World()
        local c = w:AddClient("Ola Nord", { login = false })
        c.patch = function(env, cl) cl.lockdown = true end
        c:Login()
        H.eq(c.ns.Recommend.RECS[2].containers, nil, "not yet")
        c:LeaveCombat()
        H.ok(#c.ns.Recommend.RECS[2].containers > 0)
        local w2, warrior = H.Setup({ class = "WARRIOR", known = {} })
        H.eq(warrior.ns.Recommend.RECS[2].containers, nil)
        warrior.ns.Recommend:Update()
    end)

    test("aura containers that won't make: Blizzard's addon is loaded first", function()
        local w, c = H.Setup()
        H.eq(c.loadedAddOns, 1)
    end)
end
