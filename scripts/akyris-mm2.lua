--[[
    Akyris Hub — MM2 Role Edition (Full Build)
    - Tabs: Sheriff, Murderer, Auto-Farm, Visuals, Players, Stats, Settings
    - Vector Tab Icons: Gun (Sheriff), Blade (Murderer), Bars (Auto-Farm), Eye (Visuals), Users (Players), Chart (Stats), Gear (Settings)
    - Settings: Save/Load/Reset Config, UI Color (syncs "A" button), UI Size
    - Visuals: Low Graphics, World Tint, Weather, Role ESP + PlayerCards
    - Stats: Coins, Gems, Level, XP to Next Level, Match Intel, Session Coins, FPS/Ping
    - Auto-Farm: Single anti-kick toggle (22 st/s safe glide, dt cap, upright pose, map-clamped fallback)
    - YARHM-style Auto-Shoot: Lock-on + click/tap anywhere while holding Gun shoots Murderer
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local VirtualUser = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
-- The live mirror is checked first so the newest build always wins; the GitHub copy
-- is used only if the mirror is unreachable.
local UI_URL = "https://work-1-hcgyixcewvijgxbz.prod-runtime.all-hands.dev/akyris-ui.lua"
local UI_URL_FALLBACK = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/Akryris-ui/akyris-ui.lua"
local AKYRIS_LOGO = "rbxassetid://116079773028364"
local CONFIG_PATH = "AkyrisHub_MM2_Config.json"

local function getEnv()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then return env end
    end
    return _G
end
local env = getEnv()

-- Always resolves the CURRENT build: a module cached in the global env by an older
-- script is ignored, so the UI can never silently fall back to a stale copy.
local function isCurrentAkyris(lib)
    return type(lib) == "table"
        and type(lib.CreateWindow) == "function"
        and lib.DefaultLogo == AKYRIS_LOGO
end

local function loadAkyrisUI()
    if isCurrentAkyris(env.AkyrisHub) then
        return env.AkyrisHub
    end
    local lastError
    for _, url in ipairs({ UI_URL, UI_URL_FALLBACK }) do
        local ok, result = pcall(function()
            local source = game:HttpGet(url, true)
            return loadstring(source)()
        end)
        if ok and isCurrentAkyris(result) then
            env.AkyrisHub = result
            return result
        end
        lastError = ok and "la libreria descargada no es la nueva" or result
    end
    error("[Akyris] no se pudo cargar la libreria nueva: " .. tostring(lastError), 0)
end

local Akyris = loadAkyrisUI()

-- Warm the logo before any window exists so the splash paints it on the first frame
if Akyris.Icons and type(Akyris.Icons.BuildLocalAsset) == "function" then
    pcall(Akyris.Icons.BuildLocalAsset)
end
local BASE_WINDOW_SIZE = Vector2.new(840, 550)
local Window = Akyris:CreateWindow({
    Name = "Akyris Hub",
    Subtitle = "MM2 Role Edition",
    Logo = "rbxassetid://116079773028364",
    Theme = "Red",
    ToggleKey = Enum.KeyCode.RightShift,
    Watermark = true,
    KeybindHUD = true,
    Blur = true,
    Size = BASE_WINDOW_SIZE,
})
if not Window then return end

-- Shared State
local State = {
    -- Sheriff
    AutoGun = false, AutoGunReturn = true, GunDropESP = false,
    AutoShoot = false, AutoShootOnClick = true,
    LockRadius = 220, ShowLockCursor = true,
    ShootOffset = 2.6, PingMult = 1, InstaKillShoot = false,
    SheriffAimAtMurder = false, SpectateMurderer = false,
    -- Murderer
    KillAllMurdererOnly = false, KillDelay = 0.22,
    KillAura = false, KillAuraRange = 16,
    AutoKnifeThrow = false, ThrowRadius = 140,
    TrapESP = false, SpectateSheriff = false,
    -- Auto-Farm (Single Anti-Kick Mode)
    AutoCoins = false,
    -- Visuals
    SeeRoles = false, ShowPlayerCards = true, HideSelfESP = false, RoundTimer = false,
    Fullbright = false, LowGraphics = false,
    WorldTintEnabled = false, WorldTintColor = { 167, 139, 250 }, WorldTintStrength = 0.25,
    Weather = "Clear",
    -- Players
    Fly = false, FlySpeed = 50,
    InfJump = false, InfJumpCap2 = false,
    HitboxSize = 1, LoopHitbox = false, AggressiveHitbox = false,
    WalkSpeed = 16, FOV = 70, LoopWsFov = false,
    CtrlClickTP = false, AimLock = false, AimTarget = nil,
    FlingTarget = nil, AntiFling = false,
    NoClip = false, AntiAfk = true,
    -- Stats
    StatsRefreshRate = 0.5,
    XpCurveBase = 100,
    XpCurveGrowth = 1.25,
    -- Settings / UI
    UIColor = { 139, 92, 246 },
    UIScale = 1.0,
}

local sessionCoinsFarmed = 0
local memoryConfig = nil

local function findMainWindowFrame()
    if not Window.ScreenGui then return nil end
    local best, bestArea = nil, 0
    for _, d in ipairs(Window.ScreenGui:GetDescendants()) do
        if d:IsA("Frame") and d.Visible and d.Name ~= "AkyrisLockCursor" then
            local sz = d.AbsoluteSize
            local area = sz.X * sz.Y
            if area > bestArea and sz.X >= 320 and sz.Y >= 220 then
                bestArea, best = area, d
            end
        end
    end
    return best
end

local function recolorTopToggleButton(col)
    if not Window.ScreenGui then return end
    for _, obj in ipairs(Window.ScreenGui:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Text == "A" then
            local parent = obj.Parent
            if parent and (parent:IsA("Frame") or parent:IsA("TextButton") or parent:IsA("ImageButton")) then
                parent.BackgroundColor3 = col
                local st = parent:FindFirstChildOfClass("UIStroke")
                if st then st.Color = col end
            end
            obj.TextColor3 = Color3.new(1, 1, 1)
        end
    end
end

local function applyUISettings()
    local c = State.UIColor or { 139, 92, 246 }
    local col = Color3.fromRGB(c[1] or 139, c[2] or 92, c[3] or 246)

    if Window.Theme and type(Window.Theme.SetAccent) == "function" then
        pcall(function() Window.Theme:SetAccent(col) end)
    end
    recolorTopToggleButton(col)

    local scale = math.clamp(tonumber(State.UIScale) or 1.0, 0.75, 1.25)
    local mainFrame = findMainWindowFrame()
    if mainFrame then
        local uiScale = mainFrame:FindFirstChildOfClass("UIScale")
        if not uiScale then
            uiScale = Instance.new("UIScale")
            uiScale.Parent = mainFrame
        end
        uiScale.Scale = scale
    end
end

local function saveConfig()
    local payload = {}
    for k, v in pairs(State) do
        if type(v) ~= "userdata" and type(v) ~= "function" then
            payload[k] = v
        end
    end
    local encoded = HttpService:JSONEncode(payload)
    memoryConfig = encoded
    if type(writefile) == "function" then
        pcall(writefile, CONFIG_PATH, encoded)
    end
end

local function loadConfig()
    local raw = memoryConfig
    if (not raw or raw == "") and type(isfile) == "function" and type(readfile) == "function" then
        if pcall(isfile, CONFIG_PATH) and isfile(CONFIG_PATH) then
            pcall(function() raw = readfile(CONFIG_PATH) end)
        end
    end
    if not raw or raw == "" then return false end
    local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
    if not ok or type(decoded) ~= "table" then return false end
    for k, v in pairs(decoded) do
        if State[k] ~= nil then State[k] = v end
    end
    applyUISettings()
    return true
end

-- Custom vector tab icons (no emojis)
local ICON_COLOR = Color3.fromRGB(167, 139, 250)
local function clearIconHolder(tab)
    if not tab or not tab._button then return nil end
    local holder = tab._button:FindFirstChildOfClass("Frame")
    if not holder then return nil end
    for _, c in ipairs(holder:GetChildren()) do c:Destroy() end
    return holder
end

local function makeBar(parent, w, h, x, y, rot)
    local f = Instance.new("Frame")
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.Size = UDim2.fromOffset(w, h)
    f.Position = UDim2.fromOffset(x, y)
    f.Rotation = rot or 0
    f.BackgroundColor3 = ICON_COLOR
    f.BorderSizePixel = 0
    f.ZIndex = 16
    f.Parent = parent
    Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
    return f
end

local function setVectorIcon(tab, kind)
    local h = clearIconHolder(tab)
    if not h then return end
    local cx, cy = 10, 10
    if kind == "gun" then
        makeBar(h, 15, 3.2, cx + 0.5, cy - 2.5, 0)
        makeBar(h, 4.5, 8.5, cx - 3.5, cy + 2.5, 18)
        makeBar(h, 5.5, 2.0, cx + 0.5, cy + 0.5, 0)
    elseif kind == "eye" then
        local outer = Instance.new("Frame")
        outer.AnchorPoint = Vector2.new(0.5, 0.5); outer.Position = UDim2.fromOffset(cx, cy)
        outer.Size = UDim2.fromOffset(16, 10); outer.BackgroundTransparency = 1; outer.ZIndex = 16; outer.Parent = h
        Instance.new("UICorner", outer).CornerRadius = UDim.new(1, 0)
        local st = Instance.new("UIStroke", outer); st.Color = ICON_COLOR; st.Thickness = 1.8
        local iris = Instance.new("Frame")
        iris.AnchorPoint = Vector2.new(0.5, 0.5); iris.Position = UDim2.fromOffset(cx, cy)
        iris.Size = UDim2.fromOffset(6.5, 6.5); iris.BackgroundTransparency = 1; iris.ZIndex = 16; iris.Parent = h
        Instance.new("UICorner", iris).CornerRadius = UDim.new(1, 0)
        local ist = Instance.new("UIStroke", iris); ist.Color = ICON_COLOR; ist.Thickness = 1.4
        makeBar(h, 3, 3, cx, cy, 0)
    elseif kind == "blade" then
        makeBar(h, 15, 2.6, cx + 1, cy - 1, -45)
        makeBar(h, 7, 2.2, cx - 2, cy + 2, 45)
    elseif kind == "bars" then
        makeBar(h, 3, 7, 5, 13, 0)
        makeBar(h, 3, 12, 10, 10.5, 0)
        makeBar(h, 3, 15, 15, 9, 0)
    elseif kind == "users" then
        local head = Instance.new("Frame")
        head.AnchorPoint = Vector2.new(0.5, 0.5); head.Position = UDim2.fromOffset(cx, 6.5)
        head.Size = UDim2.fromOffset(6.5, 6.5); head.BackgroundColor3 = ICON_COLOR; head.BorderSizePixel = 0; head.ZIndex = 16; head.Parent = h
        Instance.new("UICorner", head).CornerRadius = UDim.new(1, 0)
        local body = Instance.new("Frame")
        body.AnchorPoint = Vector2.new(0.5, 0.5); body.Position = UDim2.fromOffset(cx, 15.5)
        body.Size = UDim2.fromOffset(13, 6.5); body.BackgroundColor3 = ICON_COLOR; body.BorderSizePixel = 0; body.ZIndex = 16; body.Parent = h
        Instance.new("UICorner", body).CornerRadius = UDim.new(0.6, 0)
    elseif kind == "chart" then
        makeBar(h, 3, 6, 5, 13.5, 0)
        makeBar(h, 3, 11, 10, 11, 0)
        makeBar(h, 3, 15, 15, 9, 0)
        makeBar(h, 14, 1.8, 10, 16.5, 0)
    elseif kind == "gear" then
        makeBar(h, 14, 2.4, cx, cy, 0)
        makeBar(h, 14, 2.4, cx, cy, 60)
        makeBar(h, 14, 2.4, cx, cy, -60)
        local hub = Instance.new("Frame")
        hub.AnchorPoint = Vector2.new(0.5, 0.5); hub.Position = UDim2.fromOffset(cx, cy)
        hub.Size = UDim2.fromOffset(7, 7); hub.BackgroundColor3 = Color3.fromRGB(16, 15, 26); hub.BorderSizePixel = 0; hub.ZIndex = 17; hub.Parent = h
        Instance.new("UICorner", hub).CornerRadius = UDim.new(1, 0)
    end
end

-- Helpers
local ROLE_COLORS = {
    Murderer = Color3.fromRGB(239, 68, 68),
    Sheriff  = Color3.fromRGB(59, 130, 246),
    Innocent = Color3.fromRGB(34, 197, 94),
}

local function getRoot(plr)
    local char = (plr or LocalPlayer).Character
    return char and char:FindFirstChild("HumanoidRootPart")
end
local function isAlive(plr)
    local char = plr and plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0 and char:FindFirstChild("HumanoidRootPart") ~= nil
end
local function hasTool(plr, names)
    if not plr then return false end
    if type(names) == "string" then names = { names } end
    local bp = plr:FindFirstChildOfClass("Backpack")
    local char = plr.Character
    for _, name in ipairs(names) do
        if bp and bp:FindFirstChild(name) then return true end
        if char and char:FindFirstChild(name) then return true end
    end
    return false
end
local function findPlayerMatch(query)
    if not query or query == "" then return nil end
    local q = string.lower(query)
    local isHandle = q:sub(1, 1) == "@"
    if isHandle then q = q:sub(2) end
    for _, p in ipairs(Players:GetPlayers()) do
        if isHandle then
            if string.lower(p.Name):sub(1, #q) == q then return p end
        else
            if string.lower(p.Name):find(q, 1, true) or string.lower(p.DisplayName):find(q, 1, true) then
                return p
            end
        end
    end
end
local function setNoClip(enabled)
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then part.CanCollide = not enabled end
    end
end
local function tp(cf)
    local r = getRoot()
    if not r then return end
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
    r.CFrame = cf
end
local function touchPart(part)
    local r = getRoot()
    if not r or not part or not part:IsA("BasePart") then return end
    if firetouchinterest then
        pcall(function()
            firetouchinterest(r, part, 0)
            task.wait()
            firetouchinterest(r, part, 1)
        end)
    end
end

-- FlyUtility
local Fly = {}
do
    local active, speed, accel, curSpeed, dir = false, 50, 2, 0, Vector3.zero
    local gyro, vel, conn
    local function stop()
        if conn then conn:Disconnect(); conn = nil end
        if gyro then gyro:Destroy(); gyro = nil end
        if vel then vel:Destroy(); vel = nil end
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
        active, curSpeed = false, 0
    end
    function Fly.SetSpeed(v) speed = math.max(0, tonumber(v) or 50) end
    function Fly.SetEnabled(on)
        if not on then stop(); return end
        if active then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then return end
        active = true
        gyro = Instance.new("BodyGyro"); gyro.P = 1e5; gyro.MaxTorque = Vector3.new(1/0,1/0,1/0); gyro.CFrame = root.CFrame; gyro.Parent = root
        vel = Instance.new("BodyVelocity"); vel.P = 1e5; vel.MaxForce = Vector3.new(1/0,1/0,1/0); vel.Velocity = Vector3.zero; vel.Parent = root
        hum.PlatformStand = true
        conn = RunService.Heartbeat:Connect(function()
            if not active or not LocalPlayer.Character then stop(); return end
            local r = getRoot(); local h = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if not r or not h or h.Health <= 0 then stop(); return end
            if h.MoveDirection.Magnitude > 0.01 then
                curSpeed = math.min(speed, curSpeed + accel); dir = h.MoveDirection.Unit
            else
                curSpeed = math.max(0, curSpeed - accel)
            end
            local flat = Vector3.new(dir.X, 0, dir.Z)
            local horiz = flat.Magnitude > 0 and flat.Unit * curSpeed or Vector3.zero
            local look = Camera.CFrame.LookVector.Unit
            local dot = dir:Dot(look)
            local sign = dot < 0 and -1 or 1
            local lookFlat = Vector3.new(look.X, 0, look.Z)
            local align = lookFlat.Magnitude > 0 and math.abs(dir:Dot(lookFlat.Unit)) or 0
            vel.Velocity = Vector3.new(horiz.X, look.Y * sign * align * curSpeed, horiz.Z)
            local pitch = -math.rad(sign * (curSpeed / math.max(speed, 1)) * 30)
            gyro.CFrame = CFrame.new(r.Position, r.Position + look) * CFrame.Angles(pitch, 0, 0)
        end)
    end
    LocalPlayer.CharacterRemoving:Connect(stop)
end

-- Lock-on Cursor
local cursorGui = Instance.new("ScreenGui")
cursorGui.Name = "AkyrisLockCursor"
cursorGui.IgnoreGuiInset = true
cursorGui.ResetOnSpawn = false
cursorGui.Parent = Window.ScreenGui

local lockFrame = Instance.new("Frame")
lockFrame.AnchorPoint = Vector2.new(0.5, 0.5); lockFrame.Size = UDim2.fromOffset(44, 44)
lockFrame.BackgroundTransparency = 1; lockFrame.Visible = false; lockFrame.ZIndex = 950; lockFrame.Parent = cursorGui
Instance.new("UICorner", lockFrame).CornerRadius = UDim.new(1, 0)
local lockStroke = Instance.new("UIStroke", lockFrame); lockStroke.Color = Color3.fromRGB(239, 68, 68); lockStroke.Thickness = 2
local lockDot = Instance.new("Frame", lockFrame)
lockDot.AnchorPoint = Vector2.new(0.5, 0.5); lockDot.Position = UDim2.fromScale(0.5, 0.5)
lockDot.Size = UDim2.fromOffset(6, 6); lockDot.BackgroundColor3 = Color3.fromRGB(167, 139, 250); lockDot.BorderSizePixel = 0
Instance.new("UICorner", lockDot).CornerRadius = UDim.new(1, 0)
local lockTag = Instance.new("TextLabel", lockFrame)
lockTag.AnchorPoint = Vector2.new(0.5, 0); lockTag.Position = UDim2.new(0.5, 0, 1, 4)
lockTag.Size = UDim2.fromOffset(185, 18); lockTag.BackgroundColor3 = Color3.fromRGB(18, 16, 28); lockTag.BackgroundTransparency = 0.2
lockTag.Font = Enum.Font.GothamBold; lockTag.TextSize = 10; lockTag.TextColor3 = Color3.new(1, 1, 1)
Instance.new("UICorner", lockTag).CornerRadius = UDim.new(0, 6)

-- Tabs
local sheriffTab  = Window:AddTab({ Name = "Sheriff",   Icon = "shield",    Title = "Sheriff Actions",  Badge = "LIVE" })
local murdererTab = Window:AddTab({ Name = "Murderer",  Icon = "sword",     Title = "Murderer Actions", Badge = "LIVE" })
local farmTab     = Window:AddTab({ Name = "Auto-Farm", Icon = "coins",     Title = "Coin Farm" })
local visTab      = Window:AddTab({ Name = "Visuals",   Icon = "eye",       Title = "Visuals & World" })
local playersTab  = Window:AddTab({ Name = "Players",   Icon = "users",     Title = "Players" })
local statsTab    = Window:AddTab({ Name = "Stats",     Icon = "bar-chart", Title = "Player Stats" })
local settingsTab = Window:AddTab({ Name = "Settings",  Icon = "settings",  Title = "Hub Settings" })

setVectorIcon(sheriffTab,  "gun")
setVectorIcon(murdererTab, "blade")
setVectorIcon(farmTab,     "bars")
setVectorIcon(visTab,      "eye")
setVectorIcon(playersTab,  "users")
setVectorIcon(statsTab,    "chart")
setVectorIcon(settingsTab, "gear")

-- MM2 Data & Helpers
local mm2PlayerData = {}
local coinCollectedRemote
pcall(function()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local gp = remotes and remotes:FindFirstChild("Gameplay")
    local pdc = gp and gp:FindFirstChild("PlayerDataChanged")
    if pdc then pdc.OnClientEvent:Connect(function(d) mm2PlayerData = d or {} end) end
    coinCollectedRemote = gp and gp:FindFirstChild("CoinCollected")
end)

local function getRole(plr)
    if hasTool(plr, "Knife") then return "Murderer" end
    if hasTool(plr, { "Gun", "Revolver" }) then return "Sheriff" end
    local d = mm2PlayerData[plr.Name]
    if d and d.Role then return d.Role end
    return "Innocent"
end
local function findMurderer()
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer and getRole(p) == "Murderer" then return p end end
end
local function findSheriff()
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer and getRole(p) == "Sheriff" then return p end end
end
local function getMM2Map()
    for _, o in ipairs(Workspace:GetChildren()) do
        if o:FindFirstChild("CoinContainer") then return o end
    end
    for _, o in ipairs(Workspace:GetDescendants()) do
        if o.Name == "CoinContainer" then return o.Parent end
    end
end
local function findGunDrop()
    local map = getMM2Map()
    if map and map:FindFirstChild("GunDrop") then return map.GunDrop end
    return Workspace:FindFirstChild("GunDrop", true)
end
local function getPredictedPos(plr)
    local char = plr and plr.Character
    local hrp = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart"))
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp then return Vector3.zero end
    local vel = hrp.AssemblyLinearVelocity
    local dir = hum and hum.MoveDirection or Vector3.zero
    local pos = hrp.Position + (vel * Vector3.new(0.75, 0.5, 0.75)) * (State.ShootOffset / 15) + dir * State.ShootOffset
    local pingMs = LocalPlayer:GetNetworkPing() * 1000
    return pos * ((pingMs * ((State.PingMult - 1) * 0.01)) + 1)
end

local function isHoldingGun()
    local char = LocalPlayer.Character
    if not char then return nil end
    return char:FindFirstChild("Gun") or char:FindFirstChild("Revolver")
end

local alive = true
local function fireSheriffAtMurderer(murderer)
    local char, root = LocalPlayer.Character, getRoot()
    local gun = isHoldingGun()
    if not char or not root or not gun or not murderer or not isAlive(murderer) then return false end
    local mRoot = getRoot(murderer)
    if not mRoot then return false end
    if (mRoot.Position - root.Position).Magnitude > State.LockRadius then return false end

    local targetPos = State.InstaKillShoot and mRoot.Position or getPredictedPos(murderer)
    local origin = (char:FindFirstChild("RightHand") and char.RightHand.Position) or root.Position

    local prevCam = Camera.CFrame
    Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, targetPos)

    local shootRem = gun:FindFirstChild("Shoot") or gun:FindFirstChildWhichIsA("RemoteEvent", true)
    if shootRem and shootRem:IsA("RemoteEvent") then
        pcall(function() shootRem:FireServer(CFrame.new(origin), CFrame.new(targetPos)) end)
    end
    pcall(function() gun:Activate() end)

    if not State.SheriffAimAtMurder then
        task.delay(0.04, function()
            if alive and Camera then Camera.CFrame = prevCam end
        end)
    end
    return true
end

-- Sheriff Tab
local sLeft = sheriffTab:AddSection({ Name = "Lock-On & Shooting", Side = "Left" })
sLeft:AddToggle({ Name = "Auto-Shoot Lock (Click Anywhere)", Default = true, Flag = "SH_ShootClick", Callback = function(v) State.AutoShootOnClick = v end })
sLeft:AddToggle({ Name = "Instant Auto-Fire Loop", Flag = "SH_Shoot", Callback = function(v) State.AutoShoot = v end })
sLeft:AddToggle({ Name = "Lock Cursor (On/Off)", Default = true, Flag = "SH_Cursor", Callback = function(v) State.ShowLockCursor = v; if not v then lockFrame.Visible = false end end })
sLeft:AddToggle({ Name = "Camera Aim at Murderer", Flag = "SH_CamLock", Callback = function(v) State.SheriffAimAtMurder = v end })
sLeft:AddSlider({ Name = "Lock Radius", Min = 30, Max = 350, Increment = 5, Default = 220, Suffix = " st", Flag = "SH_Rad", Callback = function(v) State.LockRadius = v end })
sLeft:AddSlider({ Name = "Shoot Offset", Min = 0, Max = 6, Increment = 0.2, Default = 2.6, Flag = "SH_Off", Callback = function(v) State.ShootOffset = v end })
sLeft:AddToggle({ Name = "Instakill Shoot", Flag = "SH_Insta", Callback = function(v) State.InstaKillShoot = v end })

local sRight = sheriffTab:AddSection({ Name = "Gun Recovery & Intel", Side = "Right" })
sRight:AddToggle({ Name = "Auto Grab Dropped Gun", Flag = "SH_Gun", Callback = function(v) State.AutoGun = v end })
sRight:AddToggle({ Name = "Return After Grab", Default = true, Flag = "SH_GunRet", Callback = function(v) State.AutoGunReturn = v end })
sRight:AddToggle({ Name = "Dropped Gun ESP", Flag = "SH_GunESP", Callback = function(v) State.GunDropESP = v end })
sRight:AddToggle({ Name = "Spectate Murderer", Flag = "SH_SpecM", Callback = function(v) State.SpectateMurderer = v end })
sRight:AddButton({ Name = "TP to Dropped Gun", Callback = function()
    local g = findGunDrop()
    if not g then Window:Notify({ Title = "Sheriff", Content = "No dropped gun.", Type = "warning" }); return end
    local prev = LocalPlayer.Character and LocalPlayer.Character:GetPivot()
    tp(g.CFrame + Vector3.new(0, 1.5, 0))
    touchPart(g)
    task.wait(0.25)
    if prev then tp(prev) end
end })
sRight:AddButton({ Name = "Chat Murderer Name", Callback = function()
    local m = findMurderer()
    local msg = "Murderer: " .. (m and m.Name or "Unknown")
    local ch = TextChatService:FindFirstChild("TextChannels")
    for _, c in ipairs(ch and ch:GetChildren() or {}) do
        if c.Name ~= "RBXSystem" and c.SendAsync then pcall(function() c:SendAsync(msg) end) end
    end
end })

-- Murderer Tab
local muLeft = murdererTab:AddSection({ Name = "Elimination", Side = "Left" })
muLeft:AddToggle({ Name = "Kill All (Murderer Only)", Flag = "MU_KillAll", Callback = function(v) State.KillAllMurdererOnly = v end })
muLeft:AddSlider({ Name = "Kill Step Delay", Min = 0.1, Max = 1.5, Increment = 0.05, Default = 0.22, Suffix = "s", Flag = "MU_Delay", Callback = function(v) State.KillDelay = v end })
muLeft:AddToggle({ Name = "Murderer Kill Aura", Flag = "MU_Aura", Callback = function(v) State.KillAura = v end })
muLeft:AddSlider({ Name = "Aura Range", Min = 6, Max = 32, Increment = 1, Default = 16, Suffix = " st", Flag = "MU_Range", Callback = function(v) State.KillAuraRange = v end })

local muRight = murdererTab:AddSection({ Name = "Throwing, Traps & Intel", Side = "Right" })
muRight:AddToggle({ Name = "Auto Knife Throw", Flag = "MU_Throw", Callback = function(v) State.AutoKnifeThrow = v end })
muRight:AddSlider({ Name = "Throw Radius", Min = 25, Max = 300, Increment = 5, Default = 140, Suffix = " st", Flag = "MU_TRad", Callback = function(v) State.ThrowRadius = v end })
muRight:AddToggle({ Name = "Trap ESP", Flag = "MU_TrapESP", Callback = function(v) State.TrapESP = v end })
muRight:AddToggle({ Name = "Spectate Sheriff", Flag = "MU_SpecS", Callback = function(v) State.SpectateSheriff = v end })
muRight:AddButton({ Name = "TP to Sheriff", Callback = function()
    local s = findSheriff(); local r = s and getRoot(s)
    if r then tp(r.CFrame * CFrame.new(0, 0, 2.2)) end
end })

-- Auto-Farm Tab (Single Anti-Kick Option)
local fLeft = farmTab:AddSection({ Name = "Coin Farm", Side = "Left" })
local fRight = farmTab:AddSection({ Name = "Live Stats", Side = "Right" })
local coinStat = fRight:AddStatCard({ Title = "Coins Collected", Value = "0", Trend = "Idle" })
local roleStat = fRight:AddStatCard({ Title = "Round Roles", Value = "Scanning...", Trend = "Live" })
fLeft:AddToggle({ Name = "Auto-Farm Coins", Flag = "FM_Coins", Callback = function(v) State.AutoCoins = v; coinStat:SetTrend(v and "Safe Active" or "Idle") end })

-- Visuals Tab
local vLeft = visTab:AddSection({ Name = "ESP & Cards", Side = "Left" })
local vRight = visTab:AddSection({ Name = "World, Tint & Weather", Side = "Right" })

local cards = {}
local function clearCard(p)
    local e = cards[p]
    if e then pcall(function() e.HL:Destroy() end); pcall(function() e.BB:Destroy() end); cards[p] = nil end
end
local function clearAllCards() for p in pairs(cards) do clearCard(p) end end
local function ensureCard(p)
    local char = p.Character; local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
    if not char or not head then return end
    local e = cards[p]
    if not e or e.HL.Parent ~= char or e.BB.Parent ~= head then
        clearCard(p)
        local hl = Instance.new("Highlight"); hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.FillTransparency = 0.45; hl.Adornee = char; hl.Parent = char
        local bb = Instance.new("BillboardGui"); bb.AlwaysOnTop = true; bb.Size = UDim2.fromOffset(156, 44); bb.StudsOffset = Vector3.new(0, 3.2, 0); bb.Adornee = head; bb.Parent = head
        local frame = Instance.new("Frame", bb); frame.Size = UDim2.fromScale(1, 1); frame.BackgroundColor3 = Color3.fromRGB(16, 15, 26); frame.BackgroundTransparency = 0.16; frame.BorderSizePixel = 0
        Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
        local stroke = Instance.new("UIStroke", frame); stroke.Thickness = 1.25; stroke.Transparency = 0.25
        local nameL = Instance.new("TextLabel", frame); nameL.BackgroundTransparency = 1; nameL.Position = UDim2.fromOffset(8, 4); nameL.Size = UDim2.new(1, -16, 0, 16)
        nameL.Font = Enum.Font.GothamBold; nameL.TextSize = 11; nameL.TextXAlignment = Enum.TextXAlignment.Left; nameL.TextColor3 = Color3.new(1,1,1); nameL.Text = p.DisplayName .. " (@" .. p.Name .. ")"
        local roleL = Instance.new("TextLabel", frame); roleL.BackgroundTransparency = 1; roleL.Position = UDim2.fromOffset(8, 22); roleL.Size = UDim2.new(0.55, -8, 0, 16)
        roleL.Font = Enum.Font.GothamBold; roleL.TextSize = 10; roleL.TextXAlignment = Enum.TextXAlignment.Left
        local distL = Instance.new("TextLabel", frame); distL.BackgroundTransparency = 1; distL.AnchorPoint = Vector2.new(1, 0); distL.Position = UDim2.new(1, -8, 0, 22); distL.Size = UDim2.new(0.42, 0, 0, 16)
        distL.Font = Enum.Font.GothamMedium; distL.TextSize = 10; distL.TextXAlignment = Enum.TextXAlignment.Right; distL.TextColor3 = Color3.fromRGB(196, 181, 253)
        e = { HL = hl, BB = bb, Stroke = stroke, RoleL = roleL, DistL = distL }
        cards[p] = e
    end
    return e
end

vLeft:AddToggle({ Name = "See Roles (ESP)", Flag = "VIS_Roles", Callback = function(v) State.SeeRoles = v; if not v then clearAllCards() end end })
vLeft:AddToggle({ Name = "Overhead PlayerCards", Default = true, Flag = "VIS_Cards", Callback = function(v) State.ShowPlayerCards = v end })
vLeft:AddToggle({ Name = "Hide Self ESP", Flag = "VIS_Self", Callback = function(v) State.HideSelfESP = v; if v then clearCard(LocalPlayer) end end })
vLeft:AddToggle({ Name = "Round Timer", Flag = "VIS_Timer", Callback = function(v) State.RoundTimer = v end })
vLeft:AddToggle({ Name = "Fullbright", Flag = "VIS_FB", Callback = function(v) State.Fullbright = v; Lighting.Brightness = v and 2 or 1; Lighting.GlobalShadows = not v end })

local function applyLowGraphics(on)
    if not on then return end
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 9e9
    for _, v in ipairs(Workspace:GetDescendants()) do
        if v:IsA("BasePart") then v.Material = Enum.Material.Plastic; v.Reflectance = 0
        elseif v:IsA("Decal") or v:IsA("Texture") then v.Transparency = 1
        elseif v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke") then v.Enabled = false end
    end
end
vRight:AddToggle({ Name = "Low Graphics", Flag = "VIS_LowGFX", Callback = function(v) State.LowGraphics = v; applyLowGraphics(v) end })

local tintEffect = Lighting:FindFirstChild("AkyrisWorldTint") or Instance.new("ColorCorrectionEffect")
tintEffect.Name = "AkyrisWorldTint"; tintEffect.Parent = Lighting
local function applyWorldTint()
    if not State.WorldTintEnabled then tintEffect.Enabled = false; return end
    local c = State.WorldTintColor
    tintEffect.Enabled = true
    tintEffect.TintColor = Color3.fromRGB(c[1] or 167, c[2] or 139, c[3] or 250)
    tintEffect.Saturation = State.WorldTintStrength
end
vRight:AddToggle({ Name = "World Tint", Flag = "VIS_Tint", Callback = function(v) State.WorldTintEnabled = v; applyWorldTint() end })
vRight:AddDropdown({ Name = "Tint Preset", Options = { "Violet", "Crimson", "Cyan", "Amber", "Emerald" }, Default = "Violet", Callback = function(opt)
    local map = { Violet={167,139,250}, Crimson={248,113,113}, Cyan={56,189,248}, Amber={251,191,36}, Emerald={52,211,153} }
    State.WorldTintColor = map[opt] or {167,139,250}; applyWorldTint()
end })
vRight:AddSlider({ Name = "Tint Strength", Min = 0, Max = 1, Increment = 0.05, Default = 0.25, Callback = function(v) State.WorldTintStrength = v; applyWorldTint() end })

local weatherEmitter
local function applyWeather(mode)
    State.Weather = mode
    local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
    if weatherEmitter then weatherEmitter:Destroy(); weatherEmitter = nil end
    if mode == "Clear" then
        atmo.Density = 0.1; atmo.Haze = 0; Lighting.FogEnd = 100000
    elseif mode == "Fog" then
        atmo.Density = 0.65; atmo.Haze = 4; Lighting.FogEnd = 90
    elseif mode == "Rain" or mode == "Storm" then
        atmo.Density = mode == "Storm" and 0.75 or 0.45; atmo.Haze = 2; Lighting.FogEnd = mode == "Storm" and 120 or 260
        local part = Instance.new("Part"); part.Name = "AkyrisWeatherPart"; part.Anchored = true; part.CanCollide = false; part.Transparency = 1
        part.Size = Vector3.new(120, 1, 120); part.Parent = Workspace
        local pe = Instance.new("ParticleEmitter", part)
        pe.Rate = mode == "Storm" and 450 or 220; pe.Lifetime = NumberRange.new(0.6, 1.0)
        pe.Speed = NumberRange.new(45, 65); pe.SpreadAngle = Vector2.new(8, 8)
        pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.12) })
        pe.Color = ColorSequence.new(Color3.fromRGB(186, 230, 253))
        weatherEmitter = part
    elseif mode == "Snow" then
        atmo.Density = 0.35; atmo.Haze = 1.5; Lighting.FogEnd = 220
        local part = Instance.new("Part"); part.Name = "AkyrisWeatherPart"; part.Anchored = true; part.CanCollide = false; part.Transparency = 1
        part.Size = Vector3.new(120, 1, 120); part.Parent = Workspace
        local pe = Instance.new("ParticleEmitter", part)
        pe.Rate = 180; pe.Lifetime = NumberRange.new(2.2, 3.5); pe.Speed = NumberRange.new(8, 15)
        pe.SpreadAngle = Vector2.new(25, 25); pe.Size = NumberSequence.new(0.35)
        pe.Color = ColorSequence.new(Color3.new(1, 1, 1))
        weatherEmitter = part
    end
end
vRight:AddDropdown({ Name = "Weather", Options = { "Clear", "Rain", "Snow", "Fog", "Storm" }, Default = "Clear", Flag = "VIS_Weather", Callback = applyWeather })

-- Players Tab
local pLeft = playersTab:AddSection({ Name = "Movement & Hitbox", Side = "Left" })
local pRight = playersTab:AddSection({ Name = "Targeting & Session", Side = "Right" })
pLeft:AddToggle({ Name = "OP Fly", Flag = "P_Fly", Callback = function(v) State.Fly = v; Fly.SetEnabled(v) end })
pLeft:AddSlider({ Name = "Fly Speed", Min = 16, Max = 350, Increment = 5, Default = 50, Flag = "P_FSpd", Callback = function(v) State.FlySpeed = v; Fly.SetSpeed(v) end })
pLeft:AddToggle({ Name = "Infinite Jump", Flag = "P_IJ", Callback = function(v) State.InfJump = v end })
pLeft:AddToggle({ Name = "Limit Inf Jump to 2", Flag = "P_IJ2", Callback = function(v) State.InfJumpCap2 = v end })
pLeft:AddToggle({ Name = "NoClip", Flag = "P_NC", Callback = function(v) State.NoClip = v; if not v and not State.AutoCoins then setNoClip(false) end end })
pLeft:AddSlider({ Name = "WalkSpeed", Min = 16, Max = 100, Increment = 1, Default = 16, Flag = "P_WS", Callback = function(v) State.WalkSpeed = v end })
pLeft:AddSlider({ Name = "FOV", Min = 50, Max = 120, Increment = 1, Default = 70, Flag = "P_FOV", Callback = function(v) State.FOV = v; Camera.FieldOfView = v end })
pLeft:AddToggle({ Name = "Loop WalkSpeed & FOV", Flag = "P_LoopWF", Callback = function(v) State.LoopWsFov = v end })
pLeft:AddSlider({ Name = "Hitbox Size", Min = 1, Max = 30, Increment = 1, Default = 1, Flag = "P_HB", Callback = function(v) State.HitboxSize = v end })
pLeft:AddToggle({ Name = "Loop Hitbox Expansion", Flag = "P_LHB", Callback = function(v) State.LoopHitbox = v end })
pLeft:AddToggle({ Name = "Aggressive Hitbox (All Parts)", Flag = "P_AHB", Callback = function(v) State.AggressiveHitbox = v end })

pRight:AddInput({ Name = "Target Name / @Handle", Placeholder = "Enter player...", Callback = function(txt)
    local p = findPlayerMatch(txt)
    State.AimTarget = p; State.FlingTarget = p
    Window:Notify({ Title = "Target", Content = p and ("Set to " .. p.Name) or "Not found.", Type = p and "success" or "warning" })
end })
pRight:AddToggle({ Name = "Aim Lock", Flag = "P_Aim", Callback = function(v) State.AimLock = v end })
pRight:AddToggle({ Name = "Anti-Fling", Flag = "P_AF", Callback = function(v) State.AntiFling = v end })
pRight:AddToggle({ Name = "CTRL+Click Teleport", Flag = "P_CCTP", Callback = function(v) State.CtrlClickTP = v end })
pRight:AddToggle({ Name = "Anti-AFK", Default = true, Flag = "P_AFK", Callback = function(v) State.AntiAfk = v end })
pRight:AddButton({ Name = "Server Hop", Style = "primary", Callback = function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end })

-- Stats Tab
local stLeft = statsTab:AddSection({ Name = "Economy & Level", Side = "Left" })
local stRight = statsTab:AddSection({ Name = "Match & Session", Side = "Right" })
local coinsCard       = stLeft:AddStatCard({ Title = "Coins", Value = "0", Trend = "Synced" })
local gemsCard        = stLeft:AddStatCard({ Title = "Gems", Value = "0", Trend = "Synced" })
local levelCard       = stLeft:AddStatCard({ Title = "Level", Value = "1", Trend = "Active" })
local xpNeedCard      = stLeft:AddStatCard({ Title = "XP to Next Level", Value = "0 XP", Trend = "0%" })
local matchCard       = stRight:AddStatCard({ Title = "Match Intel", Value = "0 Alive", Trend = "Role" })
local sessionFarmCard = stRight:AddStatCard({ Title = "Session Coins", Value = "0", Trend = "Farmed" })
local sessionCard     = stRight:AddStatCard({ Title = "Performance", Value = "0 FPS | 0 ms", Trend = "Live" })
local rawStatsLabel   = stRight:AddLabel("Scanning leaderstats & attributes...")

local function findStatNumber(keys)
    local sources = {
        LocalPlayer:FindFirstChild("leaderstats"),
        LocalPlayer:FindFirstChild("PlayerData"),
        LocalPlayer:FindFirstChild("Data"),
        LocalPlayer:FindFirstChild("Stats"),
    }
    for _, key in ipairs(keys) do
        local lowerKey = string.lower(key)
        local attr = LocalPlayer:GetAttribute(key)
        if type(attr) == "number" then return attr, key end
        for _, folder in ipairs(sources) do
            if folder then
                for _, child in ipairs(folder:GetChildren()) do
                    if (child:IsA("ValueBase") or child:IsA("NumberValue") or child:IsA("IntValue"))
                        and string.lower(child.Name) == lowerKey then
                        return tonumber(child.Value) or 0, child.Name
                    end
                end
            end
        end
    end
    return nil, nil
end

local function computeXpRemaining(level, xp, nextReq)
    local lvl = math.max(1, math.floor(tonumber(level) or 1))
    local curXp = math.max(0, tonumber(xp) or 0)
    if type(nextReq) == "number" and nextReq > 0 then
        local rem = math.max(0, nextReq - curXp)
        local pct = math.clamp(math.floor((curXp / nextReq) * 100), 0, 100)
        return rem, nextReq, pct, "Exact"
    end
    local estReq = math.floor(State.XpCurveBase * (State.XpCurveGrowth ^ (lvl - 1)))
    local intoLevel = curXp % math.max(1, estReq)
    local rem = math.max(0, estReq - intoLevel)
    local pct = math.clamp(math.floor((intoLevel / math.max(1, estReq)) * 100), 0, 100)
    return rem, estReq, pct, "Est."
end

local function formatNum(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    return s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local lastRenderDt = 1 / 60
local function refreshStatsTab()
    local coins = select(1, findStatNumber({ "Coins", "Coin", "Cash", "Money", "Tokens" }))
    local gems  = select(1, findStatNumber({ "Gems", "Gem", "Diamonds", "Shards", "Crystals" }))
    local level = select(1, findStatNumber({ "Level", "Lvl", "Rank", "Prestige" }))
    local xp    = select(1, findStatNumber({ "XP", "EXP", "Exp", "Experience", "Points" }))
    local reqXp = select(1, findStatNumber({ "NextXP", "NextLevelXP", "RequiredXP", "XPNeeded", "MaxXP" }))

    if coins == nil and type(mm2PlayerData) == "table" and mm2PlayerData[LocalPlayer.Name] then
        coins = tonumber(mm2PlayerData[LocalPlayer.Name].Coins)
    end

    coinsCard:SetValue(coins ~= nil and formatNum(coins) or "N/A")
    gemsCard:SetValue(gems ~= nil and formatNum(gems) or "N/A")

    local lvlNum = level or 1
    levelCard:SetValue(tostring(math.floor(lvlNum)))
    levelCard:SetTrend(level ~= nil and "Synced" or "Default")

    if xp ~= nil then
        local rem, _, pct, mode = computeXpRemaining(lvlNum, xp, reqXp)
        xpNeedCard:SetValue(formatNum(rem) .. " XP")
        xpNeedCard:SetTrend(string.format("%d%% (%s)", pct, mode))
    else
        xpNeedCard:SetValue("N/A")
        xpNeedCard:SetTrend("No XP stat")
    end

    local aliveCount = 0
    for _, p in ipairs(Players:GetPlayers()) do
        if isAlive(p) then aliveCount += 1 end
    end
    local m, s = findMurderer(), findSheriff()
    matchCard:SetValue(string.format("%d/%d Alive", aliveCount, #Players:GetPlayers()))
    matchCard:SetTrend(string.format("M:%s S:%s", m and m.Name or "-", s and s.Name or "-"))

    sessionFarmCard:SetValue(formatNum(sessionCoinsFarmed))
    sessionFarmCard:SetTrend(State.AutoCoins and "Farming" or "Idle")

    local pingMs = math.floor((LocalPlayer:GetNetworkPing() * 1000) + 0.5)
    local fps = math.floor((1 / math.max(lastRenderDt, 1 / 240)) + 0.5)
    sessionCard:SetValue(string.format("%d FPS | %d ms", fps, pingMs))
    sessionCard:SetTrend(getRole(LocalPlayer))

    local ls = LocalPlayer:FindFirstChild("leaderstats")
    if ls then
        local lines = {}
        for _, v in ipairs(ls:GetChildren()) do
            if v:IsA("ValueBase") then
                table.insert(lines, string.format("%s: %s", v.Name, tostring(v.Value)))
            end
        end
        if #lines > 0 and rawStatsLabel and rawStatsLabel.SetText then
            rawStatsLabel:SetText(table.concat(lines, "  •  "))
        end
    end
end

stLeft:AddButton({ Name = "Refresh Stats Now", Callback = refreshStatsTab })

-- Settings Tab (Config + UI Color + UI Size)
local cfgSec = settingsTab:AddSection({ Name = "Config", Side = "Left" })
local uiSec  = settingsTab:AddSection({ Name = "UI Appearance", Side = "Right" })
cfgSec:AddButton({ Name = "Save Config", Style = "primary", Callback = function()
    saveConfig(); Window:Notify({ Title = "Config", Content = "Saved settings.", Type = "success" })
end })
cfgSec:AddButton({ Name = "Load Config", Callback = function()
    local ok = loadConfig()
    Window:Notify({ Title = "Config", Content = ok and "Loaded settings." or "No saved config found.", Type = ok and "success" or "warning" })
end })
cfgSec:AddButton({ Name = "Reset Defaults", Callback = function()
    State.UIColor = { 139, 92, 246 }; State.UIScale = 1.0
    applyUISettings()
    Window:Notify({ Title = "Config", Content = "Reset UI settings.", Type = "info" })
end })
uiSec:AddDropdown({ Name = "UI Color", Options = { "Violet", "Blue", "Emerald", "Rose", "Amber", "Cyan" }, Default = "Violet", Callback = function(opt)
    local colors = {
        Violet = { 139, 92, 246 }, Blue = { 59, 130, 246 }, Emerald = { 16, 185, 129 },
        Rose = { 244, 63, 94 }, Amber = { 245, 158, 11 }, Cyan = { 34, 211, 238 },
    }
    State.UIColor = colors[opt] or { 139, 92, 246 }
    applyUISettings()
end })
uiSec:AddSlider({ Name = "UI Size", Min = 0.75, Max = 1.25, Increment = 0.05, Default = 1.0, Callback = function(v)
    State.UIScale = v; applyUISettings()
end })

-- Runtime
local conns = {}
local function track(c) table.insert(conns, c); return c end
Window.OnDestroy:Connect(function()
    alive = false; Fly.SetEnabled(false); setNoClip(false); clearAllCards()
    if weatherEmitter then weatherEmitter:Destroy() end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
end)
track(Players.PlayerRemoving:Connect(clearCard))

-- YARHM-style click/tap anywhere while holding Gun shoots locked Murderer
local lastShootClick = 0
track(UserInputService.InputBegan:Connect(function(inp, proc)
    if not alive or not State.AutoShootOnClick then return end
    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
        if os.clock() - lastShootClick < 0.14 then return end
        if isHoldingGun() then
            local m = findMurderer()
            if m and fireSheriffAtMurderer(m) then
                lastShootClick = os.clock()
            end
        end
    end
end))

-- Infinite jump
local jumps, landed = 0, true
track(UserInputService.JumpRequest:Connect(function()
    if not alive or not State.InfJump then return end
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    if State.InfJumpCap2 and jumps >= 2 and not landed then return end
    hum:ChangeState(Enum.HumanoidStateType.Jumping); jumps += 1; landed = false
end))

-- CTRL+Click TP
track(UserInputService.InputBegan:Connect(function(inp, proc)
    if proc or not alive or not State.CtrlClickTP then return end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) and inp.UserInputType == Enum.UserInputType.MouseButton1 then
        local mouse = LocalPlayer:GetMouse()
        local ray = Camera:ViewportPointToRay(mouse.X, mouse.Y)
        local hit = Workspace:Raycast(ray.Origin, ray.Direction * 1000)
        if hit then tp(CFrame.new(hit.Position + Vector3.new(0, 3, 0))) end
    end
end))

track(LocalPlayer.Idled:Connect(function()
    if alive and State.AntiAfk then VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end
end))

-- Stepped
local lastSafePos = Vector3.zero
track(RunService.Stepped:Connect(function()
    if not alive then return end
    if State.NoClip or State.AutoCoins or State.KillAllMurdererOnly then setNoClip(true) end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = getRoot()
    if weatherEmitter and root then
        weatherEmitter.Position = root.Position + Vector3.new(0, 42, 0)
    end
    if hum then
        if hum.FloorMaterial ~= Enum.Material.Air then jumps, landed = 0, true end
        if State.LoopWsFov then hum.WalkSpeed = State.WalkSpeed end
    end
    if root and State.AntiFling then
        if root.AssemblyLinearVelocity.Magnitude > 250 or root.AssemblyAngularVelocity.Magnitude > 250 then
            root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
            if lastSafePos ~= Vector3.zero then root.CFrame = CFrame.new(lastSafePos) end
        else
            lastSafePos = root.Position
        end
    end
end))

-- RenderStepped
local timerLbl
track(RunService.RenderStepped:Connect(function(dt)
    if not alive then return end
    lastRenderDt = dt or lastRenderDt
    if State.LoopWsFov then Camera.FieldOfView = State.FOV end

    local myRoot = getRoot()
    local murderer = findMurderer()
    local sheriff = findSheriff()
    local mRoot = murderer and getRoot(murderer)

    if State.SpectateMurderer and murderer and murderer.Character then
        local h = murderer.Character:FindFirstChildOfClass("Humanoid")
        if h then Camera.CameraSubject = h end
    elseif State.SpectateSheriff and sheriff and sheriff.Character then
        local h = sheriff.Character:FindFirstChildOfClass("Humanoid")
        if h then Camera.CameraSubject = h end
    else
        local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if myHum and Camera.CameraSubject ~= myHum then Camera.CameraSubject = myHum end
    end

    if State.SheriffAimAtMurder and isHoldingGun() and mRoot then
        Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, mRoot.Position)
    elseif State.AimLock and State.AimTarget and State.AimTarget.Character then
        local tRoot = State.AimTarget.Character:FindFirstChild("HumanoidRootPart")
        if tRoot then Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, tRoot.Position) end
    end

    if State.SeeRoles then
        for _, p in ipairs(Players:GetPlayers()) do
            if p == LocalPlayer and State.HideSelfESP then continue end
            local e = ensureCard(p)
            if e then
                local role = getRole(p)
                local col = ROLE_COLORS[role] or ROLE_COLORS.Innocent
                e.HL.FillColor = col; e.Stroke.Color = col; e.RoleL.TextColor3 = col; e.RoleL.Text = role
                e.BB.Enabled = State.ShowPlayerCards
                local pRoot = getRoot(p)
                e.DistL.Text = (myRoot and pRoot) and string.format("%d st", math.floor((pRoot.Position - myRoot.Position).Magnitude + 0.5)) or "--"
            end
        end
    end

    local locked = false
    if (State.AutoShoot or State.AutoShootOnClick) and isHoldingGun() and murderer and mRoot and myRoot then
        local d = (mRoot.Position - myRoot.Position).Magnitude
        if d <= State.LockRadius then
            local pred = getPredictedPos(murderer)
            local sp, onScreen = Camera:WorldToViewportPoint(pred)
            if onScreen and sp.Z > 0 then
                locked = true; lockFrame.Visible = State.ShowLockCursor; lockFrame.Position = UDim2.fromOffset(sp.X, sp.Y)
                lockTag.Text = string.format("LOCKED: %s (%d st)", murderer.Name, math.floor(d))
            end
        end
    end
    if not locked then lockFrame.Visible = false end

    if State.RoundTimer then
        if not timerLbl then
            timerLbl = Instance.new("TextLabel", cursorGui)
            timerLbl.AnchorPoint = Vector2.new(0.5, 0.5); timerLbl.Position = UDim2.fromScale(0.5, 0.14)
            timerLbl.Size = UDim2.fromOffset(200, 32); timerLbl.BackgroundTransparency = 1
            timerLbl.Font = Enum.Font.GothamBold; timerLbl.TextScaled = true; timerLbl.TextColor3 = Color3.new(1,1,1)
        end
        local rt = Workspace:FindFirstChild("RoundTimerPart")
        local sec = rt and rt:GetAttribute("Time") or -1
        timerLbl.Text = sec >= 0 and string.format("%dm %ds", math.floor(sec/60), sec%60) or ""
    elseif timerLbl then
        timerLbl:Destroy(); timerLbl = nil
    end
end))

-- Hitbox loop
task.spawn(function()
    while alive do
        if State.LoopHitbox and State.HitboxSize > 1 then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character then
                    local sz = Vector3.new(State.HitboxSize, State.HitboxSize, State.HitboxSize)
                    if State.AggressiveHitbox then
                        for _, part in ipairs(p.Character:GetChildren()) do
                            if part:IsA("BasePart") then part.Size = sz; part.Transparency = 0.6 end
                        end
                    else
                        local r = p.Character:FindFirstChild("HumanoidRootPart")
                        if r then r.Size = sz; r.Transparency = 0.6; r.CanCollide = false end
                    end
                end
            end
        end
        task.wait(0.25)
    end
end)

-- Sheriff & Murderer loop
local function equipTool(names)
    local char = LocalPlayer.Character
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not char then return nil end
    for _, n in ipairs(names) do
        local t = char:FindFirstChild(n) or (bp and bp:FindFirstChild(n))
        if t then
            if t.Parent ~= char then t.Parent = char; task.wait(0.05) end
            return t
        end
    end
end

task.spawn(function()
    while alive do
        local m, s = findMurderer(), findSheriff()
        roleStat:SetValue(string.format("M: %s | S: %s", m and m.Name or "None", s and s.Name or "None"))
        local myRole = getRole(LocalPlayer)
        local char, root = LocalPlayer.Character, getRoot()

        if myRole == "Sheriff" then
            if State.AutoGun then
                local gun = findGunDrop()
                if gun and root then
                    local prev = root.CFrame
                    tp(gun.CFrame + Vector3.new(0, 1.5, 0))
                    touchPart(gun)
                    task.wait(0.15)
                    if State.AutoGunReturn then tp(prev) end
                end
            end
            if State.AutoShoot and m and isAlive(m) and char and root then
                local mRoot = getRoot(m)
                if mRoot and (mRoot.Position - root.Position).Magnitude <= State.LockRadius then
                    equipTool({ "Gun", "Revolver" })
                    fireSheriffAtMurderer(m)
                end
            end
        end

        if myRole == "Murderer" and char and root then
            local knife = equipTool({ "Knife" })
            if knife then
                if State.KillAllMurdererOnly then
                    for _, p in ipairs(Players:GetPlayers()) do
                        if not alive or not State.KillAllMurdererOnly or getRole(LocalPlayer) ~= "Murderer" then break end
                        if p ~= LocalPlayer and getRole(p) ~= "Murderer" and isAlive(p) then
                            local tRoot = getRoot(p)
                            if tRoot then
                                setNoClip(true)
                                tp(tRoot.CFrame * CFrame.new(0, 0, 1.35))
                                touchPart(tRoot)
                                pcall(function() knife:Activate() end)
                                task.wait(State.KillDelay)
                            end
                        end
                    end
                elseif State.KillAura then
                    for _, p in ipairs(Players:GetPlayers()) do
                        if p ~= LocalPlayer and getRole(p) ~= "Murderer" and isAlive(p) then
                            local tRoot = getRoot(p)
                            if tRoot and (tRoot.Position - root.Position).Magnitude <= State.KillAuraRange then
                                touchPart(tRoot)
                                pcall(function() knife:Activate() end)
                                break
                            end
                        end
                    end
                elseif State.AutoKnifeThrow then
                    local best, bestD = nil, State.ThrowRadius
                    for _, p in ipairs(Players:GetPlayers()) do
                        if p ~= LocalPlayer and getRole(p) ~= "Murderer" and isAlive(p) then
                            local tRoot = getRoot(p)
                            if tRoot then
                                local d = (tRoot.Position - root.Position).Magnitude
                                if d < bestD then bestD, best = d, tRoot end
                            end
                        end
                    end
                    if best then
                        local rem = knife:FindFirstChild("Throw") or knife:FindFirstChildWhichIsA("RemoteEvent", true)
                        if rem and rem:IsA("RemoteEvent") then
                            pcall(function() rem:FireServer(CFrame.lookAt(root.Position, best.Position), best.Position) end)
                        end
                    end
                end
            end
        end

        task.wait(0.14)
    end
end)

-- Single Safe Anti-Kick Coin Farm Loop (22 st/s, dt-capped, upright R6-style pose, map-clamped fallback)
task.spawn(function()
    local SAFE_SPEED = 22
    local SAFE_DIST_FROM_MURDERER = 24
    local count = 0
    local skipped = {}
    local poseActive = false
    local savedAutoRotate = true

    if coinCollectedRemote and coinCollectedRemote:IsA("RemoteEvent") then
        track(coinCollectedRemote.OnClientEvent:Connect(function(coinType)
            if coinType == "Coin" then
                count += 1; sessionCoinsFarmed += 1
                coinStat:SetValue(tostring(count))
            end
        end))
    end

    local function isValidPos(v)
        return typeof(v) == "Vector3"
            and v.X == v.X and v.Y == v.Y and v.Z == v.Z
            and math.abs(v.X) < 10000 and math.abs(v.Y) < 5000 and math.abs(v.Z) < 10000
    end

    local function setUprightPose(on)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = getRoot()
        if not hum or not root then return end

        if on then
            if not poseActive then
                savedAutoRotate = hum.AutoRotate
                poseActive = true
            end
            hum.AutoRotate = false
            hum.PlatformStand = true
            local animator = hum:FindFirstChildOfClass("Animator")
            if animator then
                for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
                    tr:Stop(0)
                end
            end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        else
            if poseActive then
                hum.AutoRotate = savedAutoRotate
                hum.PlatformStand = false
                poseActive = false
            end
        end
    end

    local function smoothMoveTo(targetPos, stopCheck)
        if not isValidPos(targetPos) then return false end
        local root = getRoot()
        if not root then return false end

        local arrivalDist = 3.0
        local startTime = os.clock()
        local maxTime = math.clamp(((targetPos - root.Position).Magnitude / SAFE_SPEED) + 1.0, 0.4, 8.0)

        while alive and State.AutoCoins do
            root = getRoot()
            if not root then return false end
            if stopCheck and stopCheck() then return true end

            local curPos = root.Position
            if not isValidPos(curPos) then return false end

            local delta = targetPos - curPos
            local dist = delta.Magnitude
            if dist <= arrivalDist then
                root.CFrame = CFrame.new(targetPos)
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                return true
            end

            if os.clock() - startTime > maxTime then
                return false
            end

            -- Cap dt so lag spikes never trigger an invalid-position jump
            local dt = math.min(RunService.Heartbeat:Wait(), 0.05)
            local step = math.min(dist, SAFE_SPEED * dt)
            local nextPos = curPos + (delta.Unit * step)
            if not isValidPos(nextPos) then return false end

            root.CFrame = CFrame.new(nextPos)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        return false
    end

    local function getOppositeSpot(map, mRoot, myRoot)
        if not mRoot or not map then return nil end
        local ok, cf, size = pcall(function() return map:GetBoundingBox() end)
        if not ok or not cf or not size then return nil end

        local center = cf.Position
        local away = center - mRoot.Position
        local flatAway = Vector3.new(away.X, 0, away.Z)
        if flatAway.Magnitude < 0.1 then flatAway = Vector3.new(1, 0, 0) end

        local halfX = math.max(size.X * 0.35, 10)
        local halfZ = math.max(size.Z * 0.35, 10)
        local raw = center + (flatAway.Unit * math.min(halfX, halfZ))
        local clampedX = math.clamp(raw.X, center.X - halfX, center.X + halfX)
        local clampedZ = math.clamp(raw.Z, center.Z - halfZ, center.Z + halfZ)
        local safeY = myRoot and myRoot.Position.Y or (center.Y + 2)

        local result = Vector3.new(clampedX, safeY, clampedZ)
        return isValidPos(result) and result or nil
    end

    local function collectCoinParts(container, out)
        local now = os.clock()
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("BasePart") and obj.Transparency < 0.95 and obj.Parent and isValidPos(obj.Position) then
                if not skipped[obj] or now >= skipped[obj] then
                    table.insert(out, obj)
                end
            end
        end
    end

    while alive do
        if State.AutoCoins then
            local map = getMM2Map()
            local container = map and map:FindFirstChild("CoinContainer")
            local root = getRoot()
            local m = findMurderer()
            local mRoot = m and getRoot(m)

            if root then
                setNoClip(true)
                setUprightPose(true)

                local parts = {}
                if container then collectCoinParts(container, parts) end

                local dangerClose = mRoot and (mRoot.Position - root.Position).Magnitude < SAFE_DIST_FROM_MURDERER

                if #parts > 0 and not dangerClose then
                    table.sort(parts, function(a, b)
                        return (a.Position - root.Position).Magnitude < (b.Position - root.Position).Magnitude
                    end)
                    local target = parts[1]
                    local coinPos = target.Position + Vector3.new(0, 1.5, 0)

                    smoothMoveTo(coinPos, function()
                        return not target.Parent or target.Transparency >= 0.95
                    end)
                    if target.Parent and target.Transparency < 0.95 then
                        touchPart(target)
                    end

                    task.wait(0.05)
                    if target.Parent and target.Transparency < 0.95 then
                        skipped[target] = os.clock() + 2.0
                    elseif not coinCollectedRemote then
                        count += 1; sessionCoinsFarmed += 1
                        coinStat:SetValue(tostring(count))
                    end
                elseif mRoot then
                    local safeSpot = getOppositeSpot(map, mRoot, root)
                    if safeSpot then
                        smoothMoveTo(safeSpot, function()
                            if container then
                                local check = {}
                                collectCoinParts(container, check)
                                return #check > 0
                            end
                            return false
                        end)
                    end
                    task.wait(0.2)
                else
                    task.wait(0.15)
                end
            end
        else
            if poseActive then setUprightPose(false) end
            if not State.NoClip and not State.KillAllMurdererOnly then setNoClip(false) end
            task.wait(0.15)
        end
    end

    setUprightPose(false)
end)

-- Stats updater
task.spawn(function()
    while alive do
        pcall(refreshStatsTab)
        task.wait(math.max(0.25, tonumber(State.StatsRefreshRate) or 0.5))
    end
end)

applyUISettings()