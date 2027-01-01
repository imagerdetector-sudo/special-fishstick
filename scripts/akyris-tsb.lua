local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")
local function service(name)
    local ok, svc = pcall(function()
        return game:GetService(name)
    end)
    if ok then
        return svc
    end
    return nil
end
local VirtualInputManager = service("VirtualInputManager")
local Stats = service("Stats")
local function safe(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
        return result
    end
    return nil
end
local function notifyFallback(text, duration)
    safe(function()
        StarterGui:SetCore("SendNotification", {
            Title = "Akyris TSB Script",
            Text = tostring(text),
            Duration = duration or 5,
        })
    end)
end
local function guiParent()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            return hui
        end
    end
    local ok, core = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and core then
        return core
    end
    local player = Players and Players.LocalPlayer
    return player and player:FindFirstChildOfClass("PlayerGui")
end
local function reportLoadFailure(reason)
    local text = "No se pudo cargar la UI: " .. tostring(reason)
    safe(function()
        warn("[Akyris TSB Script] " .. text)
    end)
    notifyFallback(text, 12)
    safe(function()
        local parent = guiParent()
        if not parent then
            return
        end
        local gui = Instance.new("ScreenGui")
        gui.Name = "AkyrisHubLoadError"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 1000
        local card = Instance.new("TextLabel")
        card.Size = UDim2.fromOffset(520, 96)
        card.Position = UDim2.new(0.5, -260, 0, 24)
        card.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
        card.BackgroundTransparency = 0.05
        card.TextColor3 = Color3.fromRGB(255, 120, 120)
        card.Font = Enum.Font.GothamMedium
        card.TextSize = 14
        card.TextWrapped = true
        card.Text = "Akyris TSB Script\n" .. text
        card.Parent = gui
        gui.Parent = parent
    end)
end
local PUBLISH_BASE = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/Akryris-ui/"
local BUILD_VERSION = "1.0"
local AKYRIS_SOURCES = {
    "https://work-1-hcgyixcewvijgxbz.prod-runtime.all-hands.dev/akyris-ui.lua",
    PUBLISH_BASE .. "akyris-ui.lua",
}
local CACHE_FILE = "akyris_ui_v2.lua"
local AKYRIS_DEFAULT_LOGO = "rbxassetid://116079773028364"
-- Only a library build carrying the current brand logo counts as valid; anything an
-- older script left behind is treated as stale and re-downloaded.
local function isCurrentAkyris(lib)
    return type(lib) == "table"
        and type(lib.CreateWindow) == "function"
        and lib.DefaultLogo == AKYRIS_DEFAULT_LOGO
end
local function readCache()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return nil
    end
    local ok, exists = pcall(isfile, CACHE_FILE)
    if not ok or not exists then
        return nil
    end
    local okRead, body = pcall(readfile, CACHE_FILE)
    if okRead and type(body) == "string" and #body > 2000 then
        return body
    end
    return nil
end
local function writeCache(source)
    if type(writefile) ~= "function" then
        return
    end
    pcall(writefile, CACHE_FILE, source)
end
local function globalEnv()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end
local function httpGet(url)
    local ok, body = pcall(function()
        return game:HttpGet(url, true)
    end)
    if ok and type(body) == "string" and #body > 0 then
        return body
    end
    local env = globalEnv()
    local request = env.request
        or env.http_request
        or (env.syn and env.syn.request)
        or (env.http and env.http.request)
    if type(request) ~= "function" then
        return nil
    end
    local okReq, response = pcall(request, { Url = url, Method = "GET" })
    if okReq and type(response) == "table" and type(response.Body) == "string" and #response.Body > 0 then
        return response.Body
    end
    return nil
end
local Update = {
    Base = PUBLISH_BASE,
}
function Update.compile(source, name)
    local env = globalEnv()
    local loader = loadstring or env.loadstring or env.load
    if type(loader) ~= "function" then
        return nil
    end
    local ok, chunk = pcall(loader, source, name or "=AkyrisUI")
    if ok and type(chunk) == "function" then
        return chunk
    end
    return nil
end
function Update.given()
    local env = globalEnv()
    local lib = env.AkyrisUI
    if isCurrentAkyris(lib) then
        return lib
    end
    local source = env.AKYRIS_UI_SOURCE
    if type(source) == "string" and #source > 2000 then
        local chunk = Update.compile(source)
        if chunk then
            local ok, loaded = pcall(chunk)
            if ok and isCurrentAkyris(loaded) then
                return loaded
            end
        end
    end
    return nil
end
function Update.remoteVersion()
    local body = httpGet(PUBLISH_BASE .. "version.json")
    if type(body) ~= "string" then
        return nil
    end
    return body:match('"version"%s*:%s*"([%w%.%-_]+)"')
end
function Update.pending()
    local remote = Update.remoteVersion()
    if not remote or remote == BUILD_VERSION then
        return nil
    end
    local env = globalEnv()
    if env.__AKYRIS_TSB_UPDATE == remote then
        return nil, remote
    end
    env.__AKYRIS_TSB_UPDATE = remote
    local source = httpGet(PUBLISH_BASE .. "TSBHub.clean.lua")
    if type(source) ~= "string" or #source < 2000 or source:sub(1, 1) == "<" then
        return nil, remote
    end
    local chunk = Update.compile(source, "=TSBHubUpdate")
    if not chunk then
        return nil, remote
    end
    return chunk, remote
end
function Update.apply(notify)
    local chunk, remote = Update.pending()
    if not chunk then
        return false, remote
    end
    if not pcall(chunk) then
        return false, remote
    end
    if notify then
        notifyFallback("Actualizado a la v" .. tostring(remote), 6)
    end
    return true, remote
end
local function instantiate(source)
    local chunk = Update.compile(source)
    if not chunk then
        return nil
    end
    local ok, lib = pcall(chunk)
    if ok and isCurrentAkyris(lib) then
        return lib
    end
    return nil
end
local function loadAkyris()
    local given = Update.given()
    if given then
        return given, "given"
    end
    local reason = "sin salida HTTP (HttpGet y request bloqueados, o no hay executor)"
    for _, url in ipairs(AKYRIS_SOURCES) do
        local source = httpGet(url)
        if source then
            if source:sub(1, 1) == "<" then
                reason = "el servidor devolvio HTML en vez del bundle (link caido)"
            elseif #source < 2000 then
                reason = "la respuesta es demasiado corta para ser el bundle"
            else
                local lib = instantiate(source)
                if lib then
                    writeCache(source)
                    return lib, "remote"
                end
                reason = "el bundle bajo pero no compila (loadstring deshabilitado)"
            end
        end
    end
    local cached = readCache()
    if cached then
        local lib = instantiate(cached)
        if lib then
            return lib, "cache"
        end
        reason = "la copia cacheada no compila"
    end
    return nil, nil, reason
end
local TSB_PLACE_ID = 10449761463
local TSB_GAME_ID = 3808081382
local PUNCH_ANIMATIONS = {
    [10469493270] = true,
    [10469630950] = true,
    [10469639222] = true,
    [10469643643] = true,
    [17859015788] = true,
}
local DASH_INDICATOR = "ForwardDashPushed"
local RED_ACCENT = Color3.fromRGB(255, 45, 60)
local State = {
    Aim = {
        Enabled = false,
        Held = false,
        Fov = 140,
        Part = "Head",
        TeamCheck = false,
        Smooth = 0.25,
        Circle = false,
        LockedTarget = nil,
        Color = RED_ACCENT,
    },
    Defense = {
        AutoBlock = false,
        BlockRange = 18,
        AutoCounter = false,
        AutoDash = false,
        DashRange = 22,
        AutoParry = false,
        ParryRange = 10,
        AutoDodge = false,
        DodgeRange = 14,
        NoStun = false,
    },
    Stealth = {
        Invis = false,
        AntiInvis = false,
        Transparency = 0.5,
        VoidGuard = true,
        Track = nil,
        Originals = {},
        LastPaint = 0,
        LastSweep = 0,
    },
    Orbit = {
        Enabled = false,
        Radius = 12,
        LastStep = 0,
    },
    Highlight = {
        Enabled = false,
        Instance = nil,
    },
    Moveset = {
        Id = "",
        Loop = false,
        Speed = 1,
        Target = nil,
        Track = nil,
    },
    Offense = {
        M1Punish = false,
        AutoClicker = false,
        Cps = 8,
        Combo = "Garou",
        SkillSpam = false,
        SkillRange = 25,
        SkillDelay = 0.5,
    },
    Visuals = {
        Esp = false,
        Names = false,
        Distance = false,
        Health = false,
        Chams = false,
        Indicator = false,
        MaxDistance = 1500,
        Color = RED_ACCENT,
        TrashEsp = false,
        NpcEsp = false,
    },
    Movement = {
        WalkSpeed = 16,
        JumpPower = 50,
        DashBoost = false,
        DashPower = 1.6,
        AntiVoid = false,
    },
    Farm = {
        Trash = false,
        Fling = false,
        Target = "",
        FollowTarget = false,
        AutoFarm = false,
        FarmRange = 20,
        AutoRespawn = false,
        AutoRejoin = false,
    },
    Silent = {
        Enabled = false,
        HitChance = 85,
    },
    Aura = {
        Enabled = false,
        Range = 14,
    },
    Hitbox = {
        Enabled = false,
        Size = 6,
    },
    Draw = {
        Tracers = false,
        Skeleton = false,
        Boxes = false,
    },
    Travel = {
        Fly = false,
        FlySpeed = 60,
        Noclip = false,
        InfiniteJump = false,
    },
    Protect = {
        AntiAfk = false,
        AntiFling = false,
        AntiBan = false,
        AntiAdmin = false,
        AdminLeave = false,
        AdminIds = {},
        AdminNames = {},
        AdminGroupId = 0,
        AdminHits = {},
        Leaving = false,
        LeaveReason = "",
    },
    God = {
        Enabled = false,
        Heal = false,
        AntiRagdoll = false,
        AntiKnockback = false,
        AntiVoid = false,
        RespawnGuard = false,
        ShrinkHitbox = false,
        BlockAssist = false,
        DamageHook = false,
    },
    World = {
        Fullbright = false,
        NoFog = false,
        FpsBoost = false,
        Gravity = 196.2,
        ClockTime = 14,
    },
    Extras = {
        HideAccessories = false,
    },
}
local ui = {}
local connections = {}
local destroyed = false
local hub = nil
local function track(connection)
    if connection then
        table.insert(connections, connection)
    end
    return connection
end
local function on(signal, callback)
    if signal == nil then
        return nil
    end
    local ok, connection = pcall(function()
        return signal:Connect(callback)
    end)
    if ok then
        return track(connection)
    end
    return nil
end
local function localPlayer()
    return Players.LocalPlayer
end
local function localCharacter()
    local player = localPlayer()
    return player and player.Character
end
local function rootOf(character)
    if not character then
        return nil
    end
    return character:FindFirstChild("HumanoidRootPart")
end
local function humanoidOf(character)
    if not character then
        return nil
    end
    return character:FindFirstChildOfClass("Humanoid")
end
local function isAlive(character)
    local humanoid = humanoidOf(character)
    return humanoid ~= nil and humanoid.Health > 0
end
local communicateCache = { character = nil, remote = nil }
local function communicate()
    local character = localCharacter()
    if not character then
        return nil
    end
    if communicateCache.character == character and communicateCache.remote then
        return communicateCache.remote
    end
    local remote = character:FindFirstChild("Communicate")
    if remote and remote:IsA("RemoteEvent") then
        communicateCache.character, communicateCache.remote = character, remote
        return remote
    end
    return nil
end
local function camera()
    return Workspace and Workspace.CurrentCamera
end
local function distanceBetween(a, b)
    if not a or not b then
        return math.huge
    end
    return (a.Position - b.Position).Magnitude
end
local function trashFolder()
    local map = Workspace and Workspace:FindFirstChild("Map")
    if not map then
        return nil
    end
    return map:FindFirstChild("Trash")
end
local function liveFolder()
    if not Workspace then
        return nil
    end
    return Workspace:FindFirstChild("Live")
end
local function sameTeam(player)
    local me = localPlayer()
    if not me or not player then
        return false
    end
    if player.Team == nil or me.Team == nil then
        return false
    end
    return player.Team == me.Team
end
local function targetPart(character)
    if not character then
        return nil
    end
    return character:FindFirstChild(State.Aim.Part)
        or character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("Head")
end
local function withinFov(part)
    local cam = camera()
    if not cam or not part then
        return false
    end
    if State.Aim.Fov >= 360 then
        return true
    end
    local ok, onScreen, screen = pcall(function()
        local pos, visible = cam:WorldToScreenPoint(part.Position)
        return visible, pos
    end)
    if not ok or not onScreen or not screen then
        return false
    end
    local viewport = cam.ViewportSize
    local center = Vector2.new(viewport.X / 2, viewport.Y / 2)
    local point = Vector2.new(screen.X, screen.Y)
    return (point - center).Magnitude <= State.Aim.Fov
end
local function bestTarget()
    local myRoot = rootOf(localCharacter())
    if not myRoot then
        return nil, nil
    end
    local locked = State.Aim.LockedTarget
    if locked and locked ~= "" then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= localPlayer() and player.Name == locked then
                local character = player.Character
                if character and isAlive(character) then
                    local part = targetPart(character)
                    if part and withinFov(part) then
                        return player, part
                    end
                end
            end
        end
    end
    local best, bestPart, bestDistance = nil, nil, math.huge
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() then
            local character = player.Character
            if character and isAlive(character) and not (State.Aim.TeamCheck and sameTeam(player)) then
                local part = targetPart(character)
                local distance = distanceBetween(myRoot, part)
                if part and distance < bestDistance and withinFov(part) then
                    best, bestPart, bestDistance = player, part, distance
                end
            end
        end
    end
    return best, bestPart
end
local function keyName(keyCode)
    if keyCode == nil then
        return nil
    end
    if type(keyCode) == "table" or type(keyCode) == "userdata" then
        return keyCode.Name
    end
    return tostring(keyCode)
end
local function sendKey(keyCode, pressed, extra)
    if typeof(keyCode) ~= "EnumItem" then
        return false
    end
    if VirtualInputManager then
        local ok = pcall(function()
            VirtualInputManager:SendKeyEvent(pressed, keyCode, false, game)
        end)
        if ok then
            return true
        end
    end
    local remote = communicate()
    if remote then
        local ok = pcall(function()
            local payload = { Goal = pressed and "KeyPress" or "KeyRelease", Key = keyCode }
            if extra then
                for key, value in pairs(extra) do
                    payload[key] = value
                end
            end
            remote:FireServer(payload)
        end)
        if ok then
            return true
        end
    end
    local fn = pressed and (keypress or (syn and syn.keypress)) or (keyrelease or (syn and syn.keyrelease))
    if type(fn) == "function" then
        pcall(fn, keyCode)
        return true
    end
    return false
end
local function tapKey(keyCode, hold, extra)
    if not sendKey(keyCode, true, extra) then
        return
    end
    task.delay(hold or 0.05, function()
        sendKey(keyCode, false)
    end)
end
local function clickMouse()
    if VirtualInputManager then
        local ok = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
        end)
        if ok then
            return true
        end
    end
    local remote = communicate()
    if remote then
        local ok = pcall(function()
            remote:FireServer({ Goal = "LeftClick" })
            remote:FireServer({ Goal = "LeftClickRelease" })
        end)
        if ok then
            return true
        end
    end
    if type(mouse1click) == "function" then
        pcall(mouse1click)
        return true
    end
    return false
end
local function currentKey(handle, fallback)
    if handle then
        local ok, value = pcall(function()
            return handle:Get()
        end)
        if ok and typeof(value) == "EnumItem" then
            return value
        end
    end
    return fallback
end
local esp = { entries = {}, trash = {}, npcs = {} }
local function newEntry(character, color)
    local head = character:FindFirstChild("Head") or rootOf(character)
    if not head then
        return nil
    end
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "AkyrisESP"
    billboard.Adornee = head
    billboard.AlwaysOnTop = true
    billboard.Size = UDim2.new(0, 150, 0, 44)
    billboard.StudsOffset = Vector3.new(0, 2.6, 0)
    billboard.Enabled = State.Visuals.Esp
    local nameLabel = Instance.new("TextLabel")
    nameLabel.BackgroundTransparency = 1
    nameLabel.Size = UDim2.new(1, 0, 0, 16)
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextSize = 12
    nameLabel.TextColor3 = color
    nameLabel.TextStrokeTransparency = 0.35
    nameLabel.Text = ""
    nameLabel.Parent = billboard
    local distanceLabel = Instance.new("TextLabel")
    distanceLabel.BackgroundTransparency = 1
    distanceLabel.Position = UDim2.new(0, 0, 0, 16)
    distanceLabel.Size = UDim2.new(1, 0, 0, 14)
    distanceLabel.Font = Enum.Font.Gotham
    distanceLabel.TextSize = 11
    distanceLabel.TextColor3 = Color3.fromRGB(235, 235, 245)
    distanceLabel.TextStrokeTransparency = 0.45
    distanceLabel.Text = ""
    distanceLabel.Parent = billboard
    local healthBack = Instance.new("Frame")
    healthBack.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
    healthBack.BorderSizePixel = 0
    healthBack.Position = UDim2.new(0.15, 0, 0, 33)
    healthBack.Size = UDim2.new(0.7, 0, 0, 5)
    healthBack.Parent = billboard
    local healthFill = Instance.new("Frame")
    healthFill.BackgroundColor3 = Color3.fromRGB(80, 220, 120)
    healthFill.BorderSizePixel = 0
    healthFill.Size = UDim2.new(1, 0, 1, 0)
    healthFill.Parent = healthBack
    billboard.Parent = guiParent()
    local highlight = nil
    if State.Visuals.Chams then
        highlight = Instance.new("Highlight")
        highlight.Name = "AkyrisChams"
        highlight.Adornee = character
        highlight.FillColor = color
        highlight.FillTransparency = 0.65
        highlight.OutlineColor = color
        highlight.OutlineTransparency = 0.2
        highlight.Parent = guiParent()
    end
    return {
        Billboard = billboard,
        Name = nameLabel,
        Distance = distanceLabel,
        HealthBack = healthBack,
        HealthFill = healthFill,
        Highlight = highlight,
        Character = character,
    }
end
local function dropEntry(entry)
    if not entry then
        return
    end
    safe(function()
        entry.Billboard:Destroy()
    end)
    safe(function()
        if entry.Highlight then
            entry.Highlight:Destroy()
        end
    end)
end
local function clearEsp()
    for _, entry in pairs(esp.entries) do
        dropEntry(entry)
    end
    for _, entry in pairs(esp.trash) do
        dropEntry(entry)
    end
    for _, entry in pairs(esp.npcs) do
        dropEntry(entry)
    end
    esp.entries, esp.trash, esp.npcs = {}, {}, {}
end
local function refreshEspTargets()
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        local entry = esp.entries[player]
        if player ~= localPlayer() and character and isAlive(character) then
            if not entry or entry.Character ~= character then
                dropEntry(entry)
                esp.entries[player] = newEntry(character, State.Visuals.Color)
            end
        elseif entry then
            dropEntry(entry)
            esp.entries[player] = nil
        end
    end
    local function sync(folder, store, enabled)
        if not enabled or not folder then
            for key, entry in pairs(store) do
                dropEntry(entry)
                store[key] = nil
            end
            return
        end
        local seen = {}
        for _, object in ipairs(folder:GetChildren()) do
            seen[object] = true
            local entry = store[object]
            if not entry then
                local part = object:FindFirstChild("HumanoidRootPart")
                    or object:FindFirstChildWhichIsA("BasePart")
                if part then
                    store[object] = newEntry(object, State.Visuals.Color)
                end
            elseif entry.Character ~= object then
                dropEntry(entry)
                store[object] = newEntry(object, State.Visuals.Color)
            end
        end
        for object, entry in pairs(store) do
            if not seen[object] then
                dropEntry(entry)
                store[object] = nil
            end
        end
    end
    sync(trashFolder(), esp.trash, State.Visuals.TrashEsp)
    sync(liveFolder(), esp.npcs, State.Visuals.NpcEsp)
end
local function updateEsp()
    local myRoot = rootOf(localCharacter())
    local maxDistance = State.Visuals.MaxDistance
    local function update(entry, label)
        local character = entry.Character
        local humanoid = humanoidOf(character)
        local root = rootOf(character)
        if not character or not character.Parent or not humanoid or not root then
            entry.Billboard.Enabled = false
            return
        end
        local distance = distanceBetween(myRoot, root)
        if distance > maxDistance or humanoid.Health <= 0 then
            entry.Billboard.Enabled = false
            return
        end
        entry.Billboard.Enabled = State.Visuals.Esp or State.Visuals.TrashEsp or State.Visuals.NpcEsp
        entry.Name.Text = State.Visuals.Names and label or ""
        entry.Distance.Text = State.Visuals.Distance and string.format("%d studs", math.floor(distance)) or ""
        entry.HealthBack.Visible = State.Visuals.Health
        local ratio = 0
        if humanoid.MaxHealth and humanoid.MaxHealth > 0 then
            ratio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
        end
        entry.HealthFill.Size = UDim2.new(ratio, 0, 1, 0)
        entry.HealthFill.BackgroundColor3 = Color3.fromHSV(ratio * 0.33, 0.85, 0.9)
    end
    for player, entry in pairs(esp.entries) do
        update(entry, player.DisplayName or player.Name or "Player")
    end
    for object, entry in pairs(esp.trash) do
        update(entry, object.Name)
    end
    for object, entry in pairs(esp.npcs) do
        update(entry, object.Name)
    end
end
local fovCircle = nil
local fovHolder = nil
local function destroyFovCircle()
    if fovHolder then
        safe(function()
            fovHolder:Destroy()
        end)
    end
    fovHolder, fovCircle = nil, nil
end
local function ensureFovCircle()
    if not State.Aim.Circle then
        destroyFovCircle()
        return
    end
    if fovCircle then
        return
    end
    local holder = Instance.new("ScreenGui")
    holder.Name = "AkyrisFov"
    holder.IgnoreGuiInset = true
    holder.ResetOnSpawn = false
    holder.Parent = guiParent()
    local frame = Instance.new("Frame")
    frame.Name = "Circle"
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.Position = UDim2.fromScale(0.5, 0.5)
    frame.BackgroundTransparency = 1
    frame.Size = UDim2.fromOffset(State.Aim.Fov * 2, State.Aim.Fov * 2)
    frame.Parent = holder
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = frame
    local stroke = Instance.new("UIStroke")
    stroke.Thickness = 1.5
    stroke.Color = State.Aim.Color
    stroke.Transparency = 0.35
    stroke.Parent = frame
    fovHolder, fovCircle, fovStroke = holder, frame, stroke
end
local function updateFovCircle()
    if not fovCircle then
        return
    end
    local size = State.Aim.Fov * 2
    fovCircle.Size = UDim2.fromOffset(size, size)
    if fovStroke then
        fovStroke.Color = State.Aim.Color
    end
end
local function updateAim()
    if not (State.Aim.Enabled or State.Aim.Held) then
        return
    end
    local _, part = bestTarget()
    if not part then
        return
    end
    local cam = camera()
    if not cam then
        return
    end
    pcall(function()
        local target = CFrame.new(cam.CFrame.Position, part.Position)
        cam.CFrame = cam.CFrame:Lerp(target, State.Aim.Smooth)
    end)
end
local lastBlock = 0
local lastCounter = 0
local lastPunish = 0
local lastClick = 0
local lastDash = 0
local function enemyWithinRange(range)
    local myRoot = rootOf(localCharacter())
    if not myRoot then
        return nil, nil
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() and not sameTeam(player) then
            local character = player.Character
            if character and isAlive(character) then
                local root = rootOf(character)
                if root and distanceBetween(myRoot, root) <= range then
                    return player, character
                end
            end
        end
    end
    return nil, nil
end
local function isDashing(character)
    if not character then
        return false
    end
    if character:FindFirstChild(DASH_INDICATOR) then
        return true
    end
    local root = rootOf(character)
    local velocity = root and root.AssemblyLinearVelocity
    return velocity ~= nil and velocity.Magnitude > 45
end
local function isPunching(character)
    local humanoid = humanoidOf(character)
    if not humanoid then
        return false
    end
    local ok, tracks = pcall(function()
        return humanoid:GetPlayingAnimationTracks()
    end)
    if not ok or type(tracks) ~= "table" then
        return false
    end
    for _, track in ipairs(tracks) do
        local animation = track.Animation
        local id = animation and animation.AnimationId
        if id then
            local numeric = tonumber(tostring(id):match("(%d+)"))
            if numeric and PUNCH_ANIMATIONS[numeric] then
                return true
            end
        end
    end
    return false
end
local function runAutoBlock()
    local now = os.clock()
    if now - lastBlock < 0.25 then
        return
    end
    local _, character = enemyWithinRange(State.Defense.BlockRange)
    if character and isDashing(character) then
        lastBlock = now
        tapKey(currentKey(ui.BlockKey, Enum.KeyCode.F), 0.18)
        if State.Defense.AutoCounter and now - lastCounter > 0.35 then
            lastCounter = now
            task.delay(0.12, function()
                clickMouse()
                task.wait(0.05)
                clickMouse()
            end)
        end
    end
end
local function runAutoDash()
    local now = os.clock()
    if now - lastDash < 0.4 then
        return
    end
    local _, character = enemyWithinRange(State.Defense.DashRange)
    if character and isDashing(character) then
        lastDash = now
        tapKey(currentKey(ui.DashKey, Enum.KeyCode.Q), 0.06, { Dash = Enum.KeyCode.W })
    end
end
local function runM1Punish()
    local now = os.clock()
    if now - lastPunish < 0.35 then
        return
    end
    local _, character = enemyWithinRange(12)
    if character and isPunching(character) then
        lastPunish = now
        clickMouse()
    end
end
local function runAutoClicker()
    local interval = 1 / math.max(1, State.Offense.Cps)
    local now = os.clock()
    if now - lastClick < interval then
        return
    end
    lastClick = now
    clickMouse()
end
local Combos = {
    Garou = {
        { key = "M1", count = 3, wait = 0.25 },
        { key = "One", wait = 1.1 },
        { key = "Two", wait = 1.3 },
        { key = "M1", count = 3, wait = 0.25 },
        { key = "Three", wait = 0.1 },
    },
    Saitama = {
        { key = "M1", count = 3, wait = 0.25 },
        { key = "One", wait = 0.8 },
        { key = "Q", wait = 0.3 },
        { key = "M1", count = 3, wait = 0.25 },
        { key = "Two", wait = 0.1 },
    },
    GarouAlt = {
        { key = "M1", count = 2, wait = 0.2 },
        { key = "Two", wait = 0.6 },
        { key = "M1", count = 4, wait = 0.2 },
        { key = "Four", wait = 0.2 },
        { key = "One", wait = 0.9 },
    },
}
local function runCombo(name)
    local steps = Combos[name]
    if not steps then
        return
    end
    task.spawn(function()
        for _, step in ipairs(steps) do
            if step.key == "M1" then
                for _ = 1, (step.count or 1) do
                    clickMouse()
                    task.wait(step.wait or 0.1)
                end
            else
                local keyCode = Enum.KeyCode[step.key]
                if keyCode then
                    tapKey(keyCode, 0.06)
                end
                task.wait(step.wait or 0.15)
            end
        end
    end)
end
local function applyMovement()
    local humanoid = humanoidOf(localCharacter())
    if not humanoid then
        return
    end
    safe(function()
        humanoid.WalkSpeed = State.Movement.WalkSpeed
    end)
    safe(function()
        humanoid.JumpPower = State.Movement.JumpPower
        humanoid.UseJumpPower = true
    end)
end
local function restoreMovement()
    local humanoid = humanoidOf(localCharacter())
    if not humanoid then
        return
    end
    safe(function()
        humanoid.WalkSpeed = 16
    end)
    safe(function()
        humanoid.JumpPower = 50
    end)
end
local function boostDash()
    if not State.Movement.DashBoost then
        return
    end
    local humanoid = humanoidOf(localCharacter())
    if not humanoid then
        return
    end
    local base = State.Movement.WalkSpeed
    humanoid.WalkSpeed = base * State.Movement.DashPower
    task.delay(0.45, function()
        if humanoid and humanoid.Parent then
            humanoid.WalkSpeed = base
        end
    end)
end
local function teleportTo(part, offset)
    local myRoot = rootOf(localCharacter())
    if not myRoot or not part then
        return false
    end
    local target = offset and (part.CFrame * offset) or part.CFrame
    return (pcall(function()
        myRoot.CFrame = target
    end))
end
local function selectedPlayer()
    local name = State.Farm.Target
    if name == nil or name == "" then
        return nil
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() and (player.Name == name or player.DisplayName == name) then
            return player
        end
    end
    return nil
end
local function teleportBehindSelected()
    local player = selectedPlayer()
    if not player or not player.Character then
        return
    end
    local root = rootOf(player.Character)
    if root then
        teleportTo(root, CFrame.new(0, 0, 3))
    end
end
local function lowestHealthCharacter()
    local live = liveFolder()
    if not live then
        return nil
    end
    local myCharacter = localCharacter()
    local best, bestHealth = nil, math.huge
    for _, character in ipairs(live:GetChildren()) do
        if character ~= myCharacter then
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health > 0 and humanoid.Health < bestHealth then
                best, bestHealth = character, humanoid.Health
            end
        end
    end
    return best
end
local function nearestTrash()
    local folder = trashFolder()
    if not folder then
        return nil
    end
    for _, trash in ipairs(folder:GetChildren()) do
        local ok, broken = pcall(function()
            return trash:GetAttribute("Broken")
        end)
        if ok and broken == false then
            return trash
        end
    end
    return nil
end
local lastFarmStep = 0
local function runTrashFarm()
    local now = os.clock()
    if now - lastFarmStep < 0.35 then
        return
    end
    lastFarmStep = now
    local character = localCharacter()
    if not character then
        return
    end
    if character:FindFirstChild("Trash Can") then
        local victim = lowestHealthCharacter()
        local root = victim and rootOf(victim)
        if root then
            teleportTo(root, CFrame.new(0, 0, 13))
        end
        return
    end
    local trash = nearestTrash()
    if trash then
        local part = trash:FindFirstChildWhichIsA("BasePart") or trash
        teleportTo(part, CFrame.new(0, 0, 2))
    end
end
local Stealth = {}
Stealth.Animations = {
    "rbxassetid://136370737633649",
    "rbxassetid://18182425133",
    "rbxassetid://18236605028",
}
Stealth.Freeze = 4.56
Stealth.Tolerance = 0.05
Stealth.LastParry = 0
Stealth.LastDodge = 0
function Stealth.tracks(character)
    local humanoid = character and humanoidOf(character)
    if not humanoid then
        return {}
    end
    local source = humanoid:FindFirstChildOfClass("Animator") or humanoid
    local ok, tracks = pcall(function()
        return source:GetPlayingAnimationTracks()
    end)
    if ok and type(tracks) == "table" then
        return tracks
    end
    return {}
end
function Stealth.isInvisId(animationId)
    local digits = tostring(animationId or ""):match("(%d+)")
    if not digits then
        return false
    end
    for _, id in ipairs(Stealth.Animations) do
        if id:find(digits, 1, true) then
            return true
        end
    end
    return false
end
function Stealth.animator()
    local character = localCharacter()
    local humanoid = character and humanoidOf(character)
    return humanoid and humanoid:FindFirstChildOfClass("Animator")
end
function Stealth.paint()
    local character = localCharacter()
    if not character then
        return
    end
    local value = State.Stealth.Transparency
    for _, instance in ipairs(character:GetDescendants()) do
        if instance.Name ~= "HumanoidRootPart" and (instance:IsA("BasePart") or instance:IsA("Decal")) then
            if State.Stealth.Originals[instance] == nil then
                State.Stealth.Originals[instance] = instance.Transparency
            end
            if instance.Transparency ~= value then
                pcall(function()
                    instance.Transparency = value
                end)
            end
        end
    end
end
function Stealth.restore()
    for instance, original in pairs(State.Stealth.Originals) do
        if instance.Parent then
            pcall(function()
                instance.Transparency = original
            end)
        end
    end
    State.Stealth.Originals = {}
end
function Stealth.stopTrack()
    local track = State.Stealth.Track
    State.Stealth.Track = nil
    if track then
        pcall(function()
            track:Stop()
        end)
        pcall(function()
            track:Destroy()
        end)
    end
end
function Stealth.freeze()
    local track = State.Stealth.Track
    if track then
        local playing = false
        pcall(function()
            playing = track.IsPlaying
        end)
        if playing then
            local position
            pcall(function()
                position = track.TimePosition
            end)
            if type(position) == "number" and math.abs(position - Stealth.Freeze) > Stealth.Tolerance then
                pcall(function()
                    track.TimePosition = Stealth.Freeze
                end)
            end
            return true
        end
    end
    local animator = Stealth.animator()
    if not animator then
        return false
    end
    for _, id in ipairs(Stealth.Animations) do
        local ok = pcall(function()
            local animation = Instance.new("Animation")
            animation.AnimationId = id
            local fresh = animator:LoadAnimation(animation)
            pcall(function()
                fresh.Priority = Enum.AnimationPriority.Action4
            end)
            fresh:Play()
            pcall(function()
                fresh:AdjustSpeed(0)
            end)
            fresh.TimePosition = Stealth.Freeze
            State.Stealth.Track = fresh
        end)
        if ok then
            return true
        end
    end
    return false
end
function Stealth.sweep()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() and player.Character then
            for _, track in ipairs(Stealth.tracks(player.Character)) do
                if Stealth.isInvisId(track.Animation and track.Animation.AnimationId) then
                    pcall(function()
                        track:Stop()
                    end)
                end
            end
        end
    end
end
function Stealth.run()
    local now = os.clock()
    if State.Stealth.AntiInvis and now - State.Stealth.LastSweep >= 0.25 then
        State.Stealth.LastSweep = now
        safe(Stealth.sweep)
    end
    if not State.Stealth.Invis then
        if State.Stealth.Track ~= nil or next(State.Stealth.Originals) ~= nil then
            Stealth.stopTrack()
            Stealth.restore()
        end
        return
    end
    Stealth.freeze()
    if now - State.Stealth.LastPaint >= 0.2 or next(State.Stealth.Originals) == nil then
        State.Stealth.LastPaint = now
        Stealth.paint()
    end
    if State.Stealth.VoidGuard then
        local root = rootOf(localCharacter())
        local floor = workspace.FallenPartsDestroyHeight
        if root and type(floor) == "number" and root.Position.Y < floor + 8 then
            Stealth.stopTrack()
            Stealth.restore()
        end
    end
end
function Stealth.set(on)
    State.Stealth.Invis = on
    if on then
        Stealth.freeze()
        Stealth.paint()
    else
        Stealth.stopTrack()
        Stealth.restore()
    end
end
function Stealth.target()
    local name = State.Farm.Target
    if name == nil or name == "" then
        return nil
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() and (player.Name == name or player.DisplayName == name) then
            return player
        end
    end
    return nil
end
function Stealth.runOrbit()
    local target = Stealth.target()
    local targetRoot = target and target.Character and rootOf(target.Character)
    local myRoot = rootOf(localCharacter())
    if not targetRoot or not myRoot then
        return
    end
    local now = os.clock()
    if now - State.Orbit.LastStep < 1 / 60 then
        return
    end
    State.Orbit.LastStep = now
    local angle = now * 2
    local center = targetRoot.Position
    pcall(function()
        myRoot.CFrame = CFrame.new(
            center.X + math.cos(angle) * State.Orbit.Radius,
            center.Y + 2,
            center.Z + math.sin(angle) * State.Orbit.Radius
        )
    end)
end
function Stealth.applyHighlight()
    local target = Stealth.target()
    local character = target and target.Character
    local existing = State.Highlight.Instance
    if not State.Highlight.Enabled or not character then
        if existing then
            pcall(function()
                existing:Destroy()
            end)
        end
        State.Highlight.Instance = nil
        return
    end
    if existing and existing.Parent == character then
        return
    end
    if existing then
        pcall(function()
            existing:Destroy()
        end)
        State.Highlight.Instance = nil
    end
    local ok, highlight = pcall(function()
        local instance = Instance.new("Highlight")
        instance.FillColor = RED_ACCENT
        instance.OutlineColor = Color3.fromRGB(255, 255, 255)
        instance.Parent = character
        return instance
    end)
    State.Highlight.Instance = ok and highlight or nil
end
function Stealth.stopMoveset()
    local track = State.Moveset.Track
    State.Moveset.Track = nil
    if track then
        pcall(function()
            track:Stop()
        end)
        pcall(function()
            track:Destroy()
        end)
    end
end
function Stealth.playMoveset()
    Stealth.stopMoveset()
    local animator = Stealth.animator()
    local id = tostring(State.Moveset.Id or "")
    local digits = id:match("(%d+)")
    if not animator or not digits then
        return false
    end
    local ok = pcall(function()
        local animation = Instance.new("Animation")
        animation.AnimationId = "rbxassetid://" .. digits
        local track = animator:LoadAnimation(animation)
        track:Play()
        pcall(function()
            track:AdjustSpeed(State.Moveset.Speed)
        end)
        State.Moveset.Track = track
    end)
    return ok
end
function Stealth.runMoveset()
    local track = State.Moveset.Track
    if not track then
        return
    end
    local playing = false
    pcall(function()
        playing = track.IsPlaying
    end)
    if not playing then
        if State.Moveset.Loop then
            Stealth.playMoveset()
        else
            State.Moveset.Track = nil
        end
    end
end
function Stealth.movesetIds(character)
    local ids, seen = {}, {}
    for _, track in ipairs(Stealth.tracks(character)) do
        local digits = tostring(track.Animation and track.Animation.AnimationId or ""):match("(%d+)")
        if digits and not seen[digits] then
            seen[digits] = true
            ids[#ids + 1] = digits
        end
    end
    return ids
end
function Stealth.copyText(text)
    pcall(function()
        local copy = setclipboard or toclipboard
        if type(copy) == "function" then
            copy(tostring(text))
        end
    end)
end
function Stealth.movesetTarget()
    local name = State.Moveset.Target
    if name == nil or name == "" then
        return nil
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() and (player.Name == name or player.DisplayName == name) then
            return player
        end
    end
    return nil
end
function Stealth.runParry()
    local now = os.clock()
    if now - Stealth.LastParry < 0.3 then
        return
    end
    local _, character = enemyWithinRange(State.Defense.ParryRange)
    if character and isPunching(character) then
        Stealth.LastParry = now
        tapKey(currentKey(ui.BlockKey, Enum.KeyCode.F), 0.08)
    end
end
function Stealth.runDodge()
    local now = os.clock()
    if now - Stealth.LastDodge < 0.35 then
        return
    end
    local _, character = enemyWithinRange(State.Defense.DodgeRange)
    if character and isPunching(character) then
        Stealth.LastDodge = now
        tapKey(currentKey(ui.DashKey, Enum.KeyCode.Q), 0.06, { Dash = Enum.KeyCode.W })
    end
end
function Stealth.runNoStun()
    local humanoid = humanoidOf(localCharacter())
    if not humanoid then
        return
    end
    local state
    pcall(function()
        state = humanoid:GetState()
    end)
    local name = tostring(state)
    if name:find("FallingDown") or name:find("GettingUp") or name:find("Ragdoll") then
        pcall(function()
            humanoid:ChangeState(Enum.HumanoidStateType.Running)
        end)
    end
end
local function runFollowTarget()
    if State.Farm.FollowTarget then
        teleportBehindSelected()
    end
end
local function flingOnce(targetCharacter)
    local myCharacter = localCharacter()
    local myRoot = rootOf(myCharacter)
    local targetRoot = rootOf(targetCharacter)
    if not myRoot or not targetRoot then
        return
    end
    local savedHeight = nil
    safe(function()
        savedHeight = Workspace.FallenPartsDestroyHeight
        Workspace.FallenPartsDestroyHeight = 0 / 0
    end)
    local original = myRoot.CFrame
    local started = os.clock()
    local step = 0
    while os.clock() - started < 1.2 and myRoot.Parent and targetRoot.Parent do
        step = step + 1
        pcall(function()
            local target = CFrame.new(targetRoot.Position)
                * CFrame.new(0, 1.5, 0)
                * CFrame.Angles(math.rad(step * 100), 0, 0)
            myRoot.CFrame = target
            if myCharacter.PrimaryPart then
                myCharacter:PivotTo(target)
            end
            myRoot.AssemblyLinearVelocity = Vector3.new(9e7, 9e8, 9e7)
            myRoot.AssemblyAngularVelocity = Vector3.new(9e8, 9e8, 9e8)
        end)
        task.wait()
    end
    pcall(function()
        if myRoot.Parent then
            myRoot.CFrame = original
            myRoot.AssemblyLinearVelocity = Vector3.zero
            myRoot.AssemblyAngularVelocity = Vector3.zero
        end
    end)
    if savedHeight ~= nil then
        safe(function()
            Workspace.FallenPartsDestroyHeight = savedHeight
        end)
    end
end
local function runFling()
    local player = selectedPlayer()
    if not (player and player.Character) then
        return
    end
    local character = player.Character
    task.spawn(function()
        safe(flingOnce, character)
    end)
end
local mouse = safe(function()
    return localPlayer():GetMouse()
end)
local drawingApi
do
    local ok, value = pcall(function()
        return rawget(_G, "Drawing")
    end)
    drawingApi = (ok and value) or Drawing
end
local silentHook = false
local function installSilentAim()
    if silentHook or type(hookmetamethod) ~= "function" or not mouse then
        return silentHook
    end
    local original
    original = hookmetamethod(game, "__index", function(self, key)
        if State.Silent.Enabled and self == mouse and (key == "Hit" or key == "Target") then
            if math.random(1, 100) <= State.Silent.HitChance then
                local _, part = bestTarget()
                if part then
                    return part.CFrame * CFrame.new(0, 0, -2)
                end
            end
        end
        return original(self, key)
    end)
    silentHook = true
    return true
end
local drawPool = {}
local function drawObject(kind)
    if not drawingApi then
        return nil
    end
    local ok, object = pcall(function()
        return drawingApi.new(kind)
    end)
    if not ok or not object then
        return nil
    end
    object.Visible = false
    object.Thickness = 1.5
    object.Transparency = 0.2
    return object
end
local function drawColor(player)
    local entry = esp and esp.entries[player]
    return entry and entry.color or State.Visuals.Color
end
local function screenPoint(position)
    local cam = camera()
    if not cam then
        return nil
    end
    local ok, point, onScreen = pcall(function()
        local p, visible = cam:WorldToViewportPoint(position)
        return p, visible
    end)
    if not ok or not point or not onScreen then
        return nil
    end
    return point
end
local indicator
local function hideIndicator()
    if not indicator then
        return
    end
    if indicator.line then
        indicator.line.Visible = false
    end
    if indicator.text then
        indicator.text.Visible = false
    end
end
local function updateIndicator()
    if not drawingApi then
        return
    end
    if not indicator then
        indicator = { line = drawObject("Line"), text = drawObject("Text") }
        if indicator.text then
            indicator.text.Size = 16
            indicator.text.Center = true
            indicator.text.Outline = true
        end
    end
    if not State.Visuals.Indicator then
        hideIndicator()
        return
    end
    local target, part = bestTarget()
    local cam = camera()
    local point = part and screenPoint(part.Position)
    if not target or not point or not cam then
        hideIndicator()
        return
    end
    local viewport = cam.ViewportSize
    local myRoot = rootOf(localCharacter())
    local distance = myRoot and (part.Position - myRoot.Position).Magnitude or 0
    if indicator.line then
        indicator.line.From = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
        indicator.line.To = point
        indicator.line.Color = State.Aim.Color
        indicator.line.Visible = true
    end
    if indicator.text then
        indicator.text.Position = Vector2.new(point.X + 8, point.Y - 20)
        indicator.text.Text = string.format("%s  %dm", tostring(target.Name), math.floor(distance))
        indicator.text.Color = State.Aim.Color
        indicator.text.Visible = true
    end
end
local function updateDrawings()
    if not drawingApi then
        return
    end
    local viewport = safe(function()
        return camera().ViewportSize
    end)
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        local head = character and character:FindFirstChild("Head")
        local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
        local pool = drawPool[player]
        if not pool then
            pool = {
                tracer = drawObject("Line"),
                box = drawObject("Square"),
                limbs = { drawObject("Line"), drawObject("Line"), drawObject("Line") },
            }
            drawPool[player] = pool
        end
        local visible = head ~= nil and isAlive(character) and player ~= localPlayer()
        local headPoint = visible and screenPoint(head.Position) or nil
        local color = drawColor(player)
        if pool.tracer then
            pool.tracer.Visible = visible and State.Draw.Tracers and headPoint ~= nil and viewport ~= nil
            if pool.tracer.Visible then
                pool.tracer.From = Vector2.new(viewport.X / 2, viewport.Y)
                pool.tracer.To = Vector2.new(headPoint.X, headPoint.Y)
                pool.tracer.Color = color
            end
        end
        if pool.box then
            local okBox = false
            if visible and State.Draw.Boxes and headPoint then
                okBox = pcall(function()
                    pool.box.Size = Vector2.new(48, 72)
                    pool.box.Position = Vector2.new(headPoint.X - 24, headPoint.Y - 30)
                    pool.box.Color = color
                    pool.box.Visible = true
                end)
            end
            if not okBox then
                pool.box.Visible = false
            end
        end
        for _, line in ipairs(pool.limbs) do
            line.Visible = false
        end
        if visible and State.Draw.Skeleton and torso and headPoint then
            local torsoPoint = screenPoint(torso.Position)
            local root = character:FindFirstChild("HumanoidRootPart")
            local rootPoint = root and screenPoint(root.Position) or nil
            if torsoPoint and rootPoint then
                local points = {
                    { headPoint, torsoPoint },
                    { torsoPoint, rootPoint },
                    { rootPoint, Vector2.new(rootPoint.X, rootPoint.Y + 20) },
                }
                for index, line in ipairs(pool.limbs) do
                    local pair = points[index]
                    if pair then
                        line.Visible = true
                        line.From = Vector2.new(pair[1].X, pair[1].Y)
                        line.To = Vector2.new(pair[2].X, pair[2].Y)
                        line.Color = color
                    end
                end
            end
        end
    end
end
local hitboxOriginals = {}
local function applyHitbox()
    for player, original in pairs(hitboxOriginals) do
        if not State.Hitbox.Enabled or not isAlive(player.Character) then
            for part, saved in pairs(original) do
                safe(function()
                    part.Size = saved.Size
                    part.Transparency = saved.Transparency
                    part.CanCollide = saved.CanCollide
                end)
            end
            hitboxOriginals[player] = nil
        end
    end
    if not State.Hitbox.Enabled then
        return
    end
    local size = State.Hitbox.Size
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        if player ~= localPlayer() and isAlive(character) then
            local root = character:FindFirstChild("HumanoidRootPart")
            if root then
                local store = hitboxOriginals[player]
                if not store then
                    store = {}
                    hitboxOriginals[player] = store
                end
                if not store[root] then
                    store[root] = {
                        Size = root.Size,
                        Transparency = root.Transparency,
                        CanCollide = root.CanCollide,
                    }
                end
                safe(function()
                    root.Size = Vector3.new(size, size, size)
                    root.Transparency = 1
                    root.CanCollide = false
                end)
            end
        end
    end
end
local lastSwing = 0
local function swing()
    local now = os.clock()
    if now - lastSwing < 0.12 then
        return false
    end
    lastSwing = now
    clickMouse()
    return true
end
local skillKeys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
local skillStep, lastSkill = 1, 0
local function runAutoSkills()
    local delay = tonumber(State.Offense.SkillDelay) or 0.5
    local now = os.clock()
    if now - lastSkill < delay then
        return
    end
    local _, character = enemyWithinRange(tonumber(State.Offense.SkillRange) or 25)
    if not character then
        return
    end
    lastSkill = now
    local key = skillKeys[skillStep]
    skillStep = (skillStep % #skillKeys) + 1
    if key then
        tapKey(key)
    end
end
local function runKillAura()
    local range = State.Aura.Range
    local character = localCharacter()
    if not character then
        return
    end
    local root = rootOf(character)
    if not root then
        return
    end
    for _, player in ipairs(Players:GetPlayers()) do
        local other = player.Character
        if player ~= localPlayer() and isAlive(other) and not sameTeam(player) then
            local otherRoot = rootOf(other)
            if otherRoot and (otherRoot.Position - root.Position).Magnitude <= range then
                swing()
                return
            end
        end
    end
end
local flyBody
local function updateFly()
    local character = localCharacter()
    local root = character and rootOf(character)
    if not State.Travel.Fly or not root then
        if flyBody then
            safe(function()
                flyBody:Destroy()
            end)
            flyBody = nil
        end
        return
    end
    if not flyBody or not flyBody.Parent then
        flyBody = safe(function()
            local body = Instance.new("BodyVelocity")
            body.Name = "AkyrisFly"
            body.MaxForce = Vector3.new(1e5, 1e5, 1e5)
            body.Parent = root
            return body
        end)
    end
    if flyBody then
        local cam = camera()
        local direction = cam and cam.CFrame.LookVector or Vector3.new(0, 1, 0)
        safe(function()
            flyBody.Velocity = direction * State.Travel.FlySpeed
        end)
    end
end
local noclipSaved = {}
local function updateNoclip()
    for part in pairs(noclipSaved) do
        if part.Parent == nil then
            noclipSaved[part] = nil
        end
    end
    local character = localCharacter()
    if not character then
        return
    end
    if State.Travel.Noclip then
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                if noclipSaved[part] == nil then
                    noclipSaved[part] = part.CanCollide
                end
                safe(function()
                    part.CanCollide = false
                end)
            end
        end
    elseif next(noclipSaved) ~= nil then
        for part, value in pairs(noclipSaved) do
            safe(function()
                part.CanCollide = value
            end)
        end
        noclipSaved = {}
    end
end
local function hookInfiniteJump()
    local character = localCharacter()
    local humanoid = character and humanoidOf(character)
    if not humanoid or humanoid:GetAttribute("AkyrisJumpHooked") then
        return
    end
    humanoid:SetAttribute("AkyrisJumpHooked", true)
    on(humanoid.StateChanged, function(_, newState)
        if State.Travel.InfiniteJump and newState == Enum.HumanoidStateType.Freefall then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)
end
local antiAfkConnection
local function updateAntiAfk()
    if State.Protect.AntiAfk then
        if not antiAfkConnection then
            local virtualUser = safe(function()
                return game:GetService("VirtualUser")
            end)
            local idled = safe(function()
                return virtualUser and virtualUser.Idled
            end)
            antiAfkConnection = on(idled, function()
                safe(function()
                    virtualUser:CaptureController()
                    virtualUser:ClickButton2(Vector2.new())
                end)
            end)
        end
    elseif antiAfkConnection then
        safe(function()
            antiAfkConnection:Disconnect()
        end)
        antiAfkConnection = nil
    end
end
local function runAntiFling()
    local character = localCharacter()
    if not character then
        return
    end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("BasePart") then
            safe(function()
                if part.AssemblyAngularVelocity.Magnitude > 50 then
                    part.AssemblyAngularVelocity = Vector3.new()
                end
            end)
        end
    end
end
local function runAntiVoid()
    local character = localCharacter()
    local root = character and rootOf(character)
    if root and root.Position.Y < -50 then
        safe(function()
            root.CFrame = CFrame.new(root.Position.X, 50, root.Position.Z)
        end)
    end
end
local function runAutoFarm()
    local character = localCharacter()
    local root = character and rootOf(character)
    if not root then
        return
    end
    local range = State.Farm.FarmRange
    for _, player in ipairs(Players:GetPlayers()) do
        local other = player.Character
        if player ~= localPlayer() and isAlive(other) and not sameTeam(player) then
            local otherRoot = rootOf(other)
            if otherRoot and (otherRoot.Position - root.Position).Magnitude <= range then
                swing()
                return
            end
        end
    end
end
local respawnAt = 0
local function runAutoRespawn()
    local character = localCharacter()
    local humanoid = character and humanoidOf(character)
    if humanoid and humanoid.Health <= 0 and os.clock() - respawnAt > 2 then
        respawnAt = os.clock()
        safe(function()
            localPlayer():LoadCharacter()
        end)
    end
end
local function runAutoRejoin()
    safe(function()
        game:GetService("TeleportService"):Teleport(game.PlaceId, localPlayer())
    end)
end
local lightingDefaults
local function applyWorld()
    local lighting = safe(function()
        return game:GetService("Lighting")
    end)
    if not lighting then
        return
    end
    if not lightingDefaults then
        lightingDefaults = {
            Brightness = lighting.Brightness,
            Ambient = lighting.Ambient,
            OutdoorAmbient = lighting.OutdoorAmbient,
            FogEnd = lighting.FogEnd,
            ClockTime = lighting.ClockTime,
        }
    end
    safe(function()
        lighting.Brightness = State.World.Fullbright and 3 or lightingDefaults.Brightness
        lighting.Ambient = State.World.Fullbright and Color3.fromRGB(178, 178, 178) or lightingDefaults.Ambient
        lighting.OutdoorAmbient = State.World.Fullbright and Color3.fromRGB(178, 178, 178)
            or lightingDefaults.OutdoorAmbient
        lighting.FogEnd = State.World.NoFog and 1e6 or lightingDefaults.FogEnd
        lighting.GlobalShadows = not State.World.Fullbright
        lighting.ClockTime = State.World.ClockTime
        workspace.Gravity = State.World.Gravity
    end)
end
local function updateHideAccessories()
    if not State.Extras.HideAccessories then
        return
    end
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        if character and player ~= localPlayer() then
            for _, item in ipairs(character:GetChildren()) do
                if item:IsA("Accessory") then
                    safe(function()
                        item:Destroy()
                    end)
                end
            end
        end
    end
end
local function serverHop()
    local body = httpGet("https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100")
    local target = body and body:match('"id":"([%w%-]+)"')
    if not target or target == game.JobId then
        return false
    end
    safe(function()
        game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, target, localPlayer())
    end)
    return true
end
local GOD_LAYERS = {
    { Key = "Heal", Weight = 10, Name = "Instant heal", Detail = "Restores health the frame after it drops" },
    { Key = "AntiRagdoll", Weight = 10, Name = "Anti ragdoll", Detail = "Refuses the ragdoll state and stands up" },
    { Key = "AntiKnockback", Weight = 10, Name = "Anti knockback", Detail = "Clamps launched velocity" },
    { Key = "AntiVoid", Weight = 10, Name = "Anti void", Detail = "Lifts you back out of the kill plane" },
    { Key = "RespawnGuard", Weight = 10, Name = "Respawn guard", Detail = "Reloads the character 2s after death" },
    { Key = "ShrinkHitbox", Weight = 15, Name = "Shrink hitbox", Detail = "Makes your own root a smaller target" },
    { Key = "BlockAssist", Weight = 10, Name = "Block assist", Detail = "Taps block the moment health drops" },
    { Key = "DamageHook", Weight = 25, Name = "Damage hook", Detail = "Swallows TakeDamage in the executor" },
}
local function godPercent()
    local total = 0
    for _, layer in ipairs(GOD_LAYERS) do
        if State.God[layer.Key] then
            total = total + layer.Weight
        end
    end
    return total
end
local installDamageHook
local function setGodLayer(key, enabled)
    local control = ui["God" .. tostring(key)]
    if control then
        safe(function()
            control:Set(enabled, true)
        end)
    end
end
local function setGodAll(enabled)
    State.God.Enabled = enabled
    for _, layer in ipairs(GOD_LAYERS) do
        State.God[layer.Key] = enabled
        setGodLayer(layer.Key, enabled)
    end
    if enabled then
        safe(installDamageHook)
    end
end
local iconsChecked = false
local godHitboxOriginal = nil
local godRespawnAt = 0
local godLastHealth = nil
local godBlockUntil = 0
local godHookInstalled = false
local ragdollWatched = nil
function installDamageHook()
    if godHookInstalled then
        return true
    end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false
    end
    local ok = pcall(function()
        local original
        original = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if State.God.DamageHook and (method == "TakeDamage" or method == "BreakJoints" or method == "SetState") then
                local character = localCharacter()
                if character and (self == humanoidOf(character) or self == character) then
                    return
                end
            end
            return original(self, ...)
        end)
    end)
    godHookInstalled = ok
    return ok
end
local function setGodBase(enabled)
    setGodAll(enabled)
end
local kickGuardInstalled = false
local function installKickGuard()
    if kickGuardInstalled then
        return true
    end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        return false
    end
    local ok = pcall(function()
        local original
        original = hookmetamethod(game, "__namecall", function(self, ...)
            if State.Protect.AntiBan and getnamecallmethod() == "Kick" and self == localPlayer() then
                return
            end
            return original(self, ...)
        end)
    end)
    kickGuardInstalled = ok
    return ok
end
local ADMIN_NAME_HINTS = { "admin", "moderator", "owner", "staff", "creator" }
local adminNotified = {}
local function playerField(player, field)
    local ok, value = pcall(function()
        return player[field]
    end)
    if ok then
        return value
    end
    return nil
end
local function adminReason(player)
    if player == nil then
        return nil
    end
    local id = tostring(playerField(player, "UserId") or "")
    if id ~= "" and State.Protect.AdminIds[id] then
        return "lista"
    end
    local name = string.lower(tostring(playerField(player, "Name") or ""))
    if name ~= "" and State.Protect.AdminNames[name] then
        return "nombre en la lista"
    end
    local groupId = tonumber(State.Protect.AdminGroupId) or 0
    if groupId > 0 then
        local ok, rank = pcall(function()
            return player:GetRankInGroup(groupId)
        end)
        if ok and type(rank) == "number" and rank > 0 then
            return "grupo"
        end
    end
    for _, hint in ipairs(ADMIN_NAME_HINTS) do
        if string.find(name, hint, 1, true) then
            return "nombre"
        end
    end
    return nil
end
local function parseAdminIds(text)
    local set = {}
    for id in string.gmatch(tostring(text or ""), "%d+") do
        set[id] = true
    end
    State.Protect.AdminIds = set
    return set
end
local function parseAdminNames(text)
    local set = {}
    for name in string.gmatch(tostring(text or ""), "[^,%s]+") do
        set[string.lower(name)] = true
    end
    State.Protect.AdminNames = set
    return set
end
local function adminNamesText()
    local names = {}
    for name in pairs(State.Protect.AdminNames) do
        names[#names + 1] = name
    end
    table.sort(names)
    return table.concat(names, ", ")
end
local function adminIdsText()
    local ids = {}
    for id in pairs(State.Protect.AdminIds) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    return table.concat(ids, ", ")
end
local function adminHitList()
    local lines = {}
    for _, hit in pairs(State.Protect.AdminHits) do
        lines[#lines + 1] = tostring(hit.Name) .. "  (" .. tostring(hit.Id) .. ", " .. tostring(hit.Reason) .. ")"
    end
    table.sort(lines)
    return lines
end
local LEAVE_STAGES = 2
local LEAVE_RETRY = 1.5
local LEAVE_COOLDOWN = 15
local LEAVE_MESSAGE = "Akyris: admin detectado"
local leaveStage = 0
local leaveNextAt = 0
local leaveCooldownUntil = 0
local function leaveAttempt(stage)
    if stage == 1 then
        local me = localPlayer()
        if not me then
            return false
        end
        return pcall(function()
            me:Kick(LEAVE_MESSAGE)
        end)
    end
    return pcall(function()
        game:GetService("TeleportService"):Teleport(game.PlaceId, localPlayer())
    end)
end
function leaveNow(reason)
    if State.Protect.Leaving then
        return false
    end
    if os.clock() < leaveCooldownUntil then
        return false
    end
    State.Protect.Leaving = true
    State.Protect.LeaveReason = tostring(reason or "admin")
    leaveStage = 0
    leaveNextAt = 0
    return true
end
local function pumpLeave(now)
    if not State.Protect.Leaving then
        return
    end
    if leaveStage > 0 and now < leaveNextAt then
        return
    end
    leaveStage = leaveStage + 1
    if leaveStage > LEAVE_STAGES then
        State.Protect.Leaving = false
        State.Protect.LeaveReason = ""
        leaveStage = 0
        leaveCooldownUntil = now + LEAVE_COOLDOWN
        notifyFallback("Admin detectado y no encontre como salir del servidor", 6)
        return
    end
    local ok = leaveAttempt(leaveStage)
    leaveNextAt = now + (ok and LEAVE_RETRY or 0)
end
local function scanAdmins()
    if not (State.Protect.AntiAdmin or State.Protect.AdminLeave) then
        return 0
    end
    local found = 0
    local firstShown = nil
    for _, player in ipairs(Players:GetPlayers()) do
        local reason = adminReason(player)
        if reason then
            found = found + 1
            local key = tostring(playerField(player, "UserId") or playerField(player, "Name"))
            local shown = tostring(playerField(player, "Name") or key)
            firstShown = firstShown or (shown .. " (" .. reason .. ")")
            State.Protect.AdminHits[key] = { Id = key, Name = shown, Reason = reason }
            if not adminNotified[key] then
                adminNotified[key] = true
                State.Protect.AdminIds[key] = true
                notifyFallback("Admin en el servidor: " .. shown .. " (" .. key .. ")", 5)
            end
        end
    end
    if found > 0 and State.Protect.AdminLeave then
        leaveNow(firstShown)
    end
    return found
end
local function watchRagdoll(humanoid)
    if ragdollWatched == humanoid then
        return
    end
    ragdollWatched = humanoid
    safe(function()
        humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        humanoid:SetStateEnabled(Enum.HumanoidStateType.PlatformStanding, false)
    end)
    on(humanoid.StateChanged, function(_, new)
        if not State.God.AntiRagdoll then
            return
        end
        if new == Enum.HumanoidStateType.Ragdoll or new == Enum.HumanoidStateType.FallingDown then
            safe(function()
                humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
            end)
        end
    end)
end
local function runGodMode()
    local character = localCharacter()
    local humanoid = character and humanoidOf(character)
    local root = character and rootOf(character)
    if not humanoid or not root then
        return
    end
    local healthNow = humanoid.Health
    local dropped = godLastHealth ~= nil and healthNow < godLastHealth - 0.5
    if State.God.Heal and humanoid.Health < humanoid.MaxHealth then
        safe(function()
            humanoid.Health = humanoid.MaxHealth
        end)
    end
    if State.God.AntiRagdoll then
        watchRagdoll(humanoid)
    end
    if State.God.AntiKnockback then
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                safe(function()
                    local velocity = part.AssemblyLinearVelocity
                    if velocity.Magnitude > 60 then
                        part.AssemblyLinearVelocity = Vector3.new()
                    end
                end)
            end
        end
    end
    if State.God.ShrinkHitbox then
        if not godHitboxOriginal then
            godHitboxOriginal = {
                Size = root.Size,
                Transparency = root.Transparency,
                CanCollide = root.CanCollide,
            }
        end
        safe(function()
            root.Size = Vector3.new(1, 1, 1)
            root.Transparency = 1
            root.CanCollide = false
        end)
    elseif godHitboxOriginal then
        safe(function()
            root.Size = godHitboxOriginal.Size
            root.Transparency = godHitboxOriginal.Transparency
            root.CanCollide = godHitboxOriginal.CanCollide
        end)
        godHitboxOriginal = nil
    end
    if State.God.AntiVoid and root.Position.Y < -50 then
        safe(function()
            root.CFrame = CFrame.new(root.Position.X, 50, root.Position.Z)
        end)
    end
    if State.God.RespawnGuard and humanoid.Health <= 0 and os.clock() - godRespawnAt > 2 then
        godRespawnAt = os.clock()
        safe(function()
            localPlayer():LoadCharacter()
        end)
    end
    if State.God.BlockAssist then
        if dropped then
            godBlockUntil = os.clock() + 0.2
        end
        if os.clock() < godBlockUntil then
            tapKey(currentKey(ui.BlockKey, Enum.KeyCode.F), 0.12)
        end
    end
    godLastHealth = healthNow
    if State.God.DamageHook then
        installDamageHook()
    end
end
local function applyFpsBoost()
    local character = localCharacter()
    if not character then
        return
    end
    for _, part in ipairs(character:GetDescendants()) do
        if part:IsA("Accessory") or part:IsA("ParticleEmitter") or part:IsA("Trail") then
            safe(function()
                part:Destroy()
            end)
        end
    end
end
local fps = { frames = 0, elapsed = 0, value = 0 }
local lastEspRefresh = 0
local lastEspUpdate = 0
local lastDrawUpdate = 0
local lastWorldApply = 0
local rejoined = false
local lastStats = 0
local function readPing()
    if not Stats then
        return 0
    end
    local ok, value = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(value) == "number" then
        return math.floor(value)
    end
    return 0
end
local function updateStats()
    local now = os.clock()
    if now - lastStats < 0.5 then
        return
    end
    lastStats = now
    if ui.StatFps then
        ui.StatFps:Set(string.format("%d", math.floor(fps.value + 0.5)))
    end
    if ui.StatPing then
        ui.StatPing:Set(string.format("%d ms", readPing()))
    end
    if ui.StatPlayers then
        ui.StatPlayers:Set(string.format("%d", #Players:GetPlayers()))
    end
    if ui.GodPct then
        ui.GodPct:Set(string.format("%d%%", godPercent()))
    end
    if ui.StatGod then
        ui.StatGod:Set(string.format("%d%%", godPercent()))
    end
    if ui.StatTarget then
        local player = selectedPlayer()
        ui.StatTarget:Set(player and (player.DisplayName or player.Name) or "none")
    end
end
local applyTabIcons
local lastIconCheck = 0
local iconAudit
local function step(delta)
    if destroyed then
        return
    end
    local now = os.clock()
    fps.frames = fps.frames + 1
    fps.elapsed = fps.elapsed + (tonumber(delta) or 0)
    if fps.elapsed >= 0.5 then
        fps.value = fps.frames / fps.elapsed
        fps.frames, fps.elapsed = 0, 0
    end
    updateAim()
    if (fovCircle ~= nil) ~= (State.Aim.Circle == true) then
        ensureFovCircle()
    end
    updateFovCircle()
    safe(function()
        pumpLeave(now)
    end)
    if now - lastEspRefresh > 1 then
        lastEspRefresh = now
        safe(refreshEspTargets)
        if State.Protect.AntiAdmin or State.Protect.AdminLeave then
            safe(scanAdmins)
        end
        if ui.AdminCount then
            local hits = 0
            for _ in pairs(State.Protect.AdminHits) do
                hits = hits + 1
            end
            safe(function()
                ui.AdminCount:Set(tostring(hits))
                ui.AdminList:Set(#adminHitList() > 0 and table.concat(adminHitList(), "\n") or "None.")
            end)
        end
    end
    if now - lastEspUpdate > 0.1 then
        lastEspUpdate = now
        safe(updateEsp)
    end
    if now - lastDrawUpdate > 0.05 then
        lastDrawUpdate = now
        safe(updateDrawings)
        safe(updateIndicator)
        safe(applyHitbox)
    end
    if now - lastWorldApply > 0.5 then
        lastWorldApply = now
        safe(applyWorld)
        safe(updateHideAccessories)
    end
    updateStats()
end
local function tick()
    if destroyed then
        return
    end
    if State.Movement.AntiVoid then
        safe(runAntiVoid)
    end
    if State.Defense.AutoBlock then
        safe(runAutoBlock)
    end
    if State.Defense.AutoDash then
        safe(runAutoDash)
    end
    if State.Defense.AutoParry then
        safe(Stealth.runParry)
    end
    if State.Defense.AutoDodge then
        safe(Stealth.runDodge)
    end
    if State.Defense.NoStun then
        safe(Stealth.runNoStun)
    end
    safe(Stealth.run)
    if State.Orbit.Enabled then
        safe(Stealth.runOrbit)
    end
    safe(Stealth.applyHighlight)
    if State.Moveset.Track then
        safe(Stealth.runMoveset)
    end
    if State.Offense.M1Punish then
        safe(runM1Punish)
    end
    if State.Offense.AutoClicker then
        safe(runAutoClicker)
    end
    if State.Offense.SkillSpam then
        safe(runAutoSkills)
    end
    if State.Farm.Trash then
        safe(runTrashFarm)
    end
    if State.Farm.Fling then
        safe(runFling)
    end
    if State.Farm.FollowTarget then
        safe(runFollowTarget)
    end
    if State.Aura.Enabled then
        safe(runKillAura)
    end
    if State.Farm.AutoFarm then
        safe(runAutoFarm)
    end
    if State.Farm.AutoRespawn then
        safe(runAutoRespawn)
    end
    if State.Farm.AutoRejoin and not rejoined then
        local character = localCharacter()
        local humanoid = character and humanoidOf(character)
        if humanoid and humanoid.Health <= 0 then
            rejoined = true
            safe(runAutoRejoin)
        end
    end
    if State.Protect.AntiFling then
        safe(runAntiFling)
    end
    safe(runGodMode)
    if not iconsChecked and os.clock() > 4 then
        iconsChecked = true
        safe(applyTabIcons)
    end
    safe(updateAntiAfk)
    safe(updateFly)
    safe(updateNoclip)
    safe(applyMovement)
end
if Update.apply(false) then
    return
end
local Akyris, akyrisSource, akyrisReason = loadAkyris()

-- Warm the logo before any window exists so the splash paints it on the first frame
if Akyris.Icons and type(Akyris.Icons.BuildLocalAsset) == "function" then
    pcall(Akyris.Icons.BuildLocalAsset)
end
if not Akyris then
    reportLoadFailure(akyrisReason or "motivo desconocido")
    return
end
local store = (getgenv and getgenv()) or _G
if store.__AKYRIS_TSB_HUB and type(store.__AKYRIS_TSB_HUB.Unload) == "function" then
    pcall(store.__AKYRIS_TSB_HUB.Unload)
end
local isTSB = tostring(game.PlaceId) == tostring(TSB_PLACE_ID)
    or tostring(game.GameId) == tostring(TSB_GAME_ID)
local function redTheme()
    local presets = Akyris and Akyris.Themes
    if type(presets) == "table" and type(presets["Red"]) == "table" then
        return "Red"
    end
    local base = type(presets) == "table" and presets["Crimson Core"]
    if type(base) ~= "table" then
        return "Crimson Core"
    end
    local theme = {}
    for key, value in pairs(base) do
        theme[key] = value
    end
    theme.Name = "Red"
    theme.Accent = RED_ACCENT
    theme.AccentSecondary = Color3.fromRGB(255, 92, 60)
    theme.AccentTertiary = Color3.fromRGB(200, 20, 40)
    theme.AccentHover = Color3.fromRGB(255, 90, 100)
    theme.AccentDark = Color3.fromRGB(120, 10, 25)
    theme.Background = Color3.fromRGB(12, 6, 8)
    theme.Sidebar = Color3.fromRGB(18, 8, 11)
    theme.Topbar = Color3.fromRGB(20, 9, 12)
    theme.Surface = Color3.fromRGB(26, 12, 16)
    theme.SurfaceElevated = Color3.fromRGB(34, 16, 21)
    theme.SurfaceHover = Color3.fromRGB(46, 22, 29)
    theme.Input = Color3.fromRGB(18, 8, 11)
    theme.Border = Color3.fromRGB(255, 120, 130)
    theme.Text = Color3.fromRGB(255, 244, 246)
    theme.TextMuted = Color3.fromRGB(196, 150, 158)
    theme.TextDim = Color3.fromRGB(140, 100, 108)
    return theme
end
local AKYRIS_LOGO = "rbxassetid://116079773028364"
local Window = Akyris:CreateWindow({
    Name = "Akyris TSB Script",
    Theme = redTheme(),
    Logo = AKYRIS_LOGO,
    ToggleKey = Enum.KeyCode.RightShift,
    Watermark = false,
    KeybindHUD = false,
    Blur = true,
    AmbientGlow = true,
    ConfigFolder = "AkyrisTSBHub",
    Loader = {
        Enabled = true,
        Title = "Akyris TSB Script",
        Subtitle = "loading modules",
        Steps = { "UI library: " .. tostring(akyrisSource), "Building modules...", "Ready." },
        StepDelay = 0.02,
    },
})
if not Window then
    reportLoadFailure("CreateWindow devolvio nil (bundle incompatible)")
    return
end
safe(function()
    local gui = Window.ScreenGui
    if not gui then
        return
    end
    if not gui.Parent then
        gui.Parent = guiParent()
    end
    if gui.Enabled == false then
        gui.Enabled = true
    end
end)
local tabsBy = {}
local buildErrors = {}
local declaredFlags = {}
local function flag(name)
    local key = tostring(name)
    if declaredFlags[key] then
        buildErrors[#buildErrors + 1] = "flag repetida: " .. key
    end
    declaredFlags[key] = true
    return key
end
local ACCENT = Color3.fromRGB(139, 92, 246)
local ICON_CELL = 256
local ICON_SHEET = {
    ["layout-grid"] = { 16898674182, 514, 0 },
    swords = { 16898787671, 514, 514 },
    eye = { 16898669897, 0, 0 },
    ["arrow-up"] = { 16898614574, 257, 257 },
    ["map-pin"] = { 16898675359, 514, 0 },
    sliders = { 16898735040, 257, 257 },
    users = { 16898790259, 514, 0 },
    leaf = { 16898674337, 0, 0 },
    shield = { 16898734664, 257, 0 },
    globe = { 16898672599, 257, 257 },
    settings = { 16898734421, 514, 0 },
    list = { 16898674684, 257, 0 },
    gauge = { 16898672166, 0, 514 },
    zap = { 16898791349, 257, 257 },
    crosshair = { 16898668482, 514, 257 },
}
local TAB_ICONS = {
    Dashboard = "layout-grid",
    Combat = "swords",
    Visuals = "eye",
    Movement = "arrow-up",
    Teleports = "map-pin",
    Utilities = "sliders",
    Players = "users",
    Farming = "leaf",
    Protection = "shield",
    World = "globe",
    Movesets = "zap",
    Settings = "settings",
    Changelog = "list",
}
local CARD_ICONS = {
    FPS = "gauge",
    Ping = "zap",
    Players = "users",
    Target = "crosshair",
    ["God mode"] = "shield",
    Protection = "shield",
    Admins = "users",
}
local CARD_ICON_DEFAULT = "layout-grid"
local function paintSprite(image, name)
    if not image then
        return false
    end
    local entry = ICON_SHEET[tostring(name)]
    if not entry then
        return false
    end
    local ok = pcall(function()
        image.Image = "rbxassetid://" .. tostring(entry[1])
        image.ImageRectSize = Vector2.new(ICON_CELL, ICON_CELL)
        image.ImageRectOffset = Vector2.new(entry[2], entry[3])
        image.ScaleType = Enum.ScaleType.Fit
        image.ImageTransparency = 0
        image.BackgroundTransparency = 1
        image.Visible = true
    end)
    return ok
end
local function tabImageOf(button)
    for _, item in ipairs(button:GetDescendants()) do
        if item.Name == "Icon" and item:IsA("ImageLabel") then
            return item
        end
    end
    return nil
end
function applyTabIcon(button, tabName)
    local name = TAB_ICONS[tostring(tabName)]
    if not button or not name then
        return false
    end
    local image = tabImageOf(button)
    if not image then
        local glyph
        for _, item in ipairs(button:GetDescendants()) do
            if item.Name == "IconGlyph" then
                glyph = item
                break
            end
        end
        if not glyph or not glyph.Parent then
            return false
        end
        glyph.Visible = false
        image = Instance.new("ImageLabel")
        image.Name = "Icon"
        image.BackgroundTransparency = 1
        image.AnchorPoint = Vector2.new(0.5, 0.5)
        image.Position = UDim2.fromScale(0.5, 0.5)
        image.Size = UDim2.fromScale(1, 1)
        image.ZIndex = glyph.ZIndex
        image.Parent = glyph.Parent
    end
    return paintSprite(image, name)
end
function applyTabIcons()
    local gui = Window and Window.ScreenGui
    if not gui then
        return 0
    end
    local applied = 0
    for _, button in ipairs(gui:GetDescendants()) do
        if button.Name:sub(1, 4) == "Tab_" and button:IsA("TextButton") then
            if applyTabIcon(button, button.Name:sub(5)) then
                applied = applied + 1
            end
        end
    end
    return applied
end
function paintStatIcons()
    local gui = Window and Window.ScreenGui
    if not gui then
        return 0
    end
    local painted = 0
    for _, card in ipairs(gui:GetDescendants()) do
        local label = string.match(tostring(card.Name), "^StatCard_(.+)$")
        local name = label and (CARD_ICONS[label] or CARD_ICON_DEFAULT)
        if name then
            local holder, sprite
            for _, child in ipairs(card:GetDescendants()) do
                if child.Name == "IconGlyph" then
                    holder = child.Parent
                    child.Visible = false
                elseif child.Name == "IconSprite" then
                    sprite = child
                end
            end
            if holder then
                if not sprite then
                    sprite = Instance.new("ImageLabel")
                    sprite.Name = "IconSprite"
                    sprite.BackgroundTransparency = 1
                    sprite.AnchorPoint = Vector2.new(0.5, 0.5)
                    sprite.Position = UDim2.fromScale(0.5, 0.5)
                    sprite.Size = UDim2.fromScale(0.62, 0.62)
                    sprite.ZIndex = 2
                    sprite.Parent = holder
                end
                if paintSprite(sprite, name) then
                    painted = painted + 1
                end
            end
        end
    end
    return painted
end
function iconAudit()
    local ok, total = 0, 0
    local gui = Window and Window.ScreenGui
    if not gui then
        return ok, total
    end
    for _, button in ipairs(gui:GetDescendants()) do
        if button.Name:sub(1, 4) == "Tab_" and button:IsA("TextButton") then
            total = total + 1
            local image = tabImageOf(button)
            if image and image.Visible ~= false and tostring(image.Image) ~= "" then
                ok = ok + 1
            end
        end
    end
    return ok, total
end
local function preloadTabIcons()
    local gui = Window and Window.ScreenGui
    if not gui then
        return
    end
    local list = {}
    for _, item in ipairs(gui:GetDescendants()) do
        if item.Name == "Icon" or item.Name == "IconSprite" then
            list[#list + 1] = item
        end
    end
    if #list == 0 then
        return
    end
    pcall(function()
        game:GetService("ContentProvider"):PreloadAsync(list)
    end)
end
local function build(what, fn)
    local ok, err = pcall(fn)
    if not ok then
        buildErrors[#buildErrors + 1] = tostring(what) .. ": " .. tostring(err)
    end
end
build("Dashboard", function()
    local homeTab = Window:AddTab({ Name = "Dashboard", Icon = "rbxassetid://16898674182", Columns = 2 })
    tabsBy["Dashboard"] = homeTab
    build("Dashboard / Akyris TSB", function()
        local heroSection = homeTab:AddSection({ Name = "Akyris TSB", Side = "Left" })
        heroSection:AddParagraph({
            Title = "Akyris TSB Script",
        })
        ui.StatFps = heroSection:AddStatCard({ Name = "FPS", Value = "0", Delta = "LIVE", Icon = "clock" })
        ui.StatPing = heroSection:AddStatCard({ Name = "Ping", Value = "0 ms", Icon = "zap" })
        ui.StatPlayers = heroSection:AddStatCard({ Name = "Players", Value = "0", Icon = "users" })
        ui.StatTarget = heroSection:AddStatCard({ Name = "Target", Value = "none", Icon = "target" })
        ui.StatGod = heroSection:AddStatCard({ Name = "God mode", Value = "0%", Delta = "CLIENT", Icon = "shield" })
    end)
    build("Dashboard / Quick Actions", function()
        local quickSection = homeTab:AddSection({ Name = "Quick Actions", Side = "Right" })
        quickSection:AddButton({
            Name = "Unload hub",
            Description = "Disconnect everything and restore defaults",
            Style = "danger",
            Callback = function()
                if hub then
                    hub.Unload()
                end
            end,
        })
        quickSection:AddButton({
            Name = "Reset walk speed / jump",
            Description = "Back to 16 / 50",
            Callback = function()
                State.Movement.WalkSpeed = 16
                State.Movement.JumpPower = 50
                restoreMovement()
                pcall(function()
                    ui.WalkSpeed:Set(16, true)
                    ui.JumpPower:Set(50, true)
                end)
            end,
        })
        quickSection:AddToggle({
            Name = "FOV circle",
            Description = "Draw the aim cone on screen",
            Default = false,
            Flag = flag("FovCircle"),
            Callback = function(value)
                State.Aim.Circle = value
                ensureFovCircle()
            end,
        })
        quickSection:AddSegmented({
            Name = "Combat profile",
            Options = { "Legit", "Semi", "Rage" },
            Default = "Semi",
            Flag = flag("CombatProfile"),
            Callback = function(value)
                if value == "Legit" then
                    State.Aim.Fov, State.Aim.Smooth, State.Defense.AutoBlock = 90, 0.35, false
                elseif value == "Rage" then
                    State.Aim.Fov, State.Aim.Smooth, State.Defense.AutoBlock = 360, 0.85, true
                else
                    State.Aim.Fov, State.Aim.Smooth, State.Defense.AutoBlock = 140, 0.25, true
                end
                ensureFovCircle()
            end,
        })
    end)
end)
build("Combat", function()
    local combatTab = Window:AddTab({ Name = "Combat", Icon = "rbxassetid://16898787671", Badge = "core", Columns = 2 })
    tabsBy["Combat"] = combatTab
    build("Combat / Aim", function()
        local aimSection = combatTab:AddSection({ Name = "Aim", Side = "Left" })
        ui.AimToggle = aimSection:AddToggle({
            Name = "Aimlock",
            Description = "Snap the camera to the closest target inside the FOV",
            Default = false,
            Flag = flag("AimEnabled"),
            Callback = function(value)
                State.Aim.Enabled = value
                ensureFovCircle()
            end,
        })
        ui.AimKey = ui.AimToggle:AddKeybind({ Default = Enum.KeyCode.RightMouseButton, Flag = flag("AimKey") })
        aimSection:AddSlider({
            Name = "FOV",
            Min = 40,
            Max = 360,
            Increment = 10,
            Default = 140,
            Suffix = "px",
            Flag = flag("AimFov"),
            Callback = function(value)
                State.Aim.Fov = value
            end,
        })
        aimSection:AddSlider({
            Name = "Smoothness",
            Min = 0.05,
            Max = 1,
            Increment = 0.05,
            Default = 0.25,
            Flag = flag("AimSmooth"),
            Callback = function(value)
                State.Aim.Smooth = value
            end,
        })
        aimSection:AddDropdown({
            Name = "Target part",
            Options = { "Head", "HumanoidRootPart", "UpperTorso", "Torso" },
            Default = "Head",
            Flag = flag("AimPart"),
            Callback = function(value)
                State.Aim.Part = tostring(value)
            end,
        })
        aimSection:AddToggle({
            Name = "Team check",
            Description = "Skip players on your own team",
            Default = false,
            Flag = flag("AimTeamCheck"),
            Callback = function(value)
                State.Aim.TeamCheck = value
            end,
        })
        aimSection:AddColorPicker({
            Name = "FOV color",
            Default = Color3.fromRGB(139, 92, 246),
            Alpha = false,
            Flag = flag("AimColor"),
            Callback = function(color)
                State.Aim.Color = color
            end,
        })
    end)
    build("Combat / Defense", function()
        local defenseSection = combatTab:AddSection({ Name = "Defense", Side = "Right" })
        defenseSection:AddToggle({
            Name = "Auto block",
            Description = "Hold block the moment an enemy dash reaches you",
            Default = false,
            Flag = flag("AutoBlock"),
            Callback = function(value)
                State.Defense.AutoBlock = value
            end,
        })
        defenseSection:AddSlider({
            Name = "Block range",
            Min = 6,
            Max = 40,
            Increment = 1,
            Default = 18,
            Suffix = "studs",
            Flag = flag("BlockRange"),
            Callback = function(value)
                State.Defense.BlockRange = value
            end,
        })
        defenseSection:AddToggle({
            Name = "Auto counter",
            Description = "M1 immediately after a successful auto block",
            Default = false,
            Flag = flag("AutoCounter"),
            Callback = function(value)
                State.Defense.AutoCounter = value
            end,
        })
        defenseSection:AddToggle({
            Name = "Auto dash",
            Description = "Dash toward an enemy dash before it lands",
            Default = false,
            Flag = flag("AutoDash"),
            Callback = function(value)
                State.Defense.AutoDash = value
            end,
        })
        defenseSection:AddSlider({
            Name = "Dash range",
            Min = 6,
            Max = 45,
            Increment = 1,
            Default = 22,
            Suffix = "studs",
            Flag = flag("DashRange"),
            Callback = function(value)
                State.Defense.DashRange = value
            end,
        })
        defenseSection:AddToggle({
            Name = "Auto parry",
            Description = "Tap block on the frame an enemy punch starts",
            Default = false,
            Flag = flag("AutoParry"),
            Callback = function(value)
                State.Defense.AutoParry = value
            end,
        })
        defenseSection:AddSlider({
            Name = "Parry range",
            Min = 4,
            Max = 24,
            Increment = 1,
            Default = 10,
            Suffix = "studs",
            Flag = flag("ParryRange"),
            Callback = function(value)
                State.Defense.ParryRange = value
            end,
        })
        defenseSection:AddToggle({
            Name = "Auto dodge",
            Description = "Dash sideways when a punch starts",
            Default = false,
            Flag = flag("AutoDodge"),
            Callback = function(value)
                State.Defense.AutoDodge = value
            end,
        })
        defenseSection:AddSlider({
            Name = "Dodge range",
            Min = 4,
            Max = 30,
            Increment = 1,
            Default = 14,
            Suffix = "studs",
            Flag = flag("DodgeRange"),
            Callback = function(value)
                State.Defense.DodgeRange = value
            end,
        })
        defenseSection:AddToggle({
            Name = "No stun",
            Description = "Force the running state out of knockdown",
            Default = false,
            Flag = flag("NoStun"),
            Callback = function(value)
                State.Defense.NoStun = value
            end,
        })
        ui.BlockKey = defenseSection:AddKeybind({ Name = "Block key", Default = Enum.KeyCode.F, Flag = flag("BlockKey") })
        ui.DashKey = defenseSection:AddKeybind({ Name = "Dash key", Default = Enum.KeyCode.Q, Flag = flag("DashKey") })
    end)
    build("Combat / Offense", function()
        local offenseSection = combatTab:AddSection({ Name = "Offense", Side = "Left" })
        offenseSection:AddToggle({
            Name = "Auto M1 punish",
            Description = "Answer an enemy punch with your own M1",
            Default = false,
            Flag = flag("M1Punish"),
            Callback = function(value)
                State.Offense.M1Punish = value
            end,
        })
        offenseSection:AddToggle({
            Name = "Auto clicker",
            Description = "Click at the configured rate",
            Default = false,
            Flag = flag("AutoClicker"),
            Callback = function(value)
                State.Offense.AutoClicker = value
            end,
        })
        offenseSection:AddSlider({
            Name = "Clicks per second",
            Min = 1,
            Max = 20,
            Increment = 1,
            Default = 8,
            Flag = flag("Cps"),
            Callback = function(value)
                State.Offense.Cps = value
            end,
        })
        offenseSection:AddToggle({
            Name = "Auto skills",
            Description = "Tap 1-4 in order while an enemy is close",
            Default = false,
            Flag = flag("SkillSpam"),
            Callback = function(value)
                State.Offense.SkillSpam = value
            end,
        })
        offenseSection:AddSlider({
            Name = "Skill range",
            Min = 5,
            Max = 60,
            Increment = 1,
            Default = 25,
            Flag = flag("SkillRange"),
            Callback = function(value)
                State.Offense.SkillRange = value
            end,
        })
        offenseSection:AddSlider({
            Name = "Skill delay",
            Min = 0.1,
            Max = 2,
            Increment = 0.1,
            Default = 0.5,
            Flag = flag("SkillDelay"),
            Callback = function(value)
                State.Offense.SkillDelay = value
            end,
        })
        offenseSection:AddDropdown({
            Name = "Combo preset",
            Options = { "Garou", "Saitama", "GarouAlt" },
            Default = "Garou",
            Flag = flag("ComboPreset"),
            Callback = function(value)
                State.Offense.Combo = tostring(value)
            end,
        })
        offenseSection:AddButton({
            Name = "Run combo",
            Description = "Execute the selected preset",
            Style = "primary",
            Callback = function()
                runCombo(State.Offense.Combo)
            end,
        })
    end)
end)
build("Visuals", function()
    local visualTab = Window:AddTab({ Name = "Visuals", Icon = "rbxassetid://16898669897", Columns = 2 })
    tabsBy["Visuals"] = visualTab
    build("Visuals / Player ESP", function()
        local espSection = visualTab:AddSection({ Name = "Player ESP", Side = "Left" })
        espSection:AddToggle({
            Name = "Enable ESP",
            Default = false,
            Flag = flag("EspEnabled"),
            Callback = function(value)
                State.Visuals.Esp = value
                if not value then
                    clearEsp()
                end
            end,
        })
        espSection:AddToggle({
            Name = "Names",
            Default = false,
            Flag = flag("EspNames"),
            Callback = function(value)
                State.Visuals.Names = value
            end,
        })
        espSection:AddToggle({
            Name = "Distance",
            Default = false,
            Flag = flag("EspDistance"),
            Callback = function(value)
                State.Visuals.Distance = value
            end,
        })
        espSection:AddToggle({
            Name = "Health bar",
            Default = false,
            Flag = flag("EspHealth"),
            Callback = function(value)
                State.Visuals.Health = value
            end,
        })
        espSection:AddToggle({
            Name = "Chams",
            Description = "Outline every tracked character",
            Default = false,
            Flag = flag("EspChams"),
            Callback = function(value)
                State.Visuals.Chams = value
                clearEsp()
            end,
        })
        espSection:AddSlider({
            Name = "Render distance",
            Min = 100,
            Max = 5000,
            Increment = 100,
            Default = 1500,
            Suffix = "studs",
            Flag = flag("EspRange"),
            Callback = function(value)
                State.Visuals.MaxDistance = value
            end,
        })
        espSection:AddColorPicker({
            Name = "ESP color",
            Default = Color3.fromRGB(139, 92, 246),
            Alpha = false,
            Flag = flag("EspColor"),
            Callback = function(color)
                State.Visuals.Color = color
            end,
        })
    end)
    build("Visuals / World", function()
        local worldSection = visualTab:AddSection({ Name = "World", Side = "Right" })
        worldSection:AddToggle({
            Name = "Trash ESP",
            Description = "Highlight every trash can in the map",
            Default = false,
            Flag = flag("TrashEsp"),
            Callback = function(value)
                State.Visuals.TrashEsp = value
                if not value then
                    refreshEspTargets()
                end
            end,
        })
        worldSection:AddToggle({
            Name = "NPC ESP",
            Description = "Highlight workspace.Live characters",
            Default = false,
            Flag = flag("NpcEsp"),
            Callback = function(value)
                State.Visuals.NpcEsp = value
                if not value then
                    refreshEspTargets()
                end
            end,
        })
        worldSection:AddButton({
            Name = "Rebuild ESP",
            Description = "Force a full refresh of every tracker",
            Callback = function()
                clearEsp()
                refreshEspTargets()
            end,
        })
    end)
end)
build("Movement", function()
    local movementTab = Window:AddTab({ Name = "Movement", Icon = "rbxassetid://16898614574", Columns = 2 })
    tabsBy["Movement"] = movementTab
    build("Movement / Locomotion", function()
        local speedSection = movementTab:AddSection({ Name = "Locomotion", Side = "Left" })
        ui.WalkSpeed = speedSection:AddSlider({
            Name = "Walk speed",
            Min = 16,
            Max = 200,
            Increment = 1,
            Default = 16,
            Flag = flag("WalkSpeed"),
            Callback = function(value)
                State.Movement.WalkSpeed = value
                applyMovement()
            end,
        })
        ui.JumpPower = speedSection:AddSlider({
            Name = "Jump power",
            Min = 50,
            Max = 300,
            Increment = 5,
            Default = 50,
            Flag = flag("JumpPower"),
            Callback = function(value)
                State.Movement.JumpPower = value
                applyMovement()
            end,
        })
        speedSection:AddToggle({
            Name = "Anti void",
            Description = "Climb back to the map when the character falls below the world",
            Default = false,
            Flag = flag("AntiVoid"),
            Callback = function(value)
                State.Movement.AntiVoid = value
            end,
        })
    end)
    build("Movement / Dash", function()
        local dashSection = movementTab:AddSection({ Name = "Dash", Side = "Right" })
        dashSection:AddToggle({
            Name = "Dash boost",
            Description = "Multiply walk speed right after a dash keypress",
            Default = false,
            Flag = flag("DashBoost"),
            Callback = function(value)
                State.Movement.DashBoost = value
            end,
        })
        dashSection:AddSlider({
            Name = "Boost multiplier",
            Min = 1,
            Max = 4,
            Increment = 0.1,
            Default = 1.6,
            Suffix = "x",
            Flag = flag("DashPower"),
            Callback = function(value)
                State.Movement.DashPower = value
            end,
        })
    end)
end)
build("Teleports", function()
    local teleportTab = Window:AddTab({ Name = "Teleports", Icon = "rbxassetid://16898675359", Columns = 2 })
    tabsBy["Teleports"] = teleportTab
    build("Teleports / Players", function()
        local playerSection = teleportTab:AddSection({ Name = "Players", Side = "Left" })
        local function playerNames()
            local names = {}
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= localPlayer() then
                    table.insert(names, player.Name)
                end
            end
            return names
        end
        local initialNames = playerNames()
        ui.TargetSelect = playerSection:AddDropdown({
            Name = "Target",
            Options = initialNames,
            Default = initialNames[1],
            Flag = flag("TpTarget"),
            Callback = function(value)
                State.Farm.Target = tostring(value)
            end,
        })
        playerSection:AddButton({
            Name = "Teleport behind target",
            Style = "primary",
            Callback = teleportBehindSelected,
        })
        playerSection:AddToggle({
            Name = "Follow target",
            Description = "Stick behind the selected player",
            Default = false,
            Flag = flag("FollowTarget"),
            Callback = function(value)
                State.Farm.FollowTarget = value
            end,
        })
    end)
    build("Teleports / World", function()
        local worldTpSection = teleportTab:AddSection({ Name = "World", Side = "Right" })
        worldTpSection:AddButton({
            Name = "Teleport to nearest trash",
            Callback = function()
                local trash = nearestTrash()
                if trash then
                    local part = trash:FindFirstChildWhichIsA("BasePart") or trash
                    teleportTo(part, CFrame.new(0, 0, 2))
                end
            end,
        })
        worldTpSection:AddButton({
            Name = "Teleport to lowest HP enemy",
            Callback = function()
                local victim = lowestHealthCharacter()
                local root = victim and rootOf(victim)
                if root then
                    teleportTo(root, CFrame.new(0, 0, 13))
                end
            end,
        })
        worldTpSection:AddButton({
            Name = "Fling once",
            Style = "danger",
            Description = "Fling the target picked in Farming",
            Callback = runFling,
        })
    end)
end)
build("Utilities", function()
    local utilTab = Window:AddTab({ Name = "Utilities", Icon = "rbxassetid://16898735040", Columns = 2 })
    tabsBy["Utilities"] = utilTab
    build("Utilities / Client", function()
        local clientSection = utilTab:AddSection({ Name = "Client", Side = "Left" })
        clientSection:AddButton({
            Name = "Rejoin server",
            Description = "Teleport back into the same job",
            Callback = function()
                pcall(function()
                    game:GetService("TeleportService"):TeleportToPlaceInstance(
                        game.PlaceId,
                        game.JobId,
                        localPlayer()
                    )
                end)
            end,
        })
        clientSection:AddButton({
            Name = "Copy job id",
            Callback = function()
                if type(setclipboard) == "function" then
                    pcall(setclipboard, tostring(game.JobId))
                end
            end,
        })
        clientSection:AddButton({
            Name = "Server hop",
            Description = "Jump to another public server of this place",
            Callback = function()
                if not serverHop() then
                    notifyFallback("No other server found", 3)
                end
            end,
        })
        clientSection:AddButton({
            Name = "Hide UI",
            Description = "Toggle the window (RightShift also works)",
            Callback = function()
                safe(function()
                    Window:Toggle()
                end)
            end,
        })
        clientSection:AddButton({
            Name = "Destroy ESP",
            Callback = clearEsp,
        })
        clientSection:AddButton({
            Name = "Unload hub",
            Style = "danger",
            Description = "Remove the window and stop every loop",
            Callback = function()
                if hub then
                    hub.Unload()
                end
            end,
        })
    end)
    build("Utilities / About", function()
        local aboutSection = utilTab:AddSection({ Name = "About", Side = "Right" })
        aboutSection:AddParagraph({
            Title = "Akyris TSB Script",
            Content = table.concat({
                "Version: v" .. BUILD_VERSION,
                "UI: Akyris UI (XxDEMONxX-lab/Akyris-UI). The library you hand over wins; otherwise the published bundle, the pinned commit and the local cache.",
                "Modules: MingoHub, yvngtas, Skidex, IMPACT+, Viktor TSB-Cheat, Khanh TSB, Kristonei.",
                "No webhooks, no key gate, no remote feature payloads.",
            }, "\n"),
        })
        aboutSection:AddButton({
            Name = "Check for updates",
            Callback = function()
                local applied, remote = Update.apply(true)
                if applied then
                    return
                end
                if remote then
                    notifyFallback("No se pudo aplicar la v" .. tostring(remote), 6)
                else
                    notifyFallback("Ya estas en la ultima version (v" .. BUILD_VERSION .. ")", 4)
                end
            end,
        })
        aboutSection:AddButton({
            Name = "Collapse sidebar",
            Callback = function()
                pcall(function()
                    Window:SetSidebarCollapsed(true)
                end)
            end,
        })
        Window:AddSettingsTab("Settings")
        Window:AddChangelogTab({ Icon = "rbxassetid://16898674684",
            {
                Version = "v1.0",
                Date = "red release",
                Badge = "LATEST",
                Notes = {
                    "UI in red: accents, gradients, sidebar, surfaces and borders are a red theme; the overlay, FOV ring and chams default to the same red",
                    "Aimlock with FOV circle, smoothness, part selection, team check and a lock target",
                    "Target indicator: line to the aim target with name and distance",
                    "Auto block, counter, dash, parry, dodge, no stun, M1 punish and auto skills (1-4)",
                    "Player, trash and NPC ESP, chams, tracers, boxes, skeleton, orbit and highlight",
                    "Players: stealth invisibility, anti-invisibility, body fade and void guard",
                    "Movesets: play any animation id with speed and loop, copy the ids a player is playing",
                    "World: fullbright, no fog, clock, gravity, FPS boost and anti void",
                    "Protection: anti afk, anti fling, kick guard, admin list and server hop",
                    "Akyris UI with themes, configs, keybinds, command palette and a self-updating loader",
                },
            },
        })
        Window:LoadAutoConfig()
    end)
end)
build("Combat / Advanced", function()
    local advanced = tabsBy.Combat:AddSection({ Name = "Advanced", Side = "Right" })
    advanced:AddToggle({
        Name = "Silent aim",
        Description = "Redirect the punch, not the camera (needs an executor hook)",
        Default = false,
        Flag = flag("SilentAim"),
        Callback = function(value)
            State.Silent.Enabled = value
            if value then
                installSilentAim()
            end
        end,
    })
    advanced:AddSlider({
        Name = "Hit chance",
        Min = 10,
        Max = 100,
        Increment = 5,
        Default = 85,
        Suffix = "%",
        Flag = flag("SilentChance"),
        Callback = function(value)
            State.Silent.HitChance = value
        end,
    })
    advanced:AddToggle({
        Name = "Kill aura",
        Description = "Swing at every enemy inside the aura radius",
        Default = false,
        Flag = flag("KillAura"),
        Callback = function(value)
            State.Aura.Enabled = value
        end,
    })
    advanced:AddSlider({
        Name = "Aura radius",
        Min = 4,
        Max = 40,
        Increment = 1,
        Default = 14,
        Suffix = "st",
        Flag = flag("AuraRange"),
        Callback = function(value)
            State.Aura.Range = value
        end,
    })
    advanced:AddToggle({
        Name = "Hitbox expander",
        Description = "Enlarge enemy hitboxes so punches connect",
        Default = false,
        Flag = flag("HitboxExpander"),
        Callback = function(value)
            State.Hitbox.Enabled = value
        end,
    })
    advanced:AddSlider({
        Name = "Hitbox size",
        Min = 2,
        Max = 20,
        Increment = 1,
        Default = 6,
        Flag = flag("HitboxSize"),
        Callback = function(value)
            State.Hitbox.Size = value
        end,
    })
end)
build("Visuals / Overlay", function()
    local overlay = tabsBy.Visuals:AddSection({ Name = "Overlay", Side = "Right" })
    overlay:AddToggle({
        Name = "Tracers",
        Description = "Line from the screen edge to every player",
        Default = false,
        Flag = flag("Tracers"),
        Callback = function(value)
            State.Draw.Tracers = value
        end,
    })
    overlay:AddToggle({
        Name = "Skeleton",
        Description = "Draw the limb chain of every player",
        Default = false,
        Flag = flag("Skeleton"),
        Callback = function(value)
            State.Draw.Skeleton = value
        end,
    })
    overlay:AddToggle({
        Name = "Target indicator",
        Description = "Line from the screen centre to the aim target, with distance",
        Default = false,
        Flag = flag("TargetIndicator"),
        Callback = function(value)
            State.Visuals.Indicator = value
        end,
    })
    overlay:AddToggle({
        Name = "Boxes",
        Description = "Square outline around every player",
        Default = false,
        Flag = flag("Boxes"),
        Callback = function(value)
            State.Draw.Boxes = value
        end,
    })
end)
build("Movement / Travel", function()
    local travel = tabsBy.Movement:AddSection({ Name = "Travel", Side = "Right" })
    travel:AddToggle({
        Name = "Fly",
        Description = "BodyVelocity along the camera direction",
        Default = false,
        Flag = flag("Fly"),
        Callback = function(value)
            State.Travel.Fly = value
        end,
    })
    travel:AddSlider({
        Name = "Fly speed",
        Min = 20,
        Max = 300,
        Increment = 10,
        Default = 60,
        Flag = flag("FlySpeed"),
        Callback = function(value)
            State.Travel.FlySpeed = value
        end,
    })
    travel:AddToggle({
        Name = "Noclip",
        Description = "Walk through walls",
        Default = false,
        Flag = flag("Noclip"),
        Callback = function(value)
            State.Travel.Noclip = value
        end,
    })
    travel:AddToggle({
        Name = "Infinite jump",
        Description = "Keep jumping while airborne",
        Default = false,
        Flag = flag("InfiniteJump"),
        Callback = function(value)
            State.Travel.InfiniteJump = value
            hookInfiniteJump()
        end,
    })
end)
build("Players", function()
    local playersTab = Window:AddTab({ Name = "Players", Icon = "rbxassetid://16898790259", Columns = 2 })
    tabsBy["Players"] = playersTab
    local actionSection = playersTab:AddSection({ Name = "Target", Side = "Left" })
    local names = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() then
            names[#names + 1] = player.Name
        end
    end
    if #names == 0 then
        names = { "no players yet" }
    end
    local picker = actionSection:AddDropdown({
        Name = "Player",
        Options = names,
        Default = names[1],
        Flag = flag("PlayerTarget"),
        Callback = function(value)
            State.Farm.Target = tostring(value)
        end,
    })
    actionSection:AddButton({
        Name = "Refresh list",
        Description = "Reload the player list",
        Callback = function()
            local fresh = {}
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= localPlayer() then
                    fresh[#fresh + 1] = player.Name
                end
            end
            if #fresh > 0 and type(picker.SetOptions) == "function" then
                safe(function()
                    picker:SetOptions(fresh)
                end)
            end
        end,
    })
    local actions = playersTab:AddSection({ Name = "Actions", Side = "Right" })
    actions:AddButton({
        Name = "Teleport to player",
        Description = "Move next to the selected player",
        Style = "primary",
        Callback = function()
            teleportBehindSelected()
        end,
    })
    actions:AddButton({
        Name = "Spectate",
        Description = "Point the camera at the selected player",
        Callback = function()
            safe(function()
                local target = selectedPlayer()
                local character = target and target.Character
                local head = character and character:FindFirstChild("Head")
                if head then
                    camera().CameraSubject = head
                end
            end)
        end,
    })
    actions:AddButton({
        Name = "Copy name",
        Description = "Copy the selected player name to the clipboard",
        Callback = function()
            safe(function()
                local copy = setclipboard or toclipboard
                local target = selectedPlayer()
                if type(copy) == "function" and target then
                    copy(target.Name)
                end
            end)
        end,
    })
    actions:AddButton({
        Name = "Follow",
        Description = "Keep walking toward the selected player",
        Callback = function()
            State.Farm.FollowTarget = not State.Farm.FollowTarget
        end,
    })
    actions:AddButton({
        Name = "Copy user id",
        Description = "Copy the selected player UserId",
        Callback = function()
            local target = selectedPlayer()
            if target then
                Stealth.copyText(tostring(target.UserId or ""))
            end
        end,
    })
    actions:AddButton({
        Name = "Copy profile",
        Description = "Copy the selected player profile link",
        Callback = function()
            local target = selectedPlayer()
            if target and target.UserId then
                Stealth.copyText("https://www.roblox.com/users/" .. tostring(target.UserId) .. "/profile")
            end
        end,
    })
    actions:AddButton({
        Name = "Aim on player",
        Description = "Enable aimlock and keep this player as the target",
        Callback = function()
            local target = selectedPlayer()
            if target then
                State.Aim.LockedTarget = target.Name
                State.Aim.Enabled = true
                if ui.AimToggle then
                    pcall(function()
                        ui.AimToggle:Set(true)
                    end)
                end
            end
        end,
    })
    actions:AddButton({
        Name = "Copy list",
        Description = "Copy every player with distance and health",
        Callback = function()
            local myRoot = rootOf(localCharacter())
            local lines = {}
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= localPlayer() then
                    local character = player.Character
                    local root = character and rootOf(character)
                    local humanoid = character and humanoidOf(character)
                    local distance = myRoot and root and math.floor(distanceBetween(myRoot, root)) or -1
                    local health = humanoid and math.floor(humanoid.Health) or 0
                    lines[#lines + 1] = string.format("%s | %dm | %dhp", tostring(player.Name), distance, health)
                end
            end
            Stealth.copyText(table.concat(lines, "\n"))
        end,
    })
    local stealthSection = playersTab:AddSection({ Name = "Stealth", Side = "Right" })
    stealthSection:AddToggle({
        Name = "Invisibility",
        Description = "Freeze the TSB invis animation and fade the body",
        Default = false,
        Flag = flag("Invis"),
        Callback = function(value)
            Stealth.set(value)
        end,
    })
    stealthSection:AddToggle({
        Name = "Anti-invisibility",
        Description = "Cut the invis animation of every other player",
        Default = false,
        Flag = flag("AntiInvis"),
        Callback = function(value)
            State.Stealth.AntiInvis = value
        end,
    })
    stealthSection:AddSlider({
        Name = "Body transparency",
        Min = 0,
        Max = 1,
        Increment = 0.05,
        Default = 0.5,
        Flag = flag("InvisAlpha"),
        Callback = function(value)
            State.Stealth.Transparency = value
            if State.Stealth.Invis then
                Stealth.paint()
            end
        end,
    })
    stealthSection:AddToggle({
        Name = "Void guard",
        Description = "Drop the invis layers if the character falls out of the map",
        Default = true,
        Flag = flag("VoidGuard"),
        Callback = function(value)
            State.Stealth.VoidGuard = value
        end,
    })
    local orbitSection = playersTab:AddSection({ Name = "Orbit", Side = "Left" })
    orbitSection:AddToggle({
        Name = "Orbit target",
        Description = "Circle the selected player",
        Default = false,
        Flag = flag("Orbit"),
        Callback = function(value)
            State.Orbit.Enabled = value
        end,
    })
    orbitSection:AddSlider({
        Name = "Orbit radius",
        Min = 4,
        Max = 30,
        Increment = 1,
        Default = 12,
        Suffix = "studs",
        Flag = flag("OrbitRadius"),
        Callback = function(value)
            State.Orbit.Radius = value
        end,
    })
    orbitSection:AddToggle({
        Name = "Highlight target",
        Description = "Draw an outline around the selected player",
        Default = false,
        Flag = flag("HighlightTarget"),
        Callback = function(value)
            State.Highlight.Enabled = value
        end,
    })
end)
build("Movesets", function()
    local movesetTab = Window:AddTab({ Name = "Movesets", Icon = "rbxassetid://16898791349", Columns = 2 })
    tabsBy["Movesets"] = movesetTab
    local playSection = movesetTab:AddSection({ Name = "Play", Side = "Left" })
    playSection:AddInput({
        Name = "Animation id",
        Placeholder = "rbxassetid://0",
        Default = "",
        Flag = flag("MovesetId"),
        Callback = function(text)
            State.Moveset.Id = tostring(text)
        end,
    })
    playSection:AddButton({
        Name = "Play animation",
        Description = "Play the id on your own character",
        Style = "primary",
        Callback = function()
            Stealth.playMoveset()
        end,
    })
    playSection:AddButton({
        Name = "Stop animation",
        Description = "Stop the animation this tab started",
        Callback = function()
            Stealth.stopMoveset()
        end,
    })
    playSection:AddToggle({
        Name = "Loop",
        Description = "Restart the animation when it ends",
        Default = false,
        Flag = flag("MovesetLoop"),
        Callback = function(value)
            State.Moveset.Loop = value
        end,
    })
    playSection:AddSlider({
        Name = "Speed",
        Min = 0.1,
        Max = 3,
        Increment = 0.1,
        Default = 1,
        Suffix = "x",
        Flag = flag("MovesetSpeed"),
        Callback = function(value)
            State.Moveset.Speed = value
            if State.Moveset.Track then
                pcall(function()
                    State.Moveset.Track:AdjustSpeed(value)
                end)
            end
        end,
    })
    local copySection = movesetTab:AddSection({ Name = "Copy", Side = "Right" })
    local options = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer() then
            options[#options + 1] = player.Name
        end
    end
    if #options == 0 then
        options = { "no players yet" }
    end
    copySection:AddDropdown({
        Name = "Player",
        Options = options,
        Default = options[1],
        Flag = flag("MovesetTarget"),
        Callback = function(value)
            State.Moveset.Target = tostring(value)
        end,
    })
    copySection:AddButton({
        Name = "Copy target animations",
        Description = "Copy the animation ids the selected player is playing",
        Callback = function()
            local target = Stealth.movesetTarget()
            if target and target.Character then
                Stealth.copyText(table.concat(Stealth.movesetIds(target.Character), " "))
            end
        end,
    })
    copySection:AddButton({
        Name = "Copy my animations",
        Description = "Copy the animation ids your character is playing",
        Callback = function()
            local character = localCharacter()
            if character then
                Stealth.copyText(table.concat(Stealth.movesetIds(character), " "))
            end
        end,
    })
end)
build("Farming", function()
    local farmTab = Window:AddTab({ Name = "Farming", Icon = "rbxassetid://16898674337", Columns = 2 })
    tabsBy["Farming"] = farmTab
    local loopSection = farmTab:AddSection({ Name = "Loop", Side = "Left" })
    loopSection:AddToggle({
        Name = "Auto farm",
        Description = "Punch every enemy that walks into range",
        Default = false,
        Flag = flag("AutoFarm"),
        Callback = function(value)
            State.Farm.AutoFarm = value
        end,
    })
    loopSection:AddSlider({
        Name = "Farm range",
        Min = 6,
        Max = 60,
        Increment = 1,
        Default = 20,
        Suffix = "st",
        Flag = flag("FarmRange"),
        Callback = function(value)
            State.Farm.FarmRange = value
        end,
    })
    loopSection:AddToggle({
        Name = "Auto respawn",
        Description = "Load the character again after death",
        Default = false,
        Flag = flag("AutoRespawn"),
        Callback = function(value)
            State.Farm.AutoRespawn = value
        end,
    })
    loopSection:AddToggle({
        Name = "Auto rejoin",
        Description = "Reconnect to the same server after dying",
        Default = false,
        Flag = flag("AutoRejoin"),
        Callback = function(value)
            State.Farm.AutoRejoin = value
        end,
    })
    local junkSection = farmTab:AddSection({ Name = "Props", Side = "Right" })
    junkSection:AddToggle({
        Name = "Break trash",
        Description = "Farm the breakable props around the map",
        Default = false,
        Flag = flag("TrashFarm"),
        Callback = function(value)
            State.Farm.Trash = value
        end,
    })
    junkSection:AddInput({
        Name = "Fling target",
        Description = "Player name or display name",
        Placeholder = "username",
        Default = "",
        Flag = flag("FlingTargetName"),
        Callback = function(text)
            State.Farm.Target = tostring(text)
        end,
    })
    junkSection:AddToggle({
        Name = "Fling loop",
        Description = "Keep throwing the target above until it is off",
        Default = false,
        Flag = flag("FlingLoop"),
        Callback = function(value)
            State.Farm.Fling = value
        end,
    })
end)
build("Protection", function()
    local protectTab = Window:AddTab({ Name = "Protection", Icon = "rbxassetid://16898734664", Columns = 2 })
    tabsBy["Protection"] = protectTab
    build("Protection / God mode", function()
        local godSection = protectTab:AddSection({ Name = "God mode", Side = "Left" })
        godSection:AddParagraph({
            Title = "Client-side protection",
            Badge = "100% max",
            Content = table.concat({
                "TSB resolves damage on the server, so no client script can make you",
                "unhittable. Each layer below removes one way of losing a fight: the",
                "hit never lands, the state never sticks, or the health comes back.",
                "The master switch turns on every layer and the percentage follows.",
            }, "\n"),
        })
        ui.GodPct = godSection:AddStatCard({ Name = "Protection", Value = "0%", Delta = "CLIENT", Icon = "shield" })
        godSection:AddToggle({
            Name = "God mode",
            Description = "Turns on every layer below at once",
            Default = false,
            Flag = flag("GodMode"),
            Callback = function(value)
                setGodAll(value)
                notifyFallback(string.format("God mode %d%%", godPercent()), 2)
            end,
        })
        for _, layer in ipairs(GOD_LAYERS) do
            ui["God" .. layer.Key] = godSection:AddToggle({
                Name = layer.Name,
                Description = layer.Detail .. " (+" .. layer.Weight .. "%)",
                Default = false,
                Flag = flag("God" .. layer.Key),
                Callback = function(value)
                    State.God[layer.Key] = value
                    if value then
                        State.God.Enabled = true
                    elseif godPercent() == 0 then
                        State.God.Enabled = false
                    end
                    if layer.Key == "DamageHook" and value then
                        installDamageHook()
                    end
                end,
            })
        end
    end)
    build("Protection / Misc", function()
        local miscSection = protectTab:AddSection({ Name = "Anti idle", Side = "Right" })
        miscSection:AddToggle({
            Name = "Anti AFK",
            Description = "Never get kicked for idling",
            Default = false,
            Flag = flag("AntiAfk"),
            Callback = function(value)
                State.Protect.AntiAfk = value
            end,
        })
        miscSection:AddToggle({
            Name = "Anti fling",
            Description = "Zero the spin of your own parts",
            Default = false,
            Flag = flag("AntiFling"),
            Callback = function(value)
                State.Protect.AntiFling = value
            end,
        })
    end)
    build("Protection / Admins", function()
        local adminSection = protectTab:AddSection({ Name = "Admins", Side = "Right" })
        ui.AdminCount = adminSection:AddStatCard({ Name = "Admins", Value = "0", Delta = "IDS", Icon = "shield" })
        adminSection:AddToggle({
            Name = "Anti ban",
            Description = "Refuses the Kick that client scripts call. A server ban cannot be blocked",
            Default = false,
            Flag = flag("AntiBan"),
            Callback = function(value)
                State.Protect.AntiBan = value
                if value then
                    installKickGuard()
                end
            end,
        })
        adminSection:AddToggle({
            Name = "Anti admins",
            Description = "Flags the ids, the names and the staff of the group on the list",
            Default = false,
            Flag = flag("AntiAdmin"),
            Callback = function(value)
                State.Protect.AntiAdmin = value
                if value then
                    safe(scanAdmins)
                end
            end,
        })
        adminSection:AddToggle({
            Name = "Leave on admin",
            Description = "Expels you the second a flagged account is in the server",
            Default = false,
            Flag = flag("AdminLeave"),
            Callback = function(value)
                State.Protect.AdminLeave = value
                State.Protect.Leaving = false
                if value then
                    safe(scanAdmins)
                end
            end,
        })
        ui.AdminIds = adminSection:AddInput({
            Name = "Admin ids",
            Description = "User ids separated by comma or space",
            Placeholder = "1234567, 7654321",
            Default = "",
            Flag = flag("AdminIds"),
            Callback = function(text)
                parseAdminIds(text)
                ui.AdminList:Set(table.concat(adminHitList(), "\n"))
            end,
        })
        ui.AdminNames = adminSection:AddInput({
            Name = "Admin names",
            Description = "Usernames separated by comma or space",
            Placeholder = "staffname, friendwhoadmins",
            Default = "",
            Flag = flag("AdminNames"),
            Callback = function(text)
                parseAdminNames(text)
                safe(scanAdmins)
            end,
        })
        ui.AdminGroup = adminSection:AddInput({
            Name = "Staff group id",
            Description = "Group whose rank 1+ counts as admin. 0 turns it off",
            Placeholder = "0",
            Default = "0",
            Flag = flag("AdminGroupId"),
            Callback = function(text)
                local id = tonumber(string.match(tostring(text or ""), "%d+") or "") or 0
                State.Protect.AdminGroupId = id
                safe(scanAdmins)
            end,
        })
        ui.AdminList = adminSection:AddParagraph({
            Title = "Detected",
            Content = "None.",
        })
        adminSection:AddButton({
            Name = "Copy ids",
            Description = "Puts the list on the clipboard",
            Callback = function()
                safe(function()
                    local copy = setclipboard or toclipboard
                    if type(copy) == "function" then
                        copy(adminIdsText())
                    end
                end)
            end,
        })
        adminSection:AddButton({
            Name = "Clear list",
            Style = "danger",
            Callback = function()
                State.Protect.AdminIds = {}
                State.Protect.AdminNames = {}
                State.Protect.AdminHits = {}
                State.Protect.AdminGroupId = 0
                adminNotified = {}
                safe(function()
                    ui.AdminIds:Set("")
                    ui.AdminNames:Set("")
                    ui.AdminGroup:Set("0")
                    ui.AdminList:Set("None.")
                    ui.AdminCount:Set("0")
                end)
            end,
        })
    end)
end)
build("World", function()
    local worldTab = Window:AddTab({ Name = "World", Icon = "rbxassetid://16898672599", Columns = 2 })
    tabsBy["World"] = worldTab
    local lightSection = worldTab:AddSection({ Name = "Lighting", Side = "Left" })
    lightSection:AddToggle({
        Name = "Fullbright",
        Description = "Flat ambient light, no shadows",
        Default = false,
        Flag = flag("Fullbright"),
        Callback = function(value)
            State.World.Fullbright = value
            applyWorld()
        end,
    })
    lightSection:AddToggle({
        Name = "No fog",
        Description = "Push the fog distance out of sight",
        Default = false,
        Flag = flag("NoFog"),
        Callback = function(value)
            State.World.NoFog = value
            applyWorld()
        end,
    })
    lightSection:AddSlider({
        Name = "Gravity",
        Min = 0,
        Max = 400,
        Increment = 5,
        Default = 196,
        Flag = flag("Gravity"),
        Callback = function(value)
            State.World.Gravity = value
            applyWorld()
        end,
    })
    lightSection:AddSlider({
        Name = "Time of day",
        Min = 0,
        Max = 24,
        Increment = 1,
        Default = 14,
        Suffix = "h",
        Flag = flag("ClockTime"),
        Callback = function(value)
            State.World.ClockTime = value
            applyWorld()
        end,
    })
    local perfSection = worldTab:AddSection({ Name = "Performance", Side = "Right" })
    perfSection:AddToggle({
        Name = "Hide accessories",
        Description = "Strip other players' hats and accessories",
        Default = false,
        Flag = flag("HideAccessories"),
        Callback = function(value)
            State.Extras.HideAccessories = value
        end,
    })
    perfSection:AddToggle({
        Name = "FPS boost",
        Description = "Strip your own accessories and emitters",
        Default = false,
        Flag = flag("FpsBoost"),
        Callback = function(value)
            State.World.FpsBoost = value
            if value then
                applyFpsBoost()
            end
        end,
    })
end)
safe(applyTabIcons)
safe(paintStatIcons)
pcall(preloadTabIcons)
ensureFovCircle()
on(RunService.RenderStepped, step)
on(RunService.Heartbeat, tick)
local aimKeyName = keyName(currentKey(ui.AimKey, Enum.KeyCode.RightMouseButton))
local dashKeyName = keyName(currentKey(ui.DashKey, Enum.KeyCode.Q))
on(UserInputService.InputBegan, function(input, processed)
    if processed then
        return
    end
    local name = keyName(input.KeyCode)
    if name == aimKeyName then
        State.Aim.Held = true
    elseif name == "RightControl" then
        State.Aim.Enabled = false
        State.Defense.AutoBlock = false
        State.Defense.AutoDash = false
        State.Offense.M1Punish = false
        State.Offense.AutoClicker = false
        State.Farm.Fling = false
        pcall(function()
            ui.AimToggle:Set(false, true)
        end)
    elseif name == dashKeyName then
        boostDash()
    end
end)
on(UserInputService.InputEnded, function(input)
    if keyName(input.KeyCode) == aimKeyName then
        State.Aim.Held = false
    end
end)
on(Players.PlayerAdded, function()
    pcall(function()
        ui.TargetSelect:Refresh(playerNames(), true)
    end)
end)
on(Players.PlayerRemoving, function(player)
    local entry = esp.entries[player]
    if entry then
        dropEntry(entry)
        esp.entries[player] = nil
    end
end)
local player = localPlayer()
if player then
    on(player.CharacterAdded, function()
        task.wait(0.3)
        rejoined = false
        applyMovement()
        clearEsp()
        hookInfiniteJump()
    end)
end
local function unload()
    if destroyed then
        return
    end
    destroyed = true
    clearEsp()
    destroyFovCircle()
    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    connections = {}
    restoreMovement()
    Stealth.stopTrack()
    Stealth.restore()
    Stealth.stopMoveset()
    pcall(function()
        Window:Destroy()
    end)
    pcall(function()
        local gui = Window and Window.ScreenGui
        if gui then
            gui:Destroy()
        end
    end)
    if store.__AKYRIS_TSB_HUB == hub then
        store.__AKYRIS_TSB_HUB = nil
    end
end
hub = {
    Version = BUILD_VERSION,
    Window = Window,
    State = State,
    Stealth = Stealth,
    Update = Update,
    UI = ui,
    Elements = Akyris.Elements,
    Unload = unload,
    IsTSB = isTSB,
    Combos = Combos,
    GodPercent = godPercent,
    GodLayers = GOD_LAYERS,
    SetGodBase = setGodBase,
    RepairIcons = applyTabIcons,
    ApplyTabIcons = applyTabIcons,
    IconAudit = iconAudit,
    PaintStatIcons = paintStatIcons,
    TabIcons = function()
        return TAB_ICONS
    end,
    IconSheet = function()
        return ICON_SHEET
    end,
    CardIcons = function()
        return CARD_ICONS
    end,
    PreloadIcons = preloadTabIcons,
    LeaveNow = leaveNow,
    AdminNamesText = adminNamesText,
    ParseAdminNames = parseAdminNames,
    RunCombo = runCombo,
    ClearEsp = clearEsp,
    BuildErrors = buildErrors,
    Flags = declaredFlags,
    SetGodAll = setGodAll,
    ScanAdmins = scanAdmins,
    ParseAdminIds = parseAdminIds,
    AdminIdsText = adminIdsText,
    AdminHits = function()
        return adminHitList()
    end,
    InstallKickGuard = installKickGuard,
    Build = BUILD_VERSION,
}
store.__AKYRIS_TSB_HUB = hub
return hub