--[[
    Akyris - Football Fusion 3 (FF3)
    UI: Akyris UI (Obsidian Glass) + Tab Icons
    Tabs: Catching, Player, Automatic, Settings
]]

local VERSION = "1.7.1"
local CFG_FILE = "akyris_ff3_v17.json"
local AKYRIS_URL = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/Akryris-ui/akyris-ui.lua"

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local VIM = game:GetService("VirtualInputManager")

local Player = Players.LocalPlayer
while not Player do
	Player = Players.LocalPlayer
	task.wait()
end

local function getEnv()
	if type(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and type(g) == "table" then return g end
	end
	return _G
end

local G = getEnv()
if G.AkyrisFF3 and G.AkyrisFF3.Unload then
	pcall(G.AkyrisFF3.Unload)
end

local TAB_ICONS = {
	Catching  = "rbxassetid://10734962068", -- hand
	Player    = "rbxassetid://10747373176", -- user
	Automatic = "rbxassetid://10734982144", -- zap
	Settings  = "rbxassetid://10734950309", -- settings
}

local cfg = {
	-- Catching
	autocatchon = false,
	catchdistance = 10,
	magson = false,
	magsrange = 12,
	magsdelay = 0,
	magType = "Legit",
	magmode = "FTI",
	showhitboxon = false,
	catchresizeon = false,
	catchresizerange = 10,
	armSizeOn = false,
	armSizeScale = 1.6,
	ballpathOn = false,
	ballpathColor = Color3.fromRGB(128, 0, 128),

	-- Player
	aeEnabled = false,
	aeMode = "Ball Lead",
	aeStrength = 0.65,
	aeMaxAngle = 35,
	aeOnlyAirborne = true,
	aeNotifier = true,
	speedEnabled = false,
	speedValue = 0.1,
	jumpoweron = false,
	jumpboost = 50,
	nojpcooldownon = false,
	cons1AntiRagdoll = false,
	cons1AutoRespawnFix = true,
	cons1FpsBoost = false,

	-- Automatic
	autoBlock = false,
	blockDistance = 14,
	autoRush = false,
	rushDistance = 45,
	pullvector = false,
	pullvectorpower = 1,
	pullvectordistance = 5,
	clicktackleon = false,
	clicktacklerange = 5,
	deleteOOBEnabled = false,
	cons1HitboxSync = true,
}

pcall(function()
	if type(isfile) == "function" and type(readfile) == "function" and isfile(CFG_FILE) then
		local decoded = HttpService:JSONDecode(readfile(CFG_FILE))
		if type(decoded) == "table" then
			for k, v in pairs(decoded) do
				if k == "ballpathColor" and type(v) == "table" then
					cfg.ballpathColor = Color3.fromRGB(v.r or 128, v.g or 0, v.b or 128)
				elseif cfg[k] ~= nil then
					cfg[k] = v
				end
			end
		end
	end
end)

local function saveCfg()
	if type(writefile) ~= "function" then return end
	pcall(function()
		local export = table.clone(cfg)
		export.ballpathColor = {
			r = math.floor(cfg.ballpathColor.R * 255 + 0.5),
			g = math.floor(cfg.ballpathColor.G * 255 + 0.5),
			b = math.floor(cfg.ballpathColor.B * 255 + 0.5),
		}
		writefile(CFG_FILE, HttpService:JSONEncode(export))
	end)
end

local S = {
	conns = {},
	hitboxes = {},
	njcconnections = {},
	beams = {},
	savedMaterials = {},
	savedArmSizes = {},
	lmgg = 0,
	lastBlock = 0,
	lastAeNotify = 0,
	lastAeBall = nil,
	aeAngleReady = false,
	aeBoostedThisJump = false,
	unloaded = false,
	gui = nil,
}
G.AkyrisFF3 = S

local win

local function alive()
	return not S.unloaded and G.AkyrisFF3 == S
end

local function setCfg(key)
	return function(v)
		if cfg[key] ~= v then
			cfg[key] = v
			saveCfg()
		end
	end
end

local function notifyAkyris(title, content, duration)
	pcall(function()
		if win and win.Notify then
			win:Notify({ Title = title, Content = content, Duration = duration or 2.8 })
		end
	end)
end

-- =====================
--     WORLD QUERIES
-- =====================

local function findclosestball()
	local hrp = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	local closest, minDist = nil, math.huge
	for _, obj in ipairs(Workspace:GetChildren()) do
		if obj:IsA("BasePart") and obj.Name:lower():match("football") and not obj.Anchored then
			local d = (hrp.Position - obj.Position).Magnitude
			if d < minDist then closest, minDist = obj, d end
		end
	end
	return closest, minDist
end

local function getfutbal()
	local hrp = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	local closest, minDist = nil, math.huge
	for _, obj in ipairs(Workspace:GetChildren()) do
		if obj:IsA("BasePart") and obj.Name:lower():match("football") then
			local d = (obj.Position - hrp.Position).Magnitude
			if d < minDist and d <= cfg.magsrange then closest, minDist = obj, d end
		end
	end
	return closest
end

local function catch(ball)
	if not ball then return nil end
	local char = Player.Character
	if not char then return nil end
	local best, minDist = nil, math.huge
	for _, name in ipairs({ "CatchLeft", "CatchRight" }) do
		local part = char:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local d = (part.Position - ball.Position).Magnitude
			if d < minDist and d <= cfg.magsrange then best, minDist = part, d end
		end
	end
	return best
end

local function findCarrier(maxDist)
	local hrp = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	local best, bestDist = nil, maxDist
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == Player or (Player.Team and plr.Team == Player.Team) then continue end
		local char = plr.Character
		local targetHrp = char and char:FindFirstChild("HumanoidRootPart")
		if not targetHrp then continue end
		local hasBall = false
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Tool") and item.Name:lower():match("football") then
				hasBall = true
				break
			end
		end
		if not hasBall then continue end
		local d = (hrp.Position - targetHrp.Position).Magnitude
		if d < bestDist then best, bestDist = char, d end
	end
	return best, bestDist
end

-- =====================
--   CATCHING & HITBOXES
-- =====================

local function removeHitboxes()
	for oid, data in pairs(S.hitboxes) do
		if data and data.conn then pcall(function() data.conn:Disconnect() end) end
		if data and data.part and data.part.Parent then pcall(function() data.part:Destroy() end) end
		S.hitboxes[oid] = nil
	end
end

local function fitbalsize()
	for oid, data in pairs(S.hitboxes) do
		if data and data.part and data.part.Parent then
			data.part.Size = Vector3.new(cfg.magsrange, cfg.magsrange, cfg.magsrange)
			data.part.Color = cfg.ballpathColor
		else
			if data and data.conn then pcall(function() data.conn:Disconnect() end) end
			if data and data.part then pcall(function() data.part:Destroy() end) end
			S.hitboxes[oid] = nil
		end
	end
end

local function hitboxx(oid)
	if not alive() or not oid or S.hitboxes[oid] or not cfg.magson or not cfg.showhitboxon then return end
	local holder = oid:FindFirstAncestorOfClass("Model")
	if holder and Players:GetPlayerFromCharacter(holder) then return end

	local box = Instance.new("Part")
	box.Name = "AkyrisBallHitbox"
	box.Size = Vector3.new(cfg.magsrange, cfg.magsrange, cfg.magsrange)
	box.Anchored = true
	box.CanCollide = false
	box.Transparency = 0.25
	box.Material = Enum.Material.ForceField
	box.Color = cfg.ballpathColor
	box.CastShadow = false
	box.Shape = Enum.PartType.Ball
	box.CFrame = oid.CFrame
	box.Parent = oid

	local entry = { part = box, conn = nil }
	S.hitboxes[oid] = entry
	entry.conn = RunService.Heartbeat:Connect(function()
		if not alive() or not oid or not oid.Parent or not cfg.magson or not cfg.showhitboxon then
			entry.conn:Disconnect()
			if box and box.Parent then box:Destroy() end
			S.hitboxes[oid] = nil
			return
		end
		local h = oid:FindFirstAncestorOfClass("Model")
		if h and Players:GetPlayerFromCharacter(h) then
			entry.conn:Disconnect()
			if box and box.Parent then box:Destroy() end
			S.hitboxes[oid] = nil
			return
		end
		box.CFrame = oid.CFrame
		box.Size = Vector3.new(cfg.magsrange, cfg.magsrange, cfg.magsrange)
		box.Color = cfg.ballpathColor
	end)
end

local function footballhitbox()
	if not cfg.magson or not cfg.showhitboxon then return end
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("BasePart") and child.Name:lower():match("football") then
			hitboxx(child)
		end
	end
end

local function syncCatchResize(char)
	if not char then return end
	for _, name in ipairs({ "CatchLeft", "CatchRight" }) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Transparency = 1
			p.Size = cfg.catchresizeon
				and Vector3.new(cfg.catchresizerange, cfg.catchresizerange, cfg.catchresizerange)
				or Vector3.new(0.75, 5, 1.5)
		end
	end
end

local function syncArmSize(char)
	if not char then return end
	local armNames = { "Left Arm", "Right Arm", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" }
	for _, name in ipairs(armNames) do
		local part = char:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			if S.savedArmSizes[part] == nil then
				S.savedArmSizes[part] = part.Size
			end
			part.Size = cfg.armSizeOn and (S.savedArmSizes[part] * cfg.armSizeScale) or S.savedArmSizes[part]
		end
	end
end

local function restoreArmSizes()
	for part, size in pairs(S.savedArmSizes) do
		if part and part.Parent then pcall(function() part.Size = size end) end
		S.savedArmSizes[part] = nil
	end
end

local function beamProjectile(g, v0, x0, t1)
	local c = 0.125
	local p3 = 0.5 * g * t1 * t1 + v0 * t1 + x0
	local p2 = p3 - (g * t1 * t1 + v0 * t1) / 3
	local p1 = (c * g * t1 * t1 + 0.5 * v0 * t1 + x0 - c * (x0 + p3)) / (3 * c) - p2
	local curve0 = (p1 - x0).Magnitude
	local curve1 = (p2 - p3).Magnitude
	local b = (x0 - p3).Unit
	local r1 = (p1 - x0).Unit
	local u1 = r1:Cross(b).Unit
	local r2 = (p2 - p3).Unit
	local u2 = r2:Cross(b).Unit
	b = u1:Cross(r1).Unit
	local cf1 = CFrame.new(x0.X, x0.Y, x0.Z, r1.X, u1.X, b.X, r1.Y, u1.Y, b.Y, r1.Z, u1.Z, b.Z)
	local cf2 = CFrame.new(p3.X, p3.Y, p3.Z, r2.X, u2.X, b.X, r2.Y, u2.Y, b.Y, r2.Z, u2.Z, b.Z)
	return curve0, -curve1, cf1, cf2
end

local function clearBallPaths()
	if S.ballpathConn then pcall(function() S.ballpathConn:Disconnect() end) S.ballpathConn = nil end
	for _, entry in ipairs(S.beams) do
		if entry.conn then pcall(function() entry.conn:Disconnect() end) end
		if entry.beam and entry.beam.Parent then pcall(function() entry.beam:Destroy() end) end
		if entry.a0 and entry.a0.Parent then pcall(function() entry.a0:Destroy() end) end
		if entry.a1 and entry.a1.Parent then pcall(function() entry.a1:Destroy() end) end
	end
	table.clear(S.beams)
end

local function spawnBallPath(ball)
	if not alive() or not cfg.ballpathOn or not ball or not ball:IsA("BasePart") or not ball.Name:lower():find("football") then return end
	task.wait()
	if not alive() or not cfg.ballpathOn or not ball.Parent then return end
	local vel = ball.AssemblyLinearVelocity.Magnitude >= 1 and ball.AssemblyLinearVelocity or ball.Velocity
	local c0, c1, cf1, cf2 = beamProjectile(Vector3.new(0, -28, 0), vel, ball.Position, 10)
	local beam = Instance.new("Beam")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	beam.Color = ColorSequence.new(cfg.ballpathColor)
	beam.CurveSize0, beam.CurveSize1 = c0, c1
	beam.Segments, beam.Width0, beam.Width1 = 1750, 1, 1
	beam.Name = "AkyrisBallPath"
	beam.Parent = Workspace.Terrain
	a0.Name, a1.Name = "AkyrisBallAtt", "AkyrisBallAtt"
	a0.Parent, a1.Parent = Workspace.Terrain, Workspace.Terrain
	a0.CFrame = a0.Parent.CFrame:Inverse() * cf1
	a1.CFrame = a1.Parent.CFrame:Inverse() * cf2
	beam.Attachment0, beam.Attachment1 = a0, a1
	local entry = { beam = beam, a0 = a0, a1 = a1, conn = nil }
	table.insert(S.beams, entry)
	entry.conn = RunService.Heartbeat:Connect(function()
		if not alive() or not cfg.ballpathOn or not ball.Parent or ball.AssemblyLinearVelocity.Magnitude < 1 then
			entry.conn:Disconnect()
			if beam.Parent then beam:Destroy() end
			if a0.Parent then a0:Destroy() end
			if a1.Parent then a1:Destroy() end
		end
	end)
end

local function enableBallPath()
	clearBallPaths()
	S.ballpathConn = Workspace.ChildAdded:Connect(function(child)
		if alive() and cfg.ballpathOn and child:IsA("BasePart") and child.Name:lower():find("football") then
			task.spawn(spawnBallPath, child)
		end
	end)
end

local function TriggerTouchEvent()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local x, y = cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5
	pcall(function()
		VIM:SendTouchEvent(1, Enum.UserInputState.Begin.Value, x, y)
		task.wait(0.005)
		VIM:SendTouchEvent(1, Enum.UserInputState.End.Value, x, y)
	end)
end

-- =====================
--   PLAYER (AE + MOVE)
-- =====================

local function clearNoJumpCooldown(char)
	local conn = char and S.njcconnections[char]
	if conn then
		pcall(function() conn:Disconnect() end)
		S.njcconnections[char] = nil
	end
end

local function njc(char)
	if not char then return end
	clearNoJumpCooldown(char)
	local hum = char:WaitForChild("Humanoid", 5)
	if not hum then return end
	S.njcconnections[char] = RunService.Stepped:Connect(function()
		if alive() and cfg.nojpcooldownon then
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
	end)
end

local function whenmoving(char)
	if not char then return end
	local hum = char:WaitForChild("Humanoid", 5)
	local hrp = char:WaitForChild("HumanoidRootPart", 5)
	if not hum or not hrp then return end
	table.insert(S.conns, hum.StateChanged:Connect(function(_, newState)
		if not alive() or not cfg.jumpoweron then return end
		if newState == Enum.HumanoidStateType.Jumping then
			-- Like JP: only award extra height if AE angled properly toward the ball
			if cfg.aeEnabled and not S.aeAngleReady then
				S.aeBoostedThisJump = false
				return
			end
			S.aeBoostedThisJump = true
			task.wait(0.05)
			if alive() and hrp and hrp.Parent then
				hrp.AssemblyLinearVelocity += Vector3.new(0, cfg.jumpboost - 50, 0)
			end
		elseif newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running then
			S.aeBoostedThisJump = false
		end
	end))
end

local function applyAngleEnhancer(dt)
	if not cfg.aeEnabled then
		S.aeAngleReady = false
		return
	end
	local char = Player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		S.aeAngleReady = false
		return
	end
	if cfg.aeOnlyAirborne and hum:GetState() == Enum.HumanoidStateType.Running then
		S.aeAngleReady = false
		return
	end

	local ball, dist = findclosestball()
	if not ball or not dist or dist > math.max(cfg.magsrange + 18, 28) then
		S.aeAngleReady = false
		return
	end

	local lead = ball.Position + ball.AssemblyLinearVelocity * math.clamp(dist / 95, 0, 0.35)
	local flat = Vector3.new(lead.X - hrp.Position.X, 0, lead.Z - hrp.Position.Z)
	if flat.Magnitude < 0.25 then
		S.aeAngleReady = false
		return
	end

	local targetYaw = math.atan2(-flat.X, -flat.Z)
	local _, curYaw, roll = hrp.CFrame:ToEulerAnglesYXZ()
	local rawDelta = math.atan2(math.sin(targetYaw - curYaw), math.cos(targetYaw - curYaw))
	local maxRad = math.rad(cfg.aeMaxAngle)
	local diff = math.clamp(rawDelta, -maxRad, maxRad)
	local nextYaw = cfg.aeMode == "Snap Yaw"
		and (curYaw + diff)
		or (curYaw + diff * math.clamp(cfg.aeStrength * math.min(dt * 18, 1), 0, 1))
	hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, nextYaw, roll)

	local remainingDeg = math.deg(math.abs(math.atan2(math.sin(targetYaw - nextYaw), math.cos(targetYaw - nextYaw))))
	local angledProperly = remainingDeg <= math.max(cfg.aeMaxAngle * 0.45, 14)
	S.aeAngleReady = angledProperly

	if angledProperly and cfg.aeNotifier and (ball ~= S.lastAeBall or (os.clock() - S.lastAeNotify) > 1.5) then
		S.lastAeBall = ball
		S.lastAeNotify = os.clock()
		notifyAkyris("AE Notifier", string.format("You angled (%.1f° off • %.1f st)", remainingDeg, dist), 2.5)
	end
end

local function applyCons1Character(char)
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and cfg.cons1AntiRagdoll then
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		end)
	end
end

local function setFpsBoost(enabled)
	pcall(function()
		if enabled then
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj:IsA("BasePart") and S.savedMaterials[obj] == nil then
					S.savedMaterials[obj] = obj.Material
					obj.Material = Enum.Material.SmoothPlastic
				end
			end
		else
			for obj, mat in pairs(S.savedMaterials) do
				if obj and obj.Parent then obj.Material = mat end
				S.savedMaterials[obj] = nil
			end
		end
	end)
end

-- =====================
--     AUTOMATIC MODS
-- =====================

local function applyAutoBlock()
	if not cfg.autoBlock then return end
	local char = Player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end
	local ball, dist = findclosestball()
	if not ball or not dist or dist > cfg.blockDistance then return end
	local closing = -((ball.Position - hrp.Position).Unit:Dot(ball.AssemblyLinearVelocity))
	local now = os.clock()
	if closing > 16 and (now - S.lastBlock) >= 0.45 then
		S.lastBlock = now
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		TriggerTouchEvent()
	end
end

local function applyAutoRush(dt)
	if not cfg.autoRush then return end
	local hrp = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
	local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end
	local carrier = findCarrier(cfg.rushDistance)
	local targetHrp = carrier and carrier:FindFirstChild("HumanoidRootPart")
	if not targetHrp then return end
	local delta = Vector3.new(targetHrp.Position.X - hrp.Position.X, 0, targetHrp.Position.Z - hrp.Position.Z)
	if delta.Magnitude > 3 then
		hum:MoveTo(targetHrp.Position)
		hrp.CFrame = hrp.CFrame + delta.Unit * math.min(dt * 12, delta.Magnitude * 0.25)
	end
end

-- =====================
--       AKYRIS UI
-- =====================

-- Akyris library loader: always resolves the CURRENT build. A module left in the
-- global env by an older script is ignored, so the UI you get is never a stale copy.
-- The live mirror is checked first so the newest build always wins; the GitHub copy
-- is used only if the mirror is unreachable.
local AKYRIS_URL = "https://work-1-hcgyixcewvijgxbz.prod-runtime.all-hands.dev/akyris-ui.lua"
local AKYRIS_FALLBACK = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/Akryris-ui/akyris-ui.lua"
local AKYRIS_LOGO = "rbxassetid://116079773028364"

local function isCurrentAkyris(lib)
    return type(lib) == "table"
        and type(lib.CreateWindow) == "function"
        and lib.DefaultLogo == AKYRIS_LOGO
end

local function loadAkyrisUI()
    local env = getEnv()
    if isCurrentAkyris(env.AkyrisHub) then
        return env.AkyrisHub
    end
    local lastError
    for _, url in ipairs({ AKYRIS_URL, AKYRIS_FALLBACK }) do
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
win = Akyris:CreateWindow({
	Name = "Akyris Hub",
	Subtitle = "Football Fusion 3",
	Logo = "rbxassetid://116079773028364",
	Theme = "Red",
	ToggleKey = Enum.KeyCode.RightControl,
	Watermark = true,
	KeybindHUD = true,
	Blur = true,
	Size = Vector2.new(880, 580),
})
S.gui = win and win.ScreenGui

-- 1. Catching Tab
local CatchTab = win:AddTab({ Name = "Catching", Icon = TAB_ICONS.Catching, Title = "Catching" })
local MagsLeft = CatchTab:AddSection({ Name = "Magnetism", Side = "Left" })
MagsLeft:AddToggle({ Name = "Mags", Default = cfg.magson, Flag = "Mags", Callback = function(v) setCfg("magson")(v) if not v then removeHitboxes() elseif cfg.showhitboxon then footballhitbox() end end })
MagsLeft:AddSlider({ Name = "Mags Range", Min = 0, Max = 20, Increment = 0.1, Default = cfg.magsrange, Flag = "MagsRange", Callback = function(v) setCfg("magsrange")(v) if cfg.magson and cfg.showhitboxon then fitbalsize() end end })
MagsLeft:AddSlider({ Name = "Mags Delay", Min = 0, Max = 1, Increment = 0.1, Default = cfg.magsdelay, Flag = "MagsDelay", Callback = setCfg("magsdelay") })
MagsLeft:AddDropdown({ Name = "Mag Type", Options = { "Legit", "Blatant" }, Default = cfg.magType, Flag = "MagType", Callback = function(opt)
	local val = type(opt) == "table" and opt[1] or opt
	setCfg("magType")(val)
	cfg.magsrange = val == "Blatant" and 20 or 8
	saveCfg()
	if cfg.magson and cfg.showhitboxon then fitbalsize() end
end })
MagsLeft:AddDropdown({ Name = "Mag Mode", Options = { "FTI", "CFrame" }, Default = cfg.magmode, Flag = "MagMode", Callback = function(opt) setCfg("magmode")(type(opt) == "table" and opt[1] or opt) end })
MagsLeft:AddToggle({ Name = "Show Ball Hitbox", Default = cfg.showhitboxon, Flag = "ShowHitbox", Callback = function(v) setCfg("showhitboxon")(v) if not v then removeHitboxes() elseif cfg.magson then footballhitbox() end end })

local CatchRight = CatchTab:AddSection({ Name = "Catch Boxes & Arms", Side = "Right" })
CatchRight:AddToggle({ Name = "Catch Resize", Default = cfg.catchresizeon, Flag = "CatchResize", Callback = function(v) setCfg("catchresizeon")(v) syncCatchResize(Player.Character) end })
CatchRight:AddSlider({ Name = "Catch Resize Range", Min = 1, Max = 20, Increment = 0.5, Default = cfg.catchresizerange, Flag = "CatchResizeRange", Callback = function(v) setCfg("catchresizerange")(v) syncCatchResize(Player.Character) end })
CatchRight:AddToggle({ Name = "Arm Size", Default = cfg.armSizeOn, Flag = "ArmSize", Callback = function(v) setCfg("armSizeOn")(v) syncArmSize(Player.Character) end })
CatchRight:AddSlider({ Name = "Arm Scale", Min = 1, Max = 3, Increment = 0.1, Default = cfg.armSizeScale, Flag = "ArmScale", Callback = function(v) setCfg("armSizeScale")(v) syncArmSize(Player.Character) end })
CatchRight:AddToggle({ Name = "Ball Path", Default = cfg.ballpathOn, Flag = "BallPath", Callback = function(v) setCfg("ballpathOn")(v) if v then enableBallPath() else clearBallPaths() end end })

-- 2. Player Tab
local PlayerTab = win:AddTab({ Name = "Player", Icon = TAB_ICONS.Player, Title = "Player" })
local AeSec = PlayerTab:AddSection({ Name = "Angle Enhancer (AE)", Side = "Left" })
AeSec:AddToggle({ Name = "AE (Angle Enhancer)", Default = cfg.aeEnabled, Flag = "AE", Callback = setCfg("aeEnabled") })
AeSec:AddToggle({ Name = "AE Notifier", Default = cfg.aeNotifier, Flag = "AENotify", Callback = setCfg("aeNotifier") })
AeSec:AddDropdown({ Name = "AE Mode", Options = { "Ball Lead", "Snap Yaw" }, Default = cfg.aeMode, Flag = "AEMode", Callback = function(opt) setCfg("aeMode")(type(opt) == "table" and opt[1] or opt) end })
AeSec:AddSlider({ Name = "AE Strength", Min = 0.05, Max = 1, Increment = 0.05, Default = cfg.aeStrength, Flag = "AEStrength", Callback = setCfg("aeStrength") })
AeSec:AddSlider({ Name = "AE Max Angle", Min = 5, Max = 90, Increment = 1, Default = cfg.aeMaxAngle, Flag = "AEMaxAngle", Callback = function(v) setCfg("aeMaxAngle")(math.floor(v + 0.5)) end })
AeSec:AddToggle({ Name = "AE Airborne Only", Default = cfg.aeOnlyAirborne, Flag = "AEAir", Callback = setCfg("aeOnlyAirborne") })

local MoveSec = PlayerTab:AddSection({ Name = "Movement & Stability", Side = "Right" })
MoveSec:AddToggle({ Name = "CFrame Speed", Default = cfg.speedEnabled, Flag = "Speed", Callback = setCfg("speedEnabled") })
MoveSec:AddSlider({ Name = "Speed Value", Min = 0.1, Max = 1.2, Increment = 0.1, Default = cfg.speedValue, Flag = "SpeedVal", Callback = setCfg("speedValue") })
MoveSec:AddToggle({ Name = "Jump Power", Default = cfg.jumpoweron, Flag = "JumpPower", Callback = setCfg("jumpoweron") })
MoveSec:AddSlider({ Name = "Jump Boost", Min = 50, Max = 65, Increment = 1, Default = cfg.jumpboost, Flag = "JumpBoost", Callback = function(v) setCfg("jumpboost")(math.floor(v + 0.5)) end })
MoveSec:AddToggle({ Name = "No Jump Cooldown", Default = cfg.nojpcooldownon, Flag = "NoJumpCD", Callback = function(v) setCfg("nojpcooldownon")(v) if v then njc(Player.Character) else clearNoJumpCooldown(Player.Character) end end })
MoveSec:AddToggle({ Name = "Anti Ragdoll", Default = cfg.cons1AntiRagdoll, Flag = "AntiRagdoll", Callback = function(v) setCfg("cons1AntiRagdoll")(v) applyCons1Character(Player.Character) end })
MoveSec:AddToggle({ Name = "Respawn Re-Apply", Default = cfg.cons1AutoRespawnFix, Flag = "RespawnFix", Callback = setCfg("cons1AutoRespawnFix") })
MoveSec:AddToggle({ Name = "FPS Boost", Default = cfg.cons1FpsBoost, Flag = "FpsBoost", Callback = function(v) setCfg("cons1FpsBoost")(v) setFpsBoost(v) end })

-- 3. Automatic Tab
local AutoTab = win:AddTab({ Name = "Automatic", Icon = TAB_ICONS.Automatic, Title = "Automatic" })
local AutoLeft = AutoTab:AddSection({ Name = "Actions", Side = "Left" })
AutoLeft:AddToggle({ Name = "Auto Catch", Default = cfg.autocatchon, Flag = "AutoCatch", Callback = setCfg("autocatchon") })
AutoLeft:AddSlider({ Name = "Auto Catch Radius", Min = 1, Max = 25, Increment = 1, Default = cfg.catchdistance, Flag = "CatchDist", Callback = function(v) setCfg("catchdistance")(math.floor(v + 0.5)) end })
AutoLeft:AddToggle({ Name = "Auto Block", Default = cfg.autoBlock, Flag = "AutoBlock", Callback = setCfg("autoBlock") })
AutoLeft:AddSlider({ Name = "Block Distance", Min = 6, Max = 30, Increment = 1, Default = cfg.blockDistance, Flag = "BlockDist", Callback = function(v) setCfg("blockDistance")(math.floor(v + 0.5)) end })
AutoLeft:AddToggle({ Name = "Auto Rush", Default = cfg.autoRush, Flag = "AutoRush", Callback = setCfg("autoRush") })
AutoLeft:AddSlider({ Name = "Rush Range", Min = 15, Max = 100, Increment = 1, Default = cfg.rushDistance, Flag = "RushDist", Callback = function(v) setCfg("rushDistance")(math.floor(v + 0.5)) end })

local AutoRight = AutoTab:AddSection({ Name = "Vectors, Tackles & Sync", Side = "Right" })
AutoRight:AddToggle({ Name = "Pull Vector", Default = cfg.pullvector, Flag = "PullVec", Callback = setCfg("pullvector") })
AutoRight:AddSlider({ Name = "Pull Speed", Min = 1, Max = 3, Increment = 0.1, Default = cfg.pullvectorpower, Flag = "PullSpd", Callback = setCfg("pullvectorpower") })
AutoRight:AddSlider({ Name = "Pull Radius", Min = 1, Max = 25, Increment = 1, Default = cfg.pullvectordistance, Flag = "PullRad", Callback = function(v) setCfg("pullvectordistance")(math.floor(v + 0.5)) end })
AutoRight:AddToggle({ Name = "Click Tackle", Default = cfg.clicktackleon, Flag = "ClickTackle", Callback = setCfg("clicktackleon") })
AutoRight:AddSlider({ Name = "Click Tackle Range", Min = 1, Max = 15, Increment = 1, Default = cfg.clicktacklerange, Flag = "TackleRange", Callback = function(v) setCfg("clicktacklerange")(math.floor(v + 0.5)) end })
AutoRight:AddToggle({ Name = "Hitbox Sync", Default = cfg.cons1HitboxSync, Flag = "HitboxSync", Callback = setCfg("cons1HitboxSync") })
AutoRight:AddToggle({ Name = "Delete Out Of Bounds", Default = cfg.deleteOOBEnabled, Flag = "DelOOB", Callback = setCfg("deleteOOBEnabled") })

-- 4. Settings Tab
local SetTab = win:AddTab({ Name = "Settings", Icon = TAB_ICONS.Settings, Title = "Settings" })
local SetSec = SetTab:AddSection({ Name = "Lifecycle", Side = "Left" })
SetSec:AddButton({ Name = "Save Config", Callback = saveCfg })
SetSec:AddButton({ Name = "Unload Script", Callback = function() S.Unload() end })

-- =====================
--      MAIN LOOPS
-- =====================

table.insert(S.conns, RunService.Heartbeat:Connect(function(dt)
	if not alive() then return end

	local char = Player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if cfg.speedEnabled and hrp and hum and hum.MoveDirection.Magnitude > 0 then
		hrp.CFrame += hum.MoveDirection * (cfg.speedValue * 8) * dt
	end

	if cfg.cons1HitboxSync and cfg.catchresizeon then
		syncCatchResize(char)
	end

	applyAngleEnhancer(dt)
	applyAutoBlock()
	applyAutoRush(dt)

	if cfg.magson then
		local now = tick()
		if cfg.magsdelay <= 0 or (now - S.lmgg) >= cfg.magsdelay then
			local ball = getfutbal()
			local part = ball and catch(ball)
			if ball and part then
				if cfg.magmode == "CFrame" then
					ball.CFrame = part.CFrame
				elseif type(firetouchinterest) == "function" then
					pcall(firetouchinterest, part, ball, 0)
					task.wait()
					pcall(firetouchinterest, part, ball, 1)
				end
			end
			if cfg.magsdelay > 0 then S.lmgg = now end
		end
	end
end))

table.insert(S.conns, Workspace.ChildAdded:Connect(function(child)
	if alive() and child:IsA("BasePart") and child.Name:lower():match("football") and cfg.magson and cfg.showhitboxon then
		hitboxx(child)
	end
end))

table.insert(S.conns, UserInputService.InputBegan:Connect(function(input, gp)
	if not alive() or gp then return end
	if cfg.clicktackleon and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch) then
		local carrier = findCarrier(cfg.clicktacklerange)
		local hrp = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
		local tHrp = carrier and carrier:FindFirstChild("HumanoidRootPart")
		if hrp and tHrp then hrp.CFrame = tHrp.CFrame end
	end
end))

table.insert(S.conns, task.spawn(function()
	while alive() do
		task.wait(0.02)
		if cfg.autocatchon then
			local ball, dist = findclosestball()
			if ball and dist <= cfg.catchdistance then TriggerTouchEvent() end
		end
	end
end))

table.insert(S.conns, task.spawn(function()
	while alive() do
		task.wait(0.1)
		if cfg.pullvector then
			local hrp = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				for _, ball in ipairs(Workspace:GetChildren()) do
					if ball:IsA("BasePart") and ball.Name:lower():match("football") then
						local delta = ball.Position - hrp.Position
						local dist = delta.Magnitude
						if dist <= cfg.pullvectordistance and dist > 0.01 then
							hrp.AssemblyLinearVelocity = delta.Unit * cfg.pullvectorpower * 25
						end
					end
				end
			end
		end
	end
end))

table.insert(S.conns, task.spawn(function()
	while alive() do
		task.wait(1)
		if cfg.deleteOOBEnabled then
			for _, obj in ipairs(Workspace:GetChildren()) do
				if obj:IsA("BasePart") and obj.Position.Y < -100 then
					pcall(function() obj:Destroy() end)
				end
			end
		end
	end
end))

local function onCharacter(char)
	if not char then return end
	S.aeAngleReady = false
	S.aeBoostedThisJump = false
	syncCatchResize(char)
	syncArmSize(char)
	whenmoving(char)
	applyCons1Character(char)
	if cfg.nojpcooldownon or cfg.cons1AutoRespawnFix then
		if cfg.nojpcooldownon then njc(char) end
	end
end

if Player.Character then onCharacter(Player.Character) end
table.insert(S.conns, Player.CharacterAdded:Connect(onCharacter))

function S.Unload()
	if S.unloaded then return end
	S.unloaded = true
	if G.AkyrisFF3 == S then G.AkyrisFF3 = nil end

	for k, v in pairs(cfg) do
		if type(v) == "boolean" then cfg[k] = false end
	end

	restoreArmSizes()
	setFpsBoost(false)
	removeHitboxes()
	clearBallPaths()
	for char in pairs(S.njcconnections) do clearNoJumpCooldown(char) end

	for _, entry in ipairs(S.conns) do
		if typeof(entry) == "RBXScriptConnection" then
			pcall(function() entry:Disconnect() end)
		elseif type(entry) == "thread" then
			pcall(task.cancel, entry)
		end
	end
	table.clear(S.conns)

	pcall(function() if win and win.Destroy then win:Destroy() end end)
end

if S.gui then
	table.insert(S.conns, S.gui.AncestryChanged:Connect(function(_, parent)
		if parent == nil and G.AkyrisFF3 == S then S.Unload() end
	end))
end

notifyAkyris("Akyris Hub", "FF3 loaded (RightControl toggles UI)", 4)