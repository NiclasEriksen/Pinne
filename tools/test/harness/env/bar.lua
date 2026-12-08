-- Blizzard's totem bar (MultiCastActionBarFrame) and Call of the Elements: its action slots (SetMultiCastSpell,
-- GetActionInfo) and the totems each slot takes (GetMultiCastTotemSpells: every known rank of the element's
-- totems). opts.multicast = false: a client without that API.
local H, P = ...

return function(c, env)
    local bar = P.NewFrame(c, "Frame", "MultiCastActionBarFrame", env.UIParent)
    bar.protected = true -- (it holds action buttons)
    -- Blizzard's own rule: shown for a shaman (secure code: allowed in combat).
    rawset(bar, "UpdateShownState", function(self)
        local was = c.secure
        c.secure = true
        self:SetShown(c.class == "SHAMAN")
        c.secure = was
        self.updates = (self.updates or 0) + 1
    end)
    rawset(bar, "SetIsInEditMode", function(self, on) self.isInEditMode = on end)
    if not c.multicastAPI then return end

    env.NUM_ACTIONBAR_BUTTONS = 12
    env.C_ActionBar = { GetMultiCastBarIndex = function() return c.mcIndex end }
    env.GetMultiCastTotemSpells = function(slot)
        local out = {}
        for id in pairs(c.known) do
            local s = H.SPELLS[id]
            if s and s.slot == slot then out[#out + 1] = id end
        end
        table.sort(out)
        return unpack(out)
    end
    env.SetMultiCastSpell = function(action, id)
        if c.lockdown then error("SetMultiCastSpell: protected in combat", 2) end
        c.multicast[action] = id
        c.multicastWrites = (c.multicastWrites or 0) + 1
        c:Fire("UPDATE_MULTI_CAST_ACTIONBAR")
    end
    env.GetActionInfo = function(action)
        local id = c.multicast[action]
        if id then return "spell", id end
        return nil
    end
end
