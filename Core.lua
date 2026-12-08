-- Pinne: core namespace, saved variables, event dispatch and slash commands.
local ADDON_NAME = ...
---@class Pinne
local ns = select(2, ...)

ns.name = ADDON_NAME
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)(ADDON_NAME, "Version") or "dev"
ns.icon = "Interface\\Icons\\Spell_Nature_StoneSkinTotem" -- placeholder

-- ---------------------------------------------------------------------------
-- Defaults
-- ---------------------------------------------------------------------------
ns.defaults = {
	-- account-wide
	global = {
		minimap = { hide = false, angle = 215 },
	},
	-- per character
	char = {
		bar = {
			locked = false,
			scale = 1.0,
			point = "CENTER", relativePoint = "CENTER", x = 0, y = -180,
			showBackground = false,
			style = "blizzard", -- button style: "blizzard", "plain" or "shadow"
			spacing = 6, -- pixels between buttons
			layout = "horizontal_up", -- see TotemBar.LAYOUTS
			order = { 2, 1, 3, 4 }, -- slot ids in layout position order
			fadeIdle = true, -- fade out of combat with no totem down
			idleAlpha = 0.5, -- opacity when faded
			showLifeBar = true, -- totem lifetime bar beside each button
			showHotkeys = true, -- keybind text on the buttons
		},
		hideBlizzardBar = true,  -- hide Blizzard's totem bar (MultiCastActionBarFrame)
		syncTotemSet = true,     -- program Call of the Elements with Pinne's totems
		-- Totem cast by each slot's button: [slot] = rank 1 spell ID (1=Fire 2=Earth 3=Water 4=Air)
		assigned = { [1] = 3599, [2] = 8071, [3] = 5394, [4] = 8512 },
		showRange = true,
		pulse = true,            -- flash totems on each tick of their periodic effect
		-- Recommended totems: glow when a totem is needed right now.
		recommend = { fear = true, poison = true, disease = true },
	},
}

local function ApplyDefaults(db, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(db[k]) ~= "table" then db[k] = {} end
			ApplyDefaults(db[k], v)
		elseif db[k] == nil then
			db[k] = v
		end
	end
	return db
end

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
function ns:Print(fmt, ...)
	local msg = select("#", ...) > 0 and fmt:format(...) or fmt
	DEFAULT_CHAT_FRAME:AddMessage("|cff0070ddPinne|r: " .. msg)
end

-- Midnight "secret value" guard: in combat some APIs return values that cannot
-- be compared or tested. Treat them as unknown instead of erroring.
local issecretvalue = issecretvalue
function ns.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v) or false
end

local _, playerClass = UnitClass("player")
ns.isShaman = playerClass == "SHAMAN"

-- Secure frames can't be changed in combat. Run fn now, or once combat ends.
-- Calls with the same key replace each other, so only the latest runs.
local deferred, deferredOrder = {}, {}
function ns:RunOutOfCombat(key, fn)
	if not InCombatLockdown() then
		fn()
		return
	end
	if not deferred[key] then table.insert(deferredOrder, key) end
	deferred[key] = fn
end

-- ---------------------------------------------------------------------------
-- Events: modules call ns:RegisterEvent(event, handler) where handler(event, ...)
-- ---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function ns:RegisterEvent(event, handler)
	if not handlers[event] then
		handlers[event] = {}
		-- pcall: some events don't exist on every client.
		pcall(eventFrame.RegisterEvent, eventFrame, event)
	end
	table.insert(handlers[event], handler)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		list[i](event, ...)
	end
end)

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	local order = deferredOrder
	deferredOrder = {}
	for _, key in ipairs(order) do
		local fn = deferred[key]
		deferred[key] = nil
		if fn then fn() end
	end
end)

-- Modules register init callbacks; they run once saved variables are ready.
local initCallbacks = {}
function ns:OnInit(fn) table.insert(initCallbacks, fn) end

ns:RegisterEvent("ADDON_LOADED", function(_, name)
	if name ~= ADDON_NAME then return end
	PinneDB = ApplyDefaults(PinneDB or {}, ns.defaults.global)
	-- Older versions had an on/off border toggle instead of button styles.
	local oldBar = PinneCharDB and PinneCharDB.bar
	if oldBar and oldBar.decorated ~= nil then
		if oldBar.style == nil then oldBar.style = oldBar.decorated and "blizzard" or "plain" end
		oldBar.decorated = nil
	end
	PinneCharDB = ApplyDefaults(PinneCharDB or {}, ns.defaults.char)
	ns.db = PinneDB
	ns.char = PinneCharDB
	-- Each module starts independently: one failing must not stop the rest
	-- (e.g. the settings page must still register if the bar is broken).
	for _, fn in ipairs(initCallbacks) do
		local ok, err = pcall(fn)
		if not ok then
			ns:Print("|cffff4040a module failed to start:|r %s", tostring(err))
			geterrorhandler()(err)
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Slash commands
-- ---------------------------------------------------------------------------
SLASH_PINNE1 = "/pinne"
SlashCmdList.PINNE = function(msg)
	msg = (msg or ""):lower():match("^%s*(.-)%s*$")
	if msg == "lock" or msg == "unlock" then
		ns.TotemBar:SetLocked(msg == "lock")
	elseif msg == "reset" then
		ns.TotemBar:ResetPosition()
	elseif msg == "minimap" then
		ns.Minimap:SetShown(ns.db.minimap.hide)
	elseif msg == "fear" then
		local npcs, encounters = ns.FearWatch:LearnedCounts()
		ns:Print("learned fear casters: %d mobs, %d boss encounters. |cffffffff/pinne fear reset|r forgets them.", npcs, encounters)
	elseif msg == "fear reset" then
		ns.FearWatch:Forget()
		ns:Print("forgot all learned fear casters.")
	else
		ns.Settings:Toggle()
	end
end
