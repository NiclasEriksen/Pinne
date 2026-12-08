-- Spells, cooldowns and totems as the stub client answers: C_Spell, IsSpellKnown/IsPlayerSpell, GetTotemInfo
-- (secret in combat unless w.quirks.readableTotems) and GetTotemDuration (a duration object).
local H, P = ...

return function(c, env)
    local w = c.world
    local function Known(id) return type(id) == "number" and c.known[id] == true end
    env.IsSpellKnown = Known
    env.IsPlayerSpell = Known

    -- A duration object: opaque to addon code (it may hold secret values), read by widgets only.
    local function Duration(start, duration)
        return { isDuration = true, start = start, duration = duration }
    end
    P.Duration = Duration

    local function CooldownOf(id)
        local cd = c:Cooldown(id)
        if cd then return cd.start, cd.duration end
        if c.gcd and w.t < c.gcd + 1.5 then return c.gcd, 1.5, true end
        return 0, 0
    end
    env.C_Spell = {
        GetSpellName = function(id)
            local s = H.SPELLS[id]
            if not s or (w.quirks.encrypted or {})[id] then return nil end
            return s.name
        end,
        GetSpellTexture = function(id)
            local s = H.SPELLS[id]
            return s and s.icon or nil
        end,
        GetSpellCooldown = function(id)
            local start, duration = CooldownOf(id)
            if c.lockdown and w.quirks.secretCooldowns then start, duration = H.SECRET, H.SECRET end
            return { startTime = start, duration = duration, isEnabled = true, modRate = 1 }
        end,
        -- ignoreGCD: the global cooldown left out.
        GetSpellCooldownDuration = function(id, ignoreGCD)
            if w.quirks.noCooldownDurations then error("GetSpellCooldownDuration: unavailable", 2) end
            local start, duration, gcd = CooldownOf(id)
            if gcd and ignoreGCD then start, duration = 0, 0 end
            return Duration(start, duration)
        end,
        IsSpellUsable = function(id)
            if c.lockdown and w.quirks.secretUsable then return H.SECRET, H.SECRET end
            if not Known(id) then return false, false end
            return not c.oom, c.oom == true
        end,
    }

    env.GetTotemInfo = function(slot)
        local t = c.totems[slot]
        if c.lockdown and not w.quirks.readableTotems then
            return H.SECRET, H.SECRET, H.SECRET, H.SECRET, H.SECRET
        end
        if not t then return false, "", 0, 0, "" end
        local s = H.SPELLS[t.id]
        return true, s.name, t.start, t.life, s.icon
    end
    env.GetTotemDuration = function(slot)
        local t = c.totems[slot]
        if not t then return nil end
        return Duration(t.start, t.life)
    end
end
