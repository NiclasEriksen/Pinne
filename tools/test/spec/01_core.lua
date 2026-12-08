-- Loading, the stub client's honesty, the TOC, saved variables and their defaults, events, the combat queue,
-- slash commands.
return function(test, H)
    test("logs in clean, and reads no global the stub client lacks but the optional ones", function()
        local w, c = H.Setup()
        c:Slash("fear")
        c:OpenSettings()
        -- Read only behind an existence check.
        local OPTIONAL = { GetAddOnMetadata = true, InterfaceOptions_AddCategory = true,
            InterfaceOptionsFrame_OpenToCategory = true, PinneDB = true, PinneCharDB = true }
        for k in pairs(c.missingGlobals) do
            H.ok(OPTIONAL[k], "read a global the stub client lacks: " .. tostring(k))
        end
    end)

    test("the stub client lacks what Forever lacks", function()
        local w, c = H.Setup()
        for _, g in ipairs(H.MISSING.globals) do H.eq(rawget(c.env, g), nil, g) end
        local f = c.env.CreateFrame("Frame")
        for _, e in ipairs(H.MISSING.events) do H.no(pcall(f.RegisterEvent, f, e), e) end
        H.no(pcall(function() return f.SetNormalTexture end), "an unknown frame method throws")
    end)

    test("the TOC: every file exists, the version token, the saved variables", function()
        local toc = H.TOC
        H.eq(toc.meta.Interface, "16001")
        H.eq(toc.meta.Version, "dev")
        H.eq(toc.meta.Author, "Hjelp")
        H.eq(toc.meta.SavedVariables, "PinneDB")
        H.eq(toc.meta.SavedVariablesPerCharacter, "PinneCharDB")
        for _, f in ipairs(toc.files) do H.ok(io.open(f), "missing " .. f) end
        local text = io.open("Pinne.toc"):read("*a")
        H.match(text, "#@non%-debug@\n# ## Version: @project%-version@\n#@end%-non%-debug@")
    end)

    test("a release reads its version from the TOC", function()
        local w, c = H.Setup({ release = true })
        H.eq(c.ns.version, "v1.0.0")
    end)
end
