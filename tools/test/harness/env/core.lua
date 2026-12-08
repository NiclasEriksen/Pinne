-- The stub client's basics: clocks, timers, the error handler, hooksecurefunc, secret values, frames, combat
-- lockdown, the chat frame, slash commands, the addon's metadata and the engine's timer pieces (Enum, duration
-- text bindings, number formatters, color curves).
local H, P = ...

return function(c, env)
    local w = c.world
    env.print = function(...) c.printed[#c.printed + 1] = table.concat({ ... }, " ") end
    env.GetTime = function() return w.t end
    env.C_Timer = { After = function(delay, fn) w:After(delay, fn, c) end }
    c.errorHandler = nil
    local record = function(e) c.errors[#c.errors + 1] = tostring(e) end
    env.geterrorhandler = function() return c.errorHandler or record end
    env.hooksecurefunc = function(a, b, fn)
        local t, name = env, a
        if type(a) == "table" then t, name = a, b else fn = b end
        local old = rawget(t, name)
        assert(type(old) == "function", "hooksecurefunc: " .. tostring(name) .. " is not a function")
        rawset(t, name, function(...)
            local r = { old(...) }
            fn(...)
            return unpack(r)
        end)
    end
    env.issecretvalue = function(v) return rawequal(v, H.SECRET) end
    env.CreateFrame = function(kind, name, parent, template) return P.NewFrame(c, kind, name, parent, template) end
    env.InCombatLockdown = function() return c.lockdown end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) c.printed[#c.printed + 1] = tostring(msg) end }
    env.SlashCmdList = {}
    env.C_AddOns = {
        GetAddOnMetadata = function(name, field)
            if name == P.ADDON and field == "Version" then return c.version end
            return P.TOC.meta[field]
        end,
        LoadAddOn = function(name) c.loadedAddOns = (c.loadedAddOns or 0) + 1; return true, name end,
    }

    -- The engine's timer pieces (Totems.lua). Duration objects are opaque tables: only widgets read them.
    env.Enum = {
        StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
        StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
        NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 },
        LuaCurveType = { Linear = 0, Step = 1 },
        DurationTextBindingProperty = { RemainingDuration = 0, RemainingPercent = 1, ElapsedDuration = 2,
            ElapsedPercent = 3, TotalDuration = 4, StartTime = 5, EndTime = 6 },
    }
    env.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
    env.C_CurveUtil = { CreateColorCurve = function()
        local curve = { points = {} }
        function curve:SetType(t) self.type = t end
        function curve:AddPoint(x, color) self.points[#self.points + 1] = { x, color } end
        return curve
    end }
    env.C_StringUtil = { CreateNumericRuleFormatter = function()
        local f = { breakpoints = {} }
        function f:AddBreakpoint(b) self.breakpoints[#self.breakpoints + 1] = b end
        return f
    end }
    -- A text binding writes the remaining time into its font string (as the engine does, each frame: here when
    -- set, and when a test asks: H.EngineText).
    env.C_DurationUtil = { CreateDurationTextBinding = function()
        local b = { enabled = false }
        function b:SetFontString(fs) self.fs = fs end
        function b:SetExpiredText(t) self.expired = t end
        function b:SetFormatter(f) self.formatter = f end
        function b:SetTextColorCurve(curve, prop) self.curve, self.prop = curve, prop end
        function b:SetDuration(d)
            if type(d) ~= "table" or not d.isDuration then error("SetDuration: not a duration", 2) end
            self.d = d
        end
        function b:SetEnabled(on) self.enabled = on end
        c.textBindings = c.textBindings or {}
        c.textBindings[#c.textBindings + 1] = b
        return b
    end }
end
