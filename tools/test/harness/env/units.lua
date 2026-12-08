-- Units: the player (class, position), other units (c:Mob: GUIDs, hostility, casts) and your loss of control.
local H, P = ...

return function(c, env)
    local w = c.world
    env.UnitClass = function(unit)
        if unit ~= "player" then return nil end
        local names = { SHAMAN = "Shaman", WARRIOR = "Warrior" }
        return names[c.class] or c.class, c.class, 7
    end
    -- (y first, as the client gives it; nothing inside an instance)
    env.UnitPosition = function(unit)
        if unit ~= "player" or w.quirks.instance or not c.pos.map then return nil end
        return c.pos.y, c.pos.x, 0, c.pos.map
    end
    local function U(unit) return c.units[unit] end
    env.UnitExists = function(unit) return U(unit) ~= nil end
    env.UnitGUID = function(unit)
        if unit == "player" then return "Player-6841-00000001" end
        local u = U(unit)
        if not u then return nil end
        if u.secret then return H.SECRET end
        return u.guid
    end
    env.UnitName = function(unit)
        if unit == "player" then return c.name:match("^(%S+)"), c.name:match("^%S+%s+(.+)$") end
        local u = U(unit)
        if not u then return nil end
        if u.secret then return H.SECRET end
        return u.name
    end
    env.UnitCanAttack = function(_, unit)
        local u = U(unit)
        return u ~= nil and u.hostile == true
    end
    env.UnitIsDead = function(unit)
        local u = U(unit)
        return u ~= nil and u.dead == true
    end
    env.UnitCastingInfo = function(unit)
        local u = U(unit)
        if not u or not u.casting then return nil end
        if u.secret then return H.SECRET end
        return u.casting
    end
    env.UnitChannelInfo = function(unit)
        local u = U(unit)
        if not u or not u.channel then return nil end
        if u.secret then return H.SECRET end
        return u.channel
    end

    env.LOSS_OF_CONTROL_DISPLAY_SLEEP = "Asleep"
    env.LOSS_OF_CONTROL_DISPLAY_HORROR = "Horrified"
    -- w.quirks.secretLoc: "type" hides the kind and text (priority readable), "all" everything, "count" the count.
    env.C_LossOfControl = {
        GetActiveLossOfControlDataCount = function()
            if w.quirks.secretLoc == "count" then return H.SECRET end
            return #c.loc
        end,
        GetActiveLossOfControlData = function(i)
            local e = c.loc[i]
            if not e then return nil end
            local q = w.quirks.secretLoc
            local d = { locType = e.locType, displayText = e.displayText, priority = e.priority or 5 }
            if q == "type" or q == "all" then d.locType, d.displayText = H.SECRET, H.SECRET end
            if q == "all" then d.priority = H.SECRET end
            return d
        end,
    }
end
