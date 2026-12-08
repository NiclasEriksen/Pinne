-- Frame stubs (Proff's frames.lua, grown): CreateFrame's frames record their events, scripts, anchors, sizes and
-- children; regions (textures, font strings, masks) record what's set on them. Nothing is laid out: a size is
-- known only when set, edges never (GetLeft and friends say nil, as before the client's first layout).
--
-- Methods follow the widget type, and a method the type doesn't have throws (a capitalized key); lowercase
-- fields are the addon's own and free. w.quirks.noMethods["Kind.Method"] makes one read nil instead, as on a
-- client without it (the addon probes for those). Show/Hide cascade OnShow/OnHide; SetSize fires OnSizeChanged.
--
-- Protection (as the client's): a frame from a Secure* template is protected, and so is a frame holding one
-- (its movement and visibility). In combat, insecure code changing a protected frame (points, size, scale,
-- shown, attributes, mouse) is blocked: the client logs ADDON_ACTION_BLOCKED, here an error the runner fails.
-- (Assumed, unverified on Forever: during a /reload in combat the addon's loading, through ADDON_LOADED and
-- PLAYER_LOGIN, isn't blocked; from PLAYER_ENTERING_WORLD on it is. c.loading marks that phase.)
-- Secure snippets (SecureHandlerWrapScript, SecureHandlerExecute, `_onleave`) run as the client's restricted
-- code: allowed in combat, and the only code that may call the restricted handle methods (GetFrameRef,
-- RegisterAutoHide, AddToAutoHide, IsUnderMouse).
--
-- Templates (P.TEMPLATES, blizzard.lua) add what Blizzard's do; one the stub lacks, or
-- w.quirks.missingTemplates[name], throws as the client's "Couldn't find inherited node".
local H, P = ...

local Frame, Region = {}, {}
local BY_KIND = {
    Frame = {}, Button = {}, CheckButton = {}, ScrollFrame = {}, Slider = {}, StatusBar = {}, Cooldown = {},
    GameTooltip = {}, AuraContainer = {},
}
local function Absent(c, kind, k)
    local q = c and c.world.quirks.noMethods
    return q and (q[kind .. "." .. k] or q["*." .. k])
end
local function Lookup(t, k)
    local kind = rawget(t, "kind")
    if rawget(t, "forbidden") and type(k) == "string" and k:match("^%u") then
        error("attempt to access a forbidden object", 2)
    end
    local m = (BY_KIND[kind] or {})[k] or Frame[k]
    if m ~= nil then
        if type(k) == "string" and Absent(rawget(t, "client"), kind, k) then return nil end
        return m
    end
    if type(k) == "string" and k:match("^%u") then error(("%s stub has no method %s"):format(tostring(kind), k), 2) end
    return nil
end
local FrameMeta = { __index = Lookup }
setmetatable(BY_KIND.CheckButton, { __index = BY_KIND.Button })

local RegionMeta = {
    __index = function(t, k)
        local m = Region[k]
        if m ~= nil then
            if type(m) == "table" then m = m[t.ftype] end -- (a method of one region type only)
            if m ~= nil then
                if Absent(t.owner.client, t.ftype, k) then return nil end
                return m
            end
        end
        if type(k) == "string" and k:match("^%u") then error(("%s stub has no method %s"):format(t.ftype, k), 2) end
        return nil
    end,
}

P.TEMPLATES = {}

local function Missing(c, name)
    return not P.TEMPLATES[name] or (c.world.quirks.missingTemplates or {})[name]
end
P.TemplateMissing = Missing

function P.NewFrame(c, kind, name, parent, template)
    kind = kind or "Frame"
    if not BY_KIND[kind] then error("CreateFrame: unknown frame type '" .. tostring(kind) .. "'", 2) end
    if kind == "AuraContainer" and c.world.quirks.noAuraContainers then
        error("CreateFrame: unknown frame type 'AuraContainer'", 2)
    end
    local templates = {}
    for t in (template or ""):gmatch("[^,%s]+") do
        if Missing(c, t) then error("CreateFrame(): Couldn't find inherited node '" .. t .. "'", 2) end
        templates[#templates + 1] = t
    end
    c.seq = (c.seq or 0) + 1
    local f = setmetatable({ kind = kind, name = name, parent = parent, children = {}, regions = {}, events = {},
        scripts = {}, points = {}, shown = true, seq = c.seq, client = c, level = parent and (parent.level or 1) + 1 or 1,
        templates = templates, attributes = {} }, FrameMeta)
    if parent then parent.children[#parent.children + 1] = f end
    c.frames[#c.frames + 1] = f
    if name then rawset(c.env, name, f) end
    for _, t in ipairs(templates) do P.TEMPLATES[t](f, c) end
    return f
end

------------------------------------------------------------------------------
-- Protection
------------------------------------------------------------------------------
-- Protected: from a secure template, or holding a protected frame.
local function Protected(f)
    if f.protected then return true end
    for _, ch in ipairs(f.children) do if Protected(ch) then return true end end
    return false
end
P.Protected = Protected
local function Guard(f, what)
    local c = f.client
    if c.lockdown and not c.secure and not c.loading and Protected(f) then
        error(("ADDON_ACTION_BLOCKED: %s:%s() on a protected frame in combat"):format(f.name or f.kind, what), 3)
    end
end
local function Restricted(f, what)
    if not f.client.secure then error(what .. " is for secure snippets only", 3) end
end

-- Runs a secure snippet: the restricted environment's names (self, owner, button, down, message) as globals;
-- the frames themselves stand for their handles.
function P.RunSnippet(c, body, vars)
    local fn = assert(loadstring(body, "=snippet"))
    local env = setmetatable({}, { __index = function(_, k)
        if vars[k] ~= nil then return vars[k] end
        return _G[k]
    end })
    setfenv(fn, env)
    local was = c.secure
    c.secure = true
    local r = { pcall(fn) }
    c.secure = was
    if not r[1] then error("secure snippet: " .. tostring(r[2]), 0) end
    return unpack(r, 2)
end

------------------------------------------------------------------------------
-- Every frame
------------------------------------------------------------------------------
function Frame:RegisterEvent(e)
    if not P.KNOWN_EVENTS[e] then error("Attempt to register unknown event \"" .. tostring(e) .. "\"", 2) end
    self.events[e] = true
end
function Frame:UnregisterEvent(e) self.events[e] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:IsEventRegistered(e) return self.events[e] == true end
function Frame:SetScript(k, fn) self.scripts[k] = fn end
function Frame:GetScript(k) return self.scripts[k] end
function Frame:HookScript(k, fn)
    local old = self.scripts[k]
    self.scripts[k] = old and function(...) old(...); fn(...) end or fn
end
-- Runs a script as the client would (a test's hover, a key).
function Frame:Run(script, ...)
    if self.scripts[script] then return self.scripts[script](self, ...) end
end
local function Visible(f)
    while f do
        if not f.shown then return false end
        f = f.parent
    end
    return true
end
local function Cascade(f, script)
    if f.scripts[script] then f.scripts[script](f) end
    for _, ch in ipairs(f.children) do if ch.shown then Cascade(ch, script) end end
end
function Frame:Show()
    Guard(self, "Show")
    if self.shown then return end
    self.shown = true
    if Visible(self) then Cascade(self, "OnShow") end
end
function Frame:Hide()
    Guard(self, "Hide")
    if not self.shown then return end
    local was = Visible(self)
    self.shown = false
    if was then Cascade(self, "OnHide") end
end
function Frame:SetShown(on) if on then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return Visible(self) end
function Frame:SetSize(w, h)
    Guard(self, "SetSize")
    local old = self.size
    self.size = { w, h }
    if not old or old[1] ~= w or old[2] ~= h then self:Run("OnSizeChanged", w, h) end
end
function Frame:SetWidth(w) self:SetSize(w, self.size and self.size[2]) end
function Frame:SetHeight(h) self:SetSize(self.size and self.size[1], h) end
function Frame:GetSize() return (self.size or { 0, 0 })[1] or 0, (self.size or { 0, 0 })[2] or 0 end
function Frame:GetWidth() return self.size and self.size[1] or 0 end
function Frame:GetHeight() return self.size and self.size[2] or 0 end
-- (no layout: edges are unknown)
function Frame:GetLeft() return nil end
function Frame:GetRight() return nil end
function Frame:GetTop() return nil end
function Frame:GetBottom() return nil end
function Frame:GetCenter() return self.center and self.center[1], self.center and self.center[2] end
function Frame:SetPoint(...) Guard(self, "SetPoint"); self.points[#self.points + 1] = { ... } end
function Frame:ClearAllPoints() Guard(self, "ClearAllPoints"); self.points = {} end
function Frame:SetAllPoints(rel) Guard(self, "SetAllPoints"); self.allPointsTo = rel or self.parent end
function Frame:GetPoint(i) local p = self.points[i or 1]; if p then return unpack(p) end end
function Frame:GetNumPoints() return #self.points end
function Frame:GetName() return self.name end
function Frame:GetObjectType() return self.kind end
local IS_A = { CheckButton = { Button = true } }
function Frame:IsObjectType(t) return t == self.kind or t == "Frame" or (IS_A[self.kind] or {})[t] == true end
function Frame:GetParent() return self.parent end
function Frame:GetChildren() return unpack(self.children) end
function Frame:GetRegions() return unpack(self.regions) end
function Frame:SetFrameLevel(n)
    local delta = n - (self.level or 0)
    self.level = n
    local function Move(f)
        for _, ch in ipairs(f.children) do ch.level = (ch.level or 0) + delta; Move(ch) end
    end
    Move(self)
end
function Frame:GetFrameLevel() return self.level end
function Frame:EnableMouse(on) Guard(self, "EnableMouse"); self.mouse = on and true or false end
function Frame:IsMouseEnabled() return self.mouse == true end
function Frame:SetMouseClickEnabled(on) self.mouseClicks = on end
function Frame:SetMouseMotionEnabled(on) self.mouseMotion = on end
function Frame:SetFrameStrata(s) self.strata = s end
function Frame:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function Frame:SetAlpha(a) self.alpha = a end
function Frame:GetAlpha() return self.alpha or 1 end
function Frame:SetScale(s) Guard(self, "SetScale"); self.scale = s end
function Frame:GetScale() return self.scale or 1 end
function Frame:GetEffectiveScale() return (self.scale or 1) * (self.parent and self.parent:GetEffectiveScale() or 1) end
function Frame:SetMovable(on) self.movable = on end
function Frame:SetClampedToScreen(on) self.clamped = on end
function Frame:RegisterForDrag(...) self.drag = { ... } end
function Frame:StartMoving() Guard(self, "StartMoving"); self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
-- The mouse: a test puts it over a frame (c:Hover); a frame is under it if it or a child is.
function Frame:IsMouseOver()
    if self.client.mouse == self then return true end
    for _, ch in ipairs(self.children) do if ch.shown and ch:IsMouseOver() then return true end end
    return false
end
-- Attributes: protected on a protected frame (insecure code can't change them in combat).
function Frame:SetAttribute(k, v)
    Guard(self, "SetAttribute")
    self.attributes[k] = v
end
function Frame:GetAttribute(k) return self.attributes[k] end
-- The restricted handle's methods (secure snippets only).
function Frame:GetFrameRef(label)
    Restricted(self, "GetFrameRef")
    return (self.frameRefs or {})[label]
end
function Frame:RegisterAutoHide(t) Restricted(self, "RegisterAutoHide"); self.autoHide = t end
function Frame:AddToAutoHide(f) Restricted(self, "AddToAutoHide"); self.autoHideWith = f end
function Frame:IsUnderMouse() Restricted(self, "IsUnderMouse"); return self:IsMouseOver() end
-- Backdrops (BackdropTemplate's methods).
function Frame:SetBackdrop(b) self.backdrop = b end
function Frame:SetBackdropColor(...) self.backdropColor = { ... } end
function Frame:SetBackdropBorderColor(...) self.backdropBorder = { ... } end

local function NewRegion(f, ftype, layer, template, sub)
    local r = setmetatable({ ftype = ftype, owner = f, layer = layer, sub = sub or 0, font = template, shown = true,
        points = {}, masks = {} }, RegionMeta)
    f.regions[#f.regions + 1] = r
    return r
end
P.NewRegion = NewRegion
function Frame:CreateTexture(_, layer, template, sub) return NewRegion(self, "Texture", layer, template, sub) end
function Frame:CreateFontString(_, layer, template) return NewRegion(self, "FontString", layer, template) end
function Frame:CreateMaskTexture(_, layer) return NewRegion(self, "MaskTexture", layer) end

------------------------------------------------------------------------------
-- Animations: groups of alpha/scale steps; Play marks them playing, w:Run finishes them (world.lua).
------------------------------------------------------------------------------
local Anim = {}
Anim.__index = function(t, k)
    local m = Anim[k]
    if m ~= nil then return m end
    if type(k) == "string" and k:match("^%u") then
        -- (a setter: kept, so a test can read it)
        return function(self, ...) self.set[k] = { ... } end
    end
end
function Anim:SetTarget(t) self.target = t end
function Anim:SetDuration(d) self.duration = d end
function Anim:SetStartDelay(d) self.delay = d end
local Group = {}
Group.__index = function(t, k)
    local m = Group[k]
    if m ~= nil then return m end
    if type(k) == "string" and k:match("^%u") then error("AnimationGroup stub has no method " .. k, 2) end
end
local function NewGroup(owner)
    local c = owner.client or owner.owner.client
    local g = setmetatable({ owner = owner, anims = {}, scripts = {}, playing = false }, Group)
    c.animGroups[#c.animGroups + 1] = g
    return g
end
function Group:CreateAnimation(kind)
    local a = setmetatable({ kind = kind, set = {}, duration = 0, delay = 0 }, Anim)
    self.anims[#self.anims + 1] = a
    return a
end
function Group:SetLooping(l) self.looping = l end
function Group:SetScript(k, fn) self.scripts[k] = fn end
function Group:Length()
    local n = 0
    for _, a in ipairs(self.anims) do n = math.max(n, (a.delay or 0) + (a.duration or 0)) end
    return n
end
function Group:Play()
    self.playing, self.plays = true, (self.plays or 0) + 1
    self.endsAt = self.owner and (self.owner.client or self.owner.owner.client).world.t + self:Length()
end
function Group:Stop() self.playing = false end
function Group:IsPlaying() return self.playing end
function Frame:CreateAnimationGroup() return NewGroup(self) end

------------------------------------------------------------------------------
-- Buttons
------------------------------------------------------------------------------
local Button = BY_KIND.Button
function Button:SetText(t)
    if not self.fontString then self.fontString = NewRegion(self, "FontString", "OVERLAY") end
    self.fontString:SetText(t)
end
function Button:GetText() return self.fontString and self.fontString.text end
function Button:GetFontString() return self.fontString end
function Button:Enable() self.disabled = false end
function Button:Disable() self.disabled = true end
function Button:SetEnabled(on) self.disabled = not on end
function Button:IsEnabled() return not self.disabled end
function Button:RegisterForClicks(...) self.clicks = { ... } end
local function ButtonTexture(key)
    return function(self, tex, blend)
        local r = tex
        if type(tex) ~= "table" then
            r = self[key] or NewRegion(self, "Texture", "ARTWORK")
            r:SetTexture(tex)
            if blend then r:SetBlendMode(blend) end
        end
        self[key] = r
    end
end
Button.SetNormalTexture = ButtonTexture("normalTexture")
Button.SetPushedTexture = ButtonTexture("pushedTexture")
Button.SetHighlightTexture = ButtonTexture("highlightTexture")
Button.SetDisabledTexture = ButtonTexture("disabledTexture")
function Button:GetNormalTexture() return self.normalTexture end
function Button:GetPushedTexture() return self.pushedTexture end
function Button:GetHighlightTexture() return self.highlightTexture end
function Button:LockHighlight() self.highlightLocked = true end
function Button:UnlockHighlight() self.highlightLocked = false end
-- A click: PreClick, OnClick (as wrapped), PostClick, as the client runs them (a disabled button takes none).
function Button:Click(button, down)
    if self.disabled then return end
    button = button or "LeftButton"
    if self.kind == "CheckButton" then self.checked = not self.checked end
    self:Run("PreClick", button, down or false)
    self:Run("OnClick", button, down or false)
    self:Run("PostClick", button, down or false)
end
function Button:SetChecked(on) self.checked = on and true or false end
function Button:GetChecked() return self.checked end

------------------------------------------------------------------------------
-- Scroll frames, sliders, status bars, cooldowns
------------------------------------------------------------------------------
local ScrollFrame = BY_KIND.ScrollFrame
function ScrollFrame:SetScrollChild(f) self.scrollChild = f end
function ScrollFrame:GetScrollChild() return self.scrollChild end

local Slider = BY_KIND.Slider
function Slider:SetMinMaxValues(a, b) self.min, self.max = a, b end
function Slider:GetMinMaxValues() return self.min, self.max end
function Slider:SetValueStep(s) self.step = s end
function Slider:SetObeyStepOnDrag(on) self.obey = on end
function Slider:SetOrientation(o) self.orientation = o end
-- (OnValueChanged's userInput: true when dragged, slider:Drag)
function Slider:SetValue(v, userInput)
    v = math.max(self.min or v, math.min(self.max or v, v))
    if v == self.value then return end
    self.value = v
    self:Run("OnValueChanged", v, userInput == true)
end
function Slider:GetValue() return self.value end
function Slider:Drag(v) self:SetValue(v, true) end

local StatusBar = BY_KIND.StatusBar
function StatusBar:SetStatusBarTexture(t) self.barTexture = t end
function StatusBar:SetStatusBarColor(...) self.barColor = { ... } end
function StatusBar:SetMinMaxValues(a, b) self.min, self.max = a, b end
function StatusBar:SetValue(v) self.value = v end
function StatusBar:GetValue() return self.value end
function StatusBar:SetOrientation(o) self.orientation = o end
function StatusBar:SetRotatesTexture(on) self.rotates = on end
function StatusBar:SetTimerDuration(d, interp, dir)
    if d == nil then error("SetTimerDuration: no duration", 2) end
    self.timer = { d = d, interp = interp, dir = dir }
end

local Cooldown = BY_KIND.Cooldown
function Cooldown:SetDrawEdge(on) self.drawEdge = on end
function Cooldown:SetCooldown(start, duration) self.cd = { start = start, duration = duration } end
function Cooldown:SetCooldownFromDurationObject(d) self.cd = { object = d } end
function Cooldown:Clear() self.cd = nil end
function Cooldown:SetSwipeTexture(t) self.swipe = t end
function Cooldown:SetSwipeColor(...) self.swipeColor = { ... } end
function Cooldown:SetUseCircularEdge(on) self.circular = on end

------------------------------------------------------------------------------
-- Regions
------------------------------------------------------------------------------
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:SetShown(on) self.shown = on and true or false end
function Region:IsShown() return self.shown end
function Region:IsVisible() return self.shown and self.owner:IsVisible() end
function Region:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Region:ClearAllPoints() self.points = {} end
function Region:SetAllPoints(rel) self.allPointsTo = rel or self.owner end
function Region:SetSize(w, h) self.size = { w, h } end
function Region:GetSize() return (self.size or {})[1] or 0, (self.size or {})[2] or 0 end
function Region:GetPoint(i) local p = self.points[i or 1]; if p then return unpack(p) end end
function Region:SetWidth(w) self.size = { w, self.size and self.size[2] } end
function Region:SetHeight(h) self.size = { self.size and self.size[1], h } end
function Region:GetObjectType() return self.ftype end
function Region:GetParent() return self.owner end
function Region:SetAlpha(a) self.alpha = a end
function Region:GetAlpha() return self.alpha or 1 end
function Region:SetVertexColor(...) self.vertex = { ... } end
function Region:GetVertexColor() return unpack(self.vertex or { 1, 1, 1, 1 }) end
function Region:CreateAnimationGroup() return NewGroup(self) end
-- Textures (a mask's texture takes wrap modes too)
local function SetTexture(self, x)
    if x == H.SECRET and self.owner.client.world.quirks.secretTextures == false then
        error("SetTexture: secret value", 2)
    end
    self.tex, self.color = x, nil
end
Region.SetTexture = { Texture = SetTexture, MaskTexture = SetTexture }
Region.GetTexture = { Texture = function(self) return self.tex end, MaskTexture = function(self) return self.tex end }
Region.AddMaskTexture = { Texture = function(self, m) self.masks[m] = true end }
Region.RemoveMaskTexture = { Texture = function(self, m) self.masks[m] = nil end }
Region.SetColorTexture = { Texture = function(self, ...) self.color, self.tex = { ... }, nil end }
Region.SetTexCoord = { Texture = function(self, ...) self.texCoord = { ... } end }
Region.SetBlendMode = { Texture = function(self, m) self.blend = m end }
Region.SetDesaturated = { Texture = function(self, on) self.desaturated = on and true or false end }
-- Font strings: .text as set, .plain without color codes
Region.SetText = { FontString = function(self, t)
    self.text = t
    self.plain = t and P.StripColors(tostring(t))
end }
Region.GetText = { FontString = function(self) return self.text end }
Region.SetTextColor = { FontString = function(self, ...) self.textColor = { ... } end }
Region.SetJustifyH = { FontString = function(self, j) self.justifyH = j end }
Region.SetFontObject = { FontString = function(self, f) self.font = f end }

function P.StripColors(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

P.Frame, P.Region, P.BY_KIND, P.Guard = Frame, Region, BY_KIND, Guard
