-- A Client: one player's game, with its own global environment (BuildEnv, from env/*.lua), its own copy of
-- the addon and its SavedVariables (login, logout, reload), its events, frames and combat state, what the
-- player has (spells, totems, auras, loss of control, other units), and the checks run after every test.
local H, P = ...
local ADDON, TOC, Load, CopyTable = P.ADDON, P.TOC, P.Load, P.CopyTable
local World = P.World

local Client = {}
Client.__index = Client
H.Client = Client

-- opts: class ("SHAMAN"), known (spell ids; H.DEFAULT_KNOWN), release (a packaged build: the tag's version),
--   version (the TOC's Version), login (false: create offline), saved (SavedVariables to start with:
--   { PinneDB = {...}, PinneCharDB = {...} }), patch (function(env, c): change the stub API before the addon
--   loads, at every login), bindings ({ [command] = key }), multicast (false: no Call of the Elements bar API)
function World:AddClient(name, opts)
    opts = opts or {}
    assert(not self.byName[name], "duplicate client " .. name)
    local known = {}
    for _, id in ipairs(opts.known or H.DEFAULT_KNOWN) do known[id] = true end
    local c = setmetatable({
        world = self, name = name, class = opts.class or "SHAMAN", known = known,
        version = opts.version or (opts.release and "v1.0.0") or TOC.meta.Version, release = opts.release,
        saved = opts.saved and CopyTable(opts.saved) or {}, online = false, errors = {}, printed = {},
        patch = opts.patch, bindings = opts.bindings or {}, multicastAPI = opts.multicast ~= false,
        totems = {}, cooldowns = {}, casts = {}, auras = {}, loc = {}, units = {}, multicast = {},
        pos = { x = 100, y = 200, map = 1415 }, mcIndex = 13, lockdown = false,
    }, Client)
    self.clients[#self.clients + 1] = c
    self.byName[name] = c
    if opts.login ~= false then c:Login() end
    return c
end

function Client:Fire(event, ...)
    if not self.online then return end
    for _, f in ipairs(self.frames) do
        if f.events[event] and f.scripts.OnEvent then
            local ok, err = pcall(f.scripts.OnEvent, f, event, ...)
            if not ok then self.errors[#self.errors + 1] = event .. ": " .. tostring(err) end
        end
    end
end

local SAVED = { "PinneDB", "PinneCharDB" }
H.ALLOWED_GLOBALS = { PinneDB = true, PinneCharDB = true, SLASH_PINNE1 = true, BINDING_HEADER_PINNE = true }

-- SavedVariables are written as Lua text: only plain data survives.
local function SaveCopy(v, path)
    local t = type(v)
    if t == "table" then
        local c = {}
        for k, x in pairs(v) do
            assert(type(k) == "string" or type(k) == "number" or type(k) == "boolean",
                "SavedVariables key of type " .. type(k) .. " at " .. path)
            c[k] = SaveCopy(x, path .. "." .. tostring(k))
        end
        return c
    end
    assert(t == "string" or t == "number" or t == "boolean", "SavedVariables can't hold a " .. t .. " at " .. path)
    return v
end

-- The stub client's API: env/*.lua, each `return function(c, env) ... end`.
local ENV_PARTS = { "core", "spells", "units", "ui", "bar" }
local parts = {}
for _, name in ipairs(ENV_PARTS) do parts[name] = assert(loadfile(P.dir .. "env/" .. name .. ".lua"))(H, P) end
function Client:BuildEnv()
    local env = P.NewEnv()
    self.env = env -- (named frames the stubs make go in it)
    for _, name in ipairs(ENV_PARTS) do parts[name](self, env) end
    if self.patch then self.patch(env, self) end
    return env
end

function Client:Login()
    assert(not self.online, self.name .. " is already online")
    self.online = true
    self.frames, self.animGroups, self.missingGlobals, self.newGlobals = {}, {}, {}, {}
    self.lockdown, self.mouse = false, nil
    local env = self:BuildEnv()
    self.env = env
    for _, k in ipairs(SAVED) do
        if self.saved[k] ~= nil then env[k] = CopyTable(self.saved[k]) end
    end
    -- From here on: reads of globals the stubs lack are recorded, new globals too (H.Invariants).
    local c = self
    setmetatable(env, {
        __index = function(_, k)
            c.missingGlobals[k] = true
            return nil
        end,
        __newindex = function(t, k, v)
            c.newGlobals[k] = true
            rawset(t, k, v)
        end,
    })
    local ns = {}
    self.ns = ns
    self.loading = true
    for _, path in ipairs(self.release and TOC.release or TOC.files) do
        local ok, err = pcall(Load, env, path, ADDON, ns)
        if not ok then self.errors[#self.errors + 1] = "loading " .. path .. ": " .. tostring(err) end
    end
    self:Fire("ADDON_LOADED", ADDON)
    self:Fire("PLAYER_LOGIN")
    self.loading = false
    self:Fire("PLAYER_ENTERING_WORLD", true, false)
    self:Fire("SPELLS_CHANGED")
end

function Client:Logout()
    assert(self.online, self.name .. " is offline")
    if self.lockdown then self:LeaveCombat() end
    self:Fire("PLAYER_LOGOUT")
    for _, k in ipairs(SAVED) do
        local v = rawget(self.env, k)
        self.saved[k] = v ~= nil and SaveCopy(v, k) or nil
    end
    self.online = false
end

-- Logout and login, the SavedVariables kept; then past login.
function Client:Reload(settle)
    self:Logout()
    self:Login()
    if settle ~= false then self.world:Settle() end
end

-- Errors a test causes on purpose: taken, so the runner doesn't fail it.
function Client:TakeErrors()
    local e = self.errors
    self.errors = {}
    return e
end

-- What the runner checks after every test.
function H.Invariants(c)
    local out = {}
    for k in pairs(c.newGlobals or {}) do
        local allowed = H.ALLOWED_GLOBALS[k] or tostring(k):match("^BINDING_NAME_CLICK PinneTotemButton%a+:LeftButton$")
        if not allowed then out[#out + 1] = "wrote a stray global: " .. tostring(k) end
    end
    return out
end

------------------------------------------------------------------------------
-- Combat
------------------------------------------------------------------------------
-- As the client: PLAYER_REGEN_DISABLED comes just before lockdown, PLAYER_REGEN_ENABLED just after it ends.
function Client:EnterCombat()
    assert(not self.lockdown, "already in combat")
    self:Fire("PLAYER_REGEN_DISABLED")
    self.lockdown = true
end
function Client:LeaveCombat()
    assert(self.lockdown, "not in combat")
    self.lockdown = false
    self:Fire("PLAYER_REGEN_ENABLED")
end

------------------------------------------------------------------------------
-- Spells and totems
------------------------------------------------------------------------------
-- The spell a secure button's "spell" value casts: an id (if known), or a name (its highest known rank).
function Client:Resolve(value)
    if type(value) == "number" then return self.known[value] and value or nil end
    local best
    for id in pairs(self.known) do
        local s = H.SPELLS[id]
        if s and s.name == value and (not best or s.rank > H.SPELLS[best].rank) then best = id end
    end
    return best
end

function Client:Base(id)
    local s = H.SPELLS[id]
    return s and s.name
end

-- On cooldown? (shared by a spell's ranks)
function Client:Cooldown(id)
    local cd = self.cooldowns[self:Base(id)]
    if cd and cd.start + cd.duration > self.world.t then return cd end
end

-- The player casts (a secure button's spell, or a test's): the totem lands, cooldowns start, the client says
-- the cast succeeded (UNIT_SPELLCAST_SUCCEEDED, its spell id secret with w.quirks.secretCasts), then
-- PLAYER_TOTEM_UPDATE. A spell the player doesn't know, or on cooldown, fails (c.failed).
function Client:CastSpell(value)
    local id = self:Resolve(value)
    if not id or self:Cooldown(id) then
        self.failed = (self.failed or 0) + 1
        return false
    end
    local s, w = H.SPELLS[id], self.world
    self.casts[#self.casts + 1] = id
    self.gcd = w.t
    if s.cd then self.cooldowns[s.name] = { start = w.t, duration = s.cd } end
    if s.slot then
        local totem = { id = id, start = w.t, life = s.life }
        self.totems[s.slot] = totem
        w:After(s.life, function()
            if self.totems[s.slot] == totem then
                self.totems[s.slot] = nil
                self:Fire("PLAYER_TOTEM_UPDATE", s.slot)
            end
        end, self)
        self.dropPos = self.dropPos or {}
        self.dropPos[s.slot] = { x = self.pos.x, y = self.pos.y }
    elseif id == 36936 then -- Totemic Recall
        self.totems = {}
    end
    local spell = w.quirks.secretCasts and H.SECRET or id
    self:Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-0-0-0-" .. id, spell)
    if s.slot or id == 36936 then self:Fire("PLAYER_TOTEM_UPDATE", s.slot or 1) end
    self:Fire("SPELL_UPDATE_COOLDOWN")
    return true
end

-- A secure button's right-click: the slot's totem is gone.
function Client:DestroyTotem(slot)
    slot = tonumber(slot)
    if not slot or not self.totems[slot] then return end
    self.totems[slot] = nil
    self:Fire("PLAYER_TOTEM_UPDATE", slot)
end

function Client:Learn(ids)
    for _, id in ipairs(ids) do self.known[id] = true end
    self:Fire("SPELLS_CHANGED")
end
function Client:Unlearn(ids)
    for _, id in ipairs(ids) do self.known[id] = nil end
    self:Fire("SPELLS_CHANGED")
end
-- Every rank of a totem (by any rank id).
function H.Ranks(id)
    local name, out = H.SPELLS[id].name, {}
    for x, s in pairs(H.SPELLS) do if s.name == name then out[#out + 1] = x end end
    table.sort(out, function(a, b) return H.SPELLS[a].rank < H.SPELLS[b].rank end)
    return out
end

-- The player walks (UnitPosition), or enters an instance (map = nil: UnitPosition says nothing).
function Client:MoveTo(x, y, map)
    self.pos = { x = x, y = y, map = map == nil and self.pos.map or map }
end

------------------------------------------------------------------------------
-- Auras, loss of control, other units
------------------------------------------------------------------------------
-- An aura on a unit: { dispel = "Poison" } or { cc = true }. The engine updates every aura container of that
-- unit (no Lua reads), then UNIT_AURA.
function Client:Afflict(unit, aura)
    aura.harmful = aura.harmful ~= false
    self.auras[unit] = self.auras[unit] or {}
    table.insert(self.auras[unit], aura)
    self:AurasChanged(unit)
    return aura
end
function Client:Cure(unit, aura)
    for i, a in ipairs(self.auras[unit] or {}) do
        if a == aura or aura == nil then table.remove(self.auras[unit], i); break end
    end
    self:AurasChanged(unit)
end
function Client:AurasChanged(unit)
    for _, f in ipairs(self.frames) do
        if f.kind == "AuraContainer" and f.unit == unit and f.enabled then f:UpdateAllAuras() end
    end
    self:Fire("UNIT_AURA", unit)
end

-- Your loss of control: entries { locType, displayText, priority } (w.quirks.secretLoc hides them).
function Client:Loc(entry)
    self.loc[#self.loc + 1] = entry
    if entry.cc ~= false then self:Afflict("player", { cc = true, loc = entry }) end
    self:Fire("LOSS_OF_CONTROL_ADDED", #self.loc)
end
function Client:LocEnd()
    self.loc = {}
    for _, a in ipairs(self.auras.player or {}) do
        if a.loc then self:Cure("player", a); break end
    end
    self:Fire("LOSS_OF_CONTROL_UPDATE")
    self:Fire("PLAYER_CONTROL_GAINED")
end

-- Another unit ("target", "nameplate3", "party1"): { npc = id (a creature's GUID), guid, name, hostile, dead,
-- secret = true (identity secret: GUID and name) }. Targeting fires PLAYER_TARGET_CHANGED.
function Client:Mob(unit, opts)
    if opts and opts.npc and not opts.guid then opts.guid = ("Creature-0-6841-0-123-%d-0000ABCDEF"):format(opts.npc) end
    self.units[unit] = opts
    if unit == "target" then self:Fire("PLAYER_TARGET_CHANGED") end
end
-- The unit starts a cast (UNIT_SPELLCAST_START; channel: UNIT_SPELLCAST_CHANNEL_START). spellID may be
-- H.SECRET; the cast's name is what UnitCastingInfo says.
function Client:MobCasts(unit, spellID, opts)
    opts = opts or {}
    local u = assert(self.units[unit], "no unit " .. unit)
    local name = opts.name or (H.SPELLS[spellID] and H.SPELLS[spellID].name)
    u.casting, u.channel = nil, nil
    if opts.channel then u.channel = name else u.casting = name end
    self:Fire(opts.channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", unit, "Cast-3-0", spellID)
end
