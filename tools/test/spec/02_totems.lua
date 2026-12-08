-- Totems.lua, Spells.lua and Range.lua: what the player knows, what's in each slot (readable, and secret in
-- combat), the engine's timer pieces, and whether you're in range of your totems.
return function(test, H)
    test("known spells: the highest known rank, the slot's known totems, names and cast values", function()
        local w, c = H.Setup({ known = { 3599, 6363, 8071, 5394, 6375, 6377, 8512 } })
        local S = c.ns.Spells
        H.eq(S:HighestKnownRank(3599), 6363)
        H.eq(S:HighestKnownRank(6363), 6363, "by any rank")
        H.eq(S:HighestKnownRank(8190), nil, "Magma: unknown")
        H.eq(S:HighestKnownRank(403), nil, "not a totem")
        H.eq(table.concat(S:KnownForSlot(1), ","), "3599")
        H.eq(table.concat(S:KnownForSlot(3), ","), "5394")
        H.eq(#S:KnownForSlot(9), 0)
        H.eq(S:GetCastValue(5394), "Healing Stream Totem")
        H.eq(S:GetCastValue(8190), nil)
        H.eq(S:SlotOf(6377), 3)
        H.eq(S:SlotOf(H.SECRET), nil)
        H.eq(S:SlotOf("x"), nil)
        H.eq(S:BaseOf(6377), 5394)
        H.eq(S:BaseOf(H.SECRET), nil)
        H.eq(S:BaseOf(403), nil)
        H.eq(#S:RanksOf(10438), 6)
        H.eq(S:RanksOf(403), nil)
        H.eq(S:PulseOf(5394), 2)
        H.eq(S:PulseOf(8071), nil)
        H.eq(S:PulseOf(H.SECRET), nil)
        -- Learning a rank: the cache clears on SPELLS_CHANGED.
        c:Learn({ 6364 })
        H.eq(S:HighestKnownRank(3599), 6364)
    end)

    test("an encrypted name: the cast value is the spell id; icons still come", function()
        local w, c = H.Setup({ quirks = { encrypted = { [8071] = true } } })
        local S = c.ns.Spells
        H.eq(S:GetName(8071), nil)
        H.eq(S:GetCastValue(8071), "Stoneskin Totem", "the highest rank's name is readable")
        w.quirks.encrypted[10408] = true
        H.eq(S:GetCastValue(8071), 10408, "its name hidden too: the id")
        H.eq(S:GetIcon(8071), "Interface\\Icons\\Spell_Nature_StoneSkinTotem")
    end)

    test("without C_Spell: GetSpellInfo would be the fallback, but Forever lacks it too", function()
        local w, c = H.Setup({ patch = function(env)
            env.C_Spell = nil
            env.GetSpellInfo = function(id) return "Spell " .. id, nil, "icon" .. id end
        end })
        H.eq(c.ns.Spells:GetName(8071), "Spell 8071")
        H.eq(c.ns.Spells:GetIcon(8071), "icon8071")
        c:Reload()
        c.patch = function(env) env.C_Spell = nil end
        c:Reload()
        H.eq(c.ns.Spells:GetName(8071), nil)
        H.eq(c.ns.Spells:GetIcon(8071), nil)
    end)

    test("a slot read: empty, active, expired, secret", function()
        local w, c = H.Setup()
        local T = c.ns.Totems
        H.eq(T:Query(2).active, false)
        c:CastSpell("Stoneskin Totem")
        local s = T:Query(2)
        H.eq(s.active, true)
        H.eq(s.name, "Stoneskin Totem")
        H.eq(s.duration, 120)
        H.eq(T:GetActiveSpell(2, s), 8071)
        local start = s.startTime
        H.eq(T:GetStartTime(2, s), start)
        c:EnterCombat()
        s = T:Query(2)
        H.eq(s.secret, true)
        H.eq(s.active, nil)
        H.eq(T:GetActiveSpell(2, s), 8071, "remembered from before combat")
        H.eq(T:GetStartTime(2, s), start, "the start time carried into combat")
        c:LeaveCombat()
        w:Run(121)
        s = T:Query(2)
        H.eq(s.active, false)
        H.eq(T:GetActiveSpell(2, s), nil)
        H.eq(T:GetStartTime(2, s), nil)
        -- A totem whose time ran out but the slot still reports it.
        c.totems[2] = { id = 8071, start = 0, life = 1 }
        H.eq(T:Query(2).active, false)
        c.totems[2] = nil
    end)

    test("a slot read without the APIs, or with GetTotemInfo throwing", function()
        local w, c = H.Setup({ patch = function(env) env.GetTotemInfo = nil; env.GetTotemDuration = nil end })
        H.eq(c.ns.Totems:Query(1).active, false)
        H.eq(c.ns.Totems:GetSlotDuration(1), nil)
        H.no(c.ns.Totems.HAS_DURATION_OBJECTS)
        c.patch = function(env)
            env.GetTotemInfo = function() error("no") end
            env.GetTotemDuration = function() error("no") end
        end
        c:Reload()
        H.eq(c.ns.Totems:Query(1).active, false)
        H.eq(c.ns.Totems:GetSlotDuration(1), nil)
    end)

    test("an icon that matches no totem of the slot: the tracked one, else nothing", function()
        local w, c = H.Setup()
        local T = c.ns.Totems
        c.totems[2] = { id = 8071, start = 0, life = 120 }
        local s = T:Query(2)
        s.icon = "Interface\\Icons\\Unknown"
        H.eq(T:GetActiveSpell(2, s), nil, "nothing tracked yet")
        s.icon = ""
        T:SetTracked(2, 8075)
        H.eq(T:GetActiveSpell(2, s), 8075)
        T:SetTracked(2, nil)
        H.eq(T:GetActiveSpell(2, s), nil)
    end)

    test("countdown text and colours: formatted, coloured by thresholds, bound to the engine", function()
        local w, c = H.Setup()
        local T = c.ns.Totems
        H.eq(T.FormatTime(75), "1:15")
        H.eq(T.FormatTime(9.5), "9")
        H.eq(T.GetTimeColor(4), T.COLORS.urgent)
        H.eq(T.GetTimeColor(9), T.COLORS.warn)
        H.eq(T.GetTimeColor(30), T.COLORS.normal)
        local fs = c.env.UIParent:CreateFontString()
        H.no(T:BindCountdownText(fs, nil))
        c:CastSpell("Stoneskin Totem")
        H.ok(T:BindCountdownText(fs, T:GetSlotDuration(2)))
        local b = fs.pinneBinding
        H.ok(b.enabled)
        H.eq(b.expired, "")
        H.eq(#b.formatter.breakpoints, 2)
        H.eq(#b.curve.points, 3)
        H.eq(b.prop, 0, "RemainingDuration")
        T:UnbindCountdownText(fs)
        H.no(b.enabled)
        H.no(T:BindCountdownText(fs, { notADuration = true }), "a bad duration: not bound")
        T:UnbindCountdownText(nil)
    end)

    test("countdown text without the engine's pieces: our own text", function()
        local w, c = H.Setup({ patch = function(env)
            env.C_StringUtil = nil
            env.C_CurveUtil = nil
        end })
        local fs = c.env.UIParent:CreateFontString()
        c:CastSpell("Stoneskin Totem")
        H.ok(c.ns.Totems:BindCountdownText(fs, c.ns.Totems:GetSlotDuration(2)), "bound, uncoloured")
        H.eq(fs.pinneBinding.formatter, nil)
        H.eq(fs.pinneBinding.curve, nil)
        c.patch = function(env)
            env.C_DurationUtil = { CreateDurationTextBinding = function() error("no") end }
            env.C_StringUtil = { CreateNumericRuleFormatter = function() return {} end }
            env.C_CurveUtil = { CreateColorCurve = function()
                return { SetType = function() end, AddPoint = function() error("no") end }
            end }
        end
        c:Reload()
        fs = c.env.UIParent:CreateFontString()
        H.no(c.ns.Totems:BindCountdownText(fs, c.ns.Totems:GetSlotDuration(2)))
        H.no(c.ns.Totems:BindCountdownText(fs, c.ns.Totems:GetSlotDuration(2)), "remembered: no binding")
    end)

    test("a formatter that refuses breakpoints, a curve that won't be made", function()
        local w, c = H.Setup({ patch = function(env)
            env.C_StringUtil = { CreateNumericRuleFormatter = function()
                return { AddBreakpoint = function() error("no") end }
            end }
            env.C_CurveUtil = { CreateColorCurve = function() error("no") end }
        end })
        local fs = c.env.UIParent:CreateFontString()
        c:CastSpell("Stoneskin Totem")
        H.ok(c.ns.Totems:BindCountdownText(fs, c.ns.Totems:GetSlotDuration(2)))
        H.eq(fs.pinneBinding.formatter, nil)
        H.eq(fs.pinneBinding.curve, nil)
    end)

    test("range: in range where it was dropped, out past 30 yards, unknown elsewhere", function()
        local w, c = H.Setup()
        local R = c.ns.Range
        H.eq(R:InRange(2), nil, "nothing dropped")
        c:CastSpell("Stoneskin Totem")
        H.eq(R:InRange(2), true)
        c:MoveTo(120, 200)
        H.eq(R:InRange(2), true, "20 yards")
        c:MoveTo(140, 200)
        H.eq(R:InRange(2), false, "40 yards")
        c:MoveTo(100, 200, 1416)
        H.eq(R:InRange(2), nil, "another map")
        w.quirks.instance = true
        H.eq(R:InRange(2), nil, "an instance: no position")
        w.quirks.instance = nil
        -- Totemic Call brings them to you; Totemic Recall forgets them.
        c:MoveTo(500, 500, 1415)
        c:CastSpell("Totemic Call")
        H.eq(R:InRange(2), true)
        c:CastSpell("Stoneskin Totem")
        c:CastSpell("Totemic Recall")
        H.eq(R:InRange(2), nil)
        -- A slot that empties forgets its drop.
        c:CastSpell("Searing Totem")
        H.eq(R:InRange(1), true)
        w:Run(56)
        H.eq(R:InRange(1), nil)
    end)

    test("range in combat: a secret cast is the totem of the button clicked just before", function()
        local w, c = H.Setup({ quirks = { secretCasts = true } })
        local R, T = c.ns.Range, c.ns.Totems
        c:EnterCombat()
        R:MarkPending(4, 8512)
        c:CastSpell("Windfury Totem")
        H.eq(R:InRange(4), true)
        H.eq(T:GetActiveSpell(4, T:Query(4)), 8512)
        -- Too late after the click: not taken.
        R:MarkPending(1, 3599)
        w:Run(2)
        c:CastSpell("Searing Totem")
        H.eq(R:InRange(1), nil)
        -- Another unit's cast, a secret unit: not ours.
        c:Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "x", 8071)
        c:Fire("UNIT_SPELLCAST_SUCCEEDED", H.SECRET, "x", 8071)
        H.eq(R:InRange(2), nil)
        c:LeaveCombat()
    end)

    test("range: a readable cast that isn't a totem keeps the pending click", function()
        local w, c = H.Setup()
        local R = c.ns.Range
        R:MarkPending(4, 8512)
        c:CastSpell("Lightning Bolt")
        w.quirks.secretCasts = true
        c:CastSpell("Windfury Totem")
        H.eq(R:InRange(4), true)
        -- UnitPosition throwing or secret: no position.
        c.patch = function(env) env.UnitPosition = function() return H.SECRET, H.SECRET, 0, 1 end end
        c:Reload()
        c.ns.Range:RecordDrop(1)
        H.eq(c.ns.Range:InRange(1), nil)
        c.patch = function(env) env.UnitPosition = nil end
        c:Reload()
        c.ns.Range:RecordDrop(1)
        H.eq(c.ns.Range:InRange(1), nil)
    end)
end
