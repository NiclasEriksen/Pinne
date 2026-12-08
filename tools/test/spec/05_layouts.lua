-- The bar's layouts (TotemBar.LAYOUTS) and element order: where each button sits, which way it faces, that
-- nothing overlaps at any spacing with or without timer bars, and that spacing spreads each layout.
return function(test, H)
    -- Each button's rectangle in bar coordinates (x right, y down from the bar's top left), its timer bar
    -- included, and its direction.
    local function Rects(c)
        local out = {}
        for _, b in ipairs(c.ns.TotemBar.buttons) do
            local p = b.points[1]
            assert(p[1] == "TOPLEFT" and p[3] == "TOPLEFT", "anchored by its top left")
            local l, t = p[4], -p[5]
            local r = { l = l, t = t, r = l + 36, b = t + 36, dir = b.dir, slot = b.slot.id }
            if b.lifeBar:IsShown() or c.ns.char.bar.showLifeBar then
                if b.dir == "UP" then r.b = r.b + 7 elseif b.dir == "DOWN" then r.t = r.t - 7
                elseif b.dir == "LEFT" then r.r = r.r + 7 else r.l = r.l - 7 end
            end
            out[#out + 1] = r
        end
        return out
    end
    local function Overlaps(a, b) return a.l < b.r and b.l < a.r and a.t < b.b and b.t < a.b end

    test("every layout at every spacing, with and without timer bars: inside the bar, nothing overlapping", function()
        local w, c = H.Setup()
        local T = c.ns.TotemBar
        H.eq(#T.LAYOUTS, 10)
        for _, layout in ipairs(T.LAYOUTS) do
            for _, life in ipairs({ true, false }) do
                T:SetShowLifeBars(life)
                local spans = {}
                for _, g in ipairs({ 0, 6, 30 }) do
                    T:SetLayout(layout.key)
                    T:SetSpacing(g)
                    local rects = Rects(c)
                    local bw, bh = T.frame:GetSize()
                    local minX, minY, maxX, maxY = math.huge, math.huge, 0, 0
                    for i, a in ipairs(rects) do
                        for j = i + 1, #rects do
                            H.no(Overlaps(a, rects[j]), ("%s g=%d life=%s: %d over %d"):format(layout.key, g,
                                tostring(life), a.slot, rects[j].slot))
                        end
                        minX, minY = math.min(minX, a.l), math.min(minY, a.t)
                        maxX, maxY = math.max(maxX, a.r), math.max(maxY, a.b)
                    end
                    H.eq(minX, 8, layout.key .. ": padded left")
                    H.eq(minY, 8, layout.key .. ": padded top")
                    H.ok(math.abs(maxX + 8 - bw) <= 1 and math.abs(maxY + 8 - bh) <= 1, layout.key .. ": the bar fits")
                    spans[#spans + 1] = bw + bh
                end
                H.ok(spans[1] < spans[2] and spans[2] < spans[3], layout.key .. ": spacing spreads it")
            end
        end
    end)

    test("horizontal: in a row, the bar's height as before; the timer bars under (up) or over (down)", function()
        local w, c = H.Setup()
        local T = c.ns.TotemBar
        local function Xs()
            local out = {}
            for _, slot in ipairs(T:GetOrder()) do out[#out + 1] = c:Button(slot).points[1][4] end
            return table.concat(out, ",")
        end
        H.eq(Xs(), "8,50,92,134")
        H.eq(select(1, T.frame:GetSize()), 178)
        H.eq(select(2, T.frame:GetSize()), 59)
        local life = c:Button(2).lifeBar
        H.eq(life.points[1][1], "TOPLEFT")
        H.eq(life.points[1][3], "BOTTOMLEFT")
        H.eq(life.orientation, "HORIZONTAL")
        H.eq(c:Button(2).activeIcon.points[1][1], "BOTTOM", "the active icon above")
        T:SetLayout("horizontal_down")
        H.eq(life.points[1][1], "BOTTOMLEFT")
        H.eq(life.points[1][3], "TOPLEFT")
        H.eq(c:Button(2).activeIcon.points[1][1], "TOP")
        T:SetLayout("vertical_left")
        H.eq(life.orientation, "VERTICAL", "beside the button: upright")
        H.ok(life.rotates)
        H.eq(life.points[1][1], "TOPLEFT")
        H.eq(life.points[1][3], "TOPRIGHT")
        H.eq(c:Button(2).activeIcon.points[1][1], "RIGHT")
        T:SetLayout("vertical_right")
        H.eq(life.points[1][1], "TOPRIGHT")
        H.eq(c:Button(2).activeIcon.points[1][1], "LEFT")
    end)

    test("star, eyes, squares and WASD: each position faces away from the middle", function()
        local w, c = H.Setup()
        local T = c.ns.TotemBar
        local function Dirs()
            local out = {}
            for _, slot in ipairs(T:GetOrder()) do out[#out + 1] = c:Button(slot).dir end
            return table.concat(out, " ")
        end
        local want = {
            star = "UP LEFT RIGHT DOWN", eye_horizontal = "LEFT UP DOWN RIGHT", eye_vertical = "UP LEFT RIGHT DOWN",
            square_vertical = "UP UP DOWN DOWN", square_horizontal = "LEFT RIGHT LEFT RIGHT",
            wasd = "UP LEFT DOWN RIGHT",
        }
        for key, dirs in pairs(want) do
            T:SetLayout(key)
            H.eq(Dirs(), dirs, key)
            H.eq(#T:GetLayout().positions, 4)
        end
        -- WASD: W over S, A and D level with S.
        T:SetLayout("wasd")
        local order = T:GetOrder()
        local W, A, S, D = c:Button(order[1]), c:Button(order[2]), c:Button(order[3]), c:Button(order[4])
        H.eq(W.points[1][4], S.points[1][4], "W above S")
        H.ok(W.points[1][5] > S.points[1][5])
        H.eq(A.points[1][5], S.points[1][5])
        H.eq(D.points[1][5], S.points[1][5])
        -- An unknown saved layout: the first.
        c.ns.char.bar.layout = "spiral"
        H.eq(T:GetLayout().key, "horizontal_up")
    end)

    test("order: moving an element swaps it with its neighbour; it's saved; a broken order is repaired", function()
        local w, c = H.Setup()
        local T = c.ns.TotemBar
        H.eq(table.concat(T:GetOrder(), ","), "2,1,3,4")
        T:Move(1, 1)
        H.eq(table.concat(T:GetOrder(), ","), "1,2,3,4")
        H.eq(c:Button(1).points[1][4], 8, "Fire first now")
        T:Move(4, 1)
        T:Move(1, -1)
        H.eq(table.concat(T:GetOrder(), ","), "1,2,3,4", "past the ends: nothing")
        c:Reload()
        H.eq(table.concat(c.ns.TotemBar:GetOrder(), ","), "1,2,3,4")
        for _, bad in ipairs({ { 1, 1, 2, 3 }, { 1, 2, 3 }, { 1, 2, 3, 9 }, "x" }) do
            c.ns.char.bar.order = bad
            H.eq(table.concat(c.ns.TotemBar:GetOrder(), ","), "2,1,3,4")
        end
    end)

    test("timer bars off: hidden, and the layout closes up the room they took", function()
        local w, c = H.Setup()
        local T = c.ns.TotemBar
        T:SetLayout("square_vertical")
        local _, h = T.frame:GetSize()
        c:Button(2):Click()
        H.ok(c:Button(2).lifeBar:IsShown())
        T:SetShowLifeBars(false)
        H.no(c:Button(2).lifeBar:IsShown())
        local _, h2 = T.frame:GetSize()
        H.eq(h - h2, 14, "two timer bars between the rows")
        c:Reload()
        H.no(c:Button(2).lifeBar:IsShown(), "saved")
    end)
end
