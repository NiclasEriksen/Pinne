-- Pinne: core namespace, saved variables, event dispatch and slash commands.
local ADDON_NAME, ns = ...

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
		},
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

-- ---------------------------------------------------------------------------
-- Events: modules call ns:RegisterEvent(event, handler) where handler(event, ...)
-- ---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}

function ns:RegisterEvent(event, handler)
	if not handlers[event] then
		handlers[event] = {}
		eventFrame:RegisterEvent(event)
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

-- Modules register init callbacks; they run once saved variables are ready.
local initCallbacks = {}
function ns:OnInit(fn) table.insert(initCallbacks, fn) end

ns:RegisterEvent("ADDON_LOADED", function(_, name)
	if name ~= ADDON_NAME then return end
	PinneDB = ApplyDefaults(PinneDB or {}, ns.defaults.global)
	PinneCharDB = ApplyDefaults(PinneCharDB or {}, ns.defaults.char)
	ns.db = PinneDB
	ns.char = PinneCharDB
	for _, fn in ipairs(initCallbacks) do fn() end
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
	else
		ns.Settings:Toggle()
	end
end
