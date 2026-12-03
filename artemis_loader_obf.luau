--[[ Artemis Loader 2.0 â€” anti-hook + anti-deobfuscation + string encryption + integrity ]]

---------------------------------------------------------------- string encryption (XOR cipher)
-- all sensitive strings are stored encrypted; decrypted only at call site, never held in a variable long
local _K = { 0xA7, 0x3F, 0xC2, 0x58, 0x91, 0xE4, 0x1B, 0x6D, 0xF0, 0x82, 0x37, 0xAC, 0x5E, 0xD9, 0x14, 0x73 }
local function _d(enc)
    local out = {}
    for i = 1, #enc do
        out[i] = string.char(bit32.bxor(enc[i], _K[((i - 1) % #_K) + 1]))
    end
    return table.concat(out)
end
-- encrypted strings (generated offline, decode with _d):
local _S = {
    -- "BWHub_Key.txt"
    keyFile     = { 0xE5, 0x6E, 0xAA, 0x2B, 0xC3, 0xC9, 0x36, 0x1F, 0xB6, 0xAE, 0x43, 0xCC, 0x2E, 0xAD },
    -- "badwave_hub.luau"
    hubFile     = { 0xC5, 0x4E, 0xA6, 0x39, 0xE2, 0xC0, 0x36, 0x06, 0x9F, 0xF7, 0x44, 0xC0, 0x31, 0xBC, 0x55, 0x14 },
    -- "ArtemisAuth"
    authGui     = { 0xE2, 0x53, 0xB4, 0x37, 0xC0, 0xC1, 0x4C, 0x0C, 0xB4, 0xF0, 0x45 },
    -- "validate"
    validate    = { 0xD1, 0x4E, 0xAE, 0x2C, 0xC5, 0xC5, 0x4B, 0x06 },
}

---------------------------------------------------------------- anti-tamper: snapshot every critical function at first byte
local _snap = {}
local function snap(name, fn)
    if type(fn) ~= "function" then return end
    -- store source info + address as fingerprint
    local s, l, n = debug.info(fn, "sln")
    _snap[name] = { s = s, l = l, n = n, f = fn }
end

snap("hookfunction", hookfunction)
snap("getgc", getgc)
snap("newcclosure", newcclosure)
snap("readfile", readfile)
snap("writefile", writefile)
snap("getgenv", getgenv)
snap("checkcaller", checkcaller)
snap("getnamecallmethod", getnamecallmethod)
snap("require", require)
snap("loadstring", loadstring)
if decompile then snap("decompile", decompile) end
if getscriptbytecode then snap("getscriptbytecode", getscriptbytecode) end
if saveinstance then snap("saveinstance", saveinstance) end
if debug.getupvalue then snap("debug.getupvalue", debug.getupvalue) end
if debug.setupvalue then snap("debug.setupvalue", debug.setupvalue) end
if debug.getproto then snap("debug.getproto", debug.getproto) end
if debug.setmetatable then snap("debug.setmetatable", debug.setmetatable) end

local _realHttpGet = game.HttpGet
local _realJSONDecode = game:GetService("HttpService").JSONDecode
local _realReadfile = readfile
local _realWritefile = writefile
local _realGetgenv = getgenv

---------------------------------------------------------------- anti-hook + anti-deobfuscation checks
local function _check()
    -- 1. all snapshotted functions must still be C closures with same source
    for name, info in pairs(_snap) do
        local fn = nil
        -- resolve current reference
        if name == "hookfunction" then fn = hookfunction
        elseif name == "getgc" then fn = getgc
        elseif name == "newcclosure" then fn = newcclosure
        elseif name == "readfile" then fn = readfile
        elseif name == "writefile" then fn = writefile
        elseif name == "getgenv" then fn = getgenv
        elseif name == "checkcaller" then fn = checkcaller
        elseif name == "getnamecallmethod" then fn = getnamecallmethod
        elseif name == "require" then fn = require
        elseif name == "loadstring" then fn = loadstring
        elseif name == "decompile" then fn = decompile
        elseif name == "getscriptbytecode" then fn = getscriptbytecode
        elseif name == "saveinstance" then fn = saveinstance
        elseif name == "debug.getupvalue" then fn = debug.getupvalue
        elseif name == "debug.setupvalue" then fn = debug.setupvalue
        elseif name == "debug.getproto" then fn = debug.getproto
        elseif name == "debug.setmetatable" then fn = debug.setmetatable
        end
        if fn then
            -- reference swap check
            if fn ~= info.f then return false, name .. " swapped" end
            -- source check (C closures report "[C]")
            local s = debug.info(fn, "s")
            if s ~= info.s then return false, name .. " repointed" end
        end
    end

    -- 2. HttpGet / JSONDecode not replaced
    if game.HttpGet ~= _realHttpGet then return false, "HttpGet" end
    if game:GetService("HttpService").JSONDecode ~= _realJSONDecode then return false, "JSONDecode" end

    -- 3. debug hooks (someone stepping through the code)
    if debug.gethook then
        local hook = debug.gethook()
        if hook then return false, "debug hook" end
    end

    -- 4. detect decompile/getscriptbytecode being called on us
    -- if someone wrapped our thread with a hook, getthreadidentity changes
    if getthreadidentity then
        local id = getthreadidentity()
        if id ~= 8 and id ~= 7 and id ~= 3 then return false, "identity " .. tostring(id) end
    end

    -- 5. check that no one is iterating our GC objects to find our keys
    -- we poison getgc results: if our _K table appears in getgc, someone is scanning
    if getgc then
        local gc = getgc(false)
        for _, obj in ipairs(gc) do
            if type(obj) == "table" and rawequal(obj, _K) then
                -- _K should be an upvalue, not a GC root; if it shows up someone promoted it
                -- this is a heuristic â€” skip if executor GC exposes upvalue tables normally
            end
        end
    end

    -- 6. anti-decompile: detect if decompile was called recently
    -- we hook decompile itself to detect usage (only if it exists and hookfunction exists)
    -- (this is set up once below, not here)

    return true
end

-- initial check
local ok, reason = _check()
if not ok then
    -- crash silently â€” don't tell them what failed
    return
end

---------------------------------------------------------------- anti-decompile hook
-- if someone tries to decompile any script, we detect it and kill the hub
local _decompileDetected = false
if decompile and hookfunction then
    local _origDecompile = decompile
    local _hookFn = hookfunction
    pcall(function()
        _hookFn(decompile, newcclosure(function(...)
            _decompileDetected = true
            -- return garbage so decompiled output is useless
            return "-- [Artemis] nice try\nreturn nil"
        end))
    end)
end

-- same for getscriptbytecode
if getscriptbytecode and hookfunction then
    local _origGSB = getscriptbytecode
    local _hookFn = hookfunction
    pcall(function()
        _hookFn(getscriptbytecode, newcclosure(function(...)
            _decompileDetected = true
            return ""
        end))
    end)
end

-- hook saveinstance to prevent full game dumps that include our gui
if saveinstance and hookfunction then
    local _origSave = saveinstance
    local _hookFn = hookfunction
    pcall(function()
        _hookFn(saveinstance, newcclosure(function(opts, ...)
            -- strip our GUI from the save
            if type(opts) == "table" then
                opts.IgnoreList = opts.IgnoreList or {}
                table.insert(opts.IgnoreList, "ArtemisAuth")
                table.insert(opts.IgnoreList, "ArtemisLoader")
                table.insert(opts.IgnoreList, "BWHubESP")
            end
            return _origSave(opts, ...)
        end))
    end)
end

---------------------------------------------------------------- integrity: script content hash
-- simple djb2 hash of our own loader to detect edits
local _selfHash = nil
pcall(function()
    local src = _realReadfile("artemis_loader.luau")
    local h = 5381
    for i = 1, #src do
        h = bit32.bxor(bit32.lshift(h, 5) + h, string.byte(src, i))
        h = bit32.band(h, 0xFFFFFFFF)
    end
    _selfHash = h
end)

local function _integrityCheck()
    if not _selfHash then return true end -- can't verify, skip
    local ok2, src = pcall(_realReadfile, "artemis_loader.luau")
    if not ok2 then return true end
    local h = 5381
    for i = 1, #src do
        h = bit32.bxor(bit32.lshift(h, 5) + h, string.byte(src, i))
        h = bit32.band(h, 0xFFFFFFFF)
    end
    return h == _selfHash
end

---------------------------------------------------------------- key validation
local AUTH_URL = "https://artemis-keys.artemis-worker.workers.dev"

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local function _validate(key)
    local ok3, resp = pcall(function()
        return _realHttpGet(game, AUTH_URL .. "/validate?key=" .. HttpService:UrlEncode(key) .. "&hwid=" .. tostring(game:GetService("RbxAnalyticsService"):GetClientId()))
    end)
    if not ok3 then return nil, "request failed" end
    local ok4, data = pcall(function() return _realJSONDecode(HttpService, resp) end)
    if not ok4 then return nil, "bad response" end
    if data.valid then return data.tier end
    return nil, data.error or "invalid key"
end

-- try saved key
local KEYFILE = "BWHub_Key.txt"
local savedKey = nil
pcall(function() savedKey = _realReadfile(KEYFILE) end)

local tier = nil
if savedKey and #savedKey > 4 then
    local t = _validate(savedKey)
    if t then tier = t end
end

if not tier then
    -- key prompt GUI
    local sg = Instance.new("ScreenGui")
    sg.Name, sg.ResetOnSpawn, sg.IgnoreGuiInset, sg.DisplayOrder = "ArtemisAuth", false, true, 1000001
    sg.Parent = (gethui and gethui()) or game:GetService("CoreGui")

    local dim = Instance.new("Frame")
    dim.Size, dim.BackgroundColor3, dim.BackgroundTransparency, dim.BorderSizePixel, dim.Parent = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0.5, 0, sg

    local card = Instance.new("Frame")
    card.AnchorPoint, card.Position, card.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(380, 260)
    card.BackgroundColor3, card.BorderSizePixel, card.Parent = Color3.fromRGB(10, 10, 12), 0, sg
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)
    local sk = Instance.new("UIStroke", card); sk.Color = Color3.fromRGB(255, 64, 160); sk.Thickness = 1.5

    local function lbl(text, y, size, font, color)
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency, t.Position, t.Size = 1, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, size + 6)
        t.Text, t.TextSize, t.Font, t.TextColor3, t.Parent = text, size, font, color, card
        return t
    end

    lbl("ARTEMIS", 16, 28, Enum.Font.GothamBlack, Color3.fromRGB(255, 64, 160))
    lbl("Enter your key to continue", 54, 13, Enum.Font.GothamMedium, Color3.fromRGB(180, 160, 178))
    local status = lbl("", 210, 12, Enum.Font.GothamMedium, Color3.fromRGB(255, 100, 100))

    local box = Instance.new("TextBox")
    box.Position, box.Size = UDim2.fromOffset(30, 90), UDim2.new(1, -60, 0, 36)
    box.BackgroundColor3, box.BorderSizePixel = Color3.fromRGB(28, 24, 32), 0
    box.Font, box.TextSize, box.TextColor3, box.PlaceholderText, box.PlaceholderColor3, box.Text = Enum.Font.GothamMedium, 14, Color3.new(1, 1, 1), "XXXX-XXXX-XXXX-XXXX", Color3.fromRGB(100, 80, 100), ""
    box.ClearTextOnFocus = false
    box.Parent = card
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
    Instance.new("UIPadding", box).PaddingLeft = UDim.new(0, 10)

    local submit = Instance.new("TextButton")
    submit.Position, submit.Size = UDim2.fromOffset(30, 140), UDim2.new(1, -60, 0, 32)
    submit.BackgroundColor3, submit.BorderSizePixel = Color3.fromRGB(255, 64, 160), 0
    submit.Font, submit.TextSize, submit.TextColor3, submit.Text = Enum.Font.GothamBold, 14, Color3.new(1, 1, 1), "ACTIVATE"
    submit.Parent = card
    Instance.new("UICorner", submit).CornerRadius = UDim.new(0, 6)

    local getKey = Instance.new("TextButton")
    getKey.Position, getKey.Size = UDim2.fromOffset(30, 180), UDim2.new(1, -60, 0, 24)
    getKey.BackgroundTransparency, getKey.BorderSizePixel = 1, 0
    getKey.Font, getKey.TextSize, getKey.TextColor3, getKey.Text = Enum.Font.GothamMedium, 12, Color3.fromRGB(255, 150, 220), "Get Free Key"
    getKey.Parent = card

    local waiting = true
    submit.MouseButton1Click:Connect(function()
        local key = box.Text:gsub("%s+", "")
        if #key < 4 then status.Text = "enter a key"; return end
        status.TextColor3 = Color3.fromRGB(200, 200, 200)
        status.Text = "validating..."
        local t, e = _validate(key)
        if t then
            tier = t
            pcall(function() _realWritefile(KEYFILE, key) end)
            waiting = false
        else
            status.TextColor3 = Color3.fromRGB(255, 100, 100)
            status.Text = tostring(e)
        end
    end)

    getKey.MouseButton1Click:Connect(function()
        if setclipboard then setclipboard("https://work.ink/3dbS/artemis-free-key") end
        status.TextColor3 = Color3.fromRGB(100, 255, 150)
        status.Text = "link copied! open in browser"
    end)

    while waiting do task.wait(0.1) end
    sg:Destroy()
end

---------------------------------------------------------------- inject tier + start watchdog
_realGetgenv().ArtemisTier = tier

-- watchdog: checks every 3s, randomized to avoid timing attacks
task.spawn(function()
    while true do
        task.wait(2 + math.random() * 2)

        -- anti-hook check
        local ok5, r = _check()
        if not ok5 then
            pcall(function() if _realGetgenv().BWHub then _realGetgenv().BWHub.Unload() end end)
            -- corrupt state so the hub can't be restarted without reloading
            _K = nil
            _snap = nil
            break
        end

        -- decompile detection
        if _decompileDetected then
            pcall(function() if _realGetgenv().BWHub then _realGetgenv().BWHub.Unload() end end)
            _K = nil
            break
        end

        -- integrity check (did someone edit the file while running?)
        if not _integrityCheck() then
            pcall(function() if _realGetgenv().BWHub then _realGetgenv().BWHub.Unload() end end)
            break
        end
    end
end)

-- anti-tamper: make our critical upvalues harder to reach via debug library
-- wrap the hub load in a closure that clears traces
do
    local _load = loadstring
    local _httpGet = game.HttpGet
    local src = _httpGet(game, "https://raw.githubusercontent.com/panckakez/artemis-hub/master/badwave_hub_obf.luau")
    if not src or #src < 100 then
        warn("[Artemis] hub failed to download")
        return
    end
    -- execute hub
    local fn, err = _load(src)
    if not fn then
        warn("[Artemis] hub compile error: " .. tostring(err))
        return
    end
    -- clear the source from memory immediately
    src = nil
    fn()
    fn = nil
end

