-- The harness's foundations: the addon's name, the stub client's known events, what Forever lacks, the spells'
-- data, reading the TOC, compiling the addon's files once (Load) and a clean Lua 5.1 environment (NewEnv).
local H, P = ...

local ADDON = "Pinne"
H.ADDON = ADDON

-- A value the client hides from addons (Forever "secret values"): comparing it throws in game; here the addon
-- must ask issecretvalue first, and a test sees it compare equal to nothing else.
H.SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })

-- What Forever doesn't have (Dyreparken docs/FOREVER_API.md, "Missing"): the stub client lacks it too
-- (01_core checks), so the addon can't come to rely on it.
H.MISSING = {
    globals = { "GetSpellInfo", "GetItemInfo", "UnitAura", "CombatLogGetCurrentEventInfo",
        "require", "dofile", "loadfile", "io" },
    events = { "COMBAT_LOG_EVENT_UNFILTERED" },
}

-- Events the stub client knows. Registering anything else throws, like the real client.
local KNOWN_EVENTS = {}
for e in ([[ADDON_LOADED PLAYER_LOGIN PLAYER_LOGOUT PLAYER_ENTERING_WORLD PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED
    SPELLS_CHANGED PLAYER_TOTEM_UPDATE SPELL_UPDATE_COOLDOWN UPDATE_BINDINGS UNIT_SPELLCAST_SUCCEEDED
    UNIT_SPELLCAST_START UNIT_SPELLCAST_CHANNEL_START PLAYER_TARGET_CHANGED ENCOUNTER_START ENCOUNTER_END
    GROUP_ROSTER_UPDATE LOSS_OF_CONTROL_ADDED LOSS_OF_CONTROL_UPDATE PLAYER_CONTROL_LOST PLAYER_CONTROL_GAINED
    UPDATE_MULTI_CAST_ACTIONBAR UNIT_AURA]]):gmatch("%S+") do
    KNOWN_EVENTS[e] = true
end

-- Spells as the stub client has them: name, icon, the totem slot (1 Fire, 2 Earth, 3 Water, 4 Air), the
-- totem's lifetime and the spell's cooldown. Ranks share their totem's name and icon. The data is the tests'
-- own (classic values where known).
H.SPELLS = {}
local function Totem(slot, name, icon, ranks, life, cd)
    for i, id in ipairs(ranks) do
        H.SPELLS[id] = { name = name, icon = "Interface\\Icons\\" .. icon, slot = slot, life = life or 120, cd = cd,
            rank = i }
    end
end
Totem(1, "Searing Totem", "Spell_Fire_SearingTotem", { 3599, 6363, 6364, 6365, 10437, 10438 }, 55)
Totem(1, "Magma Totem", "Spell_Fire_SelfDestruct", { 8190, 10585, 10586, 10587 }, 20)
Totem(1, "Flametongue Totem", "Spell_Nature_GuardianWard", { 8227, 8249, 10526, 16387 })
Totem(1, "Frost Resistance Totem", "Spell_FrostResistanceTotem_01", { 8181, 10478, 10479 })
Totem(1, "Fire Elemental Totem", "Spell_Fire_Elemental_Totem", { 2894 }, 120, 1200)
Totem(2, "Stoneskin Totem", "Spell_Nature_StoneSkinTotem", { 8071, 8154, 8155, 10406, 10407, 10408 })
Totem(2, "Strength of Earth Totem", "Spell_Nature_EarthBindTotem", { 8075, 8160, 8161, 10442, 25361 })
Totem(2, "Stoneclaw Totem", "Spell_Nature_StoneClawTotem", { 5730, 6390, 6391, 6392, 10427, 10428 }, 15, 30)
Totem(2, "Earthbind Totem", "Spell_Nature_StrengthOfEarthTotem02", { 2484 }, 45, 15)
Totem(2, "Tremor Totem", "Spell_Nature_TremorTotem", { 8143 })
Totem(3, "Healing Stream Totem", "INV_Spear_04", { 5394, 6375, 6377, 10462, 10463 }, 60)
Totem(3, "Mana Spring Totem", "Spell_Nature_ManaRegenTotem", { 5675, 10495, 10496, 10497 }, 60)
Totem(3, "Mana Tide Totem", "Spell_Frost_SummonWaterElemental", { 16190, 17354, 17359 }, 12, 300)
Totem(3, "Fire Resistance Totem", "Spell_FireResistanceTotem_01", { 8184, 10537, 10538 })
Totem(3, "Poison Cleansing Totem", "Spell_Nature_PoisonCleansingTotem", { 8166 })
Totem(3, "Disease Cleansing Totem", "Spell_Nature_DiseaseCleansingTotem", { 8170 })
Totem(4, "Windfury Totem", "Spell_Nature_Windfury", { 8512, 10613, 10614 })
Totem(4, "Grace of Air Totem", "Spell_Nature_InvisibilityTotem", { 8835, 10627, 25359 })
Totem(4, "Nature Resistance Totem", "Spell_Nature_NatureResistanceTotem", { 10595, 10600, 10601 })
Totem(4, "Windwall Totem", "Spell_Nature_EarthBind", { 15107, 15111, 15112 })
Totem(4, "Grounding Totem", "Spell_Nature_GroundingTotem", { 8177 }, 45, 15)
Totem(4, "Sentry Totem", "Spell_Nature_RemoveCurse", { 6495 }, 300)
local function Spell(id, name, icon) H.SPELLS[id] = { name = name, icon = "Interface\\Icons\\" .. icon, rank = 1 } end
Spell(403, "Lightning Bolt", "Spell_Nature_Lightning")
Spell(437009, "Totemic Call", "Spell_Nature_Reincarnation")
Spell(36936, "Totemic Recall", "Spell_Shaman_TotemRecall")
Spell(5782, "Fear", "Spell_Shadow_Possession")
Spell(6213, "Fear", "Spell_Shadow_Possession")
Spell(5484, "Howl of Terror", "Spell_Shadow_DeathScream")
Spell(8122, "Psychic Scream", "Spell_Shadow_PsychicScream")
Spell(5246, "Intimidating Shout", "Ability_GolemThunderClap")
Spell(22686, "Bellowing Roar", "Spell_Shadow_PsychicScream") -- (an NPC variant: not in Pinne's id list)

-- A level 60 shaman's spells (every rank up to the highest), minus what the tests take away.
H.DEFAULT_KNOWN = {}
for id, s in pairs(H.SPELLS) do
    if s.slot or id == 403 or id == 437009 or id == 36936 then H.DEFAULT_KNOWN[#H.DEFAULT_KNOWN + 1] = id end
end
table.sort(H.DEFAULT_KNOWN)

------------------------------------------------------------------------------
-- Sources and the TOC
------------------------------------------------------------------------------
local sources = {}
local function Source(path)
    if not sources[path] then
        local f = assert(io.open(path, "rb"), "missing " .. path)
        sources[path] = f:read("*a")
        f:close()
    end
    return sources[path]
end

-- files: every file, as a git checkout loads them; release: without the #@do-not-package@ blocks.
local function ParseTOC(text)
    local toc = { files = {}, release = {}, meta = {} }
    local packaged = true
    for line in text:gmatch("[^\r\n]+") do
        local k, v = line:match("^##%s*([^:]+):%s*(.-)%s*$")
        if k then
            toc.meta[k] = v
        elseif line:match("^#@do%-not%-package@") then
            packaged = false
        elseif line:match("^#@end%-do%-not%-package@") then
            packaged = true
        elseif not line:match("^%s*#") and line:match("%S") then
            local path = (line:gsub("\\", "/"))
            toc.files[#toc.files + 1] = path
            if packaged then toc.release[#toc.release + 1] = path end
        end
    end
    assert(packaged, "a #@do-not-package@ block without its end")
    return toc
end
local TOC = ParseTOC(Source(ADDON .. ".toc"))
H.TOC = TOC
H.ParseTOC = ParseTOC

-- Compiled once per path, then loaded from bytecode (the line info survives for coverage and errors).
local compiled = {}
local function Load(env, path, ...)
    if not compiled[path] then compiled[path] = string.dump(assert(loadstring(Source(path), "@" .. path))) end
    local chunk = assert(loadstring(compiled[path], "@" .. path))
    setfenv(chunk, env)
    return chunk(...)
end

------------------------------------------------------------------------------
-- A clean global environment with Lua 5.1 and WoW's Lua extras
------------------------------------------------------------------------------
local STD = { "assert", "error", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawset", "select",
    "setmetatable", "getmetatable", "tonumber", "tostring", "type", "unpack", "xpcall", "loadstring",
    "setfenv", "getfenv", "string", "table", "math", "coroutine", "bit", "_VERSION", "collectgarbage" }

local function CopyTable(t)
    local c = {}
    for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end
    return c
end
H.CopyTable = CopyTable

local function NewEnv()
    local env = {}
    for _, k in ipairs(STD) do env[k] = _G[k] end
    env.os = { time = os.time, date = os.date, clock = os.clock }
    env._G = env
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.tinsert, env.tremove, env.sort = table.insert, table.remove, table.sort
    env.format = string.format
    env.floor, env.ceil, env.min, env.max, env.abs = math.floor, math.ceil, math.min, math.max, math.abs
    return env
end

P.ADDON, P.KNOWN_EVENTS = ADDON, KNOWN_EVENTS
P.Source, P.TOC, P.Load, P.NewEnv, P.CopyTable = Source, TOC, Load, NewEnv, CopyTable
