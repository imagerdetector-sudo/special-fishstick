local GAMES = {
    { key = "mm2", name = "Murder Mystery 2", places = { 142823291 }, universes = { 66654135 },
      url = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/scripts/akyris-mm2.lua" },
    { key = "soccer", name = "Street Soccer Pro", places = { 119242658671952 }, universes = { 10739112966 },
      url = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/scripts/akyris-streetpro-soccer.lua" },
    { key = "ff3", name = "Football Fusion 3", places = { 82866880824588 }, universes = { 9908641400 },
      url = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/scripts/akyris-ff3.lua" },
    { key = "tsb", name = "The Strongest Battlegrounds", places = { 10449761463 }, universes = { 3808081382 },
      url = "https://raw.githubusercontent.com/imagerdetector-sudo/special-fishstick/refs/heads/main/scripts/akyris-tsb.lua" },
}

local function globalEnv()
    if type(getgenv) == "function" then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end

local env = globalEnv()

local function notify(text, duration)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Akyris Hub",
            Text = text,
            Duration = duration or 6,
        })
    end)
end

local function matches(list, value)
    for _, item in ipairs(list) do
        if tostring(item) == tostring(value) then
            return true
        end
    end
    return false
end

local function detect()
    local forced = env.AkyrisForceGame
    if type(forced) == "string" then
        for _, entry in ipairs(GAMES) do
            if entry.key == forced or entry.name == forced then
                return entry
            end
        end
    end
    local placeId = game.PlaceId
    local universeId = game.GameId
    for _, entry in ipairs(GAMES) do
        if matches(entry.places, placeId) then
            return entry
        end
    end
    for _, entry in ipairs(GAMES) do
        if matches(entry.universes, universeId) then
            return entry
        end
    end
    return nil
end

local entry = detect()

if not entry then
    notify("This game is not supported yet.", 10)
    notify("PlaceId " .. tostring(game.PlaceId) .. " may not be popular enough for now, but a script for it is coming soon.", 10)
    return
end

if type(env.AkyrisLoaderUnload) == "function" then
    pcall(env.AkyrisLoaderUnload)
end

local ok, source = pcall(function()
    return game:HttpGet(entry.url, true)
end)

if not ok or type(source) ~= "string" or #source < 2000 or source:sub(1, 1) == "<" then
    notify("Could not download the script for " .. entry.name .. ". Check your connection and try again.", 10)
    return
end

local compiled, chunk = pcall(loadstring, source, "=" .. entry.key)

if not compiled or type(chunk) ~= "function" then
    notify("The " .. entry.name .. " script failed to compile.", 10)
    return
end

env.AkyrisLoaderGame = entry.key
notify(entry.name .. " loaded", 5)
chunk()
