-- World: the clock (w.t, GetTime), timers (C_Timer.After), and each frame of time: OnUpdate scripts of visible
-- frames, animations finishing. Clients are added with w:AddClient (client.lua).
local H, P = ...

local World = {}
World.__index = World
P.World = World
World.STEP = 0.05
-- World:Settle: past login (PLAYER_ENTERING_WORLD's deferred work).
World.SETTLE = 1

function H.World(opts)
    opts = opts or {}
    local w = setmetatable({ t = 0, timers = {}, clients = {}, byName = {}, quirks = {} }, World)
    for k, v in pairs(opts.quirks or {}) do w.quirks[k] = v end
    H.worlds[#H.worlds + 1] = w
    return w
end
H.worlds = {}

function World:After(delay, fn, owner)
    self.timers[#self.timers + 1] = { at = self.t + math.max(delay, 0), fn = fn, owner = owner }
end

-- One frame: OnUpdate of every visible frame, then animations that ended.
local function Frame(c, elapsed)
    for _, f in ipairs(c.frames) do
        if f.scripts.OnUpdate and f:IsVisible() then
            local ok, err = pcall(f.scripts.OnUpdate, f, elapsed)
            if not ok then c.errors[#c.errors + 1] = "OnUpdate: " .. tostring(err) end
        end
    end
    for _, g in ipairs(c.animGroups) do
        if g.playing and not g.looping and g.endsAt and c.world.t >= g.endsAt then
            g.playing = false
            if g.scripts.OnFinished then g.scripts.OnFinished(g) end
        end
    end
end

-- Advance time: due timers run in order (a timer of a client that's gone offline doesn't), a frame each STEP.
function World:Run(seconds)
    local stop = self.t + (seconds or 0)
    repeat
        local due
        repeat
            due = nil
            for i, tm in ipairs(self.timers) do
                if tm.at <= self.t and (not due or tm.at < self.timers[due].at) then due = i end
            end
            if due then
                local tm = table.remove(self.timers, due)
                if not tm.owner or tm.owner.online then
                    local ok, err = pcall(tm.fn)
                    if not ok and tm.owner then tm.owner.errors[#tm.owner.errors + 1] = "timer: " .. tostring(err) end
                    if not ok and not tm.owner then error(err, 0) end
                end
            end
        until not due
        if self.t >= stop then break end
        local step = math.min(self.STEP, stop - self.t)
        self.t = self.t + step
        for _, c in ipairs(self.clients) do if c.online then Frame(c, step) end end
    until false
end

function World:Settle() self:Run(self.SETTLE) end

-- A world with one client, logged in and settled: H.Setup() or H.Setup{ name = ..., known = ..., quirks = ... }
-- (the client's options, plus the world's quirks). Returns the world and the client.
function H.Setup(opts)
    opts = opts or {}
    local w = H.World({ quirks = opts.quirks })
    local c = w:AddClient(opts.name or "Ola Nord", opts)
    w:Settle()
    return w, c
end
