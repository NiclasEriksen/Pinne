-- Pinne: are you in range of your own totems?
--
-- A totem lands at the shaman's feet, so the
-- player's position at the moment of the cast is the totem's position, and
-- the distance from there is the range. Buff-based detection doesn't work in
-- combat (auras are secret), while UnitPosition stays readable in the open
-- world. Inside instances UnitPosition returns nothing, so range is unknown.
---@class Pinne
local ns = select(2, ...)
local Spells = ns.Spells

---@class Pinne.Range
local Range = {}
ns.Range = Range

-- Aura radius of every buff totem in the Forever 1.60.1 spell data.
Range.RADIUS = 30

local drops = {} -- [slot] = { x, y, map }

local function PlayerPosition()
	if not UnitPosition then return nil end
	local ok, y, x, _, map = pcall(UnitPosition, "player")
	if not ok or ns.IsSecret(x) or ns.IsSecret(y) then return nil end
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	return x, y, map
end

function Range:RecordDrop(slot)
	local x, y, map = PlayerPosition()
	drops[slot] = x and { x = x, y = y, map = map } or nil
end

function Range:ClearDrop(slot)
	drops[slot] = nil
end

-- true = within range, false = out of range, nil = unknown.
function Range:InRange(slot)
	local drop = drops[slot]
	if not drop then return nil end
	local x, y, map = PlayerPosition()
	if not x or map ~= drop.map then return nil end
	local dx, dy = x - drop.x, y - drop.y
	return dx * dx + dy * dy <= self.RADIUS * self.RADIUS
end

-- ---------------------------------------------------------------------------
-- Detecting drops
-- ---------------------------------------------------------------------------
-- In combat the cast event's spell ID can be secret. As a fallback, a click on
-- one of our buttons marks that slot as pending; a successful player cast
-- right after it is taken to be that totem.
-- The click also tells us which totem it was (Totems:SetTracked), which is
-- how the bar knows what's down when the totem's own info is secret.
local pendingSlot, pendingSpell, pendingTime
local PENDING_WINDOW = 1.0

function Range:MarkPending(slot, spellID)
	pendingSlot, pendingSpell, pendingTime = slot, spellID, GetTime()
end

local function Dropped(slot, spellID)
	Range:RecordDrop(slot)
	ns.Totems:SetTracked(slot, spellID)
	-- PLAYER_TOTEM_UPDATE may have arrived before this event: re-evaluate.
	if ns.TotemBar then ns.TotemBar:UpdateTotems() end
end

ns:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
	if ns.IsSecret(unit) or unit ~= "player" then return end

	if not ns.IsSecret(spellID) then
		if spellID == Spells.TOTEMIC_CALL then
			-- Totems move to the player: measure from here now.
			for slot in pairs(drops) do Range:RecordDrop(slot) end
			return
		elseif spellID == Spells.TOTEMIC_RECALL then
			wipe(drops)
			return
		end
		local slot = Spells:SlotOf(spellID)
		if slot then
			Dropped(slot, Spells:BaseOf(spellID))
			pendingSlot = nil
		end
		return -- readable and not a totem: not ours, keep any pending click
	end

	if pendingSlot and GetTime() - pendingTime <= PENDING_WINDOW then
		Dropped(pendingSlot, pendingSpell)
	end
	pendingSlot = nil
end)

-- Forget drops for slots that are known to be empty.
ns:RegisterEvent("PLAYER_TOTEM_UPDATE", function()
	for slot in pairs(drops) do
		local state = ns.Totems:Query(slot)
		if state.active == false then drops[slot] = nil end
	end
end)
