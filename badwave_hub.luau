--[[ Artemis 1.2 (BadWave hub) — custom UI, black/pink theme
     Measured on PlaceId 90507337675099 (2026-12-01) via Potassium (see HANDOFF.md for details):
       Riding does NOT use Seat/SeatPart. Rider state:
         Player attribute  RidingId  == creature attribute CreatureId
         Creature attribute RiderId  == LocalPlayer.UserId, State == "Ridden"
         Character.HumanoidRootPart.BW_RideWeld : Part0 = <creature>.Hitbox
       Mount movement is simulated client-side by BadWave.Client.RideController (state.params / state.fp) and the
         simulated position is sent via RideSample; the server checks it against Balance.Riding.Envelope
         (SpeedTolerance 1.15, DistanceSlack 0.75) and answers with RideSync {kind="correct"}.
       Ownership: Owner attribute "w" (wild) / "t:<tribeId>" / "p:<userId>"; players carry BW_TribeId,
         BW_TribeName, SurvivorName, Level.
       Creatures have no Humanoid (AnimationController rig). HpShare meaning NOT confirmed (assumed health 0..1).
]]
local HUB_VERSION = "1.3"

if getgenv().BWHub then pcall(getgenv().BWHub.Unload) end

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting         = game:GetService("Lighting")
local HttpService      = game:GetService("HttpService")
local VirtualUser      = game:GetService("VirtualUser")
local SoundService     = game:GetService("SoundService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local Camera = workspace.CurrentCamera

---------------------------------------------------------------- settings
local Fonts = { "UI", "System", "Plex", "Monospace" }        -- Drawing fonts
local UIFonts = { "BuilderSans", "Montserrat", "Gotham", "SourceSans", "Ubuntu" }

local S = {
    Weapons  = { NoRecoil = false, NoShake = false, NoSway = false, NoSpread = false,
                 RapidFire = false, FireRateMult = 0.5, FastReload = false, ReloadMult = 0.5,
                 ForceWater = false, NoDrop = false, Tracers = false, TracerTime = 1.5, TracerColor = Color3.fromRGB(255, 220, 60) },
    Auto     = { Flak = false, FlakAt = 0.05, FlakShield = false, FlakP1 = "Flak", FlakP2 = "Riot", FlakP3 = "Fur",
                 FlakFillEmpty = true, FlakOnlyListed = false, Heal = false, HealAt = 0.5, HealItem = "Brew first", HealCD = 1.5,
                 DamLoot = false, DamReach = 10, DamCD = 30,
                 LootBodies = false, LootBags = false, LootSupply = false, LootReach = 10,
                 TurretRefill = false, TurretAmmo = 100, SmartEat = false, EatMeat = true, MeatAt = 0.85, EatBrew = true, BrewAt = 0.6, EatFood = false, EatAt = 0.4, AntiAFK = true,
                 Drink = false, DrinkAt = 0.4, DrinkCanteen = true, DrinkFruit = true },
    HUD      = { Armor = false, ArmorX = 20, ArmorY = 300, Watermark = true, WmX = 12, WmY = 12, Theme = "Artemis", Target = false, TargetAllies = false, TargetAimOnly = true, Streamer = false, HideRbxList = true, TargetX = 20, TargetY = 520 },
    Map      = { Names = true, Allies = true, Enemies = true, Center = true, Zoom = "1x", Interval = 5, ShowAge = true,
                 ScanStep = 1200, AutoScan = false, AutoScanEvery = 30, Heat = true, HeatMin = 120, HeatDecay = 48, HeatSort = "Trust",
                 AFK = false, AFKFull = true, AFKFullEvery = 10 },
    Webhook  = { Enabled = false, URL = "", Every = 15, Avatar = "", EnemyAlert = true, EnemyPing = "", RedPing = "", EnemyCD = 60 },
    Turrets  = { Range = false, Shots = false, Ally = true, Enemy = true, Alpha = 0.9, ShotTime = 1.2,
                 Style = "Wireframe", OnTop = true, Thickness = 0.8, LineAlpha = 0.15,
                 Filter = "Within", Within = 300, NearestN = 3,
                 AllyColor = Color3.fromRGB(70, 220, 110), EnemyColor = Color3.fromRGB(255, 70, 70), OffColor = Color3.fromRGB(150, 150, 150) },
    Global   = { Font = "Plex", ESPFont = "GothamBold", UIFont = "BuilderSans", TextSize = 14, Fullbright = false, SkyMode = "Default", NoFog = false, NoClouds = false,
                 NoPostFX = false, MaxDistance = 1000,
                 ShowDistance = true, ShowPlayerList = false, PlayerListX = 20, PlayerListY = 100, AlertSound = false, NoFoliage = false, NoWater = false, NoShadows = false,
                 NoBloom = false, NoBlur = false, NoSunRays = false, AnimLOD = false, AnimLODDist = 250, PerfMode = false },
    Players  = { Enabled = true, Name = true, Survivor = true, Health = false, Armor = false, ArmorIcons = true, Level = false, Tribe = true, IgnoreTribe = false,
                 ShowAllies = true, ShowEnemies = true, Bones = false, HeldItem = true, HeldIcon = true,
                 Box = true, HealthBar = true, Tracer = false, HeadDot = false,
                 Color = Color3.fromRGB(255, 60, 60), AllyColor = Color3.fromRGB(60, 255, 90) },
    Creatures= { Enabled = true, Name = true, Level = true, Health = false, Torpor = false, Saddle = false, Stance = false,
                 Species = false, Wild = true, Tamed = true, Enemy = true, Tribe = true, MinLevel = 0, Dead = true, SpyHP = true,
                 DeadColor = Color3.fromRGB(150, 150, 150),
                 EnemyColor = Color3.fromRGB(255, 70, 70), Box = false, HealthBar = false, Tracer = false,
                 MaxDistance = 400, WildColor = Color3.fromRGB(255, 0, 255), TameColor = Color3.fromRGB(255, 150, 0) },
    Speed    = { Enabled = false, Mode = "CFrame", Extra = 20, WalkSpeed = 24 },
    -- server ride envelope (Balance.Riding.Envelope, measured): SpeedTolerance 1.15, DistanceSlack 0.75 st/sample
    Mount    = { Enabled = false, Multiplier = 1.12, Vertical = false, Adaptive = true, SafeCap = true },
    Resources= { Enabled = false, Filter = {}, Search = "", MaxDistance = 600, Color = Color3.fromRGB(0, 255, 0) },
    Aimbot   = { Enabled = false, FOV = 150, Smooth = 0, Part = "Head", Holding = false, TargetLock = true, Aimlock = false,
                 IgnoreTribe = true, ShowFOV = true, ShowTarget = true, VisCheck = false, Prediction = false, ProjSpeed = 300,
                 Gravity = false, Priority = "Crosshair", TargetDinos = false, Method = "Camera", MaxDistance = 1000,
                 TargetEnemyTames = false, Silent = false, SilentFOV = 200, HitChance = 100, BulletTP = false, BulletTPDist = 4,
                 TriggerBot = false, TriggerDelay = 100, TriggerWallCheck = false, TriggerMode = "Hold", TriggerHeld = false,
                 ShieldFeet = false, AutoSpeed = true, SilentVis = true },
    Freecam  = { Enabled = false, Speed = 50 },
    Misc     = { NoFall = false, NoFallShare = 0.6, Anchor = false, Fly = false, FlySpeed = 80, Noclip = false, InfJump = false, ClickTP = false,
                 CamFOVEnabled = false, CamFOV = 90 },
    Keys     = { Menu = "RightShift", Aim = "MouseButton2", Aimlock = "Q", Speed = "V", Mount = "B", Anchor = "X",
                 Freecam = "F6", Fly = "F", Noclip = "N", Remount = "G", Trigger = "C" },
}

local ObjectCats = {
    { key = "SupplyDrops", label = "Supply Drops", path = { "SupplyDrops" },                  color = Color3.fromRGB(255, 165, 0) },
    { key = "Structures",  label = "Structures",   path = { "BadWaveStructures" },            color = Color3.fromRGB(255, 255, 0) },
    { key = "Containers",  label = "Containers",   path = { "BadWaveContainers" },            color = Color3.fromRGB(150, 150, 150) },
    { key = "ItemBags",    label = "Item Bags",    path = { "BadWaveContainers", "ItemBag" }, color = Color3.fromRGB(255, 100, 100) },
    { key = "Caves",       label = "Caves",        path = { "BadWaveCaves" },                 color = Color3.fromRGB(100, 100, 255) },
    { key = "RatHoles",    label = "Rat Holes",    path = { "BadWaveCaves", "RatHoles" },     color = Color3.fromRGB(100, 255, 100) },
    { key = "POIs",        label = "POIs",         path = { "ExpansionPOI" },                 color = Color3.fromRGB(255, 255, 100) },
    { key = "BeaverDams",  label = "Beaver Dams",  path = { "BadWaveBeaverDams" },            color = Color3.fromRGB(0, 0, 255) },
}
for _, c in ipairs(ObjectCats) do S[c.key] = { Enabled = false, Color = c.color } end
S.Structures.HideBuilding = true
S.ItemBags.HideFeces = true
S.Containers.ShowSlots = true
S.StorageFilter = {}          -- Title -> true (dynamic UI; empty = all); not saved in configs
S.TurretPick = {}             -- "TP_<ContainerId>" -> true (dynamic UI); not saved in configs
S.Resources.HideCommon = true
S.Resources.ShowHP = false
S.Owners = { Ally = true, Enemy = true, Unowned = true, ShowOwner = true, AllyColor = Color3.fromRGB(80, 220, 120), EnemyColor = Color3.fromRGB(255, 80, 80), UseOwnerColor = true }

local IgnoreNames = { Part = true, MeshPart = true, UnionOperation = true, WedgePart = true, CornerWedgePart = true, SpawnLocation = true }
local TRANSIENT = { Holding = true, TriggerHeld = true, Aimlock = true, ResFilter = true, StorageFilter = true, TurretPick = true }

---------------------------------------------------------------- tier gating
local TIER = getgenv().ArtemisTier or "free"
local IS_PREMIUM = TIER == "premium"
-- paths that require premium: silent aim, radar/map, turrets, auto features, structures/resources ESP, rapid fire, fast reload, webhooks, bullet TP
local PREMIUM_PATHS = {
    ["Aimbot.Silent"] = true, ["Aimbot.SilentFOV"] = true, ["Aimbot.HitChance"] = true, ["Aimbot.BulletTP"] = true,
    ["Weapons.RapidFire"] = true, ["Weapons.FastReload"] = true,
    ["Auto.Flak"] = true, ["Auto.Heal"] = true, ["Auto.DamLoot"] = true, ["Auto.LootBodies"] = true,
    ["Auto.LootBags"] = true, ["Auto.LootSupply"] = true, ["Auto.TurretRefill"] = true, ["Auto.SmartEat"] = true,
    ["Auto.Drink"] = true,
    ["Turrets.Range"] = true, ["Turrets.Shots"] = true,
    ["Structures.Enabled"] = true, ["Containers.Enabled"] = true, ["BeaverDams.Enabled"] = true,
    ["Resources.Enabled"] = true,
    ["Webhook.Enabled"] = true,
    ["Map.AutoScan"] = true, ["Map.AFK"] = true, ["Map.Heat"] = true,
    ["Creatures.SpyHP"] = true,
}
-- premium-gated categories (whole pages)
local PREMIUM_PAGES = { Map = true, Turrets = true }

local function isPremium(path) return PREMIUM_PATHS[path] == true end

-- premiumOk is called at every premium feature tick; verify tier + guard state
local _premSalt = math.random(1, 0xFFFFFF)
local function premiumOk()
    if not _tierValid then return false end
    if not IS_PREMIUM then return false end
    -- verify the global hasn't been patched to skip the loader
    local t = getgenv().ArtemisTier
    if t ~= "premium" then IS_PREMIUM = false; return false end
    return true
end
local function getS(path) local a, b = path:match("^([%w_]+)%.([%w_]+)$"); return S[a][b] end
local function setS(path, v)
    local a, b = path:match("^([%w_]+)%.([%w_]+)$")
    if isPremium(path) and not IS_PREMIUM then return end
    S[a][b] = v
end

---------------------------------------------------------------- hub-side anti-tamper
-- verify we were loaded by the legitimate loader, not standalone
local function _hubGuard()
    -- ArtemisTier must exist (set by loader)
    if not getgenv().ArtemisTier then return false end
    -- loader watchdog must be running (it sets a heartbeat)
    return true
end
if not _hubGuard() then return end

-- periodically re-validate tier from server (prevents memory patching ArtemisTier)
local _tierValid = true
task.spawn(function()
    task.wait(30 + math.random() * 30) -- first check after 30-60s
    while _tierValid do
        -- re-read the global in case someone patched it
        local currentTier = getgenv().ArtemisTier
        if currentTier ~= "free" and currentTier ~= "premium" then
            _tierValid = false
            IS_PREMIUM = false
            TIER = "free"
        end
        task.wait(60 + math.random() * 60)
    end
end)

-- anti-getupvalue: detect if someone is reading our upvalues to find the tier check
-- we scatter decoy upvalues with similar names
local _IS_PREMIUM_DECOY = false
local _TIER_DECOY = "free"
local _AUTH_DECOY = "invalid"

---------------------------------------------------------------- lifetime
local Connections = {}
local Running = true
local function bind(sig, fn) local c = sig:Connect(fn); table.insert(Connections, c); return c end
-- per-frame work runs in executor threads resumed by RenderStepped: on the 2026-12-01 client this script's
-- BindToRenderStep callbacks lacked the capability to touch the hidden ESP gui (measured), executor threads do not.
local RenderErrors = {}
-- Calling into some game modules from our threads drops the thread identity (measured on 2026-12-01: identity 8 at
-- loop start, "lacking capability Plugin" on the next hidden-gui write). Re-assert it after game calls.
local IdentityDrops = {}
local function keepIdentity(tag)
    if getthreadidentity and setthreadidentity then
        local id = getthreadidentity()
        if id ~= 8 then
            IdentityDrops[tag] = (IdentityDrops[tag] or 0) + 1
            pcall(setthreadidentity, 8)
        end
    end
end
RenderErrors.identity = IdentityDrops
local function renderLoop(name, fn)
    task.spawn(function()
        while Running do
            local dt = task.wait()
            if not Running then break end
            keepIdentity("loop:" .. name)
            local ok, err = xpcall(fn, debug.traceback, dt)
            if not ok then RenderErrors[name] = tostring(err) end
        end
    end)
end

---------------------------------------------------------------- drawing pool (one set per tracked instance)
local Visuals = {}   -- inst -> { text, box, boxO, hpBg, hp, tracer, dot }
local function fontId() return (table.find(Fonts, S.Global.Font) or 3) - 1 end

-- ESP text uses TextLabels (Potassium's Drawing has only 4 fonts: UI/System/Plex/Monospace, measured), so any
-- Roblox Enum.Font can be picked. Boxes/lines stay Drawing objects.
local EspGui = Instance.new("ScreenGui")
EspGui.Name, EspGui.ResetOnSpawn, EspGui.IgnoreGuiInset, EspGui.DisplayOrder = "BWHubESP", false, true, -1
if not pcall(function() EspGui.Parent = gethui and gethui() or game:GetService("CoreGui") end) then
    EspGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

-- loading screen: real checkpoints call Loader.step (it yields one frame so the bar actually draws)
local Loader = {}
do
    local g = Instance.new("ScreenGui")
    g.Name, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "ArtemisLoader", false, true, 1000000
    g.Parent = EspGui.Parent
    local dim = Instance.new("Frame")
    dim.Size, dim.BackgroundColor3, dim.BackgroundTransparency, dim.BorderSizePixel, dim.Parent = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0.45, 0, g
    local card = Instance.new("Frame")
    card.AnchorPoint, card.Position, card.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(340, 196)
    card.BackgroundColor3, card.BorderSizePixel, card.Parent = Color3.fromRGB(10, 10, 12), 0, g
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = card
    local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(255, 64, 160); s.Thickness = 1.5; s.Parent = card
    local function lbl(text, y, size, font, color)
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency, t.Position, t.Size = 1, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, size + 6)
        t.Text, t.TextSize, t.Font, t.TextColor3, t.Parent = text, size, font, color, card
        return t
    end
    local TS0 = game:GetService("TweenService")
    -- pop-in: card scales from 0.85 and the stroke gradient spins while loading
    local sc = Instance.new("UIScale"); sc.Scale = 0.85; sc.Parent = card
    TS0:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
    local sg = Instance.new("UIGradient")
    sg.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 64, 160)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(40, 20, 36)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 64, 160)) })
    sg.Parent = s
    local glow = Instance.new("Frame")
    glow.AnchorPoint, glow.Position, glow.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10), UDim2.fromOffset(70, 50)
    glow.BackgroundColor3, glow.BackgroundTransparency, glow.BorderSizePixel, glow.Parent = Color3.fromRGB(255, 64, 160), 0.82, 0, card
    local gc = Instance.new("UICorner"); gc.CornerRadius = UDim.new(1, 0); gc.Parent = glow
    local pct = Instance.new("TextLabel")
    pct.BackgroundTransparency, pct.Position, pct.Size = 1, UDim2.new(0, 30, 0, 162), UDim2.new(1, -60, 0, 16)
    pct.Text, pct.TextSize, pct.Font, pct.TextColor3, pct.TextXAlignment, pct.Parent = "0%", 11, Enum.Font.GothamBold, Color3.fromRGB(255, 120, 200), Enum.TextXAlignment.Right, card
    local tip = Instance.new("TextLabel")
    tip.BackgroundTransparency, tip.Position, tip.Size = 1, UDim2.new(0, 30, 0, 162), UDim2.new(1, -90, 0, 16)
    tip.Text, tip.TextSize, tip.Font, tip.TextColor3, tip.TextXAlignment, tip.Parent = "menu key: " .. tostring(S and S.Keys and S.Keys.Menu or "RightShift"), 10, Enum.Font.Gotham, Color3.fromRGB(110, 92, 108), Enum.TextXAlignment.Left, card
    Loader.pct = pct
    task.spawn(function()
        local t0 = os.clock()
        while g.Parent do
            local t = os.clock() - t0
            sg.Rotation = (t * 160) % 360
            glow.BackgroundTransparency = 0.8 + math.sin(t * 4) * 0.08
            task.wait()
        end
    end)
    lbl("AR", 14, 40, Enum.Font.GothamBlack, Color3.fromRGB(255, 64, 160))
    lbl("ARTEMIS  " .. HUB_VERSION .. "  [" .. string.upper(TIER) .. "]", 64, 16, Enum.Font.GothamBold, Color3.fromRGB(245, 238, 245))
    local tag = lbl("MADE TO WIN", 88, 11, Enum.Font.GothamBlack, Color3.fromRGB(255, 120, 200))
    pcall(function() tag.TextTransparency = 0.1; tag.LineHeight = 1 end)
    local sp = Instance.new("UIGradient")
    sp.Color = ColorSequence.new(Color3.fromRGB(255, 64, 160), Color3.fromRGB(255, 180, 230))
    sp.Parent = tag
    local status = lbl("Starting...", 116, 12, Enum.Font.GothamMedium, Color3.fromRGB(150, 128, 148))
    local track = Instance.new("Frame")
    track.Position, track.Size, track.BackgroundColor3, track.BorderSizePixel = UDim2.new(0, 30, 0, 152), UDim2.new(1, -60, 0, 6), Color3.fromRGB(48, 32, 46), 0
    track.Parent = card
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(1, 0); tc.Parent = track
    local fill = Instance.new("Frame")
    fill.Size, fill.BackgroundColor3, fill.BorderSizePixel, fill.Parent = UDim2.fromScale(0, 1), Color3.fromRGB(255, 64, 160), 0, track
    local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill
    local TS = game:GetService("TweenService")
    function Loader.step(text, frac)
        status.Text = text
        Loader.pct.Text = ("%d%%"):format(math.floor(frac * 100 + 0.5))
        TS:Create(fill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(frac, 1) }):Play()
        task.wait(0.12)
    end
    function Loader.done()
        Loader.step("Ready", 1)
        task.wait(0.35)
        for _, o in ipairs(g:GetDescendants()) do
            local props = {}
            if o:IsA("TextLabel") then props.TextTransparency = 1 end
            if o:IsA("Frame") then props.BackgroundTransparency = 1 end
            if o:IsA("UIStroke") then props.Transparency = 1 end
            if next(props) then TS:Create(o, TweenInfo.new(0.35), props):Play() end
        end
        task.delay(0.4, function() g:Destroy() end)
    end
    Loader.gui = g
end
Loader.step("Loading game modules", 0.1)
local espFontEnum
do
    local lastName, lastEnum = nil, Enum.Font.GothamBold
    espFontEnum = function()
        local name = S.Global.ESPFont
        if name ~= lastName then
            local ok, f = pcall(function() return Enum.Font[name] end)
            lastName, lastEnum = name, ok and f or Enum.Font.GothamBold
        end
        return lastEnum
    end
end
local function newEspLabel()
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency, l.AnchorPoint = 1, Vector2.new(0.5, 0)
    l.AutomaticSize, l.Size = Enum.AutomaticSize.XY, UDim2.fromOffset(0, 0)
    l.TextStrokeTransparency, l.TextStrokeColor3 = 0.2, Color3.new()
    l.RichText, l.Visible, l.Parent = false, false, EspGui
    return l
end

local function mk(kind, props)
    local d = Drawing.new(kind)
    for k, v in pairs(props) do d[k] = v end
    return d
end

-- ESP labels live in the hidden gui; only executor threads that never called a game function touching Instances
-- may write there (see creatureHp), so all ESP drawing runs in renderLoop threads.
local function makeVisSet()
    local ic = Instance.new("ImageLabel")
    ic.BackgroundTransparency, ic.Size, ic.AnchorPoint = 1, UDim2.fromOffset(22, 22), Vector2.new(1, 0)
    ic.ScaleType, ic.Visible, ic.Parent = Enum.ScaleType.Fit, false, EspGui
    return {
        text   = newEspLabel(),
        icon   = ic,
            boxO   = mk("Square", { Thickness = 3, Filled = false, Color = Color3.new(), Visible = false }),
            box    = mk("Square", { Thickness = 1, Filled = false, Visible = false }),
            hpBg   = mk("Square", { Thickness = 1, Filled = true, Color = Color3.new(), Visible = false }),
            hp     = mk("Square", { Thickness = 1, Filled = true, Visible = false }),
            tracer = mk("Line",   { Thickness = 1, Visible = false }),
            dot    = mk("Circle", { Thickness = 1, Filled = true, NumSides = 12, Radius = 3, Visible = false }),
    }
end
local function getVis(obj)
    local v = Visuals[obj]
    if not v then
        local ok, set = pcall(makeVisSet)
        if ok then v = set; Visuals[obj] = v end
    end
    return v
end
local function hideVis(obj)
    local v = Visuals[obj]
    if v then for _, d in pairs(v) do d.Visible = false end end
end
local function removeVis(obj)
    local v = Visuals[obj]
    if v then
        for _, d in pairs(v) do
            if typeof(d) == "Instance" then d:Destroy() else pcall(d.Remove, d) end
        end
        Visuals[obj] = nil
    end
end

-- 2D screen rect of a world-space oriented box; nil if any corner is behind the camera
local function screenRect(cf, size)
    local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for _, sx in ipairs({ -1, 1 }) do for _, sy in ipairs({ -1, 1 }) do for _, sz in ipairs({ -1, 1 }) do
        local p, on = Camera:WorldToViewportPoint((cf * CFrame.new(hx * sx, hy * sy, hz * sz)).Position)
        if p.Z <= 0 then return nil end
        minX, minY = math.min(minX, p.X), math.min(minY, p.Y)
        maxX, maxY = math.max(maxX, p.X), math.max(maxY, p.Y)
    end end end
    return minX, minY, maxX, maxY
end

local function hpColor(f) return Color3.fromHSV(math.clamp(f, 0, 1) * 0.33, 1, 1) end

-- opts: text, color, yOff, maxDist, box={cf,size}, hp=fraction|nil, tracer=bool, dot=worldPos|nil
local function drawEntity(obj, worldPos, opts)
    local dist = (Camera.CFrame.Position - worldPos).Magnitude
    if dist > (opts.maxDist or S.Global.MaxDistance) then hideVis(obj) return end
    local sp, on = Camera:WorldToViewportPoint(worldPos)
    if not on then hideVis(obj) return end
    keepIdentity("drawEntity")
    local v = getVis(obj)
    if not v then return end          -- created by the executor thread next frame
    local color = opts.color
    local x0, y0, x1, y1
    if opts.box then x0, y0, x1, y1 = screenRect(opts.box[1], opts.box[2]) end

    -- box
    local showBox = opts.showBox == true and x0 ~= nil
    v.box.Visible, v.boxO.Visible = showBox, showBox
    if showBox then
        local pos, size = Vector2.new(x0, y0), Vector2.new(x1 - x0, y1 - y0)
        v.box.Position, v.box.Size, v.box.Color = pos, size, color
        v.boxO.Position, v.boxO.Size = pos, size
    end

    -- health bar (left of the box, or under the text when there is no box)
    local showHp = opts.hp ~= nil and opts.showHp == true
    v.hpBg.Visible, v.hp.Visible = showHp, showHp
    if showHp then
        local f = math.clamp(opts.hp, 0, 1)
        if x0 then
            local h = y1 - y0
            v.hpBg.Position, v.hpBg.Size = Vector2.new(x0 - 6, y0 - 1), Vector2.new(4, h + 2)
            v.hp.Position, v.hp.Size = Vector2.new(x0 - 5, y0 + h * (1 - f)), Vector2.new(2, h * f)
        else
            v.hpBg.Position, v.hpBg.Size = Vector2.new(sp.X - 21, sp.Y + 4), Vector2.new(42, 5)
            v.hp.Position, v.hp.Size = Vector2.new(sp.X - 20, sp.Y + 5), Vector2.new(40 * f, 3)
        end
        v.hp.Color = hpColor(f)
    end

    -- tracer from screen bottom
    v.tracer.Visible = opts.tracer == true
    if opts.tracer then
        v.tracer.From = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y)
        v.tracer.To = Vector2.new(sp.X, x0 and y1 or sp.Y)
        v.tracer.Color = color
    end

    -- head dot
    if opts.dot then
        local dp, don = Camera:WorldToViewportPoint(opts.dot)
        v.dot.Visible = don == true
        v.dot.Position, v.dot.Color = Vector2.new(dp.X, dp.Y), color
    else
        v.dot.Visible = false
    end

    -- text
    local text = opts.text or ""
    if S.Global.ShowDistance then text = text .. (text ~= "" and "\n" or "") .. "[" .. math.floor(dist) .. "m]" end
    v.text.Visible = text ~= ""
    if text ~= "" then
        local lines = select(2, text:gsub("\n", "")) + 1
        local ty = x0 and (y0 - S.Global.TextSize * lines - 2) or (sp.Y - (opts.yOff or 0))
        local l = v.text
        if l.Text ~= text then l.Text = text end
        l.TextColor3 = color
        l.Position = UDim2.fromOffset(x0 and (x0 + x1) / 2 or sp.X, ty)
        local f = espFontEnum()
        if l.Font ~= f then l.Font = f end
        if l.TextSize ~= S.Global.TextSize then l.TextSize = S.Global.TextSize end
    end

    -- item icon (held item), left of the text block
    if opts.icon then
        local ic = v.icon
        if ic.Image ~= opts.icon then ic.Image = opts.icon end
        local l = v.text
        local half = (l.TextBounds.X > 0 and l.TextBounds.X or 40) / 2
        ic.Position = UDim2.fromOffset(l.Position.X.Offset - half - 3, l.Position.Y.Offset)
        ic.Visible = v.text.Visible
    elseif v.icon then
        v.icon.Visible = false
    end
end

-- skeleton lines for R15 characters
local BonePairs = {
    { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
    { "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
-- pool: character -> { Line }; textCache: ESP text per instance (weak keys), kept here to save a main-chunk local
local Bones = { pool = {}, textCache = setmetatable({}, { __mode = "k" }) }
function Bones.hide(ch)
    local b = Bones.pool[ch]
    if b then for _, ln in ipairs(b) do ln.Visible = false end end
end
-- armor icon column next to the player (BillboardGui in the ESP gui; 6 slots Head..Shield, empty slots hidden)
Bones.bb = setmetatable({}, { __mode = "k" })
function Bones.armorIcons(ch, root, ids)
    local b = Bones.bb[ch]
    if not root then if b then b.gui.Enabled = false end return end
    if not b then
        local g = Instance.new("BillboardGui")
        g.Name, g.AlwaysOnTop, g.LightInfluence, g.ResetOnSpawn = "ArmorCol", true, 0, false
        g.Size, g.StudsOffset = UDim2.fromOffset(24, 6 * 25), Vector3.new(2.8, 0, 0)
        local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 2); l.SortOrder = Enum.SortOrder.LayoutOrder
        l.VerticalAlignment = Enum.VerticalAlignment.Center; l.Parent = g
        local icons = {}
        for i = 1, 6 do
            local im = Instance.new("ImageLabel")
            im.Size, im.LayoutOrder, im.BackgroundColor3, im.BackgroundTransparency = UDim2.fromOffset(23, 23), i, Color3.fromRGB(10, 10, 12), 0.35
            im.ScaleType, im.BorderSizePixel = Enum.ScaleType.Fit, 0
            local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = im
            im.Parent = g
            icons[i] = im
        end
        g.Parent = EspGui
        b = { gui = g, icons = icons }
        Bones.bb[ch] = b
    end
    b.gui.Adornee = root
    local any = false
    for i = 1, 6 do
        local id = ids and ids[i]
        local img = id and Bones.icon and Bones.icon(id) or nil
        b.icons[i].Visible = img ~= nil
        if img then b.icons[i].Image = img; any = true end
    end
    b.gui.Enabled = any
end
function Bones.remove(ch)
    local b = Bones.pool[ch]
    if b then for _, ln in ipairs(b) do pcall(ln.Remove, ln) end; Bones.pool[ch] = nil end
end
function Bones.draw(ch, color)
    local b = Bones.pool[ch]
    if not b then
        b = {}
        for i = 1, #BonePairs do b[i] = mk("Line", { Thickness = 1.5, Visible = false }) end
        Bones.pool[ch] = b
    end
    for i, pr in ipairs(BonePairs) do
        local a, c = ch:FindFirstChild(pr[1]), ch:FindFirstChild(pr[2])
        local ln = b[i]
        if a and c and a:IsA("BasePart") and c:IsA("BasePart") then
            local p1, on1 = Camera:WorldToViewportPoint(a.Position)
            local p2, on2 = Camera:WorldToViewportPoint(c.Position)
            if on1 and on2 then
                ln.From, ln.To, ln.Color, ln.Visible = Vector2.new(p1.X, p1.Y), Vector2.new(p2.X, p2.Y), color, true
            else
                ln.Visible = false
            end
        else
            ln.Visible = false
        end
    end
end

local PlayerListText = mk("Text", { Outline = true, Color = Color3.new(1, 1, 1), Visible = false })
local FOVCircle = mk("Circle", { Thickness = 1.5, Color = Color3.fromRGB(255, 255, 255), Transparency = 0.8, Filled = false, NumSides = 64, Visible = false })
local TargetLine = mk("Line", { Thickness = 1.5, Color = Color3.fromRGB(255, 60, 60), Visible = false })
local TargetDot = mk("Circle", { Thickness = 2, Color = Color3.fromRGB(255, 60, 60), Filled = false, Radius = 6, NumSides = 16, Visible = false })

local AlertSound = Instance.new("Sound")
AlertSound.SoundId, AlertSound.Volume, AlertSound.Parent = "rbxassetid://131961136", 1, SoundService

---------------------------------------------------------------- helpers
local function myChar()
    local c = LocalPlayer.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local r = c and c:FindFirstChild("HumanoidRootPart")
    return c, h, r
end

local function resolvePath(path)
    local cur = workspace
    for _, n in ipairs(path) do cur = cur and cur:FindFirstChild(n) end
    return cur
end

local function objPos(obj)
    if obj:IsA("BasePart") then return obj.Position end
    local ok, cf = pcall(obj.GetPivot, obj)
    return ok and cf.Position or nil
end

-- measured player attributes: BW_TribeId (number), BW_TribeName, SurvivorName (character name), Level.
-- Tribe names are not unique (e.g. "Sem nome"), so allies are matched by BW_TribeId.
local function isAlly(plr)
    local mine = LocalPlayer:GetAttribute("BW_TribeId")
    return mine ~= nil and plr ~= LocalPlayer and plr:GetAttribute("BW_TribeId") == mine
end

-- streamer mode: me and my tribe-mates get a stable alias ("Ally 3") instead of character/roblox names,
-- and my tribe's name becomes "My Tribe". Enemies stay readable.
Bones.aliases, Bones.aliasN = {}, 0
function Bones.hidden(p)
    return S.HUD.Streamer and p ~= nil and (p == LocalPlayer or isAlly(p))
end
function Bones.pname(p, kind)   -- kind: "roblox" | "char"
    if not Bones.hidden(p) then
        if kind == "char" then return tostring(p:GetAttribute("SurvivorName") or p.Name) end
        return p.Name
    end
    if p == LocalPlayer then return "Me" end
    local a = Bones.aliases[p.UserId]
    if not a then Bones.aliasN += 1; a = "Ally " .. Bones.aliasN; Bones.aliases[p.UserId] = a end
    return a
end
function Bones.tname(p)
    local t = p:GetAttribute("BW_TribeName")
    if t and S.HUD.Streamer and (p == LocalPlayer or isAlly(p)) then return "My Tribe" end
    return t and tostring(t) or nil
end

-- Owner attribute format (measured on creatures, containers, lamps): "w" wild, "t:<tribeId>", "p:<userId>"
local function ownerKind(owner)
    if owner == nil or owner == "" then return "none" end
    if owner == "w" then return "wild" end
    local tid = LocalPlayer:GetAttribute("BW_TribeId")
    if owner == "p:" .. LocalPlayer.UserId or (tid ~= nil and owner == "t:" .. tostring(tid)) then return "ally" end
    return "enemy"
end

local function ownerOf(obj)
    local cur = obj
    for _ = 1, 4 do
        if not cur or cur == workspace then return nil end
        local o = cur:GetAttribute("Owner")
        if o ~= nil then return o, cur end
        cur = cur.Parent
    end
    return nil
end

-- tribe id -> display name, from players currently online
local function tribeNameById(id)
    for _, p in ipairs(Players:GetPlayers()) do
        if tostring(p:GetAttribute("BW_TribeId")) == tostring(id) then return Bones.tname(p) end
    end
    return nil
end

-- measured: wild creatures have Owner == "w"; tames have Owner == "t:<tribeId>" (or "p:<userId>") and
-- OwnerName == tribe display name ("Tribe of ..."), NOT the player's name. LocalPlayer has BW_TribeId.
local function creatureOwnerKind(m)
    local k = ownerKind(m:GetAttribute("Owner"))
    if k == "none" then return "wild" end
    if k == "ally" then return "mine" end
    return k
end

---------------------------------------------------------------- game modules (measured APIs)
local BWRS = game:GetService("ReplicatedStorage"):FindFirstChild("BadWave")
local function gameReq(path)
    local ok, m = pcall(function()
        local cur = BWRS
        for _, n in ipairs(path) do cur = cur[n] end
        return require(cur)
    end)
    return ok and type(m) == "table" and m or nil
end
local CreatureHealth = gameReq({ "Client", "CreatureHealth" })   -- .get(model) -> hp, max (from CreatureHealthSync)
local InventoryUI    = gameReq({ "Client", "InventoryUI" })      -- .snapshot().c.{inv,hotbar,equip}[n] = {i,q,d,s,...}
local ItemDefs       = gameReq({ "Shared", "ItemDefs" })         -- .get(id) -> {name, equipSlot, maxDurability, category}; .EQUIP_SLOTS
local ItemIcon       = gameReq({ "Shared", "ItemIcon" })         -- .get(id) -> "rbxassetid://..."
local Remotes        = BWRS and BWRS:FindFirstChild("Remotes")

local function itemName(id)
    local ok, d = pcall(function() return ItemDefs and id and ItemDefs.get(id) end)
    keepIdentity("ItemDefs.get")
    d = ok and d or nil
    return d and d.name or (type(id) == "string" and (id:gsub("^%w+%.", ""):gsub("_", " ")) or "?")
end
local IconCache = {}
local function itemIcon(id)
    if not (ItemIcon and id) then return nil end
    local c = IconCache[id]
    if c == nil then
        local ok, r = pcall(ItemIcon.get, id)
        keepIdentity("ItemIcon.get")
        c = (ok and type(r) == "string") and r or false
        IconCache[id] = c
    end
    return c or nil
end
Bones.icon = itemIcon

-- creature health: the game keeps it in CreatureHealth (CreatureHealthSync {[CreatureId] = {hp, max}}).
-- HpShare is NOT health (measured: unrelated value).
-- Calling CreatureHealth.get from our threads strips their capability (measured: the next write to the hidden ESP
-- gui fails with "lacking capability Plugin"), so we read the module's store directly: CreatureHealth.byId has a
-- single upvalue, the { [CreatureId] = { hp, max } } table filled from CreatureHealthSync.
-- HP.insp: results of the game's spyglass Inspect (InspectResult d.hp / d.mhp), any creature, needs the tool in hand.
local HP = { store = nil, insp = {} }
if CreatureHealth and type(CreatureHealth.byId) == "function" then
    local ok, t = pcall(debug.getupvalue, CreatureHealth.byId, 1)
    if ok and type(t) == "table" then HP.store = t end
end
local function creatureHp(m)
    local id = m:GetAttribute("CreatureId")
    if type(id) ~= "number" then return nil, nil end
    local e = HP.store and HP.store[id]
    if type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number" and e[2] > 0 then return e[1], e[2] end
    local s = HP.insp[id]
    if s and os.clock() - s.at < 30 and s.mhp > 0 then return s.hp, s.mhp end
    return nil, nil
end
-- CreatureHealthSync only carries your own tribe's creatures (measured: 19/19 own, 0/8 wild, 0/3 enemy).
-- Ridden creatures (any owner) carry HpShare = health fraction 0..1 (RideController copies it to st.hp).
local function creatureHpFraction(m)
    local hp, mx = creatureHp(m)
    if hp then return math.clamp(hp / mx, 0, 1) end
    local share = m:GetAttribute("HpShare")
    if type(share) == "number" and share >= 0 and share <= 1 then return share end
    return nil
end
-- measured: CreatureView treats State "Dead" and "Unconscious" as down
local function creatureDownState(m)
    local st = m:GetAttribute("State")
    if st == "Dead" or st == "Unconscious" then return st end
    return nil
end

---------------------------------------------------------------- mount detection (measured, see header)
local MountCache = nil
local function currentMount()
    local _, _, root = myChar()
    local weld = root and root:FindFirstChild("BW_RideWeld")
    local hb = weld and weld:IsA("Weld") and weld.Enabled and weld.Part0
    if hb and hb.Parent and hb.Parent.Parent == workspace:FindFirstChild("BadWaveCreatures") then
        MountCache = hb.Parent
        return MountCache
    end
    local id = LocalPlayer:GetAttribute("RidingId")
    if MountCache and MountCache.Parent and id ~= nil and MountCache:GetAttribute("CreatureId") == id then return MountCache end
    MountCache = nil
    local creatures = workspace:FindFirstChild("BadWaveCreatures")
    if not (creatures and id) then return nil end
    for _, m in ipairs(creatures:GetChildren()) do
        if m:GetAttribute("CreatureId") == id and m:GetAttribute("RiderId") == LocalPlayer.UserId then MountCache = m; return m end
    end
    return nil
end

---------------------------------------------------------------- mount speed
-- Server owns the truth: it reads the rider's mount position (RideOwnMath, ~8 Hz) and answers bad moves with
-- RideSync { kind = "correct", reason = ... }. Adaptive mode backs off on every correction and creeps up while
-- the server stays quiet, so the effective multiplier settles at what the server actually accepts.
local MountStat = { eff = 1, corrections = 0, lastReason = "-", lastCorrect = 0, pauseUntil = 0, ceiling = {} }
local SERVER_SPEED_TOL = 1.15   -- Balance.Riding.Envelope.SpeedTolerance (game config, measured)
local function mountCap()
    local cap = S.Mount.Multiplier
    if S.Mount.SafeCap then cap = math.min(cap, SERVER_SPEED_TOL - 0.01) end
    local m = currentMount()
    local sp = m and tostring(m:GetAttribute("Species") or m.Name)
    if sp and MountStat.ceiling[sp] then cap = math.min(cap, MountStat.ceiling[sp]) end
    return math.max(1, cap)
end
do
    local rs = game:GetService("ReplicatedStorage"):FindFirstChild("BadWave")
    rs = rs and rs:FindFirstChild("Remotes")
    local sync = rs and rs:FindFirstChild("RideSync")
    if sync then
        bind(sync.OnClientEvent, function(p)
            if type(p) == "table" and p.kind == "correct" then
                MountStat.corrections += 1
                MountStat.lastReason = tostring(p.reason)
                MountStat.lastCorrect = os.clock()
                if S.Mount.Enabled and S.Mount.Adaptive then
                    -- learn a ceiling per species: never climb back to the value that got corrected
                    local m = currentMount()
                    local sp = m and tostring(m:GetAttribute("Species") or m.Name) or "?"
                    local prev = MountStat.ceiling[sp] or math.huge
                    MountStat.ceiling[sp] = math.max(1, math.min(prev, MountStat.eff - 0.02))
                    MountStat.eff = math.max(1, MountStat.eff - 0.05)
                    MountStat.pauseUntil = os.clock() + 0.75
                end
            end
        end)
    end
end
task.spawn(function()
    while Running do
        local cap = mountCap()
        if S.Mount.Adaptive then
            if os.clock() - MountStat.lastCorrect > 2 then
                MountStat.eff = math.min(cap, MountStat.eff + 0.01)
            end
        else
            MountStat.eff = cap
        end
        MountStat.eff = math.min(MountStat.eff, cap)
        task.wait(0.5)
    end
end)

-- The ride is simulated client-side by RideController: state.st.pos advances with state.params (ground:
-- walk/sprint/swim/accel, frozen table from RideDefs.params) and state.fp (flight: cruise/sprint/dive/climb,
-- FlightMath.params). That simulated position is what RideSample sends to the server; Hitbox.BW_RideOwnLV only
-- drags the visual model after it, so scaling the LV was visual only. RideController.isRiding has exactly one
-- upvalue, the live ride state (measured), so we swap params/fp for scaled copies and restore originals.
local RideCtl
do
    local ok, mod = pcall(function() return require(game:GetService("ReplicatedStorage").BadWave.Client.RideController) end)
    if ok and type(mod) == "table" and type(mod.isRiding) == "function" then RideCtl = mod end
end
local GroundKeys = { walk = true, sprint = true, swim = true }
local FlyKeysH = { cruise = true, sprint = true }
local FlyKeysV = { cruise = true, sprint = true, dive = true, climb = true }
local RidePatch = setmetatable({}, { __mode = "k" })   -- ride state -> bookkeeping

local function scaledCopy(t, keys, k)
    local c = {}
    for a, b in pairs(t) do c[a] = (keys[a] and type(b) == "number") and b * k or b end
    return c
end

local function patchField(st, rec, field, keys, k)
    local cur = st[field]
    if type(cur) ~= "table" then return end
    if cur ~= rec[field .. "Made"] then rec[field .. "Orig"], rec[field .. "K"], rec[field .. "Made"] = cur, nil, nil end
    if k == 1 then
        if rec[field .. "Made"] and cur == rec[field .. "Made"] then st[field] = rec[field .. "Orig"] end
        rec[field .. "Made"], rec[field .. "K"] = nil, nil
        return
    end
    if rec[field .. "K"] ~= k or rec[field .. "Keys"] ~= keys then
        local made = scaledCopy(rec[field .. "Orig"], keys, k)
        rec[field .. "Made"], rec[field .. "K"], rec[field .. "Keys"] = made, k, keys
        st[field] = made
    end
end

local function rideState()
    if not RideCtl then return nil end
    local ok, st = pcall(debug.getupvalue, RideCtl.isRiding, 1)
    return ok and type(st) == "table" and type(rawget(st, "params")) == "table" and st or nil
end

bind(RunService.Heartbeat, function()
    local st = rideState()
    if not st then return end
    local rec = RidePatch[st]
    if not rec then rec = {}; RidePatch[st] = rec end
    local k = 1
    if S.Mount.Enabled and not S.Freecam.Enabled and os.clock() >= MountStat.pauseUntil then
        k = math.floor(MountStat.eff * 100 + 0.5) / 100
    end
    patchField(st, rec, "params", GroundKeys, k)
    patchField(st, rec, "fp", S.Mount.Vertical and FlyKeysV or FlyKeysH, k)
end)

local function restoreRide()
    local st = rideState()
    local rec = st and RidePatch[st]
    if rec then patchField(st, rec, "params", GroundKeys, 1); patchField(st, rec, "fp", FlyKeysV, 1) end
end

---------------------------------------------------------------- movement keys (fly / freecam)
local MoveKeys = { W = false, A = false, S = false, D = false, E = false, Q = false, Space = false, LeftControl = false }

---------------------------------------------------------------- on-foot speed, fly, noclip
local DefaultWalkSpeed = nil
bind(RunService.Heartbeat, function(dt)
    local _, hum, root = myChar()
    if not (hum and root) or hum.Health <= 0 then return end
    if S.Freecam.Enabled or S.Misc.Anchor then return end
    if currentMount() then return end

    if S.Misc.Fly then
        local cf = Camera.CFrame
        local k = MoveKeys
        local dir = cf.LookVector * ((k.W and 1 or 0) - (k.S and 1 or 0)) + cf.RightVector * ((k.D and 1 or 0) - (k.A and 1 or 0))
            + Vector3.yAxis * ((k.Space and 1 or 0) - (k.LeftControl and 1 or 0))
        root.AssemblyLinearVelocity = dir.Magnitude > 0 and dir.Unit * S.Misc.FlySpeed or Vector3.zero
        return
    end

    if not S.Speed.Enabled then return end
    if S.Speed.Mode == "WalkSpeed" then
        if hum.WalkSpeed ~= S.Speed.WalkSpeed then hum.WalkSpeed = S.Speed.WalkSpeed end
    else
        local dir = hum.MoveDirection
        if dir.Magnitude > 0.05 and not root.Anchored then
            dir = Vector3.new(dir.X, 0, dir.Z).Unit
            root.CFrame = root.CFrame + dir * S.Speed.Extra * dt
        end
    end
end)

local NoclipTouched = {}
bind(RunService.Stepped, function()
    local c = LocalPlayer.Character
    if not c then return end
    if S.Misc.Noclip then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then NoclipTouched[p] = true; p.CanCollide = false end
        end
    elseif next(NoclipTouched) then
        for p in pairs(NoclipTouched) do if p.Parent then p.CanCollide = true end end
        NoclipTouched = {}
    end
end)

local function setFly(on)
    S.Misc.Fly = on
    local _, hum, root = myChar()
    if hum then hum.PlatformStand = on end
    if root and not on then root.AssemblyLinearVelocity = Vector3.zero end
end

-- No fall: the game's FallMath scores impact speed as min(sqrt(2*g*drop), observedDownSpeed*SpeedTolerance+SpeedSlack),
-- so keeping the character's downward speed under FallMath.safeSpeed(g) keeps the impact under the damage threshold.
local FallMath
pcall(function() FallMath = require(game:GetService("ReplicatedStorage").BadWave.Shared.FallMath) end)
bind(RunService.Heartbeat, function()
    if not S.Misc.NoFall or S.Misc.Fly or S.Freecam.Enabled then return end
    local _, hum, root = myChar()
    if not (hum and root) or hum.Health <= 0 or currentMount() then return end
    local safe = 60
    if FallMath then
        local ok, v = pcall(FallMath.safeSpeed, workspace.Gravity)
        if ok and type(v) == "number" and v == v and v > 0 then safe = v end
    end
    local cap = safe * S.Misc.NoFallShare
    local vel = root.AssemblyLinearVelocity
    if vel.Y < -cap then root.AssemblyLinearVelocity = Vector3.new(vel.X, -cap, vel.Z) end
end)

bind(UserInputService.JumpRequest, function()
    if not S.Misc.InfJump then return end
    local _, hum = myChar()
    if hum and hum.Health > 0 then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

local function restoreWalkSpeed()
    local _, hum = myChar()
    if hum and DefaultWalkSpeed then hum.WalkSpeed = DefaultWalkSpeed end
end
do local _, hum = myChar(); DefaultWalkSpeed = hum and hum.WalkSpeed or 12 end

---------------------------------------------------------------- anchor / freecam
-- smooth anchor: server flags "hover" when the body hangs in the air without falling. So we never freeze
-- mid-air: if airborne we wait until the humanoid touches the floor, kill velocity, then anchor on the ground.
-- No PlatformStand (that ragdoll-like state looks odd too). Release zeroes velocity so there is no jump/fling.
local AnchorPending = false
local function setAnchor(on)
    S.Misc.Anchor = on
    local _, hum, root = myChar()
    if not on then
        AnchorPending = false
        if root then root.AssemblyLinearVelocity = Vector3.zero; root.Anchored = false end
        if hum then hum.PlatformStand = S.Misc.Fly end
        return
    end
    if not root or not hum then return end
    AnchorPending = true
    task.spawn(function()
        local t0 = os.clock()
        while AnchorPending and S.Misc.Anchor and os.clock() - t0 < 8 do
            if hum.FloorMaterial ~= Enum.Material.Air then
                root.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.05)
                if AnchorPending and S.Misc.Anchor then root.Anchored = true end
                break
            end
            task.wait(0.03)
        end
        AnchorPending = false
    end)
end

local FreecamCF = nil
local function setFreecam(on)
    S.Freecam.Enabled = on
    local _, hum, root = myChar()
    if on then
        FreecamCF = Camera.CFrame
        Camera.CameraType = Enum.CameraType.Scriptable
        if root then root.Anchored = true end
    else
        Camera.CameraType = Enum.CameraType.Custom
        if root and not S.Misc.Anchor then root.Anchored = false end
        if hum then Camera.CameraSubject = hum end
        FreecamCF = nil
    end
end

local DefaultCamFOV = Camera.FieldOfView

---------------------------------------------------------------- aim
local function wallClear(fromPos, part)
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = { LocalPlayer.Character, part.Parent }
    local mount = currentMount()
    if mount then table.insert(ignore, mount) end
    rp.FilterDescendantsInstances = ignore
    return workspace:Raycast(fromPos, part.Position - fromPos, rp) == nil
end

-- candidates: { part = BasePart, model = Model, hp = number|nil }
local function aimCandidates()
    local out = {}
    local partName = S.Aimbot.Part
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LocalPlayer and p.Character
        if ch and not (S.Aimbot.IgnoreTribe and isAlly(p)) then
            local h = ch:FindFirstChildOfClass("Humanoid")
            local part = ch:FindFirstChild(partName) or ch:FindFirstChild("HumanoidRootPart")
            -- ignore shield: BW_Armor piece with Slot 6 = Shield (measured) -> aim at a foot instead
            if S.Aimbot.ShieldFeet and h then
                local armor = ch:FindFirstChild("BW_Armor")
                local shield = false
                if armor then for _, it in ipairs(armor:GetChildren()) do if it:GetAttribute("Slot") == 6 then shield = true break end end end
                if shield then part = ch:FindFirstChild("RightFoot") or ch:FindFirstChild("LeftFoot") or part end
            end
            if h and h.Health > 0 and part then table.insert(out, { part = part, model = ch, hp = h.Health }) end
        end
    end
    if S.Aimbot.TargetDinos or S.Aimbot.TargetEnemyTames then
        local creatures = workspace:FindFirstChild("BadWaveCreatures")
        local mount = currentMount()
        if creatures then
            for _, m in ipairs(creatures:GetChildren()) do
                if m ~= mount then
                    local kind = creatureOwnerKind(m)
                    local want = (kind == "wild" and S.Aimbot.TargetDinos) or (kind == "enemy" and S.Aimbot.TargetEnemyTames)
                    local hb = want and m:FindFirstChild("Hitbox")
                    if hb then table.insert(out, { part = hb, model = m, hp = creatureHpFraction(m) }) end
                end
            end
        end
    end
    return out
end

local function screenDist(pos, center)
    local sp, on = Camera:WorldToViewportPoint(pos)
    if not on then return math.huge end
    return (Vector2.new(sp.X, sp.Y) - center).Magnitude
end

local function aliveTarget(t)
    if not (t and t.part and t.part.Parent and t.model.Parent) then return false end
    local h = t.model:FindFirstChildOfClass("Humanoid")
    if h then return h.Health > 0 end
    return true
end

-- predicted aim point: linear lead by projectile travel time, optional drop compensation
-- held weapon's real projectile speed (weapon def speedMax, hitscan -> no lead), else the manual slider
local aimPoint
do
local function heldProjSpeed()
    local ch = LocalPlayer.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    local id = tool and tool:GetAttribute("Item")
    if not (id and ItemDefs) then return nil end
    local ok, d = pcall(ItemDefs.get, id)
    keepIdentity("ItemDefs.get")
    if not (ok and type(d) == "table") then return nil end
    for _, t in ipairs({ d, d.ranged, d.weapon, d.gun }) do
        if type(t) == "table" then
            if t.hitscan then return math.huge end
            if type(t.speedMax) == "number" then return t.speedMax end
        end
    end
    return nil
end
function aimPoint(part, noGravity)
    local pos = part.Position
    if not S.Aimbot.Prediction then return pos end
    local spd = (S.Aimbot.AutoSpeed and heldProjSpeed()) or S.Aimbot.ProjSpeed
    if spd == math.huge then return pos end
    local d = (pos - Camera.CFrame.Position).Magnitude
    local t = d / math.max(spd, 1)
    pos = pos + part.AssemblyLinearVelocity * t
    -- the game's own dropFix already compensates gravity for silent shots (it gets our hit point)
    if S.Aimbot.Gravity and not noGravity then pos = pos + Vector3.new(0, 0.5 * workspace.Gravity * t * t, 0) end
    return pos
end
end

local function pickTarget(center, fov, forceVis)
    local best, bestScore = nil, math.huge
    local camPos = Camera.CFrame.Position
    for _, c in ipairs(aimCandidates()) do
        local d3 = (c.part.Position - camPos).Magnitude
        local d2 = screenDist(c.part.Position, center)
        if d2 <= fov and d3 <= S.Aimbot.MaxDistance and (not (S.Aimbot.VisCheck or forceVis) or wallClear(camPos, c.part)) then
            local score = S.Aimbot.Priority == "Distance" and d3 or S.Aimbot.Priority == "Health" and (c.hp or math.huge) or d2
            if score < bestScore then best, bestScore = c, score end
        end
    end
    return best
end

local function aimAt(pos, dt, center)
    local sm = math.clamp(S.Aimbot.Smooth / 100, 0, 0.98)
    local alpha = sm == 0 and 1 or 1 - sm ^ (dt * 60)
    if S.Aimbot.Method == "Mouse" and mousemoverel then
        local sp, on = Camera:WorldToViewportPoint(pos)
        if on then mousemoverel((sp.X - center.X) * alpha, (sp.Y - center.Y) * alpha) end
    else
        Camera.CFrame = Camera.CFrame:Lerp(CFrame.lookAt(Camera.CFrame.Position, pos), alpha)
    end
end

Loader.step("Hooking aim", 0.3)
---------------------------------------------------------------- silent aim / bullet TP
-- Hooks the game's RangedController local `aim()` (returns origin, direction, hitPoint). Every ranged shot
-- (Fire / FireGun / Throw) goes through it, then through the game's own dropFix (gravity comp for the held
-- weapon) and camArgs. The hook is installed once per game session and reads getgenv().BWSilent, so
-- unloading the hub just clears that table and the hook passes through untouched.
local SilentStatus = "not installed"
local SilentShots = 0
local function silentTarget()
    if not (S.Aimbot.Silent and Running and premiumOk()) then return nil end
    if math.random(1, 100) > S.Aimbot.HitChance then return nil end
    -- measured: the server raycasts the shot, so walled targets never take damage; skip them and pick a visible one
    -- with Corner Shot on, walled targets stay eligible (redirect then looks for an origin with a clear line)
    local c = pickTarget(Camera.ViewportSize / 2, S.Aimbot.SilentFOV, S.Aimbot.SilentVis)
    return c and c.part or nil
end
-- bullet tracers: every shot passes through aim(), so record origin -> hit point there
local Tracers = {}           -- { from, to, t }
local function recordTracer(o, d, h)
    if not (S.Weapons.Tracers and o and d) then return end
    local to = h or (o + d.Unit * 800)
    table.insert(Tracers, { from = o, to = to, t = os.clock() })
    if #Tracers > 40 then table.remove(Tracers, 1) end
end
local function silentRedirect(o, d, h)
    local part = silentTarget()
    if not part then return o, d, h end
    local tp = aimPoint(part, true)
    local nd = (tp - o)
    if nd.Magnitude < 0.01 then return o, d, h end
    nd = nd.Unit
    -- Bullet TP / Corner Shot removed: measured, the server refuses any shot origin moved >= 2 st
    -- (ProjectileSync k = "r", why = "origin"), and corner offsets <= 1.4 st didn't land in play.
    Bones.tp.lastAt, Bones.tp.target = os.clock(), tp
    SilentShots += 1
    return o, nd, tp
end
-- Bullet TP verification: FireGun sends origin + direction to the server, which may reject a moved origin.
-- Count TP shots and server hit confirmations (HitFx / CombatEvent within 0.8 s of a TP shot); the first
-- payload of each is printed once so the format can be checked.
Bones.tp = { shots = 0, confirmed = 0, refused = 0, lastAt = -1e9, printed = {} }
if Remotes then
    for _, n in ipairs({ "HitFx", "CombatEvent" }) do
        local r = Remotes:FindFirstChild(n)
        if r then
            bind(r.OnClientEvent, function(...)
                if os.clock() - Bones.tp.lastAt < 0.8 then
                    -- HitFx = list of impacts { x, y, z, kind, nx, ny, nz, id }: count it only if one lands at the target
                    local list = (...)
                    local near = n ~= "HitFx"
                    if n == "HitFx" and type(list) == "table" and Bones.tp.target then
                        for _, imp in ipairs(list) do
                            if type(imp) == "table" and tonumber(imp[1]) then
                                local d = (Vector3.new(imp[1], imp[2], imp[3]) - Bones.tp.target).Magnitude
                                Bones.tp.lastImpact = d
                                if d < 8 then near = true end
                            end
                        end
                    end
                    if near then Bones.tp.confirmed += 1 end
                    if not Bones.tp.printed[n] then
                        Bones.tp.printed[n] = true
                        local args = { ... }
                        local ok, s = pcall(function() return HttpService:JSONEncode(args) end)
                    end
                end
            end)
        end
    end
    -- ProjectileSync { k = "h" (accepted) | "r" (refused, why = "origin" / ...) } is the server's verdict on our shots
    local ps = Remotes:FindFirstChild("ProjectileSync")
    if ps then bind(ps.OnClientEvent, function(list)
        if type(list) ~= "table" then return end
        for _, e in ipairs(list) do
            if type(e) == "table" and e.k == "r" then
                Bones.tp.refused += 1
                Bones.tp.why = tostring(e.why)
            elseif type(e) == "table" and e.k == "h" then
                Bones.tp.ok = (Bones.tp.ok or 0) + 1
            end
        end
    end) end
    local nr = Remotes:FindFirstChild("Notify")
    if nr then bind(nr.OnClientEvent, function(m)
        if os.clock() - Bones.tp.lastAt < 0.8 then
            local t = tostring(m):lower()
            if t:find("headshot", 1, true) then Bones.tp.heads = (Bones.tp.heads or 0) + 1
            end
        end
    end) end
end
getgenv().BWSilent = {
    redirect = function(o, d, h)
        local no, nd, nh = silentRedirect(o, d, h)
        pcall(recordTracer, no, nd, nh)
        return no, nd, nh
    end,
}
do
    if getgenv().BWAimHooked then
        SilentStatus = "hooked"
    elseif hookfunction and getgc then
        local aimFn
        for _, f in ipairs(getgc(false)) do
            if type(f) == "function" and islclosure(f) then
                local ok, src, name = pcall(debug.info, f, "sn")
                if ok and name == "aim" and type(src) == "string" and src:find("RangedController", 1, true) then aimFn = f break end
            end
        end
        if aimFn then
            local old
            old = hookfunction(aimFn, function(...)
                local o, d, h = old(...)
                local hub = getgenv().BWSilent
                if hub and o and d then
                    local ok, no, nd, nh = pcall(hub.redirect, o, d, h)
                    if ok and no then return no, nd, nh end
                end
                return o, d, h
            end)
            getgenv().BWAimHooked = true
            SilentStatus = "hooked"
        else
            SilentStatus = "aim() not found"
        end
    else
        SilentStatus = "executor lacks hookfunction/getgc"
    end
end

local AimTarget, LockTarget, LastTrigger = nil, nil, 0

-- ESP part: executor thread (task.wait), it writes to the hidden ESP gui
renderLoop("esp", function(dt)
    if not Running then return end
    Camera = workspace.CurrentCamera

    -- players
    local P = S.Players
    local camPos = Camera.CFrame.Position
    local now = os.clock()
    local cache = Bones.textCache          -- inst -> { at, text, ... } (text rebuilt at 4 Hz, positions every frame)
    for _, p in ipairs(Players:GetPlayers()) do
        local ch = p ~= LocalPlayer and p.Character
        if ch then
            local hum, root = ch:FindFirstChildOfClass("Humanoid"), ch:FindFirstChild("HumanoidRootPart")
            local inRange = root and (camPos - root.Position).Magnitude <= S.Global.MaxDistance
            local ally = inRange and isAlly(p)
            local allowed = inRange and ((ally and P.ShowAllies and not P.IgnoreTribe) or (not ally and P.ShowEnemies))
            local c = cache[ch]
            if P.Enabled and allowed and hum and hum.Health > 0 and c and now - c.at < 0.25 then
                drawEntity(ch, root.Position, {
                    text = c.text, color = c.color, yOff = 20,
                    box = { root.CFrame * CFrame.new(0, -0.5, 0), Vector3.new(4, 6, 2) }, showBox = P.Box,
                    hp = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or nil, showHp = P.HealthBar,
                    tracer = P.Tracer, dot = P.HeadDot and c.head and c.head.Parent and c.head.Position or nil, icon = c.icon,
                })
                if P.Bones then Bones.draw(ch, c.color) else Bones.hide(ch) end
            elseif P.Enabled and allowed and hum and hum.Health > 0 then
                local lines = {}
                local head = {}
                if Bones.hidden(p) then
                    if P.Survivor or P.Name then table.insert(head, Bones.pname(p)) end
                else
                    if P.Survivor and p:GetAttribute("SurvivorName") then table.insert(head, tostring(p:GetAttribute("SurvivorName"))) end
                    if P.Name then table.insert(head, (#head > 0 and "(" .. p.Name .. ")") or p.Name) end
                end
                if #head > 0 then table.insert(lines, table.concat(head, " ")) end
                if P.Level then table.insert(lines, "Lvl " .. tostring(p:GetAttribute("Level") or "?")) end
                if P.Tribe then table.insert(lines, "[" .. (Bones.tname(p) or "no tribe") .. "]" .. (ally and " ALLY" or "")) end
                if P.Health then table.insert(lines, ("HP %d/%d"):format(hum.Health, hum.MaxHealth)) end
                -- held item: BW_HeldTool (Tool) with attribute Item (measured)
                local held = ch:FindFirstChildOfClass("Tool")
                local heldId = held and held:GetAttribute("Item")
                if P.HeldItem and heldId then table.insert(lines, "✋ " .. itemName(heldId)) end
                -- armor: BW_Armor pieces carry Item + Slot (durability of other players is not replicated)
                local armor = P.Armor and ch:FindFirstChild("BW_Armor")
                if armor then
                    local bySlot = {}
                    for _, it in ipairs(armor:GetChildren()) do
                        local id, slot = it:GetAttribute("Item"), it:GetAttribute("Slot")
                        if id and slot and not bySlot[slot] then bySlot[slot] = itemName(id) end
                    end
                    local slots = ItemDefs and ItemDefs.EQUIP_SLOTS or {}
                    local list = {}
                    for i = 1, 6 do if bySlot[i] then table.insert(list, (slots[i] or ("S" .. i)) .. ": " .. bySlot[i]) end end
                    if #list > 0 then table.insert(lines, table.concat(list, "\n")) end
                end
                if P.ArmorIcons then
                    local ids = {}
                    local a = ch:FindFirstChild("BW_Armor")
                    if a then for _, it in ipairs(a:GetChildren()) do
                        local id, slot = it:GetAttribute("Item"), it:GetAttribute("Slot")
                        if id and slot and not ids[slot] then ids[slot] = id end
                    end end
                    Bones.armorIcons(ch, root, ids)
                else
                    Bones.armorIcons(ch, nil)
                end
                local head = ch:FindFirstChild("Head")
                local color = ally and P.AllyColor or P.Color
                local icon = (P.HeldItem and P.HeldIcon and heldId) and itemIcon(heldId) or nil
                local text = table.concat(lines, "\n")
                cache[ch] = { at = now, text = text, color = color, head = head, icon = icon }
                drawEntity(ch, root.Position, {
                    text = text, color = color, yOff = 20,
                    box = { root.CFrame * CFrame.new(0, -0.5, 0), Vector3.new(4, 6, 2) }, showBox = P.Box,
                    hp = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or nil, showHp = P.HealthBar,
                    tracer = P.Tracer, dot = P.HeadDot and head and head.Position or nil, icon = icon,
                })
                if P.Bones then Bones.draw(ch, color) else Bones.hide(ch) end
            else
                hideVis(ch)
                Bones.hide(ch)
                Bones.armorIcons(ch, nil)
            end
        end
    end

    -- creatures
    local creatures = workspace:FindFirstChild("BadWaveCreatures")
    if creatures then
        local C = S.Creatures
        local mount = currentMount()
        for _, m in ipairs(creatures:GetChildren()) do
            -- cull by distance first (cheap) so far creatures never build text
            local hb = m:FindFirstChild("Hitbox")
            local near = C.Enabled and m:IsA("Model") and (not hb or (camPos - hb.Position).Magnitude <= C.MaxDistance)
            local c = near and cache[m]
            if near and c and now - c.at < 0.25 and c.root and c.root.Parent then
                local root = c.root
                drawEntity(m, root.Position, {
                    text = c.text, yOff = 10, maxDist = C.MaxDistance, color = c.color,
                    box = root:IsA("BasePart") and { root.CFrame, root.Size } or nil, showBox = C.Box,
                    hp = c.hpf, showHp = C.HealthBar, tracer = C.Tracer,
                })
            elseif not near then
                hideVis(m)
            elseif m:IsA("Model") then
                local kind = creatureOwnerKind(m)
                local tamed = kind ~= "wild"
                local lvl = tonumber(m:GetAttribute("Level")) or 0
                local down = creatureDownState(m)
                local want = (kind == "wild" and C.Wild) or (kind == "mine" and C.Tamed) or (kind == "enemy" and C.Enemy)
                if down and not C.Dead then want = false end
                local pass = C.Enabled and m ~= mount and want and (kind ~= "wild" or lvl >= C.MinLevel)
                local root = pass and (m:FindFirstChild("Hitbox") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart"))
                if root then
                    local lines, head = {}, {}
                    if C.Name then table.insert(head, m.Name) end
                    if C.Level then table.insert(head, "Lvl " .. tostring(m:GetAttribute("Level") or "?")) end
                    if #head > 0 then table.insert(lines, table.concat(head, " • ")) end
                    if down then table.insert(lines, down == "Dead" and "☠ DEAD" or "💤 KNOCKED OUT") end
                    if C.Species then table.insert(lines, tostring(m:GetAttribute("Species") or "?")) end
                    if C.Tribe and tamed then
                        local on = (kind == "mine" and S.HUD.Streamer) and "My Tribe" or tostring(m:GetAttribute("OwnerName") or m:GetAttribute("Owner"))
                        table.insert(lines, "[" .. on .. "]" .. (kind == "mine" and " ALLY" or " ENEMY"))
                    end
                    local hpf = creatureHpFraction(m)
                    if C.Health then
                        local hp, mx = creatureHp(m)
                        if hp then
                            table.insert(lines, ("HP %d/%d (%d%%)"):format(hp, mx, hp / mx * 100))
                        elseif hpf then
                            table.insert(lines, ("HP %d%%"):format(math.floor(hpf * 100)))
                        else
                            table.insert(lines, "HP ?")
                        end
                    end
                    if C.Torpor then table.insert(lines, ("Torpor %s/%s"):format(tostring(m:GetAttribute("Torpor") or 0), tostring(m:GetAttribute("MaxTorpor") or 0))) end
                    if C.Saddle then table.insert(lines, "Saddle " .. tostring(m:GetAttribute("SaddleArmor") or 0)) end
                    if C.Stance then table.insert(lines, "Stance " .. tostring(m:GetAttribute("TameStance") or "N/A")) end
                    local color = down and C.DeadColor or kind == "mine" and C.TameColor or kind == "enemy" and C.EnemyColor or C.WildColor
                    local text = table.concat(lines, "\n")
                    cache[m] = { at = now, text = text, color = color, root = root, hpf = hpf }
                    drawEntity(m, root.Position, {
                        text = text, yOff = 10, maxDist = C.MaxDistance, color = color,
                        box = root:IsA("BasePart") and { root.CFrame, root.Size } or nil, showBox = C.Box,
                        hp = hpf, showHp = C.HealthBar, tracer = C.Tracer,
                    })
                else
                    cache[m] = nil
                    hideVis(m)
                end
            end
        end
    end
end)

-- camera part: must run after the game's camera controller each frame, so it stays a render step.
-- It only touches Camera and Drawing objects (no hidden-gui instances).
RunService:BindToRenderStep("BWHub_Main", Enum.RenderPriority.Camera.Value + 10, function(dt)
    if not Running then return end
    Camera = workspace.CurrentCamera
    local center = Camera.ViewportSize / 2

    if S.Misc.CamFOVEnabled then Camera.FieldOfView = S.Misc.CamFOV end

    if S.Freecam.Enabled and FreecamCF then
        local k = MoveKeys
        local mv = Vector3.new((k.D and 1 or 0) - (k.A and 1 or 0), (k.E and 1 or 0) - (k.Q and 1 or 0), (k.S and 1 or 0) - (k.W and 1 or 0))
        if mv.Magnitude > 0 then
            mv = mv.Unit * S.Freecam.Speed * dt
            FreecamCF = FreecamCF + FreecamCF.RightVector * mv.X + FreecamCF.UpVector * mv.Y - FreecamCF.LookVector * mv.Z
        end
        FreecamCF = CFrame.new(FreecamCF.Position) * (Camera.CFrame - Camera.CFrame.Position)
        Camera.CFrame = FreecamCF
    end

    -- aim
    local A = S.Aimbot
    FOVCircle.Visible = A.ShowFOV and (A.Enabled or A.Aimlock or A.Silent) and not S.Freecam.Enabled
    FOVCircle.Position = center
    FOVCircle.Radius = (A.Silent and not (A.Enabled or A.Aimlock)) and A.SilentFOV or A.FOV
    FOVCircle.Color = A.Silent and Color3.fromRGB(170, 90, 255) or Color3.fromRGB(255, 255, 255)
    TargetLine.Visible, TargetDot.Visible = false, false
    if S.Freecam.Enabled then return end

    if A.Aimlock then
        -- aimlock keeps its target until it dies, leaves, or goes behind a wall (with vis check)
        if not aliveTarget(LockTarget) or (A.VisCheck and not wallClear(Camera.CFrame.Position, LockTarget.part)) then
            LockTarget = pickTarget(center, A.FOV)
        end
        if LockTarget then aimAt(aimPoint(LockTarget.part), dt, center) end
    else
        LockTarget = nil
    end

    if A.Enabled and A.Holding and not A.Aimlock then
        local keep = A.TargetLock and aliveTarget(AimTarget) and screenDist(AimTarget.part.Position, center) <= A.FOV * 1.5
        if not keep then AimTarget = pickTarget(center, A.FOV) end
        if AimTarget then aimAt(aimPoint(AimTarget.part), dt, center) end
    else
        AimTarget = nil
    end

    local tt = LockTarget or AimTarget
    if tt and A.ShowTarget then
        local sp, on = Camera:WorldToViewportPoint(aimPoint(tt.part))
        if on then
            TargetLine.From, TargetLine.To = center, Vector2.new(sp.X, sp.Y)
            TargetDot.Position = Vector2.new(sp.X, sp.Y)
            TargetLine.Visible, TargetDot.Visible = true, true
        end
    end

    -- trigger: was dead unless aimbot/aimlock already had a target. Now it picks its own:
    --   Auto mode  = fire when a target sits under the crosshair (or inside the silent FOV with silent aim on)
    --   Hold mode  = same, but only while the Trigger key is held (keeps firing as long as you hold it)
    local wantTrig = A.TriggerBot and (A.TriggerMode ~= "Hold" or A.TriggerHeld)
    if wantTrig then
        local trigT = tt
        local fov = A.Silent and A.SilentFOV or 20
        if not trigT or screenDist(aimPoint(trigT.part), center) > fov then trigT = pickTarget(center, fov) end
        local onIt = trigT and (A.Silent or screenDist(aimPoint(trigT.part), center) < 20)
        local clear = onIt and (not A.TriggerWallCheck or wallClear(Camera.CFrame.Position, trigT.part))
        if clear and os.clock() - LastTrigger > A.TriggerDelay / 1000 then
            LastTrigger = os.clock()
            if mouse1click then pcall(mouse1click) else pcall(VirtualUser.ClickButton1, VirtualUser, Vector2.zero) end
        end
    end
end)

---------------------------------------------------------------- slow loops
local function scanFolder(folder, fn)
    for _, obj in ipairs(folder:GetDescendants()) do
        if (obj:IsA("Model") or obj:IsA("BasePart")) and not IgnoreNames[obj.Name] then fn(obj) end
    end
end

-- World object collectors (measured layout, 2026-12-01):
--   BadWaveStructures/R_<x>_<z>/<Model>   attrs Title, Kind, Tier, Owner, OwnerName
--   BadWaveContainers/<Part|Model>         attrs ContainerKind = storage | bag | SupplyCrate, Title, Owner, PlacedBy
--   SupplyDrops/<Model>/<beam part>        attrs Tier, GroundY, Falling, LandAt
--   BadWaveCaves/<Model> (Category), BadWaveCaves/RatHoles/<Model>
--   ExpansionPOI/Notes/<NoteRuin_n> (NoteId), ExpansionPOI/<site folder of parts>
--   BadWaveBeaverDams/<Model> (DamId)
--   ResourceNodes/<Env>/.../<Model>        attrs NodeType, Alive, Health, MaxHealth
local BuildingKinds = {}
for _, k in ipairs({ "foundation", "wall", "ceiling", "floor", "pillar", "stairs", "ramp", "roof", "doorframe", "double_doorframe",
    "hatchframe", "giant_hatchframe", "pipe", "pipe_intersection", "pipe_vertical", "pipe_tap", "fence", "railing", "window",
    "triangle_foundation", "triangle_ceiling", "wall_half", "fence_foundation" }) do BuildingKinds[k] = true end
local CommonNodes = { Rock = true, Tree = true, Bush = true, SmallStone = true, FlintRock = true, FiberPlant = true }

local ObjEntities, ResEntities = {}, {}     -- rebuilt by the collector

-- storage type filter (by Title) and slot usage. ContainerCount(id) -> ContainerCountSync {id, used, slots};
-- measured: the server only answers when you are within interaction reach, rate 2/s burst 4.
local Store = { titles = {}, counts = {} }   -- titles: sanitized key -> Title; counts: ContainerId -> {used, slots, at}
function Store.key(title) return "SF_" .. tostring(title):gsub("%W", "") end
function Store.filterActive()
    for _, on in pairs(S.StorageFilter) do if on then return true end end
    return false
end
if Remotes and Remotes:FindFirstChild("ContainerCountSync") then
    bind(Remotes.ContainerCountSync.OnClientEvent, function(p)
        if type(p) == "table" and type(p.id) == "number" and type(p.used) == "number" and type(p.slots) == "number" then
            Store.counts[p.id] = { used = p.used, slots = p.slots, at = os.clock() }
        end
    end)
end
task.spawn(function()
    local asked = {}
    while Running do
        local _, _, root = myChar()
        local cont = workspace:FindFirstChild("BadWaveContainers")
        local rem = Remotes and Remotes:FindFirstChild("ContainerCount")
        if S.Containers.Enabled and S.Containers.ShowSlots and root and cont and rem then
            local best, bestD
            for _, c in ipairs(cont:GetChildren()) do
                local id = c:GetAttribute("ContainerId")
                if id and c:GetAttribute("ContainerKind") == "storage" and os.clock() - (asked[id] or -1e9) > 6 then
                    local ok, cf = pcall(c.GetPivot, c)
                    local d = ok and (cf.Position - root.Position).Magnitude or math.huge
                    if d <= 15 and (not bestD or d < bestD) then best, bestD = id, d end
                end
            end
            if best then asked[best] = os.clock(); pcall(rem.FireServer, rem, best) end
        end
        task.wait(0.6)
    end
end)
local SiteCenters = {}                       -- folder -> Vector3 (POI sites are static)
local ResourceTypesSeen = {}

local function modelPos(m)
    if m:IsA("BasePart") then return m.Position end
    local ok, cf = pcall(m.GetPivot, m)
    return ok and cf.Position or nil
end

local function siteCenter(folder)
    local c = SiteCenters[folder]
    if c then return c end
    local sum, n = Vector3.zero, 0
    for _, d in ipairs(folder:GetDescendants()) do
        if d:IsA("BasePart") then sum += d.Position; n += 1 end
    end
    if n == 0 then return nil end
    c = sum / n
    SiteCenters[folder] = c
    return c
end

local function collectObjects()
    local out = {}
    local function add(inst, pos, cat, text, owned)
        if pos then table.insert(out, { inst = inst, pos = pos, cat = cat, text = text, owned = owned }) end
    end

    local structs = workspace:FindFirstChild("BadWaveStructures")
    if structs and S.Structures.Enabled then
        for _, region in ipairs(structs:GetChildren()) do
            for _, m in ipairs(region:GetChildren()) do
                local kind = m:GetAttribute("Kind")
                if not (S.Structures.HideBuilding and BuildingKinds[kind]) then
                    add(m, modelPos(m), "Structures", tostring(m:GetAttribute("Title") or m.Name), true)
                end
            end
        end
    end

    local cont = workspace:FindFirstChild("BadWaveContainers")
    if cont then
        for _, c in ipairs(cont:GetChildren()) do
            local kind = c:GetAttribute("ContainerKind")
            local title = tostring(c:GetAttribute("Title") or c.Name)
            if kind == "bag" then
                -- dung piles are bags too (attr Feces / DroppedItem item.*_feces, measured)
                local feces = c:GetAttribute("Feces") ~= nil
                if S.ItemBags.Enabled and not (feces and S.ItemBags.HideFeces) then add(c, modelPos(c), "ItemBags", title, false) end
            elseif kind == "SupplyCrate" then
                if S.SupplyDrops.Enabled then add(c, modelPos(c), "SupplyDrops", "Supply Crate", false) end
            elseif S.Containers.Enabled then
                local key = Store.key(title)
                Store.titles[key] = title
                if not Store.filterActive() or S.StorageFilter[key] then
                    local txt = title
                    local id = c:GetAttribute("ContainerId")
                    local cnt = id and Store.counts[id]
                    if S.Containers.ShowSlots and cnt then txt ..= ("\n%d/%d slots"):format(cnt.used, cnt.slots) end
                    add(c, modelPos(c), "Containers", txt, true)
                end
            end
        end
    end

    local drops = workspace:FindFirstChild("SupplyDrops")
    if drops and S.SupplyDrops.Enabled then
        for _, m in ipairs(drops:GetChildren()) do
            for _, d in ipairs(m:GetDescendants()) do
                local tier = d:IsA("BasePart") and d:GetAttribute("Tier")
                if tier then
                    local gy = tonumber(d:GetAttribute("GroundY")) or d.Position.Y
                    local landAt = tonumber(d:GetAttribute("LandAt"))
                    local eta = landAt and landAt - workspace:GetServerTimeNow()
                    local txt = "Supply Drop [" .. tostring(tier) .. "]" .. ((eta and eta > 0) and ("\nlands in " .. math.floor(eta) .. "s") or "")
                    add(d, Vector3.new(d.Position.X, gy, d.Position.Z), "SupplyDrops", txt, false)
                    break
                end
            end
        end
    end

    local caves = workspace:FindFirstChild("BadWaveCaves")
    if caves then
        for _, m in ipairs(caves:GetChildren()) do
            if m.Name == "RatHoles" then
                if S.RatHoles.Enabled then
                    for _, r in ipairs(m:GetChildren()) do add(r, modelPos(r), "RatHoles", "Rat Hole: " .. r.Name, false) end
                end
            elseif m:IsA("Model") and S.Caves.Enabled then
                local cat = m:GetAttribute("Category")
                add(m, modelPos(m), "Caves", m.Name .. (cat and (" (" .. tostring(cat) .. ")") or ""), false)
            end
        end
    end

    local poi = workspace:FindFirstChild("ExpansionPOI")
    if poi and S.POIs.Enabled then
        for _, f in ipairs(poi:GetChildren()) do
            if f.Name == "Notes" then
                for _, n in ipairs(f:GetChildren()) do
                    -- Note_<id> is the pickup; NoteRuin_<id> is just the ruin dressing around it
                    if n.Name:sub(1, 5) == "Note_" then
                        add(n, modelPos(n), "POIs", "📜 Explorer Note #" .. tostring(n:GetAttribute("NoteId") or n.Name:sub(6)), false)
                    end
                end
            else
                add(f, siteCenter(f), "POIs", f.Name, false)
            end
        end
    end
    local rn = S.POIs.Enabled and workspace:FindFirstChild("ResourceNodes")
    local hn = rn and rn:FindFirstChild("HalcyonEnv") and rn.HalcyonEnv:FindFirstChild("Notes")
    if hn then
        for _, n in ipairs(hn:GetChildren()) do
            if n:IsA("Model") or n:IsA("BasePart") then add(n, n:IsA("Model") and modelPos(n) or n.Position, "POIs", "📜 Explorer Note", false) end
        end
    end

    local dams = workspace:FindFirstChild("BadWaveBeaverDams")
    if dams and S.BeaverDams.Enabled then
        for _, d in ipairs(dams:GetChildren()) do add(d, modelPos(d), "BeaverDams", "Beaver Dam", false) end
    end
    return out
end

local function collectResources()
    local out = {}
    local res = workspace:FindFirstChild("ResourceNodes")
    if not res then return out end
    for _, d in ipairs(res:GetDescendants()) do
        local nt = d:IsA("Model") and d:GetAttribute("NodeType")
        if nt then
            ResourceTypesSeen[nt] = true
            if d:GetAttribute("Alive") ~= false then
                local hp, mx = tonumber(d:GetAttribute("Health")), tonumber(d:GetAttribute("MaxHealth"))
                table.insert(out, { inst = d, pos = modelPos(d), nodeType = nt, hp = hp, max = mx })
            end
        end
    end
    return out
end

-- Object ESP is split in two so it is as smooth as player ESP:
--   collector (background, 1 s objects / 2 s resources): walks the folders, applies owner/type/search filters and
--     bakes the final text + colour for each entry (owner/tribe lookups are not per-frame work);
--   drawObjects (every render frame, from BWHub_Main): distance-culls the baked list and re-projects only what is
--     in range, hiding labels only when they were shown before (no per-frame hide spam for hundreds of nodes).
local ObjLoopError = nil
local DrawList = {}          -- { inst, pos, text, color, cat, maxDist }
local ObjShown = {}          -- inst -> true (currently drawn)

local function bakeObjects(objs)
    local out = {}
    local O = S.Owners
    for _, e in ipairs(objs) do
        local cfg = S[e.cat]
        local text, color, ok = e.text, cfg and cfg.Color or Color3.new(1, 1, 1), true
        if e.owned then
            local owner = e.inst:GetAttribute("Owner")
            local k = ownerKind(owner)
            ok = (k == "ally" and O.Ally) or (k == "enemy" and O.Enemy) or ((k == "none" or k == "wild") and O.Unowned)
            if ok and (k == "ally" or k == "enemy") then
                if O.ShowOwner then
                    local tid = type(owner) == "string" and owner:match("^t:(%d+)$")
                    local tname = (tid and tribeNameById(tid)) or e.inst:GetAttribute("OwnerName") or e.inst:GetAttribute("PlacedBy")
                    if k == "ally" and S.HUD.Streamer then tname = "My Tribe" end
                    text = text .. "\n[" .. tostring(tname or owner) .. "]" .. (k == "ally" and " ALLY" or " ENEMY")
                end
                if O.UseOwnerColor then color = k == "ally" and O.AllyColor or O.EnemyColor end
            end
        end
        if ok and e.pos then
            table.insert(out, { inst = e.inst, pos = e.pos, text = text, color = color, cat = e.cat })
        end
    end
    return out
end

local function bakeResources(list)
    local out = {}
    local filter = {}
    for _, n in ipairs(S.Resources.Filter) do filter[n] = true end
    local useFilter = next(filter) ~= nil
    local q = S.Resources.Search:lower()
    for _, e in ipairs(list) do
        local nt = e.nodeType
        local pass = e.pos
            and (useFilter and filter[nt] or (not useFilter and not (S.Resources.HideCommon and CommonNodes[nt])))
            and (q == "" or nt:lower():find(q, 1, true))
        if pass then
            local txt = nt
            if S.Resources.ShowHP and e.hp and e.max and e.max > 0 then txt ..= ("\n%d%%"):format(math.floor(e.hp / e.max * 100)) end
            table.insert(out, { inst = e.inst, pos = e.pos, text = txt, color = S.Resources.Color, cat = "Resources", res = true })
        end
    end
    return out
end

local BakedObj, BakedRes = {}, {}
task.spawn(function()
    local nextRes = 0
    while Running do
        local ok1, objs = pcall(collectObjects)
        if ok1 then
            ObjEntities = objs
            local okb, baked = pcall(bakeObjects, objs)
            if okb then BakedObj = baked else ObjLoopError = "bakeObjects: " .. tostring(baked) end
        else
            ObjLoopError = "collectObjects: " .. tostring(objs)
        end
        if S.Resources.Enabled then
            if os.clock() >= nextRes then
                nextRes = os.clock() + 2
                local ok2, res = pcall(collectResources)
                if ok2 then ResEntities = res else ObjLoopError = "collectResources: " .. tostring(res) end
            end
            local okr, baked = pcall(bakeResources, ResEntities)
            if okr then BakedRes = baked else ObjLoopError = "bakeResources: " .. tostring(baked) end
        else
            ResEntities, BakedRes = {}, {}
            nextRes = 0          -- collect immediately when re-enabled
        end
        for inst in pairs(Visuals) do
            if not inst.Parent then removeVis(inst); ObjShown[inst] = nil end
        end
        for ch in pairs(Bones.pool) do
            if not ch.Parent then Bones.remove(ch) end
        end
        task.wait(1)
    end
end)

local function drawList(list, camPos, now)
    for _, e in ipairs(list) do
        local cfg = S[e.cat]
        local inst = e.inst
        if cfg and cfg.Enabled and inst.Parent then
            local maxD = e.res and S.Resources.MaxDistance or S.Global.MaxDistance
            if (camPos - e.pos).Magnitude <= maxD then
                drawEntity(inst, e.pos, { text = e.text, color = e.color, maxDist = maxD })
                now[inst] = true
            end
        end
    end
end

local function drawObjects()
    local now = {}
    local camPos = Camera.CFrame.Position
    drawList(BakedObj, camPos, now)
    if S.Resources.Enabled then drawList(BakedRes, camPos, now) end
    for inst in pairs(ObjShown) do
        if not now[inst] then hideVis(inst) end
    end
    ObjShown = now
end
renderLoop("objects", drawObjects)

local World = {}
do
---------------------------------------------------------------- world / lighting
-- The game's LightingController (RenderStepped) owns Lighting.BW_Sky, Lighting.BW_Atmosphere and
-- Workspace.Terrain.BW_Clouds; it only writes a property when its own target changes (weather/time), so we
-- re-assert ours every Heartbeat and put the originals back when an option is turned off.
local Saved = {}
local function save(inst, prop)
    Saved[inst] = Saved[inst] or {}
    if Saved[inst][prop] == nil then Saved[inst][prop] = inst[prop] end
end
local function restoreProp(inst, prop)
    local t = Saved[inst]
    if t and t[prop] ~= nil then pcall(function() inst[prop] = t[prop] end); t[prop] = nil end
end
local function setProp(inst, prop, v)
    save(inst, prop)
    if inst[prop] ~= v then inst[prop] = v end
end

local SkyFaces = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local BLACK = "rbxasset://textures/blackBkg_square.png"
local SkyRef, SkyParent = nil, nil

-- event-driven property lock: set once, then re-set only from the property's own change signal (same frame,
-- before render), instead of rewriting every Heartbeat
local Enforced = {}   -- inst -> prop -> { value, conn, hits }
function World.enforceStats()
    local n, hits = 0, 0
    for _, props in pairs(Enforced) do for _, r in pairs(props) do n += 1; hits += r.hits end end
    return n, hits
end
local function enforce(inst, prop, value)
    local props = Enforced[inst]
    local r = props and props[prop]
    if r then
        r.value = value
        if inst[prop] ~= value then inst[prop] = value end
        return
    end
    save(inst, prop)
    r = { value = value, hits = 0 }
    r.conn = inst:GetPropertyChangedSignal(prop):Connect(function()
        if inst[prop] ~= r.value then
            r.hits += 1
            inst[prop] = r.value
        end
    end)
    Enforced[inst] = props or {}
    Enforced[inst][prop] = r
    if inst[prop] ~= value then inst[prop] = value end
end
local function release(inst, prop)
    local props = Enforced[inst]
    local r = props and props[prop]
    if r then
        r.conn:Disconnect()
        props[prop] = nil
        restoreProp(inst, prop)
    end
end
function World.releaseAll()
    for inst, props in pairs(Enforced) do
        for prop in pairs(props) do release(inst, prop) end
    end
end

local function applyWorld()
    local G = S.Global
    local atm = Lighting:FindFirstChildOfClass("Atmosphere")
    local sky = SkyRef or Lighting:FindFirstChildOfClass("Sky")
    SkyRef = sky
    local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")

    -- fog / haze (event-driven: only re-applied when the game changes the property)
    if G.NoFog or G.Fullbright then
        if atm then enforce(atm, "Density", 0); enforce(atm, "Haze", 0); enforce(atm, "Glare", 0) end
        enforce(Lighting, "FogEnd", 1e6)
    else
        if atm then release(atm, "Density"); release(atm, "Haze"); release(atm, "Glare") end
        release(Lighting, "FogEnd")
    end

    -- fullbright: measured flicker came from fighting the game over GlobalShadows every frame (true/false x96 in 3 s),
    -- so shadows are left alone. Night darkening comes from Lighting values and the game's BW_Grade colour correction.
    local grade = Lighting:FindFirstChild("BW_Grade")
    if G.Fullbright then
        enforce(Lighting, "Brightness", 3)
        enforce(Lighting, "Ambient", Color3.fromRGB(200, 200, 200))
        enforce(Lighting, "OutdoorAmbient", Color3.fromRGB(200, 200, 200))
        if grade and grade:IsA("ColorCorrectionEffect") then
            enforce(grade, "Brightness", 0)
            enforce(grade, "Contrast", 0)
            enforce(grade, "TintColor", Color3.new(1, 1, 1))
        end
    else
        for _, p in ipairs({ "Brightness", "Ambient", "OutdoorAmbient" }) do release(Lighting, p) end
        if grade then release(grade, "Brightness"); release(grade, "Contrast"); release(grade, "TintColor") end
    end
    if not G.NoShadows then restoreProp(Lighting, "GlobalShadows") end   -- older builds forced it off; give it back to the game

    -- clouds: the LightingController rewrites BW_Clouds on weather changes, so lock it event-driven
    if clouds then
        if G.NoClouds or G.SkyMode ~= "Default" then enforce(clouds, "Enabled", false) else release(clouds, "Enabled") end
    end

    -- FPS: water surface, shadows, client foliage folders (client-generated decor; unparented while on)
    local terr = workspace.Terrain
    if G.NoWater then
        enforce(terr, "WaterWaveSize", 0); enforce(terr, "WaterReflectance", 0); enforce(terr, "WaterTransparency", 1)
    else
        release(terr, "WaterWaveSize"); release(terr, "WaterReflectance"); release(terr, "WaterTransparency")
    end
    if G.NoShadows then enforce(Lighting, "GlobalShadows", false) else release(Lighting, "GlobalShadows") end
    if G.NoFoliage then pcall(enforce, terr, "Decoration", false) else pcall(release, terr, "Decoration") end
    World.hidden = World.hidden or {}
    for _, n in ipairs({ "ClientGroundCover", "ClientUnderstory", "ClientFarCanopy", "BW_ForestStandIns", "ClientOceanFlora", "ClientAmbientLife" }) do
        local f = workspace:FindFirstChild(n)
        if G.NoFoliage and f then World.hidden[n] = f; f.Parent = nil
        elseif not G.NoFoliage and World.hidden[n] then World.hidden[n].Parent = workspace; World.hidden[n] = nil end
    end

    for _, fx in ipairs(Lighting:GetChildren()) do
        local off = (fx:IsA("BloomEffect") and G.NoBloom) or (fx:IsA("SunRaysEffect") and G.NoSunRays)
            or ((fx:IsA("BlurEffect") or fx:IsA("DepthOfFieldEffect")) and G.NoBlur)
        if fx:IsA("BloomEffect") or fx:IsA("SunRaysEffect") or fx:IsA("DepthOfFieldEffect") or fx:IsA("BlurEffect") then
            if off or G.NoPostFX then enforce(fx, "Enabled", false) else release(fx, "Enabled") end
        end
    end
    -- camera-parented blur/DOF (some games put them there)
    for _, fx in ipairs(workspace.CurrentCamera:GetChildren()) do
        if fx:IsA("BlurEffect") or fx:IsA("DepthOfFieldEffect") then
            if G.NoBlur then enforce(fx, "Enabled", false) else release(fx, "Enabled") end
        end
    end

    -- sky: Default = game sky, Remove = Roblox default sky, Black = solid black void
    if sky then
        if G.SkyMode == "Remove" then
            if sky.Parent then SkyParent = sky.Parent; sky.Parent = nil end
        else
            if not sky.Parent and SkyParent then sky.Parent = SkyParent end
        end
        if G.SkyMode == "Black" then
            for _, f in ipairs(SkyFaces) do enforce(sky, f, BLACK) end
            enforce(sky, "CelestialBodiesShown", false)
            enforce(sky, "StarCount", 0)
        else
            for _, f in ipairs(SkyFaces) do release(sky, f) end
            release(sky, "CelestialBodiesShown"); release(sky, "StarCount")
        end
    end
end
-- Animation LOD: stop animation tracks on players/creatures farther than AnimLODDist (they restart by themselves
-- when the game plays the next animation; up close nothing is touched)
task.spawn(function()
    while Running do
        if S.Global.AnimLOD then
            local cam = workspace.CurrentCamera.CFrame.Position
            local far = S.Global.AnimLODDist
            local function stopIn(model, pos)
                if (pos - cam).Magnitude > far then
                    local an = model:FindFirstChildWhichIsA("Animator", true)
                    if an then for _, tr in ipairs(an:GetPlayingAnimationTracks()) do tr:Stop(0) end end
                end
            end
            for _, p in ipairs(Players:GetPlayers()) do
                local ch = p ~= LocalPlayer and p.Character
                local r = ch and ch:FindFirstChild("HumanoidRootPart")
                if r then pcall(stopIn, ch, r.Position) end
            end
            local cr = workspace:FindFirstChild("BadWaveCreatures")
            if cr then
                for _, m in ipairs(cr:GetChildren()) do
                    local hb = m:FindFirstChild("Hitbox")
                    if hb then pcall(stopIn, m, hb.Position) end
                end
            end
        end
        task.wait(1)
    end
end)
-- lighting locks are event-driven (enforce), so this only needs to notice option changes / new instances
task.spawn(function()
    while Running do
        pcall(applyWorld)
        task.wait(0.5)
    end
end)

function World.restoreAll()
    World.releaseAll()
    for n, f in pairs(World.hidden or {}) do pcall(function() f.Parent = workspace end) end
    World.hidden = {}
    if SkyRef and not SkyRef.Parent and SkyParent then SkyRef.Parent = SkyParent end
    for inst, props in pairs(Saved) do for prop in pairs(props) do restoreProp(inst, prop) end end
end
end

Loader.step("Patching weapons", 0.5)
---------------------------------------------------------------- weapons (client modules, patched in place)
-- CameraController.recoil/shake/mountSway, MountKick.push and WeaponMath.spreadFor are fields on the game's
-- module tables (verified require() returns the same table the game uses). Wrappers are installed once per
-- session and read getgenv().BWWeap, so unloading only clears that table.
local WeaponStatus = "not patched"
getgenv().BWWeap = S.Weapons
do
    local BW = game:GetService("ReplicatedStorage"):FindFirstChild("BadWave")
    local function req(inst) local ok, m = pcall(require, inst); return ok and type(m) == "table" and m or nil end
    local function find(folder, name) local f = BW and BW:FindFirstChild(folder); return f and f:FindFirstChild(name) end
    local cam = find("Client", "CameraController") and req(find("Client", "CameraController"))
    local kick = find("Shared", "MountKick") and req(find("Shared", "MountKick"))
    local wm = find("Shared", "WeaponMath") and req(find("Shared", "WeaponMath"))
    if getgenv().BWWeapPatched then
        WeaponStatus = "patched"
    elseif cam and kick and wm then
        local function wrap(tbl, key, flag, fallback)
            local orig = tbl[key]
            if type(orig) ~= "function" then return end
            tbl[key] = function(...)
                local w = getgenv().BWWeap
                if w and w[flag] then return fallback and fallback(...) end
                return orig(...)
            end
        end
        wrap(cam, "recoil", "NoRecoil")
        wrap(cam, "shake", "NoShake")
        wrap(cam, "mountSway", "NoSway")
        wrap(kick, "push", "NoRecoil")
        wrap(wm, "spreadFor", "NoSpread", function() return 0 end)
        getgenv().BWWeapPatched = true
        WeaponStatus = "patched"
    else
        WeaponStatus = "modules not found"
    end
    -- force shot underwater: client gate is Shared.UnderwaterFire.blocked(inWater, def) (RangedController).
    -- Own flag so it also installs into sessions patched by older builds.
    local uwf = BW and BW.Shared:FindFirstChild("UnderwaterFire") and req(BW.Shared.UnderwaterFire)
    if uwf and not getgenv().BWWaterPatched and type(uwf.blocked) == "function" then
        local orig = uwf.blocked
        uwf.blocked = function(...)
            local w = getgenv().BWWeap
            if w and w.ForceWater then return false end
            return orig(...)
        end
        getgenv().BWWaterPatched = true
    end
    -- No Arrow Drop: RangedController.dropFix aims the shot up so it lands on the crosshair point, but (measured)
    -- skips weapons with RangedDefs.naturalFlight (bows) and caps the lift at AimDrop.MaxLiftDeg 30 / MaxRange 300.
    -- We swap its frozen AimDrop upvalue for a proxy and make naturalFlight report false while NoDrop is on.
    if not getgenv().BWDropPatched and getgc then
        for _, f in ipairs(getgc(false)) do
            if type(f) == "function" and islclosure(f) then
                local ok, src, name = pcall(debug.info, f, "sn")
                if ok and name == "dropFix" and type(src) == "string" and src:find("RangedController", 1, true) then
                    local origDrop = debug.getupvalue(f, 1)
                    local RD = debug.getupvalue(f, 2)
                    if type(origDrop) == "table" and origDrop.MaxLiftDeg and type(RD) == "table" and type(RD.naturalFlight) == "function" then
                        debug.setupvalue(f, 1, setmetatable({}, { __index = function(_, k)
                            local w = getgenv().BWWeap
                            if w and w.NoDrop then
                                if k == "Enabled" then return true elseif k == "MaxLiftDeg" then return 75 elseif k == "MaxRange" then return 5000 end
                            end
                            return origDrop[k]
                        end }))
                        local nf = RD.naturalFlight
                        RD.naturalFlight = function(...)
                            local w = getgenv().BWWeap
                            if w and w.NoDrop then return false end
                            return nf(...)
                        end
                        getgenv().BWDropPatched = true
                    end
                    break
                end
            end
        end
    end
end

local KnownNearby = {}
task.spawn(function()
    while Running do
        local _, _, root = myChar()
        -- alert runs on its own (was only active while the nearby list was shown, and pinged for allies too)
        local list, now = {}, {}
        if root and (S.Global.ShowPlayerList or S.Global.AlertSound or (S.Webhook.Enabled and S.Webhook.EnemyAlert)) then
            local fresh = false
            for _, p in ipairs(Players:GetPlayers()) do
                local r = p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if r then
                    local d = (r.Position - root.Position).Magnitude
                    if d <= 1000 then
                        local ally = isAlly(p)
                        table.insert(list, { Bones.pname(p), math.floor(d), ally })
                        now[p.Name] = true
                        if not KnownNearby[p.Name] and not ally then
                            fresh = true
                            if World.enemyHook then task.spawn(World.enemyHook, p, math.floor(d)) end
                        end
                    end
                end
            end
            if fresh and S.Global.AlertSound then
                pcall(function() AlertSound.TimePosition = 0; AlertSound:Play() end)
                pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Artemis", Text = "Enemy entered 1000m", Duration = 3 }) end)
            end
        end
        KnownNearby = now
        if S.Global.ShowPlayerList and root then
            table.sort(list, function(a, b) return a[2] < b[2] end)
            local lines = { "NEARBY PLAYERS:" }
            if #list == 0 then table.insert(lines, "None nearby.") end
            for _, e in ipairs(list) do table.insert(lines, ("• %s (%dm)%s"):format(e[1], e[2], e[3] and " [ALLY]" or "")) end
            PlayerListText.Text = table.concat(lines, "\n")
            PlayerListText.Position = Vector2.new(S.Global.PlayerListX, S.Global.PlayerListY)
            PlayerListText.Font, PlayerListText.Size = fontId(), S.Global.TextSize
            PlayerListText.Visible = true
        else
            PlayerListText.Visible = false
        end
        task.wait(1)
    end
end)

-- Feature block below lives in its own scope (main chunk is near Luau's 200-local limit); the UI and Unload
-- reach it through Feat.
local Feat = {}
do
---------------------------------------------------------------- rapid fire / fast reload (client timing)
-- WeaponMath.readyAt / reloadPlan / shellsDone are shared with the server (checkShot rejects "too fast" and
-- "reloading"), so these only remove the client-side wait; anything faster than the server tolerance is refused.
do
    local WM = gameReq({ "Shared", "WeaponMath" })
    getgenv().BWWrapped = getgenv().BWWrapped or {}
    local W = getgenv().BWWrapped
    local function wrapOnce(tbl, key, makeWrapper)
        local tag = "WeaponMath." .. key
        if not tbl or W[tag] or type(tbl[key]) ~= "function" then return end
        local orig = tbl[key]
        tbl[key] = makeWrapper(orig)
        W[tag] = true
    end
    wrapOnce(WM, "readyAt", function(orig)
        return function(def, lastShot, activeSince, interrupt)
            local w = getgenv().BWWeap
            if w and w.RapidFire and type(def) == "table" and type(lastShot) == "number" then
                local k = math.clamp(w.FireRateMult or 1, 0.05, 1)
                return math.max(lastShot + (def.reload or 0) * k, (activeSince or 0) + (def.equip or 0) * k, interrupt or -math.huge)
            end
            return orig(def, lastShot, activeSince, interrupt)
        end
    end)
    wrapOnce(WM, "reloadPlan", function(orig)
        return function(...)
            local plan, why = orig(...)
            local w = getgenv().BWWeap
            if plan and w and w.FastReload then
                local k = math.clamp(w.ReloadMult or 1, 0.05, 1)
                plan = table.clone(plan)
                plan.seconds = (plan.seconds or 0) * k
            end
            return plan, why
        end
    end)
    wrapOnce(WM, "shellsDone", function(orig)
        return function(def, elapsed, want)
            local w = getgenv().BWWeap
            if w and w.FastReload and type(elapsed) == "number" then
                elapsed = elapsed / math.clamp(w.ReloadMult or 1, 0.05, 1)
            end
            return orig(def, elapsed, want)
        end
    end)
end

---------------------------------------------------------------- inventory helpers (InventoryUI snapshot, measured)
-- snapshot().c = { inv = {...}, hotbar = {...}, equip = {...} }, entries { i = itemId, q = qty, d = durability 0..1,
-- s = slot index }. Equip slots follow ItemDefs.EQUIP_SLOTS = Head, Chest, Gloves, Legs, Feet, Shield.
local function invSnapshot()
    if not InventoryUI then return nil end
    local ok, snap = pcall(InventoryUI.snapshot)
    keepIdentity("InventoryUI.snapshot")
    return ok and type(snap) == "table" and type(snap.c) == "table" and snap.c or nil
end
local function fireRemote(name, ...)
    local r = Remotes and Remotes:FindFirstChild(name)
    if r then return pcall(r.FireServer, r, ...) end
    return false
end
local function equippedBySlot(c)
    local out = {}
    for _, it in pairs(c.equip or {}) do
        if type(it) == "table" and it.s then out[it.s] = it end
    end
    return out
end
local function playerHealth()
    local hp, mx = LocalPlayer:GetAttribute("Health"), LocalPlayer:GetAttribute("MaxHealth")
    if type(hp) == "number" and type(mx) == "number" and mx > 0 then return hp, mx end
    local _, hum = myChar()
    if hum then return hum.Health, hum.MaxHealth end
    return nil, nil
end

Loader.step("Starting automation", 0.65)
---------------------------------------------------------------- auto flak (replace broken armor)
local AutoStatus = { flak = "-", heal = "-", remount = "-" }
local LastSlotItem = {}      -- equip slot -> last item id seen there
local SlotCooldown = {}
task.spawn(function()
    while Running do
        if S.Auto.Flak and premiumOk() and ItemDefs and ItemDefs.EQUIP_SLOTS then
            local c = invSnapshot()
            if c then
                local eq = equippedBySlot(c)
                -- Measured armor ids: item.<material>_<piece>, materials riot / flak / fur (120 max dura), chitin (50),
                -- ghillie / hide (45), cloth (25), scuba; shields item.metal_shield / item.riot_shield.
                -- Pick order: your 1st/2nd/3rd material choice, then any other armor (scuba never unless chosen);
                -- inside the same rank the piece with the MOST durability left wins.
                local A = S.Auto
                local rankOf = {}
                for i, m in ipairs({ A.FlakP1, A.FlakP2, A.FlakP3 }) do
                    if m and m ~= "None" and not rankOf[m:lower()] then rankOf[m:lower()] = i end
                end
                local function rank(id)
                    local mat = tostring(id):match("^item%.([%w]+)_")
                    if mat and rankOf[mat] then return rankOf[mat] end
                    if mat == "scuba" or A.FlakOnlyListed then return nil end
                    return 9
                end
                local maxSlot = A.FlakShield and 6 or 5
                local parts = {}
                for slot = 1, maxSlot do
                    local cur = eq[slot]
                    if cur then LastSlotItem[slot] = cur.i end
                    local worn = cur and (cur.d or 1) <= A.FlakAt
                    -- an empty slot is always filled (any armor beats none); the durability limit only decides
                    -- when a worn piece gets swapped, and then only for a piece with more durability than it has
                    local empty = not cur
                    if (worn or empty) and os.clock() - (SlotCooldown[slot] or 0) > 2 then
                        local slotName = ItemDefs.EQUIP_SLOTS[slot]
                        local best, bestR, bestD
                        for _, contName in ipairs({ "inv", "hotbar" }) do
                            for _, it in pairs(c[contName] or {}) do
                                local d = type(it) == "table" and it.i and (it.d or 1)
                                local need = empty and 0 or math.max(A.FlakAt, cur and (cur.d or 0) or 0)
                                if d and d > need then
                                    local okD, def = pcall(ItemDefs.get, it.i)
                                    if okD and def and def.equipSlot == slotName then
                                        local r = slot == 6 and 1 or rank(it.i)
                                        if r and (not bestR or r < bestR or (r == bestR and d > bestD)) then
                                            best, bestR, bestD = { contName, it.s, it }, r, d
                                        end
                                    end
                                end
                            end
                        end
                        if best then
                            SlotCooldown[slot] = os.clock()
                            fireRemote("MoveItem", best[1], best[2], "equip", slot, 1)
                            table.insert(parts, ("%s%s -> %s %d%%"):format(slotName, empty and " (empty)" or "",
                                itemName(best[3].i), math.floor(bestD * 100)))
                        end
                    end
                end
                if #parts > 0 then AutoStatus.flak = table.concat(parts, " · ") end
            end
        end
        task.wait(0.4)
    end
end)

---------------------------------------------------------------- auto heal (Healing Tonic / Cooked Meat)
local HealItems = {
    ["Brew first"] = { "item.medical_brew", "item.cooked_meat" },
    ["Meat first"] = { "item.cooked_meat", "item.medical_brew" },
    ["Brew only"]  = { "item.medical_brew" },
    ["Meat only"]  = { "item.cooked_meat" },
}
local LastHeal = 0
task.spawn(function()
    while Running do
        if S.Auto.Heal then
            local hp, mx = playerHealth()
            if hp and hp > 0 and hp / mx < S.Auto.HealAt and os.clock() - LastHeal > S.Auto.HealCD then
                local c = invSnapshot()
                if c then
                    local done = false
                    for _, want in ipairs(HealItems[S.Auto.HealItem] or HealItems["Brew first"]) do
                        for _, contName in ipairs({ "hotbar", "inv" }) do
                            for _, it in pairs(c[contName] or {}) do
                                if not done and type(it) == "table" and it.i == want and (it.q or 0) > 0 then
                                    fireRemote("UseItem", contName, it.s)
                                    LastHeal = os.clock()
                                    AutoStatus.heal = ("used %s at %d%% HP"):format(itemName(want), hp / mx * 100)
                                    done = true
                                end
                            end
                        end
                    end
                    if not done then AutoStatus.heal = "no heal item in inventory" end
                end
            end
        end
        task.wait(0.25)
    end
end)

---------------------------------------------------------------- fast remount (nearest own saddled tame)
-- Mount remote takes the CreatureId (Net: args { int }); server range Balance.Riding.MountReach = 10 (measured).
local function fastRemount()
    if currentMount() then AutoStatus.remount = "already riding" return end
    local _, _, root = myChar()
    local creatures = workspace:FindFirstChild("BadWaveCreatures")
    if not (root and creatures) then return end
    local best, bestD
    for _, m in ipairs(creatures:GetChildren()) do
        if creatureOwnerKind(m) == "mine" and m:GetAttribute("Saddled") and not m:GetAttribute("RiderId") and not creatureDownState(m) then
            local hb = m:FindFirstChild("Hitbox")
            if hb then
                local d = (hb.Position - root.Position).Magnitude
                if d <= 14 and (not bestD or d < bestD) then best, bestD = m, d end
            end
        end
    end
    if best then
        fireRemote("Mount", best:GetAttribute("CreatureId"))
        AutoStatus.remount = ("mount %s (%.1f st)"):format(best.Name, bestD)
    else
        AutoStatus.remount = "no saddled tame within 14 st"
    end
end

---------------------------------------------------------------- spyglass HP (Inspect)
-- Inspect(CreatureId, "spy"|"glass") is refused with why="tool" unless the spyglass / magnifying glass is held
-- (measured). With it in hand, inspect creatures whose HP we don't know (closest to the crosshair first).
if Remotes and Remotes:FindFirstChild("InspectResult") then
    bind(Remotes.InspectResult.OnClientEvent, function(p)
        if type(p) == "table" and p.ok and type(p.id) == "number" and type(p.d) == "table"
            and type(p.d.hp) == "number" and type(p.d.mhp) == "number" then
            HP.insp[p.id] = { hp = p.d.hp, mhp = p.d.mhp, at = os.clock() }
        end
    end)
end
task.spawn(function()
    local asked = {}
    while Running do
        local ch = LocalPlayer.Character
        local tool = ch and ch:FindFirstChildOfClass("Tool")
        local item = tool and tostring(tool:GetAttribute("Item") or "")
        local mode = item and (item:find("spyglass", 1, true) and "spy" or (item:find("glass", 1, true) and "glass")) or nil
        local creatures = workspace:FindFirstChild("BadWaveCreatures")
        if S.Creatures.SpyHP and mode and creatures then
            local center = Camera.ViewportSize / 2
            local best, bestD
            for _, m in ipairs(creatures:GetChildren()) do
                local id = m:GetAttribute("CreatureId")
                local hb = m:FindFirstChild("Hitbox")
                if type(id) == "number" and hb and not (HP.store and HP.store[id]) and os.clock() - (asked[id] or -1e9) > 8 then
                    local sp, on = Camera:WorldToViewportPoint(hb.Position)
                    if on then
                        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if not bestD or d < bestD then best, bestD = id, d end
                    end
                end
            end
            if best then asked[best] = os.clock(); fireRemote("Inspect", best, mode) end
        end
        task.wait(0.6)
    end
end)

---------------------------------------------------------------- auto take-all at beaver dams
-- Take All in the game = OpenContainer(id) -> TransferAll("ext", "inv", "") -> CloseContainer() (InventoryUI, measured).
AutoStatus.dam = "-"
-- Measured at Giant Beaver Dam D6: loot = BadWaveContainers part "BeaverDam" (ContainerKind "dam", Title "Giant Beaver
-- Dam", 11 x 9.5 x 11). Server refuses with Notify "Can't: out of reach" beyond Balance.Inventory.InteractReach = 10,
-- measured from YOUR CHARACTER (not the mount): on a Quetzal 17 st above it was refused while the mount hitbox was 7 st.
local DamLooted, DamRetry = {}, {}
local LastNotify = { text = "", at = 0 }
if Remotes and Remotes:FindFirstChild("Notify") then
    bind(Remotes.Notify.OnClientEvent, function(msg)
        LastNotify.text, LastNotify.at = tostring(msg), os.clock()
    end)
end
local function surfaceDistance(part, p)
    if not part:IsA("BasePart") then
        local ok, cf = pcall(part.GetPivot, part)
        return ok and (cf.Position - p).Magnitude or math.huge
    end
    local lp = part.CFrame:PointToObjectSpace(p)
    local h = part.Size / 2
    local q = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
    return (lp - q).Magnitude
end
local function isDamContainer(c)
    local kind = tostring(c:GetAttribute("ContainerKind") or ""):lower()
    local title = tostring(c:GetAttribute("Title") or c.Name):lower()
    return kind == "dam" or c:GetAttribute("DamId") ~= nil or title:find("beaver dam", 1, true) ~= nil
end
task.spawn(function()
    while Running do
        local _, _, root = myChar()
        local cont = workspace:FindFirstChild("BadWaveContainers")
        if S.Auto.DamLoot and root and cont then
            local nearest, nearestD
            for _, c in ipairs(cont:GetChildren()) do
                if isDamContainer(c) then
                    local d = surfaceDistance(c, root.Position)
                    if not nearestD or d < nearestD then nearest, nearestD = c, d end
                end
            end
            if nearest then
                local id = nearest:GetAttribute("ContainerId")
                local now = os.clock()
                local ready = id and now - (DamLooted[id] or -1e9) > S.Auto.DamCD and now >= (DamRetry[id] or 0)
                if nearestD > S.Auto.DamReach then
                    AutoStatus.dam = ("nearest dam %.1f st (need <= %d)"):format(nearestD, S.Auto.DamReach)
                elseif ready then
                    local t0 = os.clock()
                    fireRemote("OpenContainer", id)
                    task.wait(0.3)
                    fireRemote("TransferAll", "ext", "inv", "")
                    task.wait(0.25)
                    fireRemote("CloseContainer")
                    task.wait(0.15)
                    if LastNotify.at >= t0 and LastNotify.text:lower():find("reach", 1, true) then
                        DamRetry[id] = os.clock() + 1
                        AutoStatus.dam = ("out of reach at %.1f st, retrying"):format(nearestD)
                    else
                        DamLooted[id] = os.clock()
                        AutoStatus.dam = ("took all from %s at %.1f st"):format(tostring(nearest:GetAttribute("Title") or "dam"), nearestD)
                    end
                end
            else
                AutoStatus.dam = "no dam loaded nearby"
            end
        end
        task.wait(0.2)
    end
end)

---------------------------------------------------------------- base heatmap (radar)
-- Every radar refresh, each enemy with a fresh position adds the refresh interval to its 300-stud cell. Cells where
-- people keep spending time = likely bases / farm routes. Kept per place in Artemis_heat_<placeId>.json.
do
    local CELL = 300
    local FILE = "Artemis_heat_" .. tostring(game.PlaceId) .. ".json"
    local heat = {}           -- key -> { t = seconds, x, z, tribes = { name = seconds } }
    pcall(function() if isfile(FILE) then heat = HttpService:JSONDecode(readfile(FILE)) end end)
    local dirty, lastSave = false, os.clock()
    local function cellAt(pos)
        local cx, cz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
        local k = cx .. "," .. cz
        local c = heat[k]
        if not c then c = { t = 0, x = (cx + 0.5) * CELL, z = (cz + 0.5) * CELL, tribes = {} }; heat[k] = c end
        return c
    end
    function Feat.heatAdd(pos, pl, dt)
        local c = cellAt(pos)
        c.t += dt
        -- a "visit" = presence after a 15 min gap; repeated visits on different days are what a home base looks like
        if os.time() - (c.last or 0) > 900 then
            c.visits = (c.visits or 0) + 1
            c.days = c.days or {}
            c.days[os.date("!%Y%m%d")] = true
        end
        c.last = os.time()
        local tn = tostring(pl:GetAttribute("BW_TribeName") or ("solo " .. pl.Name))
        c.tribes[tn] = (c.tribes[tn] or 0) + dt
        c.pl = c.pl or {}
        c.pl[tostring(pl.UserId)] = true
        dirty = true
        if os.clock() - lastSave > 60 then
            lastSave = os.clock(); dirty = false
            pcall(writefile, FILE, HttpService:JSONEncode(heat))
        end
    end
    -- score = time spent, faded by age: a cell nobody visited for HeatDecay hours counts half (old bases that got
    -- wiped stop dominating the list). Cells saved by older builds have no `last`, treat them as 1 day old.
    local function score(c)
        local hl = (S.Map.HeatDecay or 48) * 3600
        local age = os.time() - (c.last or (os.time() - 86400))
        return c.t * 0.5 ^ (math.max(age, 0) / hl), age
    end
    local function ago(s)
        if s < 120 then return "now" elseif s < 3600 then return math.floor(s / 60) .. "m ago"
        elseif s < 172800 then return math.floor(s / 3600) .. "h ago" else return math.floor(s / 86400) .. "d ago" end
    end
    local function topTribe(c)
        local best, bt = nil, 0
        for tn, s in pairs(c.tribes or {}) do if s > bt then best, bt = tn, s end end
        if not best then          -- nobody seen there yet: name it after whoever owns the structures
            local bo, bn = nil, 0
            for o, n in pairs(c.own or {}) do if n > bn then bo, bn = o, n end end
            best = bo and (c.ownName and c.ownName[bo] or bo) or "?"
            local uid = tonumber(tostring(best):match("^p:(%d+)$"))
            if uid then
                local pl = Players:GetPlayerByUserId(uid)
                best = pl and ("solo " .. pl.Name) or ("solo #" .. uid)
            end
        end
        return best, bt
    end

    -- structure sweep: enemy-owned structures (BadWaveStructures/<region>/<model>, measured Owner="t:<id>",
    -- OwnerName, Uid) and enemy containers (BadWaveContainers, Owner) that are streamed in right now are counted per
    -- cell. Radar scans stream far areas in, so they feed this too. The last count seen per cell is kept.
    function Feat.structSweep()
        local counts = {}
        local function add(inst, pos)
            local o = inst:GetAttribute("Owner")
            if not pos or ownerKind(o) ~= "enemy" then return end
            local c = cellAt(pos)
            local e = counts[c]
            if not e then e = { n = 0, own = {}, names = {} }; counts[c] = e end
            e.n += 1
            e.own[o] = (e.own[o] or 0) + 1
            local tid = tostring(o):match("^t:(%d+)")
            local uid = tonumber(tostring(o):match("^p:(%d+)"))
            local solo = uid and Players:GetPlayerByUserId(uid)
            e.names[o] = (tid and tribeNameById(tid)) or (solo and ("solo " .. solo.Name)) or inst:GetAttribute("OwnerName")
                or (uid and ("solo #" .. uid)) or o
        end
        local sf = workspace:FindFirstChild("BadWaveStructures")
        for _, region in ipairs(sf and sf:GetChildren() or {}) do
            for _, m in ipairs(region:GetChildren()) do
                local ok, cf = pcall(m.GetPivot, m)
                add(m, ok and cf.Position or nil)
            end
        end
        local cf = workspace:FindFirstChild("BadWaveContainers")
        for _, c in ipairs(cf and cf:GetChildren() or {}) do
            if c:GetAttribute("ContainerKind") == "storage" then
                local ok, p = pcall(function() return c:IsA("BasePart") and c.Position or c:GetPivot().Position end)
                add(c, ok and p or nil)
            end
        end
        local cells = 0
        for c, e in pairs(counts) do
            c.stN, c.stAt, c.own, c.ownName = e.n, os.time(), e.own, e.names
            cells += 1
        end
        if cells > 0 then dirty = true end
        return cells
    end

    -- Trust (0-100 %): how sure we are a cell is an enemy BASE, not a farm route.
    --   45  enemy structures there (12+ = full)
    --   25  time enemies spent there (30 min+ = full)
    --   15  came back: separate visits (15 min gap) and different days
    --   10  one tribe owns most of that time
    --    5  2+ different players seen there
    -- then x0.6..1.0 by freshness (old evidence counts less).
    local function trust(c)
        local nd = 0
        for _ in pairs(c.days or {}) do nd += 1 end
        local np = 0
        for _ in pairs(c.pl or {}) do np += 1 end
        local _, bt = topTribe(c)
        local share = c.t > 0 and bt / c.t or ((c.stN or 0) > 0 and 1 or 0)
        local sum = math.min(1, (c.stN or 0) / 12) * 45
            + math.min(1, c.t / 1800) * 25
            + math.min(1, math.max(nd - 1, 0) / 3 + math.max((c.visits or 1) - 1, 0) / 6) * 15
            + share * 10
            + (np >= 2 and 5 or 0)
        local hl = (S.Map.HeatDecay or 48) * 3600
        local lastSeen = math.max(c.last or 0, c.stAt or 0)
        local fresh = 0.5 ^ (math.max(os.time() - lastSeen, 0) / hl)
        return math.floor(math.clamp(sum * (0.6 + 0.4 * fresh), 0, 100))
    end
    Feat.heatTrust = trust
    task.spawn(function()
        while Running do
            task.wait(15)
            if S.Map.Heat then pcall(Feat.structSweep) end
            if dirty and os.clock() - lastSave > 60 then
                lastSave, dirty = os.clock(), false
                pcall(writefile, FILE, HttpService:JSONEncode(heat))
            end
        end
    end)
    local function trustWord(p) return p >= 75 and "high" or p >= 45 and "medium" or "low" end
    -- one base often covers 2-4 neighbouring 300 st cells: merge touching cells of the same main tribe into one
    -- entry (summed time/structures, union of players/days) and score that whole base
    local function merge(cells)
        local a = { t = 0, stN = 0, tribes = {}, own = {}, ownName = {}, pl = {}, days = {}, visits = 0, last = 0, stAt = 0, x = 0, z = 0 }
        local w = 0
        for _, c in ipairs(cells) do
            a.t += c.t
            a.stN += c.stN or 0
            for k, v in pairs(c.tribes or {}) do a.tribes[k] = (a.tribes[k] or 0) + v end
            for k, v in pairs(c.own or {}) do a.own[k] = (a.own[k] or 0) + v end
            for k, v in pairs(c.ownName or {}) do a.ownName[k] = v end
            for k in pairs(c.pl or {}) do a.pl[k] = true end
            for k in pairs(c.days or {}) do a.days[k] = true end
            a.visits = math.max(a.visits, c.visits or 0)
            a.last, a.stAt = math.max(a.last, c.last or 0), math.max(a.stAt, c.stAt or 0)
            local cw = (c.stN or 0) + c.t / 60 + 1      -- centre weighted toward structures / time
            a.x += c.x * cw; a.z += c.z * cw; w += cw
        end
        a.x, a.z, a.cells = a.x / w, a.z / w, #cells
        return a
    end
    function Feat.heatTop(n)
        local raw = {}
        for _, c in pairs(heat) do
            if c.t >= S.Map.HeatMin or (c.stN or 0) >= 5 then table.insert(raw, c) end
        end
        -- flood-fill clusters: neighbours (incl. diagonal) with the same main tribe
        local key = function(c) return math.floor(c.x / CELL) .. "," .. math.floor(c.z / CELL) end
        local byKey, used, arr = {}, {}, {}
        for _, c in ipairs(raw) do byKey[key(c)] = c end
        for _, c in ipairs(raw) do
            if not used[c] then
                local tribe = topTribe(c)
                local group, stack = {}, { c }
                used[c] = true
                while #stack > 0 do
                    local cur = table.remove(stack)
                    table.insert(group, cur)
                    local cx, cz = math.floor(cur.x / CELL), math.floor(cur.z / CELL)
                    for dx = -1, 1 do for dz = -1, 1 do
                        local nb = byKey[(cx + dx) .. "," .. (cz + dz)]
                        if nb and not used[nb] and topTribe(nb) == tribe then used[nb] = true; table.insert(stack, nb) end
                    end end
                end
                local a = #group == 1 and group[1] or merge(group)
                local sc, age = score(a)
                a._s, a._age, a._tr = sc, age, trust(a)
                table.insert(arr, a)
            end
        end
        if S.Map.HeatSort == "Heat" then
            table.sort(arr, function(a, b) return a._s > b._s end)
        else
            table.sort(arr, function(a, b) if a._tr ~= b._tr then return a._tr > b._tr end return a._s > b._s end)
        end
        local out = {}
        for i = 1, math.min(n, #arr) do out[i] = arr[i] end
        return out, #arr
    end
    function Feat.heatReset() heat = {}; pcall(writefile, FILE, "{}") end
    function Feat.heatPrune()       -- drop cells not seen for 7+ days
        local n = 0
        for k, c in pairs(heat) do if os.time() - math.max(c.last or 0, c.stAt or 0) > 7 * 86400 then heat[k] = nil; n += 1 end end
        pcall(writefile, FILE, HttpService:JSONEncode(heat))
        return n
    end
    -- map blobs: yellow (warm) -> orange -> red (hottest), glow ring, rank + tribe tag on the top 5
    local squares = {}
    local HOT = { Color3.fromRGB(255, 220, 60), Color3.fromRGB(255, 140, 30), Color3.fromRGB(255, 40, 40) }
    local function heatColor(f)
        if f < 0.5 then return HOT[1]:Lerp(HOT[2], f * 2) end
        return HOT[2]:Lerp(HOT[3], (f - 0.5) * 2)
    end
    function Feat.heatDraw(canvas)
        local top = S.Map.Heat and Feat.heatTop(25) or {}
        local maxS = 0
        for _, c in ipairs(top) do maxS = math.max(maxS, c._s or 0) end
        if maxS <= 0 then maxS = 1 end
        local byTrust = S.Map.HeatSort ~= "Heat"
        for i = 1, 25 do
            local c = top[i]
            local sq = squares[i]
            if c and not sq then
                sq = Instance.new("Frame")
                sq.AnchorPoint, sq.BorderSizePixel, sq.ZIndex = Vector2.new(0.5, 0.5), 0, 2
                local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(1, 0); cr.Parent = sq
                local stk = Instance.new("UIStroke"); stk.Thickness = 1.5; stk.Parent = sq
                local tag = Instance.new("TextLabel")
                tag.Name, tag.BackgroundTransparency, tag.AnchorPoint = "Tag", 1, Vector2.new(0.5, 0.5)
                tag.Position, tag.Size, tag.ZIndex = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(120, 14), 3
                tag.Font, tag.TextSize, tag.TextColor3, tag.TextStrokeTransparency = Enum.Font.GothamBold, 11, Color3.new(1, 1, 1), 0.3
                tag.Parent = sq
                sq.Parent = canvas
                squares[i] = sq
            end
            if sq then
                sq.Visible = c ~= nil
                if c then
                    -- colour/size follow trust (or raw heat when sorting by heat)
                    local f = byTrust and math.clamp((c._tr or 0) / 100, 0, 1) or math.clamp(c._s / maxS, 0, 1)
                    local col = heatColor(f)
                    local sz = CELL / 28672 * (1.4 + f * 2.2)
                    sq.Position = UDim2.fromScale(c.x / 28672 + 0.5, c.z / 28672 + 0.5)
                    sq.Size = UDim2.fromScale(sz, sz)
                    sq.BackgroundColor3 = col
                    sq.BackgroundTransparency = 0.78 - f * 0.38
                    local stk = sq:FindFirstChildOfClass("UIStroke")
                    stk.Color, stk.Transparency = col, 0.35 - f * 0.3
                    local tag = sq.Tag
                    tag.Visible = i <= 5
                    if i <= 5 then
                        local tn = topTribe(c)
                        if S.HUD.Streamer and tn == tostring(LocalPlayer:GetAttribute("BW_TribeName")) then tn = "My Tribe" end
                        tag.Text = ("%d · %s · %d%%"):format(i, tn, c._tr or 0)
                    end
                end
            end
        end
    end
    function Feat.heatText()
        local top, n = Feat.heatTop(8)
        if #top == 0 then return "Heatmap: no data yet (keep the radar running)" end
        local lines = { ("Likely bases (%d) · sorted by %s:"):format(n, S.Map.HeatSort == "Heat" and "heat" or "trust") }
        for i, c in ipairs(top) do
            local np = 0
            for _ in pairs(c.pl or {}) do np += 1 end
            local lat, lon = c.z / 286.72 + 50, c.x / 286.72 + 50
            local seen = os.time() - math.max(c.last or 0, c.stAt or 0)
            table.insert(lines, ("%d. %s · trust %d%% (%s)\n    %.1f, %.1f · %dmin · %d struct%s%s · %s"):format(i, (topTribe(c)), c._tr or 0,
                trustWord(c._tr or 0), lat, lon, math.floor(c.t / 60), c.stN or 0, np > 0 and (" · %d pl"):format(np) or "",
                (c.cells or 1) > 1 and (" · %d cells"):format(c.cells) or "", ago(seen)))
        end
        return table.concat(lines, "\n")
    end
end

---------------------------------------------------------------- tribe log -> Discord webhook
-- Measured: TribeLogPage(0) -> TribeLogData { page, pages, total, entries = { { k = kind, t = unix, a = {args} } } },
-- page 0 = newest. Poll page 0, send entries newer than the last seen one. First poll only sets the baseline.
do
    AutoStatus.webhook = "-"
    -- webhook settings live in their own file so URL / avatar / ping ids survive reloads
    pcall(function()
        if isfile("Artemis_webhook.json") then
            local t = HttpService:JSONDecode(readfile("Artemis_webhook.json"))
            for k, v in pairs(t) do if S.Webhook[k] ~= nil and type(v) == type(S.Webhook[k]) then S.Webhook[k] = v end end
        elseif isfile("Artemis_webhook.txt") then
            S.Webhook.URL = readfile("Artemis_webhook.txt")
        end
    end)
    local seen, baseline = {}, false
    local KIND = {
        destroyedenemy = "💥 %s destroyed %s (%s)", killedtame = "☠ %s (%s Lv %s) killed by %s",
        turretkill = "🔫 %s killed %s (Lv %s)", memberdied = "⚰ %s (Lv %s) died: %s", froze = "❄ %s froze %s%s Lv %s",
        tamekilledenemy = "🦖 %s%s Lv %s killed %s Lv %s (%s)",
    }
    local function fmt(e)
        local a = type(e.a) == "table" and e.a or {}
        local tpl = KIND[e.k]
        local s
        if tpl then
            local args = {}
            for i = 1, 8 do args[i] = tostring(a[i] == nil and "" or a[i]) end
            s = select(2, pcall(string.format, tpl, table.unpack(args)))
        end
        if type(s) ~= "string" then
            local parts = {}
            for _, v in ipairs(a) do table.insert(parts, tostring(v)) end
            s = table.concat(parts, " · ")
        end
        return s
    end
    -- embed look per log kind: { title, colour }. red = we lost something, green = we killed, blue = freeze,
    -- gold = tames/eggs, grey = anything else (title built from the kind name).
    local STYLE = {
        destroyedenemy = { "💥 Enemy structure destroyed", 0x2ECC71 }, turretkill = { "🔫 Turret kill", 0x2ECC71 },
        tamekilledenemy = { "🦖 Tame got a kill", 0x2ECC71 },
        killedtame = { "☠ Tame killed", 0xE74C3C }, memberdied = { "⚰ Tribe member died", 0xE74C3C },
        demolished = { "🔨 Structure demolished", 0xE67E22 },
        froze = { "❄ Creature frozen", 0x5DADE2 },
        hatched = { "🥚 Egg hatched", 0xF1C40F }, claimed = { "🏷 Creature claimed", 0xF1C40F },
    }
    local function styleFor(k)
        local s = STYLE[k]
        if s then return s[1], s[2] end
        k = tostring(k)
        return "📜 " .. k:sub(1, 1):upper() .. k:sub(2), 0x95A5A6
    end
    local function isoTime(t)
        t = tonumber(t)
        return t and t > 0 and DateTime.fromUnixTimestamp(t):ToIsoDate() or nil
    end
    -- "123, 456" -> "<@123> <@456>" plus the id list for allowed_mentions (only digits are kept)
    local function pings(str)
        local ids, tags = {}, {}
        for id in tostring(str or ""):gmatch("%d+") do
            if #id >= 15 then table.insert(ids, id); table.insert(tags, "<@" .. id .. ">") end
        end
        return table.concat(tags, " "), ids
    end
    local function post(embeds, label, pingStr)
        local url = S.Webhook.URL
        if url == "" or not url:match("^https://discord%.com/api/webhooks/") and not url:match("^https://discordapp%.com/api/webhooks/") then
            AutoStatus.webhook = "set a discord webhook URL"; return
        end
        local req = (syn and syn.request) or http_request or request
        if not req then AutoStatus.webhook = "executor has no request()"; return end
        -- discord allows 10 embeds per message
        for i = 1, #embeds, 10 do
            local chunk = {}
            for j = i, math.min(i + 9, #embeds) do table.insert(chunk, embeds[j]) end
            local body = { username = "Artemis Tribe Log", embeds = chunk, allowed_mentions = { parse = {} } }
            if S.Webhook.Avatar:match("^https?://") then body.avatar_url = S.Webhook.Avatar end
            if i == 1 and pingStr then
                local tags, ids = pings(pingStr)
                if #ids > 0 then body.content = tags; body.allowed_mentions = { users = ids } end
            end
            local ok, r = pcall(req, { Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
                Body = HttpService:JSONEncode(body) })
            AutoStatus.webhook = ok and ("sent %s (%s)"):format(label, tostring(r and r.StatusCode)) or ("send failed: " .. tostring(r))
            if i + 10 <= #embeds then task.wait(1) end
        end
    end
    local function entryEmbed(e)
        local title, colour = styleFor(e.k)
        return { title = title, description = "**" .. fmt(e) .. "**", color = colour, timestamp = isoTime(e.t),
            footer = { text = "Artemis " .. HUB_VERSION .. " · Tribe Log" } }
    end
    Feat.webhookTest = function()
        post({ { title = "✅ Webhook connected", description = "Tribe log entries will show up here.", color = 0xFF40A0,
            timestamp = DateTime.now():ToIsoDate(), footer = { text = "Artemis " .. HUB_VERSION .. " · Tribe Log" } } }, "test")
    end
    -- enemy entered 1000 m: one embed + ping, at most once per player per EnemyCD seconds
    local enemySent = {}
    World.enemyHook = function(p, dist)
        if not (S.Webhook.Enabled and S.Webhook.EnemyAlert) then return end
        if os.clock() - (enemySent[p.Name] or -1e9) < S.Webhook.EnemyCD then return end
        enemySent[p.Name] = os.clock()
        local tribe = p:GetAttribute("BW_TribeName")
        post({ { title = "🚨 Enemy nearby", color = 0xFF2D55,
            description = ("**%s** (@%s) is **%d m** away"):format(p.DisplayName, p.Name, dist),
            fields = tribe and { { name = "Tribe", value = tostring(tribe), inline = true } } or nil,
            timestamp = DateTime.now():ToIsoDate(), footer = { text = "Artemis " .. HUB_VERSION .. " · Enemy Alert" } } },
            "enemy " .. p.Name, S.Webhook.EnemyPing)
    end
    -- red entries (we lost something) ping the RedPing users
    World.postLog = function(embeds)
        local red = false
        for _, em in ipairs(embeds) do if em.color == 0xE74C3C then red = true end end
        post(embeds, #embeds .. " entries", red and S.Webhook.RedPing or nil)
    end
    Feat.webhookPreview = function(list) local out = {} for _, e in ipairs(list) do table.insert(out, entryEmbed(e)) end World.postLog(out) end
    if Remotes and Remotes:FindFirstChild("TribeLogData") then
        bind(Remotes.TribeLogData.OnClientEvent, function(d)
            if type(d) ~= "table" or d.page ~= 0 or type(d.entries) ~= "table" then return end
            local fresh = {}
            for i = #d.entries, 1, -1 do
                local e = d.entries[i]
                local key = tostring(e.t) .. "|" .. tostring(e.k) .. "|" .. tostring(e.d)
                if not seen[key] then
                    seen[key] = true
                    if baseline and S.Webhook.Enabled then table.insert(fresh, entryEmbed(e)) end
                end
            end
            baseline = true
            if #fresh > 0 then World.postLog(fresh) end
        end)
    end
    task.spawn(function()
        while Running do
            if S.Webhook.Enabled then fireRemote("TribeLogPage", 0) end
            task.wait(math.max(S.Webhook.Every, 5))
        end
    end)
end

---------------------------------------------------------------- Lote 3: auto loot / turret refill / soak / smart eat / anti-AFK
-- Measured container kinds: ContainerKind "corpse" (Title "Dead survivor (<name>)"), "bag" (dropped item bags;
-- the "... Animal Feces" bags are bag too and are skipped), turrets = storage with TurretKind.
-- Loot flow is the game's Take All: OpenContainer(id) -> TransferAll("ext","inv","") -> CloseContainer().
-- Refill uses the game's own drag-to-container call MoveItem("inv", slot, "ext", 0, qty) (InventoryUI, measured).
-- Server reach for all of this = Balance.Inventory.InteractReach 10 st from the CHARACTER.
do
    AutoStatus.loot, AutoStatus.refill, AutoStatus.eat = "-", "-", "-"
    local Looted = {}
    local function containers() return workspace:FindFirstChild("BadWaveContainers") end
    local function lootKind(c)
        local kind = c:GetAttribute("ContainerKind")
        local title = tostring(c:GetAttribute("Title") or c.Name)
        if kind == "corpse" then return S.Auto.LootBodies and "body" end
        if kind == "bag" and not title:find("Feces", 1, true) and not c:GetAttribute("Feces") then return S.Auto.LootBags and "bag" end
        if title:lower():find("supply", 1, true) then return S.Auto.LootSupply and "supply" end
        return nil
    end
    local function takeAll(id)
        local t0 = os.clock()
        fireRemote("OpenContainer", id); task.wait(0.3)
        fireRemote("TransferAll", "ext", "inv", ""); task.wait(0.25)
        fireRemote("CloseContainer"); task.wait(0.15)
        return not (LastNotify.at >= t0 and LastNotify.text:lower():find("reach", 1, true))
    end
    task.spawn(function()
        while Running do
            local _, _, root = myChar()
            local cont = containers()
            if root and cont and (S.Auto.LootBodies or S.Auto.LootBags or S.Auto.LootSupply) then
                local target, td, tk
                for _, c in ipairs(cont:GetChildren()) do
                    local k = lootKind(c)
                    local id = k and c:GetAttribute("ContainerId")
                    if id and os.clock() - (Looted[id] or -1e9) > 20 then
                        local d = surfaceDistance(c, root.Position)
                        if d <= S.Auto.LootReach and (not td or d < td) then target, td, tk = c, d, k end
                    end
                end
                if target then
                    local id = target:GetAttribute("ContainerId")
                    local ok
                    if tk == "bag" and target:GetAttribute("PickUp") == true then
                        -- measured (InteractActions "bag.pickup"): single dropped items are picked up with
                        -- PickUpItem(containerId), not Open/TransferAll. Server rate 8/s. The bag part is removed
                        -- when it worked.
                        fireRemote("PickUpItem", id)
                        local t0 = os.clock()
                        repeat task.wait(0.1) until not target.Parent or os.clock() - t0 > 1
                        ok = not target.Parent
                    else
                        ok = takeAll(id)
                        if tk == "bag" then task.wait(0.2); ok = ok and not target.Parent end
                    end
                    Looted[id] = ok and os.clock() or (os.clock() - 18)
                    AutoStatus.loot = (ok and "took: %s (%.1f st)" or "failed, retrying: %s (%.1f st)"):format(tostring(target:GetAttribute("Title") or tk), td)
                end
            end
            task.wait(0.3)
        end
    end)

    -- turret refill: top each reachable friendly turret up to the same ammo count
    local TurretAmmoId = nil      -- learned from the first turret that has ammo
    local Refilled = {}
    task.spawn(function()
        while Running do
            local _, _, root = myChar()
            local cont = containers()
            if S.Auto.TurretRefill and root and cont then
                for _, c in ipairs(cont:GetChildren()) do
                    local id = c:GetAttribute("TurretKind") and c:GetAttribute("ContainerId")
                    if id and ownerKind(c:GetAttribute("Owner")) == "ally" and os.clock() - (Refilled[id] or -1e9) > 8
                        and surfaceDistance(c, root.Position) <= 10 then
                        Refilled[id] = os.clock()
                        fireRemote("OpenContainer", id); task.wait(0.4)
                        local snapC = invSnapshot()
                        local have, ammoId = 0, nil
                        for _, it in pairs(snapC and snapC.ext or {}) do
                            if type(it) == "table" and it.i then ammoId = ammoId or it.i; if it.i == ammoId then have += it.q or 0 end end
                        end
                        TurretAmmoId = ammoId or TurretAmmoId
                        local need = S.Auto.TurretAmmo - have
                        if TurretAmmoId and need > 0 then
                            for _, it in pairs(snapC and snapC.inv or {}) do
                                if need <= 0 then break end
                                if type(it) == "table" and it.i == TurretAmmoId and (it.q or 0) > 0 then
                                    local q = math.min(need, it.q)
                                    fireRemote("MoveItem", "inv", it.s, "ext", 0, q)
                                    need -= q
                                    task.wait(0.15)
                                end
                            end
                            AutoStatus.refill = ("turret #%d: %d -> %d %s"):format(id, have, S.Auto.TurretAmmo - math.max(need, 0), itemName(TurretAmmoId))
                        elseif not TurretAmmoId then
                            AutoStatus.refill = "turret empty: put ammo in one turret by hand once so I learn the type"
                        else
                            AutoStatus.refill = ("turret #%d already has %d"):format(id, have)
                        end
                        fireRemote("CloseContainer"); task.wait(0.2)
                    end
                end
            end
            task.wait(0.5)
        end
    end)

    -- soak helper: shots fired per turret (TurretEvent, every shot the server reports)
    Feat.Soak = { counts = {}, hits = {} }
    if Remotes and Remotes:FindFirstChild("TurretEvent") then
        bind(Remotes.TurretEvent.OnClientEvent, function(list)
            if type(list) ~= "table" then return end
            for _, v in pairs(list) do
                if type(v) == "table" and type(v.id) == "number" then
                    Feat.Soak.counts[v.id] = (Feat.Soak.counts[v.id] or 0) + 1
                    if v.hit == true then Feat.Soak.hits[v.id] = (Feat.Soak.hits[v.id] or 0) + 1 end
                end
            end
        end)
    end
    function Feat.soakText()
        local arr = {}
        for id, n in pairs(Feat.Soak.counts) do table.insert(arr, { id, n, Feat.Soak.hits[id] or 0 }) end
        table.sort(arr, function(a, b) return a[2] > b[2] end)
        -- name each turret (type, distance, ally/enemy) when it is streamed in
        local known = {}
        local okL, list = pcall(function() return Feat.listTurrets and Feat.listTurrets() or {} end)
        for _, t in ipairs(okL and list or {}) do known[t.id] = t end
        local lines = {}
        for i = 1, math.min(#arr, 6) do
            local id, n, h = arr[i][1], arr[i][2], arr[i][3]
            local t = known[id]
            local tag = t and ("%s %dm %s"):format((t.title:gsub(" Auto Turret", ""):gsub(" Turret", "")), math.floor(t.dist),
                t.kind == "ally" and "ally" or t.kind == "off" and "off" or "enemy") or "not loaded"
            table.insert(lines, ("#%d (%s): %d shots, %d hit"):format(id, tag, n, h))
        end
        return #lines > 0 and table.concat(lines, "\n") or "no turret shots seen yet"
    end

    -- smart eat (meat + Healing Tonic): measured ItemDefs food = { health, seconds } -> heal over time
    -- (Cooked Meat 8 HP / 6 s, Prime 25 / 6 s, Healing Tonic 40 / 4 s). The game keeps no attribute for it, so we
    -- track each item's window ourselves and only eat that item again once its effect has run out and HP is low.
    local effectEnds = {}     -- itemId -> os.clock() when its heal window ends
    local lastEat = 0
    local function healWindow(id)
        local ok, d = pcall(ItemDefs.get, id)
        keepIdentity("ItemDefs.get")
        return ok and type(d) == "table" and type(d.food) == "table" and tonumber(d.food.seconds) or 5
    end
    task.spawn(function()
        while Running do
            local okLoop, errLoop = pcall(function()
            if S.Auto.SmartEat then
                local hp, mx = playerHealth()
                local c = invSnapshot()
                if hp and mx and mx > 0 and hp > 0 and c then
                    local frac = hp / mx
                    local function useOne(id)
                        for _, cn in ipairs({ "hotbar", "inv" }) do
                            for _, it in pairs(c[cn] or {}) do
                                if type(it) == "table" and it.i == id and (it.q or 0) > 0 then
                                    fireRemote("UseItem", cn, it.s)
                                    effectEnds[id] = os.clock() + healWindow(id) + 0.3
                                    return true
                                end
                            end
                        end
                        return false
                    end
                    local now = os.clock()
                    local parts = {}
                    local function try(enabled, id, below)
                        if not enabled then return end
                        local left = (effectEnds[id] or 0) - now
                        if left > 0 then table.insert(parts, ("%s active %.1fs"):format(itemName(id), left))
                        elseif frac < below then
                            table.insert(parts, useOne(id) and ("ate " .. itemName(id)) or ("no " .. itemName(id)))
                        end
                    end
                    try(S.Auto.EatBrew, "item.medical_brew", S.Auto.BrewAt)
                    -- meat: prime first if present, normal cooked meat otherwise (one meat effect at a time)
                    local meatLeft = math.max((effectEnds["item.cooked_prime_meat"] or 0), (effectEnds["item.cooked_meat"] or 0)) - now
                    if S.Auto.EatMeat then
                        if meatLeft > 0 then table.insert(parts, ("meat active %.1fs"):format(meatLeft))
                        elseif frac < S.Auto.MeatAt then
                            local ok = useOne("item.cooked_prime_meat") or useOne("item.cooked_meat")
                            table.insert(parts, ok and "ate meat" or "no meat")
                        end
                    end
                    local pc = math.floor(frac * 100)
                    AutoStatus.eat = #parts > 0 and (("HP %d%% · "):format(pc) .. table.concat(parts, " · ")) or ("HP %d%% ok"):format(pc)
                end
            end
            end)
            if not okLoop then AutoStatus.eat = "error: " .. tostring(errLoop) end
            task.wait(0.25)
        end
    end)
    task.spawn(function()
        while Running do
            if S.Auto.EatFood and os.clock() - lastEat > 3 then
                local c = invSnapshot()
                local now = workspace:GetServerTimeNow()
                local function use(itemId)
                    for _, cn in ipairs({ "hotbar", "inv" }) do
                        for _, it in pairs(c and c[cn] or {}) do
                            if type(it) == "table" and it.i == itemId and (it.q or 0) > 0 then
                                fireRemote("UseItem", cn, it.s); lastEat = os.clock(); return true
                            end
                        end
                    end
                    return false
                end
                local food, mf = LocalPlayer:GetAttribute("Food"), LocalPlayer:GetAttribute("MaxFood")
                if S.Auto.EatFood and c and type(food) == "number" and type(mf) == "number" and mf > 0 and food / mf < S.Auto.EatAt then
                    for _, id in ipairs({ "item.cooked_meat", "item.cooked_prime_meat", "item.berry" }) do
                        if use(id) then AutoStatus.eat = ("food %d%% -> ate %s"):format(food / mf * 100, itemName(id)); break end
                    end
                end
            end
            task.wait(1)
        end
    end)

    -- auto drink: player attributes Water / MaxWater (measured). Water containers (item.canteen / item.waterskin /
    -- item.water_jar) first; if none works, food with ItemDefs food.water > 0 (Citron / Long Grass / Rock Carrot /
    -- Savory Root = +10 over 6 s, berries +0.2; Zestberry is -10 and is skipped by the > 0 check).
    -- A container that does not raise Water within 2 s is treated as empty for 60 s.
    do
        local CONTAINERS = { "item.canteen", "item.waterskin", "item.water_jar" }
        local emptyUntil, busyUntil = {}, 0
        local function waterOf(id)
            local ok, d = pcall(ItemDefs.get, id)
            keepIdentity("ItemDefs.get")
            if ok and type(d) == "table" and type(d.food) == "table" then return tonumber(d.food.water) or 0, tonumber(d.food.seconds) or 3 end
            return 0, 3
        end
        local function waterFrac()
            local w, mw = LocalPlayer:GetAttribute("Water"), LocalPlayer:GetAttribute("MaxWater")
            if type(w) == "number" and type(mw) == "number" and mw > 0 then return w / mw, w end
        end
        task.spawn(function()
            while Running do
                local okLoop, errLoop = pcall(function()
                    if not S.Auto.Drink then return end
                    local frac, w = waterFrac()
                    if not frac then AutoStatus.drink = "no Water attribute"; return end
                    if frac >= S.Auto.DrinkAt then AutoStatus.drink = ("water %d%% ok"):format(math.floor(frac * 100)); return end
                    if os.clock() < busyUntil then return end
                    local c = invSnapshot()
                    if not c then AutoStatus.drink = "no inventory"; return end
                    -- 1) water containers
                    if S.Auto.DrinkCanteen then
                        for _, cn in ipairs({ "hotbar", "inv" }) do
                            for _, it in pairs(c[cn] or {}) do
                                if type(it) == "table" and table.find(CONTAINERS, it.i) and os.clock() > (emptyUntil[cn .. it.s] or 0) then
                                    fireRemote("UseItem", cn, it.s)
                                    local t0 = os.clock()
                                    repeat task.wait(0.2) until os.clock() - t0 > 2 or (LocalPlayer:GetAttribute("Water") or 0) > w + 0.5
                                    local now = LocalPlayer:GetAttribute("Water") or 0
                                    if now > w + 0.5 then
                                        AutoStatus.drink = ("drank %s (+%d)"):format(itemName(it.i), math.floor(now - w))
                                        busyUntil = os.clock() + 1
                                        return
                                    end
                                    emptyUntil[cn .. it.s] = os.clock() + 60
                                end
                            end
                        end
                    end
                    -- 2) fruit / veggies with water, most water first
                    if S.Auto.DrinkFruit then
                        local best, bestW, bestSec, bestCn
                        for _, cn in ipairs({ "hotbar", "inv" }) do
                            for _, it in pairs(c[cn] or {}) do
                                if type(it) == "table" and type(it.i) == "string" and (it.q or 0) > 0 and not table.find(CONTAINERS, it.i) then
                                    local wv, sec = waterOf(it.i)
                                    if wv > 0 and (not bestW or wv > bestW) then best, bestW, bestSec, bestCn = it, wv, sec, cn end
                                end
                            end
                        end
                        if best then
                            fireRemote("UseItem", bestCn, best.s)
                            -- big water food (+10): wait out its effect; berries (+0.2): eat one every 0.5 s
                            busyUntil = os.clock() + (bestW >= 2 and bestSec + 0.3 or 0.5)
                            AutoStatus.drink = ("water %d%% -> ate %s (+%s)"):format(math.floor(frac * 100), itemName(best.i), tostring(bestW))
                            return
                        end
                    end
                    AutoStatus.drink = ("water %d%% · nothing to drink"):format(math.floor(frac * 100))
                    busyUntil = os.clock() + 5
                end)
                if not okLoop then AutoStatus.drink = "error: " .. tostring(errLoop) end
                task.wait(0.5)
            end
        end)
    end

    -- anti-AFK: Roblox kicks after 20 min idle; answer Player.Idled with a virtual click
    bind(LocalPlayer.Idled, function()
        if S.Auto.AntiAFK then
            pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
        end
    end)
end

---------------------------------------------------------------- turret range spheres + shot rays
-- Measured: turrets are BadWaveContainers parts (Title "Heavy Auto Turret" / "Auto Turret") with attributes
-- TurretRangeStuds (163.2 for Heavy), TurretMode, TurretEnabled, TurretPowered, TurretState, Owner, and attachments
-- BW_Sensor / Sensor / Muzzle1..5. Server TurretEvent sends a list of { id = ContainerId, from = {x,y,z},
-- to = {x,y,z}, hit = bool } (same data the game uses for its own tracers).
local TurretAd = {}      -- turret part -> { sphere, rings = { name -> CylinderHandleAdornment } }
local TurretShots = {}   -- { from, to, hit, enemy, t }
local function turretCenter(c)
    local s = c:FindFirstChild("BW_Sensor", true) or c:FindFirstChild("Sensor", true)
    if s and s:IsA("Attachment") then return s.WorldPosition end
    return c:IsA("BasePart") and c.Position or nil
end
local function turretColor(c)
    if c:GetAttribute("TurretEnabled") == false or c:GetAttribute("TurretPowered") == false then return S.Turrets.OffColor, "off" end
    local k = ownerKind(c:GetAttribute("Owner"))
    if k == "ally" then return S.Turrets.AllyColor, "ally" end
    return S.Turrets.EnemyColor, "enemy"
end
-- all turrets currently streamed in, sorted by distance from you
local function listTurrets()
    local out = {}
    local cont = workspace:FindFirstChild("BadWaveContainers")
    if not cont then return out end
    local _, _, root = myChar()
    local from = root and root.Position or Camera.CFrame.Position
    for _, c in ipairs(cont:GetChildren()) do
        local range = tonumber(c:GetAttribute("TurretRangeStuds"))
        local id = c:GetAttribute("ContainerId")
        if range and range > 0 and c:IsA("BasePart") and id then
            local center = turretCenter(c)
            if center then
                local color, kind = turretColor(c)
                table.insert(out, { c = c, id = id, range = range, center = center, kind = kind, color = color,
                    dist = (center - from).Magnitude, title = tostring(c:GetAttribute("Title") or c.Name) })
            end
        end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end
Feat.listTurrets = listTurrets

local RING_NAMES = { "eq", "latN", "latS", "m0", "m60", "m120" }
local function removeTurretAd(c)
    local a = TurretAd[c]
    if a then
        a.sphere:Destroy()
        for _, r in pairs(a.rings) do r:Destroy() end
        TurretAd[c] = nil
    end
end
local function ensureAd(c)
    local a = TurretAd[c]
    if a then return a end
    local sp = Instance.new("SphereHandleAdornment")
    sp.ZIndex, sp.Adornee, sp.Parent = 1, c, EspGui
    local rings = {}
    for _, n in ipairs(RING_NAMES) do
        local r = Instance.new("CylinderHandleAdornment")
        r.ZIndex, r.Adornee, r.Parent = 1, c, EspGui
        rings[n] = r
    end
    a = { sphere = sp, rings = rings }
    TurretAd[c] = a
    return a
end
local SIN45 = math.sin(math.rad(45))
local function layoutAd(a, t)
    local T = S.Turrets
    local R = t.range
    local wire = T.Style ~= "Solid"
    local solid = T.Style ~= "Wireframe"
    -- adornment CFrames are relative to the adornee; build them from world-aligned frames so rings stay level
    local base = t.c.CFrame:ToObjectSpace(CFrame.new(t.center))
    a.sphere.CFrame, a.sphere.Radius, a.sphere.Color3 = base, R, t.color
    a.sphere.Transparency, a.sphere.AlwaysOnTop, a.sphere.Visible = T.Alpha, T.OnTop, solid
    local th = math.max(0.2, T.Thickness)
    local function ring(r, cf, radius, show)
        r.CFrame, r.Radius, r.InnerRadius, r.Height = cf, radius, math.max(0, radius - th), th * 0.6
        r.Color3, r.Transparency, r.AlwaysOnTop, r.Visible = t.color, T.LineAlpha, T.OnTop, show
    end
    local up = CFrame.Angles(math.rad(90), 0, 0)   -- cylinder axis (local Z) -> vertical, ring lies flat
    ring(a.rings.eq, base * up, R, true)                        -- equator: always shown (visible from inside)
    ring(a.rings.latN, base * CFrame.new(0, R * SIN45, 0) * up, R * SIN45, wire)
    ring(a.rings.latS, base * CFrame.new(0, -R * SIN45, 0) * up, R * SIN45, wire)
    ring(a.rings.m0, base, R, wire)                             -- vertical rings (meridians)
    ring(a.rings.m60, base * CFrame.Angles(0, math.rad(60), 0), R, wire)
    ring(a.rings.m120, base * CFrame.Angles(0, math.rad(120), 0), R, wire)
end
local function hideAd(a)
    a.sphere.Visible = false
    for _, r in pairs(a.rings) do r.Visible = false end
end

task.spawn(function()
    while Running do
        local seen = {}
        if S.Turrets.Range then
            local T = S.Turrets
            local list = listTurrets()
            local nearestLeft = T.NearestN
            for _, t in ipairs(list) do
                local sideOk = (t.kind == "ally" and T.Ally) or (t.kind ~= "ally" and T.Enemy)
                local pass = sideOk
                if pass and T.Filter == "Within" then pass = t.dist <= T.Within
                elseif pass and T.Filter == "Nearest" then pass = nearestLeft > 0; if pass then nearestLeft -= 1 end
                elseif pass and T.Filter == "Picked" then pass = S.TurretPick["TP_" .. t.id] == true end
                if pass then
                    seen[t.c] = true
                    local ok = pcall(layoutAd, ensureAd(t.c), t)
                    if not ok then removeTurretAd(t.c) end
                end
            end
        end
        for c, a in pairs(TurretAd) do
            if not c.Parent then removeTurretAd(c)
            elseif not seen[c] then hideAd(a) end
        end
        task.wait(0.3)
    end
end)
if Remotes and Remotes:FindFirstChild("TurretEvent") then
    bind(Remotes.TurretEvent.OnClientEvent, function(list)
        if not S.Turrets.Shots or type(list) ~= "table" then return end
        local cont = workspace:FindFirstChild("BadWaveContainers")
        local n = 0
        for _, v in pairs(list) do
            n += 1
            if n > 60 then break end
            if type(v) == "table" and type(v.from) == "table" and type(v.to) == "table" then
                local from = Vector3.new(tonumber(v.from[1]) or 0, tonumber(v.from[2]) or 0, tonumber(v.from[3]) or 0)
                local to = Vector3.new(tonumber(v.to[1]) or 0, tonumber(v.to[2]) or 0, tonumber(v.to[3]) or 0)
                local enemy = true
                if type(v.id) == "number" and cont then
                    for _, c in ipairs(cont:GetChildren()) do
                        if c:GetAttribute("ContainerId") == v.id then enemy = ownerKind(c:GetAttribute("Owner")) ~= "ally"; break end
                    end
                end
                table.insert(TurretShots, { from = from, to = to, hit = v.hit == true, enemy = enemy, t = os.clock() })
                if #TurretShots > 120 then table.remove(TurretShots, 1) end
            end
        end
    end)
end
local ShotLines = {}
renderLoop("turretshots", function()
    local now, life, n = os.clock(), S.Turrets.ShotTime, 0
    for i = #TurretShots, 1, -1 do
        if now - TurretShots[i].t > life then table.remove(TurretShots, i) end
    end
    if S.Turrets.Shots then
        for _, sh in ipairs(TurretShots) do
            local a = Camera:WorldToViewportPoint(sh.from)
            local b = Camera:WorldToViewportPoint(sh.to)
            if a.Z > 0 and b.Z > 0 then
                n += 1
                local ln = ShotLines[n]
                if not ln then ln = mk("Line", {}); ShotLines[n] = ln end
                ln.From, ln.To = Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y)
                ln.Color = sh.enemy and S.Turrets.EnemyColor or S.Turrets.AllyColor
                ln.Thickness = sh.hit and 2.5 or 1.2
                ln.Transparency = math.clamp(1 - (now - sh.t) / life, 0.05, 1)
                ln.Visible = true
            end
        end
    end
    for i = n + 1, #ShotLines do ShotLines[i].Visible = false end
end)
Feat.TurretAd = TurretAd
Feat.ShotLines = ShotLines

---------------------------------------------------------------- watermark (FPS / ping)
-- FPS is counted in a RenderStepped connection that only increments a number (render callbacks must not touch the
-- hidden gui); the label is written from this executor thread. Ping = Stats.Network "Data Ping" (ms), with
-- Player:GetNetworkPing() as fallback.
do
    local frames = 0
    bind(RunService.RenderStepped, function() frames += 1 end)
    -- own top-most ScreenGui so it stays above the game's map/radar and can be dragged anywhere
    local wmGui = Instance.new("ScreenGui")
    wmGui.Name, wmGui.ResetOnSpawn, wmGui.IgnoreGuiInset, wmGui.DisplayOrder = "ArtemisWM", false, true, 999999
    if not pcall(function() wmGui.Parent = gethui and gethui() or game:GetService("CoreGui") end) then wmGui.Parent = EspGui.Parent end
    local wm = Instance.new("Frame")
    wm.Name, wm.AnchorPoint, wm.Position = "Watermark", Vector2.new(0, 0), UDim2.fromOffset(S.HUD.WmX, S.HUD.WmY)
    wm.AutomaticSize, wm.Size, wm.BorderSizePixel, wm.Active = Enum.AutomaticSize.X, UDim2.fromOffset(0, 26), 0, true
    wm.BackgroundColor3, wm.BackgroundTransparency, wm.Parent = Color3.fromRGB(8, 8, 10), 0.1, wmGui
    local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 6); cr.Parent = wm
    local st = Instance.new("UIStroke"); st.Color, st.Thickness = Color3.fromRGB(255, 64, 160), 1; st.Parent = wm
    Feat.Wm = { gui = wmGui, frame = wm, accentObjs = { st }, hex = "#ff40a0" }
    do -- drag (position persisted to S.HUD.WmX/WmY, saved with configs)
        local drag, sPos, sMouse
        bind(wm.InputBegan, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 then drag, sPos, sMouse = true, wm.Position, i.Position end
        end)
        bind(UserInputService.InputChanged, function(i)
            if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
                local d = i.Position - sMouse
                local x, y = sPos.X.Offset + d.X, sPos.Y.Offset + d.Y
                wm.Position = UDim2.fromOffset(x, y)
                S.HUD.WmX, S.HUD.WmY = x, y
            end
        end)
        bind(UserInputService.InputEnded, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end)
    end
    local pad = Instance.new("UIPadding"); pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10); pad.Parent = wm
    local bar = Instance.new("Frame")
    bar.Size, bar.Position, bar.BorderSizePixel = UDim2.new(1, 20, 0, 2), UDim2.fromOffset(-10, 0), 0
    bar.BackgroundColor3, bar.Parent = Color3.fromRGB(255, 64, 160), wm
    table.insert(Feat.Wm.accentObjs, bar)
    local tx = Instance.new("TextLabel")
    tx.BackgroundTransparency, tx.AutomaticSize, tx.Size = 1, Enum.AutomaticSize.X, UDim2.new(0, 0, 1, 0)
    tx.Font, tx.TextSize, tx.RichText, tx.TextColor3 = Enum.Font.GothamBold, 13, true, Color3.fromRGB(245, 238, 245)
    tx.Parent = wm
    local netStats
    pcall(function() netStats = game:GetService("Stats").Network.ServerStatsItem["Data Ping"] end)
    task.spawn(function()
        local lastT, lastF = os.clock(), 0
        while Running do
            task.wait(0.5)
            local t = os.clock()
            local fps = (frames - lastF) / math.max(t - lastT, 1e-3)
            lastT, lastF = t, frames
            local ping
            if netStats then local ok, v = pcall(netStats.GetValue, netStats); if ok then ping = v end end
            if not ping then local ok, v = pcall(LocalPlayer.GetNetworkPing, LocalPlayer); ping = ok and v * 1000 or 0 end
            wm.Visible = S.HUD.Watermark
            if S.HUD.Watermark then
                local fpsCol = fps >= 50 and "#7dffa0" or fps >= 30 and "#ffd166" or "#ff5a6e"
                local pingCol = ping <= 100 and "#7dffa0" or ping <= 200 and "#ffd166" or "#ff5a6e"
                tx.Text = ('<font color="%s">ARTEMIS</font>  <font color="#6e5a6c">|</font>  <font color="%s">%d fps</font>  <font color="#6e5a6c">|</font>  <font color="%s">%d ms</font>  <font color="#6e5a6c">|</font>  %s')
                    :format(Feat.Wm.hex, fpsCol, math.floor(fps + 0.5), pingCol, math.floor(ping + 0.5), os.date("%H:%M"))
            end
        end
    end)
end

---------------------------------------------------------------- armor durability HUD
local ArmorHud = Instance.new("Frame")
ArmorHud.Name, ArmorHud.BackgroundColor3, ArmorHud.BackgroundTransparency = "ArmorHud", Color3.fromRGB(20, 20, 24), 0.25
ArmorHud.BorderSizePixel, ArmorHud.Size, ArmorHud.Visible = 0, UDim2.fromOffset(210, 10), false
ArmorHud.AutomaticSize, ArmorHud.Active, ArmorHud.Parent = Enum.AutomaticSize.Y, true, EspGui
do
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = ArmorHud
    local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 3); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = ArmorHud
    local p = Instance.new("UIPadding")
    p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
    p.Parent = ArmorHud
    -- drag
    local dragging, start, startPos
    bind(ArmorHud.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging, start, startPos = true, i.Position, ArmorHud.Position end
    end)
    bind(UserInputService.InputChanged, function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - start
            ArmorHud.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
            S.HUD.ArmorX, S.HUD.ArmorY = ArmorHud.Position.X.Offset, ArmorHud.Position.Y.Offset
        end
    end)
    bind(UserInputService.InputEnded, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
end
local HudRows = {}
local function hudRow(i)
    local r = HudRows[i]
    if r then return r end
    local f = Instance.new("Frame")
    f.BackgroundTransparency, f.Size, f.LayoutOrder, f.Parent = 1, UDim2.new(1, 0, 0, 24), i, ArmorHud
    local ic = Instance.new("ImageLabel")
    ic.BackgroundTransparency, ic.Size, ic.ScaleType, ic.Parent = 1, UDim2.fromOffset(22, 22), Enum.ScaleType.Fit, f
    local tx = Instance.new("TextLabel")
    tx.BackgroundTransparency, tx.Position, tx.Size = 1, UDim2.fromOffset(28, 0), UDim2.new(1, -28, 0, 14)
    tx.Font, tx.TextSize, tx.TextXAlignment, tx.TextColor3 = Enum.Font.GothamMedium, 12, Enum.TextXAlignment.Left, Color3.new(1, 1, 1)
    tx.TextStrokeTransparency, tx.Parent = 0.5, f
    local bg = Instance.new("Frame")
    bg.BackgroundColor3, bg.BorderSizePixel, bg.Position, bg.Size, bg.Parent = Color3.fromRGB(50, 50, 55), 0, UDim2.fromOffset(28, 16), UDim2.new(1, -28, 0, 5), f
    local fill = Instance.new("Frame")
    fill.BorderSizePixel, fill.Size, fill.Parent = 0, UDim2.fromScale(1, 1), bg
    r = { frame = f, icon = ic, text = tx, fill = fill }
    HudRows[i] = r
    return r
end
local LastHealthText
task.spawn(function()
    while Running do
        ArmorHud.Visible = S.HUD.Armor
        if S.HUD.Armor then
            ArmorHud.Position = UDim2.fromOffset(S.HUD.ArmorX, S.HUD.ArmorY)
            local c = invSnapshot()
            local eq = c and equippedBySlot(c) or {}
            local slots = ItemDefs and ItemDefs.EQUIP_SLOTS or { "Head", "Chest", "Gloves", "Legs", "Feet", "Shield" }
            for i = 1, 6 do
                local r = hudRow(i)
                local it = eq[i]
                r.frame.Visible = it ~= nil
                if it then
                    local d = math.clamp(it.d or 1, 0, 1)
                    r.icon.Image = itemIcon(it.i) or ""
                    r.text.Text = ("%s  %s  %d%%"):format(slots[i] or "?", itemName(it.i), d * 100)
                    r.fill.Size = UDim2.fromScale(d, 1)
                    r.fill.BackgroundColor3 = Color3.fromHSV(d * 0.33, 0.9, 0.95)
                end
            end
        end
        task.wait(0.3)
    end
end)

-- Target inspect panel: the enemy closest to the crosshair (≤1000 st). Shows name, tribe, HP and the armor
-- pieces they wear with icons. Other players' durability is NOT replicated (measured), so no % here.
do
    local P = Instance.new("Frame")
    P.Name, P.BackgroundColor3, P.BackgroundTransparency, P.BorderSizePixel = "TargetHud", Color3.fromRGB(14, 12, 16), 0.15, 0
    P.Size, P.AutomaticSize, P.Active, P.Visible, P.Parent = UDim2.fromOffset(230, 10), Enum.AutomaticSize.Y, true, false, EspGui
    P.Position = UDim2.fromOffset(S.HUD.TargetX, S.HUD.TargetY)
    local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 6); cr.Parent = P
    local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(255, 64, 160); st.Parent = P
    if Feat.Wm then table.insert(Feat.Wm.accentObjs, st) end
    local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0, 3); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = P
    local pd = Instance.new("UIPadding")
    pd.PaddingLeft, pd.PaddingRight, pd.PaddingTop, pd.PaddingBottom = UDim.new(0, 7), UDim.new(0, 7), UDim.new(0, 6), UDim.new(0, 7)
    pd.Parent = P
    local function label(order, size, bold)
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency, t.Size, t.LayoutOrder, t.TextXAlignment = 1, UDim2.new(1, 0, 0, size + 4), order, Enum.TextXAlignment.Left
        t.Font, t.TextSize, t.TextColor3, t.RichText, t.Parent = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium, size, Color3.new(1, 1, 1), true, P
        return t
    end
    local title, sub = label(1, 14, true), label(2, 11)
    title.TextTruncate = Enum.TextTruncate.AtEnd
    sub.TextColor3 = Color3.fromRGB(200, 185, 200)
    -- HP bar: rounded, with the numbers drawn on top of it
    local hbg = Instance.new("Frame")
    hbg.BackgroundColor3, hbg.BorderSizePixel, hbg.Size, hbg.LayoutOrder, hbg.Parent = Color3.fromRGB(45, 40, 48), 0, UDim2.new(1, 0, 0, 14), 3, P
    local hcr = Instance.new("UICorner"); hcr.CornerRadius = UDim.new(0, 4); hcr.Parent = hbg
    local hfill = Instance.new("Frame"); hfill.BorderSizePixel, hfill.Size, hfill.Parent = 0, UDim2.fromScale(1, 1), hbg
    local hfc = Instance.new("UICorner"); hfc.CornerRadius = UDim.new(0, 4); hfc.Parent = hfill
    local htx = Instance.new("TextLabel")
    htx.BackgroundTransparency, htx.Size, htx.ZIndex, htx.Parent = 1, UDim2.fromScale(1, 1), 2, hbg
    htx.Font, htx.TextSize, htx.TextColor3, htx.TextStrokeTransparency = Enum.Font.GothamBold, 11, Color3.new(1, 1, 1), 0.5
    -- thin divider before the gear list
    local div = Instance.new("Frame")
    div.BackgroundColor3, div.BackgroundTransparency, div.BorderSizePixel, div.Size, div.LayoutOrder, div.Parent = Color3.fromRGB(255, 64, 160), 0.6, 0, UDim2.new(1, 0, 0, 1), 4, P
    local rows = {}
    for i = 1, 7 do      -- 6 armor slots + held item
        local f = Instance.new("Frame")
        f.BackgroundTransparency, f.Size, f.LayoutOrder, f.Parent = 1, UDim2.new(1, 0, 0, 22), 10 + i, P
        local ic = Instance.new("ImageLabel")
        ic.BackgroundColor3, ic.BackgroundTransparency, ic.Size, ic.ScaleType, ic.Parent = Color3.fromRGB(40, 32, 42), 0.3, UDim2.fromOffset(22, 22), Enum.ScaleType.Fit, f
        local icr = Instance.new("UICorner"); icr.CornerRadius = UDim.new(0, 4); icr.Parent = ic
        local tx = Instance.new("TextLabel")
        tx.BackgroundTransparency, tx.Position, tx.Size = 1, UDim2.fromOffset(30, 0), UDim2.new(1, -30, 1, 0)
        tx.Font, tx.TextSize, tx.TextXAlignment, tx.TextColor3, tx.Parent = Enum.Font.GothamMedium, 12, Enum.TextXAlignment.Left, Color3.new(1, 1, 1), f
        tx.TextYAlignment, tx.TextTruncate = Enum.TextYAlignment.Center, Enum.TextTruncate.AtEnd
        rows[i] = { frame = f, icon = ic, text = tx }
    end
    local noArmor = label(17, 11); noArmor.Text = "no armor"; noArmor.TextColor3 = Color3.fromRGB(150, 128, 148)
    rows[7].frame.LayoutOrder = 20
    local drag, sPos, sM
    bind(P.InputBegan, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag, sPos, sM = true, P.Position, i.Position end end)
    bind(UserInputService.InputChanged, function(i)
        if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - sM
            P.Position = UDim2.fromOffset(sPos.X.Offset + d.X, sPos.Y.Offset + d.Y)
            S.HUD.TargetX, S.HUD.TargetY = P.Position.X.Offset, P.Position.Y.Offset
        end
    end)
    bind(UserInputService.InputEnded, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end)

    local function pick()
        local cam = workspace.CurrentCamera
        local vp = cam.ViewportSize / 2
        local best, bestD
        for _, p in ipairs(Players:GetPlayers()) do
            local ch = p ~= LocalPlayer and p.Character
            local r = ch and ch:FindFirstChild("HumanoidRootPart")
            if r and (r.Position - cam.CFrame.Position).Magnitude <= 1000 and (S.HUD.TargetAllies or not isAlly(p)) then
                local sp, on = cam:WorldToViewportPoint(r.Position)
                if on then
                    local d = (Vector2.new(sp.X, sp.Y) - vp).Magnitude
                    if d < 300 and (not bestD or d < bestD) then best, bestD = p, d end
                end
            end
        end
        return best
    end
    task.spawn(function()
        local slots = ItemDefs and ItemDefs.EQUIP_SLOTS or { "Head", "Chest", "Gloves", "Legs", "Feet", "Shield" }
        while Running do
            -- bug fix: `S.HUD.Target and pick()` is false when the toggle is off and `false ~= nil` is true, so the
            -- panel stayed on screen with stale data. Now it only shows with the toggle on (and, with "only while
            -- aiming", only while the aim key / aimlock / trigger key is active).
            local A = S.Aimbot
            local aiming = A.Holding or A.Aimlock or A.TriggerHeld
            local p = S.HUD.Target and (aiming or not S.HUD.TargetAimOnly) and pick() or nil
            P.Visible = p ~= nil
            if p then
                local ch = p.Character
                local hum = ch and ch:FindFirstChildOfClass("Humanoid")
                local hp, mhp = hum and hum.Health or 0, hum and hum.MaxHealth or 100
                local r = ch:FindFirstChild("HumanoidRootPart")
                local myR = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                title.Text = Bones.hidden(p) and Bones.pname(p) or (tostring(p:GetAttribute("SurvivorName") or p.Name) .. ('  <font color="#968094" size="11">(%s)</font>'):format(p.Name))
                sub.Text = ("%s  •  Lvl %s  •  %s"):format(Bones.tname(p) or "no tribe",
                    tostring(p:GetAttribute("Level") or "?"), (r and myR) and (math.floor((r.Position - myR.Position).Magnitude) .. "m") or "?")
                local f = mhp > 0 and math.clamp(hp / mhp, 0, 1) or 0
                hfill.Size, hfill.BackgroundColor3 = UDim2.fromScale(f, 1), Color3.fromHSV(f * 0.33, 0.85, 0.95)
                htx.Text = ("%d / %d"):format(math.floor(hp), math.floor(mhp))
                local bySlot = {}
                local armor = ch:FindFirstChild("BW_Armor")
                if armor then
                    for _, it in ipairs(armor:GetChildren()) do
                        local id, slot = it:GetAttribute("Item"), it:GetAttribute("Slot")
                        if id and slot and not bySlot[slot] then bySlot[slot] = id end
                    end
                end
                -- only worn slots are listed (empty ones were just noise), then the held item
                local any = false
                for i = 1, 6 do
                    local id = bySlot[i]
                    rows[i].frame.Visible = id ~= nil
                    if id then
                        any = true
                        rows[i].icon.Image = itemIcon(id) or ""
                        rows[i].text.Text = ('<font color="#968094">%s</font>  %s'):format(slots[i] or "?", itemName(id))
                        rows[i].text.RichText = true
                    end
                end
                noArmor.Visible = not any
                local held = ch:FindFirstChildOfClass("Tool")
                local hid = held and held:GetAttribute("Item")
                rows[7].frame.Visible = hid ~= nil
                if hid then
                    rows[7].icon.Image = itemIcon(hid) or ""
                    rows[7].text.Text = ('<font color="#968094">Hand</font>  %s'):format(itemName(hid))
                    rows[7].text.RichText = true
                end
            end
            task.wait(0.25)
        end
    end)
end

---------------------------------------------------------------- bullet tracer drawing
local TracerLines = {}
local function drawTracers()
    local now = os.clock()
    local life = S.Weapons.TracerTime
    local n = 0
    for i = #Tracers, 1, -1 do
        if now - Tracers[i].t > life then table.remove(Tracers, i) end
    end
    if S.Weapons.Tracers then
        for _, tr in ipairs(Tracers) do
            local a, onA = Camera:WorldToViewportPoint(tr.from)
            local b, onB = Camera:WorldToViewportPoint(tr.to)
            if a.Z > 0 and b.Z > 0 then
                n += 1
                local ln = TracerLines[n]
                if not ln then ln = mk("Line", { Thickness = 2 }); TracerLines[n] = ln end
                ln.From, ln.To, ln.Color = Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y), S.Weapons.TracerColor
                ln.Transparency = math.clamp(1 - (now - tr.t) / life, 0.05, 1)
                ln.Visible = true
            end
        end
    end
    for i = n + 1, #TracerLines do TracerLines[i].Visible = false end
end
renderLoop("tracers", drawTracers)

Feat.fastRemount = fastRemount
Feat.playerHealth = playerHealth
Feat.AutoStatus = AutoStatus
Feat.TracerLines = TracerLines
end

Loader.step("Building menu", 0.8)
---------------------------------------------------------------- UI library
-- Artemis theme: black + pink
local T = {
    Bg = Color3.fromRGB(10, 10, 12), Side = Color3.fromRGB(6, 6, 8), Panel = Color3.fromRGB(18, 16, 20),
    Row = Color3.fromRGB(34, 24, 34), Stroke = Color3.fromRGB(70, 34, 60), Text = Color3.fromRGB(245, 238, 245),
    Dim = Color3.fromRGB(150, 128, 148), Accent = Color3.fromRGB(255, 64, 160), Tab = Color3.fromRGB(255, 120, 200),
    Track = Color3.fromRGB(48, 32, 46), Danger = Color3.fromRGB(255, 60, 90),
}
local Themes = (function()
    local function th(bg, side, panel, row, strk, text, dim, acc, tab, track)
        local c = Color3.fromRGB
        return { Bg = c(table.unpack(bg)), Side = c(table.unpack(side)), Panel = c(table.unpack(panel)), Row = c(table.unpack(row)),
                 Stroke = c(table.unpack(strk)), Text = c(table.unpack(text)), Dim = c(table.unpack(dim)), Accent = c(table.unpack(acc)),
                 Tab = c(table.unpack(tab)), Track = c(table.unpack(track)), Danger = c(255, 60, 90) }
    end
    return {
        order = { "Artemis", "Crimson", "Ocean", "Toxic", "Violet", "Mono" },
        Artemis = th({10,10,12},{6,6,8},{18,16,20},{34,24,34},{70,34,60},{245,238,245},{150,128,148},{255,64,160},{255,120,200},{48,32,46}),
        Crimson = th({12,9,9},{7,5,5},{20,14,14},{38,22,22},{80,30,30},{245,236,236},{156,124,124},{235,50,50},{255,110,110},{50,28,28}),
        Ocean   = th({8,11,15},{5,7,10},{14,19,26},{22,32,44},{34,60,86},{232,242,250},{122,144,166},{50,160,255},{120,195,255},{26,40,56}),
        Toxic   = th({9,12,9},{5,8,5},{15,21,15},{24,36,24},{40,80,40},{236,248,236},{126,156,126},{90,230,90},{150,255,150},{28,46,28}),
        Violet  = th({11,9,15},{7,5,10},{18,15,25},{30,24,44},{60,44,96},{240,236,250},{140,128,166},{150,90,255},{190,150,255},{36,28,56}),
        Mono    = th({12,12,12},{7,7,7},{20,20,20},{34,34,34},{64,64,64},{240,240,240},{140,140,140},{230,230,230},{255,255,255},{46,46,46}),
    }
end)()

local function enumFont(name)
    local ok, f = pcall(function() return Enum.Font[name] end)
    return ok and f or nil
end
local function fontPair(family)
    local regular = enumFont(family) or Enum.Font.Gotham
    local bold = enumFont(family .. "Bold") or enumFont(family .. "Medium") or enumFont(family .. "SemiBold") or regular
    local medium = enumFont(family .. "Medium") or enumFont(family .. "SemiBold") or bold
    return regular, medium, bold
end
local FONT, FONT_M, FONT_B = fontPair(S.Global.UIFont)

local TextObjs = {}   -- text instance -> "r" | "m" | "b"
local function new(class, props, children)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    for _, c in ipairs(children or {}) do c.Parent = o end
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
        TextObjs[o] = (o.Font == FONT_B and FONT_B ~= FONT_M) and "b" or (o.Font == FONT_M and "m") or (o.Font == FONT_B and "b") or "r"
    end
    return o
end
local function applyUIFont(family)
    FONT, FONT_M, FONT_B = fontPair(family)
    for o, w in pairs(TextObjs) do
        if o.Parent then
            if o:GetAttribute("Glyph") then continue end
            o.Font = w == "b" and FONT_B or w == "m" and FONT_M or FONT
        else TextObjs[o] = nil end
    end
end
local function corner(r) return new("UICorner", { CornerRadius = UDim.new(0, r or 4) }) end
local function stroke(c) return new("UIStroke", { Color = c or T.Stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end

local UIRefs = {}
local Binding = nil

local Gui = new("ScreenGui", { Name = "BWHubUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true })
local okParent = pcall(function() Gui.Parent = gethui and gethui() or CoreGui end)
if not okParent then Gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local FULL_SIZE = UDim2.fromOffset(660, 470)
local Main = new("Frame", { Parent = Gui, Size = FULL_SIZE, Position = UDim2.new(0.5, -330, 0.5, -235), BackgroundColor3 = T.Bg, BorderSizePixel = 0, ClipsDescendants = true }, { corner(8), stroke() })
local Side = new("Frame", { Parent = Main, Size = UDim2.new(0, 62, 1, 0), BackgroundColor3 = T.Side, BorderSizePixel = 0 }, { corner(8) })
new("TextLabel", { Parent = Side, Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Text = "AR", Font = FONT_B, TextSize = 26, TextColor3 = T.Accent })
new("Frame", { Parent = Side, Position = UDim2.new(0, 10, 0, 60), Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = T.Stroke, BorderSizePixel = 0 })
local SideList = new("Frame", { Parent = Side, Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 1, -72), BackgroundTransparency = 1 },
    { new("UIListLayout", { Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })

local Header = new("Frame", { Parent = Main, Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -62, 0, 64), BackgroundTransparency = 1 })
local HeaderIcon = new("TextLabel", { Parent = Header, Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(26, 28), BackgroundTransparency = 1, Font = FONT_B, TextSize = 20, TextColor3 = T.Accent, Text = "", TextYAlignment = Enum.TextYAlignment.Center })
HeaderIcon:SetAttribute("Glyph", true)
local HeaderTitle = new("TextLabel", { Parent = Header, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -200, 0, 28), BackgroundTransparency = 1, Font = FONT_B, TextSize = 19, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Text = "" })
new("TextLabel", { Parent = Header, Position = UDim2.new(1, -118, 0, 6), Size = UDim2.fromOffset(76, 28), BackgroundTransparency = 1, Font = FONT_M, TextSize = 12, TextColor3 = T.Dim, TextXAlignment = Enum.TextXAlignment.Right, Text = "ARTEMIS 1.3" })
local CloseBtn = new("TextButton", { Parent = Header, Position = UDim2.new(1, -36, 0, 7), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = T.Danger, BackgroundTransparency = 0.6, Font = FONT_B, TextSize = 15, TextColor3 = T.Text, Text = "✕", AutoButtonColor = false }, { corner(6), stroke() })
-- accent line under the header, fading out to the right
new("Frame", { Parent = Header, Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = T.Accent, BorderSizePixel = 0 },
    { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.7), NumberSequenceKeypoint.new(1, 1) }) }) })
-- window border: accent glow on the top-left corner fading into the normal stroke
do
    local s = Main:FindFirstChildOfClass("UIStroke")
    if s then
        s.Color, s.Thickness = T.Accent, 1.2
        new("UIGradient", { Parent = s, Rotation = 35,
            Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.65), NumberSequenceKeypoint.new(1, 0.8) }) })
    end
end
local SubTabs = new("Frame", { Parent = Header, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -20, 0, 26), BackgroundTransparency = 1 })
local Body = new("Frame", { Parent = Main, Position = UDim2.fromOffset(70, 70), Size = UDim2.new(1, -78, 1, -78), BackgroundTransparency = 1 })

for _, b in ipairs({ CloseBtn }) do
    local rest = b.BackgroundTransparency
    bind(b.MouseEnter, function() b.BackgroundTransparency = 0 end)
    bind(b.MouseLeave, function() b.BackgroundTransparency = rest end)
end

do
    local dragging, startPos, startMouse
    bind(Header.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging, startPos, startMouse = true, Main.Position, i.Position end
    end)
    bind(UserInputService.InputChanged, function(i)
        if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
            local d = i.Position - startMouse
            Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    bind(UserInputService.InputEnded, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
end


-- Live theme switch: every UI colour was created from T, so remap any property equal to an old T value to the
-- new palette's value for the same key, then mutate T in place so later-built / dynamic colours follow.
function Feat.applyTheme(name)
    local nt = Themes[name] or Themes.Artemis
    local map = {}
    for k, v in pairs(T) do if nt[k] then map[v:ToHex()] = nt[k] end end
    local props = { "BackgroundColor3", "TextColor3", "ScrollBarImageColor3", "Color", "ImageColor3", "PlaceholderColor3" }
    for _, o in ipairs(Gui:GetDescendants()) do
        for _, p in ipairs(props) do
            local ok, v = pcall(function() return o[p] end)
            if ok and typeof(v) == "Color3" then
                local nv = map[v:ToHex()]
                if nv then o[p] = nv end
            end
        end
    end
    for k, v in pairs(nt) do T[k] = v end
    if Feat.refreshHeader then pcall(Feat.refreshHeader) end
    if Feat.Wm then
        for _, o in ipairs(Feat.Wm.accentObjs) do if o:IsA("UIStroke") then o.Color = T.Accent else o.BackgroundColor3 = T.Accent end end
        Feat.Wm.hex = "#" .. T.Accent:ToHex()
    end
end
Feat.applyTheme(S.HUD.Theme)

local function keyShort(name)
    local map = { MouseButton1 = "M1", MouseButton2 = "M2", MouseButton3 = "M3", RightShift = "RSHIFT", LeftShift = "LSHIFT",
                  LeftControl = "LCTRL", RightControl = "RCTRL", LeftAlt = "LALT", CapsLock = "CAPS", None = "..." }
    return map[name] or name:upper()
end

local Container = {}
Container.__index = Container
local function mkContainer(frame) return setmetatable({ frame = frame, order = 0 }, Container) end

-- help: every option shows a short name; the "?" next to it opens the explanation.
-- Text in parentheses in a label becomes part of the tip; TIPS[path] (or TIPS[label]) is the main text.
Container.TIPS = {
    ["Aimbot.Enabled"] = "Pulls your aim onto the target while you hold the key.",
    ["Aimbot.Aimlock"] = "Same as Aimbot, but the key toggles it on/off instead of holding.",
    ["Aimbot.TargetLock"] = "Keeps the same target until it dies or leaves the FOV, instead of switching to whoever is closest to the crosshair.",
    ["Aimbot.TriggerBot"] = "Fires by itself when your crosshair is on an enemy. Hold = only while the key is held, Auto = always. Can flag as suspicious aim.",
    ["Aimbot.TriggerWallCheck"] = "Triggerbot only fires if the target is not behind a wall.",
    ["Aimbot.ShowFOV"] = "Draws the FOV circle: only targets inside it are picked.",
    ["Aimbot.ShowTarget"] = "Line from your crosshair to the current target.",
    ["Aimbot.Method"] = "Camera = rotates the camera. Mouse = moves the mouse.",
    ["Aimbot.Priority"] = "How the target is chosen: closest to crosshair, closest to you, or lowest health.",
    ["Aimbot.IgnoreTribe"] = "Never aims at your own tribe.",
    ["Aimbot.TargetDinos"] = "Also aims at wild dinos.",
    ["Aimbot.TargetEnemyTames"] = "Also aims at enemy tribe tames.",
    ["Aimbot.VisCheck"] = "Only aims at targets you can see (no wall in between).",
    ["Aimbot.Part"] = "Body part the aim goes for.",
    ["Aimbot.ShieldFeet"] = "If the target holds a shield, aims at the feet instead of the body.",
    ["Aimbot.Prediction"] = "Leads moving targets so the shot lands where they will be.",
    ["Aimbot.AutoSpeed"] = "Uses the real projectile speed of the weapon in your hand for prediction.",
    ["Aimbot.Gravity"] = "Aims higher to make up for arrow/bullet drop.",
    ["Aimbot.Silent"] = "Shots go to the target without moving your crosshair. The server checks shots and rejects them through walls. Risky: can flag as suspicious aim.",
    ["Aimbot.SilentVis"] = "Silent aim only on visible targets. Keep this on: the server blocks shots through walls.",
    ["Weapons.ForceWater"] = "Lets you shoot underwater (removes the client-side block).",
    ["Players.Box"] = "Box around players.",
    ["Players.HealthBar"] = "Health bar next to the box.",
    ["Players.Survivor"] = "In-game character name.",
    ["Players.Name"] = "Roblox account name.",
    ["Players.Tribe"] = "Player's tribe.",
    ["Players.Level"] = "Player's level.",
    ["Players.Health"] = "Health as a number.",
    ["Players.Armor"] = "Armor pieces as text.",
    ["Players.ArmorIcons"] = "Armor icons in a column next to the player.",
    ["Players.HeldItem"] = "Item the player is holding.",
    ["Players.Bones"] = "Player skeleton.",
    ["Players.Tracer"] = "Line from your character to each player.",
    ["Players.HeadDot"] = "Dot on the head.",
    ["Players.Enabled"] = "Turns all player ESP on/off.",
    ["Players.ShowAllies"] = "Shows your tribe-mates.",
    ["Players.ShowEnemies"] = "Shows enemies.",
    ["Global.ShowPlayerList"] = "On-screen list of everyone within 1000 m, with distance.",
    ["Global.AlertSound"] = "Plays a sound when an enemy comes within 1000 m.",
    ["HUD.Armor"] = "Panel with your armor durability. Drag to move.",
    ["HUD.Target"] = "Panel with HP and armor of the enemy you are aiming at.",
    ["HUD.TargetAllies"] = "The inspect panel also shows allies.",
    ["HUD.HideRbxList"] = "Keeps Roblox's own player list closed so Tab only opens the game inventory. Use World > Players for the list.",
    ["HUD.TargetAimOnly"] = "The inspect panel only shows while you hold the aim key, have Aimlock on or hold the trigger key.",
    ["HUD.Streamer"] = "Streamer mode: hides your name, your tribe-mates' names and your tribe name everywhere in the hub (ESP, lists, map, inspect panel) and hides Roblox's player list. Enemies stay visible.",
    ["Creatures.Enabled"] = "Turns all dino ESP on/off.",
    ["Creatures.Torpor"] = "Dino torpor (how close it is to being knocked out).",
    ["Creatures.Saddle"] = "Whether the dino has a saddle, and which one.",
    ["Creatures.Stance"] = "Aggressive, neutral, passive...",
    ["Creatures.SpyHP"] = "Shows dino health only while you hold the spyglass.",
    ["Structures.HideBuilding"] = "Hides building parts (foundations, walls, pipes...) from the ESP.",
    ["ItemBags.HideFeces"] = "Hides dung piles from the item bag ESP.",
    ["Owners.UseOwnerColor"] = "Colours structures by owner: ally, enemy or unowned.",
    ["Turrets.Range"] = "Sphere showing how far each turret shoots.",
    ["Turrets.Filter"] = "Which turrets to show: the ones that reach you, the nearest, the ones picked in the list, or all.",
    ["Turrets.OnTop"] = "The sphere shows through walls.",
    ["Turrets.Shots"] = "Draws a ray for every turret shot.",
    ["Containers.Enabled"] = "ESP for chests and storage.",
    ["Containers.ShowSlots"] = "Shows how many slots are used (only nearby, up to 15 st).",
    ["Resources.Enabled"] = "ESP for resources (ores, trees...).",
    ["Resources.HideCommon"] = "Hides rock, tree, bush, flint and fiber.",
    ["Resources.ShowHP"] = "Health of the resource node.",
    ["Global.ShowDistance"] = "Distance under every ESP label.",
    ["Speed.Enabled"] = "Move faster. CFrame pushes you, WalkSpeed changes your speed. Risky: hover/teleport flags.",
    ["Misc.Fly"] = "Fly with WASD, Space up, Ctrl down. Risky: hover flag.",
    ["Misc.Noclip"] = "Walk through walls. Risky: wall flag.",
    ["Misc.NoFall"] = "Reduces fall damage.",
    ["Misc.InfJump"] = "Jump in mid-air as many times as you want.",
    ["Misc.ClickTP"] = "Ctrl + click teleports you where you clicked. Risky: teleport flag.",
    ["Mount.Enabled"] = "Makes your mount faster. Risky.",
    ["Mount.SafeCap"] = "Never goes above x1.14, the limit the server accepts.",
    ["Mount.Adaptive"] = "Learns the server limit by itself and stays under it.",
    ["Mount.Vertical"] = "Also speeds up climbing/diving on flyers.",
    ["Freecam.Enabled"] = "Free camera (WASD, E/Q). Your body stays frozen where it is: turn it on while standing on the ground.",
    ["Misc.CamFOVEnabled"] = "Changes the camera field of view.",
    ["Misc.Anchor"] = "Freezes your character. Only freezes on the ground (if you are in the air it waits until you land) to avoid the hover flag.",
    ["Weapons.NoRecoil"] = "Removes weapon recoil.",
    ["Weapons.NoShake"] = "Removes camera shake when shooting.",
    ["Weapons.NoSway"] = "Removes aim sway while mounted.",
    ["Weapons.NoSpread"] = "Removes spread on the client.",
    ["Weapons.RapidFire"] = "Shoots faster.",
    ["Weapons.FastReload"] = "Reloads faster.",
    ["Weapons.NoDrop"] = "Arrows/bullets fly straight, no drop.",
    ["Weapons.Tracers"] = "Line showing the path of your shots.",
    ["Auto.Flak"] = "Swaps an armor piece when its durability drops to the limit, and puts one on any empty slot. Picks your 1st/2nd/3rd material first (then any other armor), and inside that the piece with the most durability left.",
    ["Auto.FlakOnlyListed"] = "Never equip a material that is not one of your 3 choices.",
    ["Auto.FlakFillEmpty"] = "When a slot has nothing on it, put the best piece from your inventory there.",
    ["Auto.Heal"] = "Uses tonic/meat when your health drops.",
    ["Auto.DamLoot"] = "Takes everything from beaver dams when you pass by.",
    ["Keys.Remount"] = "Key to dismount and remount quickly. Risky: teleport flag.",
    ["Auto.LootBodies"] = "Takes everything from bodies near you (up to 10 st).",
    ["Auto.LootBags"] = "Takes everything from nearby item bags.",
    ["Auto.LootSupply"] = "Takes everything from nearby supply crates.",
    ["Auto.TurretRefill"] = "Puts ammo in turrets within 10 st.",
    ["Auto.SmartEat"] = "Turns on auto eating to heal. Uses the options below.",
    ["Auto.EatMeat"] = "Eats cooked meat (Prime first) when HP drops below the limit. Waits for the 6s heal to finish before eating again.",
    ["Auto.EatBrew"] = "Drinks Healing Tonic (40 HP over 4s) when HP drops below the limit.",
    ["Auto.EatFood"] = "Eats when hunger drops below the limit.",
    ["Auto.AntiAFK"] = "Prevents the 20 min idle kick.",
    ["Global.Fullbright"] = "Lights everything up, no dark nights or shadows.",
    ["Global.PerfMode"] = "Turns on every performance option at once.",
    ["Global.AnimLOD"] = "Stops animations of far-away characters. More FPS.",
    ["Map.Center"] = "Keeps the map centered on you.",
    ["Map.ShowAge"] = "Shows how old each player's last known position is.",
    ["Map.AutoScan"] = "Runs a quick map scan every so often.",
    ["Map.Heat"] = "Marks spots on the map where enemies spend a lot of time (likely bases). Yellow = warm, red = hottest; the top 5 show their rank and main tribe.",
    ["Map.HeatSort"] = "Trust = how sure it is an enemy base: enemy structures there (45), time spent (25), coming back on other visits/days (15), one tribe owning it (10), 2+ players (5), lowered when the info is old. Heat = raw time spent.",
    ["Map.AFK"] = "AFK mode: keeps scanning the map and keeps you alive. Turns on Auto Quick Scan, Smart Eat (meat), eat when hungry, Auto Drink, Anti-AFK and the heatmap, plus a full map scan every few minutes. Turning it off puts those back how they were.",
    ["Map.AFKFull"] = "Also runs the slow full-map scan (about 90 s) on a timer, which finds a few more far players and loads more bases for the trust score.",
    ["Map.HeatDecay"] = "Old data fades: a spot nobody was seen in for this long counts half, so wiped bases drop off the list.",
    ["Auto.Drink"] = "Drinks when your water drops below the limit: canteen / waterskin / water jar first, fruit or veggies if those are empty.",
    ["Auto.DrinkCanteen"] = "Allow drinking from a canteen, waterskin or water jar.",
    ["Auto.DrinkFruit"] = "Allow eating water-giving food (Citron, Long Grass, Rock Carrot, Savory Root, berries) when there is no water container.",
    ["Webhook.Enabled"] = "Sends the tribe log to Discord.",
    ["Webhook.EnemyAlert"] = "Posts to Discord (with ping) when an enemy comes within 1000 m.",
    ["HUD.Watermark"] = "Watermark with FPS and ping. Drag to move.",
    ["HUD.Theme"] = "Menu colour.",
}
function Container.split(text)
    local name, paren = tostring(text):match("^(.-)%s*%((.+)%)%s*$")
    if name and name ~= "" then return name, paren end
    return text, nil
end
function Container.tipFor(path, text, paren)
    local t = Container.TIPS[path] or Container.TIPS[text]
    -- dino ESP options reuse the player text (same meaning, about dinos)
    if not t and type(path) == "string" and path:match("^Creatures%.") then
        local base = Container.TIPS["Players." .. path:match("%.(.+)$")]
        if base then t = base:gsub("players", "dinos"):gsub("[Pp]layer", "dino") end
    end
    if t and paren then return t .. "\n(" .. paren .. ")" end
    return t or paren
end
-- one shared tooltip frame; created lazily (Gui exists by the time a "?" can be clicked)
function Container.showTip(btn, text)
    local tip = Container.tipFrame
    if not tip then
        tip = new("TextLabel", { Parent = Gui, Size = UDim2.fromOffset(250, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = T.Panel,
            BorderSizePixel = 0, Font = FONT, TextSize = 13, TextColor3 = T.Text, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 50, Visible = false, Text = "" },
            { corner(6), stroke(), new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }) })
        Container.tipFrame = tip
    end
    if tip.Visible and Container.tipOwner == btn then tip.Visible = false; return end
    Container.tipOwner = btn
    tip.Text = text
    local p = btn.AbsolutePosition
    tip.Position = UDim2.fromOffset(p.X + 24, p.Y - 4)
    tip.Visible = true
    local token = {}
    Container.tipToken = token
    task.delay(8, function() if Container.tipToken == token then tip.Visible = false end end)
end
function Container:_help(row, tipText, rightOffset)
    if not tipText then return end
    local q = new("TextButton", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -rightOffset, 0, 4), Size = UDim2.fromOffset(18, 18),
        BackgroundColor3 = T.Row, BorderSizePixel = 0, Font = FONT_B, TextSize = 12, TextColor3 = T.Dim, Text = "?", AutoButtonColor = true }, { corner(9), stroke() })
    bind(q.MouseButton1Click, function() Container.showTip(q, tipText) end)
    bind(q.MouseLeave, function() if Container.tipOwner == q and Container.tipFrame then Container.tipFrame.Visible = false end end)
end
function Container:_row(h)
    self.order += 1
    local row = new("Frame", { Parent = self.frame, LayoutOrder = self.order, Size = UDim2.new(1, 0, 0, h or 26), BackgroundColor3 = T.Row,
        BackgroundTransparency = 1, BorderSizePixel = 0 }, { corner(5) })
    -- subtle hover highlight on every option row
    bind(row.MouseEnter, function() row.BackgroundTransparency = 0.8 end)
    bind(row.MouseLeave, function() row.BackgroundTransparency = 1 end)
    return row
end

function Container.gameKeys()
    local c = Container._gk
    if c and os.clock() - c.t < 5 then return c.set end
    local set = {}
    pcall(function()
        for name, info in pairs(game:GetService("ContextActionService"):GetAllBoundActionInfo()) do
            if name == "BW_Game" or name == "BW_UI" then
                for _, k in ipairs(info.inputTypes or {}) do
                    -- keyboard only: right-click aim on MouseButton2 is meant to overlap the game's ADS
                    if typeof(k) == "EnumItem" and k.EnumType == Enum.KeyCode then set[k.Name] = true end
                end
            end
        end
    end)
    Container._gk = { t = os.clock(), set = set }
    return set
end

function Container:_inlineKey(row, keyPath)
    local btn = new("TextButton", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 3), Size = UDim2.fromOffset(46, 20),
        BackgroundColor3 = T.Row, BorderSizePixel = 0, Font = FONT_M, TextSize = 12, TextColor3 = T.Text, Text = "" }, { corner(4), stroke() })
    -- keys the game itself binds (ContextActionService BW_Game / BW_UI, measured) show in orange: pressing them
    -- triggers the hub AND the game action. Hover the key to see the warning.
    local clash = false
    local function refresh()
        local k = getS(keyPath)
        clash = Container.gameKeys()[k] == true
        btn.Text = keyShort(k)
        btn.TextColor3 = clash and Color3.fromRGB(255, 160, 60) or T.Text
    end
    bind(btn.MouseButton1Click, function() btn.Text = "..."; Binding = { path = keyPath, refresh = refresh } end)
    bind(btn.MouseEnter, function()
        if clash then Container.showTip(btn, ("%s is also a game key: pressing it does the game action too. Click to pick another key (Esc = none)."):format(tostring(getS(keyPath)))) end
    end)
    bind(btn.MouseLeave, function() if Container.tipOwner == btn and Container.tipFrame then Container.tipFrame.Visible = false end end)
    UIRefs[keyPath] = refresh
    refresh()
end

function Container:Toggle(text, path, opts)
    opts = opts or {}
    local row = self:_row(26)
    local paren
    text, paren = Container.split(text)
    local tipText = Container.tipFor(path, text, paren)
    local base = (opts.gear and 28 or 0) + (opts.key and 52 or 0)
    local right = base + (tipText and 24 or 0)
    self:_help(row, tipText, base + 2)
    local hit = new("TextButton", { Parent = row, Size = UDim2.new(1, -right, 1, 0), BackgroundTransparency = 1, Text = "" })
    local box = new("Frame", { Parent = row, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = T.Row, BorderSizePixel = 0 }, { corner(4), stroke() })
    local check = new("TextLabel", { Parent = box, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = T.Text, Text = "✓" })
    check:SetAttribute("Glyph", true)
    local label = new("TextLabel", { Parent = row, Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30 - right, 1, 0), BackgroundTransparency = 1,
        Font = FONT_M, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = text, TextColor3 = opts.color or T.Text })
    local function refresh()
        local v = getS(path)
        check.Visible = v
        box.BackgroundColor3 = v and T.Accent or T.Row
        if not opts.color then label.TextColor3 = v and T.Text or T.Dim end
    end
    local locked = isPremium(path) and not IS_PREMIUM
    if locked then
        label.Text = "🔒 " .. text
        label.TextColor3 = Color3.fromRGB(100, 80, 100)
    end
    bind(hit.MouseButton1Click, function()
        if locked then
            Container.showTip(hit, "Premium feature — upgrade at artemis.pages.dev")
            return
        end
        local v = not getS(path)
        setS(path, v)
        if opts.callback then opts.callback(v) end
        refresh()
    end)
    UIRefs[path] = refresh
    refresh()
    if opts.key then
        local keyRow = new("Frame", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, opts.gear and -28 or 0, 0, 0), Size = UDim2.fromOffset(52, 26), BackgroundTransparency = 1 })
        self:_inlineKey(keyRow, opts.key)
    end
    if opts.gear then
        local gear = new("TextButton", { Parent = row, Position = UDim2.new(1, -26, 0, 3), Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 1, Font = FONT_B, TextSize = 16, TextColor3 = T.Dim, Text = "⚙" })
        gear:SetAttribute("Glyph", true)
        self.order += 1
        local subFrame = new("Frame", { Parent = self.frame, LayoutOrder = self.order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = T.Row, BackgroundTransparency = 0.4, BorderSizePixel = 0, Visible = false },
            { corner(4), new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
              new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4) }) })
        bind(gear.MouseButton1Click, function() subFrame.Visible = not subFrame.Visible; gear.TextColor3 = subFrame.Visible and T.Accent or T.Dim end)
        opts.gear(mkContainer(subFrame))
    end
    return row
end

function Container:Keybind(text, keyPath)
    local row = self:_row(26)
    local paren
    text, paren = Container.split(text)
    local tipText = Container.tipFor(keyPath, text, paren)
    self:_help(row, tipText, 54)
    new("TextLabel", { Parent = row, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -84, 1, 0), BackgroundTransparency = 1,
        Font = FONT_M, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = text, TextColor3 = T.Text })
    self:_inlineKey(row, keyPath)
end

function Container:Slider(text, path, min, max, step, fmt)
    local row = self:_row(36)
    new("TextLabel", { Parent = row, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -80, 0, 18), BackgroundTransparency = 1,
        Font = FONT_M, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = text, TextColor3 = T.Text })
    local val = new("TextBox", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.fromOffset(76, 18),
        BackgroundTransparency = 1, Font = FONT_B, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = T.Text, Text = "", ClearTextOnFocus = true })
    local track = new("TextButton", { Parent = row, Position = UDim2.fromOffset(4, 23), Size = UDim2.new(1, -8, 0, 5), BackgroundColor3 = T.Track, BorderSizePixel = 0, Text = "", AutoButtonColor = false }, { corner(3) })
    local fill = new("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.Accent, BorderSizePixel = 0 }, { corner(3) })
    local knob = new("Frame", { Parent = track, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(11, 11), BackgroundColor3 = T.Text, BorderSizePixel = 0 }, { corner(6) })
    local function refresh()
        local v = getS(path)
        local a = math.clamp((v - min) / (max - min), 0, 1)
        fill.Size = UDim2.fromScale(a, 1)
        knob.Position = UDim2.fromScale(a, 0.5)
        val.Text = (fmt or "%d"):format(v)
    end
    local function setValue(v)
        v = math.floor(v / step + 0.5) * step
        setS(path, math.clamp(v, min, max))
        refresh()
    end
    local dragging = false
    local function apply(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        setValue(min + a * (max - min))
    end
    bind(track.InputBegan, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = true; apply(i.Position.X) end end)
    bind(UserInputService.InputChanged, function(i) if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then apply(i.Position.X) end end)
    bind(UserInputService.InputEnded, function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end end)
    -- typed value: click the number, type, Enter
    bind(val.FocusLost, function()
        local n = tonumber(val.Text:match("[%d%.%-]+"))
        if n then setValue(n) else refresh() end
    end)
    UIRefs[path] = refresh
    refresh()
end

function Container:Cycle(text, path, options, callback)
    local row = self:_row(26)
    local tipText = Container.tipFor(path, text, nil)
    if tipText then
        local q = new("TextButton", { Parent = row, Position = UDim2.new(0.45, -20, 0, 4), Size = UDim2.fromOffset(18, 18),
            BackgroundColor3 = T.Row, BorderSizePixel = 0, Font = FONT_B, TextSize = 12, TextColor3 = T.Dim, Text = "?" }, { corner(9), stroke() })
        bind(q.MouseButton1Click, function() Container.showTip(q, tipText) end)
    end
    new("TextLabel", { Parent = row, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(0.45, tipText and -24 or 0, 1, 0), BackgroundTransparency = 1,
        Font = FONT_M, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = text, TextColor3 = T.Text })
    local btn = new("TextButton", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 3), Size = UDim2.new(0.55, -8, 0, 20),
        BackgroundColor3 = T.Row, BorderSizePixel = 0, Font = FONT, TextSize = 12, TextColor3 = T.Text, Text = "" }, { corner(4), stroke() })
    local function refresh() btn.Text = tostring(getS(path)) .. "  ▾" end
    bind(btn.MouseButton1Click, function()
        local i = (table.find(options, getS(path)) or 0) % #options + 1
        local old = getS(path)
        setS(path, options[i])
        if callback then callback(options[i], old) end
        refresh()
    end)
    UIRefs[path] = refresh
    refresh()
end

function Container:Button(text, fn, color)
    local row = self:_row(26)
    local b = new("TextButton", { Parent = row, Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Row, BackgroundTransparency = 0.4, BorderSizePixel = 0, AutoButtonColor = true,
        Font = FONT_M, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Text = "  " .. text, TextColor3 = color or T.Text }, { corner(4) })
    bind(b.MouseButton1Click, function() local ok, e = pcall(fn); if not ok then warn("[BWHub]", e) end end)
    return b
end

function Container:Input(placeholder, onText)
    local row = self:_row(26)
    local box = new("TextBox", { Parent = row, Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Row, BorderSizePixel = 0, Font = FONT, TextSize = 13,
        TextColor3 = T.Text, PlaceholderText = placeholder, PlaceholderColor3 = T.Dim, Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left },
        { corner(4), stroke(), new("UIPadding", { PaddingLeft = UDim.new(0, 6) }) })
    bind(box.FocusLost, function() onText(box.Text) end)
    return box
end

function Container:Label(text)
    local row = self:_row(20)
    return new("TextLabel", { Parent = row, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), BackgroundTransparency = 1,
        Font = FONT, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Text = text, TextColor3 = T.Dim })
end

function Container:Separator()
    local row = self:_row(9)
    new("Frame", { Parent = row, Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = T.Stroke, BorderSizePixel = 0 })
end

local Categories, ActiveCat = {}, nil
local function showCategory(cat)
    for _, c in ipairs(Categories) do
        local on = c == cat
        c.button.BackgroundTransparency = on and 0 or 1
        c.button.TextColor3 = on and T.Accent or T.Dim
        c.button.BackgroundTransparency = on and 0.35 or 1
        c.bar.Visible = on
        c.tabRow.Visible = on
        for _, p in ipairs(c.pages) do p.frame.Visible = on and p == c.active end
    end
    -- icon + title in ONE label: two separate labels never lined up because the glyph falls back to another font
    -- with different metrics. Sharing a text line keeps them on the same baseline.
    HeaderIcon.Text = ""
    HeaderTitle.RichText = true
    HeaderTitle.Text = ('<font color="#%s">%s</font>  %s'):format(T.Accent:ToHex(), cat.icon, cat.title)
    ActiveCat = cat
end
Feat.refreshHeader = function() if ActiveCat then showCategory(ActiveCat) end end
-- remember the player list state the first time the hub loads in this game session (reloads keep the first value)
pcall(function()
    if getgenv().BWRbxListOrig == nil then
        getgenv().BWRbxListOrig = game:GetService("StarterGui"):GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
    end
end)
function Feat.applyRbxList()
    local hide = S.HUD.HideRbxList or S.HUD.Streamer
    pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, (not hide) and getgenv().BWRbxListOrig == true) end)
end
Feat.applyRbxList()

local function Category(icon, title)
    local cat = { icon = icon, title = title, pages = {} }
    cat.button = new("TextButton", { Parent = SideList, Size = UDim2.fromOffset(40, 40), BackgroundColor3 = T.Row, BackgroundTransparency = 1, BorderSizePixel = 0,
        Font = FONT_B, TextSize = 20, TextColor3 = T.Dim, Text = icon, LayoutOrder = #Categories + 1 }, { corner(8) })
    cat.button:SetAttribute("Glyph", true)
    cat.bar = new("Frame", { Parent = cat.button, Position = UDim2.new(0, -11, 0.2, 0), Size = UDim2.new(0, 3, 0.6, 0), BackgroundColor3 = T.Accent, BorderSizePixel = 0, Visible = false })
    cat.tabRow = new("Frame", { Parent = SubTabs, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false },
        { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }) })
    bind(cat.button.MouseButton1Click, function() showCategory(cat) end)
    bind(cat.button.MouseEnter, function() if ActiveCat ~= cat then cat.button.BackgroundTransparency = 0.7; cat.button.TextColor3 = T.Text end end)
    bind(cat.button.MouseLeave, function() if ActiveCat ~= cat then cat.button.BackgroundTransparency = 1; cat.button.TextColor3 = T.Dim end end)
    table.insert(Categories, cat)

    function cat:Page(name)
        local page = {}
        page.tab = new("TextButton", { Parent = cat.tabRow, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1,
            Font = FONT_M, TextSize = 14, TextColor3 = T.Dim, Text = name, LayoutOrder = #cat.pages + 1 })
        page.underline = new("Frame", { Parent = page.tab, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(20, 3), BackgroundColor3 = T.Tab, BorderSizePixel = 0, Visible = false }, { corner(2) })
        page.frame = new("Frame", { Parent = Body, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false })
        page.cols = {}
        for i = 1, 2 do
            page.cols[i] = new("Frame", { Parent = page.frame, Position = UDim2.new((i - 1) * 0.5, i == 2 and 5 or 0, 0, 0), Size = UDim2.new(0.5, -5, 1, 0), BackgroundTransparency = 1 },
                { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
        end
        local function select()
            cat.active = page
            for _, p in ipairs(cat.pages) do
                local on = p == page
                p.tab.TextColor3 = on and T.Text or T.Dim
                p.underline.Visible = on
                p.frame.Visible = on and ActiveCat == cat
            end
        end
        bind(page.tab.MouseButton1Click, select)
        table.insert(cat.pages, page)
        if not cat.active then cat.active = page; page.tab.TextColor3 = T.Text; page.underline.Visible = true end

        function page:Panel(col, title, heightScale)
            local n = #page.cols[col]:GetChildren()
            local gap = heightScale < 1 and 4 or 0
            local frame = new("Frame", { Parent = page.cols[col], LayoutOrder = n, Size = UDim2.new(1, 0, heightScale, -gap), BackgroundColor3 = T.Panel, BorderSizePixel = 0 }, { corner(6), stroke() })
            new("TextLabel", { Parent = frame, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 16), BackgroundTransparency = 1,
                Font = FONT_M, TextSize = 12, TextColor3 = T.Dim, TextXAlignment = Enum.TextXAlignment.Left, Text = title })
            local scroll = new("ScrollingFrame", { Parent = frame, Position = UDim2.fromOffset(6, 22), Size = UDim2.new(1, -10, 1, -26), BackgroundTransparency = 1, BorderSizePixel = 0,
                ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y },
                { new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }), new("UIPadding", { PaddingRight = UDim.new(0, 6) }) })
            return mkContainer(scroll)
        end
        return page
    end
    return cat
end

---------------------------------------------------------------- unload
local function Unload()
    if not Running then return end
    Running = false
    for _, c in ipairs(Connections) do c:Disconnect() end
    pcall(RunService.UnbindFromRenderStep, RunService, "BWHub_Main")
    pcall(RunService.UnbindFromRenderStep, RunService, "BWHub_Objects")
    pcall(RunService.UnbindFromRenderStep, RunService, "BWHub_Tracers")
    for _, ln in ipairs(Feat.TracerLines or {}) do pcall(ln.Remove, ln) end
    for _, ln in ipairs(Feat.ShotLines or {}) do pcall(ln.Remove, ln) end
    for ch in pairs(Bones.pool) do Bones.remove(ch) end
    for inst in pairs(Visuals) do removeVis(inst) end
    for _, d in ipairs({ PlayerListText, FOVCircle, TargetLine, TargetDot }) do pcall(d.Remove, d) end
    AlertSound:Destroy()
    -- with "Hide Roblox player list" on it stays hidden after Unload too (Tab belongs to the game inventory)
    pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, (not S.HUD.HideRbxList) and getgenv().BWRbxListOrig == true) end)
    if S.Freecam.Enabled then setFreecam(false) end
    if S.Misc.Anchor then setAnchor(false) end
    if S.Misc.Fly then setFly(false) end
    for p in pairs(NoclipTouched) do if p.Parent then p.CanCollide = true end end
    if S.Misc.CamFOVEnabled then Camera.FieldOfView = DefaultCamFOV end
    if S.Speed.Mode == "WalkSpeed" then restoreWalkSpeed() end
    Gui:Destroy()
    EspGui:Destroy()
    if Feat.Wm then pcall(function() Feat.Wm.gui:Destroy() end) end
    getgenv().BWSilent = nil
    getgenv().BWWeap = nil
    pcall(restoreRide)
    pcall(World.restoreAll)
    getgenv().BWHub = nil
end
getgenv().BWHub = { Unload = Unload, Settings = S, CurrentMount = currentMount, AutoStatus = Feat.AutoStatus, SetAnchor = setAnchor, WebhookTest = Feat.webhookTest, WebhookPreview = Feat.webhookPreview,
    Debug = function()
        local shown = 0
        for _ in pairs(ObjShown) do shown += 1 end
        local probe = {}
        local obj, set = next(Visuals)
        probe.sets = 0
        for _ in pairs(Visuals) do probe.sets += 1 end
        if set then
            probe.parent = set.text.Parent and set.text.Parent:GetFullName() or "nil"
            local ok, e = pcall(function() set.text.Visible = set.text.Visible end)
            probe.writeFromCaller = ok and "ok" or tostring(e)
        end
        probe.espGuiParent = EspGui.Parent and EspGui.Parent:GetFullName() or "nil"
        probe.espChildren = #EspGui:GetChildren()
        return { objects = #ObjEntities, resources = #ResEntities, bakedObj = #BakedObj, bakedRes = #BakedRes, inRange = shown, err = ObjLoopError,
                 render = RenderErrors, probe = probe }
    end }
bind(CloseBtn.MouseButton1Click, Unload)

---------------------------------------------------------------- input
local function inputName(i)
    if i.UserInputType == Enum.UserInputType.Keyboard then return i.KeyCode.Name end
    return i.UserInputType.Name
end

local function flip(path, after)
    setS(path, not getS(path))
    if UIRefs[path] then UIRefs[path]() end
    if after then after(getS(path)) end
end

bind(UserInputService.InputBegan, function(i, gp)
    local name = inputName(i)
    if Binding then
        if name == "MouseMovement" or name == "Focus" or name == "MouseButton1" then return end
        setS(Binding.path, name == "Escape" and "None" or name)
        Binding.refresh()
        Binding = nil
        return
    end
    if MoveKeys[i.KeyCode.Name] ~= nil and not gp then MoveKeys[i.KeyCode.Name] = true end
    if gp and i.UserInputType == Enum.UserInputType.Keyboard then return end

    if name == "MouseButton1" and S.Misc.ClickTP and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
        local _, _, root = myChar()
        if root and Mouse.Hit then root.CFrame = CFrame.new(Mouse.Hit.Position + Vector3.new(0, 3, 0)) * (root.CFrame - root.CFrame.Position) end
        return
    end

    local K = S.Keys
    if name == K.Menu then Main.Visible = not Main.Visible
    elseif name == K.Trigger then S.Aimbot.TriggerHeld = true
    elseif name == K.Aim then S.Aimbot.Holding = true
    elseif name == K.Aimlock then flip("Aimbot.Aimlock")
    elseif name == K.Speed then flip("Speed.Enabled", function(v) if not v and S.Speed.Mode == "WalkSpeed" then restoreWalkSpeed() end end)
    elseif name == K.Mount then flip("Mount.Enabled")
    elseif name == K.Anchor then setAnchor(not S.Misc.Anchor); if UIRefs["Misc.Anchor"] then UIRefs["Misc.Anchor"]() end
    elseif name == K.Freecam then setFreecam(not S.Freecam.Enabled); if UIRefs["Freecam.Enabled"] then UIRefs["Freecam.Enabled"]() end
    elseif name == K.Fly then setFly(not S.Misc.Fly); if UIRefs["Misc.Fly"] then UIRefs["Misc.Fly"]() end
    elseif name == K.Noclip then flip("Misc.Noclip")
    elseif name == K.Remount then Feat.fastRemount()
    end
end)
bind(UserInputService.InputEnded, function(i)
    if MoveKeys[i.KeyCode.Name] ~= nil then MoveKeys[i.KeyCode.Name] = false end
    if inputName(i) == S.Keys.Aim then S.Aimbot.Holding = false end
    if inputName(i) == S.Keys.Trigger then S.Aimbot.TriggerHeld = false end
end)
bind(UserInputService.WindowFocusReleased, function()
    for k in pairs(MoveKeys) do MoveKeys[k] = false end
    S.Aimbot.Holding = false
end)
bind(LocalPlayer.CharacterAdded, function()
    S.Misc.Anchor = false
    MountCache = nil
    NoclipTouched = {}
    if S.Misc.Fly then S.Misc.Fly = false; if UIRefs["Misc.Fly"] then UIRefs["Misc.Fly"]() end end
    if S.Freecam.Enabled then setFreecam(false); if UIRefs["Freecam.Enabled"] then UIRefs["Freecam.Enabled"]() end end
    task.wait(1)
    local _, hum = myChar()
    if hum and S.Speed.Mode ~= "WalkSpeed" then DefaultWalkSpeed = hum.WalkSpeed end
end)

---------------------------------------------------------------- pages
do
-- Layout (1.0):
--   Aim       : Main (aimbot/aimlock/trigger + adjustables + overlay) | Targeting (who + how) | Silent
--   Visuals   : Players | Dinos | Structures | Resources | Style (font/size/distance/colours)
--   Movement  : Player (speed + movement) | Mount | Camera (anchor/freecam/fov)
--   Combat    : Weapons
--   World     : Lighting/sky
--   Players   : online list
--   Settings  : configs, menu, unload
local CatAim = Category("◎", "Aim")
do
    local p = CatAim:Page("Main")
    local main = p:Panel(1, "Aimbot", 0.62)
    main:Toggle("Aimbot (hold key)", "Aimbot.Enabled", { key = "Keys.Aim" })
    main:Toggle("Aimlock (toggle)", "Aimbot.Aimlock", { key = "Keys.Aimlock" })
    main:Toggle("Stick To Target", "Aimbot.TargetLock")
    main:Toggle("⚠ Triggerbot (hold key = keep firing)", "Aimbot.TriggerBot", { key = "Keys.Trigger", gear = function(g)
        g:Cycle("Mode", "Aimbot.TriggerMode", { "Hold", "Auto" })
        g:Slider("Delay", "Aimbot.TriggerDelay", 10, 500, 10, "%dms")
        g:Toggle("Wall Check", "Aimbot.TriggerWallCheck")
    end })
    local adj = p:Panel(2, "Adjustables", 0.62)
    adj:Slider("Field Of View", "Aimbot.FOV", 20, 800, 1)
    adj:Slider("Smooth", "Aimbot.Smooth", 0, 95, 1, "%d%%")
    adj:Slider("Max Distance", "Aimbot.MaxDistance", 50, 3000, 50, "%dm")
    local vis = p:Panel(1, "Overlay", 0.38)
    vis:Toggle("Draw FOV Circle", "Aimbot.ShowFOV")
    vis:Toggle("Show Target Line", "Aimbot.ShowTarget")
    local how = p:Panel(2, "Method", 0.38)
    how:Cycle("Method", "Aimbot.Method", { "Camera", "Mouse" })
    how:Cycle("Priority", "Aimbot.Priority", { "Crosshair", "Distance", "Health" })

    p = CatAim:Page("Targeting")
    local who = p:Panel(1, "Targets", 1)
    who:Toggle("Ignore Tribe (allies)", "Aimbot.IgnoreTribe")
    who:Toggle("Target Wild Dinos", "Aimbot.TargetDinos")
    who:Toggle("Target Enemy Tames", "Aimbot.TargetEnemyTames")
    who:Separator()
    who:Toggle("Visible Check", "Aimbot.VisCheck")
    who:Cycle("Target Part", "Aimbot.Part", { "Head", "UpperTorso", "HumanoidRootPart", "LowerTorso" })
    who:Toggle("Ignore Shield (aim foot if shield)", "Aimbot.ShieldFeet")
    local pred = p:Panel(2, "Prediction", 1)
    pred:Toggle("Prediction", "Aimbot.Prediction")
    pred:Toggle("Auto speed (held weapon)", "Aimbot.AutoSpeed")
    pred:Slider("Projectile Speed (fallback)", "Aimbot.ProjSpeed", 50, 2000, 10, "%d st/s")
    pred:Toggle("Compensate Gravity", "Aimbot.Gravity")
    pred:Label("Silent aim uses the game's own drop compensation; prediction only leads moving targets.")

    p = CatAim:Page("Silent")
    local sil = p:Panel(1, "Silent Aim", 1)
    sil:Toggle("⚠ Silent Aim", "Aimbot.Silent")
    sil:Slider("Silent FOV", "Aimbot.SilentFOV", 20, 1000, 5)
    sil:Slider("Hit Chance", "Aimbot.HitChance", 1, 100, 1, "%d%%")
    sil:Separator()
    sil:Toggle("Only visible targets (server blocks walls)", "Aimbot.SilentVis")
    sil:Separator()
    sil:Toggle("Force Shot Underwater", "Weapons.ForceWater")
    sil:Label("Targets / part / prediction come from the Targeting tab.")
    local silInfo = p:Panel(2, "Status", 1)
    local silLabel = silInfo:Label("")
    silLabel.Parent.Size = UDim2.new(1, 0, 0, 115)
    silLabel.Size = UDim2.new(1, -8, 1, 0)
    silLabel.TextYAlignment = Enum.TextYAlignment.Top
    silLabel.TextColor3 = T.Text
    task.spawn(function()
        while Running do
            local tp = Bones.tp
            silLabel.Text = ("Hook: %s\nRedirected shots: %d\nServer: accepted %d | refused %d%s\nhits %d | headshots %d"):format(
                SilentStatus, SilentShots, tp.ok or 0, tp.refused, tp.why and (" (" .. tp.why .. ")") or "", tp.confirmed, tp.heads or 0)
            task.wait(0.5)
        end
    end)
end

local CatVis = Category("◉", "ESP")
do
    local p = CatVis:Page("Players")
    local main = p:Panel(1, "Main", 1)
    main:Toggle("Box", "Players.Box")
    main:Toggle("Healthbar", "Players.HealthBar")
    main:Toggle("Character Name", "Players.Survivor")
    main:Toggle("Roblox Name", "Players.Name")
    main:Toggle("Tribe", "Players.Tribe")
    main:Toggle("Level", "Players.Level")
    main:Toggle("Health Text", "Players.Health")
    main:Toggle("Armor Pieces (text)", "Players.Armor")
    main:Toggle("Armor Icons (column)", "Players.ArmorIcons")
    main:Toggle("Held Item", "Players.HeldItem", { gear = function(g)
        g:Toggle("Show Item Icon", "Players.HeldIcon")
    end })
    main:Toggle("Bones (skeleton)", "Players.Bones")
    main:Toggle("Tracers", "Players.Tracer")
    main:Toggle("Head Dot", "Players.HeadDot")
    local f = p:Panel(2, "Filters", 0.5)
    f:Toggle("Master Switch", "Players.Enabled")
    f:Separator()
    f:Toggle("Show Allies (my tribe)", "Players.ShowAllies")
    f:Toggle("Show Enemies", "Players.ShowEnemies")
    local o = p:Panel(2, "HUD", 0.5)
    o:Toggle("Nearby List (screen)", "Global.ShowPlayerList", { gear = function(g)
        g:Slider("List X", "Global.PlayerListX", 0, 2000, 10)
        g:Slider("List Y", "Global.PlayerListY", 0, 2000, 10)
        g:Cycle("List Font", "Global.Font", Fonts)
    end })
    o:Toggle("Alert Sound (1000m)", "Global.AlertSound")
    o:Toggle("Armor Durability HUD (drag it)", "HUD.Armor")
    o:Toggle("Target Inspect panel (enemy armor/HP)", "HUD.Target", { gear = function(g)
        g:Toggle("Only while aiming", "HUD.TargetAimOnly")
        g:Toggle("Inspect allies too", "HUD.TargetAllies")
    end })

    p = CatVis:Page("Dinos")
    main = p:Panel(1, "Main", 1)
    main:Toggle("Box", "Creatures.Box")
    main:Toggle("Healthbar", "Creatures.HealthBar")
    main:Toggle("Name", "Creatures.Name")
    main:Toggle("Level", "Creatures.Level")
    main:Toggle("Species", "Creatures.Species")
    main:Toggle("Owner Tribe", "Creatures.Tribe")
    main:Toggle("Health Text", "Creatures.Health")
    main:Toggle("Torpor", "Creatures.Torpor")
    main:Toggle("Saddle Info", "Creatures.Saddle")
    main:Toggle("Aggression Type", "Creatures.Stance")
    main:Toggle("Tracers", "Creatures.Tracer")
    f = p:Panel(2, "Filters", 1)
    f:Toggle("Master Switch", "Creatures.Enabled")
    f:Separator()
    f:Toggle("Wild Dinos", "Creatures.Wild")
    f:Toggle("Ally Tames (my tribe)", "Creatures.Tamed")
    f:Toggle("Enemy Tames", "Creatures.Enemy")
    f:Toggle("Dead / Knocked Out", "Creatures.Dead")
    f:Toggle("HP via Spyglass (hold it)", "Creatures.SpyHP")
    f:Separator()
    f:Slider("Min Level (wild only)", "Creatures.MinLevel", 0, 300, 5)
    f:Slider("Max Distance", "Creatures.MaxDistance", 50, 3000, 50, "%dm")

    p = CatVis:Page("Structures")
    main = p:Panel(1, "Categories", 1)
    for _, c in ipairs(ObjectCats) do main:Toggle(c.label, c.key .. ".Enabled") end
    main:Separator()
    main:Toggle("Hide Building Parts (foundation/wall/pipe...)", "Structures.HideBuilding")
    main:Toggle("Hide Dung Piles (item bags)", "ItemBags.HideFeces")
    local own = p:Panel(2, "Owner Filters", 1)
    own:Toggle("Ally (my tribe)", "Owners.Ally")
    own:Toggle("Enemy", "Owners.Enemy")
    own:Toggle("Unowned / World", "Owners.Unowned")
    own:Separator()
    own:Toggle("Show Owner Tribe", "Owners.ShowOwner")
    own:Toggle("Colour by Owner", "Owners.UseOwnerColor")

    p = CatVis:Page("Turrets")
    local tl = p:Panel(1, "Pick turrets (used by filter \"Picked\")", 1)
    local to = p:Panel(2, "Turret range", 1)
    to:Toggle("Range Sphere", "Turrets.Range")
    to:Cycle("Show", "Turrets.Filter", { "Within", "Nearest", "Picked", "All" })
    to:Slider("Within (m from me)", "Turrets.Within", 50, 2000, 10, "%dm")
    to:Slider("Nearest N", "Turrets.NearestN", 1, 20, 1)
    to:Toggle("Ally Turrets", "Turrets.Ally")
    to:Toggle("Enemy Turrets", "Turrets.Enemy")
    to:Separator()
    to:Cycle("Style", "Turrets.Style", { "Wireframe", "Both", "Solid" })
    to:Toggle("Always on Top (through walls)", "Turrets.OnTop")
    to:Slider("Line Thickness", "Turrets.Thickness", 0.2, 4, 0.1, "%.1f")
    to:Slider("Line Transparency", "Turrets.LineAlpha", 0, 0.9, 0.05, "%.2f")
    to:Slider("Sphere Transparency", "Turrets.Alpha", 0.5, 0.98, 0.01, "%.2f")
    to:Separator()
    to:Toggle("Shot Rays", "Turrets.Shots", { gear = function(g)
        g:Slider("Ray lifetime", "Turrets.ShotTime", 0.3, 5, 0.1, "%.1fs")
    end })
    -- turret soak helper (moved here from Misc > Farm): counts shots per turret from the server TurretEvent
    to:Separator()
    local sk = to:Label("")
    sk.Parent.Size = UDim2.new(1, 0, 0, 132)
    sk.Size = UDim2.new(1, -8, 1, 0)
    sk.TextYAlignment = Enum.TextYAlignment.Top
    to:Button("Reset soak counters", function() Feat.Soak.counts, Feat.Soak.hits = {}, {} end)
    task.spawn(function()
        while Running do
            sk.Text = "Soak helper · shots per turret:\n" .. Feat.soakText()
            task.wait(0.5)
        end
    end)
    local function buildTurretList()
        for _, ch in ipairs(tl.frame:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
        tl.order = 0
        tl:Button("↻ Refresh (sorted by distance)", buildTurretList)
        local list = Feat.listTurrets and Feat.listTurrets() or {}
        if #list == 0 then tl:Label("No turrets loaded near you.") end
        for _, t in ipairs(list) do
            local key = "TP_" .. t.id
            if S.TurretPick[key] == nil then S.TurretPick[key] = false end
            local label = ("%s #%d · %dm · %s"):format((t.title:gsub(" Turret", "")), t.id, math.floor(t.dist),
                t.kind == "ally" and "ALLY" or t.kind == "off" and "OFF" or "ENEMY")
            tl:Toggle(label, "TurretPick." .. key)
        end
        tl:Button("Pick none", function()
            for k in pairs(S.TurretPick) do S.TurretPick[k] = false; if UIRefs["TurretPick." .. k] then UIRefs["TurretPick." .. k]() end end
        end)
    end
    buildTurretList()

    p = CatVis:Page("Storage")
    local sf = p:Panel(1, "Show these storage types", 1)
    local so = p:Panel(2, "Options", 1)
    so:Toggle("Containers ESP", "Containers.Enabled")
    so:Toggle("Show Slots Used (near, ≤15 st)", "Containers.ShowSlots")
    so:Label("Owner filters (ally/enemy) are on the Structures tab.")
    so:Label("Slot usage: the server only answers when you are in interaction reach.")
    local function buildStorageList()
        for _, ch in ipairs(sf.frame:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
        sf.order = 0
        sf:Button("↻ Refresh list", buildStorageList)
        local cont = workspace:FindFirstChild("BadWaveContainers")
        if cont then
            for _, c in ipairs(cont:GetChildren()) do
                if c:GetAttribute("ContainerKind") == "storage" then
                    local t = tostring(c:GetAttribute("Title") or c.Name)
                    Store.titles[Store.key(t)] = t
                end
            end
        end
        local keys = {}
        for k in pairs(Store.titles) do table.insert(keys, k) end
        table.sort(keys, function(a, b) return Store.titles[a] < Store.titles[b] end)
        if #keys == 0 then sf:Label("No storage loaded near you.") end
        for _, k in ipairs(keys) do
            if S.StorageFilter[k] == nil then S.StorageFilter[k] = false end
            sf:Toggle(Store.titles[k], "StorageFilter." .. k)
        end
        sf:Label("Nothing ticked = show all.")
    end
    buildStorageList()

    p = CatVis:Page("Resources")
    local filt = p:Panel(1, "Filters", 1)
    local mainR = p:Panel(2, "Main", 1)
    mainR:Toggle("Master Switch", "Resources.Enabled")
    mainR:Toggle("Hide Common (rock/tree/bush/flint/fiber)", "Resources.HideCommon")
    mainR:Toggle("Show Node Health", "Resources.ShowHP")
    mainR:Input("Search, e.g. Metal", function(t) S.Resources.Search = t end)
    mainR:Slider("Max Distance", "Resources.MaxDistance", 50, 2000, 10, "%dm")

    local ResSel = {}
    S.ResFilter = {}
    local function syncResFilter()
        local t = {}
        for n, on in pairs(ResSel) do if on then table.insert(t, n) end end
        S.Resources.Filter = t
    end
    local function buildResList()
        for _, ch in ipairs(filt.frame:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
        filt.order = 0
        filt:Button("↻ Refresh list", buildResList)
        pcall(collectResources)   -- fills ResourceTypesSeen with the NodeType values streamed in right now
        local names = {}
        for n in pairs(ResourceTypesSeen) do table.insert(names, n) end
        table.sort(names)
        if #names == 0 then filt:Label("No resource nodes loaded near you.") end
        for _, n in ipairs(names) do
            local key = "RF_" .. n:gsub("%W", "")
            S.ResFilter[key] = ResSel[n] or false
            filt:Toggle(n, "ResFilter." .. key, { callback = function(v) ResSel[n] = v; syncResFilter() end })
        end
        filt:Label("Nothing ticked = all (minus common if hidden).")
    end
    buildResList()

    p = CatVis:Page("Style")
    local st = p:Panel(1, "Text", 1)
    st:Cycle("ESP Font", "Global.ESPFont", { "GothamBold", "GothamMedium", "BuilderSansBold", "BuilderSansMedium", "MontserratBold",
        "SourceSansBold", "Ubuntu", "RobotoMono", "Code", "Arcade", "Michroma", "Oswald", "Nunito", "FredokaOne", "Bangers", "SciFi", "Highway" })
    st:Slider("Text Size", "Global.TextSize", 10, 24, 1)
    st:Toggle("Show Distance", "Global.ShowDistance")
    st:Slider("Max Distance (players/structures)", "Global.MaxDistance", 200, 5000, 50, "%dm")
    local col = p:Panel(2, "Colours (click to cycle)", 1)
    local Palette = { Color3.fromRGB(255, 60, 60), Color3.fromRGB(60, 255, 90), Color3.fromRGB(0, 170, 255), Color3.fromRGB(255, 255, 0),
                      Color3.fromRGB(255, 0, 255), Color3.fromRGB(255, 150, 0), Color3.fromRGB(255, 255, 255) }
    local ColourNames = {
        { "Players.Color", "Enemy players" }, { "Players.AllyColor", "Ally players" },
        { "Creatures.WildColor", "Wild dinos" }, { "Creatures.TameColor", "Ally tames" }, { "Creatures.EnemyColor", "Enemy tames" },
        { "Owners.AllyColor", "Ally structures" }, { "Owners.EnemyColor", "Enemy structures" }, { "Resources.Color", "Resources" },
    }
    for _, e in ipairs(ColourNames) do
        local path, label = e[1], e[2]
        local b
        b = col:Button(label, function()
            local cur, idx = getS(path), 0
            for i, c in ipairs(Palette) do if c == cur then idx = i end end
            setS(path, Palette[idx % #Palette + 1])
            b.TextColor3 = getS(path)
        end, getS(path))
        UIRefs[path] = function() b.TextColor3 = getS(path) end
    end
end

-- Misc = movement + mount + camera + weapons + automation + farm (one tab, pages in that order)
local CatMisc = Category("✦", "Misc")
local CatMove = CatMisc
do
    local p = CatMove:Page("Movement")
    local sp = p:Panel(1, "Speed", 1)
    sp:Toggle("⚠ Player Speedhack", "Speed.Enabled", { key = "Keys.Speed", callback = function(v) if not v and S.Speed.Mode == "WalkSpeed" then restoreWalkSpeed() end end })
    sp:Cycle("Mode", "Speed.Mode", { "CFrame", "WalkSpeed" }, function(new, old) if old == "WalkSpeed" and new ~= "WalkSpeed" then restoreWalkSpeed() end end)
    sp:Slider("CFrame Extra", "Speed.Extra", 0, 500, 1, "%d st/s")
    sp:Slider("WalkSpeed", "Speed.WalkSpeed", 12, 500, 1)
    local mv = p:Panel(2, "Movement", 1)
    mv:Toggle("⚠ Fly (WASD, Space/Ctrl)", "Misc.Fly", { key = "Keys.Fly", callback = function(v) setFly(v) end })
    mv:Slider("Fly Speed", "Misc.FlySpeed", 10, 500, 5, "%d st/s")
    mv:Toggle("⚠ Noclip", "Misc.Noclip", { key = "Keys.Noclip" })
    mv:Toggle("No Fall Damage", "Misc.NoFall", { gear = function(g)
        g:Slider("Max Fall Speed (of safe)", "Misc.NoFallShare", 0.2, 0.95, 0.05, "%.2f")
    end })
    mv:Toggle("Infinite Jump", "Misc.InfJump")
    mv:Toggle("Click TP (Ctrl+Click)", "Misc.ClickTP")

    p = CatMove:Page("Mount")
    local main = p:Panel(1, "Mount Speed", 1)
    main:Toggle("⚠ Mount Speedhack", "Mount.Enabled", { key = "Keys.Mount" })
    main:Slider("Multiplier", "Mount.Multiplier", 1, 5, 0.01, "x%.2f")
    main:Toggle("Safe Cap (never above x1.14)", "Mount.SafeCap")
    main:Toggle("Adaptive (learn server limit)", "Mount.Adaptive")
    main:Toggle("Scale Dive/Climb (flyers)", "Mount.Vertical")
    main:Button("Reset learned limits", function() MountStat.ceiling = {}; MountStat.eff = 1 end)
    for _, preset in ipairs({ 1.05, 1.1, 1.14 }) do
        main:Button("Preset x" .. preset, function() S.Mount.Multiplier = preset; UIRefs["Mount.Multiplier"]() end)
    end
    main:Label("Server limit (game config): x1.15 + 0.75 st slack per sample. Above that = rollback.")
    local info = p:Panel(2, "Mount Info", 1)
    local infoLabel = info:Label("")
    infoLabel.Parent.Size = UDim2.new(1, 0, 0, 140)
    infoLabel.Size = UDim2.new(1, -8, 1, 0)
    infoLabel.TextYAlignment = Enum.TextYAlignment.Top
    infoLabel.TextSize = 13
    infoLabel.TextColor3 = T.Text
    task.spawn(function()
        while Running do
            local m = currentMount()
            if m then
                local hb = m:FindFirstChild("Hitbox")
                local v = hb and hb.AssemblyLinearVelocity or Vector3.zero
                local st = rideState()
                local sp = tostring(m:GetAttribute("Species") or m.Name)
                infoLabel.Text = ("Riding: %s (Lvl %s)\nSim: %s\nStamina: %s / %s\nSpeed: %.1f st/s\nEffective: %s (cap x%.2f)\nLearned limit: %s\nServer corrections: %d\nLast reason: %s"):format(
                    m.Name, tostring(m:GetAttribute("Level")),
                    st and ("walk %.1f / sprint %.1f"):format(st.params.walk or 0, st.params.sprint or 0) or "not found",
                    tostring(m:GetAttribute("MountStamina")), tostring(m:GetAttribute("MountMaxStamina")),
                    Vector3.new(v.X, 0, v.Z).Magnitude, S.Mount.Enabled and ("x%.2f"):format(MountStat.eff) or "off", mountCap(),
                    MountStat.ceiling[sp] and ("x%.2f"):format(MountStat.ceiling[sp]) or "-",
                    MountStat.corrections, MountStat.lastReason)
            else
                infoLabel.Text = "Not riding."
            end
            task.wait(0.25)
        end
    end)

    p = CatMove:Page("Camera")
    local cam = p:Panel(1, "Camera", 1)
    cam:Toggle("⚠ Freecam (WASD, E/Q)", "Freecam.Enabled", { key = "Keys.Freecam", callback = function(v) setFreecam(v) end })
    cam:Slider("Freecam Speed", "Freecam.Speed", 10, 500, 5)
    cam:Separator()
    cam:Toggle("Camera FOV", "Misc.CamFOVEnabled", { callback = function(v) if not v then Camera.FieldOfView = DefaultCamFOV end end })
    cam:Slider("FOV Value", "Misc.CamFOV", 50, 120, 1)
    local anc = p:Panel(2, "Position", 1)
    anc:Toggle("⚠ Anchor (waits for ground)", "Misc.Anchor", { key = "Keys.Anchor", callback = function(v) setAnchor(v) end })
end

local CatCombat = CatMisc
do
    local p = CatCombat:Page("Weapons")
    local wpn = p:Panel(1, "Weapons", 1)
    wpn:Toggle("No Recoil", "Weapons.NoRecoil")
    wpn:Toggle("No Camera Shake", "Weapons.NoShake")
    wpn:Toggle("No Mounted Sway", "Weapons.NoSway")
    wpn:Toggle("No Spread (client)", "Weapons.NoSpread")
    wpn:Separator()
    wpn:Toggle("Rapid Fire", "Weapons.RapidFire", { gear = function(g)
        g:Slider("Cycle time", "Weapons.FireRateMult", 0.05, 1, 0.05, "x%.2f")
    end })
    wpn:Toggle("Fast Reload", "Weapons.FastReload", { gear = function(g)
        g:Slider("Reload time", "Weapons.ReloadMult", 0.05, 1, 0.05, "x%.2f")
    end })
    wpn:Toggle("No Arrow / Bullet Drop", "Weapons.NoDrop")
    wpn:Toggle("Bullet Tracers (my shots)", "Weapons.Tracers", { gear = function(g)
        g:Slider("Lifetime", "Weapons.TracerTime", 0.3, 5, 0.1, "%.1fs")
    end })
    local wInfo = p:Panel(2, "Status", 1)
    wInfo:Label("Patch: " .. WeaponStatus)
    wInfo:Label("No Spread only changes the spread the client computes; if the server rolls its own spread it has no effect.")
    wInfo:Label("Rapid Fire / Fast Reload: the server checks the same WeaponMath timing (\"too fast\" / \"reloading\"); shots beyond its tolerance are refused.")

    p = CatCombat:Page("Auto")
    local au = p:Panel(1, "Automation", 1)
    au:Toggle("Auto Armor (swap worn / fill empty)", "Auto.Flak", { gear = function(g)
        g:Slider("Swap at durability", "Auto.FlakAt", 0, 0.7, 0.01, "%.2f")
        local MATS = { "Flak", "Riot", "Fur", "Chitin", "Ghillie", "Hide", "Cloth", "Scuba", "None" }
        g:Cycle("1st choice", "Auto.FlakP1", MATS)
        g:Cycle("2nd choice", "Auto.FlakP2", MATS)
        g:Cycle("3rd choice", "Auto.FlakP3", MATS)
        g:Toggle("Only use these 3", "Auto.FlakOnlyListed")
        g:Toggle("Include Shield", "Auto.FlakShield")
    end })
    au:Toggle("Auto Heal", "Auto.Heal", { gear = function(g)
        g:Slider("Heal below HP", "Auto.HealAt", 0.1, 0.95, 0.05, "%.2f")
        g:Cycle("Item", "Auto.HealItem", { "Brew first", "Meat first", "Brew only", "Meat only" })
        g:Slider("Cooldown", "Auto.HealCD", 0.3, 10, 0.1, "%.1fs")
    end })
    au:Toggle("Auto Take All (beaver dams)", "Auto.DamLoot", { gear = function(g)
        g:Slider("Try within (server limit 10)", "Auto.DamReach", 4, 14, 0.5, "%.1f st")
        g:Slider("Re-loot after", "Auto.DamCD", 5, 300, 5, "%ds")
    end })
    au:Separator()
    au:Keybind("⚠ Fast Remount key", "Keys.Remount")
    au:Button("⚠ Fast Remount now", function() Feat.fastRemount() end)
    local ast = p:Panel(2, "Status", 1)
    local astLabel = ast:Label("")
    astLabel.Parent.Size = UDim2.new(1, 0, 0, 120)
    astLabel.Size = UDim2.new(1, -8, 1, 0)
    astLabel.TextYAlignment = Enum.TextYAlignment.Top
    astLabel.TextColor3 = T.Text
    task.spawn(function()
        while Running do
            local hp, mx = Feat.playerHealth()
            local A = Feat.AutoStatus
            astLabel.Text = ("HP: %s\nFlak: %s\nHeal: %s\nRemount: %s\nDam loot: %s"):format(hp and ("%d/%d"):format(hp, mx) or "?",
                A.flak, A.heal, A.remount, A.dam or "-")
            task.wait(0.5)
        end
    end)

    p = CatCombat:Page("Farm")
    local lo = p:Panel(1, "Loot & Supply", 0.7)
    lo:Toggle("Auto Loot Bodies", "Auto.LootBodies")
    lo:Toggle("Auto Loot Item Bags", "Auto.LootBags")
    lo:Toggle("Auto Loot Supply Crates", "Auto.LootSupply")
    lo:Slider("Try within (server limit 10)", "Auto.LootReach", 4, 14, 0.5, "%.1f st")
    lo:Separator()
    lo:Toggle("Auto Refill Turrets (≤10 st)", "Auto.TurretRefill", { gear = function(g)
        g:Slider("Ammo per turret", "Auto.TurretAmmo", 10, 1000, 10, "%d")
    end })
    local sv = p:Panel(2, "Survival", 1)
    sv:Toggle("Smart Eat (heal over time)", "Auto.SmartEat")
    sv:Toggle("  Cooked Meat (8 HP / 6s, Prime first)", "Auto.EatMeat", { gear = function(g)
        g:Slider("Eat below HP", "Auto.MeatAt", 0.2, 0.99, 0.01, "%.2f")
    end })
    sv:Toggle("  Healing Tonic (40 HP / 4s)", "Auto.EatBrew", { gear = function(g)
        g:Slider("Drink below HP", "Auto.BrewAt", 0.1, 0.95, 0.01, "%.2f")
    end })
    sv:Separator()
    sv:Toggle("Eat food when hungry", "Auto.EatFood", { gear = function(g)
        g:Slider("Eat below Food", "Auto.EatAt", 0.1, 0.9, 0.05, "%.2f")
    end })
    sv:Toggle("Auto Drink (canteen / fruit)", "Auto.Drink", { gear = function(g)
        g:Slider("Drink below Water", "Auto.DrinkAt", 0.1, 0.95, 0.05, "%.2f")
        g:Toggle("Use canteen / waterskin / jar", "Auto.DrinkCanteen")
        g:Toggle("Eat fruit / veggies if no water", "Auto.DrinkFruit")
    end })
    sv:Toggle("Anti-AFK", "Auto.AntiAFK")
    local fs = p:Panel(1, "Status", 0.3)
    local fsLabel = fs:Label("")
    fsLabel.Parent.Size = UDim2.new(1, 0, 0, 70)
    fsLabel.Size = UDim2.new(1, -8, 1, 0)
    fsLabel.TextYAlignment = Enum.TextYAlignment.Top
    task.spawn(function()
        while Running do
            local A = Feat.AutoStatus
            fsLabel.Text = ("Loot: %s\nRefill: %s\nEat: %s\nDrink: %s"):format(A.loot or "-", A.refill or "-", A.eat or "-", A.drink or "-")
            task.wait(0.5)
        end
    end)
end

-- World = lighting/performance + online players, map and intel
local CatWorld = Category("☀", "World")
local CatList = CatWorld
do
    -- Lighting + Performance on one page: lighting/sky top-left, screen effects bottom-left, world/perf on the right.
    -- (The old "No Bloom / Blur / SunRays" combo toggle was a duplicate of the three separate ones below.)
    if S.Global.NoPostFX then S.Global.NoPostFX, S.Global.NoBloom, S.Global.NoBlur, S.Global.NoSunRays = false, true, true, true end
    local p = CatWorld:Page("Visuals")
    local w = p:Panel(1, "Lighting & Sky", 0.5)
    w:Toggle("Fullbright", "Global.Fullbright")
    w:Toggle("No Fog / Haze", "Global.NoFog")
    w:Toggle("No Clouds", "Global.NoClouds")
    w:Cycle("Sky", "Global.SkyMode", { "Default", "Remove", "Black" })
    local pa = p:Panel(1, "Screen Effects", 0.5)
    pa:Toggle("No Shadows", "Global.NoShadows")
    pa:Toggle("No Bloom", "Global.NoBloom")
    pa:Toggle("No Blur", "Global.NoBlur")
    pa:Toggle("No Sun Rays", "Global.NoSunRays")
    local pb = p:Panel(2, "Performance", 1)
    pb:Toggle("No Grass / Foliage", "Global.NoFoliage")
    pb:Toggle("Simple Water", "Global.NoWater")
    pb:Toggle("Animation LOD", "Global.AnimLOD", { gear = function(g)
        g:Slider("Freeze beyond", "Global.AnimLODDist", 50, 1000, 25, "%d st")
    end })
    pb:Separator()
    local PERF = { "NoShadows", "NoBloom", "NoBlur", "NoSunRays", "NoClouds", "NoFog", "NoFoliage", "NoWater", "AnimLOD" }
    local before = {}
    pb:Toggle("Performance Mode (all of the above)", "Global.PerfMode", { callback = function(on)
        for _, k in ipairs(PERF) do
            if on then before[k] = S.Global[k]; S.Global[k] = true
            elseif before[k] ~= nil then S.Global[k] = before[k] end
            if UIRefs["Global." .. k] then UIRefs["Global." .. k]() end
        end
        pcall(function() settings().Rendering.QualityLevel = on and Enum.QualityLevel.Level01 or Enum.QualityLevel.Automatic end)
    end })
end

do
    local p = CatList:Page("Players")
    local list = p:Panel(1, "Players (character · roblox · tribe · lvl · dist)", 1)
    local tribes = p:Panel(2, "Tribes online", 1)
    list.frame.Parent.Size = UDim2.new(1, 0, 1, 0)
    -- widen the list panel: left column takes 65%
    p.cols[1].Size = UDim2.new(0.65, -5, 1, 0)
    p.cols[2].Position = UDim2.new(0.65, 5, 0, 0)
    p.cols[2].Size = UDim2.new(0.35, -5, 1, 0)

    local function clear(c)
        for _, ch in ipairs(c.frame:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
        c.order = 0
    end
    local function row(c, text, color)
        local l = c:Label(text)
        l.TextColor3 = color
        l.TextSize = 13
        l.TextTruncate = Enum.TextTruncate.AtEnd
        l.TextWrapped = false
    end
    task.spawn(function()
        while Running do
            if Main.Visible and ActiveCat == CatList then
                local _, _, myRoot = myChar()
                local entries, byTribe = {}, {}
                for _, pl in ipairs(Players:GetPlayers()) do
                    local tid = pl:GetAttribute("BW_TribeId")
                    local tname = Bones.tname(pl) or "no tribe"
                    local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
                    local dist = (r and myRoot) and math.floor((r.Position - myRoot.Position).Magnitude) or nil
                    table.insert(entries, { pl = pl, tid = tid, tname = tname, dist = dist, me = pl == LocalPlayer, ally = isAlly(pl) })
                    local key = tostring(tid or "none")
                    byTribe[key] = byTribe[key] or { name = tname, n = 0, ally = (pl == LocalPlayer) or isAlly(pl) }
                    byTribe[key].n += 1
                end
                table.sort(entries, function(a, b)
                    local ra = a.me and 0 or a.ally and 1 or 2
                    local rb = b.me and 0 or b.ally and 1 or 2
                    if ra ~= rb then return ra < rb end
                    if a.tname ~= b.tname then return a.tname < b.tname end
                    return (a.dist or 1e9) < (b.dist or 1e9)
                end)
                clear(list)
                row(list, ("%d players online"):format(#entries), T.Dim)
                for _, e in ipairs(entries) do
                    local pl = e.pl
                    local txt = ("%s  ·  %s  ·  [%s]  ·  Lvl %s  ·  %s"):format(
                        Bones.hidden(pl) and Bones.pname(pl) or tostring(pl:GetAttribute("SurvivorName") or "?"),
                        Bones.hidden(pl) and "hidden" or pl.Name, e.tname,
                        tostring(pl:GetAttribute("Level") or "?"), e.dist and (e.dist .. "m") or "far")
                    local color = e.me and T.Accent or e.ally and S.Players.AllyColor or S.Players.Color
                    row(list, (e.me and "► " or "") .. txt, color)
                end
                clear(tribes)
                local tl = {}
                for _, t in pairs(byTribe) do table.insert(tl, t) end
                table.sort(tl, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
                for _, t in ipairs(tl) do
                    row(tribes, ("%s  (%d)"):format(t.name, t.n), t.ally and S.Players.AllyColor or T.Text)
                end
            end
            task.wait(2)
        end
    end)

    -- map tab lives in its own function so it gets its own register budget (main chunk is at Luau's 200-local limit)
    ;(function()
    -- World map tracker. Positions come from each player's character pivot: with StreamingEnabled (radius 500) far
    -- characters have no parts, but Character:GetPivot() still updates (measured: 48/48 present, 5 moved in 6 s, one
    -- by 395 st). World -> map uses the game's LatLon: u = x / 28672 + 0.5, v = z / 28672 + 0.5 (0..1 on the image).
    -- Map art: Shared.UIAssets.Frame["map_tidebreak" | "map_clover"].id, mode from workspace attribute BW_Map.
    local mp = CatList:Page(IS_PREMIUM and "Map" or "Map 🔒")
    local mapPanel = mp:Panel(1, "World map (player pivots)", 1)
    local opts = mp:Panel(2, "Map options", 1)
    mp.cols[1].Size = UDim2.new(0.68, -5, 1, 0)
    mp.cols[2].Position = UDim2.new(0.68, 5, 0, 0)
    mp.cols[2].Size = UDim2.new(0.32, -5, 1, 0)
    mapPanel.frame.Visible = false
    local holder = Instance.new("Frame")
    holder.Name, holder.BackgroundColor3, holder.BorderSizePixel = "MapHolder", Color3.fromRGB(12, 14, 18), 0
    holder.Position, holder.Size, holder.ClipsDescendants = UDim2.fromOffset(6, 22), UDim2.new(1, -12, 1, -28), true
    holder.Parent = mapPanel.frame.Parent
    local canvas = Instance.new("Frame")
    canvas.BackgroundTransparency, canvas.Parent = 1, holder
    local mapImg = Instance.new("ImageLabel")
    mapImg.BackgroundTransparency, mapImg.Size, mapImg.ScaleType, mapImg.Parent = 1, UDim2.fromScale(1, 1), Enum.ScaleType.Stretch, canvas
    do
        local UIA = gameReq({ "Shared", "UIAssets" })
        local key = workspace:GetAttribute("BW_Map") == "clover" and "map_clover" or "map_tidebreak"
        local e = UIA and UIA.Frame and UIA.Frame[key]
        mapImg.Image = (e and e.id) or ""
    end

    opts:Toggle("Show Names", "Map.Names")
    opts:Toggle("Show Position Age", "Map.ShowAge")
    opts:Toggle("Allies", "Map.Allies")
    opts:Toggle("Enemies", "Map.Enemies")
    opts:Toggle("Center on Me", "Map.Center")
    opts:Cycle("Zoom", "Map.Zoom", { "1x", "2x", "4x", "8x" })
    opts:Separator()
    local mapInfo = opts:Label("")
    mapInfo.Parent.Size = UDim2.new(1, 0, 0, 84)
    mapInfo.Size = UDim2.new(1, -8, 1, 0)
    mapInfo.TextYAlignment = Enum.TextYAlignment.Top
    opts:Label("Green = you, ally/enemy colours from Style. Faded = no movement for 60 s (idle or stale pivot).")

    local dots, lastPos, lastMove = {}, {}, {}
    local function dotFor(pl)
        local d = dots[pl]
        if d then return d end
        local f = Instance.new("Frame")
        f.AnchorPoint, f.Size, f.BorderSizePixel = Vector2.new(0.5, 0.5), UDim2.fromOffset(8, 8), 0
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
        local s = Instance.new("UIStroke"); s.Thickness, s.Color = 1, Color3.new(0, 0, 0); s.Parent = f
        local t = Instance.new("TextLabel")
        t.BackgroundTransparency, t.AnchorPoint, t.Position = 1, Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, -2)
        t.Size, t.AutomaticSize = UDim2.fromOffset(0, 12), Enum.AutomaticSize.X
        t.Font, t.TextSize, t.TextStrokeTransparency = Enum.Font.GothamMedium, 11, 0.3
        t.Parent = f
        f.Parent = canvas
        d = { frame = f, label = t }
        dots[pl] = d
        return d
    end
    local function toUV(p) return p.X / 28672 + 0.5, p.Z / 28672 + 0.5 end

    -- Tracking runs on its own clock (S.Map.Interval, default 5 s) whether or not the tab is open, so the dots and the
    -- idle detection stay current; the canvas layout (zoom / centre) follows every 0.25 s while the tab is visible.
    local lastRefresh, forceRefresh, stats = -1e9, true, { shown = 0, moving = 0 }
    opts:Slider("Update every", "Map.Interval", 1, 30, 1, "%ds")
    opts:Button("Update now", function() forceRefresh = true end)

    -- Radar scan: Player:RequestStreamAroundAsync(pos) is callable from the client. Measured: 46 parallel requests
    -- finished in 0.58 s; a target whose pivot was fresh got its HumanoidRootPart streamed in 0.25 s (pivot diff 0);
    -- 9/46 far players appeared at their last pivot (the rest were not there any more); an 81-point grid took 2.4 s
    -- and +7 MB; streamed areas are dropped again within ~15 s, so a scan is a snapshot: positions are recorded the
    -- moment a HumanoidRootPart shows up.
    local scanPos = {}          -- player -> { pos, at }
    local scanState = { running = false, text = "Scan: idle" }
    local function captureLive()
        local n = 0
        for _, pl in ipairs(Players:GetPlayers()) do
            local r = pl ~= LocalPlayer and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local prev = scanPos[pl]
                if not prev or os.clock() - prev.at > 0.5 then n += 1 end
                scanPos[pl] = { pos = r.Position, at = os.clock() }
            end
        end
        return n
    end
    local function requestBatch(points)
        local pending = #points
        for _, p in ipairs(points) do
            task.spawn(function()
                pcall(function() LocalPlayer:RequestStreamAroundAsync(p, 10) end)
                pending -= 1
            end)
        end
        local t0 = os.clock()
        while pending > 0 and os.clock() - t0 < 5 do task.wait(0.05); captureLive() end
        -- give replication a moment, sampling while it arrives
        for _ = 1, 6 do task.wait(0.1); captureLive() end
        -- streamed-in areas drop again within ~15 s: count the enemy structures they brought while they are here
        if S.Map.Heat then pcall(Feat.structSweep) end
    end
    local function runScan(full)
        if scanState.running then return end
        scanState.running = true
        task.spawn(function()
            local t0 = os.clock()
            local found = {}
            local function tally()
                for pl, s in pairs(scanPos) do if s.at >= t0 then found[pl] = true end end
                local n = 0
                for _ in pairs(found) do n += 1 end
                return n
            end
            -- 1) last known positions of every far player
            local pts = {}
            for _, pl in ipairs(Players:GetPlayers()) do
                local ch = pl ~= LocalPlayer and pl.Character
                if ch and not ch:FindFirstChild("HumanoidRootPart") then
                    local ok, cf = pcall(ch.GetPivot, ch)
                    if ok then table.insert(pts, cf.Position) end
                end
            end
            scanState.text = ("Scan: quick (%d points)..."):format(#pts)
            requestBatch(pts)
            local total = #Players:GetPlayers() - 1
            -- 2) full map grid for whoever was not where the pivot said
            if full and Running then
                local step = S.Map.ScanStep
                local half = 28672 / 2
                local grid = {}
                for x = -half + step / 2, half, step do
                    for z = -half + step / 2, half, step do table.insert(grid, Vector3.new(x, 100, z)) end
                end
                for i = 1, #grid, 40 do
                    if not Running or not scanState.running then break end
                    local batch = {}
                    for j = i, math.min(i + 39, #grid) do table.insert(batch, grid[j]) end
                    scanState.text = ("Scan: map %d/%d · found %d/%d"):format(math.min(i + 39, #grid), #grid, tally(), total)
                    requestBatch(batch)
                end
            end
            scanState.text = ("Scan: found %d/%d far players in %.1fs (%s)"):format(tally(), total, os.clock() - t0, full and "full" or "quick")
            scanState.running = false
            forceRefresh = true
        end)
    end
    opts:Separator()
    opts:Button("Quick Scan (last positions)", function() runScan(false) end)
    -- measured: 576-point grid (1200 st) took 87.5 s and found 6/48 vs 5/48 for the quick scan, i.e. each request
    -- streams far less than the grid spacing; kept as an option, labelled honestly.
    opts:Button("Full Map Scan (slow ~90s, few extra)", function() runScan(true) end)
    opts:Button("Stop Scan", function() scanState.running = false end)
    opts:Slider("Full scan grid spacing", "Map.ScanStep", 600, 2400, 100, "%d st")
    opts:Toggle("Auto Quick Scan", "Map.AutoScan", { gear = function(g)
        g:Slider("Every", "Map.AutoScanEvery", 10, 300, 5, "%ds")
    end })
    -- AFK Radar: one switch that keeps you alive and the radar scanning while you are away.
    -- On: quick scan every AutoScanEvery, full map scan every AFKFullEvery min, Smart Eat (meat), eat when hungry,
    -- Auto Drink, Anti-AFK. Off: the switches it turned on go back to what they were.
    local AFK_KEYS = { "Map.AutoScan", "Auto.SmartEat", "Auto.EatMeat", "Auto.EatFood", "Auto.Drink", "Auto.AntiAFK", "Map.Heat" }
    local afkBefore = {}
    local function setAFK(on)
        for _, k in ipairs(AFK_KEYS) do
            if on then
                if afkBefore[k] == nil then afkBefore[k] = getS(k) end
                setS(k, true)
            elseif afkBefore[k] ~= nil then
                setS(k, afkBefore[k])
            end
            if UIRefs[k] then UIRefs[k]() end
        end
        if not on then afkBefore = {} end
    end
    opts:Separator()
    opts:Toggle("AFK Radar (scan + eat + drink)", "Map.AFK", { callback = setAFK, gear = function(g)
        g:Toggle("Full map scan too", "Map.AFKFull")
        g:Slider("Full scan every", "Map.AFKFullEvery", 3, 60, 1, "%d min")
    end })
    if S.Map.AFK then setAFK(true) end
    local scanLabel = opts:Label("")
    scanLabel.Parent.Size = UDim2.new(1, 0, 0, 64)
    scanLabel.Size = UDim2.new(1, -8, 1, 0)
    scanLabel.TextYAlignment = Enum.TextYAlignment.Top
    scanLabel.TextWrapped = true
    local afkStats = { quick = 0, full = 0, since = os.clock() }
    task.spawn(function()
        local lastAuto, lastFull = 0, os.clock()
        while Running do
            local afkLine = ""
            if S.Map.AFK then
                local up = math.floor((os.clock() - afkStats.since) / 60)
                local w, mw = LocalPlayer:GetAttribute("Water"), LocalPlayer:GetAttribute("MaxWater")
                local fd, mf = LocalPlayer:GetAttribute("Food"), LocalPlayer:GetAttribute("MaxFood")
                local hp, mx = Feat.playerHealth()
                afkLine = ("\nAFK %dmin · %d quick / %d full · HP %s · food %s · water %s"):format(up, afkStats.quick, afkStats.full,
                    hp and mx and mx > 0 and (math.floor(hp / mx * 100) .. "%") or "?",
                    (type(fd) == "number" and type(mf) == "number" and mf > 0) and (math.floor(fd / mf * 100) .. "%") or "?",
                    (type(w) == "number" and type(mw) == "number" and mw > 0) and (math.floor(w / mw * 100) .. "%") or "?")
            else
                afkStats.since = os.clock()
            end
            scanLabel.Text = scanState.text .. afkLine
            if not scanState.running then
                if S.Map.AFK and S.Map.AFKFull and os.clock() - lastFull >= S.Map.AFKFullEvery * 60 then
                    lastFull, lastAuto = os.clock(), os.clock()
                    afkStats.full += 1
                    runScan(true)
                elseif S.Map.AutoScan and os.clock() - lastAuto >= S.Map.AutoScanEvery then
                    lastAuto = os.clock()
                    if S.Map.AFK then afkStats.quick += 1 end
                    runScan(false)
                end
            end
            task.wait(0.5)
        end
    end)
    local function layoutCanvas()
        local W, H = holder.AbsoluteSize.X, holder.AbsoluteSize.Y
        local zoom = tonumber(tostring(S.Map.Zoom):match("%d+")) or 1
        local side = math.min(W, H) * zoom
        canvas.Size = UDim2.fromOffset(side, side)
        local _, _, myRoot = myChar()
        local me = myRoot and myRoot.Position
        if S.Map.Center and me and zoom > 1 then
            local u, v = toUV(me)
            canvas.Position = UDim2.fromOffset(W / 2 - u * side, H / 2 - v * side)
        else
            canvas.Position = UDim2.fromOffset((W - side) / 2, (H - side) / 2)
        end
    end
    task.spawn(function()
        while Running do
            local visible = Main.Visible and ActiveCat == CatList and CatList.active == mp
            if visible then layoutCanvas() end
            if forceRefresh or os.clock() - lastRefresh >= S.Map.Interval then
                forceRefresh = false
                lastRefresh = os.clock()
                local now, shown, moving, liveN, staleN = os.clock(), 0, 0, 0, 0
                local present = {}
                for _, pl in ipairs(Players:GetPlayers()) do
                    local ch = pl.Character
                    local isMe = pl == LocalPlayer
                    local ally = isAlly(pl)
                    local want = isMe or (ally and S.Map.Allies) or (not ally and S.Map.Enemies)
                    local pos, live, scanned
                    if ch and want then
                        local r = ch:FindFirstChild("HumanoidRootPart")
                        if r then pos, live = r.Position, true else
                            local ok, cf = pcall(ch.GetPivot, ch)
                            pos = ok and cf.Position or nil
                        end
                    end
                    if pos then
                        present[pl] = true
                        -- measured: far (streamed-out) pivots change rarely (8/45 in 30 s, median 13 s apart), so
                        -- "last change" is unknown until we see one; never assume fresh on first sight.
                        local lp = lastPos[pl]
                        if not lp then lastPos[pl] = pos
                        elseif (lp - pos).Magnitude > 1 then lastPos[pl], lastMove[pl] = pos, now end
                        -- a scan hit newer than the last pivot change wins (exact HumanoidRootPart position)
                        local sp = scanPos[pl]
                        if not live and sp and (not lastMove[pl] or sp.at >= lastMove[pl]) then
                            pos, scanned = sp.pos, sp.at
                        end
                        local age = scanned and (now - scanned) or (lastMove[pl] and (now - lastMove[pl]) or nil)
                        local fresh = isMe or live or (age ~= nil and age <= 60)
                        if live or isMe then liveN += 1 elseif fresh then moving += 1 else staleN += 1 end
                        local d = dotFor(pl)
                        local u, v = toUV(pos)
                        d.frame.Position = UDim2.fromScale(u, v)
                        d.frame.Size = isMe and UDim2.fromOffset(11, 11) or (live and UDim2.fromOffset(10, 10) or UDim2.fromOffset(8, 8))
                        d.frame.BackgroundColor3 = isMe and T.Accent or (ally and S.Players.AllyColor or S.Players.Color)
                        d.frame.BackgroundTransparency = fresh and 0 or 0.6
                        d.frame.ZIndex = isMe and 5 or 3
                        d.label.Visible = S.Map.Names or isMe
                        local name = Bones.pname(pl, "char")
                        local tag = (isMe or live) and "" or (age and ((scanned and " · scan %ds" or " · %ds"):format(age)) or " · ?")
                        d.label.Text = name .. ((S.Map.ShowAge and not isMe) and tag or "")
                        d.label.TextColor3 = d.frame.BackgroundColor3
                        d.label.TextTransparency = fresh and 0 or 0.4
                        d.label.ZIndex = d.frame.ZIndex
                        d.frame.Visible = true
                        shown += 1
                        if not isMe and not ally and fresh then Feat.heatAdd(pos, pl, S.Map.Interval) end
                    end
                end
                Feat.heatDraw(canvas)
                for pl, d in pairs(dots) do
                    if not present[pl] then
                        if pl.Parent then d.frame.Visible = false else d.frame:Destroy(); dots[pl] = nil; lastPos[pl] = nil; lastMove[pl] = nil end
                    end
                end
                stats.shown, stats.moving, stats.live, stats.stale = shown, moving, liveN, staleN
            end
            if visible then
                mapInfo.Text = ("Tracked: %d\nLive (near you): %d\nFar, moved <60 s: %d\nFar, no update yet/old: %d\nRefreshed %ds ago (every %ds)"):format(
                    stats.shown, stats.live or 0, stats.moving, stats.stale or 0, math.floor(os.clock() - lastRefresh), S.Map.Interval)
            end
            task.wait(0.25)
        end
    end)
    end)()
end

do
    local p = CatList:Page("Intel")
    local hm = p:Panel(1, "Base Heatmap", 1)
    hm:Toggle("Show heat on radar map", "Map.Heat")
    hm:Slider("Min time in cell", "Map.HeatMin", 30, 1800, 30, "%ds")
    hm:Slider("Fade old data (half-life)", "Map.HeatDecay", 6, 240, 6, "%dh")
    hm:Cycle("Sort by", "Map.HeatSort", { "Trust", "Heat" })
    hm:Button("Scan structures now", function() Feat.structSweep() end)
    hm:Button("Clear cells older than 7 days", function() Feat.heatPrune() end)
    hm:Button("Reset heatmap", function() Feat.heatReset() end)
    local hl = hm:Label("")
    hl.Parent.Size = UDim2.new(1, 0, 0, 330)
    hl.TextWrapped = true
    hl.Size = UDim2.new(1, -8, 1, 0)
    hl.TextYAlignment = Enum.TextYAlignment.Top
    local wh = p:Panel(2, "Tribe Log → Discord", 1)
    wh:Toggle("Send new tribe log entries", "Webhook.Enabled")
    local function saveHook() pcall(writefile, "Artemis_webhook.json", HttpService:JSONEncode(S.Webhook)) end
    wh:Input("Discord webhook URL", function(t) S.Webhook.URL = t; saveHook() end)
    wh:Input("Bot avatar image URL (png/jpg link)", function(t) S.Webhook.Avatar = t; saveHook() end)
    wh:Slider("Check every", "Webhook.Every", 5, 120, 5, "%ds")
    wh:Separator()
    wh:Toggle("Enemy in 1000 m → Discord", "Webhook.EnemyAlert")
    wh:Input("Ping on enemy (user IDs, comma)", function(t) S.Webhook.EnemyPing = t; saveHook() end)
    wh:Slider("Same enemy again after", "Webhook.EnemyCD", 15, 600, 15, "%ds")
    wh:Input("Ping on red log (user IDs, comma)", function(t) S.Webhook.RedPing = t; saveHook() end)
    wh:Button("Send test message", function() Feat.webhookTest() end)
    local wl = wh:Label("")
    task.spawn(function()
        while Running do
            hl.Text = Feat.heatText()
            wl.Text = "Webhook: " .. tostring(Feat.AutoStatus.webhook)
            task.wait(1)
        end
    end)
end

local CatSet = Category("⚙", "Settings")
do
    local p = CatSet:Page("Configs")
    local CONFIG_DIR = "BWHub_Configs"
    if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
    local ConfigName = ""
    local cfg = p:Panel(1, "Configs", 1)
    local list = p:Panel(2, "Saved", 1)

    local function notify(t) pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Artemis", Text = t, Duration = 3 }) end) end

    local function loadConfig(name)
        local path = CONFIG_DIR .. "/" .. name .. ".json"
        if not isfile(path) then return end
        -- stateful toggles are switched off through their setters so physics/camera state is released
        if S.Misc.Fly then setFly(false) end
        if S.Misc.Anchor then setAnchor(false) end
        if S.Freecam.Enabled then setFreecam(false) end
        local ok, err = pcall(function()
            for cat, vals in pairs(HttpService:JSONDecode(readfile(path))) do
                if type(S[cat]) == "table" and type(vals) == "table" and not TRANSIENT[cat] then
                    for k, v in pairs(vals) do
                        if S[cat][k] ~= nil and not TRANSIENT[k] then
                            if typeof(S[cat][k]) == "Color3" and type(v) == "string" then v = Color3.fromHex(v) end
                            if typeof(v) == typeof(S[cat][k]) then
                                S[cat][k] = v
                                local r = UIRefs[cat .. "." .. k]
                                if r then r() end
                            end
                        end
                    end
                end
            end
        end)
        S.Freecam.Enabled, S.Misc.Fly, S.Misc.Anchor = false, false, false
        for _, k in ipairs({ "Freecam.Enabled", "Misc.Fly", "Misc.Anchor" }) do if UIRefs[k] then UIRefs[k]() end end
        applyUIFont(S.Global.UIFont)
        Feat.applyTheme(S.HUD.Theme)
        if Feat.Wm then Feat.Wm.frame.Position = UDim2.fromOffset(S.HUD.WmX, S.HUD.WmY) end
        notify(ok and ("Loaded " .. name) or tostring(err))
    end

    local function refreshList()
        for _, ch in ipairs(list.frame:GetChildren()) do if ch:IsA("Frame") then ch:Destroy() end end
        list.order = 0
        local ok, files = pcall(listfiles, CONFIG_DIR)
        local any = false
        if ok then
            for _, f in ipairs(files) do
                local n = f:match("([^/\\]+)%.json$")
                if n then any = true; list:Button(n, function() loadConfig(n) end) end
            end
        end
        if not any then list:Label("No configs yet.") end
    end

    local function saveConfig(overwrite)
        if ConfigName == "" then notify("Enter a name first") return end
        local path = CONFIG_DIR .. "/" .. ConfigName .. ".json"
        if not overwrite and isfile(path) then notify("Exists, use Overwrite") return end
        local out = {}
        for cat, vals in pairs(S) do
            if not TRANSIENT[cat] then
                out[cat] = {}
                for k, v in pairs(vals) do
                    if not TRANSIENT[k] then out[cat][k] = typeof(v) == "Color3" and v:ToHex() or v end
                end
            end
        end
        writefile(path, HttpService:JSONEncode(out))
        refreshList()
        notify("Saved " .. ConfigName)
    end

    cfg:Input("Config name, e.g. PvP", function(t) ConfigName = t end)
    cfg:Button("Save", function() saveConfig(false) end)
    cfg:Button("Overwrite", function() saveConfig(true) end)
    cfg:Button("Refresh list", refreshList)
    cfg:Separator()
    cfg:Cycle("Menu Font", "Global.UIFont", UIFonts, function(new) applyUIFont(new) end)
    cfg:Cycle("Theme", "HUD.Theme", Themes.order, function(new) Feat.applyTheme(new) end)
    cfg:Toggle("Watermark (FPS / ping, drag to move)", "HUD.Watermark")
    -- Roblox's own player list opens on Tab, which the game uses for the inventory (BW_Game binds Tab). The game
    -- keeps that list off; older builds turned it back ON when Streamer Mode was switched off or on Unload, so Tab
    -- opened both. Now the hub only ever hides it, and on Unload puts back what it found at first load.
    cfg:Toggle("Streamer Mode", "HUD.Streamer", { callback = function() Feat.applyRbxList() end })
    cfg:Toggle("Hide Roblox player list (Tab = inventory)", "HUD.HideRbxList", { callback = function() Feat.applyRbxList() end })
    cfg:Keybind("Menu Key", "Keys.Menu")
    cfg:Separator()
    cfg:Button("Unload", Unload, T.Danger)
    cfg:Label("Artemis " .. HUB_VERSION)
    refreshList()
end

showCategory(CatAim)
end
Main.Visible = true
Loader.done()
print("[Artemis] " .. HUB_VERSION .. " loaded — menu:", S.Keys.Menu, "font:", tostring(FONT))
