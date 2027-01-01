local Akyris = (function()
--[[
    ╔══════════════════════════════════════════════════════════════╗
    ║                       AKYRIS HUB UI                          ║
    ║        Private Internal Roblox Luau UI Library               ║
    ║            Exclusively for Akyris Hub (Not Public)           ║
    ╚══════════════════════════════════════════════════════════════╝

    Quick start:

        local Akyris = loadstring(game:HttpGet("<url of this script>"))()

        local Window = Akyris:CreateWindow({
            Name = "My Hub",
            Subtitle = "beta",
            Logo = "rbxassetid://116079773028364", -- optional, this is the default logo
        })

        local Tab = Window:AddTab({ Name = "Main" })
        Tab:AddButton({ Name = "Run", Icon = "save", Callback = function() end })
        Tab:AddToggle({ Name = "Enable", Flag = "myFlag", Callback = function(v) end })

        Window:AddSettingsTab()          -- themes + gradients
        Window:AddDashboardTab()         -- landing panel
        Window:AddChangelogTab()         -- version notes
        Window.Theme:SetTheme("Aurora Prism")
        Window.Theme:SetColorPreset("Aurora Borealis")

    Custom themes and gradients:

        Akyris.RegisterTheme("My Theme", { Accent = Color3.fromRGB(255, 45, 60) }, true)
        Akyris.RegisterColorPreset("My Gradient", {
            Accent = Color3.fromRGB(255, 45, 60),
            AccentSecondary = Color3.fromRGB(255, 92, 60),
            AccentTertiary = Color3.fromRGB(200, 20, 40),
        }, true)
        Akyris.SetDefaultTheme("My Theme")
]]

local __AkyrisModules = {}
local __AkyrisCache = {}

local function __AkyrisRequire(name)
    if __AkyrisCache[name] ~= nil then
        return __AkyrisCache[name]
    end
    local loader = __AkyrisModules[name]
    if not loader then
        error("[Akyris Hub UI] Missing internal module: " .. tostring(name), 2)
    end
    local result = loader(__AkyrisRequire)
    __AkyrisCache[name] = result
    return result
end

-- ── Module: core/Services ─────────────────────────────────────────
__AkyrisModules["core/Services"] = function(require)
    --[[
        Akyris UI — Core Services, Signal, Maid, Instance Builder & Utilities
        Executor-safe, Studio-safe, zero external dependencies.
    ]]

    local Services = {}

    local function safeCloneRef(service)
        if typeof(cloneref) == "function" then
            local ok, cloned = pcall(cloneref, service)
            if ok and cloned then
                return cloned
            end
        end
        return service
    end

    function Services.Get(name)
        local ok, svc = pcall(game.GetService, game, name)
        if ok and svc then
            return safeCloneRef(svc)
        end
        return nil
    end

    Services.Players = Services.Get("Players")
    Services.TweenService = Services.Get("TweenService")
    Services.UserInputService = Services.Get("UserInputService")
    Services.RunService = Services.Get("RunService")
    Services.HttpService = Services.Get("HttpService")
    Services.Lighting = Services.Get("Lighting")
    Services.TextService = Services.Get("TextService")
    Services.GuiService = Services.Get("GuiService")
    Services.CoreGui = Services.Get("CoreGui")
    Services.Stats = Services.Get("Stats")
    Services.ContentProvider = Services.Get("ContentProvider")

    function Services.GetLocalPlayer()
        return Services.Players and Services.Players.LocalPlayer or nil
    end

    function Services.GetGuiParent()
        -- Priority: gethui() -> CoreGui (if accessible) -> PlayerGui
        if typeof(gethui) == "function" then
            local ok, hui = pcall(gethui)
            if ok and hui then
                return hui
            end
        end
        if Services.CoreGui then
            local ok = pcall(function()
                local probe = Instance.new("Folder")
                probe.Name = "_AkyrisProbe"
                probe.Parent = Services.CoreGui
                probe:Destroy()
            end)
            if ok then
                return Services.CoreGui
            end
        end
        local lp = Services.GetLocalPlayer()
        if lp then
            return lp:WaitForChild("PlayerGui", 5) or lp:FindFirstChildOfClass("PlayerGui")
        end
        return nil
    end

    function Services.ProtectGui(gui)
        if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
            pcall(syn.protect_gui, gui)
        elseif typeof(protect_gui) == "function" then
            pcall(protect_gui, gui)
        end
    end

    function Services.IsMobile()
        local uis = Services.UserInputService
        if not uis then
            return false
        end
        return uis.TouchEnabled and not uis.KeyboardEnabled
    end

    function Services.GetViewportSize()
        local cam = workspace and workspace.CurrentCamera
        if cam then
            return cam.ViewportSize
        end
        return Vector2.new(1280, 720)
    end

    function Services.SafeCall(fn, errHandler, ...)
        if type(fn) ~= "function" then
            return true
        end
        local args = { ... }
        local ok, res = xpcall(function()
            return fn(table.unpack(args))
        end, function(err)
            return tostring(err)
        end)
        if not ok then
            warn("[Akyris UI] Callback error: " .. tostring(res))
            if type(errHandler) == "function" then
                pcall(errHandler, res)
            end
        end
        return ok, res
    end

    function Services.SpawnCallback(fn, errHandler, ...)
        if type(fn) ~= "function" then
            return
        end
        local args = { ... }
        task.spawn(function()
            Services.SafeCall(fn, errHandler, table.unpack(args))
        end)
    end

    function Services.CopyToClipboard(text)
        local str = tostring(text or "")
        local copyFn = setclipboard or toclipboard or (typeof(syn) == "table" and syn.write_clipboard)
        if type(copyFn) == "function" then
            local ok = pcall(copyFn, str)
            return ok
        end
        return false
    end

    function Services.RandomName(prefix)
        local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        local out = { prefix or "Akyris_" }
        for i = 1, 10 do
            local idx = math.random(1, #chars)
            out[i + 1] = string.sub(chars, idx, idx)
        end
        return table.concat(out)
    end

    function Services.Round(num, decimals)
        local mult = 10 ^ (decimals or 0)
        return math.floor(num * mult + 0.5) / mult
    end

    function Services.Clamp(val, minVal, maxVal)
        if val < minVal then
            return minVal
        elseif val > maxVal then
            return maxVal
        end
        return val
    end

    function Services.ColorToHex(color)
        local r = math.clamp(math.floor(color.R * 255 + 0.5), 0, 255)
        local g = math.clamp(math.floor(color.G * 255 + 0.5), 0, 255)
        local b = math.clamp(math.floor(color.B * 255 + 0.5), 0, 255)
        return string.format("#%02X%02X%02X", r, g, b)
    end

    function Services.HexToColor(hex)
        if type(hex) ~= "string" then
            return nil
        end
        local clean = hex:gsub("#", ""):gsub("%s+", "")
        if #clean == 3 then
            clean = clean:sub(1, 1):rep(2) .. clean:sub(2, 2):rep(2) .. clean:sub(3, 3):rep(2)
        end
        if #clean ~= 6 or not clean:match("^[0-9a-fA-F]+$") then
            return nil
        end
        local r = tonumber(clean:sub(1, 2), 16)
        local g = tonumber(clean:sub(3, 4), 16)
        local b = tonumber(clean:sub(5, 6), 16)
        return Color3.fromRGB(r, g, b)
    end

    function Services.Trim(s)
        return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    end

    function Services.DeepCopy(tbl)
        if type(tbl) ~= "table" then
            return tbl
        end
        local copy = {}
        for k, v in pairs(tbl) do
            copy[k] = Services.DeepCopy(v)
        end
        return copy
    end

    -- Lightweight Signal class
    local Signal = {}
    Signal.__index = Signal

    function Signal.new()
        return setmetatable({
            _listeners = {},
            _destroyed = false,
        }, Signal)
    end

    function Signal:Connect(fn)
        local listener = {
            fn = fn,
            connected = true,
        }
        table.insert(self._listeners, listener)
        return {
            Connected = true,
            Disconnect = function(conn)
                if not listener.connected then
                    return
                end
                listener.connected = false
                conn.Connected = false
                for i, item in ipairs(self._listeners) do
                    if item == listener then
                        table.remove(self._listeners, i)
                        break
                    end
                end
            end,
        }
    end

    function Signal:Once(fn)
        local conn
        conn = self:Connect(function(...)
            conn:Disconnect()
            fn(...)
        end)
        return conn
    end

    function Signal:Fire(...)
        if self._destroyed then
            return
        end
        local snapshot = table.clone(self._listeners)
        for _, listener in ipairs(snapshot) do
            if listener.connected then
                task.spawn(listener.fn, ...)
            end
        end
    end

    function Signal:Destroy()
        self._destroyed = true
        table.clear(self._listeners)
    end

    Services.Signal = Signal

    -- Maid / Janitor cleanup tracker
    local Maid = {}
    Maid.__index = Maid

    function Maid.new()
        return setmetatable({
            _tasks = {},
        }, Maid)
    end

    function Maid:Give(taskItem)
        table.insert(self._tasks, taskItem)
        return taskItem
    end

    function Maid:Connect(rbxSignal, fn)
        local conn = rbxSignal:Connect(fn)
        self:Give(conn)
        return conn
    end

    function Maid:Clean()
        local tasks = self._tasks
        self._tasks = {}
        for i = #tasks, 1, -1 do
            local item = tasks[i]
            local t = typeof(item)
            if t == "RBXScriptConnection" then
                pcall(function()
                    item:Disconnect()
                end)
            elseif t == "Instance" then
                pcall(function()
                    item:Destroy()
                end)
            elseif type(item) == "function" then
                pcall(item)
            elseif type(item) == "table" then
                if type(item.Disconnect) == "function" then
                    pcall(item.Disconnect, item)
                elseif type(item.Destroy) == "function" then
                    pcall(item.Destroy, item)
                elseif type(item.Clean) == "function" then
                    pcall(item.Clean, item)
                elseif type(item.Cancel) == "function" then
                    pcall(item.Cancel, item)
                end
            end
        end
    end

    Services.Maid = Maid

    -- Declarative UI Instance Builder
    function Services.Create(className, props, children)
        local inst = Instance.new(className)
        local parent = nil
        if type(props) == "table" then
            for k, v in pairs(props) do
                if k == "Parent" then
                    parent = v
                else
                    pcall(function()
                        inst[k] = v
                    end)
                end
            end
        end
        if type(children) == "table" then
            for _, child in ipairs(children) do
                if typeof(child) == "Instance" then
                    child.Parent = inst
                end
            end
        end
        if parent ~= nil then
            inst.Parent = parent
        end
        return inst
    end

    function Services.Corner(radius)
        return Services.Create("UICorner", {
            CornerRadius = UDim.new(0, radius or 8),
        })
    end

    function Services.Padding(top, right, bottom, left)
        if right == nil then
            right, bottom, left = top, top, top
        elseif bottom == nil then
            bottom, left = top, right
        end
        return Services.Create("UIPadding", {
            PaddingTop = UDim.new(0, top or 0),
            PaddingRight = UDim.new(0, right or 0),
            PaddingBottom = UDim.new(0, bottom or 0),
            PaddingLeft = UDim.new(0, left or 0),
        })
    end

    function Services.Stroke(color, thickness, transparency, applyMode)
        return Services.Create("UIStroke", {
            Color = color or Color3.fromRGB(255, 255, 255),
            Thickness = thickness or 1,
            Transparency = transparency or 0.85,
            ApplyStrokeMode = applyMode or Enum.ApplyStrokeMode.Border,
        })
    end

    function Services.ListLayout(padding, direction, hAlign, vAlign, sortOrder)
        return Services.Create("UIListLayout", {
            Padding = UDim.new(0, padding or 6),
            FillDirection = direction or Enum.FillDirection.Vertical,
            HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left,
            VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
            SortOrder = sortOrder or Enum.SortOrder.LayoutOrder,
        })
    end

    return Services
end

-- ── Module: core/Animation ─────────────────────────────────────────
__AkyrisModules["core/Animation"] = function(require)
    --[[
        Akyris UI — Animation & Spring Physics Engine
        Real damped harmonic oscillator springs (zero idle CPU), smooth tweens,
        glass click ripples, and hover sheen micro-interactions.
    ]]

    local Services = require("core/Services")

    local Animation = {}
    local TweenService = Services.TweenService
    local RunService = Services.RunService

    -- Active spring registry driven by a single RenderStepped connection
    local activeSprings = {}
    local springConn = nil
    local springCount = 0

    local function lerpColor(a, b, t)
        return Color3.new(
            a.R + (b.R - a.R) * t,
            a.G + (b.G - a.G) * t,
            a.B + (b.B - a.B) * t
        )
    end

    local function stepScalar(pos, vel, target, stiffness, damping, dt)
        local force = (target - pos) * stiffness
        local accel = force - vel * damping
        vel = vel + accel * dt
        pos = pos + vel * dt
        local settled = math.abs(target - pos) < 0.001 and math.abs(vel) < 0.005
        if settled then
            return target, 0, true
        end
        return pos, vel, false
    end

    local function ensureSpringLoop()
        if springConn or not RunService then
            return
        end
        local event = RunService.RenderStepped or RunService.Heartbeat
        springConn = event:Connect(function(dt)
            dt = math.min(dt or (1 / 60), 0.05)
            for spring in pairs(activeSprings) do
                if spring._destroyed then
                    activeSprings[spring] = nil
                    springCount = math.max(0, springCount - 1)
                else
                    local done = spring:_step(dt)
                    if done then
                        activeSprings[spring] = nil
                        springCount = math.max(0, springCount - 1)
                    end
                end
            end
            if springCount <= 0 and springConn then
                springConn:Disconnect()
                springConn = nil
            end
        end)
    end

    -- Spring class supporting number, UDim2, Vector2, Color3
    local Spring = {}
    Spring.__index = Spring

    function Spring.new(initial, stiffness, damping, onUpdate)
        local self = setmetatable({
            _stiffness = stiffness or 260,
            _damping = damping or 26,
            _onUpdate = onUpdate,
            _destroyed = false,
            _kind = typeof(initial),
        }, Spring)

        if self._kind == "number" then
            self._pos = { initial }
            self._vel = { 0 }
            self._target = { initial }
        elseif self._kind == "Vector2" then
            self._pos = { initial.X, initial.Y }
            self._vel = { 0, 0 }
            self._target = { initial.X, initial.Y }
        elseif self._kind == "UDim2" then
            self._pos = { initial.X.Scale, initial.X.Offset, initial.Y.Scale, initial.Y.Offset }
            self._vel = { 0, 0, 0, 0 }
            self._target = { initial.X.Scale, initial.X.Offset, initial.Y.Scale, initial.Y.Offset }
        elseif self._kind == "Color3" then
            self._pos = { initial.R, initial.G, initial.B }
            self._vel = { 0, 0, 0 }
            self._target = { initial.R, initial.G, initial.B }
        else
            self._pos = { 0 }
            self._vel = { 0 }
            self._target = { 0 }
        end

        return self
    end

    function Spring:_pack()
        local p = self._pos
        if self._kind == "number" then
            return p[1]
        elseif self._kind == "Vector2" then
            return Vector2.new(p[1], p[2])
        elseif self._kind == "UDim2" then
            return UDim2.new(p[1], math.floor(p[2] + 0.5), p[3], math.floor(p[4] + 0.5))
        elseif self._kind == "Color3" then
            return Color3.new(
                math.clamp(p[1], 0, 1),
                math.clamp(p[2], 0, 1),
                math.clamp(p[3], 0, 1)
            )
        end
        return p[1]
    end

    function Spring:_step(dt)
        local allSettled = true
        local substeps = 2
        local sdt = dt / substeps
        for _ = 1, substeps do
            allSettled = true
            for i = 1, #self._pos do
                local np, nv, settled = stepScalar(
                    self._pos[i],
                    self._vel[i],
                    self._target[i],
                    self._stiffness,
                    self._damping,
                    sdt
                )
                self._pos[i] = np
                self._vel[i] = nv
                if not settled then
                    allSettled = false
                end
            end
        end
        if self._onUpdate then
            self._onUpdate(self:_pack())
        end
        return allSettled
    end

    function Spring:SetTarget(target, stiffness, damping)
        if self._destroyed then
            return
        end
        if stiffness then
            self._stiffness = stiffness
        end
        if damping then
            self._damping = damping
        end
        if self._kind == "number" then
            self._target[1] = target
        elseif self._kind == "Vector2" then
            self._target[1], self._target[2] = target.X, target.Y
        elseif self._kind == "UDim2" then
            self._target[1], self._target[2], self._target[3], self._target[4] =
                target.X.Scale, target.X.Offset, target.Y.Scale, target.Y.Offset
        elseif self._kind == "Color3" then
            self._target[1], self._target[2], self._target[3] = target.R, target.G, target.B
        end
        if not activeSprings[self] then
            activeSprings[self] = true
            springCount += 1
            ensureSpringLoop()
        end
    end

    function Spring:Snap(value)
        if self._destroyed then
            return
        end
        if self._kind == "number" then
            self._pos[1], self._target[1], self._vel[1] = value, value, 0
        elseif self._kind == "Vector2" then
            self._pos[1], self._pos[2] = value.X, value.Y
            self._target[1], self._target[2] = value.X, value.Y
            self._vel[1], self._vel[2] = 0, 0
        elseif self._kind == "UDim2" then
            self._pos[1], self._pos[2], self._pos[3], self._pos[4] =
                value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset
            self._target[1], self._target[2], self._target[3], self._target[4] =
                value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset
            self._vel[1], self._vel[2], self._vel[3], self._vel[4] = 0, 0, 0, 0
        elseif self._kind == "Color3" then
            self._pos[1], self._pos[2], self._pos[3] = value.R, value.G, value.B
            self._target[1], self._target[2], self._target[3] = value.R, value.G, value.B
            self._vel[1], self._vel[2], self._vel[3] = 0, 0, 0
        end
        if activeSprings[self] then
            activeSprings[self] = nil
            springCount = math.max(0, springCount - 1)
        end
        if self._onUpdate then
            self._onUpdate(self:_pack())
        end
    end

    function Spring:Impulse(vel)
        if self._destroyed then
            return
        end
        if self._kind == "number" then
            self._vel[1] += vel
        elseif self._kind == "Vector2" then
            self._vel[1] += vel.X
            self._vel[2] += vel.Y
        end
        if not activeSprings[self] then
            activeSprings[self] = true
            springCount += 1
            ensureSpringLoop()
        end
    end

    function Spring:Destroy()
        self._destroyed = true
        if activeSprings[self] then
            activeSprings[self] = nil
            springCount = math.max(0, springCount - 1)
        end
    end

    Animation.Spring = Spring
    Animation.LerpColor = lerpColor

    -- Preset tween curves tuned for silky Akyris motion
    Animation.Presets = {
        Fast = { 0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out },
        Smooth = { 0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out },
        Silky = { 0.36, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out },
        Pop = { 0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out },
        Exit = { 0.20, Enum.EasingStyle.Quart, Enum.EasingDirection.In },
        Linear = { 0.20, Enum.EasingStyle.Linear, Enum.EasingDirection.Out },
    }

    function Animation.Tween(obj, props, durationOrPreset, style, direction)
        if not obj or not TweenService then
            return nil
        end
        local dur, st, dir
        if type(durationOrPreset) == "string" and Animation.Presets[durationOrPreset] then
            local p = Animation.Presets[durationOrPreset]
            dur, st, dir = p[1], p[2], p[3]
        else
            dur = durationOrPreset or 0.22
            st = style or Enum.EasingStyle.Quint
            dir = direction or Enum.EasingDirection.Out
        end
        local info = TweenInfo.new(dur, st, dir)
        local ok, tween = pcall(function()
            return TweenService:Create(obj, info, props)
        end)
        if ok and tween then
            tween:Play()
            return tween
        end
        return nil
    end

    -- Fluid glass ripple originating from the exact click/tap position
    function Animation.Ripple(parent, inputPos, color, transparency)
        if not parent then
            return
        end
        local absPos = parent.AbsolutePosition
        local absSize = parent.AbsoluteSize
        local maxDim = math.max(absSize.X, absSize.Y, 60) * 2.2

        local rx, ry
        if inputPos then
            rx = inputPos.X - absPos.X
            ry = inputPos.Y - absPos.Y
        else
            rx = absSize.X * 0.5
            ry = absSize.Y * 0.5
        end

        local wave = Services.Create("Frame", {
            Name = "_AkyrisRipple",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(rx, ry),
            Size = UDim2.fromOffset(0, 0),
            BackgroundColor3 = color or Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = transparency or 0.80,
            BorderSizePixel = 0,
            ZIndex = (parent.ZIndex or 1) + 4,
            Parent = parent,
        }, {
            Services.Create("UICorner", { CornerRadius = UDim.new(1, 0) }),
        })

        local tween = Animation.Tween(wave, {
            Size = UDim2.fromOffset(maxDim, maxDim),
            BackgroundTransparency = 1,
        }, 0.52, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

        if tween then
            tween.Completed:Once(function()
                wave:Destroy()
            end)
        else
            task.delay(0.55, function()
                wave:Destroy()
            end)
        end
    end

    -- Subtle horizontal shake animation (used on invalid key / validation error)
    function Animation.Shake(guiObject, amplitude, duration)
        if not guiObject then
            return
        end
        amplitude = amplitude or 8
        duration = duration or 0.36
        local orig = guiObject.Position
        task.spawn(function()
            local elapsed = 0
            local conn
            local event = RunService and (RunService.RenderStepped or RunService.Heartbeat)
            if not event then
                return
            end
            conn = event:Connect(function(dt)
                elapsed += dt
                if elapsed >= duration then
                    guiObject.Position = orig
                    conn:Disconnect()
                    return
                end
                local progress = elapsed / duration
                local decay = 1 - progress
                local offsetX = math.sin(progress * math.pi * 6) * amplitude * decay
                guiObject.Position = UDim2.new(orig.X.Scale, orig.X.Offset + offsetX, orig.Y.Scale, orig.Y.Offset)
            end)
        end)
    end

    -- Pulse highlight ring (used when jumping to an element from Command Palette)
    function Animation.PulseHighlight(guiObject, accentColor)
        if not guiObject then
            return
        end
        local stroke = Services.Create("UIStroke", {
            Color = accentColor or Color3.fromRGB(139, 92, 246),
            Thickness = 2,
            Transparency = 0,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            Parent = guiObject,
        })
        local tw = Animation.Tween(stroke, {
            Thickness = 3.5,
            Transparency = 0.1,
        }, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        task.delay(0.32, function()
            if stroke and stroke.Parent then
                local tw2 = Animation.Tween(stroke, {
                    Thickness = 1,
                    Transparency = 1,
                }, 0.75, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
                if tw2 then
                    tw2.Completed:Once(function()
                        stroke:Destroy()
                    end)
                else
                    stroke:Destroy()
                end
            end
        end)
        return tw
    end

    function Animation.StopAll()
        for spring in pairs(activeSprings) do
            spring._destroyed = true
            activeSprings[spring] = nil
        end
        springCount = 0
        if springConn then
            springConn:Disconnect()
            springConn = nil
        end
    end

    return Animation
end

-- ── Module: core/Icons ─────────────────────────────────────────
__AkyrisModules["core/Icons"] = function(require)
    --[[
        Akyris UI — Vector Primitives & Icon Resolver
        Renders razor-sharp, resolution-independent geometric icons with zero asset
        loading delay or moderation risk, while also supporting raw rbxassetid://
        strings and curated Lucide-compatible aliases.
    ]]

    local Services = require("core/Services")

    local Icons = {}

    -- Optional curated Unicode glyphs for crisp minimal iconography alongside geometric builders
    Icons.Glyphs = {
        home = "⌂",
        house = "⌂",
        dashboard = "◈",
        overview = "◈",
        combat = "⚔",
        sword = "⚔",
        target = "◎",
        aim = "◎",
        eye = "◉",
        visuals = "◉",
        esp = "◉",
        player = "☺",
        user = "☺",
        users = "☻",
        shield = "⛨",
        defense = "⛨",
        zap = "⚡",
        bolt = "⚡",
        flash = "⚡",
        power = "⏻",
        world = "◎",
        globe = "◎",
        map = "⬡",
        compass = "✦",
        star = "★",
        spark = "✦",
        sparkles = "✦",
        flame = "▲",
        fire = "▲",
        settings = "⚙",
        gear = "⚙",
        sliders = "≡",
        tune = "≡",
        config = "▤",
        folder = "▤",
        file = "▥",
        save = "▣",
        load = "▦",
        trash = "✕",
        delete = "✕",
        terminal = ">_",
        code = "</>",
        script = "</>",
        bug = "◈",
        info = "i",
        warn = "!",
        warning = "!",
        alert = "!",
        error = "✕",
        check = "✓",
        success = "✓",
        lock = "▣",
        key = "⚿",
        palette = "◐",
        theme = "◐",
        brush = "◐",
        bell = "◈",
        notify = "◈",
        search = "⌕",
        clock = "◷",
        time = "◷",
        layers = "◫",
        box = "□",
        cube = "◩",
        diamond = "◆",
        crown = "♛",
        heart = "♥",
        link = "∞",
        copy = "⧉",
        play = "▶",
        pause = "❚❚",
        refresh = "↻",
        sync = "↻",
        plus = "+",
        minus = "−",
        x = "×",
        close = "×",
        chevron_right = "›",
        chevron_down = "⌄",
        arrow_right = "→",
        misc = "❖",
        other = "❖",
        grid = "⊞",
    }

    -- Pure-geometry icon builders for ultra-crisp chrome & UI symbols
    function Icons.BuildChevron(parent, color, size, direction)
        size = size or 12
        local holder = Services.Create("Frame", {
            Name = "Chevron",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        })
        local thick = math.max(1.5, size * 0.14)
        local arm = size * 0.48
        local arm1 = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(arm, thick),
            Position = UDim2.new(0.5, -arm * 0.28, 0.5, 0),
            Rotation = 45,
            Parent = holder,
        }, { Services.Corner(2) })
        local arm2 = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(arm, thick),
            Position = UDim2.new(0.5, arm * 0.28, 0.5, 0),
            Rotation = -45,
            Parent = holder,
        }, { Services.Corner(2) })
        if direction == "up" then
            holder.Rotation = 180
        elseif direction == "right" then
            holder.Rotation = -90
        elseif direction == "left" then
            holder.Rotation = 90
        end
        return holder, { arm1, arm2 }
    end

    function Icons.BuildCheck(parent, color, size)
        size = size or 12
        local holder = Services.Create("Frame", {
            Name = "Check",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        })
        local thick = math.max(1.6, size * 0.16)
        local a1 = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size * 0.36, thick),
            Position = UDim2.new(0.32, 0, 0.58, 0),
            Rotation = 45,
            Parent = holder,
        }, { Services.Corner(2) })
        local a2 = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size * 0.68, thick),
            Position = UDim2.new(0.62, 0, 0.45, 0),
            Rotation = -48,
            Parent = holder,
        }, { Services.Corner(2) })
        return holder, { a1, a2 }
    end

    function Icons.BuildClose(parent, color, size)
        size = size or 12
        local holder = Services.Create("Frame", {
            Name = "CloseIcon",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        })
        local thick = math.max(1.5, size * 0.14)
        local a1 = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size * 0.85, thick),
            Position = UDim2.fromScale(0.5, 0.5),
            Rotation = 45,
            Parent = holder,
        }, { Services.Corner(2) })
        local a2 = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size * 0.85, thick),
            Position = UDim2.fromScale(0.5, 0.5),
            Rotation = -45,
            Parent = holder,
        }, { Services.Corner(2) })
        return holder, { a1, a2 }
    end

    function Icons.BuildMinimize(parent, color, size)
        size = size or 12
        local bar = Services.Create("Frame", {
            Name = "MinimizeIcon",
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size * 0.78, math.max(1.6, size * 0.15)),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        }, { Services.Corner(2) })
        return bar, { bar }
    end

    function Icons.BuildSearch(parent, color, size)
        size = size or 13
        local holder = Services.Create("Frame", {
            Name = "SearchIcon",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        })
        local ringSize = math.floor(size * 0.68)
        local ring = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(ringSize, ringSize),
            Position = UDim2.fromOffset(0, 0),
            Parent = holder,
        }, {
            Services.Corner(99),
        })
        local stroke = Services.Stroke(color, 1.5, 0)
        stroke.Parent = ring
        local handle = Services.Create("Frame", {
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size * 0.36, 1.6),
            Position = UDim2.fromOffset(size * 0.76, size * 0.76),
            Rotation = 45,
            Parent = holder,
        }, { Services.Corner(2) })
        return holder, ring, stroke, handle
    end

    -- Three-bar (hamburger / dashboard) icon drawn with frames so it never depends on fonts
    function Icons.BuildBars(parent, color, size)
        size = size or 14
        local holder = Services.Create("Frame", {
            Name = "IconBars",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        })
        local width = math.max(6, math.floor(size * 0.92))
        local height = math.max(2, math.floor(size * 0.15))
        local gap = math.max(2, math.floor(size * 0.18))
        for index = 1, 3 do
            Services.Create("Frame", {
                Name = "Bar" .. tostring(index),
                BackgroundColor3 = color or Color3.fromRGB(255, 255, 255),
                BorderSizePixel = 0,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(width, height),
                Position = UDim2.new(0.5, 0, 0.5, (index - 2) * (height + gap), 0),
                Parent = holder,
            })
        end
        return holder
    end

    -- Default Akyris Hub logo asset (topbar, sidebar dock, dashboard hero,
    -- minimized pill, watermark and splash loader).
    -- Single source of truth: change this id to swap the brand logo everywhere,
    -- or pass options.Logo = "rbxassetid://..." / 123456789 to CreateWindow.
    Icons.DefaultLogo = "rbxassetid://116079773028364"

    -- Extra asset ids tried when the default one does not load (same artwork).
    Icons.LogoAltIds = { "96186624697347" }

    -- Transparent copy of the mark. The brand uploads carry a baked-in background, so the
    -- mirror is tried first and the assets stay as fallbacks (see LogoSources).
    Icons.LogoMirror = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/Akryris-ui/logo-akiris.png"
    Icons.LogoPreferMirror = false

    -- Executors that expose writefile/getcustomasset can serve the mark from a local file,
    -- which sidesteps asset permissions and the baked-in background of the uploads.
    function Icons.BuildLocalAsset()
        if Icons._LocalAsset ~= nil then
            return Icons._LocalAsset or nil
        end
        Icons._LocalAsset = false
        local mirror = Icons.LogoMirror
        if type(mirror) ~= "string" or mirror == "" then
            return nil
        end
        if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
            return nil
        end
        local fileName = "AkyrisLogo2.png"
        local fetched = pcall(function()
            if type(isfile) == "function" and isfile(fileName) then
                return
            end
            local body = game:HttpGet(mirror)
            -- A 404 or an HTML error page must never be written as the logo: it would
            -- produce an undecodable asset and the image would stay blank.
            if type(body) ~= "string" or #body < 1000 or body:sub(1, 4) ~= "\137PNG" then
                error("bad image payload")
            end
            writefile(fileName, body)
        end)
        if not fetched then
            return nil
        end
        local ok, asset = pcall(getcustomasset, fileName)
        if ok and type(asset) == "string" then
            Icons._LocalAsset = asset
            return asset
        end
        return nil
    end

    pcall(Icons.BuildLocalAsset)

    local function logoDigits(value)
        return tostring(value or ""):match("(%d+)")
    end

    function Icons.IsBrandLogoId(assetId)
        if assetId == logoDigits(Icons.DefaultLogo) then
            return true
        end
        for _, altId in ipairs(Icons.LogoAltIds or {}) do
            if assetId == logoDigits(altId) then
                return true
            end
        end
        return false
    end

    -- Ordered image sources for a logo spec. A brand id expands to every known upload,
    -- each with the thumbnail service as a second chance, plus the transparent mirror.
    -- Any other id is used as given, so custom logos never fall back to the brand mark.
    function Icons.LogoSources(spec)
        local text = tostring(spec)
        local id = text:match("^rbxassetid://(%d+)") or text:match("^%d+$") or text:match("id=(%d+)")
        if not id then
            return { text }
        end

        local sources = {}
        local ids = { id }
        if Icons.IsBrandLogoId(id) then
            for _, altId in ipairs(Icons.LogoAltIds or {}) do
                local alt = logoDigits(altId)
                if alt and alt ~= id then
                    table.insert(ids, alt)
                end
            end
        end
        for _, assetId in ipairs(ids) do
            table.insert(sources, "rbxassetid://" .. assetId)
            table.insert(sources, "rbxthumb://type=Asset&id=" .. assetId .. "&w=420&h=420")
        end

        -- ImageLabel only accepts rbxassetid/rbxthumb. The PNG mirror is downloaded to a
        -- local file by BuildLocalAsset; handing the http url to Image would leave the
        -- label blank forever, so it is deliberately not part of this list.
        return sources
    end

    -- Builds the logo tile: gradient glow backing + the logo image, or the "A" lettermark
    -- fallback when no asset id is available.
    function Icons.BuildLogo(parent, accent, accent2, size, customLogo, accent3)
        if typeof(accent2) == "number" then
            -- Tolerate the short (parent, accent, size, customLogo) form
            accent, accent2, size, customLogo = accent, nil, accent2, size
        end
        size = size or 22
        accent = accent or Color3.fromRGB(139, 92, 246)
        accent2 = accent2 or accent
        accent3 = accent3 or accent2

        local holder = Services.Create("Frame", {
            Name = "AkyrisLogo",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Parent = parent,
        })

        local glowBg = Services.Create("Frame", {
            Name = "LogoGlow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = accent,
            BackgroundTransparency = 0.78,
            BorderSizePixel = 0,
            ZIndex = 1,
            Parent = holder,
        }, {
            Services.Corner(math.max(4, math.floor(size * 0.28))),
            Services.Create("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, accent),
                    ColorSequenceKeypoint.new(0.5, accent2),
                    ColorSequenceKeypoint.new(1, accent3),
                }),
                Rotation = 45,
            }),
        })

        local logoId = customLogo or Icons.DefaultLogo
        if type(logoId) == "number" or (type(logoId) == "string" and logoId:match("^%d+$")) then
            logoId = "rbxassetid://" .. tostring(logoId)
        end

        if logoId then
            local sources = Icons.LogoSources(logoId)
            local localAsset = Icons._LocalAsset
            local localAssetUsed = false
            if type(localAsset) == "string" and localAsset ~= "" then
                table.insert(sources, 1, localAsset)
                localAssetUsed = true
            end
            local img = Services.Create("ImageLabel", {
                Name = "LogoImage",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Image = sources[1],
                ImageColor3 = Color3.fromRGB(255, 255, 255),
                ImageTransparency = 0,
                ScaleType = Enum.ScaleType.Fit,
                ZIndex = 4,
                Parent = holder,
            }, {
                Services.Corner(math.max(3, math.floor(size * 0.24))),
            })

            -- Visibility never depends on IsLoaded (some executors never report it): the
            -- image is painted as soon as it arrives and IsLoaded only drives fallbacks.
            local sourceIndex = 1
            local loadedConn

            local function sourceReady()
                return not img.Parent or img.IsLoaded == true
            end

            loadedConn = img:GetPropertyChangedSignal("IsLoaded"):Connect(function()
                if sourceReady() and loadedConn then
                    loadedConn:Disconnect()
                end
            end)
            holder.Destroying:Connect(function()
                if loadedConn then
                    loadedConn:Disconnect()
                end
            end)

            task.spawn(function()
                local contentProvider = Services.ContentProvider
                for _ = 1, 30 do
                    if sourceReady() then
                        return
                    end
                    if contentProvider then
                        pcall(contentProvider.PreloadAsync, contentProvider, { img })
                    end
                    if sourceReady() then
                        return
                    end
                    task.wait(0.4)
                    if sourceReady() then
                        return
                    end
                    local lateLocal = Icons._LocalAsset
                    if not localAssetUsed and type(lateLocal) == "string" then
                        localAssetUsed = true
                        table.insert(sources, 1, lateLocal)
                        sourceIndex = 1
                        img.Image = lateLocal
                        print("[Akyris] logo local asset ->", lateLocal)
                        continue
                    end
                    if sourceIndex >= #sources then
                        return
                    end
                    sourceIndex += 1
                    img.Image = sources[sourceIndex]
                    if sourceIndex > 1 then
                        print("[Akyris] logo fallback ->", img.Image)
                    end
                end
            end)

            return holder, glowBg, img
        end

        return holder, glowBg, nil
    end


    -- Icon atlas: sprite sheets of 48x48 cells.
    -- Entries are { assetId, offsetX, offsetY }; rendered through ImageRectOffset/ImageRectSize.
    Icons.Atlas = {
            ["activity"] = { 16898612629, 514, 771 }, ["alert-circle"] = { 16898612629, 869, 0 },
            ["alert-triangle"] = { 16898612629, 771, 98 }, ["arrow-right"] = { 16898612629, 453, 820 },
            ["bell"] = { 16898612819, 820, 257 }, ["blocks"] = { 16898612819, 49, 820 },
            ["box"] = { 16898612819, 771, 196 }, ["bug"] = { 16898612819, 257, 967 },
            ["check"] = { 16898612819, 710, 869 }, ["chevron-down"] = { 16898612819, 196, 918 },
            ["chevron-right"] = { 16898612819, 869, 759 }, ["circle"] = { 16898613044, 771, 355 },
            ["circle-x"] = { 16898613044, 820, 306 }, ["clock"] = { 16898613044, 771, 661 },
            ["cloud"] = { 16898613044, 918, 306 }, ["code"] = { 16898613044, 355, 869 },
            ["compass"] = { 16898613044, 514, 967 }, ["copy"] = { 16898613044, 918, 612 },
            ["cpu"] = { 16898613044, 196, 869 }, ["crosshair"] = { 16898613044, 453, 869 },
            ["crown"] = { 16898613044, 404, 918 }, ["database"] = { 16898613044, 710, 869 },
            ["diamond"] = { 16898613044, 196, 918 }, ["dices"] = { 16898613044, 918, 710 },
            ["download"] = { 16898613044, 820, 906 }, ["eye"] = { 16898613353, 771, 563 },
            ["eye-off"] = { 16898613353, 820, 514 }, ["file"] = { 16898613353, 820, 661 },
            ["flame"] = { 16898613353, 967, 306 }, ["focus"] = { 16898613353, 771, 759 },
            ["folder"] = { 16898613353, 404, 967 }, ["folder-open"] = { 16898613353, 820, 759 },
            ["gamepad-2"] = { 16898613353, 710, 967 }, ["gauge"] = { 16898613353, 771, 955 },
            ["gift"] = { 16898613353, 820, 955 }, ["git-branch"] = { 16898613353, 918, 906 },
            ["globe"] = { 16898613509, 771, 563 }, ["grid-2x2"] = { 16898613509, 771, 98 },
            ["hash"] = { 16898613509, 147, 771 }, ["heart"] = { 16898613509, 661, 771 },
            ["hexagon"] = { 16898613509, 967, 0 }, ["home"] = { 16898613509, 820, 147 },
            ["infinity"] = { 16898613509, 661, 820 }, ["info"] = { 16898613509, 612, 869 },
            ["key-round"] = { 16898613509, 967, 306 }, ["layers"] = { 16898613509, 98, 967 },
            ["layout-dashboard"] = { 16898613509, 967, 355 }, ["list"] = { 16898613509, 869, 808 },
            ["loader-2"] = { 16898613509, 820, 857 }, ["lock"] = { 16898613509, 918, 857 },
            ["log-out"] = { 16898613509, 820, 955 }, ["map"] = { 16898613613, 306, 771 },
            ["maximize-2"] = { 16898613613, 820, 514 }, ["menu"] = { 16898613613, 49, 820 },
            ["minimize-2"] = { 16898613613, 967, 0 }, ["minus"] = { 16898613613, 771, 196 },
            ["moon"] = { 16898613613, 306, 918 }, ["move"] = { 16898613613, 453, 820 },
            ["network"] = { 16898613613, 710, 820 }, ["package"] = { 16898613613, 918, 196 },
            ["paintbrush"] = { 16898613613, 918, 453 }, ["palette"] = { 16898613613, 453, 918 },
            ["panel-left"] = { 16898613613, 967, 453 }, ["pause"] = { 16898613699, 0, 771 },
            ["play"] = { 16898613699, 918, 257 }, ["plus"] = { 16898613699, 257, 918 },
            ["power"] = { 16898613699, 820, 147 }, ["radar"] = { 16898613699, 820, 404 },
            ["redo"] = { 16898613699, 918, 355 }, ["refresh-cw"] = { 16898613699, 404, 869 },
            ["rocket"] = { 16898613699, 918, 147 }, ["save"] = { 16898613699, 918, 453 },
            ["scan-face"] = { 16898613699, 820, 808 }, ["search"] = { 16898613699, 918, 857 },
            ["server"] = { 16898613777, 771, 0 }, ["settings"] = { 16898613777, 771, 257 },
            ["shield"] = { 16898613777, 869, 0 }, ["shuffle"] = { 16898613777, 257, 869 },
            ["sliders"] = { 16898613777, 404, 771 }, ["sparkle"] = { 16898613777, 967, 0 },
            ["sparkles"] = { 16898613777, 918, 49 }, ["square"] = { 16898613777, 869, 710 },
            ["star"] = { 16898613777, 967, 147 }, ["sun"] = { 16898613777, 967, 453 },
            ["sword"] = { 16898613777, 710, 967 }, ["swords"] = { 16898613777, 967, 759 },
            ["target"] = { 16898613869, 514, 771 }, ["terminal"] = { 16898613869, 820, 257 },
            ["timer"] = { 16898613869, 918, 0 }, ["trash-2"] = { 16898613869, 257, 918 },
            ["triangle"] = { 16898613869, 869, 98 }, ["trophy"] = { 16898613869, 820, 147 },
            ["undo"] = { 16898613869, 404, 820 }, ["upload"] = { 16898613869, 612, 869 },
            ["user"] = { 16898613869, 661, 869 }, ["users"] = { 16898613869, 967, 98 },
            ["wand-2"] = { 16898613869, 918, 453 }, ["wifi"] = { 16898613869, 869, 808 },
            ["workflow"] = { 16898613869, 967, 759 }, ["x"] = { 16898613869, 869, 906 },
            ["zap"] = { 16898613869, 918, 906 },
    }

    -- Friendly names used across the components -> atlas entry names
    Icons.IconAliases = {
            activity = "activity", aim = "crosshair", alert = "alert-circle", arrow = "arrow-right",
            bars = "menu", bell = "bell", blocks = "blocks", bolt = "zap",
            box = "box", branch = "git-branch", brush = "paintbrush", bug = "bug",
            check = "check", chevrondown = "chevron-down", chevronright = "chevron-right", circle = "circle",
            clock = "clock", close = "x", cloud = "cloud", code = "code",
            compass = "compass", copy = "copy", cpu = "cpu", cross = "x",
            crosshair = "crosshair", crown = "crown", danger = "circle-x", dashboard = "layout-dashboard",
            database = "database", delete = "trash-2", diamond = "diamond", dice = "dices",
            download = "download", drag = "move", error = "circle-x", eye = "eye",
            eye_off = "eye-off", eyeoff = "eye-off", file = "file", fire = "flame",
            flame = "flame", focus = "focus", folder = "folder", gamepad = "gamepad-2",
            gauge = "gauge", gear = "settings", gift = "gift", globe = "globe",
            grid = "grid-2x2", hash = "hash", heart = "heart", hexagon = "hexagon",
            home = "home", infinity = "infinity", info = "info", key = "key-round",
            layers = "layers", list = "list", load = "folder-open", loader = "loader-2",
            lock = "lock", logout = "log-out", map = "map", maximize = "maximize-2",
            menu = "menu", minimize = "minimize-2", minus = "minus", moon = "moon",
            move = "move", network = "network", open = "folder-open", package = "package",
            palette = "palette", panel = "panel-left", pause = "pause", play = "play",
            plus = "plus", power = "power", radar = "radar", redo = "redo",
            refresh = "refresh-cw", rocket = "rocket", save = "save", scan = "scan-face",
            script = "code", search = "search", server = "server", settings = "settings",
            shield = "shield", shuffle = "shuffle", sidebar = "panel-left", sliders = "sliders",
            sparkle = "sparkle", sparkles = "sparkles", square = "square", star = "star",
            success = "check", sun = "sun", sword = "sword", swords = "swords",
            target = "target", terminal = "terminal", theme = "palette", timer = "timer",
            trash = "trash-2", triangle = "triangle", trophy = "trophy", tune = "sliders",
            undo = "undo", upload = "upload", user = "user", users = "users",
            wand = "wand-2", warn = "alert-triangle", warning = "alert-triangle", wifi = "wifi",
            workflow = "workflow", x = "x", zap = "zap",
    }

    -- Resolves an icon specifier (asset ID, URL, or alias) into a clean UI element inside parent
    function Icons.Render(parent, icon, color, size, zIndex)
        size = size or 16
        if not icon or icon == "" then
            return nil
        end

        local str = tostring(icon)
        local isAsset = str:match("^rbxassetid://") or str:match("^rbxasset://") or str:match("^https?://") or str:match("^%d+$")

        if isAsset then
            local assetId = str:match("^%d+$") and ("rbxassetid://" .. str) or str
            return Services.Create("ImageLabel", {
                Name = "Icon",
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(size, size),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Image = assetId,
                ImageColor3 = color or Color3.fromRGB(255, 255, 255),
                ScaleType = Enum.ScaleType.Fit,
                ZIndex = zIndex or 2,
                Parent = parent,
            })
        end

        local key = string.lower(str):gsub("[%s%-]+", "_")
        local atlasName = Icons.IconAliases[key] or key
        local atlasEntry = Icons.Atlas[atlasName] or Icons.Atlas[(key:gsub("_", "-"))]
        if atlasEntry then
            return Services.Create("ImageLabel", {
                Name = "Icon",
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(size, size),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Image = "rbxassetid://" .. tostring(atlasEntry[1]),
                ImageRectOffset = Vector2.new(atlasEntry[2], atlasEntry[3]),
                ImageRectSize = Vector2.new(48, 48),
                ImageColor3 = color or Color3.fromRGB(255, 255, 255),
                ZIndex = zIndex or 2,
                Parent = parent,
            })
        end

        if key == "search" then
            local holder = Icons.BuildSearch(parent, color, size)
            return holder
        elseif key == "check" or key == "success" then
            local holder = Icons.BuildCheck(parent, color, size)
            return holder
        elseif key == "x" or key == "close" then
            local holder = Icons.BuildClose(parent, color, size)
            return holder
        elseif key == "bars" or key == "menu" or key == "hamburger" or key == "dashboard" then
            return Icons.BuildBars(parent, color, size)
        end

        local glyph = Icons.Glyphs[key] or str
        local fontSize = #glyph > 1 and math.max(10, size - 4) or math.max(12, size - 1)
        return Services.Create("TextLabel", {
            Name = "IconGlyph",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(size + 2, size + 2),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Font = Enum.Font.GothamBold,
            Text = glyph,
            TextSize = fontSize,
            TextColor3 = color or Color3.fromRGB(255, 255, 255),
            TextXAlignment = Enum.TextXAlignment.Center,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = zIndex or 2,
            Parent = parent,
        })
    end

    return Icons
end

-- ── Module: core/Themes ─────────────────────────────────────────
__AkyrisModules["core/Themes"] = function(require)
    --[[
        Akyris Hub UI — Theme Engine (Private / Internal)
        64 handcrafted full theme presets with clean solid accent colors and
        matching tinted surfaces. Live reactive binding updates every element smoothly.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")

    local Themes = {}

    -- Three-stop accent gradient used by buttons, bars, logo tiles and the splash emblem
    function Themes.GradientSequence(theme)
        local a1 = theme.Accent or Color3.fromRGB(139, 92, 246)
        local a2 = theme.AccentSecondary or Color3.fromRGB(56, 189, 248)
        local a3 = theme.AccentTertiary or a2
        return ColorSequence.new({
            ColorSequenceKeypoint.new(0, a1),
            ColorSequenceKeypoint.new(0.5, a2),
            ColorSequenceKeypoint.new(1, a3),
        })
    end

    -- Applies the live accent gradient to an instance and keeps it in sync with the theme
    function Themes.ApplyGradient(instance, themeMgr, rotation)
        if not instance or not themeMgr then
            return nil
        end
        local grad = Services.Create("UIGradient", {
            Color = Themes.GradientSequence(themeMgr.Current),
            Rotation = rotation or 0,
            Parent = instance,
        })
        themeMgr:Listen(function(cur)
            if grad and grad.Parent then
                grad.Color = Themes.GradientSequence(cur)
            end
        end)
        return grad
    end

    local function rgb(r, g, b)
        return Color3.fromRGB(r, g, b)
    end

    local function scaleColor(c, mult, add)
        add = add or 0
        return Color3.new(
            math.clamp(c.R * mult + add, 0, 1),
            math.clamp(c.G * mult + add, 0, 1),
            math.clamp(c.B * mult + add, 0, 1)
        )
    end

    local function makeTheme(name, accent, base, borderTint, isLight)
        local h, s, v = accent:ToHSV()
        local accentHover = Color3.fromHSV(h, math.clamp(s * 0.88, 0, 1), math.clamp(v * 1.12, 0, 1))
        local accentDark = Color3.fromHSV(h, math.clamp(s * 1.05, 0, 1), math.clamp(v * 0.45, 0, 1))
        -- Hue-shifted companions give every preset a usable 3-stop accent gradient
        local accentSecondary = Color3.fromHSV((h + 0.11) % 1, math.clamp(s * 0.92, 0, 1), math.clamp(v * 1.05, 0, 1))
        local accentTertiary = Color3.fromHSV((h + 0.23) % 1, math.clamp(s * 0.90, 0, 1), math.clamp(v * 1.05, 0, 1))

        if isLight then
            return {
                Name = name,
                Accent = accent,
                AccentSecondary = accentSecondary,
                AccentTertiary = accentTertiary,
                AccentHover = accentHover,
                AccentDark = accentDark,

                Background = base,
                Sidebar = scaleColor(base, 0.96),
                Topbar = scaleColor(base, 1.0, 0.025),
                Surface = rgb(255, 255, 255),
                SurfaceElevated = scaleColor(base, 0.98),
                SurfaceHover = scaleColor(base, 0.93),
                Input = scaleColor(base, 0.95),

                Border = borderTint or rgb(15, 23, 42),
                BorderTransparency = 0.88,
                BorderStrongTransparency = 0.78,

                Text = rgb(15, 23, 42),
                TextMuted = rgb(71, 85, 105),
                TextDim = rgb(100, 116, 139),

                Success = rgb(16, 185, 129),
                Warning = rgb(217, 119, 6),
                Danger = rgb(225, 29, 72),
                Info = rgb(37, 99, 235),

                GlassTransparency = 0.05,
                GlowTransparency = 0.88,
            }
        end

        return {
            Name = name,
            Accent = accent,
            AccentSecondary = accentSecondary,
            AccentTertiary = accentTertiary,
            AccentHover = accentHover,
            AccentDark = accentDark,

            Background = base,
            Sidebar = scaleColor(base, 1.0, 0.014),
            Topbar = scaleColor(base, 1.0, 0.020),
            Surface = scaleColor(base, 1.0, 0.036),
            SurfaceElevated = scaleColor(base, 1.0, 0.062),
            SurfaceHover = scaleColor(base, 1.0, 0.092),
            Input = scaleColor(base, 1.0, 0.018),

            Border = borderTint or rgb(255, 255, 255),
            BorderTransparency = 0.90,
            BorderStrongTransparency = 0.76,

            Text = rgb(244, 246, 252),
            TextMuted = rgb(158, 168, 192),
            TextDim = rgb(106, 115, 140),

            Success = rgb(52, 211, 153),
            Warning = rgb(251, 191, 36),
            Danger = rgb(248, 113, 113),
            Info = rgb(96, 165, 250),

            GlassTransparency = 0.08,
            GlowTransparency = 0.82,
        }
    end

    -- 64 handcrafted full theme presets (Original 10 + 54 additional presets), plus the "Red" default
    local _themeDefs = {
        -- Core Originals (10)
        { "Obsidian Glass",   rgb(139, 92, 246),  rgb(10, 11, 16),   rgb(255, 255, 255), false },
        { "Aurora Prism",     rgb(99, 102, 241),  rgb(8, 12, 18),    rgb(165, 243, 252), false },
        { "Cyber Violet",     rgb(217, 70, 239),  rgb(12, 9, 19),    rgb(232, 180, 255), false },
        { "Sunset Vapor",     rgb(251, 113, 133), rgb(15, 10, 16),   rgb(253, 186, 116), false },
        { "Neon Tokyo",       rgb(236, 72, 153),  rgb(9, 8, 17),     rgb(249, 168, 212), false },
        { "Royal Gold",       rgb(251, 191, 36),  rgb(13, 11, 9),    rgb(253, 230, 138), false },
        { "Midnight Ocean",   rgb(56, 189, 248),  rgb(8, 13, 20),    rgb(186, 230, 253), false },
        { "Emerald Frost",    rgb(16, 185, 129),  rgb(9, 14, 13),    rgb(167, 243, 208), false },
        { "Crimson Core",     rgb(244, 63, 94),   rgb(14, 10, 12),   rgb(254, 205, 211), false },
        { "Solar Light",      rgb(99, 102, 241),  rgb(244, 246, 251), rgb(15, 23, 42),   true  },

        -- Violets & Purples (7)
        { "Electric Violet",  rgb(124, 58, 237),  rgb(11, 9, 18),    rgb(196, 181, 253), false },
        { "Amethyst Haze",    rgb(168, 85, 247),  rgb(14, 10, 22),   rgb(216, 180, 254), false },
        { "Royal Purple",     rgb(147, 51, 234),  rgb(13, 8, 20),    rgb(233, 213, 255), false },
        { "Grape Soda",       rgb(162, 28, 175),  rgb(15, 9, 19),    rgb(240, 171, 252), false },
        { "Lavender Mist",    rgb(196, 181, 253), rgb(13, 12, 21),   rgb(221, 214, 254), false },
        { "Phantom Indigo",   rgb(79, 70, 229),   rgb(9, 10, 20),    rgb(165, 180, 252), false },
        { "Midnight Plum",    rgb(107, 33, 168),  rgb(12, 7, 15),    rgb(216, 180, 254), false },

        -- Blues & Cyans (7)
        { "Ice Cyan",         rgb(34, 211, 238),  rgb(7, 13, 18),    rgb(165, 243, 252), false },
        { "Sapphire Glow",    rgb(37, 99, 235),   rgb(8, 11, 22),    rgb(147, 197, 253), false },
        { "Cobalt Wave",      rgb(29, 78, 216),   rgb(7, 10, 20),    rgb(191, 219, 254), false },
        { "Arctic Sky",       rgb(125, 211, 252), rgb(9, 14, 21),    rgb(224, 242, 254), false },
        { "Deep Azure",       rgb(2, 132, 199),   rgb(7, 12, 19),    rgb(186, 230, 253), false },
        { "Frost Glacier",    rgb(103, 232, 249), rgb(9, 15, 20),    rgb(207, 250, 254), false },
        { "Cerulean Pulse",   rgb(14, 165, 233),  rgb(8, 13, 19),    rgb(125, 211, 252), false },

        -- Greens & Emeralds (6)
        { "Jade Matrix",      rgb(5, 150, 105),   rgb(7, 14, 12),    rgb(110, 231, 183), false },
        { "Venom Lime",       rgb(132, 204, 22),  rgb(10, 14, 8),    rgb(217, 249, 157), false },
        { "Forest Glow",      rgb(22, 163, 74),   rgb(8, 14, 10),    rgb(134, 239, 172), false },
        { "Teal Lagoon",      rgb(20, 184, 166),  rgb(7, 14, 15),    rgb(153, 246, 228), false },
        { "Cyber Acid",       rgb(163, 230, 53),  rgb(11, 15, 9),    rgb(217, 249, 157), false },
        { "Seafoam Breeze",   rgb(110, 231, 183), rgb(8, 15, 14),    rgb(167, 243, 208), false },

        -- Golds, Ambers & Oranges (6)
        { "Liquid Gold",      rgb(234, 179, 8),   rgb(14, 12, 8),    rgb(254, 240, 138), false },
        { "Solar Flare",      rgb(249, 115, 22),  rgb(15, 10, 8),    rgb(253, 186, 116), false },
        { "Tangerine Glow",   rgb(251, 146, 60),  rgb(15, 11, 9),    rgb(254, 215, 170), false },
        { "Honey Amber",      rgb(245, 158, 11),  rgb(14, 11, 7),    rgb(253, 230, 138), false },
        { "Molten Copper",    rgb(234, 88, 12),   rgb(16, 10, 8),    rgb(253, 186, 116), false },
        { "Peach Sunset",     rgb(253, 186, 116), rgb(16, 11, 12),   rgb(254, 215, 170), false },

        -- Reds, Roses & Pinks (7)
        { "Ruby Flame",       rgb(225, 29, 72),   rgb(15, 8, 11),    rgb(253, 164, 175), false },
        { "Blood Moon",       rgb(185, 28, 28),   rgb(14, 7, 8),     rgb(252, 165, 165), false },
        { "Sakura Pink",      rgb(244, 114, 182), rgb(15, 10, 14),   rgb(251, 207, 232), false },
        { "Hot Magenta",      rgb(236, 72, 153),  rgb(15, 8, 14),    rgb(249, 168, 212), false },
        { "Coral Blush",      rgb(248, 113, 113), rgb(15, 10, 11),   rgb(254, 202, 202), false },
        { "Flamingo Neon",    rgb(249, 100, 175), rgb(16, 9, 15),    rgb(251, 207, 232), false },
        { "Velvet Rose",      rgb(190, 18, 60),   rgb(14, 7, 10),    rgb(253, 164, 175), false },

        -- Iconic Dev & Aesthetic Palettes (9)
        { "Dracula",          rgb(189, 147, 249), rgb(19, 20, 28),   rgb(248, 248, 242), false },
        { "Tokyo Night",      rgb(122, 162, 247), rgb(14, 15, 24),   rgb(192, 202, 245), false },
        { "Nord Frost",       rgb(136, 192, 208), rgb(18, 22, 29),   rgb(216, 222, 233), false },
        { "Catppuccin Mocha", rgb(203, 166, 247), rgb(17, 17, 27),   rgb(205, 214, 244), false },
        { "Gruvbox Dark",     rgb(250, 189, 47),  rgb(20, 18, 16),   rgb(235, 219, 178), false },
        { "Monokai Pro",      rgb(255, 97, 136),  rgb(19, 17, 19),   rgb(252, 252, 250), false },
        { "Synthwave 84",     rgb(255, 126, 219), rgb(18, 12, 28),   rgb(255, 176, 230), false },
        { "One Dark",         rgb(97, 175, 239),  rgb(18, 20, 25),   rgb(171, 178, 191), false },
        { "Everforest",       rgb(167, 192, 128), rgb(19, 23, 21),   rgb(211, 198, 170), false },

        -- OLED, Stealth & Monochrome (6)
        { "OLED Void",        rgb(255, 255, 255), rgb(4, 4, 6),      rgb(255, 255, 255), false },
        { "Carbon Slate",     rgb(148, 163, 184), rgb(12, 14, 18),   rgb(226, 232, 240), false },
        { "Platinum Frost",   rgb(226, 232, 240), rgb(13, 15, 20),   rgb(248, 250, 252), false },
        { "Obsidian Ember",   rgb(239, 68, 68),   rgb(9, 9, 11),     rgb(252, 165, 165), false },
        { "Phantom Gray",     rgb(161, 161, 170), rgb(11, 11, 13),   rgb(228, 228, 231), false },
        { "Void Eclipse",     rgb(99, 102, 241),  rgb(5, 6, 10),     rgb(165, 180, 252), false },

        -- Bright Light & Pastel Themes (6)
        { "Snow Drift",       rgb(59, 130, 246),  rgb(247, 249, 252), rgb(15, 23, 42),   true  },
        { "Rose Quartz",      rgb(225, 29, 72),   rgb(253, 242, 245), rgb(76, 5, 25),    true  },
        { "Mint Cream",       rgb(16, 185, 129),  rgb(240, 252, 247), rgb(6, 78, 59),    true  },
        { "Cotton Candy",     rgb(219, 39, 119),  rgb(252, 244, 250), rgb(80, 7, 36),    true  },
        { "Sky Pastel",       rgb(2, 132, 199),   rgb(240, 248, 255), rgb(12, 74, 110),  true  },
        { "Pearl Opal",       rgb(124, 58, 237),  rgb(246, 244, 252), rgb(46, 16, 101),  true  },
    }

    Themes.Presets = {}
    Themes.Order = {}
    for _, def in ipairs(_themeDefs) do
        local t = makeTheme(def[1], def[2], def[3], def[4], def[5])
        Themes.Presets[def[1]] = t
        table.insert(Themes.Order, def[1])
    end

    -- 54 handcrafted 3-stop gradient palettes, applied on top of any theme
    local _colorDefs = {
        { "Electric Violet", rgb(139, 92, 246), rgb(56, 189, 248), rgb(236, 72, 153) },
        { "Amethyst Haze", rgb(168, 85, 247), rgb(129, 140, 248), rgb(244, 114, 182) },
        { "Royal Purple", rgb(124, 58, 237), rgb(192, 38, 211), rgb(79, 70, 229) },
        { "Grape Soda", rgb(147, 51, 234), rgb(217, 70, 239), rgb(99, 102, 241) },
        { "Lavender Mist", rgb(196, 181, 253), rgb(165, 180, 252), rgb(249, 168, 212) },
        { "Phantom Indigo", rgb(79, 70, 229), rgb(139, 92, 246), rgb(56, 189, 248) },
        { "Orchid Bloom", rgb(217, 70, 239), rgb(232, 121, 249), rgb(168, 85, 247) },
        { "Midnight Plum", rgb(107, 33, 168), rgb(190, 24, 93), rgb(67, 56, 202) },
        { "Ice Cyan", rgb(34, 211, 238), rgb(56, 189, 248), rgb(129, 140, 248) },
        { "Sapphire Glow", rgb(37, 99, 235), rgb(59, 130, 246), rgb(34, 211, 238) },
        { "Cobalt Wave", rgb(29, 78, 216), rgb(14, 165, 233), rgb(45, 212, 191) },
        { "Arctic Sky", rgb(125, 211, 252), rgb(56, 189, 248), rgb(165, 243, 252) },
        { "Deep Azure", rgb(2, 132, 199), rgb(37, 99, 235), rgb(99, 102, 241) },
        { "Electric Blue", rgb(59, 130, 246), rgb(96, 165, 250), rgb(168, 85, 247) },
        { "Frost Glacier", rgb(103, 232, 249), rgb(147, 197, 253), rgb(196, 181, 253) },
        { "Cerulean Pulse", rgb(14, 165, 233), rgb(6, 182, 212), rgb(52, 211, 153) },
        { "Emerald Mint", rgb(16, 185, 129), rgb(45, 212, 191), rgb(56, 189, 248) },
        { "Jade Matrix", rgb(5, 150, 105), rgb(16, 185, 129), rgb(132, 204, 22) },
        { "Venom Lime", rgb(132, 204, 22), rgb(74, 222, 128), rgb(34, 211, 238) },
        { "Forest Glow", rgb(22, 163, 74), rgb(16, 185, 129), rgb(20, 184, 166) },
        { "Teal Lagoon", rgb(20, 184, 166), rgb(6, 182, 212), rgb(59, 130, 246) },
        { "Cyber Acid", rgb(163, 230, 53), rgb(52, 211, 153), rgb(45, 212, 191) },
        { "Seafoam Breeze", rgb(110, 231, 183), rgb(94, 234, 212), rgb(125, 211, 252) },
        { "Liquid Gold", rgb(251, 191, 36), rgb(245, 158, 11), rgb(253, 224, 71) },
        { "Solar Flare", rgb(249, 115, 22), rgb(251, 191, 36), rgb(239, 68, 68) },
        { "Tangerine Glow", rgb(251, 146, 60), rgb(249, 115, 22), rgb(244, 63, 94) },
        { "Honey Amber", rgb(245, 158, 11), rgb(251, 146, 60), rgb(253, 230, 138) },
        { "Molten Copper", rgb(234, 88, 12), rgb(217, 119, 6), rgb(225, 29, 72) },
        { "Peach Sunset", rgb(253, 186, 116), rgb(251, 113, 133), rgb(196, 181, 253) },
        { "Sunburst", rgb(250, 204, 21), rgb(251, 146, 60), rgb(244, 114, 182) },
        { "Crimson Pulse", rgb(244, 63, 94), rgb(251, 113, 133), rgb(192, 38, 211) },
        { "Ruby Flame", rgb(225, 29, 72), rgb(239, 68, 68), rgb(249, 115, 22) },
        { "Blood Moon", rgb(185, 28, 28), rgb(225, 29, 72), rgb(147, 51, 234) },
        { "Sakura Pink", rgb(244, 114, 182), rgb(251, 207, 232), rgb(196, 181, 253) },
        { "Hot Magenta", rgb(236, 72, 153), rgb(217, 70, 239), rgb(139, 92, 246) },
        { "Coral Blush", rgb(251, 113, 133), rgb(253, 164, 175), rgb(251, 146, 60) },
        { "Flamingo Neon", rgb(249, 100, 175), rgb(244, 63, 94), rgb(251, 191, 36) },
        { "Velvet Rose", rgb(190, 18, 60), rgb(236, 72, 153), rgb(126, 34, 206) },
        { "Aurora Borealis", rgb(52, 211, 153), rgb(34, 211, 238), rgb(139, 92, 246) },
        { "Miami Vice", rgb(244, 114, 182), rgb(34, 211, 238), rgb(129, 140, 248) },
        { "Hyperdrive", rgb(236, 72, 153), rgb(99, 102, 241), rgb(34, 211, 238) },
        { "Plasma Beam", rgb(168, 85, 247), rgb(236, 72, 153), rgb(251, 146, 60) },
        { "Cyberpunk", rgb(250, 204, 21), rgb(236, 72, 153), rgb(6, 182, 212) },
        { "Ultraviolet", rgb(109, 40, 217), rgb(217, 70, 239), rgb(34, 211, 238) },
        { "Platinum Frost", rgb(226, 232, 240), rgb(148, 163, 184), rgb(248, 250, 252) },
        { "Pearl Opal", rgb(241, 245, 249), rgb(196, 181, 253), rgb(165, 243, 252) },
        { "Cotton Candy", rgb(249, 168, 212), rgb(196, 181, 253), rgb(125, 211, 252) },
        { "Mint Cream", rgb(167, 243, 208), rgb(153, 246, 228), rgb(224, 242, 254) },
        { "Starlight Silver", rgb(203, 213, 225), rgb(165, 180, 252), rgb(241, 245, 249) },
        { "Void Eclipse", rgb(99, 102, 241), rgb(71, 85, 105), rgb(14, 165, 233) },
        { "Obsidian Ember", rgb(239, 68, 68), rgb(245, 158, 11), rgb(82, 82, 91) },
        { "Toxic Rain", rgb(163, 230, 53), rgb(16, 185, 129), rgb(168, 85, 247) },
        { "Dragon Fire", rgb(220, 38, 38), rgb(249, 115, 22), rgb(250, 204, 21) },
        { "Prism Rainbow", rgb(244, 63, 94), rgb(52, 211, 153), rgb(99, 102, 241) },
    }

    Themes.ColorPresets = {}
    Themes.ColorOrder = {}
    for _, def in ipairs(_colorDefs) do
        local name, c1, c2, c3 = def[1], def[2], def[3], def[4]
        Themes.ColorPresets[name] = { Name = name, Accent = c1, AccentSecondary = c2, AccentTertiary = c3 }
        table.insert(Themes.ColorOrder, name)
    end

    -- Default look: fully red shell (dark warm base + red accent + red 3-stop gradient)
    Themes.Presets["Red"] = {
        Name = "Red",
        Accent = rgb(255, 45, 60),
        AccentSecondary = rgb(255, 92, 60),
        AccentTertiary = rgb(200, 20, 40),
        AccentHover = rgb(255, 90, 100),
        AccentDark = rgb(120, 10, 25),

        Background = rgb(12, 6, 8),
        Sidebar = rgb(18, 8, 11),
        Topbar = rgb(20, 9, 12),
        Surface = rgb(26, 12, 16),
        SurfaceElevated = rgb(34, 16, 21),
        SurfaceHover = rgb(46, 22, 29),
        Input = rgb(18, 8, 11),

        Border = rgb(255, 120, 130),
        BorderTransparency = 0.90,
        BorderStrongTransparency = 0.76,

        Text = rgb(255, 244, 246),
        TextMuted = rgb(196, 150, 158),
        TextDim = rgb(140, 100, 108),

        Success = rgb(52, 211, 153),
        Warning = rgb(251, 191, 36),
        Danger = rgb(248, 113, 113),
        Info = rgb(96, 165, 250),

        GlassTransparency = 0.08,
        GlowTransparency = 0.81,
    }
    table.insert(Themes.Order, 1, "Red")

    Themes.ColorPresets["Red Gradient"] = {
        Name = "Red Gradient",
        Accent = rgb(255, 45, 60),
        AccentSecondary = rgb(255, 92, 60),
        AccentTertiary = rgb(200, 20, 40),
    }
    table.insert(Themes.ColorOrder, 1, "Red Gradient")

    function Themes.CreateManager(initialTheme)
        local manager = {
            Current = {},
            Name = "Obsidian Glass",
            _bindings = {},
            _listeners = {},
            OnChanged = Services.Signal.new(),
        }

        local base = Themes.Presets[initialTheme] or Themes.Presets["Obsidian Glass"]
        if type(initialTheme) == "table" then
            base = initialTheme
            manager.Name = initialTheme.Name or "Custom"
        else
            manager.Name = base.Name
        end

        for k, v in pairs(base) do
            manager.Current[k] = v
        end

        -- Bind an instance property to a theme token key (updates live!)
        function manager:Bind(instance, prop, tokenKey, transformFn)
            if not instance then
                return instance
            end
            local value = self.Current[tokenKey]
            if transformFn then
                value = transformFn(value, self.Current)
            end
            pcall(function()
                instance[prop] = value
            end)
            table.insert(self._bindings, {
                instance = instance,
                prop = prop,
                tokenKey = tokenKey,
                transform = transformFn,
            })
            return instance
        end

        -- Register a custom callback triggered whenever theme or accent changes
        function manager:Listen(fn)
            table.insert(self._listeners, fn)
            pcall(fn, self.Current)
            return fn
        end

        function manager:Apply(animate)
            local dead = {}
            for i, b in ipairs(self._bindings) do
                if not b.instance or not b.instance.Parent then
                    local ok = pcall(function()
                        return b.instance.ClassName
                    end)
                    if not ok then
                        table.insert(dead, i)
                    end
                end
            end
            for i = #dead, 1, -1 do
                table.remove(self._bindings, dead[i])
            end

            for _, b in ipairs(self._bindings) do
                local val = self.Current[b.tokenKey]
                if b.transform then
                    val = b.transform(val, self.Current)
                end
                if val ~= nil then
                    if animate and (typeof(val) == "Color3" or typeof(val) == "number") then
                        Animation.Tween(b.instance, { [b.prop] = val }, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
                    else
                        pcall(function()
                            b.instance[b.prop] = val
                        end)
                    end
                end
            end

            for _, fn in ipairs(self._listeners) do
                task.spawn(pcall, fn, self.Current)
            end
            self.OnChanged:Fire(self.Current, self.Name)
        end

        function manager:SetTheme(themeOrName, animate)
            local preset
            if type(themeOrName) == "string" then
                preset = Themes.Presets[themeOrName]
                if not preset then
                    return false
                end
                self.Name = preset.Name
            elseif type(themeOrName) == "table" then
                preset = themeOrName
                self.Name = themeOrName.Name or "Custom"
            else
                return false
            end

            local fallback = Themes.Presets["Obsidian Glass"]
            for k, v in pairs(fallback) do
                self.Current[k] = preset[k] ~= nil and preset[k] or v
            end
            self:Apply(animate ~= false)
            return true
        end

        function manager:SetAccent(color, secondary, tertiary)
            if typeof(color) ~= "Color3" then
                return
            end
            self.Current.Accent = color
            local h, s, v = color:ToHSV()
            self.Current.AccentHover = Color3.fromHSV(h, math.clamp(s * 0.88, 0, 1), math.clamp(v * 1.12, 0, 1))
            self.Current.AccentDark = Color3.fromHSV(h, math.clamp(s * 1.05, 0, 1), math.clamp(v * 0.45, 0, 1))
            if typeof(secondary) == "Color3" then
                self.Current.AccentSecondary = secondary
            else
                self.Current.AccentSecondary =
                    Color3.fromHSV((h + 0.11) % 1, math.clamp(s * 0.92, 0, 1), math.clamp(v * 1.05, 0, 1))
            end
            if typeof(tertiary) == "Color3" then
                self.Current.AccentTertiary = tertiary
            else
                self.Current.AccentTertiary =
                    Color3.fromHSV((h + 0.23) % 1, math.clamp(s * 0.90, 0, 1), math.clamp(v * 1.05, 0, 1))
            end
            self:Apply(true)
        end

        -- Applies one of Themes.ColorPresets (3-stop gradient) as the live accent
        function manager:SetColorPreset(nameOrTbl)
            local preset = type(nameOrTbl) == "string" and Themes.ColorPresets[nameOrTbl] or nameOrTbl
            if type(preset) ~= "table" or typeof(preset.Accent) ~= "Color3" then
                return false
            end
            self:SetAccent(preset.Accent, preset.AccentSecondary, preset.AccentTertiary)
            return true
        end

        function manager:SetTransparency(value)
            self.Current.GlassTransparency = Services.Clamp(tonumber(value) or 0.08, 0, 0.45)
            self:Apply(false)
        end

        function manager:Destroy()
            table.clear(self._bindings)
            table.clear(self._listeners)
            self.OnChanged:Destroy()
        end

        return manager
    end

    return Themes
end

-- ── Module: features/DragResize ─────────────────────────────────────────
__AkyrisModules["features/DragResize"] = function(require)
    --[[
        Akyris UI — Smooth Damped Drag & Resize Controller
        Supports Mouse & Touch, optional viewport clamping, and spring-smoothed motion.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")

    local DragResize = {}
    local UIS = Services.UserInputService

    local function isPointerDown(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end

    local function isPointerMove(input)
        return input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
    end

    function DragResize.MakeDraggable(frame, handle, options, maid)
        options = options or {}
        handle = handle or frame
        local clampToScreen = options.Clamp ~= false
        local smooth = options.Smooth ~= false
        local onDragStart = options.OnDragStart
        local onDragEnd = options.OnDragEnd

        local dragging = false
        local dragInput = nil
        local dragStart = nil
        local startOffset = nil
        local posSpring = nil

        local function getCurrentCenterOffset()
            return Vector2.new(frame.Position.X.Offset, frame.Position.Y.Offset)
        end

        if smooth then
            posSpring = Animation.Spring.new(getCurrentCenterOffset(), 420, 34, function(v)
                frame.Position = UDim2.new(frame.Position.X.Scale, math.floor(v.X + 0.5), frame.Position.Y.Scale, math.floor(v.Y + 0.5))
            end)
            if maid then
                maid:Give(posSpring)
            end
        end

        local function clampOffset(targetX, targetY)
            if not clampToScreen then
                return targetX, targetY
            end
            local vp = Services.GetViewportSize()
            local size = frame.AbsoluteSize
            local anchor = frame.AnchorPoint
            local scaleX = frame.Position.X.Scale * vp.X
            local scaleY = frame.Position.Y.Scale * vp.Y

            local pad = 12
            local minLeft = pad
            local maxLeft = math.max(pad, vp.X - size.X - pad)
            local minTop = pad
            local maxTop = math.max(pad, vp.Y - size.Y - pad)

            local worldLeft = scaleX + targetX - size.X * anchor.X
            local worldTop = scaleY + targetY - size.Y * anchor.Y

            worldLeft = Services.Clamp(worldLeft, minLeft, maxLeft)
            worldTop = Services.Clamp(worldTop, minTop, maxTop)

            return worldLeft - scaleX + size.X * anchor.X, worldTop - scaleY + size.Y * anchor.Y
        end

        local c1 = handle.InputBegan:Connect(function(input)
            if isPointerDown(input) then
                if options.CanDrag and not options.CanDrag() then
                    return
                end
                dragging = true
                dragInput = input
                dragStart = input.Position
                startOffset = getCurrentCenterOffset()
                if posSpring then
                    posSpring:Snap(startOffset)
                end
                if onDragStart then
                    onDragStart()
                end
            end
        end)

        local c2 = UIS.InputChanged:Connect(function(input)
            if not dragging or not isPointerMove(input) then
                return
            end
            if dragInput and input.UserInputType == Enum.UserInputType.Touch and input ~= dragInput then
                return
            end
            local delta = input.Position - dragStart
            local nx, ny = clampOffset(startOffset.X + delta.X, startOffset.Y + delta.Y)
            if posSpring then
                posSpring:SetTarget(Vector2.new(nx, ny))
            else
                frame.Position = UDim2.new(frame.Position.X.Scale, nx, frame.Position.Y.Scale, ny)
            end
        end)

        local c3 = UIS.InputEnded:Connect(function(input)
            if dragging and (input == dragInput or isPointerDown(input)) then
                dragging = false
                dragInput = nil
                if onDragEnd then
                    onDragEnd()
                end
            end
        end)

        if maid then
            maid:Give(c1)
            maid:Give(c2)
            maid:Give(c3)
        end

        return {
            SetPosition = function(pos, instant)
                if posSpring then
                    if instant then
                        frame.Position = pos
                        posSpring:Snap(Vector2.new(pos.X.Offset, pos.Y.Offset))
                    else
                        frame.Position = UDim2.new(pos.X.Scale, frame.Position.X.Offset, pos.Y.Scale, frame.Position.Y.Offset)
                        posSpring:SetTarget(Vector2.new(pos.X.Offset, pos.Y.Offset))
                    end
                else
                    frame.Position = pos
                end
            end,
            Destroy = function()
                c1:Disconnect()
                c2:Disconnect()
                c3:Disconnect()
                if posSpring then
                    posSpring:Destroy()
                end
            end,
        }
    end

    function DragResize.MakeResizable(frame, handle, options, maid)
        options = options or {}
        local minSize = options.MinSize or Vector2.new(520, 360)
        local maxSize = options.MaxSize or Vector2.new(1120, 760)
        local onResize = options.OnResize

        local resizing = false
        local startPos = nil
        local startSize = nil
        local dragInput = nil

        local sizeSpring = Animation.Spring.new(Vector2.new(frame.Size.X.Offset, frame.Size.Y.Offset), 440, 36, function(v)
            frame.Size = UDim2.fromOffset(math.floor(v.X + 0.5), math.floor(v.Y + 0.5))
            if onResize then
                onResize(v)
            end
        end)
        if maid then
            maid:Give(sizeSpring)
        end

        local c1 = handle.InputBegan:Connect(function(input)
            if isPointerDown(input) then
                resizing = true
                dragInput = input
                startPos = input.Position
                startSize = Vector2.new(frame.AbsoluteSize.X, frame.AbsoluteSize.Y)
                sizeSpring:Snap(startSize)
            end
        end)

        local c2 = UIS.InputChanged:Connect(function(input)
            if not resizing or not isPointerMove(input) then
                return
            end
            if dragInput and input.UserInputType == Enum.UserInputType.Touch and input ~= dragInput then
                return
            end
            local vp = Services.GetViewportSize()
            local delta = input.Position - startPos
            local effMaxX = math.min(maxSize.X, vp.X - 32)
            local effMaxY = math.min(maxSize.Y, vp.Y - 32)
            local nw = Services.Clamp(startSize.X + delta.X, minSize.X, math.max(minSize.X, effMaxX))
            local nh = Services.Clamp(startSize.Y + delta.Y, minSize.Y, math.max(minSize.Y, effMaxY))
            sizeSpring:SetTarget(Vector2.new(nw, nh))
        end)

        local c3 = UIS.InputEnded:Connect(function(input)
            if resizing and (input == dragInput or isPointerDown(input)) then
                resizing = false
                dragInput = nil
            end
        end)

        if maid then
            maid:Give(c1)
            maid:Give(c2)
            maid:Give(c3)
        end

        return {
            SnapSize = function(w, h)
                sizeSpring:Snap(Vector2.new(w, h))
            end,
            SetSize = function(w, h)
                sizeSpring:SetTarget(Vector2.new(w, h))
            end,
        }
    end

    return DragResize
end

-- ── Module: features/Config ─────────────────────────────────────────
__AkyrisModules["features/Config"] = function(require)
    --[[
        Akyris Hub UI — Config Manager (Private / Internal)
        JSON serialization & import/export for all flag types (bool, number, string,
        array, Color3, RGBA table, EnumItem/KeyCode). Safe filesystem wrapper with
        automatic in-memory fallback when running in Studio or sandboxed executors.
    ]]

    local Services = require("core/Services")

    local Config = {}
    Config.__index = Config

    local function hasFS()
        return type(writefile) == "function"
            and type(readfile) == "function"
            and type(isfile) == "function"
    end

    local function ensureFolder(path)
        if type(isfolder) ~= "function" or type(makefolder) ~= "function" then
            return false
        end
        local ok, exists = pcall(isfolder, path)
        if not ok or not exists then
            pcall(makefolder, path)
        end
        return true
    end

    local function encodeValue(val)
        local t = typeof(val)
        if t == "Color3" then
            return {
                __type = "Color3",
                r = Services.Round(val.R, 4),
                g = Services.Round(val.G, 4),
                b = Services.Round(val.B, 4),
            }
        elseif t == "EnumItem" then
            return {
                __type = "EnumItem",
                enumType = tostring(val.EnumType),
                name = val.Name,
            }
        elseif t == "table" then
            if val.__type == "Color3A" then
                local col = val.color
                if typeof(col) == "Color3" then
                    return {
                        __type = "Color3A",
                        r = Services.Round(col.R, 4),
                        g = Services.Round(col.G, 4),
                        b = Services.Round(col.B, 4),
                        a = Services.Round(Services.Clamp(tonumber(val.alpha) or 1, 0, 1), 4),
                    }
                end
                return val
            elseif val.__type then
                return val
            end
            local out = {}
            for k, v in pairs(val) do
                out[tostring(k)] = encodeValue(v)
            end
            return out
        elseif t == "boolean" or t == "number" or t == "string" then
            return val
        end
        return nil
    end

    local function decodeValue(val)
        if type(val) ~= "table" then
            return val
        end
        if val.__type == "Color3" then
            return Color3.new(val.r or 1, val.g or 1, val.b or 1)
        elseif val.__type == "Color3A" then
            return {
                __type = "Color3A",
                color = Color3.new(val.r or 1, val.g or 1, val.b or 1),
                alpha = Services.Clamp(tonumber(val.a) or 1, 0, 1),
            }
        elseif val.__type == "EnumItem" then
            if val.enumType == "KeyCode" and Enum.KeyCode[val.name] then
                return Enum.KeyCode[val.name]
            elseif val.enumType == "UserInputType" and Enum.UserInputType[val.name] then
                return Enum.UserInputType[val.name]
            end
            return val.name
        end
        local out = {}
        for k, v in pairs(val) do
            out[k] = decodeValue(v)
        end
        return out
    end

    function Config.new(folderName, extension)
        local self = setmetatable({
            Folder = folderName or "AkyrisHub/configs",
            Extension = extension or ".json",
            FileSystemAvailable = hasFS(),
            _memoryStore = {},
            _registry = {}, -- flag -> { Get = fn, Set = fn, Type = str }
        }, Config)

        if self.FileSystemAvailable then
            local parts = self.Folder:split("/")
            local acc = ""
            for _, part in ipairs(parts) do
                if part ~= "" then
                    acc = acc == "" and part or (acc .. "/" .. part)
                    ensureFolder(acc)
                end
            end
        end

        return self
    end

    function Config:Register(flag, entry)
        if type(flag) ~= "string" or flag == "" then
            return
        end
        if entry and entry.Default == nil and type(entry.Get) == "function" then
            local ok, def = pcall(entry.Get)
            if ok then
                entry.Default = def
            end
        end
        self._registry[flag] = entry
    end

    function Config:ResetToDefaults(silent)
        local count = 0
        for flag, entry in pairs(self._registry) do
            -- Skip internal UI theme flags unless user wants full reset
            if entry and entry.Default ~= nil and type(entry.Set) == "function" and not tostring(flag):match("^_Akyris") then
                local ok = pcall(entry.Set, entry.Default, silent == true)
                if ok then
                    count += 1
                end
            end
        end
        return true, count
    end

    function Config:Unregister(flag)
        self._registry[flag] = nil
    end

    function Config:_filePath(name)
        local safe = tostring(name or "default"):gsub("[^%w%-%_ ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if safe == "" then
            safe = "default"
        end
        return self.Folder .. "/" .. safe .. self.Extension, safe
    end

    function Config:_autoLoadPath()
        return self.Folder .. "/_autoload.txt"
    end

    function Config:Serialize()
        local payload = {
            __meta = {
                library = "Akyris Hub UI",
                version = "1.0",
                savedAt = os.time and os.time() or 0,
            },
            flags = {},
        }
        for flag, entry in pairs(self._registry) do
            if entry and type(entry.Get) == "function" then
                local ok, val = pcall(entry.Get)
                if ok and val ~= nil then
                    payload.flags[flag] = encodeValue(val)
                end
            end
        end
        local HttpService = Services.HttpService
        if HttpService then
            local ok, json = pcall(HttpService.JSONEncode, HttpService, payload)
            if ok then
                return json
            end
        end
        return "{}"
    end

    function Config:Deserialize(json)
        local HttpService = Services.HttpService
        if not HttpService or type(json) ~= "string" then
            return false, "Invalid JSON payload"
        end
        local ok, decoded = pcall(HttpService.JSONDecode, HttpService, json)
        if not ok or type(decoded) ~= "table" then
            return false, "Failed to parse JSON config"
        end
        local flags = decoded.flags or decoded
        local applied = 0
        for flag, rawVal in pairs(flags) do
            local entry = self._registry[flag]
            if entry and type(entry.Set) == "function" then
                local val = decodeValue(rawVal)
                local setOk = pcall(entry.Set, val, true)
                if setOk then
                    applied += 1
                end
            end
        end
        return true, applied
    end

    function Config:Save(name)
        local path, safeName = self:_filePath(name)
        local json = self:Serialize()
        self._memoryStore[safeName] = json
        if self.FileSystemAvailable then
            local ok, err = pcall(writefile, path, json)
            if not ok then
                return false, tostring(err)
            end
        end
        return true, safeName
    end

    function Config:Load(name)
        local path, safeName = self:_filePath(name)
        local json = nil
        if self.FileSystemAvailable then
            local ok, exists = pcall(isfile, path)
            if ok and exists then
                local readOk, content = pcall(readfile, path)
                if readOk and type(content) == "string" then
                    json = content
                end
            end
        end
        if not json then
            json = self._memoryStore[safeName]
        end
        if not json then
            return false, "Config '" .. safeName .. "' not found"
        end
        return self:Deserialize(json)
    end

    function Config:Delete(name)
        local path, safeName = self:_filePath(name)
        self._memoryStore[safeName] = nil
        if self.FileSystemAvailable and type(delfile) == "function" then
            local ok, exists = pcall(isfile, path)
            if ok and exists then
                local delOk, err = pcall(delfile, path)
                if not delOk then
                    return false, tostring(err)
                end
            end
        end
        if self:GetAutoLoad() == safeName then
            self:ClearAutoLoad()
        end
        return true, safeName
    end

    function Config:List()
        local names = {}
        local seen = {}
        if self.FileSystemAvailable and type(listfiles) == "function" then
            local ok, files = pcall(listfiles, self.Folder)
            if ok and type(files) == "table" then
                for _, f in ipairs(files) do
                    local base = tostring(f):match("([^/\\]+)$") or tostring(f)
                    if base:sub(-#self.Extension) == self.Extension then
                        local clean = base:sub(1, -#self.Extension - 1)
                        if clean ~= "" and not seen[clean] then
                            seen[clean] = true
                            table.insert(names, clean)
                        end
                    end
                end
            end
        end
        for k in pairs(self._memoryStore) do
            if not seen[k] then
                seen[k] = true
                table.insert(names, k)
            end
        end
        table.sort(names)
        return names
    end

    function Config:SetAutoLoad(name)
        local _, safeName = self:_filePath(name)
        self._autoLoadMem = safeName
        if self.FileSystemAvailable then
            pcall(writefile, self:_autoLoadPath(), safeName)
        end
        return true, safeName
    end

    function Config:GetAutoLoad()
        if self.FileSystemAvailable then
            local path = self:_autoLoadPath()
            local ok, exists = pcall(isfile, path)
            if ok and exists then
                local readOk, content = pcall(readfile, path)
                if readOk and type(content) == "string" then
                    local trimmed = Services.Trim(content)
                    if trimmed ~= "" then
                        return trimmed
                    end
                end
            end
        end
        return self._autoLoadMem
    end

    function Config:ClearAutoLoad()
        self._autoLoadMem = nil
        if self.FileSystemAvailable and type(delfile) == "function" then
            local path = self:_autoLoadPath()
            local ok, exists = pcall(isfile, path)
            if ok and exists then
                pcall(delfile, path)
            end
        end
    end

    function Config:ExportToClipboard()
        local json = self:Serialize()
        local ok = Services.CopyToClipboard(json)
        return ok, json
    end

    function Config:Import(jsonString)
        if type(jsonString) ~= "string" or Services.Trim(jsonString) == "" then
            return false, "Empty JSON string"
        end
        return self:Deserialize(jsonString)
    end

    function Config:ImportFromClipboard()
        local readClip = getclipboard or readclipboard or (typeof(syn) == "table" and syn.read_clipboard)
        if type(readClip) ~= "function" then
            return false, "Clipboard read API unavailable in this environment"
        end
        local ok, content = pcall(readClip)
        if not ok or type(content) ~= "string" then
            return false, "Failed to read clipboard"
        end
        return self:Import(content)
    end

    return Config
end

-- ── Module: features/Notify ─────────────────────────────────────────
__AkyrisModules["features/Notify"] = function(require)
    --[[
        Akyris UI — Toast Notification Engine
        Spring-animated glassmorphic notifications with severity accents, progress
        bars, click-to-dismiss, optional action button, and max-stack pruning.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")

    local Notify = {}

    local TYPE_META = {
        info = { Token = "Info", Icon = "info", Label = "INFO" },
        success = { Token = "Success", Icon = "check", Label = "SUCCESS" },
        warning = { Token = "Warning", Icon = "warning", Label = "WARNING" },
        warn = { Token = "Warning", Icon = "warning", Label = "WARNING" },
        error = { Token = "Danger", Icon = "error", Label = "ERROR" },
        danger = { Token = "Danger", Icon = "error", Label = "ERROR" },
    }

    function Notify.CreateManager(screenGui, themeManager, maid)
        local mgr = {
            _active = {},
            _maxStack = 5,
        }

        local container = Services.Create("Frame", {
            Name = "AkyrisNotifications",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -20, 1, -20),
            Size = UDim2.new(0, 324, 1, -40),
            ZIndex = 900,
            Parent = screenGui,
        }, {
            Services.Create("UIListLayout", {
                Padding = UDim.new(0, 10),
                FillDirection = Enum.FillDirection.Vertical,
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                VerticalAlignment = Enum.VerticalAlignment.Bottom,
                SortOrder = Enum.SortOrder.LayoutOrder,
            }),
        })

        if maid then
            maid:Give(container)
        end

        local counter = 0

        function mgr:Push(options)
            if type(options) == "string" then
                options = { Content = options }
            end
            options = options or {}

            local title = options.Title or "Akyris Hub"
            local content = options.Content or options.Description or options.Message or ""
            local duration = tonumber(options.Duration) or 4.2
            local nType = string.lower(tostring(options.Type or "info"))
            local meta = TYPE_META[nType] or TYPE_META.info
            local theme = themeManager.Current
            local accentColor = options.Color or theme[meta.Token] or theme.Accent

            counter += 1

            -- Prune oldest notification if stack limit exceeded
            if #self._active >= self._maxStack then
                local oldest = self._active[1]
                if oldest and oldest.Dismiss then
                    oldest.Dismiss()
                end
            end

            local slot = Services.Create("Frame", {
                Name = "ToastSlot_" .. counter,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = counter,
                ClipsDescendants = false,
                ZIndex = 901,
                Parent = container,
            })

            local hasAction = type(options.Action) == "table" and type(options.Action.Callback) == "function"

            local card = Services.Create("Frame", {
                Name = "Card",
                AnchorPoint = Vector2.new(0, 0),
                Position = UDim2.fromOffset(360, 0), -- starts offscreen right for spring slide-in
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = theme.SurfaceElevated,
                BackgroundTransparency = 0.06,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                ZIndex = 902,
                Parent = slot,
            }, {
                Services.Corner(12),
            })

            local stroke = Services.Stroke(theme.Border, 1, 0.84)
            stroke.Parent = card

            -- Soft top-down sheen so the glass reads as a raised surface
            Services.Create("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 220, 235)),
                }),
                Rotation = 90,
                Parent = card,
            })

            -- Colored left accent bar
            Services.Create("Frame", {
                Name = "AccentBar",
                BackgroundColor3 = accentColor,
                BorderSizePixel = 0,
                Size = UDim2.new(0, 3, 1, -18),
                Position = UDim2.fromOffset(0, 9),
                ZIndex = 904,
                Parent = card,
            }, {
                Services.Corner(4),
            })

            -- Main content area
            local body = Services.Create("Frame", {
                Name = "Body",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                ZIndex = 903,
                Parent = card,
            }, {
                Services.Padding(12, 12, 14, 14),
                Services.ListLayout(10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top),
            })

            -- Icon badge
            local iconBox = Services.Create("Frame", {
                Name = "IconBox",
                BackgroundColor3 = accentColor,
                BackgroundTransparency = 0.84,
                Size = UDim2.fromOffset(30, 30),
                LayoutOrder = 1,
                ZIndex = 904,
                Parent = body,
            }, {
                Services.Corner(8),
            })
            Services.Stroke(accentColor, 1, 0.65).Parent = iconBox
            Icons.Render(iconBox, options.Icon or meta.Icon, accentColor, 14, 905)

            -- Text column
            local textCol = Services.Create("Frame", {
                Name = "TextCol",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -66, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 2,
                ZIndex = 904,
                Parent = body,
            }, {
                Services.ListLayout(3, Enum.FillDirection.Vertical),
            })

            Services.Create("TextLabel", {
                Name = "Title",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                Font = Enum.Font.GothamBold,
                Text = tostring(title),
                TextSize = 13,
                TextColor3 = theme.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                LayoutOrder = 1,
                ZIndex = 904,
                Parent = textCol,
            })

            if content ~= "" then
                Services.Create("TextLabel", {
                    Name = "Content",
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Font = Enum.Font.Gotham,
                    Text = tostring(content),
                    TextSize = 12,
                    TextColor3 = theme.TextMuted,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextWrapped = true,
                    RichText = true,
                    LayoutOrder = 2,
                    ZIndex = 904,
                    Parent = textCol,
                })
            end

            local dismissed = false
            local record = {}

            local function dismiss()
                if dismissed then
                    return
                end
                dismissed = true
                for i, item in ipairs(self._active) do
                    if item == record then
                        table.remove(self._active, i)
                        break
                    end
                end
                Animation.Tween(card, {
                    Position = UDim2.fromOffset(370, 0),
                    BackgroundTransparency = 1,
                }, 0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
                Animation.Tween(stroke, { Transparency = 1 }, 0.2)
                task.delay(0.26, function()
                    if slot and slot.Parent then
                        slot:Destroy()
                    end
                end)
            end

            record.Dismiss = dismiss
            table.insert(self._active, record)

            if hasAction then
                local actionBtn = Services.Create("TextButton", {
                    Name = "ActionBtn",
                    BackgroundColor3 = accentColor,
                    BackgroundTransparency = 0.82,
                    Size = UDim2.fromOffset(0, 24),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Font = Enum.Font.GothamSemibold,
                    Text = tostring(options.Action.Text or "Action"),
                    TextSize = 11,
                    TextColor3 = accentColor,
                    AutoButtonColor = false,
                    LayoutOrder = 3,
                    ZIndex = 905,
                    Parent = textCol,
                }, {
                    Services.Corner(6),
                    Services.Padding(0, 10, 0, 10),
                })
                Services.Stroke(accentColor, 1, 0.55).Parent = actionBtn
                actionBtn.MouseButton1Click:Connect(function()
                    Services.SpawnCallback(options.Action.Callback)
                    dismiss()
                end)
            end

            -- Close button
            local closeBtn = Services.Create("TextButton", {
                Name = "CloseBtn",
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(22, 22),
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = 3,
                ZIndex = 905,
                Parent = body,
            })
            Icons.BuildClose(closeBtn, theme.TextDim, 10)
            closeBtn.MouseButton1Click:Connect(dismiss)

            -- Bottom countdown progress bar
            local progressTrack = Services.Create("Frame", {
                Name = "ProgressTrack",
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.fromScale(0, 1),
                Size = UDim2.new(1, 0, 0, 2),
                BackgroundColor3 = theme.Border,
                BackgroundTransparency = 0.92,
                BorderSizePixel = 0,
                ZIndex = 904,
                Parent = card,
            })
            local progressFill = Services.Create("Frame", {
                Name = "Fill",
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = accentColor,
                BorderSizePixel = 0,
                ZIndex = 905,
                Parent = progressTrack,
            })

            -- Spring slide-in
            local slideSpring = Animation.Spring.new(360, 280, 26, function(x)
                if card and card.Parent and not dismissed then
                    card.Position = UDim2.fromOffset(math.floor(x + 0.5), 0)
                end
            end)
            slideSpring:SetTarget(0)

            -- Allow clicking card to dismiss smoothly
            local clickArea = Services.Create("TextButton", {
                Name = "DismissOverlay",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Text = "",
                ZIndex = 902,
                Parent = card,
            })
            clickArea.MouseButton1Click:Connect(dismiss)

            -- Start countdown
            if duration > 0 then
                Animation.Tween(progressFill, {
                    Size = UDim2.fromScale(0, 1),
                }, duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
                task.delay(duration, dismiss)
            else
                progressTrack.Visible = false
            end

            return record
        end

        function mgr:ClearAll()
            local snapshot = table.clone(self._active)
            for _, item in ipairs(snapshot) do
                if item.Dismiss then
                    item.Dismiss()
                end
            end
        end

        return mgr
    end

    return Notify
end

-- ── Module: features/KeySystem ─────────────────────────────────────────
__AkyrisModules["features/KeySystem"] = function(require)
    --[[
        Akyris Hub UI — Key System Gate Modal (Private / Internal)
        Sleek glassmorphic authentication card shown before the main window.
        Supports static key list, custom verification callback (e.g. HTTP API),
        remember-key persistence, attempt counter, shake feedback, and Get Key button.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")
    local Themes = require("core/Themes")

    local KeySystem = {}

    function KeySystem.ClearSavedKey(fileName)
        local path = "AkyrisHub/" .. tostring(fileName or "AkyrisHubKey"):gsub("[^%w%-%_]", "") .. ".key"
        if type(delfile) == "function" and type(isfile) == "function" then
            local ok, exists = pcall(isfile, path)
            if ok and exists then
                pcall(delfile, path)
                return true
            end
        end
        return false
    end

    function KeySystem.Prompt(screenGui, themeManager, options, notifyMgr)
        options = options or {}
        local theme = themeManager.Current
        local keys = options.Keys or options.Key or {}
        if type(keys) == "string" then
            keys = { keys }
        end
        local saveKey = options.SaveKey ~= false
        local fileName = options.FileName or "AkyrisHubKey"
        local maxAttempts = tonumber(options.MaxAttempts) or 5
        local verifyFn = options.Verify -- optional function(inputKey) -> bool, msg
        local keyLink = options.KeyLink or options.GetKeyUrl

        local storagePath = "AkyrisHub/" .. tostring(fileName):gsub("[^%w%-%_]", "") .. ".key"

        local function checkKey(candidate)
            local trimmed = Services.Trim(candidate)
            if trimmed == "" then
                return false, "Please enter a valid key."
            end
            if type(verifyFn) == "function" then
                local ok, valid, msg = pcall(verifyFn, trimmed)
                if not ok then
                    return false, "Verification error: " .. tostring(valid)
                end
                return valid == true, msg or (valid and "Key accepted!" or "Invalid key.")
            end
            for _, k in ipairs(keys) do
                if tostring(k) == trimmed then
                    return true, "Key verified!"
                end
            end
            return false, "Invalid key. Try again."
        end

        -- Check cached key first
        if saveKey and type(isfile) == "function" and type(readfile) == "function" then
            local ok, exists = pcall(isfile, storagePath)
            if ok and exists then
                local rOk, saved = pcall(readfile, storagePath)
                if rOk and type(saved) == "string" then
                    local valid = checkKey(saved)
                    if valid then
                        return true
                    end
                end
            end
        end

        -- Full-screen dimmed backdrop
        local overlay = Services.Create("Frame", {
            Name = "AkyrisKeySystem",
            BackgroundColor3 = Color3.fromRGB(4, 5, 10),
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 950,
            Parent = screenGui,
        })
        Animation.Tween(overlay, { BackgroundTransparency = 0.42 }, "Smooth")

        local card = Services.Create("Frame", {
            Name = "KeyCard",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(400, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = theme.Background,
            BackgroundTransparency = 0.04,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 951,
            Parent = overlay,
        }, {
            Services.Corner(16),
        })

        local cardScale = Services.Create("UIScale", { Scale = 0.90, Parent = card })
        Services.Stroke(theme.Border, 1, 0.84).Parent = card

        -- Gradient top accent strip
        Services.Create("Frame", {
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 3),
            ZIndex = 953,
            Parent = card,
        }, {
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(theme),
            }),
        })

        local inner = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 952,
            Parent = card,
        }, {
            Services.Padding(24, 24, 22, 24),
            Services.ListLayout(14, Enum.FillDirection.Vertical),
        })

        -- Header
        local header = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 42),
            LayoutOrder = 1,
            ZIndex = 952,
            Parent = inner,
        }, {
            Services.ListLayout(12, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        local logoWrap = Services.Create("Frame", {
            BackgroundColor3 = theme.SurfaceElevated,
            Size = UDim2.fromOffset(38, 38),
            ZIndex = 953,
            Parent = header,
        }, {
            Services.Corner(10),
        })
        Services.Stroke(theme.Accent, 1, 0.58).Parent = logoWrap
        Icons.BuildLogo(logoWrap, theme.Accent, theme.AccentSecondary, 30, options.Logo, theme.AccentTertiary)

        local titleCol = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -52, 0, 38),
            ZIndex = 953,
            Parent = header,
        }, {
            Services.ListLayout(2, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 20),
            Font = Enum.Font.GothamBold,
            Text = options.Title or "Akyris Key System",
            TextSize = 17,
            TextColor3 = theme.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 953,
            Parent = titleCol,
        })

        Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 14),
            Font = Enum.Font.Gotham,
            Text = options.Subtitle or "Enter your access key to continue",
            TextSize = 12,
            TextColor3 = theme.TextMuted,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 953,
            Parent = titleCol,
        })

        if options.Note and options.Note ~= "" then
            local noteBox = Services.Create("Frame", {
                BackgroundColor3 = theme.Surface,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 2,
                ZIndex = 952,
                Parent = inner,
            }, {
                Services.Corner(10),
                Services.Padding(10, 12, 10, 12),
            })
            Services.Stroke(theme.Border, 1, 0.92).Parent = noteBox
            Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Font = Enum.Font.Gotham,
                Text = tostring(options.Note),
                TextSize = 12,
                TextColor3 = theme.TextMuted,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 953,
                Parent = noteBox,
            })
        end

        -- Input box
        local inputWrap = Services.Create("Frame", {
            BackgroundColor3 = theme.Input,
            Size = UDim2.new(1, 0, 0, 42),
            LayoutOrder = 3,
            ZIndex = 952,
            Parent = inner,
        }, {
            Services.Corner(10),
            Services.Padding(0, 12, 0, 12),
        })
        local inputStroke = Services.Stroke(theme.Border, 1, 0.84)
        inputStroke.Parent = inputWrap

        local keyBox = Services.Create("TextBox", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Font = Enum.Font.GothamMedium,
            PlaceholderText = options.Placeholder or "Paste your key here...",
            PlaceholderColor3 = theme.TextDim,
            Text = "",
            TextSize = 13,
            TextColor3 = theme.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false,
            ZIndex = 953,
            Parent = inputWrap,
        })

        keyBox.Focused:Connect(function()
            Animation.Tween(inputStroke, { Color = theme.Accent, Transparency = 0.25 }, "Fast")
        end)
        keyBox.FocusLost:Connect(function()
            Animation.Tween(inputStroke, { Color = theme.Border, Transparency = 0.84 }, "Fast")
        end)

        local statusLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            Font = Enum.Font.GothamMedium,
            Text = "",
            TextSize = 12,
            TextColor3 = theme.Danger,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = false,
            LayoutOrder = 4,
            ZIndex = 953,
            Parent = inner,
        })

        local btnRow = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 38),
            LayoutOrder = 5,
            ZIndex = 952,
            Parent = inner,
        }, {
            Services.ListLayout(10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        local hasLink = keyLink and keyLink ~= ""
        local verifyBtn = Services.Create("TextButton", {
            BackgroundColor3 = theme.Accent,
            Size = hasLink and UDim2.new(0.62, -5, 1, 0) or UDim2.fromScale(1, 1),
            Font = Enum.Font.GothamBold,
            Text = "Verify Key",
            TextSize = 13,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            AutoButtonColor = false,
            ClipsDescendants = true,
            ZIndex = 953,
            Parent = btnRow,
        }, {
            Services.Corner(10),
        })

        if hasLink then
            local getKeyBtn = Services.Create("TextButton", {
                BackgroundColor3 = theme.SurfaceElevated,
                Size = UDim2.new(0.38, -5, 1, 0),
                Font = Enum.Font.GothamSemibold,
                Text = "Get Key",
                TextSize = 13,
                TextColor3 = theme.Text,
                AutoButtonColor = false,
                ClipsDescendants = true,
                ZIndex = 953,
                Parent = btnRow,
            }, {
                Services.Corner(10),
            })
            Services.Stroke(theme.Border, 1, 0.86).Parent = getKeyBtn
            getKeyBtn.MouseButton1Click:Connect(function()
                local copied = Services.CopyToClipboard(keyLink)
                statusLabel.Visible = true
                statusLabel.TextColor3 = theme.Info
                statusLabel.Text = copied and "Key link copied to clipboard!" or ("Link: " .. tostring(keyLink))
                if notifyMgr then
                    notifyMgr:Push({
                        Title = "Key Link",
                        Content = copied and "Copied key link to clipboard." or tostring(keyLink),
                        Type = "info",
                        Duration = 3,
                    })
                end
            end)
        end

        -- Pop open card
        local popSpring = Animation.Spring.new(0.90, 300, 22, function(s)
            cardScale.Scale = s
        end)
        popSpring:SetTarget(1)

        -- Blocking coroutine result
        local done = false
        local authorized = false
        local attempts = 0

        local function finish(success)
            if done then
                return
            end
            done = true
            authorized = success
            Animation.Tween(cardScale, { Scale = 0.92 }, 0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
            Animation.Tween(overlay, { BackgroundTransparency = 1 }, 0.24)
            Animation.Tween(card, { BackgroundTransparency = 1 }, 0.22)
            task.wait(0.26)
            popSpring:Destroy()
            if overlay and overlay.Parent then
                overlay:Destroy()
            end
        end

        local function submit()
            local candidate = keyBox.Text
            verifyBtn.Text = "Verifying..."
            local ok, msg = checkKey(candidate)
            if ok then
                statusLabel.Visible = true
                statusLabel.TextColor3 = theme.Success
                statusLabel.Text = msg or "Access granted!"
                verifyBtn.Text = "Verified ✓"
                Animation.Tween(verifyBtn, { BackgroundColor3 = theme.Success }, "Fast")
                if saveKey and type(writefile) == "function" then
                    if type(isfolder) == "function" and type(makefolder) == "function" then
                        pcall(function()
                            if not isfolder("AkyrisHub") then
                                makefolder("AkyrisHub")
                            end
                        end)
                    end
                    pcall(writefile, storagePath, Services.Trim(candidate))
                end
                task.delay(0.38, function()
                    finish(true)
                end)
            else
                attempts += 1
                verifyBtn.Text = "Verify Key"
                statusLabel.Visible = true
                statusLabel.TextColor3 = theme.Danger
                local remaining = maxAttempts - attempts
                statusLabel.Text = string.format("%s (%d attempt%s left)", tostring(msg), math.max(0, remaining), remaining == 1 and "" or "s")
                Animation.Shake(card, 9, 0.36)
                Animation.Tween(inputStroke, { Color = theme.Danger, Transparency = 0.1 }, "Fast")
                if attempts >= maxAttempts then
                    task.delay(0.6, function()
                        finish(false)
                    end)
                end
            end
        end

        verifyBtn.MouseButton1Click:Connect(function()
            Animation.Ripple(verifyBtn, nil, Color3.fromRGB(255, 255, 255), 0.72)
            submit()
        end)
        keyBox.FocusLost:Connect(function(enterPressed)
            if enterPressed then
                submit()
            end
        end)

        -- Wait until resolved (yields safely in Roblox Lua)
        while not done do
            task.wait(0.05)
        end

        return authorized
    end

    return KeySystem
end

-- ── Module: features/Tooltip ─────────────────────────────────────────
__AkyrisModules["features/Tooltip"] = function(require)
    --[[
        Akyris Hub UI — Floating Hover Tooltip System (Private / Internal)
        Singleton glass tooltip pill that follows the pointer with a soft hover
        delay and viewport clamping.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")

    local Tooltip = {}
    local UIS = Services.UserInputService

    function Tooltip.CreateManager(screenGui, themeMgr, maid)
        local mgr = {}

        local card = Services.Create("Frame", {
            Name = "AkyrisTooltip",
            BackgroundColor3 = themeMgr.Current.SurfaceElevated,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(0, 0),
            AutomaticSize = Enum.AutomaticSize.XY,
            Visible = false,
            ZIndex = 980,
            Parent = screenGui,
        }, {
            Services.Corner(8),
            Services.Padding(6, 10, 6, 10),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")

        local stroke = Services.Stroke(themeMgr.Current.Border, 1, 1)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local label = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 0),
            AutomaticSize = Enum.AutomaticSize.XY,
            Font = Enum.Font.GothamMedium,
            Text = "",
            TextSize = 11,
            TextColor3 = themeMgr.Current.Text,
            TextTransparency = 1,
            TextWrapped = true,
            RichText = true,
            ZIndex = 981,
            Parent = card,
        })
        themeMgr:Bind(label, "TextColor3", "Text")

        local maxSize = Services.Create("UISizeConstraint", {
            MaxSize = Vector2.new(240, 120),
            Parent = card,
        })
        _ = maxSize

        local activeOwner = nil
        local hoverToken = 0

        local function positionAt(pos)
            local vp = Services.GetViewportSize()
            local w = card.AbsoluteSize.X
            local h = card.AbsoluteSize.Y
            local x = pos.X + 14
            local y = pos.Y + 14
            if x + w + 12 > vp.X then
                x = math.max(12, pos.X - w - 12)
            end
            if y + h + 12 > vp.Y then
                y = math.max(12, pos.Y - h - 12)
            end
            card.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
        end

        if UIS and UIS.InputChanged then
            maid:Connect(UIS.InputChanged, function(input)
                if activeOwner and input.UserInputType == Enum.UserInputType.MouseMovement and card.Visible then
                    positionAt(input.Position)
                end
            end)
        end

        function mgr:Show(owner, text)
            if not text or text == "" then
                return
            end
            hoverToken += 1
            local myToken = hoverToken
            activeOwner = owner
            task.delay(0.28, function()
                if activeOwner == owner and hoverToken == myToken and card and card.Parent then
                    label.Text = tostring(text)
                    card.Visible = true
                    if UIS and UIS.GetMouseLocation then
                        local ok, mp = pcall(function() return UIS:GetMouseLocation() end)
                        if ok and mp then
                            positionAt(mp)
                        end
                    end
                    Animation.Tween(card, { BackgroundTransparency = 0.06 }, 0.16)
                    Animation.Tween(stroke, { Transparency = themeMgr.Current.BorderStrongTransparency }, 0.16)
                    Animation.Tween(label, { TextTransparency = 0 }, 0.16)
                end
            end)
        end

        function mgr:Hide(owner)
            if owner and activeOwner ~= owner then
                return
            end
            hoverToken += 1
            activeOwner = nil
            if card and card.Parent then
                Animation.Tween(card, { BackgroundTransparency = 1 }, 0.12)
                Animation.Tween(stroke, { Transparency = 1 }, 0.12)
                Animation.Tween(label, { TextTransparency = 1 }, 0.12)
                task.delay(0.13, function()
                    if not activeOwner and card and card.Parent then
                        card.Visible = false
                    end
                end)
            end
        end

        function mgr:Attach(guiObject, textOrFn)
            if not guiObject or not textOrFn then
                return
            end
            guiObject.MouseEnter:Connect(function()
                local txt = type(textOrFn) == "function" and textOrFn() or textOrFn
                self:Show(guiObject, txt)
            end)
            guiObject.MouseLeave:Connect(function()
                self:Hide(guiObject)
            end)
        end

        if maid then
            maid:Give(card)
        end

        return mgr
    end

    return Tooltip
end

-- ── Module: features/KeybindHUD ─────────────────────────────────────────
__AkyrisModules["features/KeybindHUD"] = function(require)
    --[[
        Akyris Hub UI — Active Keybinds HUD Overlay (Private / Internal)
        Sleek draggable floating glass panel displaying every active Toggle/Hold
        keybind in real time.
    ]]

    local Services = require("core/Services")
    local Icons = require("core/Icons")
    local DragResize = require("features/DragResize")

    local KeybindHUD = {}

    function KeybindHUD.CreateManager(screenGui, themeMgr, maid, initialVisible)
        local mgr = {
            _entries = {}, -- id -> { Name, Key, Mode, Active, Row }
            _visible = initialVisible == true,
        }

        local panel = Services.Create("Frame", {
            Name = "AkyrisKeybindHUD",
            Position = UDim2.fromOffset(20, 148),
            Size = UDim2.fromOffset(210, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = themeMgr.Current.Background,
            BackgroundTransparency = 0.12,
            BorderSizePixel = 0,
            Visible = mgr._visible,
            ZIndex = 740,
            Parent = screenGui,
        }, {
            Services.Corner(12),
        })
        themeMgr:Bind(panel, "BackgroundColor3", "Background")

        local stroke = Services.Stroke(themeMgr.Current.Border, 1, 0.84)
        stroke.Parent = panel
        themeMgr:Bind(stroke, "Color", "Border")

        local header = Services.Create("Frame", {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = themeMgr.Current.Topbar,
            BackgroundTransparency = 0.3,
            BorderSizePixel = 0,
            ZIndex = 741,
            Parent = panel,
        }, {
            Services.Corner(12),
            Services.Padding(0, 10, 0, 10),
            Services.ListLayout(7, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })
        themeMgr:Bind(header, "BackgroundColor3", "Topbar")

        local icoWrap = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(14, 14),
            LayoutOrder = 1,
            ZIndex = 742,
            Parent = header,
        })
        Icons.BuildLogo(icoWrap, themeMgr.Current.Accent, themeMgr.Current.AccentSecondary, 16, nil, themeMgr.Current.AccentTertiary)

        local hTitle = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -24, 1, 0),
            Font = Enum.Font.GothamBold,
            Text = "Keybinds",
            TextSize = 12,
            TextColor3 = themeMgr.Current.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            LayoutOrder = 2,
            ZIndex = 742,
            Parent = header,
        })
        themeMgr:Bind(hTitle, "TextColor3", "Text")

        local list = Services.Create("Frame", {
            Name = "Rows",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 32),
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 741,
            Parent = panel,
        }, {
            Services.Padding(4, 10, 10, 10),
            Services.ListLayout(5, Enum.FillDirection.Vertical),
        })

        local emptyLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 18),
            Font = Enum.Font.Gotham,
            Text = "No active keybinds",
            TextSize = 11,
            TextColor3 = themeMgr.Current.TextDim,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = true,
            ZIndex = 742,
            Parent = list,
        })
        themeMgr:Bind(emptyLabel, "TextColor3", "TextDim")

        DragResize.MakeDraggable(panel, header, { Clamp = true, Smooth = true }, maid)
        if maid then
            maid:Give(panel)
        end

        local function formatKey(k)
            if typeof(k) == "EnumItem" then
                if k == Enum.KeyCode.None then
                    return "—"
                end
                return k.Name
                    :gsub("RightControl", "RCtrl")
                    :gsub("LeftControl", "LCtrl")
                    :gsub("RightShift", "RShift")
                    :gsub("LeftShift", "LShift")
                    :gsub("MouseButton", "MB")
            end
            return tostring(k or "—")
        end

        local function refreshVisibility()
            local anyActive = false
            for _, entry in pairs(mgr._entries) do
                if entry.Active and entry.Key ~= Enum.KeyCode.None then
                    anyActive = true
                    break
                end
            end
            emptyLabel.Visible = not anyActive
        end

        function mgr:Register(id, name, key, mode, active)
            if self._entries[id] then
                self:Update(id, key, active, name)
                return
            end

            local row = Services.Create("Frame", {
                Name = "KB_" .. tostring(id),
                BackgroundColor3 = themeMgr.Current.Surface,
                BackgroundTransparency = 0.25,
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 24),
                Visible = active == true and key ~= Enum.KeyCode.None,
                ZIndex = 742,
                Parent = list,
            }, {
                Services.Corner(6),
                Services.Padding(0, 8, 0, 8),
            })
            themeMgr:Bind(row, "BackgroundColor3", "Surface")

            local nameLbl = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -56, 1, 0),
                Font = Enum.Font.GothamMedium,
                Text = tostring(name),
                TextSize = 11,
                TextColor3 = themeMgr.Current.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 743,
                Parent = row,
            })
            themeMgr:Bind(nameLbl, "TextColor3", "Text")

            local keyLbl = Services.Create("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.fromScale(1, 0.5),
                Size = UDim2.fromOffset(0, 16),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = themeMgr.Current.Accent,
                BackgroundTransparency = 0.80,
                Font = Enum.Font.GothamBold,
                Text = formatKey(key),
                TextSize = 10,
                TextColor3 = themeMgr.Current.Accent,
                ZIndex = 743,
                Parent = row,
            }, {
                Services.Corner(4),
                Services.Padding(0, 5, 0, 5),
            })
            themeMgr:Bind(keyLbl, "BackgroundColor3", "Accent")
            themeMgr:Bind(keyLbl, "TextColor3", "Accent")

            self._entries[id] = {
                Name = name,
                Key = key,
                Mode = mode or "Toggle",
                Active = active == true,
                Row = row,
                NameLabel = nameLbl,
                KeyLabel = keyLbl,
            }
            refreshVisibility()
        end

        function mgr:Update(id, key, active, name)
            local entry = self._entries[id]
            if not entry then
                return
            end
            if name ~= nil then
                entry.Name = name
                entry.NameLabel.Text = tostring(name)
            end
            if key ~= nil then
                entry.Key = key
                entry.KeyLabel.Text = formatKey(key)
            end
            if active ~= nil then
                entry.Active = active == true
            end
            entry.Row.Visible = entry.Active and entry.Key ~= Enum.KeyCode.None
            refreshVisibility()
        end

        function mgr:SetVisible(state)
            self._visible = state == true
            panel.Visible = self._visible
        end

        function mgr:IsVisible()
            return self._visible
        end

        return mgr
    end

    return KeybindHUD
end

-- ── Module: features/Loader ─────────────────────────────────────────
__AkyrisModules["features/Loader"] = function(require)
    --[[
        Akyris Hub UI — Animated Splash / Hub Loader (Private / Internal)
        Sleek pre-window glass loader with pulsing prism emblem, live step status,
        and smooth spring-animated progress bar before fading into the main hub.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")
    local Themes = require("core/Themes")

    local Loader = {}

    function Loader.Show(screenGui, themeMgr, options)
        options = options or {}
        local theme = themeMgr.Current
        local title = tostring(options.Title or "Akyris Hub")
        local subtitle = options.Subtitle and tostring(options.Subtitle) or nil
        local steps = options.Steps or {
            "Initializing Akyris Hub core...",
            "Detecting game environment...",
            "Loading saved configuration...",
            "Ready to launch.",
        }
        local stepDelay = tonumber(options.StepDelay) or 0.35

        local overlay = Services.Create("Frame", {
            Name = "AkyrisLoader",
            BackgroundColor3 = Color3.fromRGB(5, 6, 11),
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 960,
            Parent = screenGui,
        })
        Animation.Tween(overlay, { BackgroundTransparency = 0.25 }, 0.28)

        local card = Services.Create("Frame", {
            Name = "LoaderCard",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(340, 214),
            BackgroundColor3 = theme.Background,
            BackgroundTransparency = 0.04,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 961,
            Parent = overlay,
        }, {
            Services.Corner(16),
        })

        local cardScale = Services.Create("UIScale", { Scale = 0.88, Parent = card })
        Services.Stroke(theme.Border, 1, 0.82).Parent = card

        -- Top accent strip
        Services.Create("Frame", {
            Size = UDim2.new(1, 0, 0, 3),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 963,
            Parent = card,
        }, {
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(theme),
            }),
        })

        -- Brand emblem: the hub logo is the centrepiece of the splash
        local logoBox = Services.Create("Frame", {
            Name = "LoaderLogo",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 18),
            Size = UDim2.fromOffset(164, 94),
            BackgroundColor3 = theme.SurfaceElevated,
            ZIndex = 962,
            Parent = card,
        }, {
            Services.Corner(20),
        })
        Services.Stroke(theme.Accent, 1, 0.45).Parent = logoBox
        local logoScale = Services.Create("UIScale", { Scale = 1, Parent = logoBox })
        local logoHolder, logoGlow, logoImg = Icons.BuildLogo(logoBox, theme.Accent, theme.AccentSecondary, 88, options.Logo, theme.AccentTertiary)
        -- The mark is wide, so the splash badge is wide too: the tile wraps the logo
        -- instead of leaving a square of empty space around it.
        logoHolder.Size = UDim2.fromScale(1, 1)
        if logoGlow then
            logoGlow.Size = UDim2.fromScale(1, 1)
        end
        if logoImg then
            local deadline = os.clock() + 2.5
            while logoImg.Parent and logoImg.IsLoaded ~= true and os.clock() < deadline do
                task.wait(0.03)
            end
            logoImg.ImageTransparency = 0
        end

        Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 128),
            Size = UDim2.new(1, 0, 0, 22),
            Font = Enum.Font.GothamBold,
            Text = subtitle and (title .. "  " .. subtitle) or title,
            TextSize = 16,
            TextColor3 = theme.Text,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 962,
            Parent = card,
        })

        local statusLbl = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(18, 154),
            Size = UDim2.new(1, -36, 0, 18),
            Font = Enum.Font.Gotham,
            Text = steps[1] or "Loading...",
            TextSize = 11,
            TextColor3 = theme.TextMuted,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 962,
            Parent = card,
        })

        local track = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 182),
            Size = UDim2.new(1, -48, 0, 6),
            BackgroundColor3 = theme.Input,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 962,
            Parent = card,
        }, {
            Services.Corner(99),
        })

        local fill = Services.Create("Frame", {
            Size = UDim2.fromScale(0, 1),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 963,
            Parent = track,
        }, {
            Services.Corner(99),
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(theme),
            }),
        })

        local pctLbl = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 194),
            Size = UDim2.new(1, 0, 0, 14),
            Font = Enum.Font.GothamBold,
            Text = "0%",
            TextSize = 10,
            TextColor3 = theme.TextDim,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 962,
            Parent = card,
        })

        Animation.Tween(cardScale, { Scale = 1 }, 0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

        -- Gentle breathing pulse on the brand emblem while the steps run
        local spinConn = nil
        if Services.RunService and Services.RunService.RenderStepped then
            local t = 0
            spinConn = Services.RunService.RenderStepped:Connect(function(dt)
                t += dt
                if logoScale and logoScale.Parent then
                    logoScale.Scale = 1 + math.sin(t * 2.2) * 0.045
                end
                if logoGlow and logoGlow.Parent then
                    logoGlow.BackgroundTransparency = 0.80 - math.sin(t * 2.2) * 0.10
                end
            end)
        end

        local total = math.max(1, #steps)
        for i, item in ipairs(steps) do
            local labelText = type(item) == "table" and tostring(item.Text or "Loading...") or tostring(item)
            statusLbl.Text = labelText
            if type(item) == "table" and type(item.Callback) == "function" then
                pcall(item.Callback)
            end
            local pct = i / total
            Animation.Tween(fill, { Size = UDim2.fromScale(pct, 1) }, math.max(0.14, stepDelay * 0.85))
            pctLbl.Text = string.format("%d%%", math.floor(pct * 100 + 0.5))
            task.wait(stepDelay)
        end

        if spinConn then
            spinConn:Disconnect()
        end

        Animation.Tween(cardScale, { Scale = 0.92 }, 0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
        Animation.Tween(card, { BackgroundTransparency = 1 }, 0.22)
        Animation.Tween(overlay, { BackgroundTransparency = 1 }, 0.24)
        task.wait(0.24)
        if overlay and overlay.Parent then
            overlay:Destroy()
        end
    end

    return Loader
end

-- ── Module: features/ColorPopover ─────────────────────────────────────────
__AkyrisModules["features/ColorPopover"] = function(require)
    --[[
        Akyris Hub UI — Floating HSV+Alpha ColorPicker Popover (Private / Internal)
        Exclusively for Akyris Hub Roblox Lua scripts (not for public).
        Singleton floating popover anchored cleanly beside inline toggle swatches.
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")

    local ColorPopover = {}
    local UIS = Services.UserInputService

    local function isDown(inp)
        return inp.UserInputType == Enum.UserInputType.MouseButton1
            or inp.UserInputType == Enum.UserInputType.Touch
    end

    local function isMove(inp)
        return inp.UserInputType == Enum.UserInputType.MouseMovement
            or inp.UserInputType == Enum.UserInputType.Touch
    end

    function ColorPopover.CreateManager(screenGui, themeMgr, maid)
        local mgr = {}

        local card = Services.Create("Frame", {
            Name = "AkyrisColorPopover",
            Size = UDim2.fromOffset(220, 214),
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.03,
            BorderSizePixel = 0,
            Visible = false,
            ClipsDescendants = true,
            ZIndex = 940,
            Parent = screenGui,
        }, {
            Services.Corner(12),
            Services.Padding(10, 10, 10, 10),
        })
        themeMgr:Bind(card, "BackgroundColor3", "Surface")
        local stroke = Services.Stroke(themeMgr.Current.Accent, 1, 0.55)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Accent")

        local h, s, v, alpha = 0.72, 0.62, 0.96, 1
        local currentCallback = nil
        local currentAnchor = nil
        local dragSV, dragHue, dragAlpha = false, false, false

        -- SV square
        local svSquare = Services.Create("TextButton", {
            Size = UDim2.new(1, -24, 0, 118),
            Position = UDim2.fromOffset(0, 0),
            BackgroundColor3 = Color3.fromHSV(h, 1, 1),
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 941,
            Parent = card,
        }, {
            Services.Corner(8),
        })

        Services.Create("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 942,
            Parent = svSquare,
        }, {
            Services.Corner(8),
            Services.Create("UIGradient", {
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }),
        })

        Services.Create("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BorderSizePixel = 0,
            ZIndex = 943,
            Parent = svSquare,
        }, {
            Services.Corner(8),
            Services.Create("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(1, 0),
                }),
            }),
        })

        local svCursor = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(s, 1 - v),
            Size = UDim2.fromOffset(11, 11),
            BackgroundColor3 = Color3.fromHSV(h, s, v),
            ZIndex = 944,
            Parent = svSquare,
        }, {
            Services.Corner(99),
        })
        Services.Stroke(Color3.fromRGB(255, 255, 255), 2, 0).Parent = svCursor

        -- Hue bar
        local hueBar = Services.Create("TextButton", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, 0, 0, 0),
            Size = UDim2.new(0, 16, 0, 118),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            ZIndex = 941,
            Parent = card,
        }, {
            Services.Corner(7),
            Services.Create("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
                    ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                    ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                    ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
                    ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                    ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
                }),
            }),
        })
        local hueCursor = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, h, 0),
            Size = UDim2.new(1, 4, 0, 4),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 942,
            Parent = hueBar,
        }, { Services.Corner(3) })

        -- Alpha bar
        local alphaBar = Services.Create("TextButton", {
            Position = UDim2.fromOffset(0, 126),
            Size = UDim2.new(1, 0, 0, 12),
            BackgroundColor3 = themeMgr.Current.Input,
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 941,
            Parent = card,
        }, { Services.Corner(99) })
        local alphaFill = Services.Create("Frame", {
            Size = UDim2.fromScale(alpha, 1),
            BackgroundColor3 = Color3.fromHSV(h, s, v),
            BorderSizePixel = 0,
            ZIndex = 942,
            Parent = alphaBar,
        }, { Services.Corner(99) })
        local alphaThumb = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(alpha, 0.5),
            Size = UDim2.fromOffset(9, 12),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 943,
            Parent = alphaBar,
        }, { Services.Corner(3) })

        -- Hex box + close button
        local bottom = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 146),
            Size = UDim2.new(1, 0, 0, 26),
            ZIndex = 941,
            Parent = card,
        })
        local hexBox = Services.Create("TextBox", {
            Size = UDim2.new(1, -56, 1, 0),
            BackgroundColor3 = themeMgr.Current.Input,
            Font = Enum.Font.GothamBold,
            Text = "#8B5CF6",
            TextSize = 11,
            TextColor3 = themeMgr.Current.Text,
            ClearTextOnFocus = false,
            ZIndex = 942,
            Parent = bottom,
        }, { Services.Corner(6) })
        Services.Stroke(themeMgr.Current.Border, 1, 0.88).Parent = hexBox

        local doneBtn = Services.Create("TextButton", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.fromOffset(50, 26),
            BackgroundColor3 = themeMgr.Current.Accent,
            Font = Enum.Font.GothamBold,
            Text = "Done",
            TextSize = 11,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            AutoButtonColor = false,
            ZIndex = 942,
            Parent = bottom,
        }, { Services.Corner(6) })
        themeMgr:Bind(doneBtn, "BackgroundColor3", "Accent")

        -- Quick preset dots
        local presetRow = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 178),
            Size = UDim2.new(1, 0, 0, 16),
            ZIndex = 941,
            Parent = card,
        }, {
            Services.ListLayout(6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        local presets = {
            Color3.fromRGB(139, 92, 246),
            Color3.fromRGB(56, 189, 248),
            Color3.fromRGB(52, 211, 153),
            Color3.fromRGB(251, 191, 36),
            Color3.fromRGB(244, 63, 94),
            Color3.fromRGB(217, 70, 239),
            Color3.fromRGB(255, 255, 255),
        }

        local function syncVisuals(emit)
            local c = Color3.fromHSV(h, s, v)
            svSquare.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            svCursor.Position = UDim2.fromScale(s, 1 - v)
            svCursor.BackgroundColor3 = c
            hueCursor.Position = UDim2.new(0.5, 0, h, 0)
            alphaFill.Size = UDim2.fromScale(alpha, 1)
            alphaFill.BackgroundColor3 = c
            alphaThumb.Position = UDim2.fromScale(alpha, 0.5)
            hexBox.Text = Services.ColorToHex(c)
            if emit and type(currentCallback) == "function" then
                pcall(currentCallback, c, alpha)
            end
        end

        for i, pCol in ipairs(presets) do
            local dot = Services.Create("TextButton", {
                BackgroundColor3 = pCol,
                Size = UDim2.fromOffset(15, 15),
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = i,
                ZIndex = 942,
                Parent = presetRow,
            }, { Services.Corner(99) })
            Services.Stroke(Color3.fromRGB(255, 255, 255), 1, 0.65).Parent = dot
            dot.MouseButton1Click:Connect(function()
                h, s, v = pCol:ToHSV()
                syncVisuals(true)
            end)
        end

        local function updateSV(pos)
            local ap, as = svSquare.AbsolutePosition, svSquare.AbsoluteSize
            s = Services.Clamp((pos.X - ap.X) / math.max(1, as.X), 0, 1)
            v = 1 - Services.Clamp((pos.Y - ap.Y) / math.max(1, as.Y), 0, 1)
            syncVisuals(true)
        end
        local function updateHue(pos)
            local ap, as = hueBar.AbsolutePosition, hueBar.AbsoluteSize
            h = Services.Clamp((pos.Y - ap.Y) / math.max(1, as.Y), 0, 1)
            syncVisuals(true)
        end
        local function updateAlpha(pos)
            local ap, as = alphaBar.AbsolutePosition, alphaBar.AbsoluteSize
            alpha = Services.Clamp((pos.X - ap.X) / math.max(1, as.X), 0, 1)
            syncVisuals(true)
        end

        svSquare.InputBegan:Connect(function(i) if isDown(i) then dragSV = true updateSV(i.Position) end end)
        hueBar.InputBegan:Connect(function(i) if isDown(i) then dragHue = true updateHue(i.Position) end end)
        alphaBar.InputBegan:Connect(function(i) if isDown(i) then dragAlpha = true updateAlpha(i.Position) end end)

        if UIS then
            maid:Connect(UIS.InputChanged, function(i)
                if isMove(i) then
                    if dragSV then updateSV(i.Position) end
                    if dragHue then updateHue(i.Position) end
                    if dragAlpha then updateAlpha(i.Position) end
                end
            end)
            maid:Connect(UIS.InputEnded, function(i)
                if isDown(i) then
                    dragSV, dragHue, dragAlpha = false, false, false
                end
            end)
            maid:Connect(UIS.InputBegan, function(i)
                if card.Visible and isDown(i) then
                    local p = i.Position
                    local ap, as = card.AbsolutePosition, card.AbsoluteSize
                    local insideCard = p.X >= ap.X and p.X <= ap.X + as.X and p.Y >= ap.Y and p.Y <= ap.Y + as.Y
                    local insideAnchor = false
                    if currentAnchor and currentAnchor.AbsolutePosition then
                        local aa, az = currentAnchor.AbsolutePosition, currentAnchor.AbsoluteSize
                        insideAnchor = p.X >= aa.X and p.X <= aa.X + az.X and p.Y >= aa.Y and p.Y <= aa.Y + az.Y
                    end
                    if not insideCard and not insideAnchor then
                        mgr:Close()
                    end
                end
            end)
        end

        hexBox.FocusLost:Connect(function()
            local parsed = Services.HexToColor(hexBox.Text)
            if parsed then
                h, s, v = parsed:ToHSV()
                syncVisuals(true)
            else
                hexBox.Text = Services.ColorToHex(Color3.fromHSV(h, s, v))
            end
        end)

        doneBtn.MouseButton1Click:Connect(function()
            mgr:Close()
        end)

        function mgr:Open(anchor, initialColor, initialAlpha, onChanged)
            if card.Visible and currentAnchor == anchor then
                self:Close()
                return
            end
            currentAnchor = anchor
            currentCallback = onChanged
            if typeof(initialColor) == "Color3" then
                h, s, v = initialColor:ToHSV()
            end
            alpha = Services.Clamp(tonumber(initialAlpha) or 1, 0, 1)
            syncVisuals(false)

            local vp = Services.GetViewportSize()
            local ap = anchor and anchor.AbsolutePosition or Vector2.new(vp.X * 0.5, vp.Y * 0.5)
            local az = anchor and anchor.AbsoluteSize or Vector2.new(20, 20)
            local x = ap.X - 220 - 8
            if x < 12 then
                x = math.min(vp.X - 232, ap.X + az.X + 8)
            end
            local y = Services.Clamp(ap.Y - 12, 12, math.max(12, vp.Y - 226))
            card.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
            card.Visible = true
            card.BackgroundTransparency = 0.25
            Animation.Tween(card, { BackgroundTransparency = 0.03 }, 0.16)
        end

        function mgr:Close()
            card.Visible = false
            currentAnchor = nil
            currentCallback = nil
            dragSV, dragHue, dragAlpha = false, false, false
        end

        function mgr:IsOpen()
            return card.Visible
        end

        maid:Give(card)
        return mgr
    end

    return ColorPopover
end

-- ── Module: components/Helpers ─────────────────────────────────────────
__AkyrisModules["components/Helpers"] = function(require)
    --[[
        Akyris Hub UI — Component Shared Helpers (Private / Internal)
        Handles Search Indexing, Flag/Element separation, Tooltip attachment,
        and reactive DependsOn conditional visibility.
    ]]

    local Helpers = {}

    function Helpers.RegisterElement(ctx, meta)
        if meta.Frame and meta.Name and meta.Name ~= "" then
            table.insert(ctx.SearchIndex, {
                Name = meta.Name or "",
                Description = meta.Description or "",
                Tab = ctx.Tab,
                Frame = meta.Frame,
                Section = ctx.SectionName or "",
            })
        end

        if meta.Flag and meta.Flag ~= "" then
            if ctx.Elements then
                ctx.Elements[meta.Flag] = meta.API
            end
            if ctx.Flags and meta.Value ~= nil then
                ctx.Flags[meta.Flag] = meta.Value
            end
        end

        -- Attach optional hover tooltip
        if meta.Tooltip and ctx.Tooltip and meta.Frame then
            ctx.Tooltip:Attach(meta.Frame, meta.Tooltip)
        end

        -- Reactive DependsOn conditional visibility
        if meta.DependsOn ~= nil and meta.Frame and ctx.FlagChanged then
            local dep = meta.DependsOn
            local function evaluate()
                local show = true
                if type(dep) == "function" then
                    local ok, res = pcall(dep, ctx.Flags or {})
                    show = ok and res == true
                elseif type(dep) == "string" then
                    show = (ctx.Flags and ctx.Flags[dep] == true)
                elseif type(dep) == "table" then
                    local fName = dep.Flag or dep[1]
                    local expected = dep.Value
                    if expected == nil then
                        expected = dep[2]
                    end
                    if expected == nil then
                        expected = true
                    end
                    local actual = ctx.Flags and ctx.Flags[fName]
                    if dep.Not then
                        show = actual ~= expected
                    else
                        show = actual == expected
                    end
                end
                meta.Frame.Visible = show
            end
            local conn = ctx.FlagChanged:Connect(function()
                evaluate()
            end)
            if ctx.Maid then
                ctx.Maid:Give(conn)
            end
            evaluate()
        end
    end

    function Helpers.EmitFlag(ctx, flag, value)
        if not flag or flag == "" then
            return
        end
        if ctx.Flags then
            ctx.Flags[flag] = value
        end
        if ctx.FlagChanged then
            ctx.FlagChanged:Fire(flag, value)
        end
    end

    return Helpers
end

-- ── Module: components/Basic ─────────────────────────────────────────
__AkyrisModules["components/Basic"] = function(require)
    --[[
        Akyris Hub UI — Basic Components (Private / Internal)
        Provides Label, Divider, Paragraph (with optional Copy button & badge),
        Button (ripple + Primary/Secondary/Danger + HoldToConfirm), and Toggle
        (spring pill switch + inline Keybind & ColorPicker attachments).
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")
    local Themes = require("core/Themes")
    local Helpers = require("components/Helpers")

    local Basic = {}
    local UIS = Services.UserInputService

    local function registerElement(ctx, meta)
        Helpers.RegisterElement(ctx, meta)
    end

    -- Helper for subtle glass card hover border/background response
    local function attachHover(frame, themeMgr, baseToken, hoverToken, stroke)
        local hovered = false
        frame.MouseEnter:Connect(function()
            hovered = true
            local t = themeMgr.Current
            if hoverToken then
                Animation.Tween(frame, { BackgroundColor3 = t[hoverToken] }, "Fast")
            end
            if stroke then
                Animation.Tween(stroke, { Transparency = t.BorderStrongTransparency }, "Fast")
            end
        end)
        frame.MouseLeave:Connect(function()
            hovered = false
            local t = themeMgr.Current
            if baseToken then
                Animation.Tween(frame, { BackgroundColor3 = t[baseToken] }, "Fast")
            end
            if stroke then
                Animation.Tween(stroke, { Transparency = t.BorderTransparency }, "Fast")
            end
        end)
        return function()
            return hovered
        end
    end

    function Basic.AddLabel(container, ctx, options)
        if type(options) == "string" then
            options = { Text = options }
        end
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current

        local row = Services.Create("Frame", {
            Name = "Label",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Padding(2, 4, 2, 4),
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        if options.Icon then
            local iconHolder = Services.Create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(16, 16),
                LayoutOrder = 1,
                Parent = row,
            })
            local ico = Icons.Render(iconHolder, options.Icon, options.Color or t.Accent, 13, 3)
            if ico and not options.Color then
                if ico:IsA("TextLabel") then
                    themeMgr:Bind(ico, "TextColor3", "Accent")
                elseif ico:IsA("ImageLabel") then
                    themeMgr:Bind(ico, "ImageColor3", "Accent")
                end
            end
        end

        local lbl = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, options.Icon and -24 or 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Font = options.Bold and Enum.Font.GothamSemibold or Enum.Font.Gotham,
            Text = tostring(options.Text or ""),
            TextSize = options.Size or 12,
            TextColor3 = options.Color or t.TextMuted,
            TextXAlignment = options.Align or Enum.TextXAlignment.Left,
            TextWrapped = true,
            RichText = true,
            LayoutOrder = 2,
            Parent = row,
        })

        if not options.Color then
            themeMgr:Bind(lbl, "TextColor3", options.Bold and "Text" or "TextMuted")
        end

        local api = {
            Instance = row,
            Set = function(_, newText, newColor)
                lbl.Text = tostring(newText or "")
                if newColor then
                    lbl.TextColor3 = newColor
                end
            end,
            SetVisible = function(_, visible)
                row.Visible = visible ~= false
            end,
        }
        return api
    end

    function Basic.AddDivider(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current

        local wrap = Services.Create("Frame", {
            Name = "Divider",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, options.Text and 18 or 10),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        })

        if options.Text and options.Text ~= "" then
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center).Parent = wrap
            local left = Services.Create("Frame", {
                BackgroundColor3 = t.Border,
                BackgroundTransparency = 0.88,
                BorderSizePixel = 0,
                Size = UDim2.new(0.28, 0, 0, 1),
                LayoutOrder = 1,
                Parent = wrap,
            })
            themeMgr:Bind(left, "BackgroundColor3", "Border")
            local txt = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(0, 16),
                AutomaticSize = Enum.AutomaticSize.X,
                Font = Enum.Font.GothamSemibold,
                Text = string.upper(tostring(options.Text)),
                TextSize = 10,
                TextColor3 = t.TextDim,
                LayoutOrder = 2,
                Parent = wrap,
            })
            themeMgr:Bind(txt, "TextColor3", "TextDim")
            local right = Services.Create("Frame", {
                BackgroundColor3 = t.Border,
                BackgroundTransparency = 0.88,
                BorderSizePixel = 0,
                Size = UDim2.new(0.28, 0, 0, 1),
                LayoutOrder = 3,
                Parent = wrap,
            })
            themeMgr:Bind(right, "BackgroundColor3", "Border")
        else
            local line = Services.Create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                BackgroundColor3 = t.Border,
                BackgroundTransparency = 0.90,
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 1),
                Parent = wrap,
            })
            themeMgr:Bind(line, "BackgroundColor3", "Border")
        end

        return {
            Instance = wrap,
            SetVisible = function(_, v)
                wrap.Visible = v ~= false
            end,
        }
    end

    function Basic.AddParagraph(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current

        local card = Services.Create("Frame", {
            Name = "Paragraph",
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
            Services.Padding(11, 12, 11, 12),
            Services.ListLayout(5, Enum.FillDirection.Vertical),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        local stroke = Services.Stroke(t.Border, 1, t.BorderTransparency)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local headerRow = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 18),
            LayoutOrder = 1,
            Parent = card,
        })

        local title = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, options.CopyText and -56 or -6, 1, 0),
            Font = Enum.Font.GothamBold,
            Text = tostring(options.Title or "Info"),
            TextSize = 13,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = headerRow,
        })
        themeMgr:Bind(title, "TextColor3", "Text")

        if options.Badge then
            local badge = Services.Create("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.fromScale(1, 0.5),
                Size = UDim2.fromOffset(0, 18),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = t.Accent,
                BackgroundTransparency = 0.82,
                Font = Enum.Font.GothamBold,
                Text = tostring(options.Badge),
                TextSize = 10,
                TextColor3 = t.Accent,
                Parent = headerRow,
            }, {
                Services.Corner(5),
                Services.Padding(0, 6, 0, 6),
            })
            themeMgr:Bind(badge, "BackgroundColor3", "Accent")
            themeMgr:Bind(badge, "TextColor3", "Accent")
        elseif options.CopyText then
            local copyBtn = Services.Create("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.fromScale(1, 0.5),
                Size = UDim2.fromOffset(48, 20),
                BackgroundColor3 = t.SurfaceHover,
                Font = Enum.Font.GothamSemibold,
                Text = "Copy",
                TextSize = 10,
                TextColor3 = t.TextMuted,
                AutoButtonColor = false,
                Parent = headerRow,
            }, {
                Services.Corner(6),
            })
            themeMgr:Bind(copyBtn, "BackgroundColor3", "SurfaceHover")
            themeMgr:Bind(copyBtn, "TextColor3", "TextMuted")
            copyBtn.MouseButton1Click:Connect(function()
                local ok = Services.CopyToClipboard(options.CopyText)
                copyBtn.Text = ok and "Copied" or "Done"
                if ctx.Notify then
                    ctx.Notify:Push({
                        Title = "Copied",
                        Content = tostring(options.Title or "Text") .. " copied to clipboard.",
                        Type = "success",
                        Duration = 2.4,
                    })
                end
                task.delay(1.4, function()
                    if copyBtn and copyBtn.Parent then
                        copyBtn.Text = "Copy"
                    end
                end)
            end)
        end

        local body = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Font = Enum.Font.Gotham,
            Text = tostring(options.Content or options.Description or ""),
            TextSize = 12,
            TextColor3 = t.TextMuted,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true,
            RichText = true,
            LayoutOrder = 2,
            Parent = card,
        })
        themeMgr:Bind(body, "TextColor3", "TextMuted")

        local api = {
            Instance = card,
            Set = function(_, newOpts)
                if type(newOpts) == "string" then
                    body.Text = newOpts
                elseif type(newOpts) == "table" then
                    if newOpts.Title ~= nil then
                        title.Text = tostring(newOpts.Title)
                    end
                    if newOpts.Content ~= nil then
                        body.Text = tostring(newOpts.Content)
                    end
                end
            end,
            SetVisible = function(_, v)
                card.Visible = v ~= false
            end,
        }

        registerElement(ctx, {
            Name = options.Title or "Paragraph",
            Description = options.Content or "",
            Frame = card,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end
    -- Hero banner: brand logo tile + title/tagline + optional icon chips
    function Basic.AddHero(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local logoSize = tonumber(options.LogoSize) or 46

        local card = Services.Create("Frame", {
            Name = "Hero",
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = ctx.NextOrder(),
            ClipsDescendants = true,
            Parent = container,
        }, {
            Services.Corner(12),
            Services.Padding(13, 15, 13, 15),
            Services.ListLayout(10, Enum.FillDirection.Vertical),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")

        -- Accent wash painted straight onto the card so the list layout keeps working
        local wash = Services.Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, t.Accent),
                ColorSequenceKeypoint.new(0.55, t.AccentSecondary or t.Accent),
                ColorSequenceKeypoint.new(1, t.SurfaceElevated),
            }),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.80),
                NumberSequenceKeypoint.new(0.60, 0.93),
                NumberSequenceKeypoint.new(1, 1),
            }),
            Rotation = 18,
            Parent = card,
        })

        local head = Services.Create("Frame", {
            Name = "HeroHead",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, logoSize),
            LayoutOrder = 1,
            Parent = card,
        })

        local logoHolder = Services.Create("Frame", {
            Name = "LogoHolder",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(logoSize, logoSize),
            Parent = head,
        })
        local _, logoGlow = Icons.BuildLogo(
            logoHolder,
            t.Accent,
            t.AccentSecondary,
            logoSize,
            options.Logo or Icons.DefaultLogo,
            t.AccentTertiary
        )

        themeMgr:Listen(function(cur)
            if wash and wash.Parent then
                wash.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, cur.Accent),
                    ColorSequenceKeypoint.new(0.55, cur.AccentSecondary or cur.Accent),
                    ColorSequenceKeypoint.new(1, cur.SurfaceElevated),
                })
            end
            if logoGlow and logoGlow.Parent then
                logoGlow.BackgroundColor3 = cur.Accent
                local glowGrad = logoGlow:FindFirstChildOfClass("UIGradient")
                if glowGrad then
                    glowGrad.Color = ColorSequence.new({
                        ColorSequenceKeypoint.new(0, cur.Accent),
                        ColorSequenceKeypoint.new(0.5, cur.AccentSecondary or cur.Accent),
                        ColorSequenceKeypoint.new(1, cur.AccentTertiary or cur.Accent),
                    })
                end
            end
        end)

        local badgeSpace = options.Badge and 62 or 0
        local textCol = Services.Create("Frame", {
            Name = "HeroText",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(logoSize + 12, 0),
            Size = UDim2.new(1, -(logoSize + 12 + badgeSpace), 1, 0),
            Parent = head,
        })

        local title = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 20),
            Position = UDim2.fromOffset(0, 2),
            Font = Enum.Font.GothamBold,
            Text = tostring(options.Title or "Akyris Hub"),
            TextSize = 17,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = textCol,
        })
        themeMgr:Bind(title, "TextColor3", "Text")

        local subtitle = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            Position = UDim2.fromOffset(0, 25),
            Font = Enum.Font.Gotham,
            Text = tostring(options.Subtitle or ""),
            TextSize = 11,
            TextColor3 = t.TextMuted,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = textCol,
        })
        themeMgr:Bind(subtitle, "TextColor3", "TextMuted")

        if options.Badge then
            local badge = Services.Create("TextLabel", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.fromScale(1, 0),
                Size = UDim2.fromOffset(0, 20),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = t.Accent,
                BackgroundTransparency = 0.82,
                Font = Enum.Font.GothamBold,
                Text = tostring(options.Badge),
                TextSize = 10,
                TextColor3 = t.Accent,
                Parent = head,
            }, {
                Services.Corner(6),
                Services.Padding(0, 7, 0, 7),
            })
            themeMgr:Bind(badge, "BackgroundColor3", "Accent")
            themeMgr:Bind(badge, "TextColor3", "Accent")
        end

        local chipLabels = {}
        local chips = options.Chips or {}
        if #chips > 0 then
            local chipsRow = Services.Create("Frame", {
                Name = "HeroChips",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 22),
                LayoutOrder = 2,
                Parent = card,
            }, {
                Services.ListLayout(
                    6,
                    Enum.FillDirection.Horizontal,
                    Enum.HorizontalAlignment.Left,
                    Enum.VerticalAlignment.Center
                ),
            })

            for index, chipDef in ipairs(chips) do
                local chipIcon = type(chipDef) == "table" and chipDef.Icon or nil
                local chipText = type(chipDef) == "table" and chipDef.Text or tostring(chipDef)

                local chip = Services.Create("Frame", {
                    Name = "Chip_" .. tostring(index),
                    BackgroundColor3 = t.SurfaceHover,
                    BackgroundTransparency = 0.35,
                    Size = UDim2.fromOffset(0, 22),
                    AutomaticSize = Enum.AutomaticSize.X,
                    LayoutOrder = index,
                    Parent = chipsRow,
                }, {
                    Services.Corner(6),
                    Services.Padding(0, 8, 0, 8),
                    Services.ListLayout(
                        5,
                        Enum.FillDirection.Horizontal,
                        Enum.HorizontalAlignment.Left,
                        Enum.VerticalAlignment.Center
                    ),
                })
                themeMgr:Bind(chip, "BackgroundColor3", "SurfaceHover")

                if chipIcon then
                    local iconBox = Services.Create("Frame", {
                        Name = "ChipIcon",
                        BackgroundTransparency = 1,
                        Size = UDim2.fromOffset(13, 13),
                        LayoutOrder = 1,
                        Parent = chip,
                    })
                    Icons.Render(iconBox, chipIcon, t.Accent, 13, 3)
                end

                local chipLabel = Services.Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromOffset(0, 14),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Font = Enum.Font.GothamSemibold,
                    Text = tostring(chipText),
                    TextSize = 10,
                    TextColor3 = t.TextMuted,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    LayoutOrder = 2,
                    Parent = chip,
                })
                themeMgr:Bind(chipLabel, "TextColor3", "TextMuted")
                chipLabels[index] = chipLabel
            end
        end

        local api = {
            Instance = card,
            Set = function(_, newOpts)
                if type(newOpts) == "string" then
                    title.Text = tostring(newOpts)
                elseif type(newOpts) == "table" then
                    if newOpts.Title ~= nil then
                        title.Text = tostring(newOpts.Title)
                    end
                    if newOpts.Subtitle ~= nil then
                        subtitle.Text = tostring(newOpts.Subtitle)
                    end
                end
            end,
            SetChip = function(_, index, text)
                local label = chipLabels[index]
                if label then
                    label.Text = tostring(text)
                end
            end,
            SetVisible = function(_, v)
                card.Visible = v ~= false
            end,
        }

        registerElement(ctx, {
            Name = options.Title or "Hero",
            Description = options.Subtitle or "",
            Frame = card,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end



    function Basic.AddButton(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local style = string.lower(tostring(options.Style or "default")) -- default | primary | danger | success
        local hasDesc = options.Description and options.Description ~= ""
        local holdDuration = tonumber(options.HoldDuration) or 0
        local locked = options.Locked == true

        local bgToken = "SurfaceElevated"
        local bgHoverToken = "SurfaceHover"
        local txtColor = t.Text
        if style == "primary" or style == "accent" then
            bgToken = "Accent"
            bgHoverToken = "AccentHover"
            txtColor = Color3.fromRGB(255, 255, 255)
        elseif style == "danger" or style == "error" then
            bgToken = "Danger"
            bgHoverToken = "Danger"
            txtColor = Color3.fromRGB(255, 255, 255)
        elseif style == "success" then
            bgToken = "Success"
            bgHoverToken = "Success"
            txtColor = Color3.fromRGB(255, 255, 255)
        end

        local btn = Services.Create("TextButton", {
            Name = "Button_" .. tostring(options.Name or "Btn"),
            BackgroundColor3 = t[bgToken],
            BackgroundTransparency = (style == "danger" or style == "success") and 0.14 or 0,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, hasDesc and 52 or 38),
            Text = "",
            AutoButtonColor = false,
            ClipsDescendants = true,
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
        })
        -- Primary/accent buttons get the live 3-stop accent gradient instead of a flat fill
        if style == "primary" or style == "accent" then
            btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
            local btnGrad = Services.Create("UIGradient", {
                Color = Themes.GradientSequence(t),
                Rotation = 15,
                Parent = btn,
            })
            themeMgr:Listen(function(cur)
                if btnGrad and btnGrad.Parent then
                    btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
                    btnGrad.Color = Themes.GradientSequence(cur)
                end
            end)
        else
            themeMgr:Bind(btn, "BackgroundColor3", bgToken)
        end

        local stroke = Services.Stroke(
            style == "default" and t.Border or Color3.fromRGB(255, 255, 255),
            1,
            style == "default" and t.BorderTransparency or 0.78
        )
        stroke.Parent = btn
        if style == "default" then
            themeMgr:Bind(stroke, "Color", "Border")
        end

        -- Hold-to-confirm progress fill
        local holdFill = nil
        if holdDuration > 0 then
            holdFill = Services.Create("Frame", {
                Name = "HoldFill",
                BackgroundColor3 = style == "default" and t.Accent or Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.72,
                BorderSizePixel = 0,
                Size = UDim2.fromScale(0, 1),
                ZIndex = 2,
                Parent = btn,
            })
        end

        local content = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 3,
            Parent = btn,
        }, {
            Services.Padding(0, 12, 0, 12),
        })

        local leftOffset = 0
        if options.Icon then
            local iconBox = Services.Create("Frame", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.fromOffset(18, 18),
                ZIndex = 4,
                Parent = content,
            })
            local ico = Icons.Render(iconBox, options.Icon, style == "default" and t.Accent or txtColor, 14, 4)
            if ico and style == "default" then
                if ico:IsA("TextLabel") then
                    themeMgr:Bind(ico, "TextColor3", "Accent")
                elseif ico:IsA("ImageLabel") then
                    themeMgr:Bind(ico, "ImageColor3", "Accent")
                end
            end
            leftOffset = 26
        end

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, leftOffset, 0, hasDesc and 9 or 0),
            Size = UDim2.new(1, -leftOffset - 26, 0, hasDesc and 17 or 38),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Button"),
            TextSize = 13,
            TextColor3 = txtColor,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 4,
            Parent = content,
        })
        if style == "default" then
            themeMgr:Bind(titleLabel, "TextColor3", "Text")
        end

        local descLabel = nil
        if hasDesc then
            descLabel = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, leftOffset, 0, 27),
                Size = UDim2.new(1, -leftOffset - 26, 0, 15),
                Font = Enum.Font.Gotham,
                Text = tostring(options.Description),
                TextSize = 11,
                TextColor3 = style == "default" and t.TextDim or Color3.fromRGB(240, 240, 250),
                TextTransparency = style == "default" and 0 or 0.2,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 4,
                Parent = content,
            })
            if style == "default" then
                themeMgr:Bind(descLabel, "TextColor3", "TextDim")
            end
        end

        -- Right subtle action chevron
        local rightBox = Services.Create("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(16, 16),
            ZIndex = 4,
            Parent = content,
        })
        local _, chevArms = Icons.BuildChevron(rightBox, style == "default" and t.TextDim or Color3.fromRGB(255, 255, 255), 11, "right")
        if style == "default" then
            for _, arm in ipairs(chevArms) do
                themeMgr:Bind(arm, "BackgroundColor3", "TextDim")
            end
        end

        -- Hover / press scale feel
        local btnScale = Services.Create("UIScale", { Scale = 1, Parent = btn })
        if style == "primary" or style == "accent" then
            -- Gradients can't be re-tinted by Bind, so hover just brightens the whole fill
            btn.MouseEnter:Connect(function()
                Animation.Tween(btn, { BackgroundTransparency = 0.12 }, "Fast")
                Animation.Tween(stroke, { Transparency = 0.45 }, "Fast")
            end)
            btn.MouseLeave:Connect(function()
                Animation.Tween(btn, { BackgroundTransparency = 0 }, "Fast")
                Animation.Tween(stroke, { Transparency = 0.78 }, "Fast")
            end)
        else
            attachHover(btn, themeMgr, bgToken, bgHoverToken, style == "default" and stroke or nil)
        end

        local holding = false
        local holdToken = 0

        local function fireCallback(inputPos)
            if locked then
                return
            end
            Animation.Ripple(btn, inputPos, style == "default" and themeMgr.Current.Accent or Color3.fromRGB(255, 255, 255), 0.78)
            Animation.Tween(btnScale, { Scale = 0.98 }, 0.07)
            task.delay(0.08, function()
                if btnScale and btnScale.Parent then
                    Animation.Tween(btnScale, { Scale = 1 }, 0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
                end
            end)
            Services.SpawnCallback(options.Callback, ctx.OnError)
        end

        btn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if locked then
                    return
                end
                if holdDuration > 0 and holdFill then
                    holding = true
                    holdToken += 1
                    local myToken = holdToken
                    Animation.Tween(holdFill, { Size = UDim2.fromScale(1, 1) }, holdDuration, Enum.EasingStyle.Linear)
                    task.delay(holdDuration, function()
                        if holding and holdToken == myToken then
                            holding = false
                            holdFill.Size = UDim2.fromScale(0, 1)
                            fireCallback(input.Position)
                        end
                    end)
                end
            end
        end)

        btn.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if holdDuration > 0 and holdFill and holding then
                    holding = false
                    holdToken += 1
                    Animation.Tween(holdFill, { Size = UDim2.fromScale(0, 1) }, 0.18)
                end
            end
        end)

        btn.MouseButton1Click:Connect(function()
            if holdDuration <= 0 then
                fireCallback(nil)
            end
        end)

        local api = {
            Instance = btn,
            SetText = function(_, txt)
                titleLabel.Text = tostring(txt or "")
            end,
            SetDescription = function(_, txt)
                if descLabel then
                    descLabel.Text = tostring(txt or "")
                end
            end,
            SetLocked = function(_, state)
                locked = state == true
                btn.BackgroundTransparency = locked and 0.55 or 0
            end,
            SetVisible = function(_, v)
                btn.Visible = v ~= false
            end,
            Trigger = function()
                fireCallback(nil)
            end,
        }

        registerElement(ctx, {
            Name = options.Name or "Button",
            Description = options.Description or "",
            Frame = btn,
            Flag = options.Flag,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    function Basic.AddToggle(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local value = options.Default == true
        local locked = options.Locked == true
        local hasDesc = options.Description and options.Description ~= ""

        local card = Services.Create("TextButton", {
            Name = "Toggle_" .. tostring(options.Name or "Toggle"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, hasDesc and 54 or 40),
            Text = "",
            AutoButtonColor = false,
            ClipsDescendants = true,
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")

        local stroke = Services.Stroke(t.Border, 1, t.BorderTransparency)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local content = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 3,
            Parent = card,
        }, {
            Services.Padding(0, 12, 0, 12),
        })

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, hasDesc and 9 or 0),
            Size = UDim2.new(1, -56, 0, hasDesc and 17 or 40),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Toggle"),
            TextSize = 13,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 4,
            Parent = content,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        if hasDesc then
            local descLabel = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 0, 0, 28),
                Size = UDim2.new(1, -56, 0, 15),
                Font = Enum.Font.Gotham,
                Text = tostring(options.Description),
                TextSize = 11,
                TextColor3 = t.TextDim,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 4,
                Parent = content,
            })
            themeMgr:Bind(descLabel, "TextColor3", "TextDim")
        end

        -- Soft glow halo behind switch when ON
        local glow = Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 3, 0.5, 0),
            Size = UDim2.fromOffset(48, 28),
            BackgroundColor3 = t.Accent,
            BackgroundTransparency = value and 0.80 or 1,
            BorderSizePixel = 0,
            ZIndex = 3,
            Parent = content,
        }, {
            Services.Corner(99),
        })

        -- Pill switch track
        local track = Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(42, 22),
            BackgroundColor3 = value and t.Accent or t.Input,
            BorderSizePixel = 0,
            ZIndex = 4,
            Parent = content,
        }, {
            Services.Corner(99),
        })
        local trackStroke = Services.Stroke(value and t.Accent or t.Border, 1, value and 0.45 or 0.85)
        trackStroke.Parent = track

        -- Spring-animated circular knob
        local knob = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, value and 22 or 3, 0.5, 0),
            Size = UDim2.fromOffset(16, 16),
            BackgroundColor3 = value and Color3.fromRGB(255, 255, 255) or t.TextMuted,
            BorderSizePixel = 0,
            ZIndex = 5,
            Parent = track,
        }, {
            Services.Corner(99),
        })

        local knobSpring = Animation.Spring.new(value and 22 or 3, 380, 26, function(x)
            knob.Position = UDim2.new(0, math.floor(x + 0.5), 0.5, 0)
        end)
        ctx.Maid:Give(knobSpring)

        local function renderState(animated)
            local cur = themeMgr.Current
            local targetX = value and 22 or 3
            local targetTrack = value and cur.Accent or cur.Input
            local targetKnob = value and Color3.fromRGB(255, 255, 255) or cur.TextMuted
            local targetStroke = value and cur.Accent or cur.Border
            local targetStrokeTrans = value and 0.4 or 0.85
            local targetGlowTrans = value and 0.80 or 1

            glow.BackgroundColor3 = cur.Accent

            if animated then
                knobSpring:SetTarget(targetX)
                Animation.Tween(track, { BackgroundColor3 = targetTrack }, 0.22)
                Animation.Tween(knob, { BackgroundColor3 = targetKnob }, 0.20)
                Animation.Tween(trackStroke, { Color = targetStroke, Transparency = targetStrokeTrans }, 0.20)
                Animation.Tween(glow, { BackgroundTransparency = targetGlowTrans }, 0.24)
                -- Subtle squash-and-stretch impulse
                Animation.Tween(knob, { Size = UDim2.fromOffset(20, 14) }, 0.08)
                task.delay(0.09, function()
                    if knob and knob.Parent then
                        Animation.Tween(knob, { Size = UDim2.fromOffset(16, 16) }, 0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
                    end
                end)
            else
                knobSpring:Snap(targetX)
                track.BackgroundColor3 = targetTrack
                knob.BackgroundColor3 = targetKnob
                trackStroke.Color = targetStroke
                trackStroke.Transparency = targetStrokeTrans
                glow.BackgroundTransparency = targetGlowTrans
            end
        end

        themeMgr:Listen(function()
            renderState(false)
        end)

        attachHover(card, themeMgr, "SurfaceElevated", "SurfaceHover", stroke)

        -- Inline attachment strip placed left of the pill switch
        local attachStrip = Services.Create("Frame", {
            Name = "InlineAttachments",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -50, 0.5, 0),
            Size = UDim2.fromOffset(0, 24),
            AutomaticSize = Enum.AutomaticSize.X,
            ZIndex = 6,
            Parent = content,
        }, {
            Services.ListLayout(6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center),
        })

        local attachCount = 0
        local function updateTitleWidth()
            titleLabel.Size = UDim2.new(1, -(56 + attachCount * 46), 0, hasDesc and 17 or 40)
        end

        local function setValue(newVal, silent, animated)
            local b = newVal == true
            value = b
            renderState(animated ~= false)
            Helpers.EmitFlag(ctx, options.Flag, value)
            if not silent then
                Services.SpawnCallback(options.Callback, ctx.OnError, value)
            end
        end

        card.MouseButton1Click:Connect(function()
            if locked then
                return
            end
            Animation.Ripple(card, nil, themeMgr.Current.Accent, 0.84)
            setValue(not value, false, true)
        end)

        local api = {
            Instance = card,
            Value = value,
            Get = function()
                return value
            end,
            Set = function(_, newVal, silent)
                setValue(newVal, silent, true)
            end,
            Toggle = function(_, silent)
                setValue(not value, silent, true)
            end,
            SetLocked = function(_, state)
                locked = state == true
                card.BackgroundTransparency = locked and 0.5 or 0
            end,
            SetVisible = function(_, v)
                card.Visible = v ~= false
            end,
        }

        -- Inline Keybind pill attached directly to this Toggle row!
        function api:AddKeybind(kbOpts)
            kbOpts = kbOpts or {}
            attachCount += 1
            updateTitleWidth()
            local bound = kbOpts.Default or Enum.KeyCode.None
            local mode = kbOpts.Mode or "Toggle"
            local listening = false
            local hudId = tostring(kbOpts.Flag or (options.Name or "Toggle")) .. "_inline_kb"

            local function keyLabelText(k)
                if typeof(k) == "EnumItem" then
                    if k == Enum.KeyCode.None then return "None" end
                    return k.Name:gsub("RightControl", "RCtrl"):gsub("LeftControl", "LCtrl"):gsub("RightShift", "RShift"):gsub("LeftShift", "LShift"):gsub("MouseButton", "MB")
                end
                return tostring(k or "None")
            end

            local pill = Services.Create("TextButton", {
                BackgroundColor3 = themeMgr.Current.Input,
                Size = UDim2.fromOffset(0, 20),
                AutomaticSize = Enum.AutomaticSize.X,
                Font = Enum.Font.GothamBold,
                Text = keyLabelText(bound),
                TextSize = 10,
                TextColor3 = themeMgr.Current.TextMuted,
                AutoButtonColor = false,
                LayoutOrder = attachCount,
                ZIndex = 7,
                Parent = attachStrip,
            }, {
                Services.Corner(5),
                Services.Padding(0, 6, 0, 6),
            })
            themeMgr:Bind(pill, "BackgroundColor3", "Input")
            local pStroke = Services.Stroke(themeMgr.Current.Border, 1, 0.86)
            pStroke.Parent = pill

            if ctx.KeybindHUD then
                ctx.KeybindHUD:Register(hudId, options.Name or "Toggle", bound, mode, value)
            end

            local function setKey(newKey, silent)
                bound = newKey or Enum.KeyCode.None
                pill.Text = keyLabelText(bound)
                Helpers.EmitFlag(ctx, kbOpts.Flag, bound)
                if ctx.KeybindHUD then
                    ctx.KeybindHUD:Update(hudId, bound, value)
                end
                if not silent then
                    Services.SpawnCallback(kbOpts.ChangedCallback, ctx.OnError, bound)
                end
            end

            pill.MouseButton1Click:Connect(function()
                if listening then return end
                listening = true
                pill.Text = "..."
                Animation.Tween(pStroke, { Color = themeMgr.Current.Accent, Transparency = 0.1 }, "Fast")
            end)

            ctx.Maid:Connect(UIS.InputBegan, function(input, gameProcessed)
                if listening then
                    if input.KeyCode == Enum.KeyCode.Escape then
                        listening = false
                        pill.Text = keyLabelText(bound)
                    elseif input.KeyCode == Enum.KeyCode.Backspace then
                        listening = false
                        setKey(Enum.KeyCode.None, false)
                    elseif input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
                        listening = false
                        setKey(input.KeyCode, false)
                    elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
                        listening = false
                        setKey(input.UserInputType, false)
                    end
                    if not listening then
                        Animation.Tween(pStroke, { Color = themeMgr.Current.Border, Transparency = 0.86 }, "Fast")
                    end
                    return
                end
                if gameProcessed or bound == Enum.KeyCode.None then return end
                if input.KeyCode == bound or input.UserInputType == bound then
                    if mode == "Hold" then
                        setValue(true, false, true)
                    else
                        setValue(not value, false, true)
                    end
                    if ctx.KeybindHUD then
                        ctx.KeybindHUD:Update(hudId, bound, value)
                    end
                end
            end)

            ctx.Maid:Connect(UIS.InputEnded, function(input)
                if mode == "Hold" and bound ~= Enum.KeyCode.None and (input.KeyCode == bound or input.UserInputType == bound) then
                    setValue(false, false, true)
                    if ctx.KeybindHUD then
                        ctx.KeybindHUD:Update(hudId, bound, false)
                    end
                end
            end)

            if kbOpts.Flag and ctx.Config then
                ctx.Config:Register(kbOpts.Flag, {
                    Type = "Keybind",
                    Get = function() return bound end,
                    Set = function(k, s) setKey(k, s) end,
                })
            end

            return {
                Get = function() return bound end,
                Set = function(_, k, s) setKey(k, s) end,
            }
        end

        -- Inline Color swatch attached directly to this Toggle row!
        function api:AddColorPicker(cpOpts)
            cpOpts = cpOpts or {}
            attachCount += 1
            updateTitleWidth()
            local presets = cpOpts.Presets or {
                Color3.fromRGB(139, 92, 246),
                Color3.fromRGB(56, 189, 248),
                Color3.fromRGB(52, 211, 153),
                Color3.fromRGB(251, 191, 36),
                Color3.fromRGB(244, 63, 94),
                Color3.fromRGB(255, 255, 255),
            }
            local col = typeof(cpOpts.Default) == "Color3" and cpOpts.Default or presets[1]
            local alpha = Services.Clamp(tonumber(cpOpts.DefaultAlpha) or 1, 0, 1)
            local presetIdx = 1

            local swatch = Services.Create("TextButton", {
                BackgroundColor3 = col,
                BackgroundTransparency = 1 - alpha,
                Size = UDim2.fromOffset(20, 20),
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = attachCount,
                ZIndex = 7,
                Parent = attachStrip,
            }, {
                Services.Corner(6),
            })
            Services.Stroke(Color3.fromRGB(255, 255, 255), 1, 0.55).Parent = swatch

            local function setColor(newCol, silent, newAlpha)
                if type(newCol) == "table" and newCol.__type == "Color3A" then
                    newAlpha = newCol.alpha
                    newCol = newCol.color
                end
                if typeof(newCol) ~= "Color3" then return end
                col = newCol
                if newAlpha ~= nil then
                    alpha = Services.Clamp(tonumber(newAlpha) or 1, 0, 1)
                end
                swatch.BackgroundColor3 = col
                swatch.BackgroundTransparency = 1 - alpha
                Helpers.EmitFlag(ctx, cpOpts.Flag, col)
                if not silent then
                    Services.SpawnCallback(cpOpts.Callback, ctx.OnError, col, alpha)
                end
            end

            swatch.MouseButton1Click:Connect(function()
                if ctx.ColorPopover then
                    ctx.ColorPopover:Open(swatch, col, alpha, function(pickedCol, pickedAlpha)
                        setColor(pickedCol, false, pickedAlpha)
                    end)
                else
                    presetIdx = (presetIdx % #presets) + 1
                    setColor(presets[presetIdx], false, alpha)
                end
            end)

            if cpOpts.Flag and ctx.Config then
                ctx.Config:Register(cpOpts.Flag, {
                    Type = "ColorPicker",
                    Get = function() return { __type = "Color3A", color = col, alpha = alpha } end,
                    Set = function(c, s) setColor(c, s) end,
                })
            end

            return {
                Get = function() return col, alpha end,
                GetAlpha = function() return alpha end,
                Set = function(_, c, s, a) setColor(c, s, a) end,
            }
        end

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "Toggle",
                Get = function() return value end,
                Set = function(v, silent) setValue(v, silent, false) end,
            })
        end

        registerElement(ctx, {
            Name = options.Name or "Toggle",
            Description = options.Description or "",
            Frame = card,
            Flag = options.Flag,
            Value = value,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })

        if value and options.FireDefault then
            Services.SpawnCallback(options.Callback, ctx.OnError, value)
        end

        return api
    end

    return Basic
end

-- ── Module: components/Interactive ─────────────────────────────────────────
__AkyrisModules["components/Interactive"] = function(require)
    --[[
        Akyris Hub UI — Interactive Components (Private / Internal)
        Provides Slider (smooth scrub + floating tooltip + editable box), Dropdown
        (single & multi-select + live search + Refresh), Input, Keybind (wired to
        KeybindHUD), and HSV ColorPicker (with optional Alpha bar & preset swatches).
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")
    local Themes = require("core/Themes")
    local Helpers = require("components/Helpers")

    local Interactive = {}
    local UIS = Services.UserInputService

    local function registerElement(ctx, meta)
        Helpers.RegisterElement(ctx, meta)
    end

    local function isPointerDown(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end

    local function isPointerMove(input)
        return input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
    end

    --------------------------------------------------------------------------------
    -- SLIDER
    --------------------------------------------------------------------------------
    function Interactive.AddSlider(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local minVal = tonumber(options.Min) or 0
        local maxVal = tonumber(options.Max) or 100
        if maxVal <= minVal then
            maxVal = minVal + 1
        end
        local increment = tonumber(options.Increment or options.Step) or 1
        local suffix = tostring(options.Suffix or "")
        local decimals = 0
        do
            local incStr = tostring(increment)
            local dot = incStr:find("%.")
            if dot then
                decimals = #incStr - dot
            end
        end

        local function snap(v)
            v = Services.Clamp(v, minVal, maxVal)
            local stepped = math.floor((v - minVal) / increment + 0.5) * increment + minVal
            return Services.Clamp(Services.Round(stepped, decimals), minVal, maxVal)
        end

        local value = snap(tonumber(options.Default) or minVal)

        local card = Services.Create("Frame", {
            Name = "Slider_" .. tostring(options.Name or "Slider"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 58),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
            Services.Padding(10, 12, 10, 12),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        local stroke = Services.Stroke(t.Border, 1, t.BorderTransparency)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local topRow = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 18),
            Parent = card,
        })

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -86, 1, 0),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Slider"),
            TextSize = 13,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = topRow,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        local valBox = Services.Create("TextBox", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(72, 22),
            BackgroundColor3 = t.Input,
            Font = Enum.Font.GothamBold,
            Text = tostring(value) .. suffix,
            TextSize = 11,
            TextColor3 = t.Accent,
            ClearTextOnFocus = false,
            Parent = topRow,
        }, {
            Services.Corner(6),
        })
        themeMgr:Bind(valBox, "BackgroundColor3", "Input")
        themeMgr:Bind(valBox, "TextColor3", "Accent")
        local valStroke = Services.Stroke(t.Border, 1, 0.88)
        valStroke.Parent = valBox

        -- Interactive track area
        local hitArea = Services.Create("TextButton", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 0, 1, 2),
            Size = UDim2.new(1, 0, 0, 20),
            Text = "",
            AutoButtonColor = false,
            Parent = card,
        })

        local track = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, 0.5),
            Size = UDim2.new(1, 0, 0, 6),
            BackgroundColor3 = t.Input,
            BorderSizePixel = 0,
            Parent = hitArea,
        }, {
            Services.Corner(99),
        })
        themeMgr:Bind(track, "BackgroundColor3", "Input")

        local initialPct = (value - minVal) / (maxVal - minVal)
        local fill = Services.Create("Frame", {
            Size = UDim2.fromScale(initialPct, 1),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Parent = track,
        }, {
            Services.Corner(99),
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(t),
            }),
        })
        local fillGrad = fill:FindFirstChildOfClass("UIGradient")
        themeMgr:Listen(function(cur)
            if fillGrad and fillGrad.Parent then
                fillGrad.Color = Themes.GradientSequence(cur)
            end
        end)

        local thumb = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(initialPct, 0.5),
            Size = UDim2.fromOffset(14, 14),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 3,
            Parent = track,
        }, {
            Services.Corner(99),
        })
        local thumbStroke = Services.Stroke(t.Accent, 2, 0.15)
        thumbStroke.Parent = thumb
        themeMgr:Bind(thumbStroke, "Color", "Accent")

        -- Floating pill tooltip while scrubbing
        local tooltip = Services.Create("TextLabel", {
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(initialPct, 0, 0, -10),
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = t.Accent,
            BackgroundTransparency = 1,
            TextTransparency = 1,
            Font = Enum.Font.GothamBold,
            Text = tostring(value) .. suffix,
            TextSize = 10,
            TextColor3 = Color3.fromRGB(255, 255, 255),
            ZIndex = 20,
            Parent = track,
        }, {
            Services.Corner(6),
            Services.Padding(0, 7, 0, 7),
        })
        themeMgr:Bind(tooltip, "BackgroundColor3", "Accent")

        local pctSpring = Animation.Spring.new(initialPct, 420, 32, function(p)
            p = Services.Clamp(p, 0, 1)
            fill.Size = UDim2.fromScale(p, 1)
            thumb.Position = UDim2.fromScale(p, 0.5)
            tooltip.Position = UDim2.new(p, 0, 0, -10)
        end)
        ctx.Maid:Give(pctSpring)

        local function setValue(raw, silent, animated)
            local nv = snap(raw)
            local changed = nv ~= value
            value = nv
            local pct = (value - minVal) / (maxVal - minVal)
            valBox.Text = tostring(value) .. suffix
            tooltip.Text = tostring(value) .. suffix
            if animated ~= false then
                pctSpring:SetTarget(pct)
            else
                pctSpring:Snap(pct)
            end
            Helpers.EmitFlag(ctx, options.Flag, value)
            if not silent and changed then
                Services.SpawnCallback(options.Callback, ctx.OnError, value)
            end
        end

        local dragging = false
        local function updateFromX(posX)
            local absX = track.AbsolutePosition.X
            local absW = math.max(1, track.AbsoluteSize.X)
            local pct = Services.Clamp((posX - absX) / absW, 0, 1)
            setValue(minVal + pct * (maxVal - minVal), false, true)
        end

        hitArea.InputBegan:Connect(function(input)
            if isPointerDown(input) then
                dragging = true
                Animation.Tween(thumb, { Size = UDim2.fromOffset(17, 17) }, "Fast")
                Animation.Tween(tooltip, { BackgroundTransparency = 0.05, TextTransparency = 0 }, "Fast")
                Animation.Tween(stroke, { Transparency = themeMgr.Current.BorderStrongTransparency }, "Fast")
                updateFromX(input.Position.X)
            end
        end)

        ctx.Maid:Connect(UIS.InputChanged, function(input)
            if dragging and isPointerMove(input) then
                updateFromX(input.Position.X)
            end
        end)

        ctx.Maid:Connect(UIS.InputEnded, function(input)
            if dragging and isPointerDown(input) then
                dragging = false
                Animation.Tween(thumb, { Size = UDim2.fromOffset(14, 14) }, "Fast")
                Animation.Tween(tooltip, { BackgroundTransparency = 1, TextTransparency = 1 }, 0.22)
                Animation.Tween(stroke, { Transparency = themeMgr.Current.BorderTransparency }, "Fast")
            end
        end)

        valBox.Focused:Connect(function()
            Animation.Tween(valStroke, { Color = themeMgr.Current.Accent, Transparency = 0.2 }, "Fast")
            valBox.Text = tostring(value)
        end)

        valBox.FocusLost:Connect(function()
            Animation.Tween(valStroke, { Color = themeMgr.Current.Border, Transparency = 0.88 }, "Fast")
            local parsed = tonumber((valBox.Text:gsub("[^%d%.%-]", "")))
            if parsed then
                setValue(parsed, false, true)
            else
                valBox.Text = tostring(value) .. suffix
            end
        end)

        local api = {
            Instance = card,
            Get = function() return value end,
            Set = function(_, v, silent) setValue(tonumber(v) or minVal, silent, true) end,
            SetMinMax = function(_, nMin, nMax)
                minVal = tonumber(nMin) or minVal
                maxVal = tonumber(nMax) or maxVal
                setValue(value, true, true)
            end,
            SetVisible = function(_, v) card.Visible = v ~= false end,
        }

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "Slider",
                Get = function() return value end,
                Set = function(v, silent) setValue(tonumber(v) or minVal, silent, false) end,
            })
        end

        registerElement(ctx, {
            Name = options.Name or "Slider",
            Description = options.Description or (tostring(minVal) .. " - " .. tostring(maxVal)),
            Frame = card,
            Flag = options.Flag,
            Value = value,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    --------------------------------------------------------------------------------
    -- DROPDOWN (Single & Multi-Select + Live Search)
    --------------------------------------------------------------------------------
    function Interactive.AddDropdown(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local items = table.clone(options.Options or options.Items or {})
        local multi = options.Multi == true
        local searchable = options.Searchable ~= false and #items > 5
        local expanded = false

        local selected = {}
        if multi then
            if type(options.Default) == "table" then
                for _, v in ipairs(options.Default) do
                    selected[tostring(v)] = true
                end
            end
        else
            if options.Default ~= nil then
                selected = tostring(options.Default)
            elseif #items > 0 and not options.AllowEmpty then
                selected = tostring(items[1])
            else
                selected = ""
            end
        end

        local function formatDisplay()
            if multi then
                local list = {}
                for _, item in ipairs(items) do
                    if selected[tostring(item)] then
                        table.insert(list, tostring(item))
                    end
                end
                if #list == 0 then
                    return options.Placeholder or "None selected"
                elseif #list <= 2 then
                    return table.concat(list, ", ")
                else
                    return list[1] .. ", " .. list[2] .. " +" .. tostring(#list - 2)
                end
            else
                return selected ~= "" and selected or (options.Placeholder or "Select...")
            end
        end

        local card = Services.Create("Frame", {
            Name = "Dropdown_" .. tostring(options.Name or "Dropdown"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 44),
            ClipsDescendants = true,
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        local stroke = Services.Stroke(t.Border, 1, t.BorderTransparency)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local headerBtn = Services.Create("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 44),
            Text = "",
            AutoButtonColor = false,
            Parent = card,
        })

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(0.48, -12, 1, 0),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Dropdown"),
            TextSize = 13,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = headerBtn,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        local valueLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -34, 0.5, 0),
            Size = UDim2.new(0.50, -34, 0, 22),
            Font = Enum.Font.GothamMedium,
            Text = formatDisplay(),
            TextSize = 12,
            TextColor3 = t.TextMuted,
            TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = headerBtn,
        })
        themeMgr:Bind(valueLabel, "TextColor3", "TextMuted")

        local chevBox = Services.Create("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            Parent = headerBtn,
        })
        local chevHolder, chevArms = Icons.BuildChevron(chevBox, t.TextDim, 11, "down")
        for _, arm in ipairs(chevArms) do
            themeMgr:Bind(arm, "BackgroundColor3", "TextDim")
        end

        local body = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 44),
            Size = UDim2.new(1, 0, 1, -44),
            Parent = card,
        }, {
            Services.Padding(0, 8, 8, 8),
        })

        local searchQuery = ""
        local searchBox = nil
        local listTop = 0

        if searchable then
            local sWrap = Services.Create("Frame", {
                BackgroundColor3 = t.Input,
                Size = UDim2.new(1, 0, 0, 28),
                Position = UDim2.fromOffset(0, 0),
                Parent = body,
            }, {
                Services.Corner(7),
                Services.Padding(0, 8, 0, 8),
            })
            themeMgr:Bind(sWrap, "BackgroundColor3", "Input")
            Services.Stroke(t.Border, 1, 0.90).Parent = sWrap
            searchBox = Services.Create("TextBox", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Font = Enum.Font.Gotham,
                PlaceholderText = "Search options...",
                PlaceholderColor3 = t.TextDim,
                Text = "",
                TextSize = 11,
                TextColor3 = t.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false,
                Parent = sWrap,
            })
            themeMgr:Bind(searchBox, "TextColor3", "Text")
            listTop = 34
        end

        local scroll = Services.Create("ScrollingFrame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, listTop),
            Size = UDim2.new(1, 0, 1, -listTop),
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = t.Accent,
            BorderSizePixel = 0,
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Parent = body,
        }, {
            Services.ListLayout(4, Enum.FillDirection.Vertical),
        })
        themeMgr:Bind(scroll, "ScrollBarImageColor3", "Accent")

        local heightSpring = Animation.Spring.new(44, 340, 30, function(h)
            card.Size = UDim2.new(1, 0, 0, math.floor(h + 0.5))
        end)
        ctx.Maid:Give(heightSpring)

        local function computeExpandedHeight(visibleCount)
            local rowH = 30
            local gap = 4
            local listH = math.min(math.max(1, visibleCount) * (rowH + gap), 166)
            return 44 + listTop + listH + 8
        end

        local optionButtons = {}
        local function getVisibleCount()
            local c = 0
            for _, entry in ipairs(optionButtons) do
                if entry.btn.Visible then
                    c += 1
                end
            end
            return c
        end

        local function updateSelectionVisuals()
            local cur = themeMgr.Current
            for _, entry in ipairs(optionButtons) do
                local isSel = multi and (selected[entry.label] == true) or (selected == entry.label)
                entry.check.Visible = isSel
                Animation.Tween(entry.btn, {
                    BackgroundColor3 = isSel and cur.Accent or cur.Input,
                    BackgroundTransparency = isSel and 0.80 or 0.25,
                }, "Fast")
                entry.txt.TextColor3 = isSel and cur.Text or cur.TextMuted
            end
            valueLabel.Text = formatDisplay()
        end

        local function emitSelection(silent)
            Helpers.EmitFlag(ctx, options.Flag, multi and table.clone(selected) or selected)
            if not silent then
                if multi then
                    local arr = {}
                    for _, item in ipairs(items) do
                        if selected[tostring(item)] then
                            table.insert(arr, item)
                        end
                    end
                    Services.SpawnCallback(options.Callback, ctx.OnError, arr, selected)
                else
                    Services.SpawnCallback(options.Callback, ctx.OnError, selected)
                end
            end
        end

        local function rebuildOptions()
            for _, child in ipairs(scroll:GetChildren()) do
                if child:IsA("TextButton") then
                    child:Destroy()
                end
            end
            table.clear(optionButtons)
            local cur = themeMgr.Current

            for idx, rawItem in ipairs(items) do
                local label = tostring(rawItem)
                local isSel = multi and (selected[label] == true) or (selected == label)

                local optBtn = Services.Create("TextButton", {
                    Name = "Opt_" .. idx,
                    BackgroundColor3 = isSel and cur.Accent or cur.Input,
                    BackgroundTransparency = isSel and 0.80 or 0.25,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, -2, 0, 30),
                    Text = "",
                    AutoButtonColor = false,
                    LayoutOrder = idx,
                    Parent = scroll,
                }, {
                    Services.Corner(7),
                })

                local optTxt = Services.Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(10, 0),
                    Size = UDim2.new(1, -34, 1, 0),
                    Font = Enum.Font.GothamMedium,
                    Text = label,
                    TextSize = 12,
                    TextColor3 = isSel and cur.Text or cur.TextMuted,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Parent = optBtn,
                })

                local checkBox = Services.Create("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -9, 0.5, 0),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundTransparency = 1,
                    Visible = isSel,
                    Parent = optBtn,
                })
                Icons.BuildCheck(checkBox, cur.Accent, 11)

                optBtn.MouseButton1Click:Connect(function()
                    if multi then
                        selected[label] = not selected[label] or nil
                        updateSelectionVisuals()
                        emitSelection(false)
                    else
                        selected = label
                        updateSelectionVisuals()
                        emitSelection(false)
                        expanded = false
                        heightSpring:SetTarget(44)
                        Animation.Tween(chevHolder, { Rotation = 0 }, "Fast")
                        Animation.Tween(stroke, { Transparency = themeMgr.Current.BorderTransparency }, "Fast")
                    end
                end)

                table.insert(optionButtons, {
                    btn = optBtn,
                    txt = optTxt,
                    check = checkBox,
                    label = label,
                })
            end
        end

        rebuildOptions()

        if searchBox then
            searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                searchQuery = string.lower(searchBox.Text)
                for _, entry in ipairs(optionButtons) do
                    entry.btn.Visible = (searchQuery == "") or (string.lower(entry.label):find(searchQuery, 1, true) ~= nil)
                end
                if expanded then
                    heightSpring:SetTarget(computeExpandedHeight(getVisibleCount()))
                end
            end)
        end

        local function closeDropdown()
            if not expanded then return end
            expanded = false
            heightSpring:SetTarget(44)
            Animation.Tween(chevHolder, { Rotation = 0 }, "Fast")
            Animation.Tween(stroke, { Transparency = themeMgr.Current.BorderTransparency }, "Fast")
            if ctx.DropdownController and ctx.DropdownController.Active == closeDropdown then
                ctx.DropdownController.Active = nil
            end
        end

        headerBtn.MouseButton1Click:Connect(function()
            if expanded then
                closeDropdown()
            else
                if ctx.DropdownController and ctx.DropdownController.Active and ctx.DropdownController.Active ~= closeDropdown then
                    pcall(ctx.DropdownController.Active)
                end
                expanded = true
                if ctx.DropdownController then
                    ctx.DropdownController.Active = closeDropdown
                end
                heightSpring:SetTarget(computeExpandedHeight(getVisibleCount()))
                Animation.Tween(chevHolder, { Rotation = 180 }, "Fast")
                Animation.Tween(stroke, { Transparency = themeMgr.Current.BorderStrongTransparency }, "Fast")
            end
        end)

        ctx.Maid:Connect(UIS.InputBegan, function(input)
            if not expanded or not isPointerDown(input) then return end
            local p = input.Position
            local ap, as = card.AbsolutePosition, card.AbsoluteSize
            if p.X < ap.X or p.X > ap.X + as.X or p.Y < ap.Y or p.Y > ap.Y + as.Y then
                closeDropdown()
            end
        end)

        themeMgr:Listen(function()
            updateSelectionVisuals()
        end)

        local api = {
            Instance = card,
            Get = function()
                if multi then
                    local arr = {}
                    for _, item in ipairs(items) do
                        if selected[tostring(item)] then
                            table.insert(arr, item)
                        end
                    end
                    return arr
                end
                return selected
            end,
            Set = function(_, val, silent)
                if multi then
                    selected = {}
                    if type(val) == "table" then
                        for k, v in pairs(val) do
                            if type(k) == "number" then
                                selected[tostring(v)] = true
                            elseif v == true then
                                selected[tostring(k)] = true
                            end
                        end
                    end
                else
                    selected = tostring(val or "")
                end
                updateSelectionVisuals()
                emitSelection(silent)
            end,
            Refresh = function(_, newItems, keepSelection)
                items = table.clone(newItems or {})
                if not keepSelection then
                    selected = multi and {} or (items[1] and tostring(items[1]) or "")
                end
                rebuildOptions()
                valueLabel.Text = formatDisplay()
                if expanded then
                    heightSpring:SetTarget(computeExpandedHeight(getVisibleCount()))
                end
            end,
            SetVisible = function(_, v) card.Visible = v ~= false end,
        }

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "Dropdown",
                Get = function() return multi and selected or selected end,
                Set = function(v, silent) api:Set(v, silent) end,
            })
        end

        registerElement(ctx, {
            Name = options.Name or "Dropdown",
            Description = options.Description or "Select option",
            Frame = card,
            Flag = options.Flag,
            Value = multi and table.clone(selected) or selected,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    --------------------------------------------------------------------------------
    -- INPUT BOX
    --------------------------------------------------------------------------------
    function Interactive.AddInput(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local value = tostring(options.Default or "")
        local numericOnly = options.Numeric == true
        local fireOnChange = options.OnChange == true

        local card = Services.Create("Frame", {
            Name = "Input_" .. tostring(options.Name or "Input"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 62),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
            Services.Padding(9, 12, 9, 12),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        local stroke = Services.Stroke(t.Border, 1, t.BorderTransparency)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Input"),
            TextSize = 12,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = card,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        local boxWrap = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 26),
            BackgroundColor3 = t.Input,
            Parent = card,
        }, {
            Services.Corner(7),
            Services.Padding(0, 9, 0, 9),
        })
        themeMgr:Bind(boxWrap, "BackgroundColor3", "Input")
        local boxStroke = Services.Stroke(t.Border, 1, 0.88)
        boxStroke.Parent = boxWrap

        local box = Services.Create("TextBox", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Font = Enum.Font.Gotham,
            PlaceholderText = options.Placeholder or "Type here...",
            PlaceholderColor3 = t.TextDim,
            Text = value,
            TextSize = 12,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = options.ClearOnFocus == true,
            Parent = boxWrap,
        })
        themeMgr:Bind(box, "TextColor3", "Text")
        themeMgr:Bind(box, "PlaceholderColor3", "TextDim")

        local function setValue(text, silent)
            local str = tostring(text or "")
            if numericOnly then
                str = str:gsub("[^%d%.%-]", "")
            end
            value = str
            box.Text = str
            Helpers.EmitFlag(ctx, options.Flag, value)
            if not silent then
                Services.SpawnCallback(options.Callback, ctx.OnError, value)
            end
        end

        box.Focused:Connect(function()
            Animation.Tween(boxStroke, { Color = themeMgr.Current.Accent, Transparency = 0.2 }, "Fast")
        end)

        if fireOnChange then
            box:GetPropertyChangedSignal("Text"):Connect(function()
                if numericOnly then
                    local cleaned = box.Text:gsub("[^%d%.%-]", "")
                    if cleaned ~= box.Text then
                        box.Text = cleaned
                    end
                end
                value = box.Text
                Services.SpawnCallback(options.Callback, ctx.OnError, value)
            end)
        end

        box.FocusLost:Connect(function(enterPressed)
            Animation.Tween(boxStroke, { Color = themeMgr.Current.Border, Transparency = 0.88 }, "Fast")
            if not fireOnChange then
                if options.EnterOnly and not enterPressed then
                    return
                end
                setValue(box.Text, false)
            end
        end)

        local api = {
            Instance = card,
            Get = function() return value end,
            Set = function(_, txt, silent) setValue(txt, silent) end,
            SetVisible = function(_, v) card.Visible = v ~= false end,
        }

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "Input",
                Get = function() return value end,
                Set = function(v, silent) setValue(v, silent) end,
            })
        end

        registerElement(ctx, {
            Name = options.Name or "Input",
            Description = options.Placeholder or "Text input",
            Frame = card,
            Flag = options.Flag,
            Value = value,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    --------------------------------------------------------------------------------
    -- KEYBIND RECORDER (Keyboard + Mouse + Toggle / Hold / Always)
    --------------------------------------------------------------------------------
    function Interactive.AddKeybind(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local bound = options.Default or Enum.KeyCode.None
        local mode = options.Mode or "Toggle" -- Toggle | Hold | Always
        local listening = false
        local activeState = false

        local function keyName(k)
            if typeof(k) == "EnumItem" then
                if k == Enum.KeyCode.None then
                    return "None"
                end
                return k.Name:gsub("RightControl", "RCtrl"):gsub("LeftControl", "LCtrl"):gsub("RightShift", "RShift"):gsub("LeftShift", "LShift")
            end
            return tostring(k or "None")
        end

        local card = Services.Create("Frame", {
            Name = "Keybind_" .. tostring(options.Name or "Keybind"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 40),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
            Services.Padding(0, 12, 0, 12),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        Services.Stroke(t.Border, 1, t.BorderTransparency).Parent = card

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -96, 1, 0),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Keybind"),
            TextSize = 13,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = card,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        local keyBtn = Services.Create("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(0, 24),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = t.Input,
            Font = Enum.Font.GothamBold,
            Text = keyName(bound),
            TextSize = 11,
            TextColor3 = t.Accent,
            AutoButtonColor = false,
            Parent = card,
        }, {
            Services.Corner(6),
            Services.Padding(0, 10, 0, 10),
        })
        themeMgr:Bind(keyBtn, "BackgroundColor3", "Input")
        themeMgr:Bind(keyBtn, "TextColor3", "Accent")
        local keyStroke = Services.Stroke(t.Border, 1, 0.85)
        keyStroke.Parent = keyBtn

        local hudId = tostring(options.Flag or (options.Name or "Keybind")) .. "_kb"
        if ctx.KeybindHUD then
            ctx.KeybindHUD:Register(hudId, options.Name or "Keybind", bound, mode, activeState)
        end

        local function setKey(newKey, silent)
            bound = newKey or Enum.KeyCode.None
            keyBtn.Text = keyName(bound)
            Helpers.EmitFlag(ctx, options.Flag, bound)
            if ctx.KeybindHUD then
                ctx.KeybindHUD:Update(hudId, bound, activeState)
            end
            if not silent then
                Services.SpawnCallback(options.ChangedCallback, ctx.OnError, bound)
            end
        end

        keyBtn.MouseButton1Click:Connect(function()
            if listening then
                return
            end
            listening = true
            keyBtn.Text = "..."
            Animation.Tween(keyStroke, { Color = themeMgr.Current.Accent, Transparency = 0.1 }, "Fast")
        end)

        ctx.Maid:Connect(UIS.InputBegan, function(input, gameProcessed)
            if listening then
                if input.KeyCode == Enum.KeyCode.Escape then
                    listening = false
                    keyBtn.Text = keyName(bound)
                    Animation.Tween(keyStroke, { Color = themeMgr.Current.Border, Transparency = 0.85 }, "Fast")
                    return
                end
                if input.KeyCode == Enum.KeyCode.Backspace then
                    listening = false
                    setKey(Enum.KeyCode.None, false)
                    Animation.Tween(keyStroke, { Color = themeMgr.Current.Border, Transparency = 0.85 }, "Fast")
                    return
                end
                if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
                    listening = false
                    setKey(input.KeyCode, false)
                    Animation.Tween(keyStroke, { Color = themeMgr.Current.Border, Transparency = 0.85 }, "Fast")
                elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.MouseButton3 then
                    listening = false
                    setKey(input.UserInputType, false)
                    Animation.Tween(keyStroke, { Color = themeMgr.Current.Border, Transparency = 0.85 }, "Fast")
                end
                return
            end

            if gameProcessed or bound == Enum.KeyCode.None then
                return
            end
            local matched = (input.KeyCode == bound) or (input.UserInputType == bound)
            if matched then
                if mode == "Hold" then
                    activeState = true
                    if ctx.KeybindHUD then ctx.KeybindHUD:Update(hudId, bound, true) end
                    Services.SpawnCallback(options.Callback, ctx.OnError, true)
                elseif mode == "Always" then
                    Services.SpawnCallback(options.Callback, ctx.OnError, true)
                else
                    activeState = not activeState
                    if ctx.KeybindHUD then ctx.KeybindHUD:Update(hudId, bound, activeState) end
                    Services.SpawnCallback(options.Callback, ctx.OnError, activeState)
                end
            end
        end)

        ctx.Maid:Connect(UIS.InputEnded, function(input)
            if mode == "Hold" and bound ~= Enum.KeyCode.None then
                if input.KeyCode == bound or input.UserInputType == bound then
                    if activeState then
                        activeState = false
                        if ctx.KeybindHUD then ctx.KeybindHUD:Update(hudId, bound, false) end
                        Services.SpawnCallback(options.Callback, ctx.OnError, false)
                    end
                end
            end
        end)

        local api = {
            Instance = card,
            Get = function() return bound end,
            Set = function(_, k, silent) setKey(k, silent) end,
            IsActive = function() return activeState end,
            SetVisible = function(_, v) card.Visible = v ~= false end,
        }

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "Keybind",
                Get = function() return bound end,
                Set = function(v, silent) setKey(v, silent) end,
            })
        end

        registerElement(ctx, {
            Name = options.Name or "Keybind",
            Description = "Bind key (" .. mode .. ")",
            Frame = card,
            Flag = options.Flag,
            Value = bound,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    --------------------------------------------------------------------------------
    -- COLOR PICKER (HSV SV-Square + Hue Bar + Hex Input + Rainbow Toggle)
    --------------------------------------------------------------------------------
    function Interactive.AddColorPicker(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local color = typeof(options.Default) == "Color3" and options.Default or Color3.fromRGB(139, 92, 246)
        local hasAlpha = options.Alpha == true
        local alpha = Services.Clamp(tonumber(options.DefaultAlpha) or 1, 0, 1)
        local presetColors = options.Presets or {
            Color3.fromRGB(139, 92, 246),
            Color3.fromRGB(56, 189, 248),
            Color3.fromRGB(52, 211, 153),
            Color3.fromRGB(251, 191, 36),
            Color3.fromRGB(244, 63, 94),
            Color3.fromRGB(217, 70, 239),
            Color3.fromRGB(255, 255, 255),
        }
        local h, s, v = color:ToHSV()
        local expanded = false
        local rainbow = false
        local expandedH = hasAlpha and 262 or 236

        local card = Services.Create("Frame", {
            Name = "ColorPicker_" .. tostring(options.Name or "Color"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 40),
            ClipsDescendants = true,
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        local stroke = Services.Stroke(t.Border, 1, t.BorderTransparency)
        stroke.Parent = card
        themeMgr:Bind(stroke, "Color", "Border")

        local headerBtn = Services.Create("TextButton", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 40),
            Text = "",
            AutoButtonColor = false,
            Parent = card,
        })

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -120, 1, 0),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Color"),
            TextSize = 13,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            Parent = headerBtn,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        local hexBadge = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -50, 0.5, 0),
            Size = UDim2.fromOffset(62, 18),
            Font = Enum.Font.GothamMedium,
            Text = Services.ColorToHex(color),
            TextSize = 11,
            TextColor3 = t.TextDim,
            TextXAlignment = Enum.TextXAlignment.Right,
            Parent = headerBtn,
        })
        themeMgr:Bind(hexBadge, "TextColor3", "TextDim")

        local swatch = Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(30, 18),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            Parent = headerBtn,
        }, {
            Services.Corner(6),
        })
        Services.Stroke(Color3.fromRGB(255, 255, 255), 1, 0.72).Parent = swatch

        -- Expanded picker body
        local body = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 40),
            Size = UDim2.new(1, 0, 0, expandedH - 40),
            Parent = card,
        }, {
            Services.Padding(2, 12, 12, 12),
        })

        -- Saturation/Value square (pure layered UIGradient, zero external image needed!)
        local svSquare = Services.Create("TextButton", {
            Size = UDim2.new(1, -28, 0, 114),
            Position = UDim2.fromOffset(0, 0),
            BackgroundColor3 = Color3.fromHSV(h, 1, 1),
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            Parent = body,
        }, {
            Services.Corner(8),
        })

        -- White horizontal gradient (saturation)
        Services.Create("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Parent = svSquare,
        }, {
            Services.Corner(8),
            Services.Create("UIGradient", {
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }),
        })

        -- Black vertical gradient (value)
        Services.Create("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BorderSizePixel = 0,
            ZIndex = 2,
            Parent = svSquare,
        }, {
            Services.Corner(8),
            Services.Create("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(1, 0),
                }),
            }),
        })

        local svCursor = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(s, 1 - v),
            Size = UDim2.fromOffset(12, 12),
            BackgroundColor3 = color,
            ZIndex = 4,
            Parent = svSquare,
        }, {
            Services.Corner(99),
        })
        Services.Stroke(Color3.fromRGB(255, 255, 255), 2, 0).Parent = svCursor

        -- Hue slider bar
        local hueBar = Services.Create("TextButton", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, 0, 0, 0),
            Size = UDim2.new(0, 18, 0, 114),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Parent = body,
        }, {
            Services.Corner(8),
            Services.Create("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
                    ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
                    ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
                    ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
                    ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
                    ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
                    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
                }),
            }),
        })

        local hueCursor = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, h, 0),
            Size = UDim2.new(1, 4, 0, 5),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Parent = hueBar,
        }, {
            Services.Corner(3),
        })

        -- Bottom row: Hex input + Rainbow toggle
        local bottomRow = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 124),
            Size = UDim2.new(1, 0, 0, 28),
            Parent = body,
        })

        local hexInput = Services.Create("TextBox", {
            Size = UDim2.new(0.58, -4, 1, 0),
            BackgroundColor3 = t.Input,
            Font = Enum.Font.GothamSemibold,
            Text = Services.ColorToHex(color),
            PlaceholderText = "#8B5CF6",
            TextSize = 11,
            TextColor3 = t.Text,
            ClearTextOnFocus = false,
            Parent = bottomRow,
        }, {
            Services.Corner(7),
        })
        themeMgr:Bind(hexInput, "BackgroundColor3", "Input")
        themeMgr:Bind(hexInput, "TextColor3", "Text")
        Services.Stroke(t.Border, 1, 0.88).Parent = hexInput

        local rbBtn = Services.Create("TextButton", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.new(0.42, -4, 1, 0),
            BackgroundColor3 = t.Input,
            Font = Enum.Font.GothamSemibold,
            Text = "Rainbow",
            TextSize = 11,
            TextColor3 = t.TextMuted,
            AutoButtonColor = false,
            Parent = bottomRow,
        }, {
            Services.Corner(7),
        })
        Services.Stroke(t.Border, 1, 0.88).Parent = rbBtn

        local heightSpring = Animation.Spring.new(40, 340, 30, function(ht)
            card.Size = UDim2.new(1, 0, 0, math.floor(ht + 0.5))
        end)
        ctx.Maid:Give(heightSpring)

        local function applyColor(silent)
            color = Color3.fromHSV(h, s, v)
            local hex = Services.ColorToHex(color)
            swatch.BackgroundColor3 = color
            svSquare.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
            svCursor.Position = UDim2.fromScale(s, 1 - v)
            svCursor.BackgroundColor3 = color
            hueCursor.Position = UDim2.new(0.5, 0, h, 0)
            hexBadge.Text = hex
            hexInput.Text = hex
            Helpers.EmitFlag(ctx, options.Flag, color)
            if not silent then
                Services.SpawnCallback(options.Callback, ctx.OnError, color)
            end
        end

        local dragSV, dragHue = false, false
        local function updateSV(pos)
            local ap = svSquare.AbsolutePosition
            local as = svSquare.AbsoluteSize
            s = Services.Clamp((pos.X - ap.X) / math.max(1, as.X), 0, 1)
            v = 1 - Services.Clamp((pos.Y - ap.Y) / math.max(1, as.Y), 0, 1)
            applyColor(false)
        end
        local function updateHue(pos)
            local ap = hueBar.AbsolutePosition
            local as = hueBar.AbsoluteSize
            h = Services.Clamp((pos.Y - ap.Y) / math.max(1, as.Y), 0, 1)
            applyColor(false)
        end

        svSquare.InputBegan:Connect(function(input)
            if isPointerDown(input) then
                rainbow = false
                dragSV = true
                updateSV(input.Position)
            end
        end)
        hueBar.InputBegan:Connect(function(input)
            if isPointerDown(input) then
                rainbow = false
                dragHue = true
                updateHue(input.Position)
            end
        end)
        ctx.Maid:Connect(UIS.InputChanged, function(input)
            if isPointerMove(input) then
                if dragSV then updateSV(input.Position) end
                if dragHue then updateHue(input.Position) end
            end
        end)
        ctx.Maid:Connect(UIS.InputEnded, function(input)
            if isPointerDown(input) then
                dragSV = false
                dragHue = false
            end
        end)

        hexInput.FocusLost:Connect(function()
            local parsed = Services.HexToColor(hexInput.Text)
            if parsed then
                rainbow = false
                h, s, v = parsed:ToHSV()
                applyColor(false)
            else
                hexInput.Text = Services.ColorToHex(color)
            end
        end)

        local rainbowConn = nil
        rbBtn.MouseButton1Click:Connect(function()
            rainbow = not rainbow
            rbBtn.TextColor3 = rainbow and themeMgr.Current.Accent or themeMgr.Current.TextMuted
            rbBtn.Text = rainbow and "Rainbow ✓" or "Rainbow"
            if rainbow and not rainbowConn and Services.RunService then
                rainbowConn = Services.RunService.Heartbeat:Connect(function(dt)
                    if not rainbow then
                        if rainbowConn then
                            rainbowConn:Disconnect()
                            rainbowConn = nil
                        end
                        return
                    end
                    h = (h + dt * 0.22) % 1
                    applyColor(false)
                end)
                ctx.Maid:Give(rainbowConn)
            end
        end)

        -- Preset swatches strip
        local presetRow = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, hasAlpha and 182 or 158),
            Size = UDim2.new(1, 0, 0, 20),
            Parent = body,
        }, {
            Services.ListLayout(6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        for idx, pCol in ipairs(presetColors) do
            local dot = Services.Create("TextButton", {
                BackgroundColor3 = pCol,
                Size = UDim2.fromOffset(18, 18),
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = idx,
                Parent = presetRow,
            }, {
                Services.Corner(99),
            })
            Services.Stroke(Color3.fromRGB(255, 255, 255), 1, 0.72).Parent = dot
            dot.MouseButton1Click:Connect(function()
                rainbow = false
                h, s, v = pCol:ToHSV()
                applyColor(false)
            end)
        end

        -- Optional Alpha / Opacity bar
        local alphaFill, alphaThumb
        if hasAlpha then
            local alphaBar = Services.Create("TextButton", {
                Position = UDim2.fromOffset(0, 158),
                Size = UDim2.new(1, 0, 0, 14),
                BackgroundColor3 = t.Input,
                Text = "",
                AutoButtonColor = false,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                Parent = body,
            }, {
                Services.Corner(99),
            })
            alphaFill = Services.Create("Frame", {
                Size = UDim2.fromScale(alpha, 1),
                BackgroundColor3 = color,
                BorderSizePixel = 0,
                Parent = alphaBar,
            }, {
                Services.Corner(99),
            })
            alphaThumb = Services.Create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(alpha, 0.5),
                Size = UDim2.fromOffset(10, 14),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BorderSizePixel = 0,
                ZIndex = 3,
                Parent = alphaBar,
            }, {
                Services.Corner(4),
            })
            local dragAlpha = false
            local function updateAlpha(pos)
                local ap = alphaBar.AbsolutePosition
                local as = alphaBar.AbsoluteSize
                alpha = Services.Clamp((pos.X - ap.X) / math.max(1, as.X), 0, 1)
                alphaFill.Size = UDim2.fromScale(alpha, 1)
                alphaFill.BackgroundColor3 = color
                alphaThumb.Position = UDim2.fromScale(alpha, 0.5)
                swatch.BackgroundTransparency = 1 - alpha
                Services.SpawnCallback(options.Callback, ctx.OnError, color, alpha)
            end
            alphaBar.InputBegan:Connect(function(inp)
                if isPointerDown(inp) then
                    dragAlpha = true
                    updateAlpha(inp.Position)
                end
            end)
            ctx.Maid:Connect(UIS.InputChanged, function(inp)
                if dragAlpha and isPointerMove(inp) then updateAlpha(inp.Position) end
            end)
            ctx.Maid:Connect(UIS.InputEnded, function(inp)
                if isPointerDown(inp) then dragAlpha = false end
            end)
        end

        headerBtn.MouseButton1Click:Connect(function()
            expanded = not expanded
            heightSpring:SetTarget(expanded and expandedH or 40)
            Animation.Tween(stroke, { Transparency = expanded and themeMgr.Current.BorderStrongTransparency or themeMgr.Current.BorderTransparency }, "Fast")
        end)

        local api = {
            Instance = card,
            Get = function() return color, alpha end,
            GetAlpha = function() return alpha end,
            SetAlpha = function(_, a, silent)
                alpha = Services.Clamp(tonumber(a) or 1, 0, 1)
                swatch.BackgroundTransparency = 1 - alpha
                if not silent then
                    Services.SpawnCallback(options.Callback, ctx.OnError, color, alpha)
                end
            end,
            Set = function(_, newColor, silent)
                if typeof(newColor) == "Color3" then
                    h, s, v = newColor:ToHSV()
                    applyColor(silent)
                end
            end,
            SetVisible = function(_, vis) card.Visible = vis ~= false end,
        }

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "ColorPicker",
                Get = function()
                    if hasAlpha then
                        return { __type = "Color3A", color = color, alpha = alpha }
                    end
                    return color
                end,
                Set = function(c, silent)
                    if type(c) == "table" and c.__type == "Color3A" then
                        if typeof(c.color) == "Color3" then
                            api:Set(c.color, silent)
                        end
                        if c.alpha ~= nil then
                            api:SetAlpha(c.alpha, silent)
                        end
                    else
                        api:Set(c, silent)
                    end
                end,
            })
        end

        registerElement(ctx, {
            Name = options.Name or "Color",
            Description = "Color picker",
            Frame = card,
            Flag = options.Flag,
            Value = color,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    return Interactive
end

-- ── Module: components/Extras ─────────────────────────────────────────
__AkyrisModules["components/Extras"] = function(require)
    --[[
        Akyris Hub UI — Extra Telemetry & Navigation Components (Private / Internal)
        Provides ProgressBar (spring gradient bar), StatCard (live KPI tile),
        and Segmented control (sliding pill selector).
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")
    local Themes = require("core/Themes")
    local Helpers = require("components/Helpers")

    local Extras = {}

    --------------------------------------------------------------------------------
    -- PROGRESS BAR (Spring-animated gradient telemetry bar)
    --------------------------------------------------------------------------------
    function Extras.AddProgressBar(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local maxVal = math.max(0.0001, tonumber(options.Max) or 100)
        local value = Services.Clamp(tonumber(options.Value or options.Default) or 0, 0, maxVal)
        local suffix = tostring(options.Suffix or "")
        local showPercent = options.ShowPercent ~= false
        local customColor = options.Color

        local card = Services.Create("Frame", {
            Name = "ProgressBar_" .. tostring(options.Name or "Progress"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 48),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
            Services.Padding(9, 12, 10, 12),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        Services.Stroke(t.Border, 1, t.BorderTransparency).Parent = card

        local top = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            Parent = card,
        })

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -90, 1, 0),
            Font = Enum.Font.GothamSemibold,
            Text = tostring(options.Name or "Progress"),
            TextSize = 12,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = top,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "Text")

        local function formatReadout(v, m, override)
            if override ~= nil then
                return tostring(override)
            end
            if showPercent then
                return string.format("%d%%", math.floor((v / m) * 100 + 0.5))
            end
            return tostring(Services.Round(v, 1)) .. " / " .. tostring(Services.Round(m, 1)) .. suffix
        end

        local readout = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.fromOffset(88, 16),
            Font = Enum.Font.GothamBold,
            Text = formatReadout(value, maxVal, options.Text),
            TextSize = 11,
            TextColor3 = customColor or t.Accent,
            TextXAlignment = Enum.TextXAlignment.Right,
            Parent = top,
        })
        if not customColor then
            themeMgr:Bind(readout, "TextColor3", "Accent")
        end

        local track = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 7),
            BackgroundColor3 = t.Input,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            Parent = card,
        }, {
            Services.Corner(99),
        })
        themeMgr:Bind(track, "BackgroundColor3", "Input")

        local initPct = Services.Clamp(value / maxVal, 0, 1)
        local fill = Services.Create("Frame", {
            Size = UDim2.fromScale(initPct, 1),
            BackgroundColor3 = customColor or Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Parent = track,
        }, {
            Services.Corner(99),
        })

        if not customColor then
            local fillGrad = Services.Create("UIGradient", {
                Color = Themes.GradientSequence(t),
                Parent = fill,
            })
            themeMgr:Listen(function(cur)
                if fillGrad and fillGrad.Parent then
                    fillGrad.Color = Themes.GradientSequence(cur)
                end
            end)
        end

        local spring = Animation.Spring.new(initPct, 280, 26, function(p)
            fill.Size = UDim2.fromScale(Services.Clamp(p, 0, 1), 1)
        end)
        ctx.Maid:Give(spring)

        local api = {
            Instance = card,
            Get = function() return value, maxVal end,
            Set = function(_, newVal, newMax, customText)
                if newMax ~= nil then
                    maxVal = math.max(0.0001, tonumber(newMax) or maxVal)
                end
                value = Services.Clamp(tonumber(newVal) or 0, 0, maxVal)
                readout.Text = formatReadout(value, maxVal, customText)
                spring:SetTarget(value / maxVal)
            end,
            SetColor = function(_, col)
                if typeof(col) == "Color3" then
                    fill.BackgroundColor3 = col
                    readout.TextColor3 = col
                end
            end,
            SetVisible = function(_, vis)
                card.Visible = vis ~= false
            end,
        }

        Helpers.RegisterElement(ctx, {
            Name = options.Name or "Progress Bar",
            Description = "Live progress indicator",
            Frame = card,
            Flag = options.Flag,
            Value = value,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    --------------------------------------------------------------------------------
    -- STAT CARD (Live KPI Telemetry Card)
    --------------------------------------------------------------------------------
    function Extras.AddStatCard(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local accentCol = options.Color or t.Accent

        local card = Services.Create("Frame", {
            Name = "StatCard_" .. tostring(options.Name or "Stat"),
            BackgroundColor3 = t.SurfaceElevated,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 62),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        }, {
            Services.Corner(10),
            Services.Padding(10, 12, 10, 12),
        })
        themeMgr:Bind(card, "BackgroundColor3", "SurfaceElevated")
        Services.Stroke(t.Border, 1, t.BorderTransparency).Parent = card

        local leftOffset = 0
        if options.Icon then
            local iconBox = Services.Create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.fromOffset(36, 36),
                BackgroundColor3 = accentCol,
                BackgroundTransparency = 0.85,
                Parent = card,
            }, {
                Services.Corner(9),
            })
            Services.Stroke(accentCol, 1, 0.65).Parent = iconBox
            local ico = Icons.Render(iconBox, options.Icon, accentCol, 16, 3)
            if not options.Color then
                themeMgr:Bind(iconBox, "BackgroundColor3", "Accent")
                if ico and ico:IsA("TextLabel") then
                    themeMgr:Bind(ico, "TextColor3", "Accent")
                end
            end
            leftOffset = 48
        end

        local titleLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(leftOffset, 2),
            Size = UDim2.new(1, -leftOffset - 64, 0, 14),
            Font = Enum.Font.GothamMedium,
            Text = tostring(options.Name or "Metric"),
            TextSize = 11,
            TextColor3 = t.TextDim,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = card,
        })
        themeMgr:Bind(titleLabel, "TextColor3", "TextDim")

        local valLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(leftOffset, 18),
            Size = UDim2.new(1, -leftOffset - 64, 0, 24),
            Font = Enum.Font.GothamBold,
            Text = tostring(options.Value or "0"),
            TextSize = 20,
            TextColor3 = t.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = card,
        })
        themeMgr:Bind(valLabel, "TextColor3", "Text")

        local deltaBadge = Services.Create("TextLabel", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = options.DeltaColor or t.Success,
            BackgroundTransparency = 0.84,
            Font = Enum.Font.GothamBold,
            Text = options.Delta and tostring(options.Delta) or "",
            TextSize = 10,
            TextColor3 = options.DeltaColor or t.Success,
            Visible = options.Delta ~= nil and options.Delta ~= "",
            Parent = card,
        }, {
            Services.Corner(6),
            Services.Padding(0, 7, 0, 7),
        })

        local api = {
            Instance = card,
            Set = function(_, newValue, newDelta, deltaColor)
                if newValue ~= nil then
                    valLabel.Text = tostring(newValue)
                end
                if newDelta ~= nil then
                    deltaBadge.Text = tostring(newDelta)
                    deltaBadge.Visible = newDelta ~= ""
                    if deltaColor then
                        deltaBadge.BackgroundColor3 = deltaColor
                        deltaBadge.TextColor3 = deltaColor
                    end
                end
            end,
            SetTitle = function(_, txt)
                titleLabel.Text = tostring(txt or "")
            end,
            SetVisible = function(_, vis)
                card.Visible = vis ~= false
            end,
        }

        Helpers.RegisterElement(ctx, {
            Name = options.Name or "Stat Card",
            Description = "Live KPI readout",
            Frame = card,
            Flag = options.Flag,
            Value = options.Value,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    --------------------------------------------------------------------------------
    -- SEGMENTED CONTROL (Animated sliding pill selector)
    --------------------------------------------------------------------------------
    function Extras.AddSegmented(container, ctx, options)
        options = options or {}
        local themeMgr = ctx.Theme
        local t = themeMgr.Current
        local items = table.clone(options.Options or { "Option A", "Option B" })
        if #items == 0 then
            items = { "Default" }
        end
        local count = #items
        local selectedIdx = 1
        if options.Default ~= nil then
            for i, item in ipairs(items) do
                if tostring(item) == tostring(options.Default) or i == options.Default then
                    selectedIdx = i
                    break
                end
            end
        end
        local value = tostring(items[selectedIdx])

        local hasTitle = options.Name and options.Name ~= ""
        local wrap = Services.Create("Frame", {
            Name = "Segmented_" .. tostring(options.Name or "Seg"),
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, hasTitle and 56 or 34),
            LayoutOrder = ctx.NextOrder(),
            Parent = container,
        })

        if hasTitle then
            local titleLbl = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 18),
                Font = Enum.Font.GothamSemibold,
                Text = tostring(options.Name),
                TextSize = 12,
                TextColor3 = t.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                Parent = wrap,
            })
            themeMgr:Bind(titleLbl, "TextColor3", "Text")
        end

        local track = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = t.Input,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            Parent = wrap,
        }, {
            Services.Corner(9),
            Services.Padding(3, 3, 3, 3),
        })
        themeMgr:Bind(track, "BackgroundColor3", "Input")
        Services.Stroke(t.Border, 1, 0.90).Parent = track

        local pill = Services.Create("Frame", {
            Name = "ActivePill",
            Size = UDim2.new(1 / count, 0, 1, 0),
            Position = UDim2.fromScale((selectedIdx - 1) / count, 0),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 2,
            Parent = track,
        }, {
            Services.Corner(7),
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(t),
            }),
        })
        local pillGrad = pill:FindFirstChildOfClass("UIGradient")
        themeMgr:Listen(function(cur)
            if pillGrad and pillGrad.Parent then
                pillGrad.Color = Themes.GradientSequence(cur)
            end
        end)

        local pillSpring = Animation.Spring.new((selectedIdx - 1) / count, 380, 28, function(xScale)
            pill.Position = UDim2.fromScale(xScale, 0)
        end)
        ctx.Maid:Give(pillSpring)

        local btns = {}
        local function updateVisuals(silent)
            local cur = themeMgr.Current
            for i, b in ipairs(btns) do
                Animation.Tween(b, {
                    TextColor3 = (i == selectedIdx) and Color3.fromRGB(255, 255, 255) or cur.TextMuted,
                }, "Fast")
            end
            pillSpring:SetTarget((selectedIdx - 1) / count)
            value = tostring(items[selectedIdx])
            Helpers.EmitFlag(ctx, options.Flag, value)
            if not silent then
                Services.SpawnCallback(options.Callback, ctx.OnError, value, selectedIdx)
            end
        end

        for i, item in ipairs(items) do
            local btn = Services.Create("TextButton", {
                BackgroundTransparency = 1,
                Position = UDim2.fromScale((i - 1) / count, 0),
                Size = UDim2.new(1 / count, 0, 1, 0),
                Font = Enum.Font.GothamSemibold,
                Text = tostring(item),
                TextSize = 11,
                TextColor3 = (i == selectedIdx) and Color3.fromRGB(255, 255, 255) or t.TextMuted,
                AutoButtonColor = false,
                ZIndex = 3,
                Parent = track,
            })
            btn.MouseButton1Click:Connect(function()
                if selectedIdx ~= i then
                    selectedIdx = i
                    updateVisuals(false)
                end
            end)
            table.insert(btns, btn)
        end

        themeMgr:Listen(function(cur)
            for i, b in ipairs(btns) do
                b.TextColor3 = (i == selectedIdx) and Color3.fromRGB(255, 255, 255) or cur.TextMuted
            end
        end)

        local api = {
            Instance = wrap,
            Get = function() return value, selectedIdx end,
            Set = function(_, valOrIdx, silent)
                for i, item in ipairs(items) do
                    if tostring(item) == tostring(valOrIdx) or i == valOrIdx then
                        selectedIdx = i
                        updateVisuals(silent)
                        return
                    end
                end
            end,
            SetVisible = function(_, vis)
                wrap.Visible = vis ~= false
            end,
        }

        if options.Flag and ctx.Config then
            ctx.Config:Register(options.Flag, {
                Type = "Segmented",
                Get = function() return value end,
                Set = function(v, silent) api:Set(v, silent) end,
            })
        end

        Helpers.RegisterElement(ctx, {
            Name = options.Name or "Segmented",
            Description = table.concat(items, " / "),
            Frame = wrap,
            Flag = options.Flag,
            Value = value,
            Tooltip = options.Tooltip,
            DependsOn = options.DependsOn,
            API = api,
        })
        return api
    end

    return Extras
end

-- ── Module: Akyris ─────────────────────────────────────────
__AkyrisModules["Akyris"] = function(require)
    --[[
        ╔══════════════════════════════════════════════════════════════╗
        ║                       AKYRIS HUB UI                          ║
        ║        Private Internal Roblox Luau UI Library               ║
        ║            Exclusively for Akyris Hub (Not Public)           ║
        ╚══════════════════════════════════════════════════════════════╝
    ]]

    local Services = require("core/Services")
    local Animation = require("core/Animation")
    local Icons = require("core/Icons")
    local Themes = require("core/Themes")
    local DragResize = require("features/DragResize")
    local Config = require("features/Config")
    local Notify = require("features/Notify")
    local KeySystem = require("features/KeySystem")
    local Tooltip = require("features/Tooltip")
    local KeybindHUD = require("features/KeybindHUD")
    local Loader = require("features/Loader")
    local ColorPopover = require("features/ColorPopover")
    local Basic = require("components/Basic")
    local Interactive = require("components/Interactive")
    local Extras = require("components/Extras")

    local Akyris = {
        Icons = Icons,
        Themes = Themes.Presets,
        ThemeOrder = Themes.Order,
        ColorPresets = Themes.ColorPresets,
        ColorOrder = Themes.ColorOrder,
        Name = "Akyris Hub UI",
        DefaultTheme = "Red",
        DefaultColorPreset = "Red Gradient",
        DefaultLogo = Icons.DefaultLogo,
        DefaultConfigFolder = "AkyrisUI",
        Flags = {},
        Elements = {},
    }

    function Akyris.SetDefaultTheme(name)
        if type(name) == "string" and Themes.Presets[name] then
            Akyris.DefaultTheme = name
            return true
        end
        return false
    end

    local function putFirst(list, value)
        for index = #list, 1, -1 do
            if list[index] == value then
                table.remove(list, index)
            end
        end
        table.insert(list, 1, value)
    end

    -- Registers a custom theme; pass first = true to surface it at the top of pickers
    function Akyris.RegisterTheme(name, preset, first)
        if type(name) ~= "string" or type(preset) ~= "table" then
            return false
        end
        preset.Name = preset.Name or name
        Themes.Presets[name] = preset
        local order = Themes.Order
        if first then
            putFirst(order, name)
        elseif not table.find(order, name) then
            table.insert(order, name)
        end
        return true
    end

    -- Registers a custom 3-stop gradient palette (Accent / AccentSecondary / AccentTertiary)
    function Akyris.RegisterColorPreset(name, preset, first)
        if type(name) ~= "string" or type(preset) ~= "table" or typeof(preset.Accent) ~= "Color3" then
            return false
        end
        preset.Name = preset.Name or name
        Themes.ColorPresets[name] = preset
        local order = Themes.ColorOrder
        if first then
            putFirst(order, name)
        elseif not table.find(order, name) then
            table.insert(order, name)
        end
        return true
    end

    local UIS = Services.UserInputService
    local RunService = Services.RunService
    local Lighting = Services.Lighting

    local function getGlobalStore()
        if type(getgenv) == "function" then
            local ok, env = pcall(getgenv)
            if ok and type(env) == "table" then
                return env
            end
        end
        return _G
    end

    function Akyris:CreateWindow(options)
        if type(options) ~= "table" and type(self) == "table" and self ~= Akyris then
            options = self
        end
        options = options or {}
        options.Name = options.Name or options.Title or Akyris.Name
        options.Theme = options.Theme or Akyris.DefaultTheme
        options.Logo = options.Logo or Akyris.DefaultLogo

        -- Clean up previous singleton instance on script re-execution
        if options.Singleton ~= false then
            local store = getGlobalStore()
            if store._AKYRIS_UI_ACTIVE and type(store._AKYRIS_UI_ACTIVE.Destroy) == "function" then
                pcall(function()
                    store._AKYRIS_UI_ACTIVE:Destroy()
                end)
            end
        end

        local maid = Services.Maid.new()
        local themeMgr = Themes.CreateManager(options.Theme or Akyris.DefaultTheme)
        if not options.Theme and Akyris.DefaultColorPreset then
            themeMgr:SetColorPreset(Akyris.DefaultColorPreset)
        end
        maid:Give(themeMgr)

        local configFolder = options.ConfigFolder
            or (Akyris.DefaultConfigFolder .. "/" .. tostring(options.Name or "Hub"):gsub("[^%w%-%_]", ""))
        local configMgr = Config.new(configFolder)

        local titleText = tostring(options.Name or options.Title or "Akyris Hub")
        local subtitleText = options.Subtitle and tostring(options.Subtitle) or nil
        local toggleKey = options.ToggleKey or Enum.KeyCode.RightShift
        local useBlur = options.Blur ~= false
        local singleton = options.Singleton ~= false
        local defaultSize = options.Size or Vector2.new(760, 500)
        local isMobile = Services.IsMobile()

        -- Root ScreenGui
        local screenGui = Services.Create("ScreenGui", {
            Name = Services.RandomName("AkyrisUI_"),
            IgnoreGuiInset = true,
            ResetOnSpawn = false,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
            DisplayOrder = options.DisplayOrder or 200,
        })
        Services.ProtectGui(screenGui)
        local guiParent = Services.GetGuiParent()
        if guiParent then
            screenGui.Parent = guiParent
        end
        maid:Give(screenGui)

        local notifyMgr = Notify.CreateManager(screenGui, themeMgr, maid)
        local tooltipMgr = Tooltip.CreateManager(screenGui, themeMgr, maid)
        local keybindHUD = KeybindHUD.CreateManager(screenGui, themeMgr, maid, options.KeybindHUD == true)
        local colorPopover = ColorPopover.CreateManager(screenGui, themeMgr, maid)
        local dropdownController = { Active = nil }
        local flagChanged = Services.Signal.new()
        maid:Give(flagChanged)

        -- Optional animated splash loader before window appears
        if type(options.Loader) == "table" and options.Loader.Enabled ~= false then
            Loader.Show(screenGui, themeMgr, options.Loader)
        elseif options.Loader == true then
            Loader.Show(screenGui, themeMgr, { Title = titleText, Subtitle = subtitleText })
        end

        -- Optional Key System Gate
        if type(options.KeySystem) == "table" and options.KeySystem.Enabled ~= false then
            local ok = KeySystem.Prompt(screenGui, themeMgr, options.KeySystem, notifyMgr)
            if not ok then
                maid:Clean()
                return nil
            end
        end

        -- Optional Screen Blur Effect
        local blurEffect = nil
        if useBlur and Lighting then
            local ok, blur = pcall(function()
                return Services.Create("BlurEffect", {
                    Name = "AkyrisBlur",
                    Size = 0,
                    Enabled = true,
                    Parent = Lighting,
                })
            end)
            if ok and blur then
                blurEffect = blur
                maid:Give(blurEffect)
            end
        end

        -- Error handler isolated to toast notifications
        local function onCallbackError(err)
            if options.ShowErrors ~= false then
                notifyMgr:Push({
                    Title = "Callback Error",
                    Content = tostring(err):sub(1, 140),
                    Type = "error",
                    Duration = 4.5,
                })
            end
        end

        local flags = Akyris.Flags
        local elements = Akyris.Elements
        local searchIndex = {}
        local tabs = {}
        local activeTab = nil
        local windowVisible = true
        local minimized = false
        local destroyed = false

        local Window = {
            Name = titleText,
            Flags = flags,
            Elements = elements,
            Theme = themeMgr,
            Config = configMgr,
            NotifyManager = notifyMgr,
            TooltipManager = tooltipMgr,
            KeybindHUD = keybindHUD,
            OnFlagChanged = flagChanged,
            ScreenGui = screenGui,
            OnDestroy = Services.Signal.new(),
        }
        maid:Give(Window.OnDestroy)

        -- Responsive viewport scaling
        local vp = Services.GetViewportSize()
        local targetW = math.min(defaultSize.X, math.max(520, vp.X - 48))
        local targetH = math.min(defaultSize.Y, math.max(360, vp.Y - 64))
        local autoScale = isMobile and math.clamp(math.min(vp.X / 840, vp.Y / 560), 0.72, 1.0) or 1.0
        local userScale = tonumber(options.Scale) or autoScale

        -- Outer Shadow & Window Shell
        local shell = Services.Create("Frame", {
            Name = "AkyrisWindow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(targetW, targetH),
            BackgroundTransparency = 1,
            ZIndex = 10,
            Parent = screenGui,
        })

        local windowScale = Services.Create("UIScale", {
            Scale = userScale * 0.90,
            Parent = shell,
        })

        -- Ambient outer glow frame (subtle halo)
        local ambientShadow = Services.Create("Frame", {
            Name = "AmbientGlow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 4),
            Size = UDim2.new(1, 22, 1, 22),
            BackgroundColor3 = themeMgr.Current.Accent,
            BackgroundTransparency = 0.90,
            BorderSizePixel = 0,
            ZIndex = 8,
            Parent = shell,
        }, {
            Services.Corner(22),
        })
        themeMgr:Bind(ambientShadow, "BackgroundColor3", "Accent")

        local softShadow = Services.Create("Frame", {
            Name = "DropShadow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 8),
            Size = UDim2.new(1, 10, 1, 10),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.55,
            BorderSizePixel = 0,
            ZIndex = 9,
            Parent = shell,
        }, {
            Services.Corner(18),
        })

        -- Main Glass Container
        local main = Services.Create("Frame", {
            Name = "MainFrame",
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = themeMgr.Current.Background,
            BackgroundTransparency = themeMgr.Current.GlassTransparency,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 10,
            Parent = shell,
        }, {
            Services.Corner(16),
        })
        themeMgr:Bind(main, "BackgroundColor3", "Background")
        themeMgr:Bind(main, "BackgroundTransparency", "GlassTransparency")

        local mainStroke = Services.Stroke(themeMgr.Current.Border, 1, themeMgr.Current.BorderStrongTransparency)
        mainStroke.Parent = main
        themeMgr:Bind(mainStroke, "Color", "Border")

        -- Gradient accent top edge bar
        local topSheen = Services.Create("Frame", {
            Name = "TopSheen",
            Size = UDim2.new(1, 0, 0, 2),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
            ZIndex = 20,
            Parent = main,
        }, {
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(themeMgr.Current),
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.85),
                    NumberSequenceKeypoint.new(0.5, 0.0),
                    NumberSequenceKeypoint.new(1, 0.85),
                }),
            }),
        })
        themeMgr:Listen(function(cur)
            topSheen.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
            local grad = topSheen:FindFirstChildOfClass("UIGradient")
            if grad then
                grad.Color = Themes.GradientSequence(cur)
            end
        end)

        -- Living ambient glass orbs inside background
        local orbLayer = Services.Create("Frame", {
            Name = "AmbientOrbs",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            ZIndex = 10,
            Parent = main,
        })
        local orb1 = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.18, 0.22),
            Size = UDim2.fromOffset(290, 290),
            BackgroundColor3 = themeMgr.Current.Accent,
            BackgroundTransparency = 0.93,
            BorderSizePixel = 0,
            ZIndex = 10,
            Parent = orbLayer,
        }, { Services.Corner(999) })
        local orb2 = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.84, 0.78),
            Size = UDim2.fromOffset(260, 260),
            BackgroundColor3 = themeMgr.Current.AccentSecondary,
            BackgroundTransparency = 0.94,
            BorderSizePixel = 0,
            ZIndex = 10,
            Parent = orbLayer,
        }, { Services.Corner(999) })
        local orb3 = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.55, 0.14),
            Size = UDim2.fromOffset(220, 220),
            BackgroundColor3 = themeMgr.Current.AccentTertiary,
            BackgroundTransparency = 0.95,
            BorderSizePixel = 0,
            ZIndex = 10,
            Parent = orbLayer,
        }, { Services.Corner(999) })
        themeMgr:Bind(orb1, "BackgroundColor3", "Accent")
        themeMgr:Bind(orb2, "BackgroundColor3", "AccentSecondary")
        themeMgr:Bind(orb3, "BackgroundColor3", "AccentTertiary")

        local ambientEnabled = options.AmbientGlow ~= false
        local orbTime = 0
        if RunService and RunService.RenderStepped then
            maid:Connect(RunService.RenderStepped, function(dt)
                if not windowVisible or minimized or not ambientEnabled then
                    return
                end
                orbTime += dt * 0.45
                orb1.Position = UDim2.fromScale(0.18 + math.sin(orbTime) * 0.05, 0.22 + math.cos(orbTime * 0.8) * 0.05)
                orb2.Position = UDim2.fromScale(0.82 + math.cos(orbTime * 0.9) * 0.05, 0.76 + math.sin(orbTime * 0.7) * 0.05)
                orb3.Position = UDim2.fromScale(0.54 + math.sin(orbTime * 0.65) * 0.08, 0.18 + math.cos(orbTime * 1.05) * 0.05)
            end)
        end

        ----------------------------------------------------------------------------
        -- TOPBAR
        ----------------------------------------------------------------------------
        local topbarH = 50
        local topbar = Services.Create("Frame", {
            Name = "Topbar",
            Size = UDim2.new(1, 0, 0, topbarH),
            BackgroundColor3 = themeMgr.Current.Topbar,
            BackgroundTransparency = 0.28,
            BorderSizePixel = 0,
            ZIndex = 15,
            Parent = main,
        })
        themeMgr:Bind(topbar, "BackgroundColor3", "Topbar")

        local topbarSep = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = themeMgr.Current.Border,
            BackgroundTransparency = 0.91,
            BorderSizePixel = 0,
            ZIndex = 16,
            Parent = topbar,
        })
        themeMgr:Bind(topbarSep, "BackgroundColor3", "Border")

        -- Brand block (left)
        local brand = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(0, 260, 1, 0),
            ZIndex = 16,
            Parent = topbar,
        }, {
            Services.ListLayout(10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        local logoBox = Services.Create("Frame", {
            BackgroundColor3 = themeMgr.Current.SurfaceElevated,
            Size = UDim2.fromOffset(30, 30),
            LayoutOrder = 1,
            ZIndex = 17,
            Parent = brand,
        }, {
            Services.Corner(8),
        })
        themeMgr:Bind(logoBox, "BackgroundColor3", "SurfaceElevated")
        local logoStroke = Services.Stroke(themeMgr.Current.Accent, 1, 0.55)
        logoStroke.Parent = logoBox
        local logoRing = Services.Create("UIGradient", {
            Color = Themes.GradientSequence(themeMgr.Current),
            Rotation = 45,
            Parent = logoStroke,
        })
        themeMgr:Listen(function(cur)
            if logoRing and logoRing.Parent then
                logoRing.Color = Themes.GradientSequence(cur)
            end
        end)
        Icons.BuildLogo(logoBox, themeMgr.Current.Accent, themeMgr.Current.AccentSecondary, 28, options.Logo, themeMgr.Current.AccentTertiary)

        local titleWrap = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 24),
            AutomaticSize = Enum.AutomaticSize.X,
            LayoutOrder = 2,
            ZIndex = 17,
            Parent = brand,
        }, {
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        local winTitle = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 22),
            AutomaticSize = Enum.AutomaticSize.X,
            Font = Enum.Font.GothamBold,
            Text = titleText,
            TextSize = 15,
            TextColor3 = themeMgr.Current.Text,
            ZIndex = 17,
            Parent = titleWrap,
        })
        themeMgr:Bind(winTitle, "TextColor3", "Text")

        local subPill = nil
        if subtitleText and subtitleText ~= "" then
            subPill = Services.Create("TextLabel", {
                BackgroundColor3 = themeMgr.Current.Accent,
                BackgroundTransparency = 0.84,
                Size = UDim2.fromOffset(0, 18),
                AutomaticSize = Enum.AutomaticSize.X,
                Font = Enum.Font.GothamBold,
                Text = subtitleText,
                TextSize = 10,
                TextColor3 = themeMgr.Current.Accent,
                ZIndex = 17,
                Parent = titleWrap,
            }, {
                Services.Corner(6),
                Services.Padding(0, 7, 0, 7),
            })
            themeMgr:Bind(subPill, "BackgroundColor3", "Accent")
            themeMgr:Bind(subPill, "TextColor3", "Accent")
        end

        -- Topbar Right Controls
        local controls = Services.Create("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(240, 30),
            ZIndex = 17,
            Parent = topbar,
        }, {
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center),
        })

        -- Command Palette Trigger Pill
        local cmdTrigger = Services.Create("TextButton", {
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.15,
            Size = UDim2.fromOffset(122, 28),
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = 1,
            ZIndex = 17,
            Parent = controls,
        }, {
            Services.Corner(8),
        })
        themeMgr:Bind(cmdTrigger, "BackgroundColor3", "Surface")
        Services.Stroke(themeMgr.Current.Border, 1, 0.88).Parent = cmdTrigger

        local cmdIconBox = Services.Create("Frame", {
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 9, 0.5, 0),
            Size = UDim2.fromOffset(13, 13),
            ZIndex = 18,
            Parent = cmdTrigger,
        })
        Icons.BuildSearch(cmdIconBox, themeMgr.Current.TextDim, 11)

        local cmdText = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(28, 0),
            Size = UDim2.new(1, -64, 1, 0),
            Font = Enum.Font.GothamMedium,
            Text = "Search",
            TextSize = 11,
            TextColor3 = themeMgr.Current.TextDim,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 18,
            Parent = cmdTrigger,
        })
        themeMgr:Bind(cmdText, "TextColor3", "TextDim")

        local kbdHint = Services.Create("TextLabel", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -6, 0.5, 0),
            Size = UDim2.fromOffset(30, 17),
            BackgroundColor3 = themeMgr.Current.Input,
            Font = Enum.Font.GothamBold,
            Text = "⌘K",
            TextSize = 9,
            TextColor3 = themeMgr.Current.TextMuted,
            ZIndex = 18,
            Parent = cmdTrigger,
        }, { Services.Corner(5) })
        themeMgr:Bind(kbdHint, "BackgroundColor3", "Input")
        themeMgr:Bind(kbdHint, "TextColor3", "TextMuted")

        -- Minimize Button
        local minBtn = Services.Create("TextButton", {
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.25,
            Size = UDim2.fromOffset(28, 28),
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = 2,
            ZIndex = 17,
            Parent = controls,
        }, {
            Services.Corner(8),
        })
        themeMgr:Bind(minBtn, "BackgroundColor3", "Surface")
        Services.Stroke(themeMgr.Current.Border, 1, 0.89).Parent = minBtn
        local _, minBars = Icons.BuildMinimize(minBtn, themeMgr.Current.TextMuted, 11)
        for _, b in ipairs(minBars) do
            themeMgr:Bind(b, "BackgroundColor3", "TextMuted")
        end

        -- Close Button
        local closeBtn = Services.Create("TextButton", {
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.25,
            Size = UDim2.fromOffset(28, 28),
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = 3,
            ZIndex = 17,
            Parent = controls,
        }, {
            Services.Corner(8),
        })
        themeMgr:Bind(closeBtn, "BackgroundColor3", "Surface")
        Services.Stroke(themeMgr.Current.Border, 1, 0.89).Parent = closeBtn
        local _, closeArms = Icons.BuildClose(closeBtn, themeMgr.Current.TextMuted, 11)
        for _, a in ipairs(closeArms) do
            themeMgr:Bind(a, "BackgroundColor3", "TextMuted")
        end
        closeBtn.MouseEnter:Connect(function()
            Animation.Tween(closeBtn, { BackgroundColor3 = themeMgr.Current.Danger, BackgroundTransparency = 0.15 }, "Fast")
            for _, a in ipairs(closeArms) do
                Animation.Tween(a, { BackgroundColor3 = Color3.fromRGB(255, 255, 255) }, "Fast")
            end
        end)
        closeBtn.MouseLeave:Connect(function()
            Animation.Tween(closeBtn, { BackgroundColor3 = themeMgr.Current.Surface, BackgroundTransparency = 0.25 }, "Fast")
            for _, a in ipairs(closeArms) do
                Animation.Tween(a, { BackgroundColor3 = themeMgr.Current.TextMuted }, "Fast")
            end
        end)

        ----------------------------------------------------------------------------
        -- SIDEBAR + ACTIVE SLIDING PILL
        ----------------------------------------------------------------------------
        local sidebarW = 190
        local sidebar = Services.Create("Frame", {
            Name = "Sidebar",
            Position = UDim2.fromOffset(0, topbarH),
            Size = UDim2.new(0, sidebarW, 1, -topbarH),
            BackgroundColor3 = themeMgr.Current.Sidebar,
            BackgroundTransparency = 0.22,
            BorderSizePixel = 0,
            ZIndex = 12,
            Parent = main,
        })
        themeMgr:Bind(sidebar, "BackgroundColor3", "Sidebar")

        local sidebarSep = Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.new(0, 1, 1, 0),
            BackgroundColor3 = themeMgr.Current.Border,
            BackgroundTransparency = 0.91,
            BorderSizePixel = 0,
            ZIndex = 13,
            Parent = sidebar,
        })
        themeMgr:Bind(sidebarSep, "BackgroundColor3", "Border")

        -- Brand header docked above the tab list: hub logo + name
        local brandHeader = Services.Create("Frame", {
            Name = "BrandHeader",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 6),
            Size = UDim2.new(1, -34, 0, 42),
            ZIndex = 14,
            Parent = sidebar,
        }, {
            Services.Padding(0, 0, 0, 10),
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })
        local brandPadding = brandHeader:FindFirstChildOfClass("UIPadding")
        local brandList = brandHeader:FindFirstChildOfClass("UIListLayout")

        local sideLogoBox = Services.Create("Frame", {
            Name = "SidebarLogo",
            BackgroundColor3 = themeMgr.Current.SurfaceElevated,
            Size = UDim2.fromOffset(30, 30),
            LayoutOrder = 1,
            ZIndex = 15,
            Parent = brandHeader,
        }, {
            Services.Corner(8),
        })
        themeMgr:Bind(sideLogoBox, "BackgroundColor3", "SurfaceElevated")
        local sideLogoStroke = Services.Stroke(themeMgr.Current.Accent, 1, 0.5)
        sideLogoStroke.Parent = sideLogoBox
        Icons.BuildLogo(sideLogoBox, themeMgr.Current.Accent, themeMgr.Current.AccentSecondary, 28, options.Logo, themeMgr.Current.AccentTertiary)

        local sideBrandText = Services.Create("Frame", {
            Name = "SidebarBrandText",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -38, 0, 30),
            LayoutOrder = 2,
            ZIndex = 15,
            Parent = brandHeader,
        }, {
            Services.ListLayout(0, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })

        local sideBrandName = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 15),
            Font = Enum.Font.GothamBold,
            Text = titleText,
            TextSize = 13,
            TextColor3 = themeMgr.Current.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = sideBrandText,
        })
        themeMgr:Bind(sideBrandName, "TextColor3", "Text")

        local sideBrandSub = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 12),
            Font = Enum.Font.GothamMedium,
            Text = (subtitleText and subtitleText ~= "") and subtitleText or "",
            TextSize = 9,
            TextColor3 = themeMgr.Current.TextMuted,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = sideBrandText,
        })
        themeMgr:Bind(sideBrandSub, "TextColor3", "TextMuted")

        -- Collapsible sidebar rail toggle button
        local sidebarCollapsed = false
        local categories = {}
        local railBtn = Services.Create("TextButton", {
            Name = "RailToggle",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -10, 0, 8),
            Size = UDim2.fromOffset(24, 22),
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.25,
            Font = Enum.Font.GothamBold,
            Text = "«",
            TextSize = 13,
            TextColor3 = themeMgr.Current.TextDim,
            AutoButtonColor = false,
            ZIndex = 16,
            Parent = sidebar,
        }, {
            Services.Corner(6),
        })
        themeMgr:Bind(railBtn, "BackgroundColor3", "Surface")
        themeMgr:Bind(railBtn, "TextColor3", "TextDim")
        tooltipMgr:Attach(railBtn, function()
            return sidebarCollapsed and "Expand sidebar" or "Collapse sidebar"
        end)

        -- Tab list area
        local tabScroll = Services.Create("ScrollingFrame", {
            Name = "TabList",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 56),
            Size = UDim2.new(1, 0, 1, -118),
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = themeMgr.Current.Accent,
            BorderSizePixel = 0,
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ZIndex = 13,
            Parent = sidebar,
        }, {
            Services.Padding(2, 10, 10, 10),
            Services.ListLayout(4, Enum.FillDirection.Vertical),
        })
        themeMgr:Bind(tabScroll, "ScrollBarImageColor3", "Accent")

        -- Floating spring-driven sliding active indicator bar
        local activeBar = Services.Create("Frame", {
            Name = "ActiveTabBar",
            Position = UDim2.fromOffset(4, 18),
            Size = UDim2.fromOffset(3, 20),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Visible = false,
            ZIndex = 15,
            Parent = sidebar,
        }, {
            Services.Corner(99),
            Services.Create("UIGradient", {
                Color = Themes.GradientSequence(themeMgr.Current),
                Rotation = 90,
            }),
        })
        local activeBarGrad = activeBar:FindFirstChildOfClass("UIGradient")
        themeMgr:Listen(function(cur)
            if activeBarGrad and activeBarGrad.Parent then
                activeBarGrad.Color = Themes.GradientSequence(cur)
            end
        end)

        local activeBarSpring = Animation.Spring.new(18, 360, 28, function(y)
            activeBar.Position = UDim2.fromOffset(4, math.floor(y + 0.5))
        end)
        maid:Give(activeBarSpring)

        -- Bottom player profile card
        local lp = Services.GetLocalPlayer()
        local profileCard = Services.Create("Frame", {
            Name = "ProfileCard",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 10, 1, -10),
            Size = UDim2.new(1, -20, 0, 48),
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.2,
            BorderSizePixel = 0,
            ZIndex = 14,
            Parent = sidebar,
        }, {
            Services.Corner(10),
        })
        themeMgr:Bind(profileCard, "BackgroundColor3", "Surface")
        Services.Stroke(themeMgr.Current.Border, 1, 0.90).Parent = profileCard

        local avatar = Services.Create("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 8, 0.5, 0),
            Size = UDim2.fromOffset(32, 32),
            BackgroundColor3 = themeMgr.Current.SurfaceElevated,
            BorderSizePixel = 0,
            Image = "",
            ZIndex = 15,
            Parent = profileCard,
        }, {
            Services.Corner(99),
        })
        Services.Stroke(themeMgr.Current.Accent, 1, 0.55).Parent = avatar

        -- Online pulse dot
        Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, 1, 1, 1),
            Size = UDim2.fromOffset(9, 9),
            BackgroundColor3 = themeMgr.Current.Success,
            BorderSizePixel = 0,
            ZIndex = 16,
            Parent = avatar,
        }, {
            Services.Corner(99),
        })

        if lp and Services.Players then
            task.spawn(function()
                local ok, thumb = pcall(function()
                    return Services.Players:GetUserThumbnailAsync(lp.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
                end)
                if ok and thumb and avatar and avatar.Parent then
                    avatar.Image = thumb
                end
            end)
        end

        local pName = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(48, 8),
            Size = UDim2.new(1, -54, 0, 16),
            Font = Enum.Font.GothamBold,
            Text = lp and lp.DisplayName or "Akyris User",
            TextSize = 12,
            TextColor3 = themeMgr.Current.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 15,
            Parent = profileCard,
        })
        themeMgr:Bind(pName, "TextColor3", "Text")

        local pHandle = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(48, 25),
            Size = UDim2.new(1, -54, 0, 14),
            Font = Enum.Font.Gotham,
            Text = lp and ("@" .. lp.Name) or "Akyris Hub Internal",
            TextSize = 10,
            TextColor3 = themeMgr.Current.TextDim,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 15,
            Parent = profileCard,
        })
        themeMgr:Bind(pHandle, "TextColor3", "TextDim")

        ----------------------------------------------------------------------------
        -- MAIN CONTENT HOST
        ----------------------------------------------------------------------------
        local contentHost = Services.Create("Frame", {
            Name = "ContentHost",
            Position = UDim2.fromOffset(sidebarW, topbarH),
            Size = UDim2.new(1, -sidebarW, 1, -topbarH),
            BackgroundTransparency = 1,
            ClipsDescendants = true,
            ZIndex = 12,
            Parent = main,
        })

        local railSpring = Animation.Spring.new(sidebarW, 340, 30, function(w)
            local wi = math.floor(w + 0.5)
            sidebar.Size = UDim2.new(0, wi, 1, -topbarH)
            contentHost.Position = UDim2.fromOffset(wi, topbarH)
            contentHost.Size = UDim2.new(1, -wi, 1, -topbarH)
        end)
        maid:Give(railSpring)

        local function applySidebarCollapsed(collapsed)
            sidebarCollapsed = collapsed == true
            railBtn.Text = sidebarCollapsed and "»" or "«"
            railSpring:SetTarget(sidebarCollapsed and 58 or sidebarW)
            for _, cat in ipairs(categories) do
                cat.Visible = not sidebarCollapsed
            end
            for _, tb in ipairs(tabs) do
                tb._title.Visible = not sidebarCollapsed
                if tb._hasBadge then
                    tb._badge.Visible = not sidebarCollapsed
                end
            end
            pName.Visible = not sidebarCollapsed
            pHandle.Visible = not sidebarCollapsed
            profileCard.Size = sidebarCollapsed and UDim2.new(1, -12, 0, 48) or UDim2.new(1, -20, 0, 48)
            profileCard.Position = sidebarCollapsed and UDim2.new(0, 6, 1, -10) or UDim2.new(0, 10, 1, -10)

            -- Rail mode: keep the logo, drop the wordmark, tuck the toggle under it
            sideBrandText.Visible = not sidebarCollapsed
            brandHeader.Position = UDim2.fromOffset(0, sidebarCollapsed and 0 or 6)
            brandHeader.Size = sidebarCollapsed and UDim2.new(1, 0, 0, 34) or UDim2.new(1, -34, 0, 42)
            if brandPadding then
                brandPadding.PaddingLeft = UDim.new(0, sidebarCollapsed and 0 or 10)
            end
            if brandList then
                brandList.HorizontalAlignment = sidebarCollapsed
                    and Enum.HorizontalAlignment.Center
                    or Enum.HorizontalAlignment.Left
            end
            railBtn.Position = UDim2.new(1, -10, 0, sidebarCollapsed and 34 or 8)
        end

        railBtn.MouseButton1Click:Connect(function()
            applySidebarCollapsed(not sidebarCollapsed)
        end)

        -- Subtle resize corner grip
        local resizeGrip = Services.Create("TextButton", {
            Name = "ResizeGrip",
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -2, 1, -2),
            Size = UDim2.fromOffset(18, 18),
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 30,
            Parent = main,
        })
        Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -4, 1, -4),
            Size = UDim2.fromOffset(10, 2),
            Rotation = -45,
            BackgroundColor3 = themeMgr.Current.TextDim,
            BackgroundTransparency = 0.45,
            BorderSizePixel = 0,
            ZIndex = 31,
            Parent = resizeGrip,
        }, { Services.Corner(2) })
        Services.Create("Frame", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -3, 1, -7),
            Size = UDim2.fromOffset(5, 2),
            Rotation = -45,
            BackgroundColor3 = themeMgr.Current.TextDim,
            BackgroundTransparency = 0.45,
            BorderSizePixel = 0,
            ZIndex = 31,
            Parent = resizeGrip,
        }, { Services.Corner(2) })

        local dragCtrl = DragResize.MakeDraggable(shell, topbar, { Clamp = true, Smooth = true }, maid)
        DragResize.MakeResizable(shell, resizeGrip, {
            MinSize = Vector2.new(540, 360),
            MaxSize = Vector2.new(1160, 780),
        }, maid)

        ----------------------------------------------------------------------------
        -- FLOATING MINIMIZED PILL (Desktop & Mobile friendly)
        ----------------------------------------------------------------------------
        local miniPill = Services.Create("TextButton", {
            Name = "AkyrisMiniPill",
            AnchorPoint = Vector2.new(0, 0),
            Position = UDim2.fromOffset(24, 90),
            Size = UDim2.fromOffset(0, 40),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = themeMgr.Current.Background,
            BackgroundTransparency = 0.08,
            Text = "",
            AutoButtonColor = false,
            Visible = false,
            ZIndex = 800,
            Parent = screenGui,
        }, {
            Services.Corner(99),
            Services.Padding(0, 14, 0, 10),
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })
        themeMgr:Bind(miniPill, "BackgroundColor3", "Background")
        local miniStroke = Services.Stroke(themeMgr.Current.Accent, 1, 0.35)
        miniStroke.Parent = miniPill
        themeMgr:Bind(miniStroke, "Color", "Accent")

        local miniLogoWrap = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(30, 30),
            LayoutOrder = 1,
            ZIndex = 801,
            Parent = miniPill,
        })
        Icons.BuildLogo(miniLogoWrap, themeMgr.Current.Accent, themeMgr.Current.AccentSecondary, 30, options.Logo, themeMgr.Current.AccentTertiary)

        local miniText = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            Font = Enum.Font.GothamBold,
            Text = titleText,
            TextSize = 13,
            TextColor3 = themeMgr.Current.Text,
            LayoutOrder = 2,
            ZIndex = 801,
            Parent = miniPill,
        })
        themeMgr:Bind(miniText, "TextColor3", "Text")

        local miniDragged = false
        DragResize.MakeDraggable(miniPill, miniPill, {
            Clamp = true,
            Smooth = true,
            OnDragStart = function() miniDragged = false end,
            OnDragEnd = function() end,
        }, maid)
        local miniDownPos = nil
        miniPill.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                miniDownPos = inp.Position
            end
        end)
        miniPill.InputEnded:Connect(function(inp)
            if miniDownPos and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
                miniDragged = (inp.Position - miniDownPos).Magnitude > 6
                miniDownPos = nil
            end
        end)

        ----------------------------------------------------------------------------
        -- LIVE WATERMARK BAR
        ----------------------------------------------------------------------------
        local watermarkVisible = options.Watermark == true
        local watermark = Services.Create("Frame", {
            Name = "AkyrisWatermark",
            Position = UDim2.fromOffset(20, 18),
            Size = UDim2.fromOffset(0, 32),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = themeMgr.Current.Background,
            BackgroundTransparency = 0.14,
            BorderSizePixel = 0,
            Visible = watermarkVisible,
            ZIndex = 750,
            Parent = screenGui,
        }, {
            Services.Corner(10),
            Services.Padding(0, 12, 0, 10),
            Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center),
        })
        themeMgr:Bind(watermark, "BackgroundColor3", "Background")
        local wmStroke = Services.Stroke(themeMgr.Current.Border, 1, 0.84)
        wmStroke.Parent = watermark
        themeMgr:Bind(wmStroke, "Color", "Border")

        local wmLogo = Services.Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(16, 16),
            LayoutOrder = 1,
            ZIndex = 751,
            Parent = watermark,
        })
        Icons.BuildLogo(wmLogo, themeMgr.Current.Accent, themeMgr.Current.AccentSecondary, 18, options.Logo, themeMgr.Current.AccentTertiary)

        local wmLabel = Services.Create("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            Font = Enum.Font.GothamSemibold,
            Text = titleText .. "  •  60 FPS  •  0 ms",
            TextSize = 11,
            TextColor3 = themeMgr.Current.Text,
            RichText = true,
            LayoutOrder = 2,
            ZIndex = 751,
            Parent = watermark,
        })
        themeMgr:Bind(wmLabel, "TextColor3", "Text")

        DragResize.MakeDraggable(watermark, watermark, { Clamp = true, Smooth = true }, maid)

        -- Lightweight FPS / Ping / Clock updater
        local frames = 0
        local fpsAcc = 0
        local currentFps = 60
        if RunService and RunService.RenderStepped then
            maid:Connect(RunService.RenderStepped, function(dt)
                if not watermarkVisible then
                    return
                end
                frames += 1
                fpsAcc += dt
                if fpsAcc >= 0.5 then
                    currentFps = math.floor(frames / fpsAcc + 0.5)
                    frames = 0
                    fpsAcc = 0
                    local ping = 0
                    if Services.Stats then
                        pcall(function()
                            ping = math.floor(Services.Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
                        end)
                    end
                    local clockStr = os.date and os.date("%H:%M") or ""
                    wmLabel.Text = string.format(
                        "<b>%s</b>  <font color='#8892b0'>•</font>  %d FPS  <font color='#8892b0'>•</font>  %d ms%s",
                        titleText,
                        currentFps,
                        ping,
                        clockStr ~= "" and ("  <font color='#8892b0'>•</font>  " .. clockStr) or ""
                    )
                end
            end)
        end

        ----------------------------------------------------------------------------
        -- COMMAND PALETTE (Ctrl+K Spotlight Search)
        ----------------------------------------------------------------------------
        local paletteOpen = false
        local paletteOverlay = Services.Create("Frame", {
            Name = "CommandPalette",
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(4, 6, 12),
            BackgroundTransparency = 0.45,
            Visible = false,
            ZIndex = 600,
            Parent = main,
        }, {
            Services.Corner(16),
        })

        local paletteCard = Services.Create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 62),
            Size = UDim2.new(0, 440, 0, 320),
            BackgroundColor3 = themeMgr.Current.Surface,
            BackgroundTransparency = 0.03,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 601,
            Parent = paletteOverlay,
        }, {
            Services.Corner(14),
        })
        themeMgr:Bind(paletteCard, "BackgroundColor3", "Surface")
        Services.Stroke(themeMgr.Current.Accent, 1, 0.55).Parent = paletteCard

        local palSearchWrap = Services.Create("Frame", {
            Size = UDim2.new(1, 0, 0, 46),
            BackgroundTransparency = 1,
            ZIndex = 602,
            Parent = paletteCard,
        }, {
            Services.Padding(0, 14, 0, 14),
        })
        local palInput = Services.Create("TextBox", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -44, 1, 0),
            Font = Enum.Font.GothamMedium,
            PlaceholderText = "Jump to any feature, toggle, slider, or tab...",
            PlaceholderColor3 = themeMgr.Current.TextDim,
            Text = "",
            TextSize = 13,
            TextColor3 = themeMgr.Current.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false,
            ZIndex = 603,
            Parent = palSearchWrap,
        })
        themeMgr:Bind(palInput, "TextColor3", "Text")

        local palClose = Services.Create("TextButton", {
            Name = "PaletteClose",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.fromOffset(20, 20),
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 604,
            Parent = palSearchWrap,
        })
        local _, palCloseArms = Icons.BuildClose(palClose, themeMgr.Current.TextMuted, 11)
        for _, arm in ipairs(palCloseArms) do
            themeMgr:Bind(arm, "BackgroundColor3", "TextMuted")
        end
        palClose.MouseEnter:Connect(function()
            for _, arm in ipairs(palCloseArms) do
                Animation.Tween(arm, { BackgroundColor3 = themeMgr.Current.Danger }, "Fast")
            end
        end)
        palClose.MouseLeave:Connect(function()
            for _, arm in ipairs(palCloseArms) do
                Animation.Tween(arm, { BackgroundColor3 = themeMgr.Current.TextMuted }, "Fast")
            end
        end)

        Services.Create("Frame", {
            Position = UDim2.fromOffset(0, 46),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = themeMgr.Current.Border,
            BackgroundTransparency = 0.88,
            BorderSizePixel = 0,
            ZIndex = 602,
            Parent = paletteCard,
        })

        local palList = Services.Create("ScrollingFrame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 50),
            Size = UDim2.new(1, 0, 1, -54),
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = themeMgr.Current.Accent,
            BorderSizePixel = 0,
            CanvasSize = UDim2.fromOffset(0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ZIndex = 602,
            Parent = paletteCard,
        }, {
            Services.Padding(6, 10, 10, 10),
            Services.ListLayout(4, Enum.FillDirection.Vertical),
        })

        local selectTab -- forward declared

        local function closePalette()
            if not paletteOpen then
                return
            end
            paletteOpen = false
            pcall(function()
                if palInput then
                    palInput:ReleaseFocus()
                end
            end)
            Animation.Tween(paletteOverlay, { BackgroundTransparency = 1 }, 0.16)
            task.delay(0.16, function()
                if not paletteOpen then
                    paletteOverlay.Visible = false
                end
            end)
        end

        local function renderPaletteResults(query)
            for _, child in ipairs(palList:GetChildren()) do
                if child:IsA("TextButton") then
                    child:Destroy()
                end
            end
            local q = string.lower(Services.Trim(query or ""))
            local shown = 0
            local t = themeMgr.Current

            for _, entry in ipairs(searchIndex) do
                local haystack = string.lower(entry.Name .. " " .. entry.Description .. " " .. entry.Section .. " " .. (entry.Tab and entry.Tab.Name or ""))
                if q == "" or haystack:find(q, 1, true) then
                    shown += 1
                    if shown > 24 then
                        break
                    end
                    local row = Services.Create("TextButton", {
                        BackgroundColor3 = t.SurfaceElevated,
                        BackgroundTransparency = 0.35,
                        Size = UDim2.new(1, 0, 0, 42),
                        Text = "",
                        AutoButtonColor = false,
                        LayoutOrder = shown,
                        ZIndex = 603,
                        Parent = palList,
                    }, {
                        Services.Corner(9),
                        Services.Padding(0, 12, 0, 12),
                    })

                    Services.Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(0, 5),
                        Size = UDim2.new(1, -90, 0, 16),
                        Font = Enum.Font.GothamSemibold,
                        Text = entry.Name,
                        TextSize = 12,
                        TextColor3 = t.Text,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 604,
                        Parent = row,
                    })

                    Services.Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(0, 22),
                        Size = UDim2.new(1, -90, 0, 14),
                        Font = Enum.Font.Gotham,
                        Text = entry.Section ~= "" and entry.Section or entry.Description,
                        TextSize = 10,
                        TextColor3 = t.TextDim,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        ZIndex = 604,
                        Parent = row,
                    })

                    Services.Create("TextLabel", {
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.fromScale(1, 0.5),
                        Size = UDim2.fromOffset(0, 19),
                        AutomaticSize = Enum.AutomaticSize.X,
                        BackgroundColor3 = t.Accent,
                        BackgroundTransparency = 0.84,
                        Font = Enum.Font.GothamBold,
                        Text = entry.Tab and entry.Tab.Name or "Tab",
                        TextSize = 10,
                        TextColor3 = t.Accent,
                        ZIndex = 604,
                        Parent = row,
                    }, {
                        Services.Corner(6),
                        Services.Padding(0, 7, 0, 7),
                    })

                    row.MouseEnter:Connect(function()
                        Animation.Tween(row, { BackgroundTransparency = 0, BackgroundColor3 = t.SurfaceHover }, "Fast")
                    end)
                    row.MouseLeave:Connect(function()
                        Animation.Tween(row, { BackgroundTransparency = 0.35, BackgroundColor3 = t.SurfaceElevated }, "Fast")
                    end)
                    row.MouseButton1Click:Connect(function()
                        closePalette()
                        if entry.Tab and selectTab then
                            selectTab(entry.Tab)
                        end
                        if entry.Frame then
                            task.delay(0.14, function()
                                -- Smoothly auto-scroll target tab page to bring element into view
                                local page = entry.Tab and entry.Tab._page
                                if page and entry.Frame.AbsolutePosition and page.AbsolutePosition then
                                    local targetY = math.max(0, page.CanvasPosition.Y + (entry.Frame.AbsolutePosition.Y - page.AbsolutePosition.Y) - 80)
                                    Animation.Tween(page, { CanvasPosition = Vector2.new(0, targetY) }, 0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
                                end
                                task.delay(0.10, function()
                                    Animation.PulseHighlight(entry.Frame, themeMgr.Current.Accent)
                                end)
                            end)
                        end
                    end)
                end
            end
        end

        local function openPalette()
            paletteOpen = true
            paletteOverlay.Visible = true
            paletteOverlay.BackgroundTransparency = 1
            Animation.Tween(paletteOverlay, { BackgroundTransparency = 0.45 }, "Fast")
            palInput.Text = ""
            renderPaletteResults("")
            task.defer(function()
                if palInput and palInput.Parent then
                    palInput:CaptureFocus()
                end
            end)
        end

        palInput:GetPropertyChangedSignal("Text"):Connect(function()
            if paletteOpen then
                renderPaletteResults(palInput.Text)
            end
        end)

        cmdTrigger.MouseButton1Click:Connect(openPalette)
        palClose.MouseButton1Click:Connect(closePalette)
        paletteOverlay.InputBegan:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                local p = inp.Position
                local ap = paletteCard.AbsolutePosition
                local as = paletteCard.AbsoluteSize
                if p.X < ap.X or p.X > ap.X + as.X or p.Y < ap.Y or p.Y > ap.Y + as.Y then
                    closePalette()
                end
            end
        end)

        ----------------------------------------------------------------------------
        -- WINDOW VISIBILITY / MINIMIZE / BLUR
        ----------------------------------------------------------------------------
        local function setBlur(active)
            if blurEffect and blurEffect.Parent then
                Animation.Tween(blurEffect, { Size = active and 10 or 0 }, 0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            end
        end

        function Window:SetVisible(state)
            windowVisible = state == true
            if windowVisible then
                minimized = false
                miniPill.Visible = false
                shell.Visible = true
                Animation.Tween(windowScale, { Scale = userScale }, 0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
                setBlur(true)
            else
                closePalette()
                Animation.Tween(windowScale, { Scale = userScale * 0.90 }, 0.20, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
                setBlur(false)
                task.delay(0.20, function()
                    if not windowVisible then
                        shell.Visible = false
                    end
                end)
            end
        end

        function Window:Minimize()
            minimized = true
            windowVisible = false
            closePalette()
            setBlur(false)
            Animation.Tween(windowScale, { Scale = userScale * 0.88 }, 0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
            task.delay(0.18, function()
                if minimized then
                    shell.Visible = false
                    miniPill.Visible = true
                end
            end)
        end

        -- Close button: hide the hub outright, no shrink animation
        function Window:Hide()
            minimized = true
            windowVisible = false
            closePalette()
            setBlur(false)
            windowScale.Scale = userScale
            shell.Visible = false
            miniPill.Visible = false
        end

        function Window:Restore()
            self:SetVisible(true)
        end

        function Window:Toggle()
            self:SetVisible(not windowVisible)
        end

        function Window:SetScale(scale)
            userScale = Services.Clamp(tonumber(scale) or 1, 0.72, 1.35)
            if windowVisible then
                Animation.Tween(windowScale, { Scale = userScale }, 0.2)
            end
        end

        function Window:SetWatermark(visible)
            watermarkVisible = visible == true
            watermark.Visible = watermarkVisible
        end

        function Window:SetAmbientGlow(enabled)
            ambientEnabled = enabled == true
            orbLayer.Visible = ambientEnabled
        end

        function Window:SetKeybindHUD(visible)
            keybindHUD:SetVisible(visible == true)
        end

        function Window:SetTabsHidden(hidden)
            local on = hidden ~= false
            sidebar.Visible = not on
            local width = on and 0 or (sidebarCollapsed and 58 or sidebarW)
            railSpring:SetTarget(width)
            sidebar.Size = UDim2.new(0, width, 1, -topbarH)
            contentHost.Position = UDim2.fromOffset(width, topbarH)
            contentHost.Size = UDim2.new(1, -width, 1, -topbarH)
        end

        function Window:SetSidebarCollapsed(collapsed)
            applySidebarCollapsed(collapsed == true)
        end

        -- Responsive Mobile Bottom Tab Dock (auto-activates when viewport width < 700)
        local mobileDock = Services.Create("Frame", {
            Name = "AkyrisMobileDock",
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0.5, 0, 1, -8),
            Size = UDim2.new(1, -20, 0, 44),
            BackgroundColor3 = themeMgr.Current.Sidebar,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            Visible = false,
            ZIndex = 40,
            Parent = main,
        }, {
            Services.Corner(12),
            Services.Padding(0, 8, 0, 8),
            Services.ListLayout(6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center),
        })
        themeMgr:Bind(mobileDock, "BackgroundColor3", "Sidebar")
        Services.Stroke(themeMgr.Current.Border, 1, 0.84).Parent = mobileDock

        local mobileDockMode = false
        local function applyResponsiveLayout()
            local curVp = Services.GetViewportSize()
            local wantDock = (curVp.X < 700) or options.MobileDock == true
            if wantDock == mobileDockMode then return end
            mobileDockMode = wantDock
            if mobileDockMode then
                sidebar.Visible = false
                mobileDock.Visible = true
                contentHost.Position = UDim2.fromOffset(0, topbarH)
                contentHost.Size = UDim2.new(1, 0, 1, -topbarH - 56)
            else
                mobileDock.Visible = false
                sidebar.Visible = true
                local wi = sidebarCollapsed and 58 or sidebarW
                contentHost.Position = UDim2.fromOffset(wi, topbarH)
                contentHost.Size = UDim2.new(1, -wi, 1, -topbarH)
            end
        end
        Window.ApplyResponsiveLayout = applyResponsiveLayout
        if workspace and workspace.CurrentCamera and workspace.CurrentCamera.GetPropertyChangedSignal then
            pcall(function()
                maid:Connect(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), applyResponsiveLayout)
            end)
        end

        function Window:Notify(opts)
            return notifyMgr:Push(opts)
        end

        function Window:Dialog(opts)
            opts = opts or {}
            local t = themeMgr.Current
            local dOverlay = Services.Create("Frame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = Color3.fromRGB(0, 0, 0),
                BackgroundTransparency = 1,
                ZIndex = 700,
                Parent = main,
            }, {
                Services.Corner(16),
            })
            Animation.Tween(dOverlay, { BackgroundTransparency = 0.45 }, "Fast")

            local dCard = Services.Create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(360, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = t.Surface,
                BorderSizePixel = 0,
                ZIndex = 701,
                Parent = dOverlay,
            }, {
                Services.Corner(14),
                Services.Padding(20, 20, 18, 20),
                Services.ListLayout(12, Enum.FillDirection.Vertical),
            })
            Services.Stroke(t.Border, 1, 0.80).Parent = dCard
            local dScale = Services.Create("UIScale", { Scale = 0.90, Parent = dCard })
            Animation.Tween(dScale, { Scale = 1 }, 0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

            Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 20),
                Font = Enum.Font.GothamBold,
                Text = tostring(opts.Title or "Confirm"),
                TextSize = 16,
                TextColor3 = t.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                LayoutOrder = 1,
                ZIndex = 702,
                Parent = dCard,
            })

            Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                Font = Enum.Font.Gotham,
                Text = tostring(opts.Content or ""),
                TextSize = 12,
                TextColor3 = t.TextMuted,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextWrapped = true,
                RichText = true,
                LayoutOrder = 2,
                ZIndex = 702,
                Parent = dCard,
            })

            local btnRow = Services.Create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 34),
                LayoutOrder = 3,
                ZIndex = 702,
                Parent = dCard,
            }, {
                Services.ListLayout(8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center),
            })

            local function closeDialog()
                Animation.Tween(dScale, { Scale = 0.92 }, 0.16)
                Animation.Tween(dOverlay, { BackgroundTransparency = 1 }, 0.18)
                task.delay(0.18, function()
                    if dOverlay and dOverlay.Parent then
                        dOverlay:Destroy()
                    end
                end)
            end

            local buttons = opts.Buttons or {
                { Text = "OK", Style = "primary" },
            }
            for i, bDef in ipairs(buttons) do
                local st = string.lower(tostring(bDef.Style or "default"))
                local bg = st == "primary" and t.Accent or (st == "danger" and t.Danger or t.SurfaceElevated)
                local btn = Services.Create("TextButton", {
                    BackgroundColor3 = bg,
                    Size = UDim2.fromOffset(0, 32),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Font = Enum.Font.GothamSemibold,
                    Text = tostring(bDef.Text or "Button"),
                    TextSize = 12,
                    TextColor3 = st == "default" and t.Text or Color3.fromRGB(255, 255, 255),
                    AutoButtonColor = false,
                    LayoutOrder = i,
                    ZIndex = 703,
                    Parent = btnRow,
                }, {
                    Services.Corner(8),
                    Services.Padding(0, 14, 0, 14),
                })
                btn.MouseButton1Click:Connect(function()
                    closeDialog()
                    Services.SpawnCallback(bDef.Callback, onCallbackError)
                end)
            end
        end

        minBtn.MouseButton1Click:Connect(function()
            Window:Minimize()
        end)
        miniPill.MouseButton1Click:Connect(function()
            if not miniDragged then
                Window:Restore()
            end
        end)
        local closeGuard = 0
        local function requestClose()
            local now = os.clock()
            if now - closeGuard < 0.25 then
                return
            end
            closeGuard = now
            Window:Hide()
        end
        closeBtn.MouseButton1Click:Connect(requestClose)
        closeBtn.Activated:Connect(requestClose)
        -- Touch and gamepad taps do not always raise MouseButton1Click on every executor
        closeBtn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                requestClose()
            end
        end)

        -- Global keybind handler (Toggle UI + Ctrl+K Command Palette + Esc)
        maid:Connect(UIS.InputBegan, function(input, gameProcessed)
            if input.KeyCode == Enum.KeyCode.Escape and paletteOpen then
                closePalette()
                return
            end
            if input.KeyCode == Enum.KeyCode.K and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then
                if windowVisible then
                    if paletteOpen then
                        closePalette()
                    else
                        openPalette()
                    end
                end
                return
            end
            if not gameProcessed and toggleKey ~= Enum.KeyCode.None and input.KeyCode == toggleKey then
                Window:Toggle()
            end
        end)

        ----------------------------------------------------------------------------
        -- TABS & SECTIONS
        ----------------------------------------------------------------------------
        local navOrder = 0
        local function nextNavOrder()
            navOrder += 1
            return navOrder
        end

        function Window:AddCategory(text)
            local lbl = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 22),
                Font = Enum.Font.GothamBold,
                Text = string.upper(tostring(text or "")),
                TextSize = 10,
                TextColor3 = themeMgr.Current.TextDim,
                TextXAlignment = Enum.TextXAlignment.Left,
                LayoutOrder = nextNavOrder(),
                ZIndex = 14,
                Parent = tabScroll,
            }, {
                Services.Padding(6, 0, 0, 8),
            })
            themeMgr:Bind(lbl, "TextColor3", "TextDim")
            table.insert(categories, lbl)
            return lbl
        end

        selectTab = function(targetTab)
            if activeTab == targetTab or not targetTab then
                return
            end
            local prev = activeTab
            activeTab = targetTab

            for _, tb in ipairs(tabs) do
                local isAct = tb == targetTab
                local t = themeMgr.Current
                Animation.Tween(tb._button, {
                    BackgroundColor3 = isAct and t.Accent or t.Surface,
                    BackgroundTransparency = isAct and 0.84 or 1,
                }, "Fast")
                Animation.Tween(tb._title, {
                    TextColor3 = isAct and t.Text or t.TextMuted,
                }, "Fast")
                if tb._icon then
                    if tb._icon:IsA("TextLabel") then
                        Animation.Tween(tb._icon, { TextColor3 = isAct and t.Accent or t.TextDim }, "Fast")
                    elseif tb._icon:IsA("ImageLabel") then
                        Animation.Tween(tb._icon, { ImageColor3 = isAct and t.Accent or t.TextDim }, "Fast")
                    end
                end
            end

            -- Glide the spring active indicator bar
            activeBar.Visible = true
            task.defer(function()
                if targetTab._button and targetTab._button.Parent then
                    local relY = targetTab._button.AbsolutePosition.Y - sidebar.AbsolutePosition.Y + 8
                    activeBarSpring:SetTarget(relY)
                end
            end)

            -- Cross-slide page transition
            if prev then
                prev._page.Visible = false
            end
            targetTab._page.Visible = true
            targetTab._page.Position = UDim2.fromOffset(0, 12)
            Animation.Tween(targetTab._page, { Position = UDim2.fromOffset(0, 0) }, 0.26, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
        end

        function Window:AddTab(tabOpts)
            if type(tabOpts) == "string" then
                tabOpts = { Name = tabOpts }
            end
            tabOpts = tabOpts or {}
            local tabName = tostring(tabOpts.Name or ("Tab " .. tostring(#tabs + 1)))
            local columns = tonumber(tabOpts.Columns) or 2
            if isMobile then
                columns = 1
            end

            local tabBtn = Services.Create("TextButton", {
                Name = "Tab_" .. tabName,
                BackgroundColor3 = themeMgr.Current.Accent,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 36),
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = nextNavOrder(),
                ZIndex = 14,
                Parent = tabScroll,
            }, {
                Services.Corner(9),
            })

            -- Icon is optional: without one the label gets the full row
            local hasIcon = tabOpts.Icon ~= nil and tabOpts.Icon ~= false and tabOpts.Icon ~= ""
            local iconHolder, tabIcon
            if hasIcon then
                iconHolder = Services.Create("Frame", {
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 10, 0.5, 0),
                    Size = UDim2.fromOffset(18, 18),
                    ZIndex = 15,
                    Parent = tabBtn,
                })
                tabIcon = Icons.Render(iconHolder, tabOpts.Icon, themeMgr.Current.TextDim, 16, 15)
            end

            local tabTitle = Services.Create("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(hasIcon and 34 or 12, 0),
                Size = UDim2.new(1, hasIcon and -68 or -24, 1, 0),
                Font = Enum.Font.GothamSemibold,
                Text = tabName,
                TextSize = 13,
                TextColor3 = themeMgr.Current.TextMuted,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 15,
                Parent = tabBtn,
            })

            local badge = Services.Create("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -8, 0.5, 0),
                Size = UDim2.fromOffset(0, 17),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = themeMgr.Current.Accent,
                BackgroundTransparency = 0.80,
                Font = Enum.Font.GothamBold,
                Text = tabOpts.Badge and tostring(tabOpts.Badge) or "",
                TextSize = 9,
                TextColor3 = themeMgr.Current.Accent,
                Visible = tabOpts.Badge ~= nil,
                ZIndex = 15,
                Parent = tabBtn,
            }, {
                Services.Corner(99),
                Services.Padding(0, 6, 0, 6),
            })
            themeMgr:Bind(badge, "BackgroundColor3", "Accent")
            themeMgr:Bind(badge, "TextColor3", "Accent")

            -- Tab Page Scroll
            local page = Services.Create("ScrollingFrame", {
                Name = "Page_" .. tabName,
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                ScrollBarThickness = 3,
                ScrollBarImageColor3 = themeMgr.Current.Accent,
                BorderSizePixel = 0,
                CanvasSize = UDim2.fromOffset(0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                Visible = false,
                ZIndex = 13,
                Parent = contentHost,
            }, {
                Services.Padding(16, 16, 20, 16),
            })
            themeMgr:Bind(page, "ScrollBarImageColor3", "Accent")

            -- Optional page header
            local headerH = 0
            if tabOpts.Title or tabOpts.Description then
                headerH = tabOpts.Description and 48 or 30
                local pHeader = Services.Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, headerH),
                    ZIndex = 14,
                    Parent = page,
                })
                local hTitle = Services.Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 22),
                    Font = Enum.Font.GothamBold,
                    Text = tostring(tabOpts.Title or tabName),
                    TextSize = 18,
                    TextColor3 = themeMgr.Current.Text,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 14,
                    Parent = pHeader,
                })
                themeMgr:Bind(hTitle, "TextColor3", "Text")
                if tabOpts.Description then
                    local hDesc = Services.Create("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromOffset(0, 23),
                        Size = UDim2.new(1, 0, 0, 16),
                        Font = Enum.Font.Gotham,
                        Text = tostring(tabOpts.Description),
                        TextSize = 12,
                        TextColor3 = themeMgr.Current.TextDim,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 14,
                        Parent = pHeader,
                    })
                    themeMgr:Bind(hDesc, "TextColor3", "TextDim")
                end
            end

            local colsWrap = Services.Create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(0, headerH),
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                ZIndex = 13,
                Parent = page,
            })

            local leftCol = Services.Create("Frame", {
                Name = "LeftColumn",
                BackgroundTransparency = 1,
                Position = UDim2.fromScale(0, 0),
                Size = columns == 2 and UDim2.new(0.5, -6, 0, 0) or UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                ZIndex = 13,
                Parent = colsWrap,
            }, {
                Services.ListLayout(12, Enum.FillDirection.Vertical),
            })

            local rightCol = nil
            if columns == 2 then
                rightCol = Services.Create("Frame", {
                    Name = "RightColumn",
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.fromScale(1, 0),
                    Size = UDim2.new(0.5, -6, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 13,
                    Parent = colsWrap,
                }, {
                    Services.ListLayout(12, Enum.FillDirection.Vertical),
                })
            end

            local Tab = {
                Name = tabName,
                _button = tabBtn,
                _title = tabTitle,
                _icon = tabIcon,
                _badge = badge,
                _hasBadge = tabOpts.Badge ~= nil,
                _page = page,
                _sectionCount = 0,
                _defaultSection = nil,
            }

            tabBtn.MouseEnter:Connect(function()
                if activeTab ~= Tab then
                    Animation.Tween(tabBtn, { BackgroundColor3 = themeMgr.Current.Surface, BackgroundTransparency = 0.45 }, "Fast")
                end
            end)
            tabBtn.MouseLeave:Connect(function()
                if activeTab ~= Tab then
                    Animation.Tween(tabBtn, { BackgroundTransparency = 1 }, "Fast")
                end
            end)
            tabBtn.MouseButton1Click:Connect(function()
                selectTab(Tab)
            end)

            themeMgr:Listen(function(cur)
                local isAct = activeTab == Tab
                tabBtn.BackgroundColor3 = isAct and cur.Accent or cur.Surface
                tabBtn.BackgroundTransparency = isAct and 0.84 or 1
                tabTitle.TextColor3 = isAct and cur.Text or cur.TextMuted
                if tabIcon then
                    if tabIcon:IsA("TextLabel") then
                        tabIcon.TextColor3 = isAct and cur.Accent or cur.TextDim
                    elseif tabIcon:IsA("ImageLabel") then
                        tabIcon.ImageColor3 = isAct and cur.Accent or cur.TextDim
                    elseif tabIcon.Name == "IconBars" then
                        local tone = isAct and cur.Accent or cur.TextDim
                        for _, bar in ipairs(tabIcon:GetChildren()) do
                            if bar:IsA("Frame") then
                                bar.BackgroundColor3 = tone
                            end
                        end
                    end
                end
            end)

            tooltipMgr:Attach(tabBtn, function()
                return sidebarCollapsed and tabName or nil
            end)

            function Tab:SetBadge(val)
                if val == nil or val == "" then
                    self._hasBadge = false
                    badge.Visible = false
                else
                    self._hasBadge = true
                    badge.Text = tostring(val)
                    badge.Visible = not sidebarCollapsed
                end
            end

            function Tab:Select()
                selectTab(self)
            end

            function Tab:AddSection(secOpts)
                if type(secOpts) == "string" then
                    secOpts = { Name = secOpts }
                end
                secOpts = secOpts or {}
                local secName = tostring(secOpts.Name or "Section")
                self._sectionCount += 1

                local side = secOpts.Side
                local parentCol = leftCol
                if columns == 2 then
                    if side == "Right" or side == "right" or side == 2 then
                        parentCol = rightCol
                    elseif side == "Left" or side == "left" or side == 1 then
                        parentCol = leftCol
                    else
                        parentCol = (self._sectionCount % 2 == 0) and rightCol or leftCol
                    end
                end

                local card = Services.Create("Frame", {
                    Name = "Section_" .. secName,
                    BackgroundColor3 = themeMgr.Current.Surface,
                    BackgroundTransparency = 0.12,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    LayoutOrder = self._sectionCount,
                    ClipsDescendants = true,
                    ZIndex = 14,
                    Parent = parentCol,
                }, {
                    Services.Corner(12),
                })
                themeMgr:Bind(card, "BackgroundColor3", "Surface")
                local secStroke = Services.Stroke(themeMgr.Current.Border, 1, themeMgr.Current.BorderTransparency)
                secStroke.Parent = card
                themeMgr:Bind(secStroke, "Color", "Border")

                local showHeader = secOpts.Header ~= false
                local collapsed = secOpts.Collapsed == true
                local collapsible = secOpts.Collapsible == true and showHeader

                local secHeader, chevHolder
                if showHeader then
                secHeader = Services.Create("TextButton", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 38),
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 15,
                    Parent = card,
                })

                local accentDot = Services.Create("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 12, 0.5, 0),
                    Size = UDim2.fromOffset(4, 14),
                    BackgroundColor3 = themeMgr.Current.Accent,
                    BorderSizePixel = 0,
                    ZIndex = 16,
                    Parent = secHeader,
                }, { Services.Corner(4) })
                themeMgr:Bind(accentDot, "BackgroundColor3", "Accent")

                local secTitle = Services.Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(24, 0),
                    Size = UDim2.new(1, -56, 1, 0),
                    Font = Enum.Font.GothamBold,
                    Text = secName,
                    TextSize = 13,
                    TextColor3 = themeMgr.Current.Text,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 16,
                    Parent = secHeader,
                })
                themeMgr:Bind(secTitle, "TextColor3", "Text")

                if collapsible then
                    local chevWrap = Services.Create("Frame", {
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.new(1, -12, 0.5, 0),
                        Size = UDim2.fromOffset(14, 14),
                        BackgroundTransparency = 1,
                        ZIndex = 16,
                        Parent = secHeader,
                    })
                    chevHolder = Icons.BuildChevron(chevWrap, themeMgr.Current.TextDim, 10, collapsed and "right" or "down")
                end

                end

                local secBody = Services.Create("Frame", {
                    Name = "Items",
                    BackgroundTransparency = 1,
                    Position = UDim2.fromOffset(0, showHeader and 36 or 0),
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Visible = not collapsed,
                    ZIndex = 15,
                    Parent = card,
                }, {
                    Services.Padding(showHeader and 2 or 14, 12, 12, 12),
                    Services.ListLayout(8, Enum.FillDirection.Vertical),
                })

                if collapsible then
                    secHeader.MouseButton1Click:Connect(function()
                        collapsed = not collapsed
                        secBody.Visible = not collapsed
                        if chevHolder then
                            Animation.Tween(chevHolder, { Rotation = collapsed and -90 or 0 }, "Fast")
                        end
                    end)
                end

                local itemOrder = 0
                local ctx = {
                    Tab = Tab,
                    SectionName = secName,
                    Theme = themeMgr,
                    Config = configMgr,
                    Flags = flags,
                    Elements = elements,
                    FlagChanged = flagChanged,
                    Tooltip = tooltipMgr,
                    KeybindHUD = keybindHUD,
                    ColorPopover = colorPopover,
                    DropdownController = dropdownController,
                    Notify = notifyMgr,
                    Maid = maid,
                    SearchIndex = searchIndex,
                    OnError = onCallbackError,
                    NextOrder = function()
                        itemOrder += 1
                        return itemOrder
                    end,
                }

                local Section = {
                    Name = secName,
                    Instance = card,
                }

                function Section:AddLabel(o) return Basic.AddLabel(secBody, ctx, o) end
                function Section:AddDivider(o) return Basic.AddDivider(secBody, ctx, o) end
                function Section:AddParagraph(o) return Basic.AddParagraph(secBody, ctx, o) end
                function Section:AddHero(o) return Basic.AddHero(secBody, ctx, o) end
                function Section:AddButton(o) return Basic.AddButton(secBody, ctx, o) end
                function Section:AddToggle(o) return Basic.AddToggle(secBody, ctx, o) end
                function Section:AddSlider(o) return Interactive.AddSlider(secBody, ctx, o) end
                function Section:AddDropdown(o) return Interactive.AddDropdown(secBody, ctx, o) end
                function Section:AddInput(o) return Interactive.AddInput(secBody, ctx, o) end
                function Section:AddKeybind(o) return Interactive.AddKeybind(secBody, ctx, o) end
                function Section:AddColorPicker(o) return Interactive.AddColorPicker(secBody, ctx, o) end
                function Section:AddProgressBar(o) return Extras.AddProgressBar(secBody, ctx, o) end
                function Section:AddStatCard(o) return Extras.AddStatCard(secBody, ctx, o) end
                function Section:AddSegmented(o) return Extras.AddSegmented(secBody, ctx, o) end

                return Section
            end

            -- Full Sub-Tabs inside a Tab (swaps entire dual-column section views smoothly)
            function Tab:AddSubTabs(subOpts)
                subOpts = subOpts or {}
                local names = subOpts.Tabs or subOpts.Options or { "General", "Advanced" }
                local bar = Services.Create("Frame", {
                    Name = "SubTabBar",
                    BackgroundColor3 = themeMgr.Current.Input,
                    Size = UDim2.new(1, 0, 0, 34),
                    ZIndex = 15,
                    Parent = leftCol,
                }, {
                    Services.Corner(9),
                    Services.Padding(3, 3, 3, 3),
                })
                themeMgr:Bind(bar, "BackgroundColor3", "Input")
                Services.Stroke(themeMgr.Current.Border, 1, 0.90).Parent = bar

                local count = math.max(1, #names)
                local subPill = Services.Create("Frame", {
                    Size = UDim2.new(1 / count, 0, 1, 0),
                    Position = UDim2.fromScale(0, 0),
                    BackgroundColor3 = themeMgr.Current.Accent,
                    ZIndex = 16,
                    Parent = bar,
                }, { Services.Corner(7) })
                themeMgr:Bind(subPill, "BackgroundColor3", "Accent")
                local subSpring = Animation.Spring.new(0, 380, 28, function(xs)
                    subPill.Position = UDim2.fromScale(xs, 0)
                end)
                maid:Give(subSpring)

                local subWrap = Services.Create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    ZIndex = 14,
                    Parent = leftCol,
                })

                local subBtns = {}
                local subPages = {}
                local subAPIs = {}
                local activeIdx = 1

                local function selectSub(idx)
                    activeIdx = idx
                    subSpring:SetTarget((idx - 1) / count)
                    for i, b in ipairs(subBtns) do
                        Animation.Tween(b, { TextColor3 = i == idx and Color3.fromRGB(255, 255, 255) or themeMgr.Current.TextMuted }, "Fast")
                    end
                    for i, pg in ipairs(subPages) do
                        pg.Visible = (i == idx)
                    end
                end

                for i, sName in ipairs(names) do
                    local btn = Services.Create("TextButton", {
                        BackgroundTransparency = 1,
                        Position = UDim2.fromScale((i - 1) / count, 0),
                        Size = UDim2.new(1 / count, 0, 1, 0),
                        Font = Enum.Font.GothamSemibold,
                        Text = tostring(sName),
                        TextSize = 11,
                        TextColor3 = i == 1 and Color3.fromRGB(255, 255, 255) or themeMgr.Current.TextMuted,
                        AutoButtonColor = false,
                        ZIndex = 17,
                        Parent = bar,
                    })
                    table.insert(subBtns, btn)

                    local subBody = Services.Create("Frame", {
                        Name = "SubPage_" .. tostring(sName),
                        BackgroundTransparency = 1,
                        Size = UDim2.new(1, 0, 0, 0),
                        AutomaticSize = Enum.AutomaticSize.Y,
                        Visible = (i == 1),
                        ZIndex = 14,
                        Parent = subWrap,
                    }, {
                        Services.ListLayout(8, Enum.FillDirection.Vertical),
                    })
                    table.insert(subPages, subBody)

                    local subOrder = 0
                    local subCtx = {
                        Tab = Tab,
                        SectionName = tabName .. " / " .. tostring(sName),
                        Theme = themeMgr,
                        Config = configMgr,
                        Flags = flags,
                        Elements = elements,
                        FlagChanged = flagChanged,
                        Tooltip = tooltipMgr,
                        KeybindHUD = keybindHUD,
                        ColorPopover = colorPopover,
                        DropdownController = dropdownController,
                        Notify = notifyMgr,
                        Maid = maid,
                        SearchIndex = searchIndex,
                        OnError = onCallbackError,
                        NextOrder = function() subOrder += 1 return subOrder end,
                    }
                    local subAPI = {
                        Name = tostring(sName),
                        Select = function() selectSub(i) end,
                        AddLabel = function(_, o) return Basic.AddLabel(subBody, subCtx, o) end,
                        AddDivider = function(_, o) return Basic.AddDivider(subBody, subCtx, o) end,
                        AddParagraph = function(_, o) return Basic.AddParagraph(subBody, subCtx, o) end,
                        AddHero = function(_, o) return Basic.AddHero(subBody, subCtx, o) end,
                        AddButton = function(_, o) return Basic.AddButton(subBody, subCtx, o) end,
                        AddToggle = function(_, o) return Basic.AddToggle(subBody, subCtx, o) end,
                        AddSlider = function(_, o) return Interactive.AddSlider(subBody, subCtx, o) end,
                        AddDropdown = function(_, o) return Interactive.AddDropdown(subBody, subCtx, o) end,
                        AddInput = function(_, o) return Interactive.AddInput(subBody, subCtx, o) end,
                        AddKeybind = function(_, o) return Interactive.AddKeybind(subBody, subCtx, o) end,
                        AddColorPicker = function(_, o) return Interactive.AddColorPicker(subBody, subCtx, o) end,
                        AddProgressBar = function(_, o) return Extras.AddProgressBar(subBody, subCtx, o) end,
                        AddStatCard = function(_, o) return Extras.AddStatCard(subBody, subCtx, o) end,
                        AddSegmented = function(_, o) return Extras.AddSegmented(subBody, subCtx, o) end,
                    }
                    subAPIs[tostring(sName)] = subAPI
                    subAPIs[i] = subAPI

                    btn.MouseButton1Click:Connect(function() selectSub(i) end)
                end

                return subAPIs
            end

            -- Direct Tab:AddX shortcuts delegate to a default section seamlessly
            local function ensureDefaultSection()
                if not Tab._defaultSection then
                    Tab._defaultSection = Tab:AddSection({ Name = tabOpts.DefaultSectionName or tabName, Side = "Left" })
                end
                return Tab._defaultSection
            end

            function Tab:AddLabel(o) return ensureDefaultSection():AddLabel(o) end
            function Tab:AddDivider(o) return ensureDefaultSection():AddDivider(o) end
            function Tab:AddParagraph(o) return ensureDefaultSection():AddParagraph(o) end
            function Tab:AddHero(o) return ensureDefaultSection():AddHero(o) end
            function Tab:AddButton(o) return ensureDefaultSection():AddButton(o) end
            function Tab:AddToggle(o) return ensureDefaultSection():AddToggle(o) end
            function Tab:AddSlider(o) return ensureDefaultSection():AddSlider(o) end
            function Tab:AddDropdown(o) return ensureDefaultSection():AddDropdown(o) end
            function Tab:AddInput(o) return ensureDefaultSection():AddInput(o) end
            function Tab:AddKeybind(o) return ensureDefaultSection():AddKeybind(o) end
            function Tab:AddColorPicker(o) return ensureDefaultSection():AddColorPicker(o) end
            function Tab:AddProgressBar(o) return ensureDefaultSection():AddProgressBar(o) end
            function Tab:AddStatCard(o) return ensureDefaultSection():AddStatCard(o) end
            function Tab:AddSegmented(o) return ensureDefaultSection():AddSegmented(o) end

            -- Sync icon button into Mobile Bottom Dock
            local dockBtn = Services.Create("TextButton", {
                BackgroundColor3 = themeMgr.Current.Accent,
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(36, 32),
                Text = "",
                AutoButtonColor = false,
                ZIndex = 41,
                Parent = mobileDock,
            }, { Services.Corner(8) })
            if hasIcon then
                Icons.Render(dockBtn, tabOpts.Icon, themeMgr.Current.TextMuted, 15, 42)
            else
                Services.Create("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    Font = Enum.Font.GothamBold,
                    Text = string.sub(tabName, 1, 2),
                    TextSize = 11,
                    TextColor3 = themeMgr.Current.TextMuted,
                    Parent = dockBtn,
                })
            end
            dockBtn.MouseButton1Click:Connect(function()
                selectTab(Tab)
            end)
            Tab._dockBtn = dockBtn

            table.insert(tabs, Tab)
            if #tabs == 1 then
                selectTab(Tab)
            end
            return Tab
        end

        ----------------------------------------------------------------------------
        -- BUILT-IN ONE-LINE DASHBOARD & SETTINGS TABS
        ----------------------------------------------------------------------------
        -- Always-on landing tab with the live stats panel
        function Window:AddDashboardTab(tabOpts)
            tabOpts = tabOpts or {}
            if self._dashboardTab and not tabOpts.Force then
                return self._dashboardTab
            end

            local dashTab = self:AddTab({
                Name = tabOpts.Name or "Dashboard",
                Icon = tabOpts.Icon or "dashboard",
                Title = tabOpts.Title or "Dashboard",
                Description = tabOpts.Description or "Live session stats.",
                Columns = tabOpts.Columns or 1,
            })
            self._dashboardTab = dashTab

            -- Brand hero: the hub logo greets the user on the landing tab
            if tabOpts.Hero ~= false then
                local heroSec = dashTab:AddSection({ Name = "Brand", Side = "Left", Header = false })
                heroSec:AddHero({
                    Title = titleText,
                    Subtitle = subtitleText or "",
                    Logo = options.Logo,
                    LogoSize = tonumber(tabOpts.LogoSize) or 54,
                })
            end

            local stats = dashTab:AddSection({ Name = tabOpts.SectionName or "Live Stats", Side = "Left", Header = false })
            local playersCard = stats:AddStatCard({ Name = "Players", Value = "0", Icon = "users" })
            local pingCard = stats:AddStatCard({ Name = "Ping", Value = "--", Icon = "zap" })
            local fpsCard = stats:AddStatCard({ Name = "FPS", Value = "--", Icon = "dashboard" })
            local uptimeBar = stats:AddProgressBar({ Name = "Session", Value = 0, Max = 60, Suffix = "s" })

            local runService = Services.RunService
            local stepEvent = runService and (runService.RenderStepped or runService.Heartbeat)
            if stepEvent then
                local frames, frameAcc, secondAcc = 0, 0, 0
                local startedAt = os.clock()
                maid:Give(stepEvent:Connect(function(dt)
                    frames += 1
                    frameAcc += dt
                    secondAcc += dt
                    if secondAcc < 1 then
                        return
                    end
                    secondAcc = 0

                    pcall(function()
                        if Services.Players then
                            playersCard:Set(tostring(#Services.Players:GetPlayers()))
                        end
                        local ping
                        local statsService = Services.Stats
                        if statsService then
                            local network = statsService:FindFirstChild("Network")
                            local server = network and network:FindFirstChild("ServerStatsItem")
                            local pingItem = server and server:FindFirstChild("Data Ping")
                            if pingItem then
                                ping = math.floor(tonumber(pingItem:GetValue()) or 0)
                            end
                        end
                        pingCard:Set(ping and (tostring(ping) .. " ms") or "--")
                        fpsCard:Set(tostring(frameAcc > 0 and math.floor(frames / frameAcc + 0.5) or 0))
                        uptimeBar:Set(math.floor(os.clock() - startedAt) % 60, 60)
                    end)
                    frames, frameAcc = 0, 0
                end))
            end

            return dashTab
        end

        -- Switches to a tab by name (or index) and returns it, or nil when not found
        function Window:SelectTab(nameOrIndex)
            if type(nameOrIndex) == "number" then
                local byIndex = tabs[nameOrIndex]
                if byIndex then
                    selectTab(byIndex)
                    return byIndex
                end
                return nil
            end
            for _, tab in ipairs(tabs) do
                if tab.Name == nameOrIndex then
                    selectTab(tab)
                    return tab
                end
            end
            return nil
        end

        function Window:AddSettingsTab(tabName)
            local sTab = self:AddTab({
                Name = tabName or "Settings",
                Icon = "settings",
                Title = "Settings & Customization",
                Description = "Live themes, glass effects, keybinds, and JSON configs.",
            })

            self._settingsTab = sTab

            local themeSec = sTab:AddSection({ Name = "Appearance", Side = "Left" })
            themeSec:AddDropdown({
                Name = "Theme Preset (" .. tostring(#Themes.Order) .. ")",
                Options = Themes.Order,
                Default = themeMgr.Name,
                Searchable = true,
                Flag = "_AkyrisTheme",
                Tooltip = "Search across " .. tostring(#Themes.Order) .. " handcrafted theme presets",
                Callback = function(selected)
                    themeMgr:SetTheme(selected, true)
                end,
            })
            themeSec:AddDropdown({
                Name = "Gradient Color (" .. tostring(#Themes.ColorOrder) .. ")",
                Options = Themes.ColorOrder,
                Default = Themes.ColorOrder[1],
                Searchable = true,
                Flag = "_AkyrisColorPreset",
                Tooltip = "Search across " .. tostring(#Themes.ColorOrder) .. " handcrafted 3-stop gradient palettes",
                Callback = function(selected)
                    themeMgr:SetColorPreset(selected)
                end,
            })
            themeSec:AddColorPicker({
                Name = "Custom Accent",
                Default = themeMgr.Current.Accent,
                Flag = "_AkyrisAccent",
                Callback = function(col)
                    themeMgr:SetAccent(col)
                end,
            })
            themeSec:AddSlider({
                Name = "Glass Transparency",
                Min = 0,
                Max = 0.4,
                Increment = 0.01,
                Default = themeMgr.Current.GlassTransparency,
                Flag = "_AkyrisGlass",
                Callback = function(v)
                    themeMgr:SetTransparency(v)
                end,
            })
            themeSec:AddSlider({
                Name = "UI Scale",
                Min = 0.75,
                Max = 1.30,
                Increment = 0.05,
                Default = Services.Round(userScale, 2),
                Suffix = "x",
                Flag = "_AkyrisScale",
                Callback = function(v)
                    Window:SetScale(v)
                end,
            })
            themeSec:AddToggle({
                Name = "Ambient Glass Glow",
                Description = "Soft animated ambient glow orbs inside shell",
                Default = ambientEnabled,
                Flag = "_AkyrisAmbient",
                Callback = function(v)
                    Window:SetAmbientGlow(v)
                end,
            })
            themeSec:AddToggle({
                Name = "Show Watermark",
                Description = "Floating FPS, ping, and clock bar",
                Default = watermarkVisible,
                Flag = "_AkyrisWatermark",
                Callback = function(v)
                    Window:SetWatermark(v)
                end,
            })
            themeSec:AddToggle({
                Name = "Show Keybinds HUD",
                Description = "Floating overlay of active keybinds",
                Default = keybindHUD:IsVisible(),
                Flag = "_AkyrisKeybindHUD",
                Callback = function(v)
                    Window:SetKeybindHUD(v)
                end,
            })
            themeSec:AddKeybind({
                Name = "Toggle Menu Key",
                Default = toggleKey,
                Flag = "_AkyrisToggleKey",
                ChangedCallback = function(k)
                    toggleKey = k
                end,
            })

            local cfgSec = sTab:AddSection({ Name = "Config Manager", Side = "Right" })
            local cfgName = "default"
            local selectedCfg = ""

            cfgSec:AddInput({
                Name = "Config Name",
                Placeholder = "e.g. legit, rage, visual",
                Default = "default",
                Callback = function(txt)
                    cfgName = txt ~= "" and txt or "default"
                end,
            })

            local cfgDropdown = cfgSec:AddDropdown({
                Name = "Saved Configs",
                Options = configMgr:List(),
                Placeholder = "No saved configs yet",
                AllowEmpty = true,
                Searchable = true,
                Callback = function(sel)
                    selectedCfg = sel
                    if sel ~= "" then
                        cfgName = sel
                    end
                end,
            })

            local function refreshCfgList()
                local list = configMgr:List()
                cfgDropdown:Refresh(list, false)
            end

            cfgSec:AddButton({
                Name = "Save Config",
                Style = "primary",
                Icon = "save",
                Callback = function()
                    local ok, name = configMgr:Save(cfgName)
                    refreshCfgList()
                    notifyMgr:Push({
                        Title = ok and "Config Saved" or "Save Failed",
                        Content = ok and ("Saved '" .. tostring(name) .. "' successfully.") or tostring(name),
                        Type = ok and "success" or "error",
                        Duration = 3,
                    })
                end,
            })

            cfgSec:AddButton({
                Name = "Load Selected Config",
                Icon = "load",
                Callback = function()
                    local target = selectedCfg ~= "" and selectedCfg or cfgName
                    local ok, info = configMgr:Load(target)
                    notifyMgr:Push({
                        Title = ok and "Config Loaded" or "Load Failed",
                        Content = ok and ("Applied " .. tostring(info) .. " settings from '" .. target .. "'.") or tostring(info),
                        Type = ok and "success" or "error",
                        Duration = 3,
                    })
                end,
            })

            cfgSec:AddButton({
                Name = "Set as Auto-Load",
                Icon = "zap",
                Callback = function()
                    local target = selectedCfg ~= "" and selectedCfg or cfgName
                    local ok, name = configMgr:SetAutoLoad(target)
                    notifyMgr:Push({
                        Title = "Auto-Load Updated",
                        Content = ok and ("'" .. name .. "' will load automatically.") or "Failed to set auto-load.",
                        Type = "info",
                        Duration = 3,
                    })
                end,
            })

            cfgSec:AddButton({
                Name = "Export JSON to Clipboard",
                Icon = "copy",
                Callback = function()
                    local ok = configMgr:ExportToClipboard()
                    notifyMgr:Push({
                        Title = "Export Config",
                        Content = ok and "Copied JSON config to clipboard." or "Clipboard API unavailable in this environment.",
                        Type = ok and "success" or "warning",
                        Duration = 3,
                    })
                end,
            })
            cfgSec:AddButton({
                Name = "Import JSON from Clipboard",
                Icon = "load",
                Callback = function()
                    local ok, info = configMgr:ImportFromClipboard()
                    notifyMgr:Push({
                        Title = ok and "Config Imported" or "Import Failed",
                        Content = ok and ("Applied " .. tostring(info) .. " settings from clipboard.") or tostring(info),
                        Type = ok and "success" or "error",
                        Duration = 3,
                    })
                end,
            })

            cfgSec:AddButton({
                Name = "Reset to Defaults",
                Description = "Restores all hub settings to default values",
                Icon = "refresh",
                Callback = function()
                    Window:Dialog({
                        Title = "Reset All Settings?",
                        Content = "Every registered Akyris Hub flag will be restored to its default value.",
                        Buttons = {
                            { Text = "Cancel", Style = "default" },
                            {
                                Text = "Reset",
                                Style = "danger",
                                Callback = function()
                                    local ok, count = configMgr:ResetToDefaults(false)
                                    notifyMgr:Push({
                                        Title = "Defaults Restored",
                                        Content = string.format("Reset %d settings back to default.", count or 0),
                                        Type = ok and "info" or "error",
                                        Duration = 3,
                                    })
                                end,
                            },
                        },
                    })
                end,
            })

            cfgSec:AddButton({
                Name = "Delete Config",
                Style = "danger",
                Icon = "trash",
                Callback = function()
                    local target = selectedCfg ~= "" and selectedCfg or cfgName
                    local ok, name = configMgr:Delete(target)
                    refreshCfgList()
                    notifyMgr:Push({
                        Title = ok and "Config Deleted" or "Delete Failed",
                        Content = ok and ("Removed '" .. tostring(name) .. "'.") or tostring(name),
                        Type = ok and "warning" or "error",
                        Duration = 3,
                    })
                end,
            })

            local sysSec = sTab:AddSection({ Name = "Session", Side = "Left" })
            sysSec:AddButton({
                Name = "Hold to Unload Akyris Hub",
                Description = "Cleanly disconnects all listeners & removes UI",
                Style = "danger",
                HoldDuration = 1.0,
                Icon = "power",
                Callback = function()
                    Window:Destroy()
                end,
            })

            return sTab
        end

        ----------------------------------------------------------------------------
        -- BUILT-IN ONE-LINE CHANGELOG / UPDATE LOG TAB
        ----------------------------------------------------------------------------
        function Window:AddChangelogTab(entries, tabName)
            --[[ Changelog tab; the created tab is remembered for SelectTab lookups ]]
            entries = entries or {
                {
                    Date = "Internal Release",
                    Badge = "LATEST",
                    Notes = {
                        "Initial private Akyris Hub UI framework",
                        "Damped spring physics, " .. tostring(#Themes.Order) .. " live themes, " .. tostring(#Themes.ColorOrder) .. " gradient palettes, Ctrl+K Command Palette",
                        "Live 3-stop accent gradients across buttons, sliders, pills and loaders",
                        "Inline Toggle Keybind & floating HSV+Alpha ColorPicker popover",
                        "Reactive DependsOn visibility, Keybinds HUD, collapsible sidebar rail",
                        "Sub-Tabs, ProgressBar, StatCard, Segmented, Splash Loader & Mobile Dock",
                        "JSON Config Manager with Alpha persistence, Import/Export & Reset",
                    },
                },
            }
            local cTab = self:AddTab({
                Name = tabName or "Changelog",
                Icon = "clock",
                Title = "Akyris Hub Changelog",
                Description = "Internal release notes and module status.",
                Columns = 1,
            })
            self._changelogTab = cTab
            for _, entry in ipairs(entries) do
                local sec = cTab:AddSection({ Name = tostring(entry.Title or "Release Notes") .. (entry.Date and ("  —  " .. tostring(entry.Date)) or "") })
                local bodyLines = {}
                for _, line in ipairs(entry.Notes or {}) do
                    table.insert(bodyLines, "• " .. tostring(line))
                end
                sec:AddParagraph({
                    Title = entry.Title or "Changes",
                    Badge = entry.Badge,
                    Content = table.concat(bodyLines, "\n"),
                })
            end
            return cTab
        end

        function Window:Destroy()
            if destroyed then
                return
            end
            destroyed = true
            self.OnDestroy:Fire()
            setBlur(false)
            local store = getGlobalStore()
            if store._AKYRIS_UI_ACTIVE == self then
                pcall(function()
                    store._AKYRIS_UI_ACTIVE = nil
                end)
            end
            maid:Clean()
            Animation.StopAll()
        end

        function Window:GetFlag(flag)
            return flags[flag]
        end

        function Window:LoadAutoConfig()
            local autoName = configMgr:GetAutoLoad()
            if autoName then
                local ok, count = configMgr:Load(autoName)
                if ok then
                    notifyMgr:Push({
                        Title = "Auto-Loaded Config",
                        Content = string.format("Loaded '%s' (%d settings).", autoName, count or 0),
                        Type = "info",
                        Duration = 3.2,
                    })
                end
            end
        end

        -- Register active singleton (pcall: _G can be readonly in some executors)
        if singleton then
            local store = getGlobalStore()
            pcall(function()
                store._AKYRIS_UI_ACTIVE = Window
            end)
        end

        -- Smooth entrance animation!
        windowScale.Scale = userScale * 0.89
        Animation.Tween(windowScale, { Scale = userScale }, 0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
        setBlur(true)

        -- Expose drag controller helper
        Window.SetPosition = function(_, pos, instant)
            dragCtrl.SetPosition(pos, instant)
        end

        applyResponsiveLayout()

        if options.Dashboard ~= false then
            Window:AddDashboardTab(type(options.Dashboard) == "table" and options.Dashboard or {})
        end

        return Window
    end

    function Akyris:ShowLoader(opts)
        local parent = Services.GetGuiParent()
        if not parent then return end
        local sg = Services.Create("ScreenGui", {
            Name = Services.RandomName("AkyrisLoader_"),
            IgnoreGuiInset = true,
            ResetOnSpawn = false,
            DisplayOrder = 250,
            Parent = parent,
        })
        local tm = Themes.CreateManager((opts and opts.Theme) or Akyris.DefaultTheme)
        Loader.Show(sg, tm, opts)
        tm:Destroy()
        sg:Destroy()
    end

    function Akyris:Notify(opts)
        local store = getGlobalStore()
        if store._AKYRIS_UI_ACTIVE then
            return store._AKYRIS_UI_ACTIVE:Notify(opts)
        end
        return nil
    end

    function Akyris:Unload()
        local store = getGlobalStore()
        if store._AKYRIS_UI_ACTIVE then
            store._AKYRIS_UI_ACTIVE:Destroy()
        end
    end

    return Akyris
end

return __AkyrisRequire("Akyris")

end)()

--[[
    AKYRIS HUB UI - DEMO + EXPORT

    One file, two ways to use it:

      1) See the UI right away (demo included):
         loadstring(game:HttpGet("<url>"))()

      2) As a library, in this script or any later one:
         local Akyris = loadstring(game:HttpGet("<url>"))()
         local Window = Akyris:CreateWindow({ Name = "My Hub" })

    Skip the demo with:  getgenv().AkyrisDemo = false
    The library is exported to getgenv().Akyris and _G.Akyris.
]]

local demoEnabled = true
if typeof(getgenv) == "function" then
    local ok, flag = pcall(function()
        return getgenv().AkyrisDemo
    end)
    if ok and flag == false then
        demoEnabled = false
    end
end

if demoEnabled then
    pcall(function()
        Akyris:ShowLoader({
            Title = "Akyris Hub",
            Logo = Akyris.DefaultLogo,
            Steps = { "Booting core...", "Loading interface...", "Ready." },
            StepDelay = 0.4,
        })
    end)

    local DemoWindow = Akyris:CreateWindow({
        Name = "Akyris Hub",
        Logo = Akyris.DefaultLogo,
        ToggleKey = Enum.KeyCode.RightShift,
        KeybindHUD = true,
    })

    -- The dashboard is created automatically and is the only tab
    DemoWindow:AddDashboardTab()

    DemoWindow:Notify({
        Title = "Akyris Hub",
        Content = "Ready. RightShift to hide.",
        Type = "success",
        Duration = 4,
    })
end

if typeof(getgenv) == "function" then
    pcall(function()
        getgenv().Akyris = Akyris
    end)
end
pcall(function()
    _G.Akyris = Akyris
end)

return Akyris

