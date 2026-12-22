local UserInputService = game:GetService('UserInputService')
local Players = game:GetService('Players')
local LocalPlayer = Players.LocalPlayer
local TweenService = game:GetService('TweenService')
local HttpService = game:GetService('HttpService')
local CoreGui = game:GetService('CoreGui')
local RunService = game:GetService('RunService')
local StatsService = game:GetService('Stats')
local TextService = game:GetService('TextService')
local MarketplaceService = game:GetService('MarketplaceService')
local ContentProvider = game:GetService('ContentProvider')
local Lighting = game:GetService('Lighting')
local TeleportService = game:GetService('TeleportService')
local SoundService = game:GetService('SoundService')

local fallbackEnv = {}
local getgenv = getgenv or function()
    return fallbackEnv
end

local hasRealWritefile = type(writefile) == "function"
local hasRealReadfile = type(readfile) == "function"
local hasRealIsfile = type(isfile) == "function"
local hasRealDelfile = type(delfile) == "function"

local isfolder = isfolder or function() return false end
local makefolder = makefolder or function() end
local writefile = writefile or function() end
local readfile = readfile or function() return "" end
local isfile = isfile or function() return false end
local listfiles = listfiles or function() return {} end
local delfile = delfile or function() end

local copyclipboard = setclipboard or toclipboard or (syn and syn.write_clipboard)
local httpRequest = (syn and syn.request) or (http and http.request) or request

local Capabilities = (type(getgenv) == "function" and getgenv()._MoondietyCaps)
if type(Capabilities) ~= "table" then
    local function probeCapabilities()
        local probe = {}

        if type(hookfunction) == "function" then
            probe.hookfunction = pcall(function()
                local function dummy() return 1 end
                local orig = hookfunction(dummy, function() return 2 end)
                if type(orig) == "function" then hookfunction(dummy, orig) end
            end)
        else
            probe.hookfunction = false
        end

        if type(hookmetamethod) == "function" then
            probe.hookmetamethod = pcall(function()
                local mt = {}
                local obj = setmetatable({}, mt)
                local orig = hookmetamethod(obj, "__index", function(_, k) return k end)
                if orig then hookmetamethod(obj, "__index", orig) end
            end)
        else
            probe.hookmetamethod = false
        end

        if type(getgc) == "function" then
            local ok, res = pcall(getgc, false)
            probe.getgc = ok and type(res) == "table"
        else
            probe.getgc = false
        end

        if type(setreadonly) == "function" and type(rawset) == "function" then
            probe.setreadonly = pcall(function()
                local t = {x = 1}
                setreadonly(t, false)
                rawset(t, "x", 2)
                setreadonly(t, true)
                return t.x == 2
            end)
        else
            probe.setreadonly = false
        end

        if type(getrawmetatable) == "function" then
            local ok, mt = pcall(getrawmetatable, game)
            if ok and type(mt) == "table" and type(mt.__index) == "function" then
                local okRO = pcall(setreadonly, mt, false)
                probe.getrawmetatable = okRO == true
                if okRO then pcall(setreadonly, mt, true) end
            else
                probe.getrawmetatable = false
            end
        else
            probe.getrawmetatable = false
        end

        if type(debug) == "table" then
            probe.debug = type(debug.getupvalue) == "function" and type(debug.getinfo) == "function"
        else
            probe.debug = false
        end

        if type(Drawing) == "table" and type(Drawing.new) == "function" then
            local ok, obj = pcall(Drawing.new, "Square")
            probe.Drawing = ok and obj ~= nil
            if probe.Drawing and obj and obj.Remove then
                pcall(function() obj:Remove() end)
            end
        else
            probe.Drawing = false
        end

        probe.writefile = hasRealWritefile
        probe.readfile = hasRealReadfile
        probe.isfile = hasRealIsfile
        probe.delfile = hasRealDelfile
        probe.cloneref = type(cloneref) == "function"
        probe.gethui = type(gethui) == "function"
        probe.request = httpRequest ~= nil

        probe.isWeak = not probe.hookfunction or not probe.getgc or not probe.setreadonly or not probe.debug
        probe.canMemoryHack = (probe.getgc == true) and (probe.setreadonly == true) and (probe.debug == true)

        return probe
    end

    Capabilities = probeCapabilities()
    if type(getgenv) == "function" then
        getgenv()._MoondietyCaps = Capabilities
    end
end

local ROOT_FOLDER = "Moondiety/V2"
local createdFolders = {}
local function ensureFolder(path)
    if not path or path == "" then return end
    if createdFolders[path] then return end
    local parts = path:split("/")
    local current = ""
    for _, part in ipairs(parts) do
        current = (current == "") and part or (current .. "/" .. part)
        if not createdFolders[current] then
            local exists = false
            pcall(function() exists = isfolder(current) end)
            if not exists then
                pcall(makefolder, current)
            end
            createdFolders[current] = true
        end
    end
    createdFolders[path] = true
end

local genv = getgenv()
genv.UIElements = {}

local allRegisteredDropdowns = {}
local allCustomScrollbars = {}

local IsMobile = UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or not UserInputService.MouseEnabled)

local detectedGameName = "Roblox Experience"
local detectedGameIcon = (game.GameId and game.GameId > 0) and ("rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150") or ("rbxthumb://type=AutoGameIcon&id=" .. tostring(game.PlaceId) .. "&w=150&h=150")
local gameNameListeners = {}

local function onGameNameResolved(name, icon)
    detectedGameName = name
    if icon then detectedGameIcon = icon end
    for _, fn in ipairs(gameNameListeners) do
        pcall(fn, detectedGameName, detectedGameIcon)
    end
end

local function loadGameMetadataCache()
    local cacheFile = ROOT_FOLDER .. "/Cache/games.json"
    if not (isfile and isfile(cacheFile) and readfile) then return end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(cacheFile)) end)
    if ok and type(data) == "table" then
        local entry = data[tostring(game.PlaceId)]
        if type(entry) == "table" and entry.name and #entry.name > 0 then
            detectedGameName = entry.name
            if entry.icon and #entry.icon > 0 then
                detectedGameIcon = entry.icon
            end
            onGameNameResolved(detectedGameName, detectedGameIcon)
            return true
        end
    end
end

local function saveGameMetadataCache(name, icon)
    pcall(function()
        local cacheFolder = ROOT_FOLDER .. "/Cache"
        ensureFolder(cacheFolder)
        local cacheFile = cacheFolder .. "/games.json"
        local data = {}
        if isfile and isfile(cacheFile) and readfile then
            local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(cacheFile)) end)
            if ok and type(decoded) == "table" then
                data = decoded
            end
        end
        data[tostring(game.PlaceId)] = {name = name, icon = icon}
        if writefile then
            writefile(cacheFile, HttpService:JSONEncode(data))
        end
    end)
end

loadGameMetadataCache()

task.spawn(function()
    local okName, gName = pcall(function() return game.Name end)
    if okName and type(gName) == "string" and #gName > 0 and gName ~= "Game" then
        onGameNameResolved(gName, detectedGameIcon)
    end
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    if ok and type(info) == "table" and info.Name and #info.Name > 0 then
        local gIcon = (info.IconImageAssetId and info.IconImageAssetId > 0) and ("rbxassetid://" .. tostring(info.IconImageAssetId)) or detectedGameIcon
        onGameNameResolved(info.Name, gIcon)
        saveGameMetadataCache(info.Name, gIcon)
        return
    end
    if RunService:IsStudio() then
        onGameNameResolved("Roblox Studio", detectedGameIcon)
    end
end)

local discordMemberCountStr = "12.4k Members"
local discordOnlineCountStr = "1.8k Online"
local discordStatsListeners = {}
local discordFetched = false

local function extractDiscordCode(link)
    if type(link) ~= "string" or #link == 0 then return nil end
    local clean = link:gsub("https?://", ""):gsub("discord%.gg/", ""):gsub("discord%.com/invite/", ""):gsub("discordapp%.com/invite/", "")
    clean = clean:match("([^/?#]+)")
    return clean
end

local function fetchDiscordStats(link)
    local code = extractDiscordCode(link) or (getgenv and extractDiscordCode(getgenv().discord)) or "moondiety"
    task.delay(6, function()
        pcall(function()
            local url = "https://discord.com/api/v10/invites/" .. code .. "?with_counts=true"
            local body = (httpRequest and httpRequest({Url = url, Method = "GET"}).Body) or game:HttpGet(url)
            local res = HttpService:JSONDecode(body)
            if type(res) == "table" then
                local mCount = res.approximate_member_count
                local oCount = res.approximate_presence_count
                if mCount and oCount then
                    discordMemberCountStr = (mCount >= 1000) and string.format("%.1fk Members", mCount / 1000) or (tostring(mCount) .. " Members")
                    discordOnlineCountStr = (oCount >= 1000) and string.format("%.1fk Online", oCount / 1000) or (tostring(oCount) .. " Online")
                    discordFetched = true
                    for _, fn in ipairs(discordStatsListeners) do
                        pcall(fn, discordMemberCountStr, discordOnlineCountStr)
                    end
                end
            end
        end)
    end)
end

fetchDiscordStats()

local SupportedGames = {
    { Name = "100 Days At Sea", GameId = 9167377564, Url = "https://flowauth.net/v1/loaders/fb490005b88eac44ee36afd7591c6a77.lua" },
    { Name = "100 Miles Down the River", GameId = 10770526777, PlaceIds = { 95105291546154, 124873042389337 }, Url = "https://flowauth.net/v1/loaders/cff406510d0e592776479258cff69d2f.lua" },
    { Name = "99 Nights In The Forest", GameId = 7326934954, Url = "https://flowauth.net/v1/loaders/e0fdcd629496a4f626d8e35fce183b6f.lua" },
    { Name = "Ability Arena", GameId = 10230942274, Url = "https://flowauth.net/v1/loaders/97d0f158aff6510052b59be7e80cb5b9.lua" },
    { Name = "Adopt Me", GameId = 383310974, PlaceId = 920587237, Url = "https://flowauth.net/v1/loaders/f815f350753c08478e6c851758258b18.lua" },
    { Name = "Blox Fruits", GameId = 994732206, PlaceIds = { 2753915549, 4442272183, 7449423635, 85211729168715, 79091703265657, 100117331123089, 73902483975735, 76401440271920, 92968389658553, 95165932064349, 101151419317285, 113741252407134, 114279672983750, 117896981438898, 122478697296975 }, RequiresHooks = true, Url = "https://flowauth.net/v1/loaders/59f90c9ca845a43e83bab2c080324b5b.lua" },
    { Name = "Bloxstrike", GameId = 7633926880, Url = "https://flowauth.net/v1/loaders/c59cff17f48f1c23e8a9518ecc8e8050.lua" },
    { Name = "Brookhaven", GameId = 1686885941, Url = "https://flowauth.net/v1/loaders/9dcc495d5da6795f3e476929cfee5aec.lua" },
    { Name = "Dead Rails", GameId = 7018190066, Url = "https://flowauth.net/v1/loaders/223dd05fc3f90692f4fc0ee03832d4f0.lua" },
    { Name = "Voxel Wars", GameId = 10773416193, Url = "https://flowauth.net/v1/loaders/ec277d10a5eb60269766e42eb0cf8944.lua" },
    { Name = "KIT PVP FFA", GameId = 10774244015, Url = "https://flowauth.net/v1/loaders/22c61a66e931146e558ec84f14990d90.lua" },
    { Name = "Unstable SMP FFA", GameId = 10777723704, Url = "https://flowauth.net/v1/loaders/bf9ecc7d03e9be14cf1979e27023895c.lua" },
    { Name = "Dont Splash", GameId = 10771421858, PlaceId = 139386728420706, Url = "https://flowauth.net/v1/loaders/f4c6ec591f7309269e5dcfacb5321458.lua" },
    { Name = "Doors", GameId = 2440500124, Url = "https://flowauth.net/v1/loaders/f839738ede464d2a4178eea72fb74c2e.lua" },
    { Name = "Drain The Lake", GameId = 10267363348, PlaceId = 138381251771774, Url = "https://flowauth.net/v1/loaders/de43bfc461ae876eac9ea552b42c2366.lua" },
    { Name = "Escape Tsunami for Brainrots", GameId = 9363735110, Url = "https://flowauth.net/v1/loaders/14b5c8454a9cbb0dd8ad854af7dce3de.lua" },
    { Name = "Evade", GameId = 3647333358, Url = "https://flowauth.net/v1/loaders/735480d6d74f8e806d39e0f4e1eaa50f.lua" },
    { Name = "Feed A Mosquito", GameId = 10747719434, Url = "https://flowauth.net/v1/loaders/0f91b7cffd7d493bd12ec45753eab854.lua" },
    { Name = "Fling Things and People", GameId = 2668101271, Url = "https://flowauth.net/v1/loaders/adb885a36b5da762f930c0fce5631684.lua" },
    { Name = "Forsaken", GameId = 6331902150, Url = "https://flowauth.net/v1/loaders/ff26bcb13fd453e9529353393d94c601.lua" },
    { Name = "Grow A Garden", GameId = 7436755782, Url = "https://flowauth.net/v1/loaders/22d16783ea1e341909c6a469ea349f59.lua" },
    { Name = "Grow A Garden 2", GameId = 10200395747, Url = "https://flowauth.net/v1/loaders/7f322f36a31b70a058e88261335b267d.lua" },
    { Name = "Jujutsu Shenanigans", GameId = 3508322461, Url = "https://flowauth.net/v1/loaders/c9fe506099779704f0bd7434ae8a2f88.lua" },
    { Name = "Land or Die!", GameId = 9312646406, Url = "https://flowauth.net/v1/loaders/bee55ef88a963ab301440140f8c94b2d.lua" },
    { Name = "Murder Mystery 2", GameId = 66654135, Url = "https://flowauth.net/v1/loaders/a0396af0ba40e753437fc04876b2381c.lua" },
    { Name = "Plant vs Brainrot", GameId = 8316902627, Url = "https://flowauth.net/v1/loaders/b06c27756b6eeca2467084a8630d9694.lua" },
    { Name = "Rivals", GameId = 6035872082, Url = "https://flowauth.net/v1/loaders/824aff2f7e56c7051ecc38b56f5851df.lua" },
    { Name = "Sniper Arena", GameId = 9534705677, Url = "https://flowauth.net/v1/loaders/6cc9df2bd8e3a2b6930632ec4a478481.lua" },
    { Name = "Steal A Brainrot", GameId = 7709344486, Url = "https://flowauth.net/v1/loaders/85935aed5e001c9dee8a20db1a00c3a7.lua" },
    { Name = "Steal an Egg", GameId = 10563114921, PlaceId = 107778070777162, RequiresHooks = true, Url = "https://flowauth.net/v1/loaders/a0960090aa01bcbc5bb5bd047caddcce.lua" },
    { Name = "The Strongest Battlegrounds", GameId = 3808081382, Url = "https://flowauth.net/v1/loaders/dba685e6ef45e25009a6a8aa80b71478.lua" },
    { Name = "Throw a Seed", GameId = 10775182046, PlaceId = 129081220403721, Url = "https://flowauth.net/v1/loaders/4911565d23545bb4ecf512fe338a97cc.lua" },
    { Name = "Throw Food For Animals", GameId = 10766972131, PlaceId = 120219252362013, Url = "https://flowauth.net/v1/loaders/989d4421a66be02b5d7079a155490935.lua" },
    { Name = "Tower of Hell", GameId = 703124385, PlaceIds = { 1962086868, 3582763398 }, Url = "https://flowauth.net/v1/loaders/bcd61e89eeb1ae99c17419b16004b718.lua" },
}

                                                                                      
for _, supportedGame in ipairs(SupportedGames) do
    supportedGame.UniverseId = supportedGame.GameId
end

local loaderSync = { ref = nil, count = 0 }
local function syncSupportedGamesFromLoader()
    local activeLoaders = (genv and genv._MoondietyLoaders) or (shared and shared._MoondietyLoaders)
    if type(activeLoaders) == "table" and #activeLoaders > 0 then
        if activeLoaders ~= loaderSync.ref or #activeLoaders ~= loaderSync.count then
            loaderSync.ref = activeLoaders
            loaderSync.count = #activeLoaders
            table.clear(SupportedGames)
            for _, g in ipairs(activeLoaders) do
                table.insert(SupportedGames, {
                    Name = g.Name,
                    UniverseId = g.GameId or g.UniverseId,
                    PlaceId = g.PlaceId,
                    PlaceIds = g.PlaceIds,
                    Url = g.Url,
                    RequiresHooks = g.RequiresHooks,
                })
            end
            return true
        end
    end
    return false
end
syncSupportedGamesFromLoader()

local supportedGamesListeners = {}
local scriptActiveUsers = 3500
local scriptUserListeners = {}

local ONLINE_MIN = 0
local ONLINE_MAX = math.huge
local ONLINE_STEP = 5


local function formatCount(n)
    if not n or n <= 0 then return "0" end
    if n >= 1000000 then
        return string.format("%.1fM", n / 1000000)
    elseif n >= 1000 then
        return string.format("%.1fK", n / 1000)
    end
    return tostring(n)
end

local function fetchSupportedGamesPlaying()
    task.spawn(function()
        local uids = {}
        for _, g in ipairs(SupportedGames) do
            if g.UniverseId then table.insert(uids, tostring(g.UniverseId)) end
        end
        local ok, res = pcall(function()
            local url = "https://games.roblox.com/v1/games?universeIds=" .. table.concat(uids, ",")
            local body = (httpRequest and httpRequest({Url = url, Method = "GET"}).Body) or game:HttpGet(url)
            return HttpService:JSONDecode(body)
        end)
        if ok and type(res) == "table" and res.data then
            local map = {}
            for _, info in ipairs(res.data) do
                map[info.id] = info
            end
            for _, g in ipairs(SupportedGames) do
                if g.UniverseId and map[g.UniverseId] then
                    local data = map[g.UniverseId]
                    if data.playing then g.Playing = data.playing end
                    if data.rootPlaceId and not g.PlaceId then g.PlaceId = data.rootPlaceId end
                end
            end
            for _, fn in ipairs(supportedGamesListeners) do
                pcall(fn)
            end
        end
    end)
end

local Library = nil

local cachedServerOnline = nil
local lastOnlineFetch = 0

local function fetchOnlineFromServer()
    local g = type(getgenv) == "function" and getgenv() or nil
    if g and type(g._MoondietyOnlineCount) == "number" and g._MoondietyOnlineCount > 0 then
        cachedServerOnline = math.floor(g._MoondietyOnlineCount)
        return cachedServerOnline, true
    end
    if g and type(g._MoondietyFetchOnlineCount) == "function" then
        local ok, count = pcall(g._MoondietyFetchOnlineCount)
        if ok and type(count) == "number" and count >= 0 then
            cachedServerOnline = math.floor(count)
            return cachedServerOnline, true
        end
    end
    return cachedServerOnline, cachedServerOnline ~= nil
end

local function stepOnline()
    local real, fresh = fetchOnlineFromServer()
    if real ~= nil and fresh then
        scriptActiveUsers = real
        if Library then Library.OnlineCount = real end
    else
        scriptActiveUsers = math.max(0, scriptActiveUsers + math.random(-4, 5))
        if Library then Library.OnlineCount = real or 0 end
    end
    for _, fn in ipairs(scriptUserListeners) do
        pcall(fn, scriptActiveUsers)
    end
end

local function fetchScriptActiveUsers()
    task.spawn(stepOnline)
end

task.delay(10, function()
    if Library and Library.Unloading then return end
    fetchSupportedGamesPlaying()
end)

task.spawn(function()
    while task.wait(15) do
        if Library and Library.Unloading then break end
        stepOnline()
    end
end)
task.spawn(function()
    while task.wait(120) do
        if Library and Library.Unloading then break end
        fetchSupportedGamesPlaying()
    end
end)

local function joinDiscord(selfOrCode, codeOrNil)
    local rawCode = (type(selfOrCode) == "string") and selfOrCode or codeOrNil
    local targetCode = (type(rawCode) == "string" and #rawCode > 0) and rawCode or "moondiety"
    targetCode = targetCode:gsub("^https?://discord%.gg/", ""):gsub("^discord%.gg/", "")
    local fullLink = "https://discord.gg/" .. targetCode
    if copyclipboard then pcall(copyclipboard, fullLink) end
    local g = type(getgenv) == "function" and getgenv() or nil
    if g and type(g._MoondietyJoinDiscord) == "function" then
        task.spawn(pcall, g._MoondietyJoinDiscord, targetCode)
        return
    end
    task.spawn(function()
        local req = httpRequest or http_request or request
        if not req then return end
        local hs = game:GetService("HttpService")
        for port = 6463, 6472 do
            local ok, res = pcall(req, {
                Url = "http://127.0.0.1:" .. port .. "/rpc?v=1",
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                    ["Origin"] = "https://discord.com",
                },
                Body = hs:JSONEncode({
                    cmd = "INVITE_BROWSER",
                    args = {code = targetCode},
                    nonce = hs:GenerateGUID(false),
                }),
            })
            if ok and type(res) == "table" and (res.StatusCode or res.Status) == 200 then
                break
            end
        end
    end)
end

local keybindDisplayAliases = {
    LeftControl = "LCtrl",
    RightControl = "RCtrl",
    LeftShift = "LShift",
    RightShift = "RShift",
    LeftAlt = "LAlt",
    RightAlt = "RAlt",
}

local function formatKeybindDisplay(value)
    local raw = tostring(value or "")
    if raw == "" then return "" end
    local parts = {}
    for seg in raw:gmatch("[^+]+") do
        local mb = seg:match("^MouseButton(%d+)$")
        if mb then
            table.insert(parts, "MB" .. mb)
        else
            table.insert(parts, keybindDisplayAliases[seg] or seg)
        end
    end
    return table.concat(parts, "+")
end

local modifierKeyCodes = {
    LeftControl = true,
    RightControl = true,
    LeftShift = true,
    RightShift = true,
    LeftAlt = true,
    RightAlt = true,
}

local function captureKeybindInput(input)
    local keyName
    if input.UserInputType == Enum.UserInputType.Keyboard then
        if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
            return "None"
        end
        local kcName = input.KeyCode.Name
        if not kcName or kcName == "Unknown" or modifierKeyCodes[kcName] then
            return nil
        end
        keyName = kcName
    elseif input.UserInputType.Name:match("^MouseButton%d+$") then
        keyName = input.UserInputType.Name
    else
        return nil
    end
    local mods = {}
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
        table.insert(mods, "Ctrl")
    end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
        table.insert(mods, "Shift")
    end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt) then
        table.insert(mods, "Alt")
    end
    if #mods > 0 then
        return table.concat(mods, "+") .. "+" .. keyName
    end
    return keyName
end

local function matchesKeybind(input, boundValue)
    if not boundValue or boundValue == "" or boundValue == "None" then return false end
    local boundStr = (typeof(boundValue) == "EnumItem" and boundValue.Name) or tostring(boundValue)
    local inputName
    if input.UserInputType == Enum.UserInputType.Keyboard then
        inputName = input.KeyCode.Name
    elseif input.UserInputType.Name:match("^MouseButton%d+$") then
        inputName = input.UserInputType.Name
    else
        return false
    end
    if not inputName or inputName == "Unknown" then return false end
    local needCtrl, needShift, needAlt = false, false, false
    local mainKey = nil
    for seg in boundStr:gmatch("[^+]+") do
        if seg == "Ctrl" then
            needCtrl = true
        elseif seg == "Shift" then
            needShift = true
        elseif seg == "Alt" then
            needAlt = true
        else
            mainKey = seg
        end
    end
    if not mainKey then
        if needCtrl and not needShift and not needAlt then
            return inputName == "LeftControl" or inputName == "RightControl"
        elseif needShift and not needCtrl and not needAlt then
            return inputName == "LeftShift" or inputName == "RightShift"
        elseif needAlt and not needCtrl and not needShift then
            return inputName == "LeftAlt" or inputName == "RightAlt"
        end
        return false
    end
    if inputName ~= mainKey then return false end
    if modifierKeyCodes[mainKey] or (not needCtrl and not needShift and not needAlt) then
        return true
    end
    local ctrlDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
    local shiftDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
    local altDown = UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) or UserInputService:IsKeyDown(Enum.KeyCode.RightAlt)
    if needCtrl ~= ctrlDown or needAlt ~= altDown then return false end
    if needShift and not shiftDown then return false end
    if (not needShift) and shiftDown and (needCtrl or needAlt) then return false end
    return true
end

local function new(class, props, parent)
    local obj = Instance.new(class)
    for key, value in pairs(props) do
        obj[key] = value
    end
    if props.TextSize and not props.TextScaled and (class == "TextLabel" or class == "TextButton" or class == "TextBox") then
        obj:SetAttribute("BaseTextSize", props.TextSize)
        local fs = Library and Library.FontScale or 1
        if fs ~= 1 then
            obj.TextSize = math.clamp(math.floor(props.TextSize * fs + 0.5), 7, 42)
        end
    end
    if parent then
        obj.Parent = parent
    end
    return obj
end

local function corner(parent, radius)
    return new("UICorner", {CornerRadius = (typeof(radius) == "UDim") and radius or UDim.new(0, radius)}, parent)
end

local function pill(parent)
    return new("UICorner", {CornerRadius = UDim.new(1, 0)}, parent)
end

local function stroke(parent, color, thickness, transparency)
    return new("UIStroke", {
        Color = color or Color3.fromRGB(255, 255, 255),
        Thickness = thickness or 1,
        Transparency = transparency or 0.8,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function getDefaultFpsCap()
    return (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) and 60 or 144
end

local function applyFpsCap(cap)
    local n = tonumber(cap) or getDefaultFpsCap()
    n = math.clamp(math.floor(n + 0.5), 30, 360)
    local setCap = setfpscap or set_fps_cap or (syn and syn.set_fps_cap)
    if typeof(setCap) == "function" then
        pcall(setCap, n)
    end
    return n
end

local function getSafeGuiParent()
    local hidden
    pcall(function()
        if typeof(gethui) == "function" then
            hidden = gethui()
        end
    end)
    if typeof(hidden) == "Instance" then
        return hidden
    end
    local canUseCore = false
    local core
    pcall(function()
        local cg = game:GetService("CoreGui")
        local probe = Instance.new("Folder")
        probe.Parent = cg
        probe:Destroy()
        core = cg
        canUseCore = true
    end)
    if canUseCore and core then
        return core
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local currentAtmosphere = "None"
local atmosphereItems = {}
local atmosphereStepConnection = nil
local atmosphereOpacity = 0.35
local atmosphereVisibleWithUI = true
local atmosphereEnabled = true
local allItemSections = {}

local atmosphereExtraConns = {}
local playUISFX

local function atmoTintOf(c, neutralHue)
    local h, s, v = c:ToHSV()
    if s < 0.28 then
        if neutralHue == "mono" then
            return Color3.fromHSV(0.62, 0.08, math.clamp(v, 0.65, 0.88))
        end
        return Color3.fromHSV(neutralHue or 0.73, 0.62, 1)
    end
    return Color3.fromHSV(h, math.clamp(s, 0.5, 0.92), 1)
end

local function atmoPalette(c, neutralHue)
    local pri = atmoTintOf(c, neutralHue)
    local h, s, v = pri:ToHSV()
    if s < 0.16 then
        local sec = Color3.fromHSV(0.62, 0.1, math.clamp(v * 0.85, 0.52, 0.78))
        local ice = Color3.fromRGB(228, 232, 242)
        local deep = Color3.fromRGB(9, 10, 14)
        return pri, sec, ice, deep
    end
    local sec = Color3.fromHSV((h + 0.11) % 1, math.clamp(s * 0.92, 0.45, 0.9), 1)
    local ice = pri:lerp(Color3.fromRGB(228, 240, 255), 0.6)
    local deep = pri:lerp(Color3.fromRGB(4, 3, 14), 0.9)
    return pri, sec, ice, deep
end

local function cleanupAtmosphere()
    if atmosphereStepConnection then
        pcall(function() atmosphereStepConnection:Disconnect() end)
        atmosphereStepConnection = nil
    end
    for _, conn in ipairs(atmosphereExtraConns) do
        pcall(function() conn:Disconnect() end)
    end
    atmosphereExtraConns = {}
    for _, item in ipairs(atmosphereItems) do
        if item and item.Parent then
            pcall(function() item:Destroy() end)
        end
    end
    atmosphereItems = {}
end

local function buildKittyAtmosphere(holder, width, height, cAtmoAccent, atmoWhite, bottomGlow)
    local kittyTileId = "98253144579388"
    local kittyLaceId = "77220179746701"
    local pookieBandId = "76638561175188"
    local pookieBowId = "108182931050444"
    local kittyEarBaseId = "86418203308910"
    local kittyEarDetailId = "88547419063801"
    local cPri, cSec, cIce, deepCol = atmoPalette(cAtmoAccent, "mono")
    local cContainer = genv.uicontainer or Color3.fromRGB(19, 20, 24)
    local atmoDark = Color3.fromRGB(0, 0, 0)
    local kittyRefs = {neutralHue = "mono", glows = {}, emblems = {}, strokes = {}, motes = {}, streaks = {}, deeps = {}, containers = {}, grads = {}}
    Library.AtmoThemeRefs = kittyRefs

    local function aT(a, cap)
        return 1 - math.min(a * atmosphereOpacity * 2, cap or 0.94)
    end
    local function fT(baseT)
        return math.clamp(baseT + (1 - atmosphereOpacity) * 0.04, 0, 0.35)
    end
    local function roleColor(role)
        if role == "sec" then return cSec end
        if role == "ice" then return cIce end
        return cPri
    end

    local skipBackdrop = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile or (bottomGlow == nil)
    local topGlow, tileLayer = nil, nil
    local gingham, kittyCharms, miniBows, floatIcons, motes = {}, {}, {}, {}, {}

    if not skipBackdrop then
    if bottomGlow then
        bottomGlow.BackgroundColor3 = cSec
        bottomGlow.BackgroundTransparency = aT(0.2, 0.34)
        table.insert(kittyRefs.glows, {obj = bottomGlow, role = "sec"})
    end

    local veil = new("Frame", {
        Name = "KittyVeil",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = deepCol,
        BackgroundTransparency = aT(0.26, 0.44),
        BorderSizePixel = 0,
        ZIndex = 1,
    }, holder)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.55, 0.38),
            NumberSequenceKeypoint.new(1, 0.58),
        }),
    }, veil)
    table.insert(atmosphereItems, veil)
    table.insert(kittyRefs.deeps, veil)

    local edgeDefs = {
        {anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, 0.28), rot = 90, seq = NumberSequence.new(0, 1)},
        {anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1), size = UDim2.fromScale(1, 0.28), rot = 90, seq = NumberSequence.new(1, 0)},
        {anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(0.2, 1), rot = 0, seq = NumberSequence.new(0, 1)},
        {anchor = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0), size = UDim2.fromScale(0.2, 1), rot = 0, seq = NumberSequence.new(1, 0)},
    }
    for i, ed in ipairs(edgeDefs) do
        local edge = new("Frame", {
            Name = "KittyEdge" .. i,
            AnchorPoint = ed.anchor,
            Position = ed.pos,
            Size = ed.size,
            BackgroundColor3 = cPri:lerp(atmoDark, 0.72),
            BackgroundTransparency = aT(0.2, 0.36),
            BorderSizePixel = 0,
            ZIndex = 1,
        }, holder)
        new("UIGradient", {Rotation = ed.rot, Transparency = ed.seq}, edge)
        table.insert(atmosphereItems, edge)
        table.insert(kittyRefs.glows, {obj = edge, role = "pri", darkAmt = 0.72})
    end

    topGlow = new("Frame", {
        Name = "KittyTopGlow",
        Position = UDim2.fromScale(0, 0),
        Size = UDim2.fromScale(1, 0.32),
        BackgroundColor3 = cPri,
        BackgroundTransparency = aT(0.18, 0.32),
        BorderSizePixel = 0,
        ZIndex = 2,
    }, holder)
    new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new(0, 1)}, topGlow)
    table.insert(atmosphereItems, topGlow)
    table.insert(kittyRefs.glows, {obj = topGlow, role = "pri"})

    local vCols = {0.1, 0.3, 0.5, 0.7, 0.9}
    for _, vx in ipairs(vCols) do
        local bar = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.fromScale(vx, 0),
            Size = UDim2.fromScale(0.055, 1),
            BackgroundColor3 = cPri,
            BackgroundTransparency = aT(0.065, 0.12),
            BorderSizePixel = 0,
            ZIndex = 1,
        }, holder)
        table.insert(atmosphereItems, bar)
        table.insert(kittyRefs.glows, {obj = bar, role = "pri"})
        table.insert(gingham, {obj = bar, base = 0.065, cap = 0.12})
    end
    local hRows = {0.18, 0.5, 0.82}
    for _, hy in ipairs(hRows) do
        local row = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, hy),
            Size = UDim2.fromScale(1, 0.08),
            BackgroundColor3 = cIce,
            BackgroundTransparency = aT(0.055, 0.1),
            BorderSizePixel = 0,
            ZIndex = 1,
        }, holder)
        table.insert(atmosphereItems, row)
        table.insert(kittyRefs.motes, {obj = row, role = "ice", lerpAmt = 0})
        table.insert(gingham, {obj = row, base = 0.055, cap = 0.1})
    end

    if kittyTileId ~= "" then
        tileLayer = new("ImageLabel", {
            Name = "KittyPatternTile",
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.new(1, 340, 1, 340),
            BackgroundTransparency = 1,
            Image = "rbxassetid://" .. kittyTileId,
            ScaleType = Enum.ScaleType.Tile,
            TileSize = UDim2.fromOffset(320, 320),
            ImageColor3 = cIce,
            ImageTransparency = aT(0.38, 0.6),
            ZIndex = 2,
        }, holder)
        table.insert(atmosphereItems, tileLayer)
        table.insert(kittyRefs.emblems, {obj = tileLayer, role = "ice", lerpAmt = 0})
    end

    if kittyLaceId ~= "" then
        for idx = 1, 2 do
            local isBot = (idx == 2)
            local laceStrip = new("ImageLabel", {
                Name = isBot and "KittyLaceBot" or "KittyLaceTop",
                AnchorPoint = Vector2.new(0, isBot and 1 or 0),
                Position = UDim2.fromScale(0, isBot and 1 or 0),
                Size = UDim2.new(1, 0, 0, 40),
                Rotation = isBot and 180 or 0,
                BackgroundTransparency = 1,
                Image = "rbxassetid://" .. kittyLaceId,
                ScaleType = Enum.ScaleType.Tile,
                TileSize = UDim2.fromOffset(256, 40),
                ImageColor3 = cIce,
                ImageTransparency = aT(0.55, 0.8),
                ZIndex = 3,
            }, holder)
            table.insert(atmosphereItems, laceStrip)
            table.insert(kittyRefs.emblems, {obj = laceStrip, role = "ice", lerpAmt = 0})
        end
    else
        for idx = 1, 2 do
            local isBot = (idx == 2)
            local trim = new("Frame", {
                Name = isBot and "KittyTrimBot" or "KittyTrimTop",
                AnchorPoint = Vector2.new(0, isBot and 1 or 0),
                Position = UDim2.fromScale(0, isBot and 1 or 0),
                Size = UDim2.new(1, 0, 0, 26),
                BackgroundTransparency = 1,
                ClipsDescendants = true,
                ZIndex = 2,
            }, holder)
            local ribbon = new("Frame", {
                AnchorPoint = Vector2.new(0, isBot and 1 or 0),
                Position = UDim2.fromScale(0, isBot and 1 or 0),
                Size = UDim2.new(1, 0, 0, 4),
                BackgroundColor3 = cPri,
                BackgroundTransparency = aT(0.35, 0.6),
                BorderSizePixel = 0,
                ZIndex = 3,
            }, trim)
            table.insert(kittyRefs.glows, {obj = ribbon, role = "pri"})
            for s = 1, 24 do
                local dome = new("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale((s - 0.5) / 24, isBot and 1 or 0),
                    Size = UDim2.new(1 / 22, 6, 0, 28),
                    BackgroundColor3 = cIce,
                    BackgroundTransparency = aT(0.14, 0.28),
                    BorderSizePixel = 0,
                    ZIndex = 2,
                }, trim)
                corner(dome, UDim.new(1, 0))
                local ds = stroke(dome, cPri, 1.2, aT(0.34, 0.58))
                table.insert(kittyRefs.motes, {obj = dome, role = "ice", lerpAmt = 0})
                table.insert(kittyRefs.strokes, {obj = ds, role = "pri"})
            end
            table.insert(atmosphereItems, trim)
        end
    end

    if kittyTileId == "" then
        local charmSpots = {
            {x = 0.13, y = 0.22, rot = -10, sc = 1.05, role = "ice"},
            {x = 0.87, y = 0.24, rot = 11, sc = 1.0, role = "sec"},
            {x = 0.12, y = 0.78, rot = 9, sc = 0.94, role = "sec"},
            {x = 0.88, y = 0.76, rot = -11, sc = 0.98, role = "ice"},
        }
        for i, cs in ipairs(charmSpots) do
            local cw, ch = math.floor(54 * cs.sc), math.floor(42 * cs.sc)
            local kc = new("Frame", {
                Name = "KittyCharm" .. i,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(cs.x, cs.y),
                Size = UDim2.fromOffset(cw, ch),
                Rotation = cs.rot,
                BackgroundTransparency = 1,
                ZIndex = 2,
            }, holder)
            local earA = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.27, 0.34),
                Size = UDim2.fromScale(0.28, 0.42),
                Rotation = 32,
                BackgroundColor3 = cIce,
                BackgroundTransparency = aT(0.28, 0.5),
                BorderSizePixel = 0,
                ZIndex = 2,
            }, kc)
            corner(earA, UDim.new(0.28, 0))
            local earB = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.73, 0.34),
                Size = UDim2.fromScale(0.28, 0.42),
                Rotation = 58,
                BackgroundColor3 = cIce,
                BackgroundTransparency = aT(0.28, 0.5),
                BorderSizePixel = 0,
                ZIndex = 2,
            }, kc)
            corner(earB, UDim.new(0.28, 0))
            local head = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.58),
                Size = UDim2.fromScale(0.76, 0.68),
                BackgroundColor3 = cIce,
                BackgroundTransparency = aT(0.24, 0.46),
                BorderSizePixel = 0,
                ZIndex = 3,
            }, kc)
            corner(head, UDim.new(0.48, 0))
            local hs = stroke(head, cPri, 1.3, aT(0.36, 0.6))
            local eyeL = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.31, 0.52),
                Size = UDim2.fromScale(0.1, 0.18),
                BackgroundColor3 = deepCol,
                BackgroundTransparency = aT(0.34, 0.6),
                BorderSizePixel = 0,
                ZIndex = 4,
            }, head)
            pill(eyeL)
            local eyeR = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.69, 0.52),
                Size = UDim2.fromScale(0.1, 0.18),
                BackgroundColor3 = deepCol,
                BackgroundTransparency = aT(0.34, 0.6),
                BorderSizePixel = 0,
                ZIndex = 4,
            }, head)
            pill(eyeR)
            local nose = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.64),
                Size = UDim2.fromScale(0.13, 0.11),
                BackgroundColor3 = cSec,
                BackgroundTransparency = aT(0.4, 0.7),
                BorderSizePixel = 0,
                ZIndex = 4,
            }, head)
            pill(nose)
            local cBow = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.75, 0.27),
                Size = UDim2.fromScale(0.34, 0.24),
                Rotation = 16,
                BackgroundColor3 = cPri,
                BackgroundTransparency = aT(0.45, 0.75),
                BorderSizePixel = 0,
                ZIndex = 5,
            }, kc)
            pill(cBow)
            table.insert(atmosphereItems, kc)
            table.insert(kittyRefs.motes, {obj = earA, role = "ice", lerpAmt = 0})
            table.insert(kittyRefs.motes, {obj = earB, role = "ice", lerpAmt = 0})
            table.insert(kittyRefs.motes, {obj = head, role = "ice", lerpAmt = 0})
            table.insert(kittyRefs.strokes, {obj = hs, role = "pri"})
            table.insert(kittyRefs.deeps, eyeL)
            table.insert(kittyRefs.deeps, eyeR)
            table.insert(kittyRefs.glows, {obj = nose, role = "sec"})
            table.insert(kittyRefs.glows, {obj = cBow, role = "pri"})
            table.insert(kittyCharms, {obj = kc, x = cs.x, y = cs.y, rot = cs.rot, phase = i * 1.6})
        end
    end

    for i = 1, 8 do
        local bw = math.random(28, 38)
        local bh = math.floor(bw * 0.62)
        local role = (i % 2 == 0) and "sec" or "pri"
        local root = new("Frame", {
            Name = "MiniBow" .. i,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(math.random() * width, math.random() * height),
            Size = UDim2.fromOffset(bw, bh),
            BackgroundTransparency = 1,
            ZIndex = 2,
        }, holder)
        local wCol = roleColor(role):lerp(atmoWhite, 0.16)
        local kCol = roleColor(role):lerp(atmoWhite, 0.65)
        local tL = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.38, 0.78),
            Size = UDim2.fromScale(0.14, 0.42),
            Rotation = -20,
            BackgroundColor3 = wCol,
            BackgroundTransparency = aT(0.32, 0.56),
            BorderSizePixel = 0,
            ZIndex = 2,
        }, root)
        corner(tL, UDim.new(0.45, 0))
        local tR = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.62, 0.78),
            Size = UDim2.fromScale(0.14, 0.42),
            Rotation = 20,
            BackgroundColor3 = wCol,
            BackgroundTransparency = aT(0.32, 0.56),
            BorderSizePixel = 0,
            ZIndex = 2,
        }, root)
        corner(tR, UDim.new(0.45, 0))
        local wL = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.28, 0.46),
            Size = UDim2.fromScale(0.44, 0.78),
            Rotation = -14,
            BackgroundColor3 = wCol,
            BackgroundTransparency = aT(0.38, 0.64),
            BorderSizePixel = 0,
            ZIndex = 2,
        }, root)
        corner(wL, UDim.new(0.45, 0))
        local wR = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.72, 0.46),
            Size = UDim2.fromScale(0.44, 0.78),
            Rotation = 14,
            BackgroundColor3 = wCol,
            BackgroundTransparency = aT(0.38, 0.64),
            BorderSizePixel = 0,
            ZIndex = 2,
        }, root)
        corner(wR, UDim.new(0.45, 0))
        local kn = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.46),
            Size = UDim2.fromScale(0.24, 0.5),
            BackgroundColor3 = kCol,
            BackgroundTransparency = aT(0.46, 0.74),
            BorderSizePixel = 0,
            ZIndex = 3,
        }, root)
        corner(kn, UDim.new(1, 0))
        table.insert(atmosphereItems, root)
        for _, p in ipairs({tL, tR, wL, wR}) do
            table.insert(kittyRefs.glows, {obj = p, role = role, lerpAmt = 0.16})
        end
        table.insert(kittyRefs.motes, {obj = kn, role = role, lerpAmt = 0.65})
        table.insert(miniBows, {
            obj = root, wL = wL, wR = wR, tL = tL, tR = tR, kn = kn,
            baseX = math.random() * width,
            y = math.random() * height,
            speedY = math.random(12, 24),
            sway = math.random(12, 26),
            baseRot = math.random(-14, 14),
            phase = math.random() * 6.28,
            t = math.random() * 10,
        })
    end

    for i = 1, 22 do
        local isHeart = (i <= 12)
        local sz = isHeart and math.random(12, 19) or math.random(10, 17)
        local role = (i % 3 == 0) and "ice" or ((i % 2 == 0) and "sec" or "pri")
        local tint = isHeart and 0.25 or 0.45
        local imgId = isHeart and "10723406885" or ((i % 2 == 0) and "83114431765537" or "10734966248")
        local img = new("ImageLabel", {
            Name = (isHeart and "KittyHeart" or "KittySpark") .. i,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(math.random() * width, math.random() * height),
            Size = UDim2.fromOffset(sz, sz),
            BackgroundTransparency = 1,
            Image = "rbxassetid://" .. imgId,
            ImageColor3 = roleColor(role):lerp(atmoWhite, tint),
            ImageTransparency = aT(0.42, 0.68),
            ZIndex = 2,
        }, holder)
        table.insert(atmosphereItems, img)
        table.insert(kittyRefs.emblems, {obj = img, role = role, lerpAmt = tint})
        table.insert(floatIcons, {
            obj = img,
            isHeart = isHeart,
            baseSz = sz,
            baseX = math.random() * width,
            y = math.random() * height,
            speedY = isHeart and math.random(14, 28) or math.random(8, 18),
            sway = math.random(10, 22),
            rotSpeed = isHeart and 0 or math.random(14, 30) * (math.random() > 0.5 and 1 or -1),
            phase = math.random() * 6.28,
            pulseFreq = math.random(12, 24) / 10,
            t = math.random() * 10,
        })
    end

    for i = 1, 16 do
        local sz = math.random(3, 5)
        local role = (i % 3 == 0) and "ice" or ((i % 2 == 0) and "sec" or "pri")
        local dot = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(math.random(), math.random()),
            Size = UDim2.fromOffset(sz, sz),
            BackgroundColor3 = roleColor(role):lerp(atmoWhite, 0.42),
            BackgroundTransparency = aT(0.28, 0.52),
            BorderSizePixel = 0,
            ZIndex = 2,
        }, holder)
        corner(dot, UDim.new(1, 0))
        table.insert(atmosphereItems, dot)
        table.insert(kittyRefs.motes, {obj = dot, role = role, lerpAmt = 0.42})
        table.insert(motes, {
            obj = dot,
            baseSz = sz,
            baseX = math.random() * width,
            y = math.random() * height,
            speedY = math.random(10, 22),
            sway = math.random(6, 15),
            phase = math.random() * 6.28,
            pulseFreq = math.random(14, 32) / 10,
            t = math.random() * 10,
        })
    end
    end

    local mh0 = Library.MainHolder
    local rigBack = new("Frame", {
        Name = "KittyRigBack",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = mh0 and 1 or 3,
    }, mh0 or holder)
    table.insert(atmosphereItems, rigBack)

    local rigFront = new("Frame", {
        Name = "KittyRigFront",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = mh0 and 20 or 22,
    }, mh0 or holder.Parent)
    table.insert(atmosphereItems, rigFront)

    local frameAura = new("Frame", {
        Name = "KittyFrameAura",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, rigBack)
    corner(frameAura, 22)
    local frameStroke = stroke(frameAura, cPri, 2.2, fT(0.16))
    local frameGrad = new("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, cPri),
            ColorSequenceKeypoint.new(0.5, cIce),
            ColorSequenceKeypoint.new(1, cSec),
        }),
    }, frameStroke)
    table.insert(kittyRefs.strokes, {obj = frameStroke, role = "pri"})
    table.insert(kittyRefs.grads, {obj = frameGrad, kind = "band"})

    local blushL = new("Frame", {
        Name = "KittyBlushL",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = cSec,
        BackgroundTransparency = aT(0.22, 0.38),
        BorderSizePixel = 0,
        ZIndex = 3,
    }, rigBack)
    corner(blushL, UDim.new(1, 0))
    local blushR = new("Frame", {
        Name = "KittyBlushR",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = cSec,
        BackgroundTransparency = aT(0.22, 0.38),
        BorderSizePixel = 0,
        ZIndex = 3,
    }, rigBack)
    corner(blushR, UDim.new(1, 0))
    table.insert(kittyRefs.glows, {obj = blushL, role = "sec"})
    table.insert(kittyRefs.glows, {obj = blushR, role = "sec"})

    local useTexEars = (kittyEarBaseId ~= "" and kittyEarDetailId ~= "")
    local earData = {}
    for side = 1, 2 do
        local isR = (side == 2)
        local clip = new("Frame", {
            Name = isR and "KittyEarClipR" or "KittyEarClipL",
            AnchorPoint = Vector2.new(0.5, 1),
            BackgroundTransparency = 1,
            ClipsDescendants = true,
            BorderSizePixel = 0,
            ZIndex = 3,
        }, rigBack)
        local outer = new("Frame", {
            AnchorPoint = Vector2.new(0.5, useTexEars and 1 or 0.5),
            Position = UDim2.fromScale(0.5, 1),
            BackgroundColor3 = cContainer,
            BackgroundTransparency = useTexEars and 1 or fT(0),
            Rotation = useTexEars and (isR and 11 or -11) or (isR and 58 or 32),
            BorderSizePixel = 0,
            ZIndex = 3,
        }, clip)
        if useTexEars then
            local earBase = new("ImageLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Image = "rbxassetid://" .. kittyEarBaseId,
                ImageColor3 = cContainer,
                ImageTransparency = 0,
                ScaleType = Enum.ScaleType.Fit,
                ZIndex = 3,
            }, outer)
            local earDetail = new("ImageLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Image = "rbxassetid://" .. kittyEarDetailId,
                ImageColor3 = cPri,
                ImageTransparency = 0,
                ScaleType = Enum.ScaleType.Fit,
                ZIndex = 4,
            }, outer)
            table.insert(kittyRefs.emblems, {obj = earBase, role = "container"})
            table.insert(kittyRefs.emblems, {obj = earDetail, role = "pri"})
            earData[side] = {clip = clip, outer = outer, baseImg = earBase, detailImg = earDetail}
        else
            corner(outer, UDim.new(0.32, 0))
            local eStroke = stroke(outer, cPri, 2.2, fT(0.08))
            local inner = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromScale(0.56, 0.56),
                BackgroundColor3 = cPri:lerp(atmoWhite, 0.24),
                BackgroundTransparency = fT(0.1),
                BorderSizePixel = 0,
                ZIndex = 4,
            }, outer)
            corner(inner, UDim.new(0.34, 0))
            table.insert(kittyRefs.containers, outer)
            table.insert(kittyRefs.strokes, {obj = eStroke, role = "pri"})
            table.insert(kittyRefs.glows, {obj = inner, role = "pri", lerpAmt = 0.24})
            earData[side] = {clip = clip, outer = outer, inner = inner, stroke = eStroke}
        end
    end

    local whiskClipL = new("Frame", {
        Name = "KittyWhiskClipL",
        AnchorPoint = Vector2.new(1, 0),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, rigBack)
    local whiskClipR = new("Frame", {
        Name = "KittyWhiskClipR",
        AnchorPoint = Vector2.new(0, 0),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, rigBack)
    local whiskersL, whiskersR = {}, {}
    local whiskDefs = {
        {y = 0.51, len = 0.72, ang = 11},
        {y = 0.63, len = 0.84, ang = 0},
        {y = 0.75, len = 0.66, ang = -11},
    }
    for i, wd in ipairs(whiskDefs) do
        local wl = new("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 10, wd.y, 0),
            Size = UDim2.new(wd.len, 0, 0, 6),
            Rotation = wd.ang,
            BackgroundColor3 = cIce,
            BackgroundTransparency = fT(0.06),
            BorderSizePixel = 0,
            ZIndex = 3,
        }, whiskClipL)
        pill(wl)
        local wlStroke = stroke(wl, cPri, 1.5, fT(0.18))
        table.insert(kittyRefs.motes, {obj = wl, role = "ice", lerpAmt = 0})
        table.insert(kittyRefs.strokes, {obj = wlStroke, role = "pri"})
        table.insert(whiskersL, {obj = wl, stroke = wlStroke, len = wd.len, y = wd.y, ang = wd.ang, idx = i})

        local wr = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, -10, wd.y, 0),
            Size = UDim2.new(wd.len, 0, 0, 6),
            Rotation = -wd.ang,
            BackgroundColor3 = cIce,
            BackgroundTransparency = fT(0.06),
            BorderSizePixel = 0,
            ZIndex = 3,
        }, whiskClipR)
        pill(wr)
        local wrStroke = stroke(wr, cPri, 1.5, fT(0.18))
        table.insert(kittyRefs.motes, {obj = wr, role = "ice", lerpAmt = 0})
        table.insert(kittyRefs.strokes, {obj = wrStroke, role = "pri"})
        table.insert(whiskersR, {obj = wr, stroke = wrStroke, len = wd.len, y = wd.y, ang = -wd.ang, idx = i})
    end

    local useTexBand = (pookieBandId ~= "")
    local pookieBand = new("Frame", {
        Name = "PookieBand",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = atmoWhite,
        BackgroundTransparency = useTexBand and 1 or fT(0.02),
        BorderSizePixel = 0,
        ZIndex = 24,
    }, rigFront)
    local frillHolder = nil
    local bandTex = nil
    local pearlNodes = {}
    if useTexBand then
        bandTex = new("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.63),
            Position = UDim2.fromScale(0.5, 0.45),
            Size = UDim2.fromScale(1, 2.85),
            BackgroundTransparency = 1,
            Image = "rbxassetid://" .. pookieBandId,
            ImageColor3 = cIce,
            ImageTransparency = fT(0.02),
            ScaleType = Enum.ScaleType.Stretch,
            ZIndex = 24,
        }, pookieBand)
        table.insert(kittyRefs.emblems, {obj = bandTex, role = "ice", lerpAmt = 0})
    else
        pill(pookieBand)
        local bandGrad = new("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, cPri),
                ColorSequenceKeypoint.new(0.5, cIce),
                ColorSequenceKeypoint.new(1, cSec),
            }),
        }, pookieBand)
        local bandStroke = stroke(pookieBand, cIce, 1.2, fT(0.28))
        table.insert(kittyRefs.grads, {obj = bandGrad, kind = "band"})
        table.insert(kittyRefs.strokes, {obj = bandStroke, role = "ice"})

        frillHolder = new("Frame", {
            Name = "PookieFrills",
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.fromScale(0.5, 0.55),
            Size = UDim2.fromScale(0.95, 1.5),
            BackgroundTransparency = 1,
            ClipsDescendants = true,
            ZIndex = 23,
        }, pookieBand)
        for k = 1, 16 do
            local puff = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.fromScale((k - 0.5) / 16, 0.1),
                Size = UDim2.fromScale(0.08, 1.75),
                BackgroundColor3 = cIce,
                BackgroundTransparency = fT(0.1),
                BorderSizePixel = 0,
                ZIndex = 23,
            }, frillHolder)
            corner(puff, UDim.new(1, 0))
            local ps = stroke(puff, cPri, 1.1, fT(0.24))
            table.insert(kittyRefs.motes, {obj = puff, role = "ice", lerpAmt = 0})
            table.insert(kittyRefs.strokes, {obj = ps, role = "pri"})
        end

        local pearlSpots = {0.13, 0.25, 0.37, 0.63, 0.72}
        for _, px in ipairs(pearlSpots) do
            local pearl = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(px, 0.5),
                Size = UDim2.fromOffset(6, 6),
                BackgroundColor3 = atmoWhite,
                BackgroundTransparency = fT(0.02),
                BorderSizePixel = 0,
                ZIndex = 25,
            }, pookieBand)
            pill(pearl)
            local ps = stroke(pearl, cPri, 1, fT(0.32))
            table.insert(kittyRefs.strokes, {obj = ps, role = "pri"})
            table.insert(pearlNodes, pearl)
        end
    end

    local bandBrooch = new("Frame", {
        Name = "PookieBrooch",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.4),
        Size = UDim2.fromOffset(22, 18),
        BackgroundColor3 = cSec,
        BackgroundTransparency = fT(0),
        BorderSizePixel = 0,
        ZIndex = 26,
    }, pookieBand)
    pill(bandBrooch)
    local broochStroke = stroke(bandBrooch, cIce, 1.5, fT(0.14))
    local broochHeart = new("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(0.62, 0.68),
        BackgroundTransparency = 1,
        Image = "rbxassetid://10723406885",
        ImageColor3 = atmoWhite,
        ImageTransparency = fT(0.04),
        ZIndex = 27,
    }, bandBrooch)
    table.insert(kittyRefs.glows, {obj = bandBrooch, role = "sec"})
    table.insert(kittyRefs.strokes, {obj = broochStroke, role = "ice"})

    local useTexBow = (pookieBowId ~= "")
    local bowRoot = new("Frame", {
        Name = "PookieBow",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Rotation = 14,
        ZIndex = 25,
    }, rigFront)
    if useTexBow then
        local bowTex = new("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = "rbxassetid://" .. pookieBowId,
            ImageColor3 = cPri,
            ImageTransparency = 0,
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = 26,
        }, bowRoot)
        table.insert(kittyRefs.emblems, {obj = bowTex, role = "pri"})
    else
        local bTailL = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.38, 0.72),
            Size = UDim2.fromScale(0.13, 0.38),
            Rotation = -22,
            BackgroundColor3 = cPri:lerp(atmoDark, 0.26),
            BackgroundTransparency = fT(0.02),
            BorderSizePixel = 0,
            ZIndex = 25,
        }, bowRoot)
        corner(bTailL, UDim.new(0.45, 0))
        local bTailR = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.62, 0.72),
            Size = UDim2.fromScale(0.13, 0.38),
            Rotation = 22,
            BackgroundColor3 = cPri:lerp(atmoDark, 0.26),
            BackgroundTransparency = fT(0.02),
            BorderSizePixel = 0,
            ZIndex = 25,
        }, bowRoot)
        corner(bTailR, UDim.new(0.45, 0))
        local bWingL = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.28, 0.44),
            Size = UDim2.fromScale(0.42, 0.48),
            Rotation = -14,
            BackgroundColor3 = cPri,
            BackgroundTransparency = fT(0),
            BorderSizePixel = 0,
            ZIndex = 26,
        }, bowRoot)
        corner(bWingL, UDim.new(0.42, 0))
        local bWingLStroke = stroke(bWingL, cIce, 1.5, fT(0.18))
        local bPleatL = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.64, 0.5),
            Size = UDim2.fromScale(0.32, 0.18),
            Rotation = 6,
            BackgroundColor3 = cPri:lerp(atmoDark, 0.34),
            BackgroundTransparency = fT(0.15),
            BorderSizePixel = 0,
            ZIndex = 27,
        }, bWingL)
        pill(bPleatL)
        local bWingR = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.72, 0.44),
            Size = UDim2.fromScale(0.42, 0.48),
            Rotation = 14,
            BackgroundColor3 = cPri,
            BackgroundTransparency = fT(0),
            BorderSizePixel = 0,
            ZIndex = 26,
        }, bowRoot)
        corner(bWingR, UDim.new(0.42, 0))
        local bWingRStroke = stroke(bWingR, cIce, 1.5, fT(0.18))
        local bPleatR = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.36, 0.5),
            Size = UDim2.fromScale(0.32, 0.18),
            Rotation = -6,
            BackgroundColor3 = cPri:lerp(atmoDark, 0.34),
            BackgroundTransparency = fT(0.15),
            BorderSizePixel = 0,
            ZIndex = 27,
        }, bWingR)
        pill(bPleatR)
        local bKnot = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.44),
            Size = UDim2.fromScale(0.24, 0.36),
            BackgroundColor3 = cPri:lerp(atmoWhite, 0.14),
            BackgroundTransparency = fT(0),
            BorderSizePixel = 0,
            ZIndex = 28,
        }, bowRoot)
        pill(bKnot)
        local bKnotStroke = stroke(bKnot, cIce, 1.5, fT(0.16))
        new("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(0.58, 0.58),
            BackgroundTransparency = 1,
            Image = "rbxassetid://10723406885",
            ImageColor3 = atmoWhite,
            ImageTransparency = fT(0.12),
            ZIndex = 29,
        }, bKnot)
        for _, gt in ipairs({{o = bTailL, d = 0.26}, {o = bTailR, d = 0.26}, {o = bPleatL, d = 0.34}, {o = bPleatR, d = 0.34}}) do
            table.insert(kittyRefs.glows, {obj = gt.o, role = "pri", darkAmt = gt.d})
        end
        table.insert(kittyRefs.glows, {obj = bWingL, role = "pri"})
        table.insert(kittyRefs.glows, {obj = bWingR, role = "pri"})
        table.insert(kittyRefs.glows, {obj = bKnot, role = "pri", lerpAmt = 0.14})
        table.insert(kittyRefs.strokes, {obj = bWingLStroke, role = "ice"})
        table.insert(kittyRefs.strokes, {obj = bWingRStroke, role = "ice"})
        table.insert(kittyRefs.strokes, {obj = bKnotStroke, role = "ice"})
    end

    local bursts = {}
    local function spawnPopBurst(px, py, count, dirX, dirY)
        if #bursts > 36 then return end
        local pC, sC, iC = atmoPalette(genv.accent or cAtmoAccent, "mono")
        for i = 1, count do
            local isSpark = (i % 3 == 0)
            local sz = math.random(12, 20)
            local col = (i % 3 == 1) and pC or ((i % 3 == 2) and sC or iC)
            local p = new("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromOffset(px + math.random(-8, 8), py + math.random(-6, 6)),
                Size = UDim2.fromOffset(sz, sz),
                BackgroundTransparency = 1,
                Image = isSpark and "rbxassetid://83114431765537" or "rbxassetid://10723406885",
                ImageColor3 = col:lerp(atmoWhite, 0.22),
                ImageTransparency = 0.05,
                Rotation = math.random(-22, 22),
                ZIndex = 32,
            }, rigFront)
            table.insert(bursts, {
                obj = p,
                x = px + math.random(-8, 8),
                y = py + math.random(-6, 6),
                vx = dirX * math.random(55, 130) + math.random(-70, 70),
                vy = dirY * math.random(70, 155) + math.random(-35, 15),
                spin = math.random(-140, 140),
                sz = sz,
                life = 0,
                maxLife = 0.65 + math.random() * 0.35,
            })
        end
    end

    local bandHover, bowHover = false, false
    local petL, petR, earHoverL, earHoverR = false, false, false, false
    local petAmtL, petAmtR, boopL, boopR = 0, 0, 0, 0
    local earPetL, earPetR, earBoopL, earBoopR = 0, 0, 0, 0
    local popBand, earJoy, bandStyle = 0, 0, 1
    local connAmt, holdAmt, dragLagX, dragLagY = 0, 0, 0, 0
    local prevMhX, prevMhY, lastDragPop = nil, nil, 0
    local lastPetPopL, lastPetPopR, lastEarPopL, lastEarPopR = 0, 0, 0, 0

    local function applyBandStyle(st)
        bandStyle = st
        if bandTex then
            bandTex.ImageTransparency = (bandStyle == 2) and fT(0.28) or ((bandStyle == 3) and fT(0.52) or fT(0.02))
        end
        if frillHolder then frillHolder.Visible = (bandStyle == 1) end
        for _, prl in ipairs(pearlNodes) do
            prl.Visible = (bandStyle ~= 3)
        end
    end

    local function mkHitBtn(name, z)
        return new("TextButton", {
            Name = name,
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = z,
        }, rigFront)
    end
    local bandBtn = mkHitBtn("PookieBandHit", 28)
    bandBtn.AnchorPoint = Vector2.new(0.5, 1)
    local bowBtn = mkHitBtn("PookieBowHit", 30)
    bowBtn.AnchorPoint = Vector2.new(0.5, 1)
    local earBtnL = mkHitBtn("EarHitL", 26)
    earBtnL.AnchorPoint = Vector2.new(0.5, 1)
    local earBtnR = mkHitBtn("EarHitR", 26)
    earBtnR.AnchorPoint = Vector2.new(0.5, 1)
    local whiskBtnL = mkHitBtn("WhiskHitL", 28)
    local whiskBtnR = mkHitBtn("WhiskHitR", 28)

    local function toRigPos(inst, dx, dy)
        local mhCur = Library.MainHolder
        local sc = (mhCur and rigFront.Parent == mhCur and Library.ContainerScale and Library.ContainerScale.Scale) or 1
        local inv = (sc > 0.05) and (1 / sc) or 1
        local d = inst.AbsolutePosition + inst.AbsoluteSize * 0.5 - rigFront.AbsolutePosition
        return d.X * inv + (dx or 0), d.Y * inv + (dy or 0)
    end

    bandBtn.MouseEnter:Connect(function() bandHover = true end)
    bandBtn.MouseLeave:Connect(function() bandHover = false end)
    bowBtn.MouseEnter:Connect(function() bowHover = true end)
    bowBtn.MouseLeave:Connect(function() bowHover = false end)

    local function triggerBandPop(isBow)
        popBand = 1
        earJoy = 1
        boopL = math.max(boopL, 0.55)
        boopR = math.max(boopR, 0.55)
        earBoopL = math.max(earBoopL, 0.45)
        earBoopR = math.max(earBoopR, 0.45)
        if playUISFX then playUISFX("toggle") end
        local px, py = toRigPos(isBow and bowRoot or bandBrooch)
        spawnPopBurst(px, py, 9, 0, -1)
    end
    bandBtn.MouseButton1Click:Connect(function() triggerBandPop(false) end)
    bowBtn.MouseButton1Click:Connect(function() triggerBandPop(true) end)
    bandBtn.MouseButton2Click:Connect(function()
        applyBandStyle((bandStyle % 3) + 1)
        popBand = 0.7
        if playUISFX then playUISFX("toggle") end
        local px, py = toRigPos(bandBrooch)
        spawnPopBurst(px, py, 5, 0, -1)
    end)
    bowBtn.MouseButton2Click:Connect(function()
        applyBandStyle((bandStyle % 3) + 1)
        popBand = 0.7
        if playUISFX then playUISFX("toggle") end
        local px, py = toRigPos(bowRoot)
        spawnPopBurst(px, py, 5, 0, -1)
    end)

    local function hookEarBtn(btn, isR)
        btn.MouseEnter:Connect(function()
            if isR then earHoverR = true else earHoverL = true end
        end)
        btn.MouseLeave:Connect(function()
            if isR then earHoverR = false else earHoverL = false end
        end)
        btn.MouseMoved:Connect(function()
            local now = tick()
            if isR then
                if now - lastEarPopR < 0.25 then return end
                lastEarPopR = now
            else
                if now - lastEarPopL < 0.25 then return end
                lastEarPopL = now
            end
            local px, py = toRigPos(btn, isR and 4 or -4, -10)
            spawnPopBurst(px, py, 2, isR and 0.45 or -0.45, -0.85)
        end)
        btn.MouseButton1Click:Connect(function()
            if isR then
                earBoopR = 1
                earBoopL = math.max(earBoopL, 0.45)
            else
                earBoopL = 1
                earBoopR = math.max(earBoopR, 0.45)
            end
            earJoy = 0.9
            popBand = math.max(popBand, 0.55)
            boopL = math.max(boopL, 0.5)
            boopR = math.max(boopR, 0.5)
            if playUISFX then playUISFX("toggle") end
            local px, py = toRigPos(btn, isR and 4 or -4, -12)
            spawnPopBurst(px, py, 8, isR and 0.6 or -0.6, -1)
        end)
    end
    hookEarBtn(earBtnL, false)
    hookEarBtn(earBtnR, true)

    local function hookWhiskerBtn(btn, isR)
        btn.MouseEnter:Connect(function()
            if isR then petR = true else petL = true end
        end)
        btn.MouseLeave:Connect(function()
            if isR then petR = false else petL = false end
        end)
        btn.MouseMoved:Connect(function()
            local now = tick()
            if isR then
                if now - lastPetPopR < 0.25 then return end
                lastPetPopR = now
            else
                if now - lastPetPopL < 0.25 then return end
                lastPetPopL = now
            end
            local px, py = toRigPos(btn, isR and 14 or -14, 0)
            spawnPopBurst(px, py, 2, isR and 0.8 or -0.8, -0.5)
        end)
        btn.MouseButton1Click:Connect(function()
            if isR then
                boopR = 1
                boopL = math.max(boopL, 0.55)
            else
                boopL = 1
                boopR = math.max(boopR, 0.55)
            end
            earJoy = 0.9
            popBand = math.max(popBand, 0.55)
            earBoopL = math.max(earBoopL, isR and 0.4 or 0.65)
            earBoopR = math.max(earBoopR, isR and 0.65 or 0.4)
            if playUISFX then playUISFX("toggle") end
            local px, py = toRigPos(btn, isR and 18 or -18, 0)
            spawnPopBurst(px, py, 7, isR and 1 or -1, -0.45)
        end)
    end
    hookWhiskerBtn(whiskBtnL, false)
    hookWhiskerBtn(whiskBtnR, true)

    local function syncRigVisibility()
        local mh = Library.MainHolder
        local mhW = mh and mh.AbsoluteSize.X or 0
        local mhH = mh and mh.AbsoluteSize.Y or 0
        local uiOpen = mh and mh.Parent and mh.Visible and mhW >= 40 and mhH >= 40
        rigBack.Visible = uiOpen and holder.Visible
        rigFront.Visible = uiOpen and holder.Visible
    end
    table.insert(atmosphereExtraConns, holder:GetPropertyChangedSignal("Visible"):Connect(syncRigVisibility))
    syncRigVisibility()

    local t = 0
    local atmoAcc = 0
    atmosphereStepConnection = RunService.Heartbeat:Connect(function(rawDt)
        if not holder.Visible then
            rigBack.Visible = false
            rigFront.Visible = false
            return
        end
        if Library.isAnimatingHide then return end
        atmoAcc = atmoAcc + rawDt
        if atmoAcc < 0.033 then return end
        local dt = math.min(atmoAcc, 0.1)
        atmoAcc = 0
        local mh = Library.MainHolder
        t = t + dt
        if not skipBackdrop then
            local curCam = workspace.CurrentCamera
            local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
            local curW = (curVp.X > 50) and curVp.X or 1280
            local curH = (curVp.Y > 50) and curVp.Y or 720
            if bottomGlow then
                bottomGlow.BackgroundTransparency = aT(0.2 + math.sin(t * 1.1) * 0.04, 0.34)
            end
            if topGlow then
                topGlow.BackgroundTransparency = aT(0.18 + math.cos(t * 0.9) * 0.03, 0.32)
            end

            for i, gm in ipairs(gingham) do
                local br = 0.85 + 0.15 * math.sin(t * 0.6 + i)
                gm.obj.BackgroundTransparency = aT(gm.base * br, gm.cap)
            end
            if tileLayer then
                local shift = (t * 18) % 320
                tileLayer.Position = UDim2.fromOffset(-shift, -shift)
                tileLayer.ImageTransparency = aT(0.38 + math.sin(t * 0.7) * 0.05, 0.62)
            end
            for _, kc in ipairs(kittyCharms) do
                kc.obj.Position = UDim2.fromScale(kc.x + math.sin(t * 0.45 + kc.phase) * 0.014, kc.y + math.cos(t * 0.55 + kc.phase) * 0.018)
                kc.obj.Rotation = kc.rot + math.sin(t * 0.9 + kc.phase) * 6
            end
            for _, mb in ipairs(miniBows) do
                mb.t = mb.t + dt
                mb.y = mb.y - mb.speedY * dt
                if mb.y < -40 then
                    mb.y = curH + 40
                    mb.baseX = math.random() * curW
                end
                local cx = mb.baseX + math.sin(mb.t * 0.7 + mb.phase) * mb.sway
                local edgeFade = math.clamp(math.min(mb.y / 80, (curH - mb.y) / 80), 0.15, 1)
                local pulse = 0.8 + 0.2 * math.sin(mb.t * 1.4 + mb.phase)
                mb.obj.Position = UDim2.fromOffset(cx, mb.y)
                mb.obj.Rotation = mb.baseRot + math.sin(mb.t * 0.9 + mb.phase) * 10
                local wA = aT(0.36 * pulse * edgeFade, 0.62)
                local kA = aT(0.46 * pulse * edgeFade, 0.75)
                mb.wL.BackgroundTransparency = wA
                mb.wR.BackgroundTransparency = wA
                mb.tL.BackgroundTransparency = wA
                mb.tR.BackgroundTransparency = wA
                mb.kn.BackgroundTransparency = kA
            end
            for _, fi in ipairs(floatIcons) do
                fi.t = fi.t + dt
                fi.y = fi.y - fi.speedY * dt
                if fi.y < -30 then
                    fi.y = curH + 30
                    fi.baseX = math.random() * curW
                end
                local tw = 0.5 + 0.5 * math.sin(fi.t * fi.pulseFreq + fi.phase)
                local sz = math.max(6, math.floor(fi.baseSz * (0.8 + 0.34 * tw)))
                local edgeFade = math.clamp(math.min(fi.y / 70, (curH - fi.y) / 70), 0.15, 1)
                fi.obj.Size = UDim2.fromOffset(sz, sz)
                fi.obj.Position = UDim2.fromOffset(fi.baseX + math.sin(fi.t * 0.85 + fi.phase) * fi.sway, fi.y)
                fi.obj.ImageTransparency = aT((0.22 + 0.34 * tw) * edgeFade, 0.68)
                fi.obj.Rotation = fi.isHeart and (math.sin(fi.t * 1.1 + fi.phase) * 12) or ((fi.obj.Rotation + fi.rotSpeed * dt) % 360)
            end
            for _, m in ipairs(motes) do
                m.t = m.t + dt
                m.y = m.y - m.speedY * dt
                if m.y < -15 then
                    m.y = curH + 15
                    m.baseX = math.random() * curW
                end
                local tw = math.abs(math.sin(m.t * m.pulseFreq + m.phase))
                local sz = math.max(2, math.floor(m.baseSz * (0.75 + 0.4 * tw)))
                m.obj.Size = UDim2.fromOffset(sz, sz)
                m.obj.BackgroundTransparency = aT(0.14 + 0.24 * tw, 0.5)
                m.obj.Position = UDim2.fromOffset(m.baseX + math.sin(m.t + m.phase) * m.sway, m.y)
            end
        end

        for idx = #bursts, 1, -1 do
            local p = bursts[idx]
            p.life = p.life + dt
            if p.life >= p.maxLife then
                if p.obj and p.obj.Parent then p.obj:Destroy() end
                table.remove(bursts, idx)
            else
                local prog = p.life / p.maxLife
                p.vy = p.vy + 170 * dt
                p.x = p.x + p.vx * dt
                p.y = p.y + p.vy * dt
                local sc = 1 - 0.35 * prog
                p.obj.Position = UDim2.fromOffset(p.x, p.y)
                p.obj.Size = UDim2.fromOffset(math.max(4, math.floor(p.sz * sc)), math.max(4, math.floor(p.sz * sc)))
                p.obj.Rotation = p.obj.Rotation + p.spin * dt
                p.obj.ImageTransparency = math.clamp(0.05 + prog * prog * 0.95, 0, 1)
            end
        end

        local mhW = mh and mh.AbsoluteSize.X or 0
        local mhH = mh and mh.AbsoluteSize.Y or 0
        local scObj = Library.ContainerScale
        local rawScale = (scObj and scObj.Scale) or 1
        local showRig = mh and mh.Parent and mh.Visible and mhW >= 40 and mhH >= 40 and rawScale >= 0.1
        rigBack.Visible = showRig
        rigFront.Visible = showRig
        if not showRig then
            bandHover, bowHover, petL, petR, earHoverL, earHoverR = false, false, false, false, false, false
            prevMhX, prevMhY = nil, nil
            return
        end
        if rigBack.Parent ~= mh then
            rigBack.Parent = mh
            rigBack.ZIndex = 1
        end
        if rigFront.Parent ~= mh then
            rigFront.Parent = mh
            rigFront.ZIndex = 20
        end

        local mhPos = mh.AbsolutePosition
        local isHeld = (Library.dragging == true)
        local rawVx = (isHeld and prevMhX and dt > 0.001) and math.clamp((mhPos.X - prevMhX) / dt, -900, 900) or 0
        local rawVy = (isHeld and prevMhY and dt > 0.001) and math.clamp((mhPos.Y - prevMhY) / dt, -900, 900) or 0
        prevMhX, prevMhY = mhPos.X, mhPos.Y
        dragLagX = dragLagX + (rawVx - dragLagX) * math.min(1, dt * 12)
        dragLagY = dragLagY + (rawVy - dragLagY) * math.min(1, dt * 12)
        holdAmt = holdAmt + ((isHeld and 1 or 0) - holdAmt) * math.min(1, dt * 10)

        local anyHover = petL or petR or earHoverL or earHoverR or bandHover or bowHover
        connAmt = connAmt + ((anyHover and 1 or 0) - connAmt) * math.min(1, dt * 8)

        petAmtL = petAmtL + ((petL and 1 or 0) - petAmtL) * math.min(1, dt * 10)
        petAmtR = petAmtR + ((petR and 1 or 0) - petAmtR) * math.min(1, dt * 10)
        earPetL = earPetL + ((earHoverL and 1 or 0) - earPetL) * math.min(1, dt * 11)
        earPetR = earPetR + ((earHoverR and 1 or 0) - earPetR) * math.min(1, dt * 11)
        boopL = math.max(0, boopL - dt * 2.2)
        boopR = math.max(0, boopR - dt * 2.2)
        earBoopL = math.max(0, earBoopL - dt * 2.5)
        earBoopR = math.max(0, earBoopR - dt * 2.5)
        popBand = math.max(0, popBand - dt * 2.4)
        earJoy = math.max(0, earJoy - dt * 1.9)

        local linkWiskL = math.max(petAmtL, earPetL * 0.6, connAmt * 0.48, holdAmt * 0.55)
        local linkWiskR = math.max(petAmtR, earPetR * 0.6, connAmt * 0.48, holdAmt * 0.55)
        local linkEarL = math.max(earPetL, petAmtL * 0.5, connAmt * 0.45, holdAmt * 0.45)
        local linkEarR = math.max(earPetR, petAmtR * 0.5, connAmt * 0.45, holdAmt * 0.45)
        local linkBand = math.max(bandHover and 1 or 0, bowHover and 0.85 or 0, connAmt * 0.5, holdAmt * 0.5)

        local invScale = (rawScale > 0.05) and (1 / rawScale) or 1
        local layW, layH = mhW * invScale, mhH * invScale
        local rx, ry, ox, oy = 0, 0, 0, 0
        local ks = math.clamp(layH / 320, 0.42, 1.8)
        local windX = dragLagX * 0.015
        local windY = dragLagY * 0.01

        if isHeld and (math.abs(dragLagX) + math.abs(dragLagY) > 220) then
            local now = tick()
            if now - lastDragPop > 0.16 then
                lastDragPop = now
                local px, py = toRigPos(bandBrooch)
                spawnPopBurst(px, py, 2, -math.sign(dragLagX) * 0.6, -0.7)
            end
        end

        frameAura.Position = UDim2.fromOffset(rx - 3, ry - 3)
        frameAura.Size = UDim2.fromOffset(layW + 6, layH + 6)
        frameStroke.Transparency = fT(0.16 - 0.12 * math.max(connAmt, holdAmt))
        frameGrad.Rotation = (t * 24 + windX * 4) % 360

        local earW, earH = math.floor((useTexEars and 172 or 136) * ks), math.floor((useTexEars and 112 or 64) * ks)
        local earSz = math.floor(94 * ks)
        local earYOff = math.floor((useTexEars and 15 or 10) * ks)
        local joyWiggle = earJoy > 0 and (math.sin(earJoy * 18) * 7 * earJoy) or 0
        local baseWiggle = math.sin(t * 2.1) * 1.8
        local bandLift = linkBand * 4.5 + holdAmt * 3
        local earScaleL = 1 + linkEarL * 0.08 + math.sin(earBoopL * math.pi) * 0.09
        local earScaleR = 1 + linkEarR * 0.08 + math.sin(earBoopR * math.pi) * 0.09
        local earFlipL = earBoopL > 0 and (math.sin(earBoopL * 22) * 14 * earBoopL) or 0
        local earFlipR = earBoopR > 0 and (math.sin(earBoopR * 22) * 14 * earBoopR) or 0
        local rotBaseL = useTexEars and -11 or 32
        local rotBaseR = useTexEars and 11 or 58
        local clipY = useTexEars and (ry + 3) or (ry + 1)
        earData[1].clip.Position = UDim2.fromOffset(rx + layW * 0.16, clipY)
        earData[1].clip.Size = UDim2.fromOffset(earW, earH)
        earData[1].outer.Position = UDim2.new(0.5, 0, 1, earYOff - math.floor(linkEarL * 3 * ks) + math.floor(earBoopL * 4 * ks) - math.floor(windY * 0.3))
        if useTexEars then
            earData[1].outer.Size = UDim2.fromOffset(math.floor(110 * ks * earScaleL), math.floor(92 * ks * earScaleL))
            earData[1].detailImg.ImageTransparency = 0
        else
            earData[1].outer.Size = UDim2.fromOffset(math.floor(earSz * earScaleL), math.floor(earSz * earScaleL))
            earData[1].inner.BackgroundTransparency = fT(math.max(0, 0.1 - linkEarL * 0.1 - earBoopL * 0.1))
            earData[1].stroke.Transparency = fT(math.max(0, 0.08 - linkEarL * 0.08))
        end
        earData[1].outer.Rotation = rotBaseL - baseWiggle - linkWiskL * 5 - bandLift - joyWiggle - linkEarL * 8 - earFlipL - windX * 0.9
        earData[2].clip.Position = UDim2.fromOffset(rx + layW * 0.84, clipY)
        earData[2].clip.Size = UDim2.fromOffset(earW, earH)
        earData[2].outer.Position = UDim2.new(0.5, 0, 1, earYOff - math.floor(linkEarR * 3 * ks) + math.floor(earBoopR * 4 * ks) - math.floor(windY * 0.3))
        if useTexEars then
            earData[2].outer.Size = UDim2.fromOffset(math.floor(110 * ks * earScaleR), math.floor(92 * ks * earScaleR))
            earData[2].detailImg.ImageTransparency = 0
        else
            earData[2].outer.Size = UDim2.fromOffset(math.floor(earSz * earScaleR), math.floor(earSz * earScaleR))
            earData[2].inner.BackgroundTransparency = fT(math.max(0, 0.1 - linkEarR * 0.1 - earBoopR * 0.1))
            earData[2].stroke.Transparency = fT(math.max(0, 0.08 - linkEarR * 0.08))
        end
        earData[2].outer.Rotation = rotBaseR + baseWiggle + linkWiskR * 5 + bandLift + joyWiggle + linkEarR * 8 + earFlipR - windX * 0.9
        local earHitH = math.floor((useTexEars and 80 or 58) * ks)
        earBtnL.Position = UDim2.fromOffset(ox + layW * 0.16, oy - 1)
        earBtnL.Size = UDim2.fromOffset(math.floor(96 * ks), earHitH)
        earBtnR.Position = UDim2.fromOffset(ox + layW * 0.84, oy - 1)
        earBtnR.Size = UDim2.fromOffset(math.floor(96 * ks), earHitH)

        local bGlowL = math.clamp(linkWiskL + boopL, 0, 1)
        local bGlowR = math.clamp(linkWiskR + boopR, 0, 1)
        blushL.Position = UDim2.fromOffset(rx - math.floor(4 * ks), ry + layH * 0.63)
        blushL.Size = UDim2.fromOffset(math.floor((28 + bGlowL * 10) * ks), math.floor((42 + bGlowL * 8) * ks))
        blushL.BackgroundTransparency = aT(0.22 + bGlowL * 0.36, 0.72)
        blushR.Position = UDim2.fromOffset(rx + layW + math.floor(4 * ks), ry + layH * 0.63)
        blushR.Size = UDim2.fromOffset(math.floor((28 + bGlowR * 10) * ks), math.floor((42 + bGlowR * 8) * ks))
        blushR.BackgroundTransparency = aT(0.22 + bGlowR * 0.36, 0.72)

        local wZoneW = math.floor(96 * ks)
        local wThickBase = math.max(4, math.floor(6 * ks))
        local wInset = math.floor(10 * ks)
        local twitch = math.sin(t * 1.7) * 1.4
        whiskClipL.Position = UDim2.fromOffset(rx, ry)
        whiskClipL.Size = UDim2.fromOffset(wZoneW, layH)
        whiskClipR.Position = UDim2.fromOffset(rx + layW, ry)
        whiskClipR.Size = UDim2.fromOffset(wZoneW, layH)
        whiskBtnL.Position = UDim2.fromOffset(ox - math.floor(38 * ks), oy + layH * 0.63)
        whiskBtnL.Size = UDim2.fromOffset(math.floor(78 * ks), math.floor(layH * 0.38))
        whiskBtnR.Position = UDim2.fromOffset(ox + layW + math.floor(38 * ks), oy + layH * 0.63)
        whiskBtnR.Size = UDim2.fromOffset(math.floor(78 * ks), math.floor(layH * 0.38))

        local waveL = boopL > 0 and boopL * 9 or 0
        local waveR = boopR > 0 and boopR * 9 or 0
        for i = 1, 3 do
            local wl = whiskersL[i]
            local lStretch = 1 + linkWiskL * 0.14 + boopL * 0.1
            local lFan = wl.ang * (1 + linkWiskL * 0.34) + twitch * (i == 2 and 0.4 or 1) + math.sin(t * 11 * linkWiskL + i) * linkWiskL * 2.2 + math.sin(boopL * 20 - i * 1.1) * waveL + windY * 0.8 + windX * 0.6
            wl.obj.Position = UDim2.new(1, wInset, wl.y, 0)
            wl.obj.Size = UDim2.new(wl.len * lStretch, 0, 0, wThickBase + (linkWiskL > 0.2 and 1 or 0))
            wl.obj.Rotation = lFan
            wl.stroke.Transparency = fT(0.18 - linkWiskL * 0.14)

            local wr = whiskersR[i]
            local rStretch = 1 + linkWiskR * 0.14 + boopR * 0.1
            local rFan = wr.ang * (1 + linkWiskR * 0.34) - twitch * (i == 2 and 0.4 or 1) - math.sin(t * 11 * linkWiskR + i) * linkWiskR * 2.2 - math.sin(boopR * 20 - i * 1.1) * waveR - windY * 0.8 + windX * 0.6
            wr.obj.Position = UDim2.new(0, -wInset, wr.y, 0)
            wr.obj.Size = UDim2.new(wr.len * rStretch, 0, 0, wThickBase + (linkWiskR > 0.2 and 1 or 0))
            wr.obj.Rotation = rFan
            wr.stroke.Transparency = fT(0.18 - linkWiskR * 0.14)
        end

        local popSc = 1 + math.sin(popBand * math.pi * 2) * 0.14 * popBand + linkBand * 0.06
        local bandW = math.max(24, layW - math.floor(42 * ks))
        local bandH = math.max(6, math.floor((useTexBand and 12 or 8) * ks * popSc))
        pookieBand.Position = UDim2.fromOffset(ox + layW * 0.5, oy)
        pookieBand.Size = UDim2.fromOffset(bandW, bandH)
        local bSz = math.floor(22 * ks * (1 + linkBand * 0.14 + popBand * 0.2))
        bandBrooch.Size = UDim2.fromOffset(bSz, math.floor(bSz * 0.82))
        local pSz = math.max(4, math.floor(5.5 * ks * (1 + linkBand * 0.15)))
        for _, prl in ipairs(pearlNodes) do
            prl.Size = UDim2.fromOffset(pSz, pSz)
        end
        bandBtn.Position = UDim2.fromOffset(ox + layW * 0.5, oy + 2)
        bandBtn.Size = UDim2.fromOffset(bandW, math.max(16, math.floor(18 * ks)))

        local bowSc = 1 + (bowHover and 0.14 or linkBand * 0.08) + math.sin(popBand * math.pi * 2) * 0.16 * popBand
        local bW = math.floor(88 * ks * bowSc)
        local bH = math.floor((useTexBow and 66 or 58) * ks * bowSc)
        bowRoot.Position = UDim2.fromOffset(ox + layW * 0.81 - windX * 0.25, oy - math.floor(22 * ks) - windY * 0.2)
        bowRoot.Size = UDim2.fromOffset(bW, bH)
        bowRoot.Rotation = 14 + math.sin(t * 1.4) * 2.5 + linkBand * math.sin(t * 6.5) * 3.5 + math.sin(popBand * 18) * 10 * popBand - windX * 1.1
        bowBtn.Position = UDim2.fromOffset(ox + layW * 0.81, oy + 2)
        bowBtn.Size = UDim2.fromOffset(bW + 6, math.max(24, bH - math.floor(2 * ks)))
    end)
end

local function buildWinterAtmosphere(holder, width, height, atmoWhite, bottomGlow)
    local atlasId = "98849548705244"
    local rects = {
        antlerL = {0, 0, 282, 437},
        antlerR = {286, 0, 282, 437},
        tile = {0, 575, 449, 449},
        band = {0, 443, 1024, 60},
        trim = {0, 507, 1024, 64},
        bell = {576, 0, 174, 205},
        bow = {754, 0, 208, 164},
        holly = {576, 209, 248, 94},
        glow = {828, 209, 128, 128},
    }
    local function tex(key)
        local r = rects[key]
        if not r or atlasId == "" then return nil end
        return "rbxassetid://" .. atlasId, r
    end
    local function cut(obj, r)
        if r then
            obj.ImageRectOffset = Vector2.new(r[1], r[2])
            obj.ImageRectSize = Vector2.new(r[3], r[4])
        end
        return obj
    end
    local pal = {
        red = Color3.fromRGB(226, 58, 78),
        gold = Color3.fromRGB(246, 196, 84),
        ice = Color3.fromRGB(196, 226, 255),
        snow = Color3.fromRGB(250, 252, 255),
        night = Color3.fromRGB(8, 14, 34),
        nightHi = Color3.fromRGB(26, 36, 70),
        brown = Color3.fromRGB(184, 116, 74),
        ink = Color3.fromRGB(61, 29, 20),
        leaf = Color3.fromRGB(47, 154, 90),
    }
    local sparkImg = "rbxassetid://83114431765537"
    local cPri, cSec, cIce, deepCol = atmoPalette(genv.accent or Color3.fromRGB(132, 204, 255), "mono")
    local refs = {neutralHue = "mono", glows = {}, emblems = {}, strokes = {}, motes = {}, streaks = {}, deeps = {}, containers = {}, grads = {}}
    Library.AtmoThemeRefs = refs
    local isMob = (bottomGlow == nil)

    local function aT(a, cap)
        return 1 - math.min(a * atmosphereOpacity * 2, cap or 0.94)
    end
    local function fT(baseT)
        return math.clamp(baseT + (1 - atmosphereOpacity) * 0.04, 0, 0.35)
    end
    local function mkDot(parent, sz, col, tr, z)
        local d = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(sz, sz),
            BackgroundColor3 = col,
            BackgroundTransparency = tr,
            BorderSizePixel = 0,
            ZIndex = z,
        }, parent)
        pill(d)
        return d
    end
    local function mkImg(parent, img, col, tr, z, cls)
        return new(cls or "ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Image = img,
            ImageColor3 = col,
            ImageTransparency = tr,
            ZIndex = z,
        }, parent)
    end
    local function mkPivot(name, parent, z)
        return new("Frame", {
            Name = name,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(0, 0),
            ZIndex = z,
        }, parent)
    end
    local function mkPart(name, key, parent, anchor, z, cls)
        local id, rc = tex(key)
        local obj = new(cls or "ImageButton", {
            Name = name,
            AnchorPoint = anchor,
            BackgroundTransparency = 1,
            Image = id or "",
            ImageTransparency = fT(0),
            ScaleType = Enum.ScaleType.Stretch,
            ZIndex = z,
        }, parent)
        if (cls or "ImageButton") == "ImageButton" then
            obj.AutoButtonColor = false
        end
        cut(obj, rc)
        return obj, id ~= nil
    end

    local flakes, twinkles = {}, {}
    local tileLayer = nil
    local glowId, glowRc = tex("glow")

    if bottomGlow then
        bottomGlow.BackgroundColor3 = cIce:lerp(atmoWhite, 0.4)
        table.insert(refs.glows, {obj = bottomGlow, role = "ice", lerpAmt = 0.4})
        bottomGlow.BackgroundTransparency = aT(0.14, 0.26)
    end

    if not isMob then
        local veil = new("Frame", {
            Name = "XmasVeil",
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = deepCol,
            BackgroundTransparency = aT(0.28, 0.44),
            BorderSizePixel = 0,
            ZIndex = 1,
        }, holder)
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(0.6, 0.3),
                NumberSequenceKeypoint.new(1, 0.15),
            }),
        }, veil)
        table.insert(refs.deeps, veil)
        table.insert(atmosphereItems, veil)

        local tileId, tileRc = tex("tile")
        if tileId then
            local cell = 420
            tileLayer = new("Frame", {
                Name = "XmasPatternTile",
                Size = UDim2.new(1, cell, 1, cell),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 1,
            }, holder)
            local tileTr = aT(0.09, 0.2)
            for r = 0, math.ceil((math.max(height, 1080) + cell) / cell) do
                for c = 0, math.ceil((math.max(width, 1920) + cell) / cell) do
                    local cell0 = cut(new("ImageLabel", {
                        Position = UDim2.fromOffset(c * cell, r * cell),
                        Size = UDim2.fromOffset(cell, cell),
                        BackgroundTransparency = 1,
                        Image = tileId,
                        ImageColor3 = cIce:lerp(atmoWhite, 0.35),
                        ImageTransparency = tileTr,
                        ScaleType = Enum.ScaleType.Stretch,
                        ZIndex = 1,
                    }, tileLayer), tileRc)
                    table.insert(refs.emblems, {obj = cell0, role = "ice", lerpAmt = 0.35})
                end
            end
            table.insert(atmosphereItems, tileLayer)
        end

        local trimId, trimRc = tex("trim")
        if trimId then
            local trimH = 26
            local trimW = math.floor(trimH * 1024 / 64)
            local row = new("Frame", {
                Name = "XmasTopTrim",
                Size = UDim2.new(1, 0, 0, trimH),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                ZIndex = 3,
            }, holder)
            for c = 0, math.ceil(math.max(width, 1920) / trimW) do
                local trimCell = cut(new("ImageLabel", {
                    Position = UDim2.fromOffset(c * trimW, 0),
                    Size = UDim2.fromOffset(trimW, trimH),
                    BackgroundTransparency = 1,
                    Image = trimId,
                    ImageColor3 = cIce:lerp(atmoWhite, 0.6),
                    ImageTransparency = aT(0.42, 0.56),
                    ScaleType = Enum.ScaleType.Stretch,
                    ZIndex = 3,
                }, row), trimRc)
                table.insert(refs.emblems, {obj = trimCell, role = "ice", lerpAmt = 0.6})
            end
            table.insert(atmosphereItems, row)
        end

        for i = 1, 16 do
            local tw = mkImg(holder, sparkImg, (i % 4 == 0) and pal.gold:lerp(atmoWhite, 0.4) or atmoWhite, 1, 2)
            tw.Position = UDim2.fromScale(math.random(), 0.04 + math.random() * 0.7)
            table.insert(atmosphereItems, tw)
            table.insert(twinkles, {obj = tw, phase = math.random() * 6.28, freq = math.random(5, 12) / 10, sz = math.random(8, 15)})
        end
    end

    local flakeLayers = {
        {n = isMob and 0 or 36, szMin = 2, szMax = 3, spdMin = 14, spdMax = 26, depth = 0.35, a = 0.5, z = 2, soft = false},
        {n = isMob and 16 or 28, szMin = 3, szMax = 6, spdMin = 28, spdMax = 48, depth = 0.7, a = 0.78, z = 3, soft = false},
        {n = isMob and 4 or 10, szMin = 14, szMax = 24, spdMin = 44, spdMax = 66, depth = 1.15, a = 0.6, z = 5, soft = true},
    }
    for _, fl in ipairs(flakeLayers) do
        for i = 1, fl.n do
            local sz = math.random(fl.szMin, fl.szMax)
            local tr = aT(fl.a, fl.a * 0.85)
            local obj
            if fl.soft and glowId then
                obj = cut(mkImg(holder, glowId, atmoWhite, tr, fl.z), glowRc)
                obj.Size = UDim2.fromOffset(sz, sz)
            else
                obj = mkDot(holder, fl.soft and math.floor(sz * 0.4) or sz, atmoWhite, tr, fl.z)
            end
            table.insert(atmosphereItems, obj)
            table.insert(flakes, {
                obj = obj,
                x = math.random() * width,
                y = math.random() * height,
                spd = math.random(fl.spdMin, fl.spdMax),
                sway = math.random(8, 24) * fl.depth,
                phase = math.random() * 6.28,
                freq = math.random(5, 12) / 10,
                depth = fl.depth,
            })
        end
    end

    local mh0 = Library.MainHolder
    local rigBack = new("Frame", {
        Name = "XmasRigBack",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = mh0 and 1 or 3,
    }, mh0 or holder)
    table.insert(atmosphereItems, rigBack)
    local rigFront = new("Frame", {
        Name = "XmasRigFront",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = mh0 and 20 or 22,
    }, mh0 or holder.Parent)
    table.insert(atmosphereItems, rigFront)

    local frameAura = new("Frame", {
        Name = "XmasFrameAura",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, rigBack)
    corner(frameAura, 22)
    local frameStroke = stroke(frameAura, cIce, 2, fT(0.16))
    table.insert(refs.strokes, {obj = frameStroke, role = "ice"})
    local frameGrad = new("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(1, 0.5),
        }),
    }, frameStroke)
    local frostGlow = new("Frame", {
        Name = "XmasFrostGlow",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = cPri,
        BackgroundTransparency = aT(0.08, 0.2),
        BorderSizePixel = 0,
        ZIndex = 2,
    }, rigBack)
    corner(frostGlow, 34)
    table.insert(refs.glows, {obj = frostGlow, role = "pri"})

    local antlers = {}
    for i, key in ipairs({"antlerL", "antlerR"}) do
        local piv = mkPivot("XmasAntlerPivot" .. i, rigBack, 4)
        local img, hasTex = mkPart("XmasAntler" .. i, key, piv, Vector2.new(i == 1 and 0.812 or 0.188, 1), 4)
        if not hasTex then
            for k, bd in ipairs({{0.5, 1, 0.26, 0.9, 0}, {0.32, 0.5, 0.18, 0.42, -32}, {0.68, 0.36, 0.18, 0.36, 30}}) do
                local seg = new("Frame", {
                    AnchorPoint = Vector2.new(0.5, 1),
                    Position = UDim2.fromScale(bd[1], bd[2]),
                    Size = UDim2.fromScale(bd[3], bd[4]),
                    Rotation = bd[5] * (i == 1 and 1 or -1),
                    BackgroundColor3 = pal.brown,
                    BackgroundTransparency = fT(0),
                    BorderSizePixel = 0,
                    ZIndex = 4 + k,
                }, img)
                pill(seg)
                stroke(seg, pal.ink, 2, fT(0.1))
            end
        end
        antlers[i] = {piv = piv, img = img, side = (i == 1) and -1 or 1, hover = false, boop = 0}
    end

    local band, bandTex = mkPart("XmasBand", "band", rigFront, Vector2.new(0.5, 0.633), 24)
    if not bandTex then
        band.BackgroundColor3 = pal.red
        band.BackgroundTransparency = fT(0)
        pill(band)
        stroke(band, pal.ink, 2, fT(0.1))
        for k = 1, 14 do
            local st = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale((k - 0.5) / 14, 0.5),
                Size = UDim2.new(0, 5, 0.9, 0),
                Rotation = 35,
                BackgroundColor3 = pal.snow,
                BackgroundTransparency = fT(0.05),
                BorderSizePixel = 0,
                ZIndex = 24,
            }, band)
            pill(st)
        end
    end

    local bellPiv = mkPivot("XmasBellPivot", rigFront, 25)
    local bell, bellTex = mkPart("XmasBell", "bell", bellPiv, Vector2.new(0.5, 0.068), 25)
    if not bellTex then
        local bd = mkDot(bell, 10, pal.gold, fT(0), 25)
        bd.Position = UDim2.fromScale(0.5, 0.6)
        bd.Size = UDim2.fromScale(0.86, 0.72)
        stroke(bd, pal.ink, 2, fT(0.1))
    end
    local bellShine = mkImg(bell, sparkImg, atmoWhite, 1, 26)
    bellShine.Position = UDim2.fromScale(0.32, 0.42)

    local bow, bowTex = mkPart("XmasBow", "bow", rigFront, Vector2.new(0.5, 0.42), 26, "ImageLabel")
    if not bowTex then
        for k, bd in ipairs({{0.28, -18}, {0.72, 18}}) do
            local lp0 = mkDot(bow, 10, pal.red, fT(0), 26)
            lp0.Position = UDim2.fromScale(bd[1], 0.4)
            lp0.Size = UDim2.fromScale(0.44, 0.42)
            lp0.Rotation = bd[2]
            stroke(lp0, pal.ink, 2, fT(0.1))
        end
    end

    local holly, hollyTex = mkPart("XmasHolly", "holly", rigFront, Vector2.new(0.5, 0.55), 27)
    if not hollyTex then
        for k, hd in ipairs({{0.25, 0.5, pal.leaf}, {0.75, 0.5, pal.leaf}, {0.42, 0.42, pal.red}, {0.58, 0.42, pal.red}, {0.5, 0.25, pal.red}}) do
            local hb = mkDot(holly, 10, hd[3], fT(0), 27 + (k > 2 and 1 or 0))
            hb.Position = UDim2.fromScale(hd[1], hd[2])
            hb.Size = k <= 2 and UDim2.fromScale(0.42, 0.62) or UDim2.fromScale(0.2, 0.52)
            stroke(hb, pal.ink, 1.5, fT(0.1))
        end
    end

    local bursts = {}
    local function burst(px, py, count, kind, dirX, dirY)
        if #bursts > 70 then return end
        for i = 1, count do
            local isSpark = (kind == "spark") or (kind == "gold") or (kind == "mix" and i % 2 == 0)
            local sz = isSpark and math.random(12, 22) or math.random(4, 8)
            local col = pal.snow
            if kind == "berry" then
                col = (i % 3 == 0) and pal.leaf:lerp(atmoWhite, 0.2) or pal.red:lerp(atmoWhite, 0.15)
            elseif kind == "gold" then
                col = (i % 3 == 0) and atmoWhite or pal.gold
            elseif isSpark then
                col = (i % 3 == 0) and pal.gold or atmoWhite
            end
            local sx, sy = px + math.random(-8, 8), py + math.random(-5, 5)
            local p
            if isSpark then
                p = mkImg(rigFront, sparkImg, col, 0.05, 32)
                p.Size = UDim2.fromOffset(sz, sz)
                p.Rotation = math.random(-30, 30)
            else
                p = mkDot(rigFront, sz, col, 0.05, 32)
            end
            p.Position = UDim2.fromOffset(sx, sy)
            table.insert(bursts, {
                obj = p,
                isImg = isSpark,
                x = sx,
                y = sy,
                vx = dirX * math.random(40, 120) + math.random(-60, 60),
                vy = dirY * math.random(60, 150) + math.random(-30, 20),
                spin = isSpark and math.random(-160, 160) or 0,
                sz = sz,
                life = 0,
                maxLife = 0.7 + math.random() * 0.5,
                grav = isSpark and 150 or 260,
            })
        end
    end

    local function toRigPos(inst, dx, dy)
        local mhCur = Library.MainHolder
        local sc = (mhCur and rigFront.Parent == mhCur and Library.ContainerScale and Library.ContainerScale.Scale) or 1
        local inv = (sc > 0.05) and (1 / sc) or 1
        local d = inst.AbsolutePosition + inst.AbsoluteSize * 0.5 - rigFront.AbsolutePosition
        return d.X * inv + (dx or 0), d.Y * inv + (dy or 0)
    end

    local bandHover, bellHover, hollyHover = false, false, false
    local bandPop, bellRing, hollyPop = 0, 0, 0
    local connAmt, holdAmt, dragLagX, dragLagY = 0, 0, 0, 0
    local prevMhX, prevMhY, lastDragPop = nil, nil, 0
    local function sfx()
        if playUISFX then playUISFX("toggle") end
    end

    for _, a in ipairs(antlers) do
        a.img.MouseEnter:Connect(function() a.hover = true end)
        a.img.MouseLeave:Connect(function() a.hover = false end)
        a.img.MouseButton1Click:Connect(function()
            a.boop = 1
            sfx()
            local px, py = toRigPos(a.img, a.side * a.img.AbsoluteSize.X * 0.1, -a.img.AbsoluteSize.Y * 0.38)
            burst(px, py, 8, "snow", a.side * 0.4, -1)
            burst(px, py, 2, "spark", a.side * 0.4, -1)
        end)
    end
    band.MouseEnter:Connect(function() bandHover = true end)
    band.MouseLeave:Connect(function() bandHover = false end)
    band.MouseButton1Click:Connect(function()
        bandPop = 1
        sfx()
        local inv = 1 / math.max(0.05, (Library.ContainerScale and Library.ContainerScale.Scale) or 1)
        local lx = (UserInputService:GetMouseLocation().X - rigFront.AbsolutePosition.X) * inv
        burst(lx, -4, 9, "snow", 0, -1)
        burst(lx, -4, 3, "spark", 0, -1)
    end)
    bell.MouseEnter:Connect(function() bellHover = true end)
    bell.MouseLeave:Connect(function() bellHover = false end)
    bell.MouseButton1Click:Connect(function()
        bellRing = 1
        sfx()
        local px, py = toRigPos(bell, 0, bell.AbsoluteSize.Y * 0.1)
        burst(px, py, 8, "gold", 0, -0.8)
    end)
    holly.MouseEnter:Connect(function() hollyHover = true end)
    holly.MouseLeave:Connect(function() hollyHover = false end)
    holly.MouseButton1Click:Connect(function()
        hollyPop = 1
        sfx()
        local px, py = toRigPos(holly)
        burst(px, py, 9, "berry", 0, -1)
    end)

    local function syncRigVisibility()
        local mh = Library.MainHolder
        local mhW = mh and mh.AbsoluteSize.X or 0
        local mhH = mh and mh.AbsoluteSize.Y or 0
        local uiOpen = mh and mh.Parent and mh.Visible and mhW >= 40 and mhH >= 40
        rigBack.Visible = uiOpen and holder.Visible
        rigFront.Visible = uiOpen and holder.Visible
    end
    table.insert(atmosphereExtraConns, holder:GetPropertyChangedSignal("Visible"):Connect(syncRigVisibility))
    syncRigVisibility()

    local t = 0
    local atmoAcc = 0
    local nextShine = 2
    atmosphereStepConnection = RunService.Heartbeat:Connect(function(rawDt)
        if not holder.Visible then
            rigBack.Visible = false
            rigFront.Visible = false
            return
        end
        if Library.isAnimatingHide then return end
        atmoAcc = atmoAcc + rawDt
        if atmoAcc < 0.033 then return end
        local dt = math.min(atmoAcc, 0.1)
        atmoAcc = 0
        t = t + dt
        local mh = Library.MainHolder
        local curCam = workspace.CurrentCamera
        local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
        local curW = (curVp.X > 50) and curVp.X or 1280
        local curH = (curVp.Y > 50) and curVp.Y or 720
        local breeze = 8 + math.sin(t * 0.21) * 14 + math.sin(t * 0.67) * 5
        local gust = math.clamp(dragLagX * 0.08, -60, 60)

        if bottomGlow then
            bottomGlow.BackgroundTransparency = aT(0.14 + math.sin(t * 0.9) * 0.03, 0.26)
        end
        if tileLayer then
            local shift = (t * 9) % 420
            tileLayer.Position = UDim2.fromOffset(-shift, -shift)
        end
        for _, tw in ipairs(twinkles) do
            local k = math.max(0, math.sin(t * tw.freq + tw.phase))
            k = k * k * k
            tw.obj.ImageTransparency = 1 - math.min(0.85, k * 0.9 * math.min(1, atmosphereOpacity * 2.4))
            local s = math.floor(tw.sz * (0.4 + k * 0.7))
            tw.obj.Size = UDim2.fromOffset(s, s)
            tw.obj.Rotation = t * 30 + tw.phase * 20
        end
        for _, f in ipairs(flakes) do
            f.y = f.y + f.spd * dt
            f.x = f.x + (breeze + gust) * f.depth * dt
            if f.y > curH + 24 then
                f.y = -24
                f.x = math.random() * (curW + 200) - 100
            end
            if f.x > curW + 40 then
                f.x = -30
            elseif f.x < -40 then
                f.x = curW + 30
            end
            f.obj.Position = UDim2.fromOffset(f.x + math.sin(t * f.freq + f.phase) * f.sway, f.y)
        end

        for idx = #bursts, 1, -1 do
            local p = bursts[idx]
            p.life = p.life + dt
            if p.life >= p.maxLife then
                if p.obj and p.obj.Parent then p.obj:Destroy() end
                table.remove(bursts, idx)
            else
                local prog = p.life / p.maxLife
                p.vy = p.vy + p.grav * dt
                p.x = p.x + p.vx * dt
                p.y = p.y + p.vy * dt
                p.obj.Position = UDim2.fromOffset(p.x, p.y)
                if p.isImg then
                    local s = math.max(4, math.floor(p.sz * (1 - 0.35 * prog)))
                    p.obj.Size = UDim2.fromOffset(s, s)
                    p.obj.Rotation = p.obj.Rotation + p.spin * dt
                    p.obj.ImageTransparency = math.clamp(0.05 + prog * prog * 0.95, 0, 1)
                else
                    p.obj.BackgroundTransparency = math.clamp(0.05 + prog * prog * 0.95, 0, 1)
                end
            end
        end

        local mhW = mh and mh.AbsoluteSize.X or 0
        local mhH = mh and mh.AbsoluteSize.Y or 0
        local scObj = Library.ContainerScale
        local rawScale = (scObj and scObj.Scale) or 1
        local showRig = mh and mh.Parent and mh.Visible and mhW >= 40 and mhH >= 40 and rawScale >= 0.1
        rigBack.Visible = showRig
        rigFront.Visible = showRig
        if not showRig then
            bandHover, bellHover, hollyHover = false, false, false
            antlers[1].hover, antlers[2].hover = false, false
            prevMhX, prevMhY = nil, nil
            return
        end
        if rigBack.Parent ~= mh then
            rigBack.Parent = mh
            rigBack.ZIndex = 1
        end
        if rigFront.Parent ~= mh then
            rigFront.Parent = mh
            rigFront.ZIndex = 20
        end

        local mhPos = mh.AbsolutePosition
        local isHeld = (Library.dragging == true)
        local rawVx = (isHeld and prevMhX and dt > 0.001) and math.clamp((mhPos.X - prevMhX) / dt, -900, 900) or 0
        local rawVy = (isHeld and prevMhY and dt > 0.001) and math.clamp((mhPos.Y - prevMhY) / dt, -900, 900) or 0
        prevMhX, prevMhY = mhPos.X, mhPos.Y
        dragLagX = dragLagX + (rawVx - dragLagX) * math.min(1, dt * 10)
        dragLagY = dragLagY + (rawVy - dragLagY) * math.min(1, dt * 10)
        holdAmt = holdAmt + ((isHeld and 1 or 0) - holdAmt) * math.min(1, dt * 10)
        local anyHover = bandHover or bellHover or hollyHover or antlers[1].hover or antlers[2].hover
        connAmt = connAmt + ((anyHover and 1 or 0) - connAmt) * math.min(1, dt * 8)
        bandPop = math.max(0, bandPop - dt * 2.2)
        bellRing = math.max(0, bellRing - dt * 0.9)
        hollyPop = math.max(0, hollyPop - dt * 2.2)

        local invScale = (rawScale > 0.05) and (1 / rawScale) or 1
        local layW, layH = mhW * invScale, mhH * invScale
        local ks = math.clamp(layH / 320, 0.42, 1.8)
        local windX = dragLagX * 0.015
        local windY = dragLagY * 0.01

        if isHeld and (math.abs(dragLagX) + math.abs(dragLagY) > 240) then
            local now = tick()
            if now - lastDragPop > 0.14 then
                lastDragPop = now
                burst(math.random() * layW, -6, 2, "snow", -math.sign(dragLagX) * 0.5, -0.4)
            end
        end

        frameAura.Position = UDim2.fromOffset(-3, -3)
        frameAura.Size = UDim2.fromOffset(layW + 6, layH + 6)
        frameStroke.Transparency = fT(0.16 - 0.1 * math.max(connAmt, holdAmt))
        frameGrad.Rotation = (t * 20 + windX * 4) % 360
        frostGlow.Position = UDim2.fromOffset(layW * 0.5, layH * 0.5)
        frostGlow.Size = UDim2.fromOffset(layW + 24, layH + 24)
        frostGlow.BackgroundTransparency = aT(0.07 + 0.03 * math.sin(t * 1.1) + connAmt * 0.04, 0.2)

        local bandBounce = math.sin(bandPop * math.pi * 2) * bandPop
        local bandW = math.max(40, layW - math.floor(34 * ks))
        local bandH = math.max(8, math.floor(bandW * rects.band[4] / rects.band[3] * (1 - bandBounce * 0.12) + 0.5))
        local bandY = math.floor(1 * ks) - math.floor(holdAmt * 1.5 * ks)
        band.Position = UDim2.fromOffset(layW * 0.5, bandY)
        band.Size = UDim2.fromOffset(bandW, bandH)

        for i, a in ipairs(antlers) do
            a.boop = math.max(0, a.boop - dt * 1.8)
            local wig = a.boop > 0 and math.sin(a.boop * 20) * 12 * a.boop or 0
            local sc = 1 + (a.hover and 0.05 or 0) + math.sin(a.boop * math.pi) * 0.08 + bandBounce * 0.05
            local h = math.floor(124 * ks * sc)
            a.img.Size = UDim2.fromOffset(math.floor(h * rects.antlerL[3] / rects.antlerL[4]), h)
            a.piv.Position = UDim2.fromOffset(layW * (i == 1 and 0.2 or 0.8), bandY + math.floor(6 * ks) - math.floor(connAmt * 2 * ks))
            local sway = math.sin(t * 1.3 + i * 1.7) * 1.8 + math.sin(t * 0.47 + i) * 1.2
            a.piv.Rotation = a.side * (8 + sway + (a.hover and 3 or 0)) + wig - windX * 1.3 + bandBounce * a.side * 4
        end

        local ringAmt = bellRing * bellRing
        local swing = math.sin(t * 1.9) * (2.5 + connAmt * 2) + math.sin(t * 15) * 26 * ringAmt - windX * 3 - windY * 0.6
        local bellH = math.floor(42 * ks * (1 + (bellHover and 0.06 or 0)))
        bellPiv.Position = UDim2.fromOffset(layW * 0.5, bandY + math.floor(bandH * 0.2))
        bellPiv.Rotation = swing
        bell.Size = UDim2.fromOffset(math.floor(bellH * rects.bell[3] / rects.bell[4]), bellH)
        nextShine = nextShine - dt
        if nextShine <= 0 then
            nextShine = 2.4 + math.random() * 2.5
        end
        local shineK = math.max(0, 1 - math.abs(nextShine - 0.35) * 3.2)
        if ringAmt > 0.05 then shineK = math.max(shineK, ringAmt) end
        local shSz = math.floor(18 * ks * (0.3 + shineK * 0.9))
        bellShine.Size = UDim2.fromOffset(shSz, shSz)
        bellShine.Rotation = t * 60
        bellShine.ImageTransparency = 1 - shineK * 0.95

        local bowW = math.floor(50 * ks * (1 + bandBounce * 0.1 + (bellHover and 0.05 or 0)))
        bow.Position = UDim2.fromOffset(layW * 0.5, bandY)
        bow.Size = UDim2.fromOffset(bowW, math.floor(bowW * rects.bow[4] / rects.bow[3]))
        bow.Rotation = math.sin(t * 1.2) * 2 + swing * 0.12

        local hollyW = math.floor(78 * ks * (1 + (hollyHover and 0.06 or 0) + math.sin(hollyPop * math.pi) * 0.12))
        holly.Position = UDim2.fromOffset(layW * 0.8 + math.floor(30 * ks), bandY - math.floor(1 * ks))
        holly.Size = UDim2.fromOffset(hollyW, math.floor(hollyW * rects.holly[4] / rects.holly[3]))
        holly.Rotation = -9 + math.sin(t * 1.5 + 0.6) * 2 + math.sin(hollyPop * 18) * 10 * hollyPop - windX * 1.1
    end)
end

local function applyAtmosphere(selfOrName, nameOrNil)
    local name = (type(selfOrName) == "string") and selfOrName or nameOrNil
    name = name or "None"
    if name == "Spooky Halloween" then
        name = "Celestial Stardust"
    elseif name == "Moondiety Astral" then
        name = "Astral Fog"
    elseif name == "Winter Wonderland" or name == "Frost Snowfall" or name == "Snowy Christmas" then
        name = "Christmas"
    end
    cleanupAtmosphere()
    currentAtmosphere = name
    if not Library then return end
    Library.CurrentAtmosphere = currentAtmosphere
    if not Library.AtmosphereHolder then return end
    local holder = Library.AtmosphereHolder
    for _, legacy in ipairs(holder:GetDescendants()) do
        if legacy.Name == "WinterAuroraGlow" or legacy.Name == "WinterAuroraRibbon" or legacy.Name == "WinterCrystalOrnament" or legacy.Name == "WinterHolidayPattern" or legacy.Name == "ChristmasLight" or legacy.Name == "ScallopedLace" or legacy.Name == "WinterGlint" or legacy.Name == "HeaderPearl" then
            pcall(function() legacy:Destroy() end)
        end
    end
    if currentAtmosphere == "None" then
        holder.Visible = false
        return
    end
    local showAtmo = atmosphereEnabled and (currentAtmosphere ~= "None") and ((not atmosphereVisibleWithUI) or (not Library.hidden))
    holder.Visible = showAtmo

    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local width = (vp.X > 50) and vp.X or 1280
    local height = (vp.Y > 50) and vp.Y or 720

    local screenTint = new("Frame", {
        Name = "ScreenTint",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 1 - 0.45 * atmosphereOpacity,
        BorderSizePixel = 0,
        ZIndex = 1,
    }, holder)
    new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.5, 0.35),
            NumberSequenceKeypoint.new(1, 0),
        }),
    }, screenTint)
    table.insert(atmosphereItems, screenTint)

    local cAtmoAccent = genv.accent or Color3.fromRGB(168, 85, 247)
    local atmoWhite = Color3.fromRGB(255, 255, 255)
    local isMobUser = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile
    local isMobKitty = (currentAtmosphere == "Pookie Kitty") and isMobUser
    Library.AtmoThemeRefs = nil

    if isMobKitty then
        pcall(function() screenTint:Destroy() end)
        atmosphereItems = {}
        buildKittyAtmosphere(holder, width, height, cAtmoAccent, atmoWhite, nil)
    elseif currentAtmosphere == "Christmas" then
        if isMobUser then
            pcall(function() screenTint:Destroy() end)
            atmosphereItems = {}
            buildWinterAtmosphere(holder, width, height, atmoWhite, nil)
        else
            local winterGlow = new("Frame", {
                Name = "BottomGlow",
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.fromScale(0, 1),
                Size = UDim2.fromScale(1, 0.45),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, holder)
            new("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new(1, 0),
            }, winterGlow)
            table.insert(atmosphereItems, winterGlow)
            buildWinterAtmosphere(holder, width, height, atmoWhite, winterGlow)
        end
    elseif currentAtmosphere == "Pookie Kitty" then
        local atmoGlowColors = {
            ["Pookie Kitty"] = cAtmoAccent,
            ["Astral Fog"] = cAtmoAccent,
            ["Celestial Stardust"] = Color3.fromRGB(130, 70, 240),
            ["Cyber Grid Sparks"] = Color3.fromRGB(0, 210, 255),
            ["Autumn Breeze"] = Color3.fromRGB(235, 120, 30),
        }
        local bottomGlow = new("Frame", {
            Name = "BottomGlow",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.fromScale(1, 0.45),
            BackgroundColor3 = atmoGlowColors[currentAtmosphere] or Color3.fromRGB(130, 70, 240),
            BackgroundTransparency = 1 - 0.28 * atmosphereOpacity,
            BorderSizePixel = 0,
            ZIndex = 2,
        }, holder)
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new(1, 0),
        }, bottomGlow)
        table.insert(atmosphereItems, bottomGlow)
        buildKittyAtmosphere(holder, width, height, cAtmoAccent, atmoWhite, bottomGlow)
    else
        local atmoGlowColors = {
            ["Pookie Kitty"] = cAtmoAccent,
            ["Astral Fog"] = cAtmoAccent,
            ["Celestial Stardust"] = Color3.fromRGB(130, 70, 240),
            ["Cyber Grid Sparks"] = Color3.fromRGB(0, 210, 255),
            ["Autumn Breeze"] = Color3.fromRGB(235, 120, 30),
        }
        local bottomGlow = new("Frame", {
            Name = "BottomGlow",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.fromScale(1, 0.45),
            BackgroundColor3 = atmoGlowColors[currentAtmosphere] or Color3.fromRGB(130, 70, 240),
            BackgroundTransparency = 1 - 0.28 * atmosphereOpacity,
            BorderSizePixel = 0,
            ZIndex = 2,
        }, holder)
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new(1, 0),
        }, bottomGlow)
        table.insert(atmosphereItems, bottomGlow)
        if currentAtmosphere == "Astral Fog" then
        local starsId = "135224762308045"
        local nebulaId = "133637458533353"
        local cPri, cSec, cIce, deepCol = atmoPalette(cAtmoAccent, 0.73)
        local astralRefs = {neutralHue = 0.73, glows = {}, emblems = {}, strokes = {}, motes = {}, streaks = {}, deeps = {}}
        Library.AtmoThemeRefs = astralRefs
        local function aT(a, cap)
            return 1 - math.min(a * atmosphereOpacity * 2, cap or 0.94)
        end
        local function roleColor(role)
            if role == "sec" then return cSec end
            if role == "ice" then return cIce end
            return cPri
        end

        bottomGlow.BackgroundColor3 = cSec
        bottomGlow.BackgroundTransparency = aT(0.2, 0.35)
        table.insert(astralRefs.glows, {obj = bottomGlow, role = "sec"})

        local veil = new("Frame", {
            Name = "NightVeil",
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = deepCol,
            BackgroundTransparency = aT(0.38, 0.56),
            BorderSizePixel = 0,
            ZIndex = 1,
        }, holder)
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(0.5, 0.32),
                NumberSequenceKeypoint.new(1, 0.62),
            }),
        }, veil)
        table.insert(atmosphereItems, veil)
        table.insert(astralRefs.deeps, veil)

        local edgeDefs = {
            {anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, 0.38), rot = 90, seq = NumberSequence.new(0, 1)},
            {anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1), size = UDim2.fromScale(1, 0.36), rot = 90, seq = NumberSequence.new(1, 0)},
            {anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(0.26, 1), rot = 0, seq = NumberSequence.new(0, 1)},
            {anchor = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0), size = UDim2.fromScale(0.26, 1), rot = 0, seq = NumberSequence.new(1, 0)},
        }
        for i, ed in ipairs(edgeDefs) do
            local edge = new("Frame", {
                Name = "NightEdge" .. i,
                AnchorPoint = ed.anchor,
                Position = ed.pos,
                Size = ed.size,
                BackgroundColor3 = deepCol,
                BackgroundTransparency = aT(0.24, 0.4),
                BorderSizePixel = 0,
                ZIndex = 1,
            }, holder)
            new("UIGradient", {Rotation = ed.rot, Transparency = ed.seq}, edge)
            table.insert(atmosphereItems, edge)
            table.insert(astralRefs.deeps, edge)
        end

        local topGlow = new("Frame", {
            Name = "TopGlow",
            Position = UDim2.fromScale(0, 0),
            Size = UDim2.fromScale(1, 0.36),
            BackgroundColor3 = cPri,
            BackgroundTransparency = aT(0.18, 0.32),
            BorderSizePixel = 0,
            ZIndex = 2,
        }, holder)
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new(0, 1),
        }, topGlow)
        table.insert(atmosphereItems, topGlow)
        table.insert(astralRefs.glows, {obj = topGlow, role = "pri"})

        local clouds = {}
        if nebulaId ~= "" then
            local cloudDefs = {
                {sx = 1.12, x = 0.22, y = 0.2, rot = -14, role = "pri", tint = 0.05, alpha = 0.56, cap = 0.84, ampX = 0.045, ampY = 0.025, spin = 4},
                {sx = 1.05, x = 0.84, y = 0.24, rot = 166, role = "sec", tint = 0.12, alpha = 0.54, cap = 0.82, ampX = 0.04, ampY = 0.025, spin = 4},
                {sx = 1.2, x = 0.14, y = 0.84, rot = 10, role = "sec", tint = 0.08, alpha = 0.5, cap = 0.78, ampX = 0.05, ampY = 0.03, spin = 5},
                {sx = 1.15, x = 0.88, y = 0.82, rot = 188, role = "pri", tint = 0.16, alpha = 0.46, cap = 0.74, ampX = 0.045, ampY = 0.03, spin = 5},
                {sx = 0.92, x = 0.54, y = 0.06, rot = 4, role = "pri", tint = 0.28, alpha = 0.44, cap = 0.72, ampX = 0.06, ampY = 0.02, spin = 3},
            }
            for i, cd in ipairs(cloudDefs) do
                local col = roleColor(cd.role)
                local img = new("ImageLabel", {
                    Name = "AstralCloud" .. i,
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(cd.x, cd.y),
                    Size = UDim2.fromOffset(width, width * 0.5625),
                    Rotation = cd.rot,
                    BackgroundTransparency = 1,
                    Image = "rbxassetid://" .. nebulaId,
                    ImageColor3 = cd.tint > 0 and col:lerp(atmoWhite, cd.tint) or col,
                    ImageTransparency = aT(cd.alpha, cd.cap),
                    ZIndex = 2,
                }, holder)
                table.insert(atmosphereItems, img)
                table.insert(astralRefs.emblems, {obj = img, role = cd.role, lerpAmt = cd.tint})
                table.insert(clouds, {
                    obj = img,
                    sx = cd.sx,
                    x = cd.x,
                    y = cd.y,
                    rot = cd.rot,
                    alpha = cd.alpha,
                    cap = cd.cap,
                    ampX = cd.ampX,
                    ampY = cd.ampY,
                    spin = cd.spin,
                    freq = 0.15 + i * 0.04,
                    phase = i * 2.1,
                })
            end
        end

        local starLayers = {}
        if starsId ~= "" then
            local starDefs = {
                {sx = 1.04, x = 0.5, y = 0.45, rot = -2, role = "ice", tint = 0.2, alpha = 0.78, cap = 0.92, freq = 0.85, phase = 0, fadeEnd = 0.76},
                {sx = 1.12, x = 0.46, y = 0.48, rot = 8, role = "sec", tint = 0.45, alpha = 0.44, cap = 0.68, freq = 1.12, phase = math.pi, fadeEnd = 0.85},
            }
            for i, sd in ipairs(starDefs) do
                local img = new("ImageLabel", {
                    Name = "AstralStars" .. i,
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(sd.x, sd.y),
                    Size = UDim2.fromOffset(width, width * 0.5625),
                    Rotation = sd.rot,
                    BackgroundTransparency = 1,
                    Image = "rbxassetid://" .. starsId,
                    ImageColor3 = roleColor(sd.role):lerp(atmoWhite, sd.tint),
                    ImageTransparency = aT(sd.alpha, sd.cap),
                    ZIndex = 2,
                }, holder)
                new("UIGradient", {
                    Rotation = 90,
                    Transparency = NumberSequence.new({
                        NumberSequenceKeypoint.new(0, 0),
                        NumberSequenceKeypoint.new(0.52, 0.15),
                        NumberSequenceKeypoint.new(1, sd.fadeEnd),
                    }),
                }, img)
                table.insert(atmosphereItems, img)
                table.insert(astralRefs.emblems, {obj = img, role = sd.role, lerpAmt = sd.tint})
                table.insert(starLayers, {
                    obj = img,
                    sx = sd.sx,
                    x = sd.x,
                    y = sd.y,
                    rot = sd.rot,
                    alpha = sd.alpha,
                    cap = sd.cap,
                    freq = sd.freq,
                    phase = sd.phase,
                })
            end
        end

        local moonX, moonY = 0.855, 0.18
        local moonAuras = {}
        local auraDefs = {
            {w = 420, h = 236, rot = -18, role = "pri", tint = 0.08, alpha = 0.58, cap = 0.84, spin = 10, phase = 0},
            {w = 270, h = 152, rot = 24, role = "sec", tint = 0.3, alpha = 0.68, cap = 0.9, spin = -14, phase = 1.7},
        }
        if nebulaId ~= "" then
            for i, ad in ipairs(auraDefs) do
                local aura = new("ImageLabel", {
                    Name = "MoonAura" .. i,
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(width * moonX, height * moonY),
                    Size = UDim2.fromOffset(ad.w, ad.h),
                    Rotation = ad.rot,
                    BackgroundTransparency = 1,
                    Image = "rbxassetid://" .. nebulaId,
                    ImageColor3 = roleColor(ad.role):lerp(atmoWhite, ad.tint),
                    ImageTransparency = aT(ad.alpha, ad.cap),
                    ZIndex = 2,
                }, holder)
                table.insert(atmosphereItems, aura)
                table.insert(astralRefs.emblems, {obj = aura, role = ad.role, lerpAmt = ad.tint})
                table.insert(moonAuras, {
                    obj = aura,
                    w = ad.w,
                    h = ad.h,
                    rot = ad.rot,
                    alpha = ad.alpha,
                    cap = ad.cap,
                    spin = ad.spin,
                    phase = ad.phase,
                })
            end
        end

        local moonRings = {}
        local ringDefs = {
            {sz = 128, thick = 1.5, role = "pri", tint = 0.4, alpha = 0.55, cap = 0.82, rot = 25, speed = 18},
            {sz = 172, thick = 1.2, role = "sec", tint = 0.22, alpha = 0.42, cap = 0.7, rot = 195, speed = -12},
        }
        for i, rd in ipairs(ringDefs) do
            local ring = new("Frame", {
                Name = "MoonRing" .. i,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromOffset(width * moonX, height * moonY),
                Size = UDim2.fromOffset(rd.sz, rd.sz),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 2,
            }, holder)
            corner(ring, UDim.new(1, 0))
            local rStroke = stroke(ring, roleColor(rd.role):lerp(atmoWhite, rd.tint), rd.thick, aT(rd.alpha, rd.cap))
            local rGrad = new("UIGradient", {
                Rotation = rd.rot,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(0.24, 0.12),
                    NumberSequenceKeypoint.new(0.5, 0),
                    NumberSequenceKeypoint.new(0.76, 0.28),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }, rStroke)
            table.insert(atmosphereItems, ring)
            table.insert(astralRefs.strokes, {obj = rStroke, role = rd.role, lerpAmt = rd.tint})
            table.insert(moonRings, {
                obj = ring,
                stroke = rStroke,
                grad = rGrad,
                sz = rd.sz,
                alpha = rd.alpha,
                cap = rd.cap,
                rot = rd.rot,
                speed = rd.speed,
            })
        end

        local beams = {}
        local beamDefs = {
            {w = 220, off = -140, rot = 27, role = "pri", alpha = 0.045, cap = 0.1, phase = 0.4},
            {w = 150, off = 10, rot = 31, role = "sec", alpha = 0.055, cap = 0.11, phase = 1.9},
            {w = 290, off = 145, rot = 35, role = "pri", alpha = 0.036, cap = 0.08, phase = 3.3},
        }
        for i, bd in ipairs(beamDefs) do
            local beam = new("Frame", {
                Name = "MoonBeam" .. i,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Size = UDim2.fromOffset(bd.w, height * 2.4),
                Rotation = bd.rot,
                BackgroundColor3 = roleColor(bd.role),
                BackgroundTransparency = aT(bd.alpha, bd.cap),
                BorderSizePixel = 0,
                ZIndex = 2,
            }, holder)
            new("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0),
                    NumberSequenceKeypoint.new(0.3, 0.52),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }, beam)
            table.insert(atmosphereItems, beam)
            table.insert(astralRefs.glows, {obj = beam, role = bd.role})
            table.insert(beams, {obj = beam, w = bd.w, off = bd.off, rot = bd.rot, alpha = bd.alpha, cap = bd.cap, phase = bd.phase})
        end

        local moonMark = new("ImageLabel", {
            Name = "MoonMark",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(width * moonX, height * moonY),
            Size = UDim2.fromOffset(92, 92),
            BackgroundTransparency = 1,
            Image = "rbxassetid://85678543701264",
            ImageColor3 = cPri:lerp(atmoWhite, 0.55),
            ImageTransparency = aT(0.88, 0.96),
            ZIndex = 2,
        }, holder)
        table.insert(atmosphereItems, moonMark)
        table.insert(astralRefs.emblems, {obj = moonMark, role = "pri", lerpAmt = 0.55})

        local sparkles = {}
        for i = 1, 8 do
            local sz = math.random(9, 15)
            local img = Instance.new("ImageLabel")
            img.AnchorPoint = Vector2.new(0.5, 0.5)
            img.Position = UDim2.new(math.random(), 0, math.random() * 0.72, 0)
            img.Size = UDim2.new(0, sz, 0, sz)
            img.BackgroundTransparency = 1
            img.Image = "rbxassetid://10734966248"
            local role = (i % 2 == 0) and "ice" or "sec"
            local tint = (role == "ice") and 0.45 or 0.35
            img.ImageColor3 = roleColor(role):lerp(atmoWhite, tint)
            img.ImageTransparency = aT(0.45, 0.68)
            img.Active = false
            img.Selectable = false
            img.ZIndex = 2
            img.Parent = holder
            table.insert(atmosphereItems, img)
            table.insert(astralRefs.emblems, {obj = img, role = role, lerpAmt = tint})
            table.insert(sparkles, {
                obj = img,
                baseSz = sz,
                baseX = math.random() * width,
                y = math.random() * height * 0.75,
                speedY = math.random(6, 15),
                driftX = math.random(-5, 6),
                sway = math.random(8, 18),
                rotSpeed = math.random(14, 30) * (math.random() > 0.5 and 1 or -1),
                phase = math.random() * 6.28,
                pulseFreq = math.random(12, 24) / 10,
                t = math.random() * 10,
            })
        end

        local motes = {}
        for i = 1, 24 do
            local sz = math.random(2, 4)
            local dot = Instance.new("Frame")
            dot.AnchorPoint = Vector2.new(0.5, 0.5)
            dot.Position = UDim2.new(math.random(), 0, math.random(), 0)
            dot.Size = UDim2.new(0, sz, 0, sz)
            local role = (i % 3 == 0) and "ice" or ((i % 2 == 0) and "sec" or "pri")
            dot.BackgroundColor3 = roleColor(role):lerp(atmoWhite, 0.38)
            dot.BorderSizePixel = 0
            dot.BackgroundTransparency = aT(0.28, 0.5)
            dot.Active = false
            dot.Selectable = false
            dot.ZIndex = 2
            corner(dot, UDim.new(1, 0))
            dot.Parent = holder
            table.insert(atmosphereItems, dot)
            table.insert(astralRefs.motes, {obj = dot, role = role})
            table.insert(motes, {
                obj = dot,
                baseSz = sz,
                baseX = math.random() * width,
                y = math.random() * height,
                speedY = math.random(10, 26),
                sway = math.random(6, 15),
                phase = math.random() * 6.28,
                pulseFreq = math.random(14, 34) / 10,
                t = math.random() * 10,
            })
        end

        local streaks = {}
        for i = 1, 4 do
            local st = Instance.new("Frame")
            st.AnchorPoint = Vector2.new(0.5, 0.5)
            st.Size = UDim2.new(0, math.random(85, 140), 0, 2)
            st.Rotation = -28
            st.BackgroundColor3 = cIce
            st.BorderSizePixel = 0
            st.BackgroundTransparency = 1
            st.Active = false
            st.Selectable = false
            st.ZIndex = 2
            corner(st, 2)
            new("UIGradient", {
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0),
                    NumberSequenceKeypoint.new(0.3, 0.28),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }, st)
            local head = Instance.new("ImageLabel")
            head.AnchorPoint = Vector2.new(0.5, 0.5)
            head.Position = UDim2.new(0, 2, 0.5, 0)
            head.Size = UDim2.new(0, 10, 0, 10)
            head.BackgroundTransparency = 1
            head.Image = "rbxassetid://10734966248"
            head.ImageColor3 = atmoWhite
            head.ImageTransparency = 1
            head.ZIndex = 3
            head.Parent = st
            st.Parent = holder
            table.insert(atmosphereItems, st)
            table.insert(astralRefs.streaks, st)
            table.insert(streaks, {
                obj = st,
                head = head,
                x = -140,
                y = -140,
                speed = math.random(460, 680),
                cooldown = i * 1.6,
                life = 0,
                active = false,
            })
        end

        local t = 0
        local atmoAcc = 0
        atmosphereStepConnection = RunService.Heartbeat:Connect(function(rawDt)
            if not holder.Visible or Library.isAnimatingHide then return end
            atmoAcc = atmoAcc + rawDt
            if atmoAcc < 0.033 then return end
            local dt = math.min(atmoAcc, 0.1)
            atmoAcc = 0
            t = t + dt
            local curCam = workspace.CurrentCamera
            local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
            local curW = (curVp.X > 50) and curVp.X or 1280
            local curH = (curVp.Y > 50) and curVp.Y or 720
            local coverW = math.max(curW, curH * 1.7778)
            local us = math.clamp(curH / 720, 0.6, 1.4)
            bottomGlow.BackgroundTransparency = aT(0.2 + math.sin(t * 1.3) * 0.04, 0.36)
            topGlow.BackgroundTransparency = aT(0.18 + math.cos(t * 1.0) * 0.04, 0.32)

            for _, cl in ipairs(clouds) do
                local br = 0.5 + 0.5 * math.sin(t * cl.freq + cl.phase)
                local w = coverW * cl.sx * (0.96 + 0.08 * br)
                cl.obj.Size = UDim2.fromOffset(w, w * 0.5625)
                cl.obj.Position = UDim2.fromScale(cl.x + math.sin(t * cl.freq * 0.7 + cl.phase) * cl.ampX, cl.y + math.cos(t * cl.freq * 0.55 + cl.phase) * cl.ampY)
                cl.obj.Rotation = cl.rot + math.sin(t * cl.freq * 0.5 + cl.phase) * cl.spin
                cl.obj.ImageTransparency = aT(cl.alpha * (0.72 + 0.28 * br), cl.cap)
            end

            for _, sl in ipairs(starLayers) do
                local tw = 0.5 + 0.5 * math.sin(t * sl.freq + sl.phase)
                local w = coverW * sl.sx
                sl.obj.Size = UDim2.fromOffset(w, w * 0.5625)
                sl.obj.Position = UDim2.fromScale(sl.x + math.sin(t * 0.05 + sl.phase) * 0.01, sl.y + math.cos(t * 0.04 + sl.phase) * 0.01)
                sl.obj.Rotation = sl.rot + math.sin(t * 0.06 + sl.phase) * 1.8
                sl.obj.ImageTransparency = aT(sl.alpha * (0.4 + 0.6 * tw), sl.cap)
            end

            local mx = curW * moonX
            local my = curH * moonY + math.sin(t * 0.5) * 6 * us
            for _, au in ipairs(moonAuras) do
                local br = 0.5 + 0.5 * math.sin(t * 0.75 + au.phase)
                local sc = us * (0.94 + 0.1 * br)
                au.obj.Size = UDim2.fromOffset(au.w * sc, au.h * sc)
                au.obj.Position = UDim2.fromOffset(mx, my)
                au.obj.Rotation = au.rot + math.sin(t * 0.3 + au.phase) * au.spin
                au.obj.ImageTransparency = aT(au.alpha * (0.72 + 0.28 * br), au.cap)
            end
            for i, mr in ipairs(moonRings) do
                local pulse = 0.5 + 0.5 * math.sin(t * 0.85 + i * 1.3)
                local sz = mr.sz * us * (0.97 + 0.05 * pulse)
                mr.obj.Size = UDim2.fromOffset(sz, sz)
                mr.obj.Position = UDim2.fromOffset(mx, my)
                mr.stroke.Transparency = aT(mr.alpha * (0.75 + 0.25 * pulse), mr.cap)
                mr.grad.Rotation = (mr.rot + t * mr.speed) % 360
            end
            local markSz = 92 * us
            moonMark.Size = UDim2.fromOffset(markSz, markSz)
            moonMark.Position = UDim2.fromOffset(mx, my)
            moonMark.Rotation = math.sin(t * 0.35) * 5
            moonMark.ImageTransparency = aT(0.88 * (0.88 + 0.12 * math.sin(t * 1.1)), 0.96)

            for _, bm in ipairs(beams) do
                local rot = bm.rot + math.sin(t * 0.22 + bm.phase) * 2.2
                local rad = math.rad(rot)
                local len = curH * 2.4
                local cx = mx + bm.off * us - math.sin(rad) * len * 0.5
                local cy = my + math.cos(rad) * len * 0.5
                bm.obj.Size = UDim2.fromOffset(bm.w * us, len)
                bm.obj.Position = UDim2.fromOffset(cx, cy)
                bm.obj.Rotation = rot
                bm.obj.BackgroundTransparency = aT(bm.alpha * (0.55 + 0.45 * (0.5 + 0.5 * math.sin(t * 0.5 + bm.phase))), bm.cap)
            end

            for _, e in ipairs(sparkles) do
                e.t = e.t + dt
                e.y = e.y - e.speedY * dt
                e.baseX = e.baseX + e.driftX * dt
                if e.y < -35 then
                    e.y = curH * 0.82
                    e.baseX = math.random() * curW
                elseif e.baseX < -40 then
                    e.baseX = curW + 30
                elseif e.baseX > curW + 40 then
                    e.baseX = -30
                end
                local cx = e.baseX + math.sin(e.t * 0.8 + e.phase) * e.sway
                local tw = math.abs(math.sin(e.t * e.pulseFreq + e.phase))
                local sz = math.floor(e.baseSz * (0.78 + 0.38 * tw))
                e.obj.Size = UDim2.new(0, sz, 0, sz)
                e.obj.ImageTransparency = aT(0.14 + 0.34 * tw, 0.62)
                e.obj.Position = UDim2.new(0, cx, 0, e.y)
                e.obj.Rotation = (e.obj.Rotation + e.rotSpeed * dt) % 360
            end

            for _, m in ipairs(motes) do
                m.t = m.t + dt
                m.y = m.y - m.speedY * dt
                if m.y < -15 then
                    m.y = curH + 15
                    m.baseX = math.random() * curW
                end
                local tw = math.abs(math.sin(m.t * m.pulseFreq + m.phase))
                local sz = math.max(2, math.floor(m.baseSz * (0.75 + 0.4 * tw)))
                m.obj.Size = UDim2.new(0, sz, 0, sz)
                m.obj.BackgroundTransparency = aT(0.1 + 0.22 * tw, 0.45)
                m.obj.Position = UDim2.new(0, m.baseX + math.sin(m.t + m.phase) * m.sway, 0, m.y)
            end

            for _, st in ipairs(streaks) do
                if not st.active then
                    st.cooldown = st.cooldown - dt
                    if st.cooldown <= 0 then
                        st.active = true
                        st.life = 0
                        st.x = math.random(math.floor(curW * 0.25), math.floor(curW * 0.98))
                        st.y = -40
                        st.speed = math.random(460, 680)
                    end
                else
                    st.life = st.life + dt
                    st.x = st.x - st.speed * 0.88 * dt
                    st.y = st.y + st.speed * 0.47 * dt
                    local visAlpha = math.min(0.8 * math.clamp(st.life * 4, 0, 1) * atmosphereOpacity * 2, 0.9)
                    st.obj.Position = UDim2.new(0, st.x, 0, st.y)
                    st.obj.BackgroundTransparency = 1 - visAlpha
                    st.head.ImageTransparency = 1 - math.min(visAlpha * 1.1, 0.95)
                    st.head.Rotation = (st.life * 180) % 360
                    if st.y > curH + 60 or st.x < -140 then
                        st.active = false
                        st.cooldown = math.random(14, 40) / 10
                        st.obj.BackgroundTransparency = 1
                        st.head.ImageTransparency = 1
                    end
                end
            end
        end)

    elseif currentAtmosphere == "Celestial Stardust" then
        local stars = {}
        for i = 1, 40 do
            local sz = math.random(4, 9)
            local col = (i % 2 == 0) and Color3.fromRGB(195, 225, 255) or Color3.fromRGB(225, 175, 255)
            local p = Instance.new("Frame")
            p.AnchorPoint = Vector2.new(0.5, 0.5)
            p.Position = UDim2.new(math.random(), 0, math.random(), 0)
            p.Size = UDim2.new(0, sz, 0, sz)
            p.BackgroundColor3 = col
            p.BorderSizePixel = 0
            p.BackgroundTransparency = 0.3
            p.Active = false
            p.Selectable = false
            p.ZIndex = 2
            corner(p, UDim.new(1, 0))
            p.Parent = holder
            table.insert(atmosphereItems, p)
            table.insert(stars, {
                obj = p,
                baseX = math.random() * width,
                y = math.random() * height,
                speed = math.random(10, 26),
                sway = math.random(6, 16),
                pulseFreq = math.random(15, 35) / 10,
                phase = math.random() * 6.28,
                time = math.random() * 10,
            })
        end

        local t = 0
        local atmoAcc = 0
        atmosphereStepConnection = RunService.Heartbeat:Connect(function(rawDt)
            if not holder.Visible or Library.isAnimatingHide then return end
            atmoAcc = atmoAcc + rawDt
            if atmoAcc < 0.033 then return end
            local dt = math.min(atmoAcc, 0.1)
            atmoAcc = 0
            t = t + dt
            local curCam = workspace.CurrentCamera
            local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
            local curW = (curVp.X > 50) and curVp.X or 1280
            local curH = (curVp.Y > 50) and curVp.Y or 720
            bottomGlow.BackgroundTransparency = 1 - (0.2 + math.sin(t * 1.5) * 0.05) * atmosphereOpacity
            for _, s in ipairs(stars) do
                s.time = s.time + dt
                s.y = s.y - s.speed * dt
                if s.y < -15 then
                    s.y = curH + 15
                    s.baseX = math.random() * curW
                end
                local pulse = 0.3 + 0.45 * math.abs(math.sin(s.time * s.pulseFreq + s.phase))
                s.obj.BackgroundTransparency = 1 - math.clamp(pulse * atmosphereOpacity, 0, 1)
                s.obj.Position = UDim2.new(0, s.baseX + math.sin(s.time + s.phase) * s.sway, 0, s.y)
            end
        end)

    elseif currentAtmosphere == "Cyber Grid Sparks" then
        local sparks = {}
        for i = 1, 36 do
            local szW = math.random(2, 3)
            local szH = math.random(8, 20)
            local col = (i % 2 == 0) and Color3.fromRGB(0, 240, 255) or Color3.fromRGB(255, 50, 160)
            local p = Instance.new("Frame")
            p.AnchorPoint = Vector2.new(0.5, 0.5)
            p.Position = UDim2.new(math.random(), 0, math.random(), 0)
            p.Size = UDim2.new(0, szW, 0, szH)
            p.BackgroundColor3 = col
            p.BorderSizePixel = 0
            p.BackgroundTransparency = 0.25
            p.Active = false
            p.Selectable = false
            p.ZIndex = 2
            corner(p, 2)
            p.Parent = holder
            table.insert(atmosphereItems, p)
            table.insert(sparks, {
                obj = p,
                x = math.random() * width,
                y = math.random() * height,
                speed = math.random(90, 180),
                driftX = math.random(-15, 15),
            })
        end

        local t = 0
        local atmoAcc = 0
        atmosphereStepConnection = RunService.Heartbeat:Connect(function(rawDt)
            if not holder.Visible or Library.isAnimatingHide then return end
            atmoAcc = atmoAcc + rawDt
            if atmoAcc < 0.033 then return end
            local dt = math.min(atmoAcc, 0.1)
            atmoAcc = 0
            t = t + dt
            local curCam = workspace.CurrentCamera
            local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
            local curW = (curVp.X > 50) and curVp.X or 1280
            local curH = (curVp.Y > 50) and curVp.Y or 720
            bottomGlow.BackgroundTransparency = 1 - (0.22 + math.sin(t * 3.5) * 0.08) * atmosphereOpacity
            for _, sp in ipairs(sparks) do
                sp.y = sp.y - sp.speed * dt
                sp.x = sp.x + sp.driftX * dt
                if sp.y < -25 then
                    sp.y = curH + 15
                    sp.x = math.random() * curW
                end
                sp.obj.Position = UDim2.new(0, sp.x, 0, sp.y)
            end
        end)

    elseif currentAtmosphere == "Autumn Breeze" then
        local leaves = {}
        for i = 1, 32 do
            local sz = math.random(7, 13)
            local col = (i % 3 == 0) and Color3.fromRGB(245, 165, 45) or ((i % 3 == 1) and Color3.fromRGB(215, 80, 40) or Color3.fromRGB(180, 45, 25))
            local p = Instance.new("Frame")
            p.AnchorPoint = Vector2.new(0.5, 0.5)
            p.Position = UDim2.new(math.random(), 0, math.random(), 0)
            p.Size = UDim2.new(0, sz, 0, sz * 0.65)
            p.BackgroundColor3 = col
            p.BorderSizePixel = 0
            p.BackgroundTransparency = 0.25
            p.Active = false
            p.Selectable = false
            p.ZIndex = 2
            corner(p, 4)
            p.Parent = holder
            table.insert(atmosphereItems, p)
            table.insert(leaves, {
                obj = p,
                baseX = math.random() * width,
                y = math.random() * height,
                speedY = math.random(35, 75),
                driftX = math.random(25, 55),
                rotSpeed = math.random(50, 110) * (math.random() > 0.5 and 1 or -1),
                phase = math.random() * 6.28,
            })
        end

        local t = 0
        local atmoAcc = 0
        atmosphereStepConnection = RunService.Heartbeat:Connect(function(rawDt)
            if not holder.Visible or Library.isAnimatingHide then return end
            atmoAcc = atmoAcc + rawDt
            if atmoAcc < 0.033 then return end
            local dt = math.min(atmoAcc, 0.1)
            atmoAcc = 0
            t = t + dt
            local curCam = workspace.CurrentCamera
            local curVp = curCam and curCam.ViewportSize or Vector2.new(1280, 720)
            local curW = (curVp.X > 50) and curVp.X or 1280
            local curH = (curVp.Y > 50) and curVp.Y or 720
            bottomGlow.BackgroundTransparency = 1 - (0.2 + math.sin(t * 1.8) * 0.05) * atmosphereOpacity
            for _, l in ipairs(leaves) do
                l.y = l.y + l.speedY * dt
                l.baseX = l.baseX + l.driftX * dt
                if l.y > curH + 20 or l.baseX > curW + 30 then
                    l.y = -20
                    l.baseX = math.random(-30, curW * 0.8)
                end
                local currentX = l.baseX + math.sin(t * 2 + l.phase) * 22
                l.obj.Position = UDim2.new(0, currentX, 0, l.y)
                l.obj.Rotation = l.obj.Rotation + l.rotSpeed * dt
            end
        end)


end
end
end

Library = {
    IsMobile = IsMobile,
    Caps = Capabilities,
    IsWeak = Capabilities.isWeak,
    CanMemoryHack = Capabilities.canMemoryHack,
    CheckCapability = function(self, name)
        return self.Caps and self.Caps[name] == true
    end,
    connections = {},
    Flags = {},
    Objects = {},
    Keybinds = {},
    Enabled = true,
    slider_drag = false,
    core = nil,
    dragging = false,
    drag_position = nil,
    start_position = nil,
    hidden = false,
    Theme = "Crimson",
    FPSCap = getDefaultFpsCap(),
    UIScale = 1,
    FontScale = 1,
    IslandEnabled = true,
    IslandStyle = "Show on Hover",
    IslandDraggable = true,
    WatermarkEnabled = true,
    KeybindListEnabled = not IsMobile,
    ToggleBarEnabled = true,
    ToggleBarPlatform = "Both",
    ToggleBarStyle = "Floating Button",
    ToggleBarSize = 40,
    GameName = "Roblox",
    savedFlags = {},
    activeTaps = {},
    CurrentAtmosphere = "Christmas",
    AtmosphereOpacity = 0.35,
    AtmosphereVisibleWithUI = true,
    AtmosphereEnabled = true,
    Atmospheres = {"Christmas", "Pookie Kitty", "Astral Fog", "Celestial Stardust", "Cyber Grid Sparks", "Autumn Breeze", "None"},
    SupportedGames = SupportedGames,
    RegisterSupportedGame = function(selfOrData, dataOrNil)
        local data = (type(selfOrData) == "table" and selfOrData.Name and selfOrData) or (type(dataOrNil) == "table" and dataOrNil)
        if not data or not data.Name then return end
        table.insert(SupportedGames, {
            Name = data.Name,
            UniverseId = data.GameId or data.UniverseId,
            PlaceId = data.PlaceId,
            PlaceIds = data.PlaceIds,
            Url = data.Url,
            RequiresHooks = data.RequiresHooks,
        })
        if fetchSupportedGamesPlaying then
            fetchSupportedGamesPlaying()
        end
    end,
    ScriptActiveUsers = scriptActiveUsers,
    JoinDiscord = joinDiscord,
    SetAtmosphere = function(selfOrName, nameOrNil)
        applyAtmosphere(selfOrName, nameOrNil)
        Library.Flags.setting_ambience = currentAtmosphere
        if type(Library.SavedSettings) == "table" then
            Library.SavedSettings.setting_ambience_custom = true
        end
        if Library.SaveSettings then Library:SaveSettings() end
    end,
    SetAtmosphereOpacity = function(selfOrOp, op)
        local val = (type(selfOrOp) == "number") and selfOrOp or op
        if not val then return end
        atmosphereOpacity = math.clamp(val, 0.1, 1)
        Library.AtmosphereOpacity = atmosphereOpacity
        Library.Flags.setting_ambience_opacity = math.floor(atmosphereOpacity * 100 + 0.5)
        if type(Library.SavedSettings) == "table" then
            Library.SavedSettings.setting_ambience_opacity_custom = true
        end
        if currentAtmosphere ~= "None" then
            applyAtmosphere(currentAtmosphere)
        end
        if Library.SaveSettings then Library:SaveSettings() end
    end,
    SetAtmosphereVisibleWithUI = function(selfOrVal, val)
        local v = (type(selfOrVal) == "boolean") and selfOrVal or val
        atmosphereVisibleWithUI = (v ~= false)
        Library.AtmosphereVisibleWithUI = atmosphereVisibleWithUI
        Library.Flags.setting_ambience_hide = atmosphereVisibleWithUI
        if type(Library.SavedSettings) == "table" then
            Library.SavedSettings.setting_ambience_hide_custom = true
        end
        if Library.AtmosphereHolder then
            local showAtmo = atmosphereEnabled and (currentAtmosphere ~= "None") and ((not atmosphereVisibleWithUI) or (not Library.hidden))
            Library.AtmosphereHolder.Visible = showAtmo
        end
        if Library.SaveSettings then Library:SaveSettings() end
    end,
    SetAtmosphereEnabled = function(selfOrVal, val)
        local v = (type(selfOrVal) == "boolean") and selfOrVal or val
        atmosphereEnabled = (v ~= false)
        Library.AtmosphereEnabled = atmosphereEnabled
        Library.Flags.setting_ambience_enabled = atmosphereEnabled
        if type(Library.SavedSettings) == "table" then
            Library.SavedSettings.setting_ambience_enabled_custom = true
        end
        if Library.AtmosphereHolder then
            local showAtmo = atmosphereEnabled and (currentAtmosphere ~= "None") and ((not atmosphereVisibleWithUI) or (not Library.hidden))
            Library.AtmosphereHolder.Visible = showAtmo
        end
        if Library.SaveSettings then Library:SaveSettings() end
    end,
    SetAtmosphereColor = function(selfOrCol, col)
        local c = (typeof(selfOrCol) == "Color3") and selfOrCol or col
        if typeof(c) == "Color3" then
            Library.AtmosphereColor = c
        end
    end,
    LockedElements = {},
    LockedObjects = {},
    PremiumGatedControls = {},
    PremiumOnlyTabs = {},
}
local isDualWindow = (genv and genv._MoondietyDualWindow == true)
if isDualWindow then
    if genv and type(genv.MoondietyUniversal) == "table" and genv.MoondietyUniversal ~= Library and type(genv.MoondietyUniversal.disconnect) == "function" then
        pcall(function() genv.MoondietyUniversal:disconnect() end)
    end
    if genv then genv.MoondietyUniversal = Library end
else
    if genv and type(genv.Moondiety) == "table" and genv.Moondiety ~= Library and type(genv.Moondiety.disconnect) == "function" then
        pcall(function() genv.Moondiety:disconnect() end)
    end
    if genv then genv.Moondiety = Library end
end

local isFileFn = (typeof(isfile) == "function" and isfile) or (type(isfile) == "function" and isfile)
local readFileFn = (typeof(readfile) == "function" and readfile) or (type(readfile) == "function" and readfile)
local writeFileFn = (typeof(writefile) == "function" and writefile) or (type(writefile) == "function" and writefile)
local makeFolderFn = (typeof(makefolder) == "function" and makefolder) or (type(makefolder) == "function" and makefolder)
local isFolderFn = (typeof(isfolder) == "function" and isfolder) or (type(isfolder) == "function" and isfolder)

local KEY_FILE = ROOT_FOLDER .. "/key.txt"
local CACHE_KEY_FILE = ROOT_FOLDER .. "/Cache/key.txt"

local function _loadKey()
    if isFileFn and readFileFn then
        for _, path in ipairs({CACHE_KEY_FILE, KEY_FILE}) do
            if isFileFn(path) then
                local ok, k = pcall(readFileFn, path)
                if ok and type(k) == "string" then
                    k = k:match("^%s*(.-)%s*$")
                    if #k > 0 then return k end
                end
            end
        end
    end
    return genv._MoondietyKey or shared._MoondietyKey
end

local function _saveKey(key)
    if not key or key == "" then return end
    if writeFileFn then
        pcall(function()
            ensureFolder(ROOT_FOLDER)
            ensureFolder(ROOT_FOLDER .. "/Cache")
            writeFileFn(KEY_FILE, tostring(key))
            writeFileFn(CACHE_KEY_FILE, tostring(key))
        end)
    end
    genv._MoondietyKey = key
    shared._MoondietyKey = key
end

genv._MoondietySaveKey = _saveKey
genv._MoondietyLoadKey = _loadKey

local savedKey = _loadKey()
if savedKey then
    genv._MoondietyKey = savedKey
    shared._MoondietyKey = savedKey
end

                                                                                        
local function getBootAuthSafe()
    if type(genv) == "table" then
        local ok, v = pcall(rawget, genv, "_MoondietyBootAuth")
        if ok and type(v) == "table" then return v end
    end
    if genv ~= nil then
        local ok, v = pcall(function() return genv._MoondietyBootAuth end)
        if ok and type(v) == "table" then return v end
    end
    return nil
end

local bootAuth = getBootAuthSafe()
local Auth = {
    devHwidHashes = {
        { name = "Moon", hashes = { "086c13c90a267078f561b51bcf061a3f", "447d19d103f93add82ebcab2ee1c74bd", "bcb11f43ed573ea8764f920c09e2b815" } },
        { name = "govor", hashes = { "e6fbf869065720d011c591bfc8276b43" } },
        { name = "absolutely", hashes = { "8fc34ba5496e2e90368c09b4457b868e" } },
    },
    isHwidDev = false,
    devMode = nil,
    isDev = false,
    isPrem = false,
    unlockedPrem = false,
}

function Auth.hashHwid(raw)
    local norm = tostring(raw or ""):lower():gsub("[^%x]", "")
    if #norm < 8 then return "" end
    local s = "md_hwid_v2:" .. norm .. ":9x7k2p4q8v1r"
    local h1, h2, h3, h4 = 0x811c9dc5, 0x9e3779b9, 0x85ebca6b, 0xc2b2ae35
    for i = 1, #s do
        local b = string.byte(s, i)
        h1 = bit32.band(bit32.bxor(h1, b) * 65599, 0xffffffff)
        h2 = bit32.band(bit32.lrotate(bit32.bxor(h2, b + i), 5) * 131071, 0xffffffff)
        h3 = bit32.band(bit32.rrotate(bit32.bxor(h3, b * 31 + i), 7) * 524287, 0xffffffff)
        h4 = bit32.band(bit32.bxor(h4, h1 + b) * 999983, 0xffffffff)
    end
    return string.format("%08x%08x%08x%08x", h1, h2, h3, h4)
end

function Auth.checkLocalDev()
    local raw1 = ""
    local ok1, v1 = pcall(function()
        if typeof(gethwid) == "function" then return gethwid() end
        if typeof(get_hwid) == "function" then return get_hwid() end
        if type(syn) == "table" and typeof(syn.gethwid) == "function" then return syn.gethwid() end
    end)
    if ok1 and type(v1) == "string" then raw1 = v1 end
    local raw2 = ""
    local ok2, v2 = pcall(function()
        return game:GetService("RbxAnalyticsService"):GetClientId()
    end)
    if ok2 and v2 then raw2 = tostring(v2) end
    local h1 = Auth.hashHwid(raw1)
    local h2 = Auth.hashHwid(raw2)
    for _, entry in ipairs(Auth.devHwidHashes) do
        for _, target in ipairs(entry.hashes) do
            if (h1 ~= "" and h1 == target) or (h2 ~= "" and h2 == target) then
                return true
            end
        end
    end
    return false
end

function Auth.getBoot()
    return getBootAuthSafe() or bootAuth
end

function Auth.isPremNow()
    if Auth.isHwidDev then
        return Auth.devMode ~= "Free"
    end
    if Auth.unlockedPrem then return true end
    local ba = Auth.getBoot()
    if type(ba) == "table" and type(ba.isPrem) == "function" then
        local ok, res = pcall(ba.isPrem)
        if ok and res == true then return true end
    end
    return false
end

do
    local localDev = Auth.checkLocalDev()
    local ba = Auth.getBoot()
    Auth.isHwidDev = localDev or (type(ba) == "table" and ba.isDev == true)
    if Auth.isHwidDev then
        local mode = (type(ba) == "table" and (ba.devMode == "Developer" or ba.devMode == "Premium" or ba.devMode == "Free")) and ba.devMode or "Developer"
        if isFileFn and readFileFn and isFileFn(ROOT_FOLDER .. "/developer_mode.txt") then
            local okM, savedM = pcall(readFileFn, ROOT_FOLDER .. "/developer_mode.txt")
            if okM and type(savedM) == "string" then
                savedM = savedM:match("^%s*(.-)%s*$")
                if savedM == "Developer" or savedM == "Premium" or savedM == "Free" then
                    mode = savedM
                end
            end
        end
        Auth.devMode = mode
        Auth.isDev = (mode == "Developer")
        Auth.isPrem = (mode ~= "Free")
    else
        Auth.devMode = nil
        Auth.isDev = false
        Auth.isPrem = Auth.isPremNow()
        if not Auth.isPrem and genv then
            genv.LRM_KeyTier = nil
            genv.LRM_IsUserPremium = nil
        end
    end
end

local isUserDeveloper = (Auth.isHwidDev == true)
local developerMode = Auth.isHwidDev and Auth.devMode or nil
local function saveDeveloperMode(mode)
    if not Auth.isHwidDev then return end
    developerMode = mode
    Auth.devMode = mode
    Auth.isDev = (mode == "Developer")
    Auth.isPrem = (mode ~= "Free")
    local ba = Auth.getBoot()
    if type(ba) == "table" and type(ba.setDevMode) == "function" then
        pcall(ba.setDevMode, mode)
    else
        pcall(ensureFolder, ROOT_FOLDER)
        if writeFileFn then pcall(writeFileFn, ROOT_FOLDER .. "/developer_mode.txt", mode) end
    end
    if genv then genv._MoondietyDeveloperMode = mode end
    if shared then shared._MoondietyDeveloperMode = mode end
end

local isUserCreator = false
local isUserPremium = (Auth.isPrem == true)
setmetatable(Library, {
    __metatable = "locked",
    __index = function(_, k)
        if k == "IsPremium" then return Auth.isPrem == true
        elseif k == "IsDeveloper" then return Auth.isDev == true
        elseif k == "IsHWIDDeveloper" then return Auth.isHwidDev == true
        elseif k == "DeveloperMode" then return Auth.isHwidDev and Auth.devMode or nil
        end
        return nil
    end,
    __newindex = function(t, k, v)
        if k == "IsPremium" or k == "IsDeveloper" or k == "IsHWIDDeveloper" or k == "DeveloperMode" then
            return
        end
        rawset(t, k, v)
    end,
})
if genv then
    genv._MoondietyPremium = Auth.isPrem == true
    genv._MoondietyDeveloperMode = Auth.isHwidDev and Auth.devMode or nil
end
if shared and Auth.isHwidDev then shared._MoondietyDeveloperMode = Auth.devMode end

local function fetchCreatorsList()
    if isUserDeveloper then return end
    local lpName = LocalPlayer and LocalPlayer.Name and string.lower(LocalPlayer.Name)
    if not lpName or lpName == "" then return end
    task.spawn(function()
        local body = nil
        local creatorsUrl = "https://raw.githubusercontent.com/m00ndiety/Visual/main/Creatorts.txt"
        if httpRequest then
            local okReq, res = pcall(httpRequest, {Url = creatorsUrl, Method = "GET"})
            if okReq and type(res) == "table" and type(res.Body) == "string" and #res.Body > 0 then
                body = res.Body
            end
        end
        if not body and type(game.HttpGet) == "function" then
            local okGet, res = pcall(game.HttpGet, game, creatorsUrl)
            if okGet and type(res) == "string" and #res > 0 then
                body = res
            end
        end
        if not body then return end
        local matched = false
        for token in body:gmatch("[^%s,;]+") do
            if string.lower(token) == lpName then
                matched = true
                break
            end
        end
        if matched then
            isUserCreator = true
            Library.IsCreator = true
            if type(Library.UpdateTierTags) == "function" then
                pcall(Library.UpdateTierTags, Library)
            end
        end
    end)
end
fetchCreatorsList()

local CONTAINER_SIZE = UDim2.new(0.44, 0, 0.44, 0)
local CONTAINER_SIZE_TOUCH = UDim2.new(0.92, 0, 0.78, 0)
local SHADOW_SIZE = UDim2.new(0.485, 0, 0.49, 0)
local SHADOW_SIZE_TOUCH = UDim2.new(0.93, 0, 0.82, 0)
local ELEMENT_HEIGHT = 40
local BOX_HEIGHT = 30
local WHITE = Color3.fromRGB(255, 255, 255)
local GRAY = Color3.fromRGB(180, 180, 180)
local MUTED = Color3.fromRGB(130, 130, 138)
local SUCCESS_COLOR = Color3.fromRGB(52, 211, 153)
local WARNING_COLOR = Color3.fromRGB(251, 191, 36)
local ERROR_COLOR = Color3.fromRGB(248, 113, 113)
local INFO_COLOR = Color3.fromRGB(96, 165, 250)

local function font(weight)
    local f
    pcall(function()
        f = Font.new("rbxasset://fonts/families/Montserrat.json", weight or Enum.FontWeight.SemiBold)
    end)
    if f then
        return f
    end
    return Font.fromEnum(Enum.Font.GothamBold)
end

local sfxCache = {}
playUISFX = function(kind)
    if Library.SFXEnabled ~= true or Library.Unloading then return end
    pcall(function()
        local snd = sfxCache[kind]
        if not snd or not snd.Parent then
            snd = Instance.new("Sound")
            snd.Name = "MoondietySFX_" .. tostring(kind)
            snd.SoundId = "rbxassetid://6895079853"
            snd.Volume = kind == "tab" and 0.25 or 0.35
            snd.PlaybackSpeed = kind == "toggle" and 1.12 or (kind == "tab" and 0.92 or 1)
            snd.Parent = SoundService
            sfxCache[kind] = snd
        end
        snd:Play()
    end)
end

local function bind(signal, fn)
    local connection = signal:Connect(fn)
    table.insert(Library.connections, connection)
    return connection
end

local function startKeybindCapture(onCancel, onCapture)
    local pendingMod = nil
    local endedConn
    local beganConn
    local done = false
    local function finish()
        if done then return false end
        done = true
        if beganConn then beganConn:Disconnect() end
        if endedConn then endedConn:Disconnect() end
        return true
    end
    beganConn = bind(UserInputService.InputBegan, function(input)
        if Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent then return end
        if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
            if finish() and onCancel then onCancel() end
            return
        end
        local pressed = captureKeybindInput(input)
        if pressed then
            if finish() and onCapture then onCapture(pressed) end
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard then
            local kcName = input.KeyCode.Name
            if kcName and modifierKeyCodes[kcName] then
                pendingMod = kcName
            end
        end
    end)
    endedConn = bind(UserInputService.InputEnded, function(input)
        if Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent then return end
        if not pendingMod or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        local kcName = input.KeyCode.Name
        if kcName == pendingMod then
            local mod = pendingMod
            pendingMod = nil
            if finish() and onCapture then onCapture(mod) end
        end
    end)
    return {
        Disconnect = function()
            finish()
        end
    }
end

local function bindTap(gui, callback)
    if not gui then return end
    local last = 0
    local lastPos
    local function fire(pos)
        local now = tick()
        if now - last < 0.1 then return end
        last = now
        if Library.SFXEnabled == true then
            playUISFX("click")
        end
        callback(pos or lastPos)
    end
    gui.Activated:Connect(function()
        fire(lastPos)
    end)
    gui.MouseButton1Click:Connect(function()
        fire(lastPos)
    end)
    gui.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            lastPos = input.Position
            Library.activeTaps[input] = {pos = input.Position, fire = fire}
        end
    end)
end

local function hexToColor(hex, fallback)
    if type(hex) == "userdata" then return hex end
    if type(hex) ~= "string" then return fallback end
    hex = hex:gsub("#", "")
    if #hex == 3 then
        hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2)
    end
    if #hex ~= 6 then return fallback end
    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)
    if not r or not g or not b then return fallback end
    return Color3.fromRGB(r, g, b)
end

local function colorToHex(c)
    local r = math.floor(c.R * 255 + 0.5)
    local g = math.floor(c.G * 255 + 0.5)
    local b = math.floor(c.B * 255 + 0.5)
    return string.format("#%02X%02X%02X", r, g, b)
end

local BaseColors = {
    Dark = Color3.fromRGB(27, 28, 33),
    DarkSecondColor = Color3.fromRGB(22, 23, 27),
    Sapphire = Color3.fromRGB(24, 36, 85),
    SapphireSecondColor = Color3.fromRGB(17, 26, 65),
    Amethyst = Color3.fromRGB(59, 44, 94),
    AmethystSecondColor = Color3.fromRGB(49, 34, 85),
    Emerald = Color3.fromRGB(20, 58, 42),
    EmeraldSecondColor = Color3.fromRGB(14, 42, 30),
    Ruby = Color3.fromRGB(70, 24, 32),
    RubySecondColor = Color3.fromRGB(50, 16, 22),
    Midnight = Color3.fromRGB(18, 22, 38),
    MidnightSecondColor = Color3.fromRGB(13, 16, 28),
}

local function buildTheme(p)
    return {
        main = p.base,
        tabcolor = p.base,
        tabselectedcolor = ColorSequence.new{
            ColorSequenceKeypoint.new(0, p.selA),
            ColorSequenceKeypoint.new(1, p.selB)
        },
        tabtextcolor = WHITE,
        uicontainer = p.container,
        uiline = p.line,
        shadowcolor = p.shadow,
        togglecoloron = p.on,
        togglecoloroff = p.second,
        togglecolor = p.base,
        buttoncolor = p.base,
        originalColor = p.base,
        checkboxcolor = p.base,
        checkboxturnon = ColorSequence.new{
            ColorSequenceKeypoint.new(0, p.chkA),
            ColorSequenceKeypoint.new(1, p.chkB)
        },
        checkboxturnoff = p.second,
        dropdowncolor = p.base,
        dropdownboxscolor = p.second,
        dropdownoptionscolor = p.second,
        multidropdowncolor = p.base,
        multidropdownboxcolor = p.second,
        multidropdownoptioncolor = p.second,
        sidedropdowncolor = p.base,
        sidedropdownboxcolor = p.second,
        sidedropdownoptionscolor = p.second,
        multisidedropdown = p.base,
        multisidedropdownBox = p.second,
        multisidedropdownOptions = p.second,
        slider = p.base,
        trackcolor = p.track,
        sliderfill = p.fill,
        knob = p.knob,
        inputButton = p.base,
        InputBox = p.second,
        Keybind = p.base,
        KeybindBox = p.second,
        blockedoverlay = p.overlay,
        blockedtext = p.btext,
        accent = p.accent or p.on,
    }
end

local Themes = {
    Eclipse = buildTheme({
        base = BaseColors.Dark, second = BaseColors.DarkSecondColor,
        container = Color3.fromRGB(20, 21, 26), line = Color3.fromRGB(34, 35, 42),
        shadow = Color3.fromRGB(0, 0, 0),
        selA = Color3.fromRGB(90, 90, 100), selB = Color3.fromRGB(55, 55, 62),
        on = Color3.fromRGB(130, 132, 145),
        chkA = Color3.fromRGB(90, 90, 100), chkB = Color3.fromRGB(140, 140, 150),
        track = Color3.fromRGB(40, 40, 40), fill = Color3.fromRGB(130, 132, 145),
        knob = Color3.fromRGB(160, 160, 170),
        overlay = Color3.fromRGB(0, 0, 0), btext = Color3.fromRGB(210, 210, 210),
        accent = Color3.fromRGB(130, 132, 145),
    }),
    Celestial = buildTheme({
        base = BaseColors.Sapphire, second = BaseColors.SapphireSecondColor,
        container = Color3.fromRGB(12, 20, 55), line = Color3.fromRGB(24, 38, 78),
        shadow = Color3.fromRGB(59, 130, 246),
        selA = Color3.fromRGB(58, 85, 175), selB = Color3.fromRGB(35, 55, 125),
        on = Color3.fromRGB(59, 130, 246),
        chkA = Color3.fromRGB(37, 99, 235), chkB = Color3.fromRGB(59, 130, 246),
        track = BaseColors.SapphireSecondColor, fill = Color3.fromRGB(37, 99, 235),
        knob = Color3.fromRGB(96, 165, 250),
        overlay = Color3.fromRGB(6, 12, 32), btext = Color3.fromRGB(170, 200, 255),
        accent = Color3.fromRGB(59, 130, 246),
    }),
    Crimson = buildTheme({
        base = BaseColors.Ruby, second = BaseColors.RubySecondColor,
        container = Color3.fromRGB(38, 14, 18), line = Color3.fromRGB(68, 24, 32),
        shadow = Color3.fromRGB(239, 68, 68),
        selA = Color3.fromRGB(239, 68, 68), selB = Color3.fromRGB(185, 28, 28),
        on = Color3.fromRGB(239, 68, 68),
        chkA = Color3.fromRGB(239, 68, 68), chkB = Color3.fromRGB(248, 113, 113),
        track = Color3.fromRGB(50, 16, 22), fill = Color3.fromRGB(239, 68, 68),
        knob = Color3.fromRGB(252, 165, 165),
        overlay = Color3.fromRGB(24, 8, 12), btext = Color3.fromRGB(240, 180, 190),
        accent = Color3.fromRGB(239, 68, 68),
    }),
    Aurora = buildTheme({
        base = BaseColors.Emerald, second = BaseColors.EmeraldSecondColor,
        container = Color3.fromRGB(10, 32, 22), line = Color3.fromRGB(20, 60, 42),
        shadow = Color3.fromRGB(16, 185, 129),
        selA = Color3.fromRGB(16, 185, 129), selB = Color3.fromRGB(5, 150, 105),
        on = Color3.fromRGB(16, 185, 129),
        chkA = Color3.fromRGB(16, 185, 129), chkB = Color3.fromRGB(52, 211, 153),
        track = Color3.fromRGB(14, 42, 30), fill = Color3.fromRGB(16, 185, 129),
        knob = Color3.fromRGB(110, 231, 183),
        overlay = Color3.fromRGB(6, 20, 14), btext = Color3.fromRGB(180, 240, 210),
        accent = Color3.fromRGB(16, 185, 129),
    }),
    Nebula = buildTheme({
        base = BaseColors.Amethyst, second = BaseColors.AmethystSecondColor,
        container = Color3.fromRGB(36, 26, 60), line = Color3.fromRGB(60, 44, 98),
        shadow = Color3.fromRGB(147, 51, 234),
        selA = Color3.fromRGB(124, 58, 237), selB = Color3.fromRGB(88, 28, 135),
        on = Color3.fromRGB(147, 51, 234),
        chkA = Color3.fromRGB(124, 58, 237), chkB = Color3.fromRGB(168, 85, 247),
        track = Color3.fromRGB(44, 32, 72), fill = Color3.fromRGB(147, 51, 234),
        knob = Color3.fromRGB(192, 132, 252),
        overlay = Color3.fromRGB(20, 14, 35), btext = Color3.fromRGB(200, 180, 240),
        accent = Color3.fromRGB(147, 51, 234),
    }),
    Solar = buildTheme({
        base = Color3.fromRGB(45, 35, 10), second = Color3.fromRGB(30, 25, 8),
        container = Color3.fromRGB(28, 22, 8), line = Color3.fromRGB(52, 42, 16),
        shadow = Color3.fromRGB(234, 179, 8),
        selA = Color3.fromRGB(234, 179, 8), selB = Color3.fromRGB(161, 98, 7),
        on = Color3.fromRGB(234, 179, 8),
        chkA = Color3.fromRGB(202, 138, 4), chkB = Color3.fromRGB(250, 204, 21),
        track = Color3.fromRGB(36, 28, 10), fill = Color3.fromRGB(234, 179, 8),
        knob = Color3.fromRGB(253, 224, 71),
        overlay = Color3.fromRGB(20, 15, 6), btext = Color3.fromRGB(254, 240, 138),
        accent = Color3.fromRGB(234, 179, 8),
    }),
    Starlight = buildTheme({
        base = Color3.fromRGB(35, 35, 40), second = Color3.fromRGB(22, 22, 26),
        container = Color3.fromRGB(18, 18, 22), line = Color3.fromRGB(40, 40, 48),
        shadow = Color3.fromRGB(148, 163, 184),
        selA = Color3.fromRGB(148, 163, 184), selB = Color3.fromRGB(100, 116, 139),
        on = Color3.fromRGB(203, 213, 225),
        chkA = Color3.fromRGB(148, 163, 184), chkB = Color3.fromRGB(226, 232, 240),
        track = Color3.fromRGB(28, 28, 34), fill = Color3.fromRGB(148, 163, 184),
        knob = Color3.fromRGB(241, 245, 249),
        overlay = Color3.fromRGB(12, 12, 15), btext = Color3.fromRGB(241, 245, 249),
        accent = Color3.fromRGB(203, 213, 225),
    }),
    Cyberpunk = buildTheme({
        base = Color3.fromRGB(18, 30, 36), second = Color3.fromRGB(14, 22, 27),
        container = Color3.fromRGB(10, 22, 28), line = Color3.fromRGB(20, 48, 58),
        shadow = Color3.fromRGB(6, 182, 212),
        selA = Color3.fromRGB(6, 182, 212), selB = Color3.fromRGB(8, 145, 178),
        on = Color3.fromRGB(6, 182, 212),
        chkA = Color3.fromRGB(8, 145, 178), chkB = Color3.fromRGB(34, 211, 238),
        track = Color3.fromRGB(14, 32, 40), fill = Color3.fromRGB(6, 182, 212),
        knob = Color3.fromRGB(103, 232, 249),
        overlay = Color3.fromRGB(6, 16, 22), btext = Color3.fromRGB(207, 250, 254),
        accent = Color3.fromRGB(6, 182, 212),
    }),
    Abyss = buildTheme({
        base = BaseColors.Midnight, second = BaseColors.MidnightSecondColor,
        container = Color3.fromRGB(12, 15, 26), line = Color3.fromRGB(22, 28, 48),
        shadow = Color3.fromRGB(99, 102, 241),
        selA = Color3.fromRGB(99, 102, 241), selB = Color3.fromRGB(67, 56, 202),
        on = Color3.fromRGB(99, 102, 241),
        chkA = Color3.fromRGB(99, 102, 241), chkB = Color3.fromRGB(129, 140, 248),
        track = Color3.fromRGB(20, 24, 40), fill = Color3.fromRGB(99, 102, 241),
        knob = Color3.fromRGB(165, 180, 252),
        overlay = Color3.fromRGB(8, 10, 18), btext = Color3.fromRGB(190, 200, 245),
        accent = Color3.fromRGB(99, 102, 241),
    }),
    Girly = buildTheme({
        base = Color3.fromRGB(50, 21, 38), second = Color3.fromRGB(32, 13, 24),
        container = Color3.fromRGB(36, 15, 27), line = Color3.fromRGB(112, 46, 84),
        shadow = Color3.fromRGB(255, 105, 180),
        selA = Color3.fromRGB(255, 105, 180), selB = Color3.fromRGB(219, 62, 132),
        on = Color3.fromRGB(255, 105, 180),
        chkA = Color3.fromRGB(244, 114, 182), chkB = Color3.fromRGB(255, 168, 212),
        track = Color3.fromRGB(58, 24, 44), fill = Color3.fromRGB(255, 105, 180),
        knob = Color3.fromRGB(255, 200, 228),
        overlay = Color3.fromRGB(24, 10, 18), btext = Color3.fromRGB(255, 208, 232),
        accent = Color3.fromRGB(255, 105, 180),
    }),
    Frosty = buildTheme({
        base = Color3.fromRGB(26, 40, 66), second = Color3.fromRGB(17, 27, 47),
        container = Color3.fromRGB(19, 30, 53), line = Color3.fromRGB(64, 102, 152),
        shadow = Color3.fromRGB(132, 204, 255),
        selA = Color3.fromRGB(132, 204, 255), selB = Color3.fromRGB(84, 150, 230),
        on = Color3.fromRGB(132, 204, 255),
        chkA = Color3.fromRGB(110, 186, 255), chkB = Color3.fromRGB(190, 230, 255),
        track = Color3.fromRGB(32, 48, 80), fill = Color3.fromRGB(132, 204, 255),
        knob = Color3.fromRGB(224, 242, 255),
        overlay = Color3.fromRGB(10, 16, 30), btext = Color3.fromRGB(212, 236, 255),
        accent = Color3.fromRGB(132, 204, 255),
    }),
}
Themes.Dark = Themes.Eclipse
Themes.Sapphire = Themes.Celestial
Themes.Ruby = Themes.Crimson
Themes.Emerald = Themes.Aurora
Themes.Amethyst = Themes.Nebula
Themes.Gold = Themes.Solar
Themes.Silver = Themes.Starlight
Themes.Midnight = Themes.Abyss
Themes.Pookie = Themes.Girly

local ColorMap = {
    Button = "buttoncolor",
    slider = "slider",
    Box1 = "multidropdownboxcolor",
    Options1 = "multidropdownoptioncolor",
    dropdown1 = "multidropdowncolor",
    multisidedropdown = "multisidedropdown",
    multisidedropdownBox = "multisidedropdownBox",
    multisidedropdownOptions = "multisidedropdownOptions",
    SideDropdown = "sidedropdowncolor",
    SideBox = "sidedropdownboxcolor",
    SideOptions = "sidedropdownoptionscolor",
    Dropdown = "dropdowncolor",
    Box = "dropdownboxscolor",
    Options = "dropdownoptionscolor",
    trackcolor = "trackcolor",
    sliderfill = "sliderfill",
    knob = "knob",
    Input = "inputButton",
    InputBox = "InputBox",
    Keybind = "Keybind",
    KeybindBox = "KeybindBox",
    InlineKeybindBox = "KeybindBox",
    SliderMinus = "KeybindBox",
    SliderPlus = "KeybindBox",
    Checkbox = "checkboxturnoff",
    Toggle = "togglecolor",
    Checkbox1 = "checkboxcolor",
    Container = "uicontainer",
    StickyLeft = "uicontainer",
    StickyRight = "uicontainer",
    StickyMerge = "uicontainer",
    OpenButton = "uicontainer",
    Line = "uiline",
    UserCard = "tabcolor",
    Note = "tabcolor",
    Tab = "tabcolor",
    CreatorMiniTab = "tabcolor",
    ColorPalette = "dropdownoptionscolor",
    BlockedOverlay = "blockedoverlay",
    SearchBox = "uicontainer",
    ScrollThumb = "accent",
    ScrollBtn = "uicontainer",
    ScrollTrack = "uicontainer",
    DividerLine = "uiline",
    PriorityList = "tabcolor",
    PriorityRow = "uicontainer",
    PriorityBtn = "KeybindBox",
    PriorityTopBadge = "accent",
    PriorityBadge = "KeybindBox",
}

local function ApplyTheme(name, customAccent)
    if name == "Winter" then name = "Eclipse" end
    local theme = Themes[name] or Themes.Crimson or Themes.Eclipse or Themes.Dark
    for key, value in pairs(theme) do
        genv[key] = value
    end
    if customAccent then
        genv.accent = customAccent
        genv.togglecoloron = customAccent
        genv.sliderfill = customAccent
        genv.knob = customAccent:lerp(WHITE, 0.25)
        genv.tabselectedcolor = ColorSequence.new{
            ColorSequenceKeypoint.new(0, customAccent),
            ColorSequenceKeypoint.new(1, customAccent:lerp(Color3.fromRGB(20, 20, 25), 0.4))
        }
        genv.checkboxturnon = ColorSequence.new{
            ColorSequenceKeypoint.new(0, customAccent),
            ColorSequenceKeypoint.new(1, customAccent:lerp(WHITE, 0.3))
        }
    end
    Library.Theme = name
    local tweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    for _, obj in pairs(genv.UIElements) do
        if obj and obj.Parent then
            local objName = obj.Name
            if objName == "Switch" then
                local isOn = obj:GetAttribute("State")
                if isOn == nil then isOn = false end
                TweenService:Create(obj, tweenInfo, {
                    BackgroundColor3 = isOn and genv.togglecoloron or genv.togglecoloroff
                }):Play()
            elseif obj:IsA("UIGradient") then
                if objName == "tabselectedcolor" and genv.tabselectedcolor then
                    obj.Color = genv.tabselectedcolor
                elseif objName == "checkboxturnon" and genv.checkboxturnon then
                    obj.Color = genv.checkboxturnon
                end
            elseif obj:IsA("ImageLabel") and objName == "Shadow" and genv.shadowcolor then
                obj.ImageColor3 = genv.shadowcolor
            elseif objName == "BlockedText" and (genv.blockedtext or genv.accent) then
                obj.TextColor3 = genv.blockedtext or genv.accent:lerp(WHITE, 0.35)
            elseif objName == "LockIcon" and (genv.accent or genv.blockedtext) then
                obj.ImageColor3 = genv.accent or genv.blockedtext
            elseif objName == "LockBadge" then
                obj.BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(244, 63, 94), 0.18)
            elseif obj:GetAttribute("IsUniversalThumb") then
                obj.ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94)
            elseif objName == "TitleAccentBar" and genv.accent then
                obj.BackgroundColor3 = genv.accent
            elseif objName == "PinBtn" then
                local isPinned = obj:GetAttribute("Pinned") == true
                obj.BackgroundColor3 = isPinned and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.KeybindBox or Color3.fromRGB(24, 25, 30))
                local pStroke = obj:FindFirstChildOfClass("UIStroke")
                if pStroke then
                    pStroke.Color = isPinned and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.uiline or Color3.fromRGB(45, 48, 60))
                end
            elseif objName == "NoteStripe" and genv.accent then
                obj.BackgroundColor3 = genv.accent
            else
                local key = ColorMap[objName]
                if key and genv[key] and obj:IsA("GuiObject") then
                    obj.BackgroundColor3 = genv[key]
                    if key == "KeybindBox" or key == "InputBox" then
                        local kStroke = obj:FindFirstChildOfClass("UIStroke")
                        if kStroke and genv.uiline then kStroke.Color = genv.uiline end
                    end
                end
                if obj:IsA("TextLabel") and obj:GetAttribute("ThemeText") and genv.tabtextcolor then
                    obj.TextColor3 = genv.tabtextcolor
                end
            end
        end
    end
    if Library.GlobalSearchHolder and Library.GlobalSearchHolder.Parent then
        Library.GlobalSearchHolder.BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05)
        local sStroke = Library.GlobalSearchHolder:FindFirstChildOfClass("UIStroke")
        if sStroke then sStroke.Color = genv.uiline or Color3.fromRGB(48, 50, 64) end
    end
    if Library.HeaderUniversalBtn and Library.HeaderUniversalBtn.Parent then
        Library.HeaderUniversalBtn.BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05)
        local uStroke = Library.HeaderUniversalBtn:FindFirstChildOfClass("UIStroke")
        if uStroke then uStroke.Color = genv.uiline or Color3.fromRGB(48, 50, 64) end
        if Library.HeaderUniversalIcon and Library.HeaderUniversalIcon.Parent then
            Library.HeaderUniversalIcon.ImageColor3 = (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(WHITE, 0.2)
        end
    end
    for _, drop in ipairs(allRegisteredDropdowns) do
        pcall(function()
            if drop and drop.update then
                drop:update()
            end
        end)
    end
    for _, sb in ipairs(allCustomScrollbars) do
        if sb.thumb and sb.thumb.Parent then sb.thumb.BackgroundColor3 = genv.accent end
        if sb.track and sb.track.Parent then sb.track.BackgroundColor3 = genv.uicontainer end
        if sb.up and sb.up.Parent then sb.up.BackgroundColor3 = genv.uicontainer end
        if sb.down and sb.down.Parent then sb.down.BackgroundColor3 = genv.uicontainer end
    end
    if Library.OnThemeChanged then
        Library.OnThemeChanged()
    end
    if Library.UpdatePremiumPromptTheme then
        pcall(Library.UpdatePremiumPromptTheme)
    end
    if Library.UpdateHUDThemes then
        Library.UpdateHUDThemes()
    end
    if Library.ActionButtons then
        local cContainer = genv.uicontainer or Color3.fromRGB(18, 19, 24)
        local cLine = genv.uiline or Color3.fromRGB(42, 45, 56)
        local cAccent = genv.accent or Color3.fromRGB(168, 85, 247)
        for _, ab in pairs(Library.ActionButtons) do
            if ab and ab.UpdateTheme then
                ab:UpdateTheme(cContainer, cLine, cAccent)
            end
        end
    end
    if Library.UpdateToggleBarCustomization then
        Library:UpdateToggleBarCustomization()
    end
    if Library.UpdateTierTags then
        Library:UpdateTierTags()
    end
    if Library.AtmoThemeRefs then
        local refs = Library.AtmoThemeRefs
        local cPri, cSec, cIce, deepCol = atmoPalette(genv.accent or Color3.fromRGB(168, 85, 247), refs.neutralHue)
        local cCont = genv.uicontainer or Color3.fromRGB(19, 20, 24)
        local atmoDark = Color3.fromRGB(0, 0, 0)
        local function roleCol(role)
            if role == "sec" then return cSec end
            if role == "ice" then return cIce end
            return cPri
        end
        for _, dk in ipairs(refs.deeps or {}) do
            if dk and dk.Parent then dk.BackgroundColor3 = deepCol end
        end
        for _, ct in ipairs(refs.containers or {}) do
            if ct and ct.Parent then ct.BackgroundColor3 = cCont end
        end
        for _, g in ipairs(refs.glows or {}) do
            local glowObj = nil
            local glowRole = "pri"
            local darkAmt = 0
            local lerpAmt = 0
            if typeof(g) == "Instance" then
                glowObj = g
            elseif type(g) == "table" then
                glowObj = g.obj
                glowRole = g.role or "pri"
                darkAmt = g.darkAmt or 0
                lerpAmt = g.lerpAmt or 0
            end
            if glowObj and glowObj.Parent and glowObj:IsA("GuiObject") then
                local base = roleCol(glowRole)
                if darkAmt > 0 then
                    glowObj.BackgroundColor3 = base:lerp(atmoDark, darkAmt)
                elseif lerpAmt > 0 then
                    glowObj.BackgroundColor3 = base:lerp(WHITE, lerpAmt)
                else
                    glowObj.BackgroundColor3 = base
                end
            end
        end
        for _, em in ipairs(refs.emblems or {}) do
            if em.obj and em.obj.Parent then
                if em.role == "container" then
                    em.obj.ImageColor3 = cCont
                else
                    local base = roleCol(em.role)
                    em.obj.ImageColor3 = (em.lerpAmt and em.lerpAmt > 0) and base:lerp(WHITE, em.lerpAmt) or base
                end
            end
        end
        for _, sk in ipairs(refs.strokes or {}) do
            if sk.obj and sk.obj.Parent then
                local base = roleCol(sk.role)
                sk.obj.Color = (sk.lerpAmt and sk.lerpAmt > 0) and base:lerp(WHITE, sk.lerpAmt) or base
            end
        end
        for _, mt in ipairs(refs.motes or {}) do
            if mt.obj and mt.obj.Parent then
                local amt = (mt.lerpAmt ~= nil) and mt.lerpAmt or 0.38
                local base = roleCol(mt.role)
                mt.obj.BackgroundColor3 = (amt > 0) and base:lerp(WHITE, amt) or base
            end
        end
        for _, gr in ipairs(refs.grads or {}) do
            if gr.obj and gr.obj.Parent and gr.kind == "band" then
                gr.obj.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, cPri),
                    ColorSequenceKeypoint.new(0.5, cIce),
                    ColorSequenceKeypoint.new(1, cSec),
                })
            end
        end
        for _, st in ipairs(refs.streaks or {}) do
            if st and st.Parent then st.BackgroundColor3 = cIce end
        end
    end
    if Library.WindowBgImage and Library.WindowBgImage.Parent and Library.WindowBgImage:GetAttribute("IsDefaultMainBg") == true then
        Library.WindowBgImage.ImageColor3 = (genv.accent or Color3.fromRGB(239, 68, 68)):lerp(WHITE, 0.35)
    end
    if Library.LockedElements then
        local cAccent = genv.accent or Color3.fromRGB(244, 63, 94)
        for _, el in ipairs(Library.LockedElements) do
            if typeof(el) == "Instance" and el.Parent and el:IsA("UIStroke") and el.Name == "MoondietyPremiumStroke" then
                el.Color = cAccent
            end
        end
    end
    if Library.HeaderLogo and Library.HeaderLogo.Parent then
        local cAccent = genv.accent or Color3.fromRGB(244, 63, 94)
        local cLine = genv.uiline or Color3.fromRGB(48, 50, 64)
        Library.HeaderLogo.ImageColor3 = cAccent
        local bp = Library.HeaderLogo.Parent
        local bTitle = bp:FindFirstChild("BrandTitle")
        local bSub = bp:FindFirstChild("BrandSub")
        if bTitle then
            local grad = bTitle:FindFirstChildOfClass("UIGradient")
            if grad then
                grad.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, WHITE),
                    ColorSequenceKeypoint.new(0.42, WHITE:lerp(cAccent, 0.35)),
                    ColorSequenceKeypoint.new(1, cAccent),
                })
            end
        end
        if bSub then
            bSub.TextColor3 = cAccent:lerp(Color3.fromRGB(175, 182, 202), 0.55)
        end
        if Library.TopDivider then
            local tdGrad = Library.TopDivider:FindFirstChildOfClass("UIGradient")
            if tdGrad then
                tdGrad.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, cAccent),
                    ColorSequenceKeypoint.new(0.24, cAccent:lerp(WHITE, 0.25)),
                    ColorSequenceKeypoint.new(0.55, cLine:lerp(cAccent, 0.35)),
                    ColorSequenceKeypoint.new(1, cLine),
                })
            end
        end
        if Library.TopDividerGlow then Library.TopDividerGlow.BackgroundColor3 = cAccent end
        if Library.JunctionNode then Library.JunctionNode.BackgroundColor3 = cAccent:lerp(WHITE, 0.25) end
        if Library.SidebarDivider then
            local sdGrad = Library.SidebarDivider:FindFirstChildOfClass("UIGradient")
            if sdGrad then
                sdGrad.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, cAccent),
                    ColorSequenceKeypoint.new(0.4, cLine:lerp(cAccent, 0.4)),
                    ColorSequenceKeypoint.new(1, cLine),
                })
            end
        end
        if Library.SidebarDividerGlow then Library.SidebarDividerGlow.BackgroundColor3 = cAccent end
    end
end

Library.Icons = {
    Home = "10723407389",
    User = "10747373176",
    Users = "10747373426",
    Settings = "10734950309",
    Sliders = "10734963400",
    Folder = "10723387563",
    Search = "10734943674",
    Globe = "10723404337",
    Layers = "10723424505",
    Compass = "10709811445",
    MapPin = "10734886004",
    Navigation = "10734906744",
    Swords = "10734975692",
    Sword = "10734975486",
    Crosshair = "10709818534",
    Target = "10734977012",
    Shield = "10734951847",
    Axe = "10709769508",
    Bomb = "10709781460",
    Skull = "10734962068",
    Flame = "10723376114",
    Car = "10709789810",
    Truck = "10747364031",
    Plane = "10734922971",
    Rocket = "10734934585",
    Bike = "10709775894",
    Eye = "10723346959",
    EyeOff = "10723346871",
    Palette = "10734910430",
    Ghost = "10723396107",
    Sun = "10734974297",
    Moon = "10734897102",
    Shirt = "10734952036",
    Heart = "10723406885",
    Activity = "10709752035",
    Crown = "10709818626",
    Award = "10709769406",
    Star = "10734966248",
    Terminal = "10734982144",
    Code = "10709810463",
    Server = "10734949856",
    Wrench = "10747383470",
    Key = "10723416652",
    Lock = "10723434711",
    Bell = "10709775704",
    Gamepad = "10723395215",
    Player = "10747373176",
    Visuals = "10723346959",
    Vehicles = "10709789810",
    Combat = "10734975692",
    House = "10723407389",
    Avatar = "10734952036",
    Teleports = "10734886004",
    Elements = "10723424505",
    Layout = "10734963400"
}

local SystemSettings = {
    themeselector = true,
    custom_accent_color = true,
    custom_accent_color_color = true,
    settings_custom_accent = true,
    settings_custom_accent_color = true,
    island_toggle = true,
    island_style_dropdown = true,
    setting_island_draggable = true,
    watermark_toggle = true,
    keybind_hud_toggle = true,
    mobile_toggle_button = true,
    mobile_toggle_style = true,
    setting_toggle_bar_size = true,
    setting_toggle_bar_platform = true,
    window_scale_slider = true,
    font_scale_slider = true,
    toggleui = true,
    search_ui_keybind = true,
    language_prompt_seen = true,
    setting_ambience_enabled = true,
    setting_ambience_enabled_custom = true,
    setting_ambience = true,
    setting_ambience_custom = true,
    setting_ambience_opacity = true,
    setting_ambience_opacity_custom = true,
    setting_ambience_hide = true,
    setting_ambience_hide_custom = true,
    universal_autoload_script = true,
    autoload_script_hop = true,
    multi_language_toggle = true,
    language_selector = true,
    custom_cursor_toggle = true,
    custom_cursor_toggle_color = true,
    cursor_style = true,
    cursor_size = true,
    cursor_color = true,
    cursor_color_color = true,
    custom_cursor_url = true,
    window_bg_image_toggle = true,
    window_bg_image_url = true,
    window_bg_transparency = true,
    hud_display_mode = true,
    hud_button_size = true,
    hud_button_rounding = true,
    hud_button_transparency = true,
    hud_button_style = true,
    hud_button_glow = true,
    hud_button_glow_intensity = true,
    hud_show_floating_buttons = true,
    hud_floating_buttons_key = true,
    hud_lock_positions = true,
    hud_save_pinned_buttons = true,
    click_sfx_toggle = true,
    universal_fps_cap = true
}

local SETTINGS_FILE = ROOT_FOLDER .. "/settings.json"
local THEME_FILE = ROOT_FOLDER .. "/theme.txt"
local ACCENT_FILE = ROOT_FOLDER .. "/accent.txt"

Library.ActiveConfig = "None"
Library.DefaultAutoSave = false

ensureFolder(ROOT_FOLDER)
Library.SavedSettings = {}
local hasSavedTheme = false
local hasExplicitThemeFile = isfile(THEME_FILE)
if isfile(SETTINGS_FILE) then
    local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
    if ok and type(decoded) == "table" then
        Library.SavedSettings = decoded
        if decoded.themeselector and Themes[decoded.themeselector] and (hasExplicitThemeFile or decoded.themeselector ~= "Eclipse") then
            Library.Theme = decoded.themeselector
            hasSavedTheme = true
        elseif decoded.themeselector == "Eclipse" and not hasExplicitThemeFile then
            decoded.themeselector = nil
        end
        if decoded.universal_fps_cap ~= nil then
            Library.FPSCap = applyFpsCap(decoded.universal_fps_cap)
            Library.Flags.universal_fps_cap = Library.FPSCap
        end
        if decoded.setting_ambience_opacity ~= nil and (decoded.setting_ambience_opacity_custom == true or tonumber(decoded.setting_ambience_opacity) ~= 50) then
            atmosphereOpacity = math.clamp((tonumber(decoded.setting_ambience_opacity) or 35) / 100, 0.1, 1)
            Library.AtmosphereOpacity = atmosphereOpacity
        elseif decoded.setting_ambience_opacity == 50 and decoded.setting_ambience_opacity_custom ~= true then
            decoded.setting_ambience_opacity = nil
        end
        if decoded.setting_ambience and decoded.setting_ambience_custom ~= true and (decoded.setting_ambience == "Moondiety Astral" or decoded.setting_ambience == "Astral Fog" or decoded.setting_ambience == "None") then
            decoded.setting_ambience = nil
        end
        if decoded.setting_ambience_enabled == false and decoded.setting_ambience_enabled_custom ~= true then
            decoded.setting_ambience_enabled = nil
        end
        if decoded.setting_ambience_hide == false and decoded.setting_ambience_hide_custom ~= true then
            decoded.setting_ambience_hide = nil
        end
        local accTbl = (type(decoded.custom_accent_color) == "table" and decoded.custom_accent_color)
            or ((decoded.custom_accent_color == true or decoded.settings_custom_accent == true) and (type(decoded.custom_accent_color_color) == "table" and decoded.custom_accent_color_color or (type(decoded.settings_custom_accent_color) == "table" and decoded.settings_custom_accent_color)))
        if type(accTbl) == "table" and #accTbl >= 3 then
            Library.CustomAccent = Color3.fromRGB(accTbl[1], accTbl[2], accTbl[3])
            genv.accent = Library.CustomAccent
        end
        if decoded.hud_button_size then
            Library.HudButtonSize = tonumber(decoded.hud_button_size) or 58
        end
        if decoded.hud_button_rounding then
            Library.HudButtonRounding = tonumber(decoded.hud_button_rounding) or 16
        end
        if decoded.hud_button_style then
            Library.HudButtonStyle = decoded.hud_button_style
        end
        if decoded.hud_button_transparency ~= nil then
            Library.HudButtonTransparency = (tonumber(decoded.hud_button_transparency) or 20) / 100
        end
        if decoded.hud_button_glow ~= nil then
            Library.HudGlowEnabled = (decoded.hud_button_glow == true)
        end
        if decoded.hud_button_glow_intensity ~= nil then
            Library.HudGlowIntensity = (tonumber(decoded.hud_button_glow_intensity) or 100) / 100
        end
        if decoded.hud_show_floating_buttons ~= nil then
            Library.FloatingButtonsVisible = (decoded.hud_show_floating_buttons == true)
        end
        if decoded.hud_save_pinned_buttons ~= nil then
            Library.SavePinnedButtons = (decoded.hud_save_pinned_buttons == true)
        end
        if decoded.island_toggle ~= nil and (decoded.island_toggle == true or decoded.island_toggle_custom == true) then
            Library.IslandEnabled = (decoded.island_toggle == true)
        elseif decoded.island_toggle == false and decoded.island_toggle_custom ~= true then
            decoded.island_toggle = nil
        end
        if decoded.island_style_dropdown then
            Library.IslandStyle = decoded.island_style_dropdown
        end
        if decoded.setting_island_draggable ~= nil and (decoded.setting_island_draggable == true or decoded.setting_island_draggable_custom == true) then
            Library.IslandDraggable = (decoded.setting_island_draggable == true)
        elseif decoded.setting_island_draggable == false and decoded.setting_island_draggable_custom ~= true then
            decoded.setting_island_draggable = nil
        end
        if decoded.watermark_toggle ~= nil and (decoded.watermark_toggle == true or decoded.watermark_toggle_custom == true) then
            Library.WatermarkEnabled = (decoded.watermark_toggle == true)
        elseif decoded.watermark_toggle == false and decoded.watermark_toggle_custom ~= true then
            decoded.watermark_toggle = nil
        end
        if decoded.mobile_toggle_button ~= nil and (decoded.mobile_toggle_button == true or decoded.mobile_toggle_button_custom == true) then
            Library.ToggleBarEnabled = (decoded.mobile_toggle_button == true)
        elseif decoded.mobile_toggle_button == false and decoded.mobile_toggle_button_custom ~= true then
            decoded.mobile_toggle_button = nil
        end
        if decoded.mobile_toggle_style then
            Library.ToggleBarStyle = decoded.mobile_toggle_style
        end
        if decoded.setting_toggle_bar_size then
            Library.ToggleBarSize = tonumber(decoded.setting_toggle_bar_size) or 40
        end
        if decoded.setting_toggle_bar_platform then
            Library.ToggleBarPlatform = decoded.setting_toggle_bar_platform
        end
        if decoded.window_scale_slider ~= nil then
            Library.UIScale = math.clamp((tonumber(decoded.window_scale_slider) or 100) / 100, 0.4, 1.4)
        end
        if decoded.font_scale_slider ~= nil then
            Library.FontScale = math.clamp((tonumber(decoded.font_scale_slider) or 100) / 100, 0.75, 1.3)
        end
        if decoded.keybind_hud_toggle == false and decoded.keybind_hud_toggle_custom ~= true and not IsMobile then
            decoded.keybind_hud_toggle = nil
        end
    end
end
if not hasSavedTheme then
    if isfile(THEME_FILE) then
        local ok, themeName = pcall(readfile, THEME_FILE)
        if ok and themeName then
            themeName = themeName:match("^%s*(.-)%s*$")
        end
        if ok and themeName and Themes[themeName] then
            Library.Theme = themeName
        else
            Library.Theme = "Crimson"
        end
    else
        Library.Theme = "Crimson"
    end
end
if Library.SavedSettings.universal_fps_cap == nil then
    Library.FPSCap = applyFpsCap(getDefaultFpsCap())
    Library.Flags.universal_fps_cap = Library.FPSCap
end
if not Library.CustomAccent and isfile(ACCENT_FILE) then
    local ok, rawAcc = pcall(readfile, ACCENT_FILE)
    if ok and type(rawAcc) == "string" and #rawAcc >= 5 then
        local r, g, b = rawAcc:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
        if r and g and b then
            Library.CustomAccent = Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b))
        elseif #rawAcc >= 6 then
            Library.CustomAccent = hexToColor(rawAcc:match("^%s*(.-)%s*$"), nil)
        end
    end
end
ApplyTheme(Library.Theme, Library.CustomAccent)

function Library:SetTheme(name)
    local isCustom = false
    if Library.Objects and Library.Objects.settings_custom_accent and Library.Objects.settings_custom_accent.GetValue then
        isCustom = Library.Objects.settings_custom_accent:GetValue() == true
    elseif Library.Objects and Library.Objects.custom_accent_color and Library.Objects.custom_accent_color.GetValue then
        isCustom = Library.Objects.custom_accent_color:GetValue() == true
    elseif self.Flags and (self.Flags.custom_accent_color == true or self.Flags.settings_custom_accent == true) then
        isCustom = true
    end
    local accent = isCustom and Library.CustomAccent or nil
    ApplyTheme(name, accent)
    ensureFolder(ROOT_FOLDER)
    pcall(writefile, THEME_FILE, name)
    self:SaveSettings()
end

function Library:SetCustomAccent(color)
    Library.CustomAccent = color
    ApplyTheme(Library.Theme, color)
    ensureFolder(ROOT_FOLDER)
    if color then
        pcall(writefile, ACCENT_FILE, colorToHex(color))
    else
        if isfile(ACCENT_FILE) then pcall(delfile, ACCENT_FILE) end
    end
    self:SaveSettings()
end

Library.SFXEnabled = false
function Library:SetSFXEnabled(val)
    self.SFXEnabled = val == true
    self.Flags.click_sfx_toggle = self.SFXEnabled
    self:SaveSettings()
end

function Library:SetFPSCap(val)
    local cap = applyFpsCap(val)
    self.FPSCap = cap
    self.Flags.universal_fps_cap = cap
    self:SaveSettings()
end

function Library:RegisterObject(flag, object)
    if flag then
        self.Objects[flag] = object
    end
end

function Library:RegisterKeybind(flag, name, key, getState, onToggle, callback, isButton, opts)
    local existing = self.Keybinds[flag]
    local o = type(opts) == "table" and opts or {}
    local keyStr = key or (existing and existing.key) or "None"
    local isMenuToggle = (flag == "toggleui") or (string.lower(tostring(name)):find("toggle ui") ~= nil) or (string.lower(tostring(name)):find("open / close menu") ~= nil)
    self.Keybinds[flag] = {
        flag = flag,
        name = name or flag,
        key = keyStr,
        getState = getState or (existing and existing.getState) or function() return nil end,
        toggle = onToggle or (existing and existing.toggle),
        callback = callback or onToggle or (existing and existing.callback),
        isButton = (isButton == true) or (existing and existing.isButton == true) or false,
        pinned = (o.pinned ~= nil) and (o.pinned == true) or (existing and existing.pinned == true) or false,
        managedInput = (o.managedInput ~= nil) and (o.managedInput == true) or (o.pinned == nil and existing and existing.managedInput == true) or false,
        hasExplicitKey = (o.hasExplicitKey ~= nil) and (o.hasExplicitKey == true) or (existing and existing.hasExplicitKey == true) or ((not o.pinned) and keyStr ~= "None" and keyStr ~= ""),
        order = isMenuToggle and 0 or ((existing and existing.order) or tick()),
    }
    if self.UpdateKeybindList then
        self:UpdateKeybindList()
    end
end

function Library:UpdateKeybind(flag, key)
    local kb = self.Keybinds[flag]
    if kb then
        kb.key = key or "None"
        if not kb.managedInput and kb.key ~= "None" and kb.key ~= "" then
            kb.hasExplicitKey = true
        end
        if self.UpdateKeybindList then
            self:UpdateKeybindList()
        end
    end
    if self.UpdateMenuKeyHint and (flag == "toggleui" or flag == nil) then
        pcall(self.UpdateMenuKeyHint)
    end
end

function Library:SetKeybindPinned(flag, pinned, info)
    if not flag then return end
    local kb = self.Keybinds[flag]
    if not kb and pinned and info then
        self:RegisterKeybind(flag, info.name, info.key or "None", info.getState, info.toggle, info.callback, info.isButton, {
            pinned = true,
            managedInput = info.managedInput ~= false,
            hasExplicitKey = false,
        })
        return
    end
    if kb then
        kb.pinned = (pinned == true)
        if info and info.key and (not kb.key or kb.key == "None") then
            kb.key = info.key
        end
        if self.UpdateKeybindList then
            self:UpdateKeybindList()
        end
    end
end

function Library:GetConfigFolder()
    local id = tostring(game.GameId ~= 0 and game.GameId or game.PlaceId)
    return ROOT_FOLDER .. "/Configs/" .. id
end

function Library:SetActiveConfig(name)
    self.ActiveConfig = name or "None"
    self.Flags.savedconfigs = self.ActiveConfig
    local obj = self.Objects.savedconfigs
    if obj then
        if obj.SetValue then
            pcall(function() obj:SetValue(self.ActiveConfig, true) end)
        else
            obj.selectedOption = self.ActiveConfig
            if obj.setText then obj:setText() end
            if obj.update then obj:update() end
        end
    end
    local inObj = self.Objects.configname_input
    if inObj and inObj.SetValue and name and name ~= "None" then
        pcall(function() inObj:SetValue(name) end)
    end
end

function Library:SaveSettings()
    if self.Unloading or Library.Unloading then return false end
    local data = {}
    if type(self.SavedSettings) == "table" then
        for k, v in pairs(self.SavedSettings) do
            data[k] = v
        end
    end
    for flag, obj in pairs(self.Objects) do
        if SystemSettings[flag] and obj.GetValue then
            local ok, val = pcall(function() return obj:GetValue() end)
            if ok and val ~= nil then
                data[flag] = val
            end
        end
    end
    for flag, _ in pairs(SystemSettings) do
        if data[flag] == nil and self.Flags[flag] ~= nil then
            data[flag] = self.Flags[flag]
        end
    end
    self.SavedSettings = data
    ensureFolder(ROOT_FOLDER)
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if ok then
        pcall(writefile, SETTINGS_FILE, encoded)
    end
    return ok
end

function Library:LoadSettings()
    if not isfile(SETTINGS_FILE) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
    if not ok or type(data) ~= "table" then return false end
    local isMobileUser = self.IsMobile or IsMobile
    if data.setting_ambience == "None" and data.setting_ambience_custom ~= true then data.setting_ambience = nil end
    if data.setting_ambience_enabled == false and data.setting_ambience_enabled_custom ~= true then data.setting_ambience_enabled = nil end
    if data.setting_ambience_hide == false and data.setting_ambience_hide_custom ~= true then data.setting_ambience_hide = nil end
    if data.watermark_toggle == false and data.watermark_toggle_custom ~= true then data.watermark_toggle = nil end
    if data.island_toggle == false and data.island_toggle_custom ~= true then data.island_toggle = nil end
    if data.setting_island_draggable == false and data.setting_island_draggable_custom ~= true then data.setting_island_draggable = nil end
    if data.mobile_toggle_button == false and data.mobile_toggle_button_custom ~= true then data.mobile_toggle_button = nil end
    if data.keybind_hud_toggle == false and data.keybind_hud_toggle_custom ~= true and not isMobileUser then data.keybind_hud_toggle = nil end
    self.SavedSettings = data
    for flag, value in pairs(data) do
        if SystemSettings[flag] then
            self.Flags[flag] = value
            local obj = self.Objects[flag]
            if obj and obj.SetValue then
                pcall(function() obj:SetValue(value, true) end)
            end
        end
    end
    local hasExplicitThemeFile = isfile(THEME_FILE)
    if data.themeselector and Themes[data.themeselector] and (hasExplicitThemeFile or data.themeselector ~= "Eclipse") then
        self.Theme = data.themeselector
    end
    local accTbl = (type(data.custom_accent_color) == "table" and data.custom_accent_color)
        or ((data.custom_accent_color == true or data.settings_custom_accent == true) and (type(data.custom_accent_color_color) == "table" and data.custom_accent_color_color or (type(data.settings_custom_accent_color) == "table" and data.settings_custom_accent_color)))
    if type(accTbl) == "table" and #accTbl >= 3 then
        self.CustomAccent = Color3.fromRGB(accTbl[1], accTbl[2], accTbl[3])
    elseif data.custom_accent_color == false or data.settings_custom_accent == false then
        self.CustomAccent = nil
    end
    ApplyTheme(self.Theme or "Crimson", self.CustomAccent)
    if data.universal_fps_cap ~= nil then
        self.FPSCap = applyFpsCap(data.universal_fps_cap)
    end
    local needAtmoRebuild = false
    if data.setting_ambience_enabled ~= nil then
        atmosphereEnabled = (data.setting_ambience_enabled ~= false)
        self.AtmosphereEnabled = atmosphereEnabled
    end
    if data.setting_ambience_hide ~= nil then
        atmosphereVisibleWithUI = (data.setting_ambience_hide ~= false)
        self.AtmosphereVisibleWithUI = atmosphereVisibleWithUI
    end
    if data.setting_ambience_opacity ~= nil and (data.setting_ambience_opacity_custom == true or tonumber(data.setting_ambience_opacity) ~= 50) then
        local targetOp = math.clamp((tonumber(data.setting_ambience_opacity) or 35) / 100, 0.1, 1)
        if math.abs(targetOp - atmosphereOpacity) > 0.005 then
            atmosphereOpacity = targetOp
            self.AtmosphereOpacity = targetOp
            needAtmoRebuild = true
        end
    end
    if data.setting_ambience and (data.setting_ambience_custom == true or (data.setting_ambience ~= "Moondiety Astral" and data.setting_ambience ~= "Astral Fog" and data.setting_ambience ~= "None")) then
        if data.setting_ambience ~= currentAtmosphere then
            applyAtmosphere(data.setting_ambience)
            needAtmoRebuild = false
        end
    end
    if needAtmoRebuild and currentAtmosphere ~= "None" then
        applyAtmosphere(currentAtmosphere)
    end
    if self.AtmosphereHolder then
        self.AtmosphereHolder.Visible = atmosphereEnabled and (currentAtmosphere ~= "None") and ((not atmosphereVisibleWithUI) or (not self.hidden))
    end
    if data.multi_language_toggle == true then
        self:SetMultiLanguage(true, data.language_selector or "Auto (Roblox)", true)
    end
    if data.custom_cursor_toggle == true then
        local curCol = (type(data.custom_cursor_toggle_color) == "table" and #data.custom_cursor_toggle_color >= 3)
            and Color3.fromRGB(data.custom_cursor_toggle_color[1], data.custom_cursor_toggle_color[2], data.custom_cursor_toggle_color[3])
            or Color3.fromRGB(255, 255, 255)
        self:SetCustomCursor(true, data.cursor_style or "Sleek Pointer", data.cursor_size or 20, curCol, data.custom_cursor_url)
    end
    if data.window_bg_image_toggle == true then
        self:SetWindowBg(true, data.window_bg_image_url, (tonumber(data.window_bg_transparency) or 30) / 100)
    end
    if data.hud_lock_positions ~= nil then
        self.HudPositionsLocked = (data.hud_lock_positions == true)
    end
    if data.hud_save_pinned_buttons ~= nil then
        self.SavePinnedButtons = (data.hud_save_pinned_buttons == true)
    end
    if data.click_sfx_toggle ~= nil then
        self.SFXEnabled = data.click_sfx_toggle == true
    end
    if data.island_toggle ~= nil then
        self:SetIslandVisible(data.island_toggle == true)
    end
    if data.island_style_dropdown then
        self:SetIslandStyle(data.island_style_dropdown)
    end
    if data.setting_island_draggable ~= nil then
        self:SetIslandDraggable(data.setting_island_draggable == true)
    end
    if data.watermark_toggle ~= nil then
        self:SetWatermarkVisible(data.watermark_toggle == true)
    end
    if data.mobile_toggle_button ~= nil then
        self:SetToggleBarVisible(data.mobile_toggle_button == true)
    end
    if data.mobile_toggle_style then
        self:SetToggleBarStyle(data.mobile_toggle_style)
    end
    if data.setting_toggle_bar_size then
        self:SetToggleBarSize(data.setting_toggle_bar_size)
    end
    if data.setting_toggle_bar_platform then
        self:SetToggleBarPlatform(data.setting_toggle_bar_platform)
    end
    if data.window_scale_slider ~= nil then
        self:SetScale(math.clamp((tonumber(data.window_scale_slider) or 100) / 100, 0.4, 1.4))
    end
    if data.font_scale_slider ~= nil then
        self:SetFontScale(math.clamp((tonumber(data.font_scale_slider) or 100) / 100, 0.75, 1.3))
    end
    if data.hud_button_size then
        self:SetHudButtonSize(data.hud_button_size)
    end
    if data.hud_button_rounding then
        self:SetHudButtonRounding(data.hud_button_rounding)
    end
    if data.hud_button_style then
        self:SetHudButtonStyle(data.hud_button_style)
    end
    if data.hud_button_transparency ~= nil then
        self:SetHudButtonTransparency(data.hud_button_transparency / 100)
    end
    if data.hud_button_glow ~= nil then
        self:SetHudGlowEnabled(data.hud_button_glow)
    end
    if data.hud_button_glow_intensity ~= nil then
        self:SetHudGlowIntensity(data.hud_button_glow_intensity / 100)
    end
    local isMobileUser = self.IsMobile or IsMobile
    local savedMode = data.hud_display_mode
    local savedKeybinds = data.keybind_hud_toggle
    local savedFloating = data.hud_show_floating_buttons
    if isMobileUser and savedMode == "Both" and savedKeybinds ~= true then
        if savedFloating == true then
            savedMode = "Floating Buttons Only"
        else
            savedMode = "None"
        end
    end
    if savedMode ~= nil then
        self.HudMode = savedMode
        if self.Objects and self.Objects["hud_display_mode"] and self.Objects["hud_display_mode"].SetValue then
            if self.Objects["hud_display_mode"]:GetValue() ~= savedMode then
                self.Objects["hud_display_mode"]:SetValue(savedMode, true)
            end
        end
    end
    if savedKeybinds ~= nil then
        self:SetKeybindListVisible(savedKeybinds)
    elseif isMobileUser then
        self:SetKeybindListVisible(false)
    end
    if savedFloating ~= nil then
        self:SetFloatingButtonsVisible(savedFloating)
    else
        self:UpdateHudVisibility()
    end
    return true
end

function Library:RefreshConfigs()
    local list = self:ListConfigs()
    local opts = {"None"}
    for _, item in ipairs(list) do
        if item ~= "None" then table.insert(opts, item) end
    end
    local obj = self.Objects.savedconfigs
    if obj and obj.UpdateOptions then
        pcall(function()
            obj:UpdateOptions(opts)
            obj.selectedOption = self.ActiveConfig or "None"
            if obj.setText then obj:setText() end
            if obj.update then obj:update() end
        end)
    end
end

Library.CustomTranslations = {}
Library.TranslationCache = {}

local loadedTranslationLangs = {}
local function loadTranslationCache(lang)
    if not lang or loadedTranslationLangs[lang] then return end
    loadedTranslationLangs[lang] = true
    Library.TranslationCache[lang] = Library.TranslationCache[lang] or {}
    local filePath = ROOT_FOLDER .. "/Cache/Translations/" .. tostring(lang) .. ".json"
    if isfile and isfile(filePath) and readfile then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(filePath)) end)
        if ok and type(data) == "table" then
            for k, v in pairs(data) do
                if type(k) == "string" and type(v) == "string" then
                    Library.TranslationCache[lang][k] = v
                end
            end
        end
    end
end

local saveTranslationPending = {}
local function saveTranslationCache(lang)
    if not lang or saveTranslationPending[lang] then return end
    saveTranslationPending[lang] = true
    task.delay(1, function()
        saveTranslationPending[lang] = false
        pcall(function()
            local folder = ROOT_FOLDER .. "/Cache/Translations"
            ensureFolder(folder)
            local filePath = folder .. "/" .. tostring(lang) .. ".json"
            if writefile and Library.TranslationCache[lang] then
                writefile(filePath, HttpService:JSONEncode(Library.TranslationCache[lang]))
            end
        end)
    end)
end

function Library:RegisterTranslations(lang, dict)
    if type(lang) == "table" and not dict then
        for l, d in pairs(lang) do
            self.CustomTranslations[l] = self.CustomTranslations[l] or {}
            for k, v in pairs(d) do
                self.CustomTranslations[l][k] = v
            end
        end
        return
    end
    if type(lang) == "string" and type(dict) == "table" then
        self.CustomTranslations[lang] = self.CustomTranslations[lang] or {}
        for k, v in pairs(dict) do
            self.CustomTranslations[lang][k] = v
        end
    end
end

local LocalizationService = game:GetService("LocalizationService")
local cachedTranslators = {}

local localeMap = {
    Arabic = {loc = "ar-ae", code = "ar"},
    Chinese = {loc = "zh-cn", code = "zh-CN"},
    ["Chinese (Traditional)"] = {loc = "zh-tw", code = "zh-TW"},
    Dutch = {loc = "nl-nl", code = "nl"},
    Filipino = {loc = "fil-ph", code = "tl"},
    French = {loc = "fr-fr", code = "fr"},
    German = {loc = "de-de", code = "de"},
    Hindi = {loc = "hi-in", code = "hi"},
    Indonesian = {loc = "id-id", code = "id"},
    Italian = {loc = "it-it", code = "it"},
    Japanese = {loc = "ja-jp", code = "ja"},
    Korean = {loc = "ko-kr", code = "ko"},
    Polish = {loc = "pl-pl", code = "pl"},
    Portuguese = {loc = "pt-br", code = "pt"},
    Russian = {loc = "ru-ru", code = "ru"},
    Spanish = {loc = "es-es", code = "es"},
    Thai = {loc = "th-th", code = "th"},
    Turkish = {loc = "tr-tr", code = "tr"},
    Vietnamese = {loc = "vi-vn", code = "vi"},
}

Library.LanguageNativeNames = {
    ["Auto (Roblox)"] = "Auto (Roblox)",
    English = "English",
    Arabic = "العربية",
    Chinese = "简体中文",
    ["Chinese (Traditional)"] = "繁體中文",
    Dutch = "Nederlands",
    Filipino = "Filipino",
    French = "Français",
    German = "Deutsch",
    Hindi = "हिन्दी",
    Indonesian = "Bahasa Indonesia",
    Italian = "Italiano",
    Japanese = "日本語",
    Korean = "한국어",
    Polish = "Polski",
    Portuguese = "Português",
    Russian = "Русский",
    Spanish = "Español",
    Thai = "ภาษาไทย",
    Turkish = "Türkçe",
    Vietnamese = "Tiếng Việt",
}

local nativeToCanonical = {}
for k, v in pairs(Library.LanguageNativeNames) do
    nativeToCanonical[v] = k
end

Library.SupportedLanguages = {
    "Auto (Roblox)", "English", "Arabic", "Chinese", "Chinese (Traditional)",
    "Dutch", "Filipino", "French", "German", "Hindi", "Indonesian",
    "Italian", "Japanese", "Korean", "Polish", "Portuguese",
    "Russian", "Spanish", "Thai", "Turkish", "Vietnamese",
}

local popupTranslations = {
    Spanish = {
        tag = "IDIOMA",
        title = "¿Usar Español?",
        msg = "¿Quieres traducir este menú a Español? El idioma normal es Inglés. Puedes cambiarlo en Ajustes.",
        yes = "Sí, traducir",
        no = "Seguir en Inglés",
    },
    Portuguese = {
        tag = "IDIOMA",
        title = "Usar Português?",
        msg = "Quer traduzir este menu para Português? O idioma padrão é Inglês. Você pode mudar isso nas Configurações.",
        yes = "Sim, traduzir",
        no = "Ficar em Inglês",
    },
    Russian = {
        tag = "ЯЗЫК",
        title = "Включить Русский?",
        msg = "Перевести это меню на Русский? Язык по умолчанию Английский. Изменить можно в Настройках.",
        yes = "Да, перевести",
        no = "Оставить Английский",
    },
    Turkish = {
        tag = "DİL",
        title = "Türkçe kullanılsın mı?",
        msg = "Bu menü Türkçe diline çevrilsin mi? Varsayılan dil İngilizcedir. Ayarlardan istediğin zaman değiştirebilirsin.",
        yes = "Evet, çevir",
        no = "İngilizce kalsın",
    },
    Vietnamese = {
        tag = "NGÔN NGỮ",
        title = "Dùng Tiếng Việt?",
        msg = "Bạn có muốn dịch menu này sang Tiếng Việt không? Mặc định là Tiếng Anh. Bạn có thể đổi lại trong Cài đặt.",
        yes = "Có, dịch ngay",
        no = "Giữ Tiếng Anh",
    },
    Indonesian = {
        tag = "BAHASA",
        title = "Pakai Bahasa Indonesia?",
        msg = "Mau terjemahkan menu ini ke Bahasa Indonesia? Bahasa bawaannya Inggris. Kamu bisa ubah kapan saja di Pengaturan.",
        yes = "Ya, terjemahkan",
        no = "Tetap Inggris",
    },
    German = {
        tag = "SPRACHE",
        title = "Deutsch nutzen?",
        msg = "Möchtest du dieses Menü auf Deutsch übersetzen? Standard ist Englisch. Du kannst das jederzeit in den Einstellungen ändern.",
        yes = "Ja, übersetzen",
        no = "Auf Englisch bleiben",
    },
    French = {
        tag = "LANGUE",
        title = "Utiliser le Français ?",
        msg = "Veux-tu traduire ce menu en Français ? La langue par défaut est l'Anglais. Tu peux changer cela dans les Paramètres.",
        yes = "Oui, traduire",
        no = "Garder l'Anglais",
    },
    Japanese = {
        tag = "言語",
        title = "日本語にしますか？",
        msg = "このメニューを日本語に翻訳しますか？標準は英語です。設定からいつでも変更できます。",
        yes = "はい、翻訳する",
        no = "英語のままにする",
    },
    Korean = {
        tag = "언어",
        title = "한국어로 바꿀까요?",
        msg = "이 메뉴를 한국어로 번역할까요? 기본 언어는 영어입니다. 설정에서 언제든 바꿀 수 있어요.",
        yes = "네, 번역하기",
        no = "영어 유지",
    },
    Chinese = {
        tag = "语言",
        title = "使用简体中文？",
        msg = "要将此菜单翻译为简体中文吗？默认语言为英语。你可以随时在设置中更改。",
        yes = "是，立即翻译",
        no = "保持英语",
    },
    ["Chinese (Traditional)"] = {
        tag = "語言",
        title = "使用繁體中文？",
        msg = "要將此選單翻譯為繁體中文嗎？預設語言為英語。你可以隨時在設定中更改。",
        yes = "是，立即翻譯",
        no = "保持英語",
    },
    Arabic = {
        tag = "اللغة",
        title = "استخدام العربية؟",
        msg = "هل تريد ترجمة هذه القائمة إلى العربية؟ اللغة الافتراضية هي الإنجليزية. يمكنك تغيير ذلك في الإعدادات.",
        yes = "نعم، ترجم",
        no = "البقاء بالإنجليزية",
    },
    Thai = {
        tag = "ภาษา",
        title = "ใช้ภาษาไทยไหม?",
        msg = "ต้องการแปลเมนูนี้เป็นภาษาไทยไหม? ภาษาเริ่มต้นคือภาษาอังกฤษ เปลี่ยนได้ตลอดในตั้งค่า",
        yes = "ใช่ แปลเลย",
        no = "ใช้ภาษาอังกฤษ",
    },
    Polish = {
        tag = "JĘZYK",
        title = "Użyć Polskiego?",
        msg = "Czy chcesz przetłumaczyć to menu na Polski? Domyślny język to Angielski. Możesz to zmienić w Ustawieniach.",
        yes = "Tak, przetłumacz",
        no = "Zostań przy Angielskim",
    },
    Italian = {
        tag = "LINGUA",
        title = "Usare Italiano?",
        msg = "Vuoi tradurre questo menu in Italiano? La lingua predefinita è Inglese. Puoi cambiarla nelle Impostazioni.",
        yes = "Sì, traduci",
        no = "Resta in Inglese",
    },
    Hindi = {
        tag = "भाषा",
        title = "हिन्दी में बदलें?",
        msg = "क्या आप इस मेनू को हिन्दी में अनुवाद करना चाहते हैं? डिफ़ॉल्ट भाषा अंग्रेज़ी है। आप इसे सेटिंग्स में कभी भी बदल सकते हैं।",
        yes = "हाँ, अनुवाद करें",
        no = "अंग्रेज़ी रखें",
    },
    Filipino = {
        tag = "WIKA",
        title = "Gamitin ang Filipino?",
        msg = "Gusto mo bang isalin ang menu na ito sa Filipino? Ang default ay English. Pwede mo itong palitan sa Settings.",
        yes = "Oo, isalin",
        no = "Manatili sa English",
    },
    Dutch = {
        tag = "TAAL",
        title = "Nederlands gebruiken?",
        msg = "Wil je dit menu naar het Nederlands vertalen? Standaard is Engels. Je kunt dit altijd aanpassen in Instellingen.",
        yes = "Ja, vertaal",
        no = "Engels houden",
    },
}

do
    local robloxLocaleAliases = {
        en = "English",
        es = "Spanish",
        pt = "Portuguese",
        ru = "Russian",
        tr = "Turkish",
        vi = "Vietnamese",
        id = "Indonesian",
        de = "German",
        fr = "French",
        ja = "Japanese",
        ko = "Korean",
        ["zh-tw"] = "Chinese (Traditional)",
        ["zh-hk"] = "Chinese (Traditional)",
        ["zh-hant"] = "Chinese (Traditional)",
        zh = "Chinese",
        ar = "Arabic",
        th = "Thai",
        pl = "Polish",
        it = "Italian",
        hi = "Hindi",
        fil = "Filipino",
        tl = "Filipino",
        nl = "Dutch",
    }

    local function readRawLocale()
        local raw = ""
        pcall(function()
            raw = tostring(LocalizationService.RobloxLocaleId or ""):lower():gsub("_", "-")
        end)
        return raw
    end

    function Library:GetRobloxRawLocale()
        return readRawLocale()
    end

    function Library:GetRobloxLanguage()
        local raw = readRawLocale()
        if raw == "" then
            return "English"
        end
        if robloxLocaleAliases[raw] then
            return robloxLocaleAliases[raw]
        end
        local prefix = raw:match("^([a-z]+)")
        if prefix and robloxLocaleAliases[prefix] then
            return robloxLocaleAliases[prefix]
        end
        if prefix and prefix ~= "en" then
            localeMap[raw] = localeMap[raw] or {loc = raw, code = prefix}
            return raw
        end
        return "English"
    end
end

function Library:ResolveLanguage(targetLang)
    local lang = targetLang or Library.Flags.language_selector or "Auto (Roblox)"
    lang = nativeToCanonical[lang] or lang
    if lang == "Auto (Roblox)" or lang == "Auto" then
        return Library:GetRobloxLanguage()
    end
    if not localeMap[lang] and type(lang) == "string" and lang ~= "English" then
        local lower = lang:lower():gsub("_", "-")
        local prefix = lower:match("^([a-z]+)")
        if prefix and prefix ~= "en" and #prefix >= 2 and #prefix <= 3 then
            localeMap[lang] = {loc = lower, code = prefix}
        end
    end
    return lang
end

local hasHttpGet = false
pcall(function()
    hasHttpGet = type(game.HttpGet) == "function"
end)

local function parseGoogleTranslatePayload(body)
    if type(body) ~= "string" or body == "" then return nil end
    local dok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not dok or type(data) ~= "table" or type(data[1]) ~= "table" then return nil end
    local parts = {}
    for _, seg in ipairs(data[1]) do
        if type(seg) == "table" and type(seg[1]) == "string" then
            table.insert(parts, seg[1])
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, "")
end

local function maskBrandWords(str)
    if type(str) ~= "string" then return str, false end
    local had = false
    local out = str:gsub("[Mm][Oo][Oo][Nn][Dd][Ii][Ee][Tt][Yy]", function()
        had = true
        return "MND00"
    end)
    return out, had
end

local function unmaskBrandWords(str, had)
    if type(str) ~= "string" or not had then return str end
    return (str:gsub("MND00", "Moondiety"):gsub("mnd00", "Moondiety"))
end

local function fetchOnlineTranslation(text, targetCode)
    local masked, hadBrand = maskBrandWords(text)
    local req = (syn and syn.request) or (http and http.request) or request
    local url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=" .. targetCode .. "&dt=t&q=" .. HttpService:UrlEncode(masked)
    local rawOut = nil
    if req then
        local ok, res = pcall(function() return req({Url = url, Method = "GET"}) end)
        if ok and res and (res.StatusCode == 200 or res.Status == 200) then
            rawOut = parseGoogleTranslatePayload(res.Body)
        end
    elseif hasHttpGet then
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok and body and body ~= "" then
            rawOut = parseGoogleTranslatePayload(body)
        end
    end
    if rawOut and rawOut ~= "" then
        return unmaskBrandWords(rawOut, hadBrand)
    end
    return nil
end

local function fetchBatchOnlineTranslation(texts, targetCode)
    if type(texts) ~= "table" or #texts == 0 then return {} end
    if #texts == 1 then
        local single = fetchOnlineTranslation(texts[1], targetCode)
        return single and {[1] = single} or {}
    end
    local maskedList = {}
    local brandFlags = {}
    for i, s in ipairs(texts) do
        local m, had = maskBrandWords(s)
        maskedList[i] = m
        brandFlags[i] = had
    end
    local joined = table.concat(maskedList, "\n")
    local rawJoined = nil
    local req = (syn and syn.request) or (http and http.request) or request
    local url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=" .. targetCode .. "&dt=t&q=" .. HttpService:UrlEncode(joined)
    if req then
        local ok, res = pcall(function() return req({Url = url, Method = "GET"}) end)
        if ok and res and (res.StatusCode == 200 or res.Status == 200) then
            rawJoined = parseGoogleTranslatePayload(res.Body)
        end
    elseif hasHttpGet then
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok and body and body ~= "" then
            rawJoined = parseGoogleTranslatePayload(body)
        end
    end
    if rawJoined and rawJoined ~= "" then
        local splitOut = {}
        local pos = 1
        while true do
            local nl = rawJoined:find("\n", pos, true)
            if nl then
                table.insert(splitOut, rawJoined:sub(pos, nl - 1))
                pos = nl + 1
            else
                table.insert(splitOut, rawJoined:sub(pos))
                break
            end
        end
        if #splitOut == #texts then
            local results = {}
            for i = 1, #texts do
                results[i] = unmaskBrandWords(splitOut[i], brandFlags[i])
            end
            return results
        end
    end
    local fallback = {}
    for i, s in ipairs(texts) do
        local res = fetchOnlineTranslation(s, targetCode)
        if res and res ~= "" then
            fallback[i] = res
        end
    end
    return fallback
end

function Library:TranslateText(text, targetLang, skipOnline)
    if not text or type(text) ~= "string" or text == "" then return text end
    targetLang = Library:ResolveLanguage(targetLang or Library.Flags.language_selector)
    if targetLang == "English" then return text end

    local meta = localeMap[targetLang]
    if not meta then return text end

    loadTranslationCache(targetLang)

    Library.TranslationCache[targetLang] = Library.TranslationCache[targetLang] or {}
    if Library.TranslationCache[targetLang][text] then
        return Library.TranslationCache[targetLang][text]
    end

    if Library.CustomTranslations[targetLang] and Library.CustomTranslations[targetLang][text] then
        local res = Library.CustomTranslations[targetLang][text]
        Library.TranslationCache[targetLang][text] = res
        saveTranslationCache(targetLang)
        return res
    end

    if text:sub(1, 3) == "== " and text:sub(-3) == " ==" then
        local inner = text:sub(4, -4)
        local transInner = Library:TranslateText(inner, targetLang, skipOnline)
        local res = "== " .. string.upper(transInner) .. " =="
        if transInner ~= inner then
            Library.TranslationCache[targetLang][text] = res
            saveTranslationCache(targetLang)
        end
        return res
    end

    if not cachedTranslators[meta.loc] then
        if skipOnline then
            task.spawn(function()
                pcall(function()
                    if not cachedTranslators[meta.loc] then
                        cachedTranslators[meta.loc] = LocalizationService:GetTranslatorForLocaleAsync(meta.loc)
                    end
                end)
            end)
        else
            pcall(function()
                cachedTranslators[meta.loc] = LocalizationService:GetTranslatorForLocaleAsync(meta.loc)
            end)
        end
    end
    local trans = cachedTranslators[meta.loc]
    if trans then
        local ok, r = pcall(function() return trans:Translate(game, text) end)
        if ok and r and r ~= "" and r ~= text then
            Library.TranslationCache[targetLang][text] = r
            saveTranslationCache(targetLang)
            return r
        end
    end

    local csl = CoreGui:FindFirstChild("CoreScriptLocalization")
    if csl and csl:IsA("LocalizationTable") then
        local ok, coreTrans = pcall(function() return csl:GetTranslator(meta.loc) end)
        if ok and coreTrans then
            local ok2, r2 = pcall(function() return coreTrans:Translate(CoreGui, text) end)
            if ok2 and r2 and r2 ~= "" and r2 ~= text then
                Library.TranslationCache[targetLang][text] = r2
                saveTranslationCache(targetLang)
                return r2
            end
        end
    end

    if skipOnline then
        return text
    end

    local online = fetchOnlineTranslation(text, meta.code)
    if online and online ~= "" then
        Library.TranslationCache[targetLang][text] = online
        saveTranslationCache(targetLang)
        return online
    end

    return text
end

local translateRefreshQueued = false
function Library:ScheduleTranslateRefresh()
    if not Library.MultiLanguageEnabled or translateRefreshQueued then return end
    translateRefreshQueued = true
    task.delay(0.08, function()
        translateRefreshQueued = false
        if Library.MultiLanguageEnabled then
            Library:SetMultiLanguage(true, Library.Flags.language_selector or "Auto (Roblox)", true)
        end
    end)
end

function Library:SetMultiLanguage(enabled, targetLang, silent)
    targetLang = Library:ResolveLanguage(targetLang or Library.Flags.language_selector or "Auto (Roblox)")
    Library.MultiLanguageEnabled = (enabled == true)
    Library.CurrentLanguage = targetLang
    if Library.UpdateHeaderLangVisual then
        pcall(Library.UpdateHeaderLangVisual)
    end
    local containers = {}
    if Library.core then table.insert(containers, Library.core) end
    if Library.HudGui then table.insert(containers, Library.HudGui) end
    if not isDualWindow and genv.CloseUi and genv.CloseUi ~= Library.core then table.insert(containers, genv.CloseUi) end

    local meta = localeMap[targetLang]
    local pendingMap = {}
    local pendingCount = 0

    local function canTranslate(str)
        if not str or #str < 2 then return false end
        if str:match("^%s*$") then return false end
        if str:match("^%d+%%?$") then return false end
        if str:match("^#%x+$") then return false end
        if str:match("^MouseButton%d+$") then return false end
        if str:match("^%d+%.?%d*[km]?%s") then return false end
        return true
    end

    if Library.MultiLanguageEnabled and targetLang ~= "English" then
        loadTranslationCache(targetLang)
    end

    for _, root in ipairs(containers) do
        for _, elem in ipairs(root:GetDescendants()) do
            if elem:IsA("TextLabel") or elem:IsA("TextButton") then
                if not elem:GetAttribute("SkipTranslate") then
                    local src = elem:GetAttribute("SourceText")
                    if not src then
                        src = elem.Text
                        if src and src ~= "" then
                            elem:SetAttribute("SourceText", src)
                        end
                    end
                    if src and src ~= "" then
                        if Library.MultiLanguageEnabled and targetLang ~= "English" then
                            Library.TranslationCache[targetLang] = Library.TranslationCache[targetLang] or {}
                            if Library.TranslationCache[targetLang][src] then
                                elem.Text = Library.TranslationCache[targetLang][src]
                            else
                                local quick = Library:TranslateText(src, targetLang, true)
                                elem.Text = quick
                                if quick == src and meta and canTranslate(src) and (syn or http or request or hasHttpGet) then
                                    if not pendingMap[src] then
                                        pendingMap[src] = {}
                                        pendingCount = pendingCount + 1
                                    end
                                    table.insert(pendingMap[src], elem)
                                end
                            end
                        else
                            elem.Text = src
                        end
                    end
                end
            end
        end
    end

    if Library.MultiLanguageEnabled and pendingCount > 0 and meta then
        local singleChunks = {}
        local multiLines = {}
        local curChunk = {}
        for textKey in pairs(pendingMap) do
            if textKey:find("\n", 1, true) then
                table.insert(multiLines, textKey)
            else
                table.insert(curChunk, textKey)
                if #curChunk >= 20 then
                    table.insert(singleChunks, curChunk)
                    curChunk = {}
                end
            end
        end
        if #curChunk > 0 then
            table.insert(singleChunks, curChunk)
        end
        for _, mText in ipairs(multiLines) do
            table.insert(singleChunks, {mText})
        end

        local workerCount = math.min(6, #singleChunks)
        local curIdx = 1
        for _ = 1, workerCount do
            task.spawn(function()
                while true do
                    if not Library.MultiLanguageEnabled or Library.CurrentLanguage ~= targetLang then break end
                    local myIdx = curIdx
                    curIdx = curIdx + 1
                    if myIdx > #singleChunks then break end
                    local chunk = singleChunks[myIdx]
                    local batchRes = fetchBatchOnlineTranslation(chunk, meta.code)
                    for i, targetStr in ipairs(chunk) do
                        local online = batchRes[i]
                        if online and online ~= "" then
                            Library.TranslationCache[targetLang][targetStr] = online
                            saveTranslationCache(targetLang)
                            local elList = pendingMap[targetStr]
                            if elList and Library.MultiLanguageEnabled and Library.CurrentLanguage == targetLang then
                                for _, el in ipairs(elList) do
                                    if el and el.Parent then
                                        el.Text = online
                                    end
                                end
                            end
                        end
                    end
                end
            end)
        end
    end

    if Library.Notify and not silent then
        if Library.MultiLanguageEnabled then
            local langLabel = Library.LanguageNativeNames[targetLang] or targetLang
            Library:Notify({
                Title = "Language",
                Content = "Language set to " .. langLabel,
                Duration = 2,
                Type = "Info"
            })
        else
            Library:Notify({
                Title = "Language",
                Content = "Restored original text",
                Duration = 2,
                Type = "Info"
            })
        end
    end
end

local languagePromptChecked = false
function Library:CheckFirstTimeLanguagePrompt()
    if languagePromptChecked then return end
    languagePromptChecked = true
    local saved = Library.SavedSettings or {}
    if saved.language_prompt_seen == true or saved.multi_language_toggle == true or Library.Flags.multi_language_toggle == true then
        return
    end
    local rawLocale = Library.GetRobloxRawLocale and Library:GetRobloxRawLocale() or ""
    if rawLocale == "" or rawLocale == "en" or rawLocale:sub(1, 3) == "en-" then
        return
    end
    local detectedLang = Library:GetRobloxLanguage()
    if not detectedLang or detectedLang == "English" then
        return
    end

    local function showLangPrompt(pack)
        if not pack or not Library.Prompt or Library.Unloading then return end
        if Library.SavedSettings and (Library.SavedSettings.language_prompt_seen == true or Library.SavedSettings.multi_language_toggle == true) then
            return
        end
        Library:Prompt({
            Tag = pack.tag or "LANGUAGE",
            Title = pack.title,
            Message = pack.msg,
            ConfirmText = pack.yes,
            CancelText = pack.no,
            Icon = "rbxassetid://10723404337",
            Danger = false,
            OnConfirm = function()
                Library.Flags.language_prompt_seen = true
                Library.Flags.multi_language_toggle = true
                Library.Flags.language_selector = "Auto (Roblox)"
                Library.SavedSettings = Library.SavedSettings or {}
                Library.SavedSettings.language_prompt_seen = true
                Library.SavedSettings.multi_language_toggle = true
                Library.SavedSettings.language_selector = "Auto (Roblox)"
                local toggleObj = Library.Objects and Library.Objects.multi_language_toggle
                if toggleObj and toggleObj.SetValue then
                    pcall(toggleObj.SetValue, toggleObj, true, true)
                end
                local dropObj = Library.Objects and Library.Objects.language_selector
                if dropObj and dropObj.SetValue then
                    pcall(dropObj.SetValue, dropObj, "Auto (Roblox)", true)
                end
                Library:SetMultiLanguage(true, "Auto (Roblox)", true)
                Library:SaveSettings()
            end,
            OnCancel = function()
                Library.Flags.language_prompt_seen = true
                Library.Flags.multi_language_toggle = false
                Library.SavedSettings = Library.SavedSettings or {}
                Library.SavedSettings.language_prompt_seen = true
                Library.SavedSettings.multi_language_toggle = false
                local toggleObj = Library.Objects and Library.Objects.multi_language_toggle
                if toggleObj and toggleObj.SetValue then
                    pcall(toggleObj.SetValue, toggleObj, false, true)
                end
                Library:SaveSettings()
            end,
        })
    end

    local preset = popupTranslations[detectedLang]
    if preset then
        task.defer(function()
            showLangPrompt(preset)
        end)
        return
    end

    local meta = localeMap[detectedLang]
    if not meta or not (syn or http or request or hasHttpGet) then
        return
    end
    task.spawn(function()
        local tTag = fetchOnlineTranslation("LANGUAGE", meta.code)
        local tTitle = fetchOnlineTranslation("Translate menu?", meta.code)
        local tMsg = fetchOnlineTranslation("Do you want to translate this menu into your language? Default is English. You can change this anytime in Settings.", meta.code)
        local tYes = fetchOnlineTranslation("Yes, translate", meta.code)
        local tNo = fetchOnlineTranslation("Keep English", meta.code)
        if tTitle and tTitle ~= "" and tMsg and tMsg ~= "" and tYes and tYes ~= "" and tNo and tNo ~= "" then
            showLangPrompt({
                tag = (tTag and tTag ~= "") and tTag or "LANGUAGE",
                title = tTitle,
                msg = tMsg,
                yes = tYes,
                no = tNo,
            })
        end
    end)
end


local CursorGui = nil
local CursorDot = nil
local CursorConn = nil

Library.CursorPresets = {
    ["Sleek Pointer"] = { image = "rbxassetid://84070353881242", anchor = Vector2.new(0, 0) },
    ["Classic Pointer"] = { image = "rbxassetid://113428527051320", anchor = Vector2.new(0, 0) },
    ["Click Pointer"] = { image = "rbxassetid://81854854241463", anchor = Vector2.new(0, 0) },
    ["Hand Pointer"] = { image = "rbxassetid://98931495397575", anchor = Vector2.new(0.3, 0.08) },
    ["Navigation"] = { image = "rbxassetid://76549947719521", anchor = Vector2.new(0.15, 0.15) },
    ["Text Cursor"] = { image = "rbxassetid://103697482936876", anchor = Vector2.new(0.5, 0.5) },
    ["Classic Arrow"] = { image = "rbxasset://textures/ArrowCursor.png", anchor = Vector2.new(0, 0) },
    ["Arrow Pointer"] = { image = "rbxasset://textures/ArrowCursor.png", anchor = Vector2.new(0, 0) },
    ["Crosshair"] = { image = "rbxassetid://83752373575368", anchor = Vector2.new(0.5, 0.5) },
    ["Target"] = { image = "rbxassetid://121091323240554", anchor = Vector2.new(0.5, 0.5) },
    ["Locate Scope"] = { image = "rbxassetid://80648116191645", anchor = Vector2.new(0.5, 0.5) },
    ["Focus Reticle"] = { image = "rbxassetid://116191961683883", anchor = Vector2.new(0.5, 0.5) },
    ["Scan Reticle"] = { image = "rbxassetid://125367266780285", anchor = Vector2.new(0.5, 0.5) },
    ["Scan Eye"] = { image = "rbxassetid://109514269737059", anchor = Vector2.new(0.5, 0.5) },
    ["Radar"] = { image = "rbxassetid://132868138496209", anchor = Vector2.new(0.5, 0.5) },
    ["Circle Dot"] = { image = "rbxassetid://122878673716704", anchor = Vector2.new(0.5, 0.5) },
    ["Precision Cross"] = { image = "rbxassetid://93673591064028", anchor = Vector2.new(0.5, 0.5) },
    ["Dot"] = { image = "rbxassetid://105006331197983", anchor = Vector2.new(0.5, 0.5) },
    ["Circle"] = { image = "rbxassetid://10709790948", anchor = Vector2.new(0.5, 0.5) },
    ["Swords"] = { image = "rbxassetid://99199363807265", anchor = Vector2.new(0.5, 0.5) },
    ["Skull"] = { image = "rbxassetid://101060850237115", anchor = Vector2.new(0.5, 0.5) },
    ["Sparkle"] = { image = "rbxassetid://83114431765537", anchor = Vector2.new(0.5, 0.5) },
    ["Moon Star"] = { image = "rbxassetid://137086737657962", anchor = Vector2.new(0.5, 0.5) },
    ["Custom Image"] = { image = "", anchor = Vector2.new(0.5, 0.5) }
}

Library.CursorPresetNames = {
    "Sleek Pointer",
    "Classic Pointer",
    "Click Pointer",
    "Hand Pointer",
    "Navigation",
    "Text Cursor",
    "Classic Arrow",
    "Crosshair",
    "Target",
    "Locate Scope",
    "Focus Reticle",
    "Scan Reticle",
    "Scan Eye",
    "Radar",
    "Circle Dot",
    "Precision Cross",
    "Dot",
    "Circle",
    "Swords",
    "Skull",
    "Sparkle",
    "Moon Star",
    "Custom Image"
}

function Library:SetCustomCursor(enabled, style, size, color, assetUrl)
    if not enabled or Library.IsMobile or IsMobile then
        if CursorGui then CursorGui.Enabled = false end
        if CursorConn then CursorConn:Disconnect(); CursorConn = nil end
        UserInputService.MouseIconEnabled = true
        return
    end
    UserInputService.MouseIconEnabled = false
    if not CursorGui then
        CursorGui = Instance.new("ScreenGui")
        CursorGui.Name = "MoondietyCursor"
        CursorGui.ResetOnSpawn = false
        CursorGui.IgnoreGuiInset = true
        CursorGui.DisplayOrder = 1000000
        CursorGui.Parent = getSafeGuiParent()
        CursorDot = Instance.new("ImageLabel")
        CursorDot.Name = "CursorIcon"
        CursorDot.AnchorPoint = Vector2.new(0.5, 0.5)
        CursorDot.BackgroundTransparency = 1
        CursorDot.Parent = CursorGui
    end
    CursorGui.Enabled = true
    size = tonumber(size) or 20
    CursorDot.Size = UDim2.new(0, size, 0, size)
    CursorDot.ImageColor3 = color or Color3.fromRGB(255, 255, 255)
    local preset = Library.CursorPresets and Library.CursorPresets[style]
    if preset then
        CursorDot.AnchorPoint = preset.anchor
        if preset.image ~= "" then
            CursorDot.Image = preset.image
        end
    else
        CursorDot.AnchorPoint = Vector2.new(0.5, 0.5)
        CursorDot.Image = "rbxassetid://84070353881242"
    end
    if style == "Custom Image" or (assetUrl and assetUrl ~= "" and not preset) then
        local targetUrl = assetUrl or ""
        if targetUrl:find("^https?://") then
            task.spawn(function()
                pcall(function()
                    local getAsset = getsynasset or getcustomasset
                    if getAsset and Capabilities.writefile and hasHttpGet then
                        local res = game:HttpGet(targetUrl)
                        ensureFolder(ROOT_FOLDER)
                        local cursorPath = ROOT_FOLDER .. "/custom_cursor.png"
                        writefile(cursorPath, res)
                        if CursorDot and CursorDot.Parent then
                            CursorDot.Image = getAsset(cursorPath)
                        end
                    end
                end)
            end)
        elseif targetUrl:match("^%d+$") then
            CursorDot.Image = "rbxassetid://" .. targetUrl
        elseif targetUrl ~= "" then
            CursorDot.Image = targetUrl
        end
    end
    if CursorConn then CursorConn:Disconnect() end
    CursorConn = bind(RunService.RenderStepped, function()
        if not CursorDot or not CursorDot.Parent then return end
        local mousePos = UserInputService:GetMouseLocation()
        CursorDot.Position = UDim2.new(0, mousePos.X, 0, mousePos.Y)
    end)
end

local defaultMainBgId = "140729663284348"
function Library:SetWindowBg(enabled, assetIdOrUrl, transparency)
    if not Library.WindowBgImage then return end
    if not enabled then
        if defaultMainBgId ~= "" then
            Library.WindowBgImage:SetAttribute("IsDefaultMainBg", true)
            Library.WindowBgImage.Image = "rbxassetid://" .. defaultMainBgId
            Library.WindowBgImage.ImageColor3 = (genv.accent or Color3.fromRGB(239, 68, 68)):lerp(WHITE, 0.35)
            Library.WindowBgImage.ImageTransparency = 0.22
            Library.WindowBgImage.Visible = true
        else
            Library.WindowBgImage:SetAttribute("IsDefaultMainBg", false)
            Library.WindowBgImage.Visible = false
        end
        return
    end
    Library.WindowBgImage:SetAttribute("IsDefaultMainBg", false)
    Library.WindowBgImage.ImageColor3 = WHITE
    Library.WindowBgImage.Visible = true
    Library.WindowBgImage.ImageTransparency = tonumber(transparency) or 0.3
    if not assetIdOrUrl or assetIdOrUrl == "" then return end
    if assetIdOrUrl:find("^https?://") then
        task.spawn(function()
            pcall(function()
                local getAsset = getsynasset or getcustomasset
                if getAsset and Capabilities.writefile and hasHttpGet then
                    local res = game:HttpGet(assetIdOrUrl)
                    ensureFolder(ROOT_FOLDER)
                    local bgPath = ROOT_FOLDER .. "/custom_bg.png"
                    writefile(bgPath, res)
                    if Library.WindowBgImage and Library.WindowBgImage.Parent then
                        Library.WindowBgImage.Image = getAsset(bgPath)
                    end
                end
            end)
        end)
    else
        Library.WindowBgImage.Image = assetIdOrUrl
    end
end

Library.OnlineCount = (genv and tonumber(genv._MoondietyOnlineCount)) or 0
task.spawn(function()
    while true do
        if Library.Unloading then break end
        pcall(function()
            local real, fresh = fetchOnlineFromServer()
            if real and real > 0 then
                Library.OnlineCount = real
                scriptActiveUsers = real
                for _, fn in ipairs(scriptUserListeners) do
                    pcall(fn, scriptActiveUsers)
                end
            end
        end)
        task.wait(20)
    end
end)

function Library:GetAutoLoadScript()
    if self.SavedSettings and self.SavedSettings.universal_autoload_script ~= nil then
        return self.SavedSettings.universal_autoload_script == true
    end
    if self.Flags and self.Flags.universal_autoload_script ~= nil then
        return self.Flags.universal_autoload_script == true
    end
    if isfile(SETTINGS_FILE) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
        if ok and type(data) == "table" and data.universal_autoload_script ~= nil then
            return data.universal_autoload_script == true
        end
    end
    return true
end

local LOADER_URL = (genv and type(genv._MoondietyLoaderUrl) == "string" and genv._MoondietyLoaderUrl) or "https://moondiety.com/loader"
local LOADER_CODE = (genv and type(genv._MoondietyTeleportPayload) == "string" and genv._MoondietyTeleportPayload)
    or ('pcall(function() if not game:IsLoaded() then game.Loaded:Wait() end local p="Moondiety/V2/settings.json" if isfile and isfile(p) then local ok,d=pcall(function() return game:GetService("HttpService"):JSONDecode(readfile(p)) end) if ok and type(d)=="table" and d.universal_autoload_script==false then return end end if getgenv then getgenv()._MoondietyServerHop=true end shared._MoondietyServerHop=true loadstring(game:HttpGet("' .. LOADER_URL .. '"))() end)')

local queueAlreadySet = false
local lastQueueSetTime = 0

local function getQueueFn()
    return queue_on_teleport
        or queueonteleport
        or (syn and syn.queue_on_teleport)
        or (fluxus and fluxus.queue_on_teleport)
        or (krnl and krnl.queue_on_teleport)
end

local function queueOnTeleport(force)
    if not Library:GetAutoLoadScript() then return end
    if genv and type(genv._MoondietyQueueTeleport) == "function" then
        local ok = pcall(genv._MoondietyQueueTeleport, force)
        if ok then return end
    end
    if queueAlreadySet and not force then return end
    if (tick() - lastQueueSetTime) < (force and 2 or 5) then return end
    local q = getQueueFn()
    if q then
        local ok = pcall(q, LOADER_CODE)
        if ok then
            queueAlreadySet = true
            lastQueueSetTime = tick()
        end
    end
end

function Library:SetAutoLoadScript(enabled)
    local state = (enabled == true)
    if not self.SavedSettings then self.SavedSettings = {} end
    self.SavedSettings.universal_autoload_script = state
    self.Flags.universal_autoload_script = state
    self.Flags.autoload_script_hop = state
    local toggleObj = self.Objects.universal_autoload_script or self.Objects.autoload_script_hop
    if toggleObj and toggleObj.GetValue and toggleObj:GetValue() ~= state then
        pcall(function() toggleObj:SetValue(state, true) end)
    end
    self:SaveSettings()
    if state then
        queueOnTeleport(true)
    else
        local q = getQueueFn()
        if q then
            pcall(q, "")
        end
        queueAlreadySet = false
    end
end

queueOnTeleport()

pcall(function()
    bind(LocalPlayer.OnTeleport, function(state)
        if state == Enum.TeleportState.Started then
            if Library:GetAutoLoadScript() then
                pcall(function()
                    ensureFolder(ROOT_FOLDER .. "/Cache")
                    writefile(ROOT_FOLDER .. "/Cache/hop.txt", tostring(os.time()))
                end)
                if not queueAlreadySet then
                    queueOnTeleport(true)
                end
            end
        end
    end)
end)

pcall(function()
    bind(TeleportService.TeleportInitFailed, function()
        pcall(function()
            if isfile(ROOT_FOLDER .. "/Cache/hop.txt") then
                delfile(ROOT_FOLDER .. "/Cache/hop.txt")
            end
        end)
        if Library:GetAutoLoadScript() then
            lastQueueSetTime = 0
            queueOnTeleport(true)
        end
    end)
end)

Library.ActionButtons = {}
Library.HudPositions = {}
function Library:GetHudPositionsFile()
    local gId = game.GameId
    if not gId or gId == 0 then
        gId = game.PlaceId or 0
    end
    return ROOT_FOLDER .. "/Positions/hud_positions_" .. tostring(gId) .. ".json"
end
Library.HudPositionsFile = Library:GetHudPositionsFile()
Library.HudMode = IsMobile and "None" or "Keybind HUD Only"
Library.HudButtonSize = 58
Library.HudButtonRounding = 16
Library.HudButtonTransparency = 0.2
Library.HudPositionsLocked = false

function Library:SaveHudPositions()
    pcall(function()
        local posFolder = ROOT_FOLDER .. "/Positions"
        ensureFolder(posFolder)
        if writefile then
            local targetFile = Library:GetHudPositionsFile()
            writefile(targetFile, HttpService:JSONEncode(Library.HudPositions))
        end
    end)
end

function Library:LoadHudPositions()
    pcall(function()
        local targetFile = Library:GetHudPositionsFile()
        local gId = game.GameId
        if not gId or gId == 0 then
            gId = game.PlaceId or 0
        end
        local filePath = nil
        if isfile and isfile(targetFile) then
            filePath = targetFile
        elseif isfile and isfile(ROOT_FOLDER .. "/hud_positions_" .. tostring(gId) .. ".json") then
            filePath = ROOT_FOLDER .. "/hud_positions_" .. tostring(gId) .. ".json"
        elseif isfile and isfile(ROOT_FOLDER .. "/hud_positions.json") then
            filePath = ROOT_FOLDER .. "/hud_positions.json"
        elseif isfile and isfile("Moondiety/hud_positions_" .. tostring(gId) .. ".json") then
            filePath = "Moondiety/hud_positions_" .. tostring(gId) .. ".json"
        elseif isfile and isfile("Moondiety/hud_positions.json") then
            filePath = "Moondiety/hud_positions.json"
        end
        if filePath and readfile then
            local data = HttpService:JSONDecode(readfile(filePath))
            if type(data) == "table" then
                Library.HudPositions = data
            end
        end
    end)
end
Library.FloatingButtonsVisible = false
Library:LoadHudPositions()

function Library:SetFloatingButtonsVisible(state)
    local visible = (state == true)
    Library.FloatingButtonsVisible = visible
    local mode = Library.HudMode or ((Library.IsMobile or IsMobile) and "None" or "Keybind HUD Only")
    local hasKeybinds = (mode == "Both" or mode == "Keybind HUD Only")
    if Library.KeybindListEnabled == false then
        hasKeybinds = false
    elseif Library.KeybindListEnabled == true and (mode == "Keybind HUD Only" or mode == "Both") then
        hasKeybinds = true
    end
    local nextMode
    if visible and hasKeybinds then
        nextMode = "Both"
    elseif visible then
        nextMode = "Floating Buttons Only"
    elseif hasKeybinds then
        nextMode = "Keybind HUD Only"
    else
        nextMode = "None"
    end
    Library.HudMode = nextMode
    if Library.Objects and Library.Objects["hud_show_floating_buttons"] and Library.Objects["hud_show_floating_buttons"].SetValue then
        if Library.Objects["hud_show_floating_buttons"]:GetValue() ~= visible then
            Library.Objects["hud_show_floating_buttons"]:SetValue(visible, true)
        end
    end
    if Library.Objects and Library.Objects["hud_display_mode"] and Library.Objects["hud_display_mode"].SetValue then
        if Library.Objects["hud_display_mode"]:GetValue() ~= nextMode then
            Library.Objects["hud_display_mode"]:SetValue(nextMode, true)
        end
    end
    Library:UpdateHudVisibility()
end

function Library:UpdateHudVisibility()
    local isMobileUser = Library.IsMobile or IsMobile
    local mode = Library.HudMode or (isMobileUser and "None" or "Keybind HUD Only")
    local showButtons = (mode == "Both" or mode == "Floating Buttons Only")
    local showKeybinds = (mode == "Both" or mode == "Keybind HUD Only")
    if Library.FloatingButtonsVisible == false then
        showButtons = false
    end
    if Library.KeybindListEnabled == false then
        showKeybinds = false
    end
    local anyVisible = false
    for id, ab in pairs(Library.ActionButtons or {}) do
        if ab and ab.btn and ab.btn.Parent then
            if ab.isPinned then
                ab.btn.Visible = (ab.pinnedVisible ~= false)
            else
                local perBtnFlag = Library.Flags and Library.Flags["hud_show_" .. id]
                ab.btn.Visible = showButtons and (perBtnFlag ~= false) and (ab.cfg and ab.cfg.visible ~= false)
            end
            if ab.btn.Visible then
                anyVisible = true
            end
        end
    end
    if Library.HudGui then
        Library.HudGui.Enabled = showButtons or anyVisible
    end
    if Library.KeybindListFrame then
        Library.KeybindListFrame.Visible = showKeybinds
    end
end

Library.HudButtonStyle = Library.HudButtonStyle or "Card"
Library.HudGlowEnabled = (Library.HudGlowEnabled ~= nil) and Library.HudGlowEnabled or true
Library.HudGlowIntensity = Library.HudGlowIntensity or 1
Library.HudButtonSize = Library.HudButtonSize or 58
Library.HudButtonRounding = Library.HudButtonRounding or 16
Library.HudButtonTransparency = Library.HudButtonTransparency or 0.2

Library.HudStyle = {
    iconOff = Color3.fromRGB(150, 155, 172),
    textOff = Color3.fromRGB(158, 163, 180),
    dotOff = Color3.fromRGB(66, 70, 86),
    faceOn = Color3.fromRGB(24, 26, 36),
    faceHover = Color3.fromRGB(22, 24, 32),
}

function Library:ResolveHudIcon(icon)
    if type(icon) ~= "string" or icon == "" then return "" end
    local mapped = Library.Icons and Library.Icons[icon]
    if mapped then return "rbxassetid://" .. mapped end
    if icon:match("^%d+$") then return "rbxassetid://" .. icon end
    return icon
end

function Library:ApplyHudProps(list, animate)
    local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    for _, entry in ipairs(list) do
        local inst, props = entry[1], entry[2]
        if inst and inst.Parent then
            if animate then
                TweenService:Create(inst, info, props):Play()
            else
                for key, value in pairs(props) do
                    inst[key] = value
                end
            end
        end
    end
end

function Library:UpdateToggleBarCustomization()
    local btn = Library.ToggleBarBtn
    if not btn or not btn.Parent then return end
    local s = tonumber(Library.ToggleBarSize) or 40
    local mode = string.lower(Library.HudButtonStyle or "card")
    local radius = tonumber(Library.HudButtonRounding) or 10
    local trans = tonumber(Library.HudButtonTransparency) or 0
    local glowEnabled = Library.HudGlowEnabled ~= false
    local intensity = tonumber(Library.HudGlowIntensity) or 1
    local cAccent = genv.accent or Color3.fromRGB(168, 85, 247)

    local w, h = s, s
    if mode == "capsule" then
        h = math.max(30, math.floor(s * 0.75))
        w = math.max(h * 1.6, math.floor(s * 1.5))
        radius = h / 2
    elseif mode == "orb" then
        radius = s / 2
    else
        radius = math.min(radius, math.floor(s * 0.28))
    end

    btn.Size = UDim2.new(0, w, 0, h)
    btn.BackgroundTransparency = trans

    if Library.ToggleBarCorner then
        Library.ToggleBarCorner.CornerRadius = UDim.new(0, radius)
    end

    if Library.ToggleBarIcon then
        local iconSize = math.floor(math.min(w, h) * 0.52)
        Library.ToggleBarIcon.Size = UDim2.new(0, iconSize, 0, iconSize)
        Library.ToggleBarIcon.ImageColor3 = cAccent
    end

    if Library.ToggleBarDot then
        if mode == "orb" then
            local off = math.floor(s * 0.35)
            Library.ToggleBarDot.AnchorPoint = Vector2.new(0.5, 0.5)
            Library.ToggleBarDot.Position = UDim2.new(0.5, off, 0.5, -off)
        else
            Library.ToggleBarDot.AnchorPoint = Vector2.new(1, 0)
            Library.ToggleBarDot.Position = UDim2.new(1, -5, 0, 5)
        end
        Library.ToggleBarDot.Size = UDim2.fromOffset(4, 4)
    end

    if Library.ToggleBarStroke then
        local alpha = glowEnabled and math.clamp(0.4 * (1 - intensity * 0.7), 0, 0.8) or 0.7
        Library.ToggleBarStroke.Transparency = alpha
        Library.ToggleBarStroke.Thickness = glowEnabled and (1.2 + intensity * 1.0) or 1.0
        Library.ToggleBarStroke.Color = cAccent
    end
end

function Library:SetToggleBarSize(newSize)
    newSize = tonumber(newSize) or 40
    Library.ToggleBarSize = newSize
    Library.Flags["hud_logo_toggle_size"] = newSize
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:SetHudButtonSize(newSize)
    newSize = tonumber(newSize) or 58
    Library.HudButtonSize = newSize
    Library.Flags["hud_button_size"] = newSize
    for _, item in pairs(Library.ActionButtons) do
        if item.Resize then
            pcall(function() item:Resize(newSize) end)
        end
    end
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:SetHudButtonRounding(radius)
    radius = tonumber(radius) or 16
    Library.HudButtonRounding = radius
    Library.Flags["hud_button_rounding"] = radius
    for _, item in pairs(Library.ActionButtons) do
        if item.Layout then item:Layout() end
    end
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:SetHudButtonStyle(name)
    Library.HudButtonStyle = name or "Card"
    Library.HudButtonStyleOverride = Library.HudButtonStyle
    Library.Flags["hud_button_style"] = Library.HudButtonStyle
    for _, item in pairs(Library.ActionButtons) do
        if item.SetStyle then
            item:SetStyle(Library.HudButtonStyle)
        end
    end
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:SetHudButtonTransparency(trans)
    trans = tonumber(trans) or 0.2
    Library.HudButtonTransparency = trans
    Library.Flags["hud_button_transparency"] = math.floor(trans * 100)
    for _, item in pairs(Library.ActionButtons) do
        if item.face then item.face.BackgroundTransparency = trans end
    end
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:SetHudGlowEnabled(enabled)
    Library.HudGlowEnabled = (enabled == true)
    Library.Flags["hud_button_glow"] = Library.HudGlowEnabled
    for _, item in pairs(Library.ActionButtons) do
        if item.UpdateGlow then item:UpdateGlow() end
    end
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:SetHudGlowIntensity(intensity)
    intensity = tonumber(intensity) or 1
    Library.HudGlowIntensity = math.clamp(intensity, 0, 1)
    Library.Flags["hud_button_glow_intensity"] = math.floor(Library.HudGlowIntensity * 100)
    for _, item in pairs(Library.ActionButtons) do
        if item.UpdateGlow then item:UpdateGlow() end
    end
    Library:UpdateToggleBarCustomization()
    Library:save_settings_auto()
end

function Library:ResetHudPositions()
    table.clear(Library.HudPositions)
    pcall(function()
        local targetFile = Library:GetHudPositionsFile()
        local gId = game.GameId
        if not gId or gId == 0 then
            gId = game.PlaceId or 0
        end
        if isfile and isfile(targetFile) and delfile then
            delfile(targetFile)
        end
        if isfile and isfile(ROOT_FOLDER .. "/hud_positions_" .. tostring(gId) .. ".json") and delfile then
            delfile(ROOT_FOLDER .. "/hud_positions_" .. tostring(gId) .. ".json")
        end
        if isfile and isfile(ROOT_FOLDER .. "/hud_positions.json") and delfile then
            delfile(ROOT_FOLDER .. "/hud_positions.json")
        end
        if isfile and isfile("Moondiety/hud_positions_" .. tostring(gId) .. ".json") and delfile then
            delfile("Moondiety/hud_positions_" .. tostring(gId) .. ".json")
        end
        if isfile and isfile("Moondiety/hud_positions.json") and delfile then
            delfile("Moondiety/hud_positions.json")
        end
    end)
    for _, item in pairs(Library.ActionButtons) do
        local def = item.cfg.defaultPos or UDim2.new(0.85, 0, 0.5, 0)
        item.btn.Position = def
    end
end

function Library:SetActionButtonState(id, state)
    local item = Library.ActionButtons[id]
    if item and item.SetState then
        item:SetState(state)
    end
end

function Library:UpdateActionButtonStateByFlag(flag, state)
    if not flag then return end
    for _, item in pairs(Library.ActionButtons) do
        if item.cfg and item.cfg.flag == flag then
            item:SetState(state)
        end
    end
end

function Library:SetActionButtonVisible(id, visible)
    local item = Library.ActionButtons[id]
    if item and item.btn then
        local vis = (visible == true)
        if item.isPinned then
            item.pinnedVisible = vis
        end
        item.btn.Visible = vis
        if vis and Library.HudGui then
            Library.HudGui.Enabled = true
        elseif Library.UpdateHudVisibility then
            Library:UpdateHudVisibility()
        end
        local toggleObj = Library.Objects["hud_show_" .. id]
        if toggleObj and toggleObj.SetValue and toggleObj:GetValue() ~= vis then
            pcall(function() toggleObj:SetValue(vis, true) end)
        end
    end
end

function Library:RegisterActionButton(cfg)
    local id = cfg.id or cfg.name
    if not id then return end
    local style = Library.HudStyle
    local pos = cfg.defaultPos or UDim2.new(0.85, 0, 0.5, 0)
    local saved = Library.HudPositions[id]
    if saved and type(saved) == "table" and #saved == 4 then
        pos = UDim2.new(saved[1], saved[2], saved[3], saved[4])
    end

    local isPinned = (cfg.isPinned == true)
    local initVisible = isPinned and (cfg.visible ~= false) or ((Library.FloatingButtonsVisible == true) and (cfg.visible ~= false))

    local btnGui = Library.HudGui
    if not btnGui then
        btnGui = Instance.new("ScreenGui")
        btnGui.Name = isDualWindow and "MoondietyUniversalHUD" or "MoondietyHUD"
        btnGui.ResetOnSpawn = false
        btnGui.IgnoreGuiInset = true
        btnGui.DisplayOrder = 99999
        btnGui.Enabled = (Library.FloatingButtonsVisible == true) or initVisible
        btnGui.Parent = getSafeGuiParent()
        Library.HudGui = btnGui
    elseif initVisible then
        btnGui.Enabled = true
    end

    local previous = Library.ActionButtons[id]
    if previous and previous.btn then
        previous.btn:Destroy()
    end

    local isMobileUser = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile
    local touchOnly = isMobileUser or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
    local margin = touchOnly and 14 or 6
    local hasFlag = cfg.flag ~= nil
    local isToggle = (cfg.isToggle == true) or hasFlag
    local hasGetter = type(cfg.getState) == "function"
    local stateful = isToggle or hasGetter
    local activeState = cfg.state == true
    if hasFlag and Library.Flags[cfg.flag] ~= nil then
        activeState = Library.Flags[cfg.flag] == true
    elseif hasGetter then
        local okGet, got = pcall(cfg.getState)
        activeState = okGet and got == true
    end

    local size = Library.HudButtonSize or 58
    local rounding = Library.HudButtonRounding or 16

    local root = new("Frame", {
        Name = id .. "Hud",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = pos,
        Size = UDim2.fromOffset(size, size),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Visible = initVisible,
    }, btnGui)
    local rootScale = new("UIScale", {Scale = 0.7}, root)

    local ringOff = {0.8, 0.88, 0.93, 0.96, 0.985}
    local ringOn = {0.6, 0.76, 0.87, 0.94, 0.975}
    local glowRings = {}
    if not isMobileUser then
        for index, grow in {0, 2, 4, 6, 8} do
            local ring = new("Frame", {
                Name = "Glow" .. index,
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 0.5, 2),
                Size = UDim2.new(1, grow * 2, 1, grow * 2),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 1,
            }, root)
            table.insert(glowRings, {
                frame = ring,
                corner = corner(ring, rounding + grow),
                stroke = stroke(ring, genv.shadowcolor or Color3.fromRGB(0, 0, 0), 2, ringOff[index]),
                grow = grow,
                index = index,
            })
        end
    end

    local face = new("Frame", {
        Name = "Face",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 24),
        BackgroundTransparency = Library.HudButtonTransparency or 0.2,
        BorderSizePixel = 0,
        ZIndex = 2,
    }, root)
    local faceCorner = corner(face, rounding)
    local faceStroke = stroke(face, genv.uiline or Color3.fromRGB(42, 45, 56), 1.2, 0.4)
    new("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 204)),
    }, face)

    local wash = new("Frame", {
        Name = "Wash",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, face)
    local washCorner = corner(wash, rounding)
    local washGradient = new("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, wash)

    local topLine = new("Frame", {
        Name = "TopHighlight",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        Size = UDim2.new(0.5, 0, 0, 1),
        BackgroundColor3 = genv.uiline or Color3.fromRGB(42, 45, 56),
        BackgroundTransparency = 0.6,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, face)

    local icon = new("ImageLabel", {
        Name = "Icon",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.42, 0),
        Size = UDim2.fromOffset(23, 23),
        BackgroundTransparency = 1,
        Image = Library:ResolveHudIcon(cfg.icon),
        ImageColor3 = style.iconOff,
        ZIndex = 4,
    }, face)

    local label = new("TextLabel", {
        Name = "Label",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 1, -10),
        Size = UDim2.new(1, -8, 0, 10),
        BackgroundTransparency = 1,
        Text = string.upper(cfg.name or id),
        TextColor3 = style.textOff,
        TextSize = 8,
        FontFace = font(Enum.FontWeight.Bold),
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 4,
    }, face)

    local dot
    if stateful then
        dot = new("Frame", {
            Name = "StateDot",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -7, 0, 7),
            Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = style.dotOff,
            BorderSizePixel = 0,
            ZIndex = 5,
        }, face)
        pill(dot)
    end

    local hit = new("TextButton", {
        Name = "Hit",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(1, 16, 1, 16),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 10,
    }, root)

    local item = {
        btn = root,
        face = face,
        hit = hit,
        cfg = cfg,
        icon = icon,
        label = label,
        corners = {faceCorner, washCorner},
        glowRings = glowRings,
        isToggle = isToggle,
        isPinned = isPinned,
        pinnedVisible = initVisible,
        state = activeState,
        hovered = false,
        size = size,
        styleName = Library.HudButtonStyleOverride or cfg.style or Library.HudButtonStyle or "Card",
        accentColor = genv.accent or cfg.color or Color3.fromRGB(168, 85, 247),
    }

    function item:Layout()
        local s = item.size or Library.HudButtonSize or 58
        local mode = string.lower(item.styleName or "card")
        local w, h = s, s
        local radius = Library.HudButtonRounding or 16
        if mode == "capsule" then
            h = math.max(46, math.floor(s * 0.74))
            w = math.max(h * 2, math.floor(s * 2.3))
            radius = h / 2
        elseif mode == "orb" then
            radius = s / 2
        end
        root.Size = UDim2.fromOffset(w, h)
        for _, c in ipairs(item.corners) do
            c.CornerRadius = UDim.new(0, radius)
        end
        for _, ring in ipairs(glowRings) do
            ring.corner.CornerRadius = UDim.new(0, radius + ring.grow)
        end
        topLine.Visible = mode ~= "capsule" and mode ~= "orb"
        washGradient.Rotation = mode == "capsule" and 0 or 90
        if mode == "capsule" then
            local pad = math.floor(h * 0.32)
            local iconSize = math.floor(h * 0.48)
            local textSize = math.max(10, math.floor(h * 0.27))
            local textX = pad + iconSize + math.floor(h * 0.2)
            local rightPad = stateful and math.floor(h * 0.62) or pad
            icon.AnchorPoint = Vector2.new(0, 0.5)
            icon.Position = UDim2.new(0, pad, 0.5, 0)
            icon.Size = UDim2.fromOffset(iconSize, iconSize)
            label.Visible = true
            label.AnchorPoint = Vector2.new(0, 0.5)
            label.Position = UDim2.new(0, textX, 0.5, 0)
            label.Size = UDim2.new(1, -(textX + rightPad), 0, textSize + 4)
            label.TextSize = textSize
            label.TextXAlignment = Enum.TextXAlignment.Left
            if dot then
                dot.AnchorPoint = Vector2.new(1, 0.5)
                dot.Position = UDim2.new(1, -pad, 0.5, 0)
                dot.Size = UDim2.fromOffset(8, 8)
            end
        elseif mode == "orb" then
            local iconSize = math.floor(s * 0.48)
            icon.AnchorPoint = Vector2.new(0.5, 0.5)
            icon.Position = UDim2.new(0.5, 0, 0.5, 0)
            icon.Size = UDim2.fromOffset(iconSize, iconSize)
            label.Visible = false
            if dot then
                local off = math.floor(s * 0.35)
                dot.AnchorPoint = Vector2.new(0.5, 0.5)
                dot.Position = UDim2.new(0.5, off, 0.5, -off)
                dot.Size = UDim2.fromOffset(8, 8)
            end
        else
            local iconSize = math.floor(s * 0.4)
            local textSize = math.max(8, math.floor(s * 0.15))
            icon.AnchorPoint = Vector2.new(0.5, 0.5)
            icon.Position = UDim2.new(0.5, 0, 0.42, 0)
            icon.Size = UDim2.fromOffset(iconSize, iconSize)
            label.Visible = true
            label.AnchorPoint = Vector2.new(0.5, 0.5)
            label.TextSize = textSize
            label.TextXAlignment = Enum.TextXAlignment.Center
            label.Size = UDim2.new(1, -8, 0, textSize + 2)
            label.Position = UDim2.new(0.5, 0, 1, -math.floor(s * 0.17))
            if dot then
                dot.AnchorPoint = Vector2.new(1, 0)
                dot.Position = UDim2.new(1, -7, 0, 7)
                dot.Size = UDim2.fromOffset(6, 6)
            end
        end
    end

    local paint

    function item:Resize(newSize)
        item.size = newSize or Library.HudButtonSize or 58
        item:Layout()
        if paint then paint(false) end
    end

    function item:SetStyle(name)
        item.styleName = name or Library.HudButtonStyle or "Card"
        item:Layout()
        if paint then paint(false) end
    end

    paint = function(animate, cContainer, cLine, cAccent)
        cAccent = cAccent or genv.accent or cfg.color or Color3.fromRGB(168, 85, 247)
        cContainer = cContainer or genv.uicontainer or Color3.fromRGB(18, 19, 24)
        cLine = cLine or genv.uiline or Color3.fromRGB(42, 45, 56)
        item.accentColor = cAccent
        local on = item.state
        local faceColor = on and cContainer:lerp(cAccent, 0.14) or (item.hovered and cContainer:lerp(WHITE, 0.05) or cContainer)
        local strokeColor = (on or item.hovered) and cAccent or cLine
        local strokeAlpha = on and 0.1 or (item.hovered and 0.25 or 0.4)
        local list = {
            {face, {BackgroundColor3 = faceColor, BackgroundTransparency = Library.HudButtonTransparency or 0.2}},
            {faceStroke, {Color = strokeColor, Transparency = strokeAlpha}},
            {wash, {BackgroundColor3 = cAccent, BackgroundTransparency = on and 0.82 or 1}},
            {topLine, {BackgroundColor3 = on and cAccent or cLine, BackgroundTransparency = on and 0.2 or 0.6}},
            {icon, {ImageColor3 = on and cAccent or (item.hovered and WHITE or Color3.fromRGB(150, 155, 172))}},
            {label, {TextColor3 = on and WHITE or (item.hovered and WHITE or Color3.fromRGB(158, 163, 180))}},
        }
        if dot then
            table.insert(list, {dot, {BackgroundColor3 = on and cAccent or cLine:lerp(cContainer, 0.5)}})
        end
        local glowEnabled = Library.HudGlowEnabled ~= false
        local intensity = Library.HudGlowIntensity or 1
        for _, ring in ipairs(glowRings) do
            local baseAlpha = (on and ringOn or ringOff)[ring.index]
            local targetAlpha = 1
            if glowEnabled then
                targetAlpha = math.clamp(1 - (1 - baseAlpha) * intensity, 0, 1)
            end
            table.insert(list, {ring.stroke, {
                Color = (on or glowEnabled) and cAccent or (genv.shadowcolor or Color3.fromRGB(0, 0, 0)),
                Transparency = targetAlpha,
            }})
        end
        Library:ApplyHudProps(list, animate)
    end

    function item:UpdateGlow()
        paint(true)
    end

    function item:SetState(newState)
        item.state = (newState == true)
        if hasFlag then
            Library.Flags[cfg.flag] = item.state
        end
        paint(true)
    end

    function item:UpdateTheme(cContainer, cLine, cAccent)
        paint(false, cContainer, cLine, cAccent)
    end

    function item:Trigger()
        if hasFlag and Library.Objects and Library.Objects[cfg.flag] and Library.Objects[cfg.flag].isLocked and not Library.IsPremium then
            Library:ShowPremiumPrompt()
            return
        end
        if isToggle then
            item:SetState(not item.state)
            local obj = hasFlag and Library.Objects[cfg.flag]
            if obj and obj.SetValue then
                pcall(function() obj:SetValue(item.state, true) end)
            end
        end
        if cfg.callback then
            pcall(cfg.callback, isToggle and item.state or nil)
        end
        if hasGetter then
            task.defer(function()
                local okGet, got = pcall(cfg.getState)
                if okGet and (got == true) ~= item.state then
                    item:SetState(got == true)
                end
            end)
        end
    end

    local drag = {active = false, moved = false, cancelled = false}
    local scaleIn = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local scaleOut = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    local function pointerOf(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            return Vector2.new(input.Position.X, input.Position.Y)
        end
        return UserInputService:GetMouseLocation()
    end

    local function centerOf()
        local view = btnGui.AbsoluteSize
        local p = root.Position
        return Vector2.new(p.X.Scale * view.X + p.X.Offset, p.Y.Scale * view.Y + p.Y.Offset)
    end

    hit.MouseEnter:Connect(function()
        if touchOnly then return end
        item.hovered = true
        paint(true)
        if not drag.active then
            TweenService:Create(rootScale, scaleOut, {Scale = 1.05}):Play()
        end
    end)

    hit.MouseLeave:Connect(function()
        if touchOnly then return end
        item.hovered = false
        paint(true)
        if not drag.active then
            TweenService:Create(rootScale, scaleOut, {Scale = 1}):Play()
        end
    end)

    local follow
    local function stopFollow()
        if follow then
            follow:Disconnect()
            follow = nil
        end
    end
    local function startFollow()
        if follow then return end
        follow = RunService.RenderStepped:Connect(function(dt)
            if not root.Parent or not drag.active then
                stopFollow()
                return
            end
            if not drag.target then return end
            local view = btnGui.AbsoluteSize
            drag.current = drag.current:Lerp(drag.target, 1 - math.exp(-dt * 26))
            root.Position = UDim2.fromScale(drag.current.X / view.X, drag.current.Y / view.Y)
        end)
        table.insert(Library.connections, follow)
    end

    hit.InputBegan:Connect(function(input)
        if drag.active then return end
        local kind = input.UserInputType
        if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
        drag.active = true
        drag.moved = false
        drag.cancelled = false
        drag.input = input
        drag.slop = kind == Enum.UserInputType.Touch and 10 or 6
        drag.origin = pointerOf(input)
        drag.center = centerOf()
        drag.current = drag.center
        drag.target = nil
        startFollow()
        TweenService:Create(rootScale, scaleIn, {Scale = 0.92}):Play()
    end)

    bind(UserInputService.InputChanged, function(input)
        if not drag.active then return end
        if drag.input.UserInputType == Enum.UserInputType.Touch then
            if input ~= drag.input then return end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        local delta = pointerOf(input) - drag.origin
        if Library.HudPositionsLocked then
            if delta.Magnitude > drag.slop * 2 then drag.cancelled = true end
            return
        end
        if not drag.moved then
            if delta.Magnitude <= drag.slop then return end
            drag.moved = true
            TweenService:Create(rootScale, scaleOut, {Scale = 1.1}):Play()
        end
        local view = btnGui.AbsoluteSize
        local half = Vector2.new(root.Size.X.Offset, root.Size.Y.Offset) * 0.55
        drag.target = Vector2.new(
            math.clamp(drag.center.X + delta.X, half.X + margin, view.X - half.X - margin),
            math.clamp(drag.center.Y + delta.Y, half.Y + margin, view.Y - half.Y - margin)
        )
    end)

    bind(UserInputService.InputEnded, function(input)
        if not drag.active then return end
        if drag.input.UserInputType == Enum.UserInputType.Touch then
            if input ~= drag.input then return end
        elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then
            return
        end
        drag.active = false
        stopFollow()
        TweenService:Create(rootScale, scaleOut, {Scale = item.hovered and 1.05 or 1}):Play()
        if drag.moved then
            if drag.target then
                local view = btnGui.AbsoluteSize
                root.Position = UDim2.fromScale(drag.target.X / view.X, drag.target.Y / view.Y)
            end
            local p = root.Position
            Library.HudPositions[id] = {p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset}
            Library:SaveHudPositions()
        elseif not drag.cancelled then
            item:Trigger()
        end
    end)

    item:Layout()
    paint(false)
    TweenService:Create(rootScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()

    Library.ActionButtons[id] = item

    if not Library.HudPollBound then
        Library.HudPollBound = true
        local lastPoll = 0
        bind(RunService.Heartbeat, function()
            if Library.FloatingButtonsVisible ~= true then return end
            local now = tick()
            if now - lastPoll < 0.2 then return end
            lastPoll = now
            for _, it in pairs(Library.ActionButtons) do
                local getter = it.cfg.getState
                if type(getter) == "function" then
                    local okGet, got = pcall(getter)
                    if okGet and (got == true) ~= it.state then
                        it:SetState(got == true)
                    end
                end
            end
        end)
    end

    return item
end

Library.BuiltinSettingFlags = {
    configname_input = true,
    config_name_input = true,
    savedconfigs = true,
    saved_configs_dropdown = true,
    import_config_code = true,
    autoload_config_toggle = true,
    autoload_on_exec = true,
    autosave_config_toggle = true,
    autosave_config = true,
    island_toggle = true,
    island_style_dropdown = true,
    setting_island_draggable = true,
    watermark_toggle = true,
    keybind_hud_toggle = true,
    mobile_toggle_button = true,
    mobile_toggle_style = true,
    setting_toggle_bar_size = true,
    setting_toggle_bar_platform = true,
    hud_lock_positions = true,
    hud_reset_positions_btn = true,
    hud_button_style = true,
    hud_button_size = true,
    hud_button_rounding = true,
    hud_button_transparency = true,
    hud_button_glow = true,
    hud_button_glow_intensity = true,
    hud_show_floating_buttons = true,
    hud_floating_buttons_key = true,
    hud_display_mode = true,
    hud_show_logo_toggle = true,
    hud_logo_toggle_size = true,
    hud_logo_toggle_style = true,
    hud_logo_toggle_platform = true,
    universal_autoload_script = true,
    autoload_script_hop = true,
    multi_language_toggle = true,
    multi_lang_toggle = true,
    language_selector = true,
    language_prompt_seen = true,
    select_language_dropdown = true,
    window_scale_slider = true,
    font_scale_slider = true,
    universal_fps_cap = true,
    toggleui = true,
    search_ui_keybind = true,
    ui_keybind = true,
    click_sfx_toggle = true,
    themeselector = true,
    hub_theme = true,
    custom_accent_color = true,
    settings_custom_accent = true,
    hub_accent_color = true,
    custom_cursor_toggle = true,
    cursor_style = true,
    custom_cursor_url = true,
    cursor_size = true,
    cursor_color = true,
    window_bg_image_toggle = true,
    window_bg_image_url = true,
    window_bg_transparency = true,
    setting_ambience_enabled = true,
    setting_ambience = true,
    setting_ambience_opacity = true,
    setting_ambience_hide = true,
}

Library.BuiltinSettingNames = {
    ["configs"] = true,
    ["config profile"] = true,
    ["configuration manager"] = true,
    ["configuration profiles"] = true,
    ["saved settings"] = true,
    ["config name"] = true,
    ["save config"] = true,
    ["load config"] = true,
    ["delete config"] = true,
    ["saved configs"] = true,
    ["refresh configs"] = true,
    ["export config"] = true,
    ["import config code"] = true,
    ["import config"] = true,
    ["config guide"] = true,
    ["auto load config"] = true,
    ["auto load config on execution"] = true,
    ["auto load on execution"] = true,
    ["autoload selected config"] = true,
    ["auto save config"] = true,
    ["autosave config"] = true,
    ["reset all configurations"] = true,
    ["hud & window"] = true,
    ["hud & window controls"] = true,
    ["hud and window controls"] = true,
    ["dynamic island"] = true,
    ["island style"] = true,
    ["island expansion style"] = true,
    ["draggable dynamic island"] = true,
    ["reset island position"] = true,
    ["watermark hud"] = true,
    ["keybind hud"] = true,
    ["quick access keybind hud"] = true,
    ["mobile toggle button"] = true,
    ["mobile toggle style"] = true,
    ["mobile toggle size"] = true,
    ["mobile toggle platform"] = true,
    ["reset toggle position"] = true,
    ["ui toggle button (logo)"] = true,
    ["ui toggle size"] = true,
    ["ui toggle style"] = true,
    ["ui toggle platform"] = true,
    ["pinned buttons"] = true,
    ["save pinned buttons"] = true,
    ["lock button positions"] = true,
    ["lock hud positions"] = true,
    ["reset button positions"] = true,
    ["reset hud positions"] = true,
    ["global button style"] = true,
    ["button style"] = true,
    ["button size"] = true,
    ["corner rounding"] = true,
    ["corner rounding (shape)"] = true,
    ["background transparency (%)"] = true,
    ["button fade"] = true,
    ["button glow"] = true,
    ["ambient button glow"] = true,
    ["glow strength"] = true,
    ["glow intensity (%)"] = true,
    ["executor info"] = true,
    ["executor capabilities"] = true,
    ["inspect environment"] = true,
    ["check executor"] = true,
    ["menu settings"] = true,
    ["universal settings"] = true,
    ["== universal settings =="] = true,
    ["auto load script on server hop"] = true,
    ["re-run when hopping"] = true,
    ["re-run on server hop"] = true,
    ["multi-language support"] = true,
    ["translate menu"] = true,
    ["select language"] = true,
    ["language"] = true,
    ["ui window scale"] = true,
    ["menu size"] = true,
    ["fps cap"] = true,
    ["toggle ui key"] = true,
    ["open / close menu key"] = true,
    ["search key"] = true,
    ["search bar key"] = true,
    ["ui click sounds"] = true,
    ["click sounds"] = true,
    ["theme & color"] = true,
    ["theme and custom accent"] = true,
    ["theme & custom accent"] = true,
    ["select theme"] = true,
    ["theme"] = true,
    ["ui theme"] = true,
    ["enable custom accent"] = true,
    ["custom accent color"] = true,
    ["custom cursor"] = true,
    ["visual & cursor customization"] = true,
    ["visual and cursor customization"] = true,
    ["== visual & cursor customization =="] = true,
    ["cursor style"] = true,
    ["cursor look"] = true,
    ["custom cursor image url"] = true,
    ["custom cursor image url / id"] = true,
    ["cursor image id or link"] = true,
    ["cursor size"] = true,
    ["window background"] = true,
    ["window background image"] = true,
    ["background image url"] = true,
    ["background image url / id"] = true,
    ["background image id or link"] = true,
    ["background fade"] = true,
    ["screen ambience"] = true,
    ["enable screen ambience"] = true,
    ["atmosphere"] = true,
    ["ambience opacity"] = true,
    ["show only when ui open"] = true,
    ["community"] = true,
    ["community and actions"] = true,
    ["join discord"] = true,
}

local function makeStubControl()
    local stub = {}
    local function noop() end
    local function selfRet() return stub end
    stub.SetValue = noop
    stub.Set = noop
    stub.GetValue = function() return nil end
    stub.UpdateToggle = noop
    stub.UpdateSlider = noop
    stub.UpdateInput = noop
    stub.ClearInput = noop
    stub.GetInput = function() return "" end
    stub.SetColor = noop
    stub.GetColor = function() return Color3.fromRGB(255, 255, 255) end
    stub.UpdateOptions = noop
    stub.SetOptions = noop
    stub.SetOption = noop
    stub.UpdateDropdown = noop
    stub.Refresh = noop
    stub.SetTitle = noop
    stub.SetDescription = noop
    stub.AddKeybind = selfRet
    return stub
end

function Library:MakeNoOpTabStub()
    local stubTab = {}
    local noopControl = makeStubControl()
    local creators = {
        "create_toggle", "create_button", "create_slider", "create_slider2",
        "create_dropdown", "create_multidropdown", "create_sidedropdown", "create_multisidedropdown",
        "create_input", "create_keybind", "create_colorpicker", "create_toggle_colorpicker",
        "create_priority", "create_title", "create_note", "create_divider", "create_devider", "create_custom_card",
    }
    for _, methodName in ipairs(creators) do
        stubTab[methodName] = function() return noopControl end
    end
    stubTab.relayout = function() end
    return stubTab
end

function Library:MakeSettingsProxy(targetTab)
    local proxy = {}
    local noopControl = makeStubControl()
    local creators = {
        "create_toggle", "create_button", "create_slider", "create_slider2",
        "create_dropdown", "create_multidropdown", "create_sidedropdown", "create_multisidedropdown",
        "create_input", "create_keybind", "create_colorpicker", "create_toggle_colorpicker",
        "create_priority", "create_title", "create_note",
    }
    for _, methodName in ipairs(creators) do
        proxy[methodName] = function(a1, a2)
            local arg = (a1 == proxy) and a2 or a1
            local flag = (type(arg) == "table" and arg.flag) and tostring(arg.flag) or ""
            local rawName = (type(arg) == "table" and (arg.name or arg.title)) or (type(arg) == "string" and arg) or ""
            local normName = string.lower(tostring(rawName or "")):match("^%s*(.-)%s*$") or ""
            if (flag ~= "" and Library.BuiltinSettingFlags[flag]) or (normName ~= "" and Library.BuiltinSettingNames[normName]) then
                return noopControl
            end
            return targetTab[methodName](targetTab, arg)
        end
    end
    proxy.create_divider = function() return noopControl end
    proxy.create_devider = function() return noopControl end
    proxy.create_custom_card = function(a1, a2, a3, a4)
        if a1 == proxy then
            return targetTab:create_custom_card(a2, a3, a4)
        end
        return targetTab:create_custom_card(a1, a2, a3)
    end
    proxy.relayout = function(_, anim)
        if targetTab and targetTab.relayout then
            targetTab:relayout(anim)
        end
    end
    return proxy
end

function Library:BuildKeybindsAndHudTab()
end

function Library:LoadUniversalScript()
    if self._loadingUniversal then return end
    self._loadingUniversal = true
    self:Notify({
        Title = "Universal",
        Content = "Loading Universal script...",
        Duration = 3,
        Type = "Info",
    })
    task.spawn(function()
        local univUrl = "https://flowauth.net/v1/loaders/77b23a38dbb3b594349bfb4e964a73d0.lua"
        local code = nil
        if httpRequest then
            local okReq, resp = pcall(httpRequest, {Url = univUrl, Method = "GET"})
            if okReq and type(resp) == "table" and type(resp.Body) == "string" and #resp.Body > 50 then
                code = resp.Body
            end
        end
        if not code and hasHttpGet then
            local okGet, res = pcall(game.HttpGet, game, univUrl)
            if okGet and type(res) == "string" and #res > 50 then
                code = res
            end
        end
        if not code then
            self._loadingUniversal = false
            self:Notify({
                Title = "Universal",
                Content = "Could not fetch Universal script",
                Duration = 4,
                Type = "Error",
            })
            return
        end
        local fn = loadstring(code, "=MoondietyUniversal")
        if not fn then
            self._loadingUniversal = false
            self:Notify({
                Title = "Universal",
                Content = "Could not load Universal script",
                Duration = 4,
                Type = "Error",
            })
            return
        end
        local activeKey = _loadKey() or (genv and type(genv.script_key) == "string" and #genv.script_key >= 6 and genv.script_key or nil)
        local prevHub = genv and genv.hubname
        local prevSub = genv and genv.hubsubname
        local prevKey = genv and genv.script_key
        local prevLrmPrem = genv and genv.LRM_IsUserPremium
        local prevLrmTier = genv and genv.LRM_KeyTier
        if genv then
            genv._MoondietyDualWindow = true
            genv.LRM_IsUserPremium = nil
            genv.LRM_KeyTier = nil
            if activeKey then
                genv.script_key = activeKey
            end
        end
        local okRun, errRun = pcall(fn, activeKey)
        local lrmDenied = genv and ((genv.LRM_IsUserPremium == false) or (type(genv.LRM_KeyTier) == "string" and genv.LRM_KeyTier:lower() ~= "premium"))
        if (not okRun or lrmDenied) and activeKey then
            if genv then
                genv._MoondietyDualWindow = true
                genv.script_key = nil
                genv.LRM_IsUserPremium = nil
                genv.LRM_KeyTier = nil
            end
            okRun, errRun = pcall(fn, nil)
        end
        if genv then
            genv._MoondietyDualWindow = nil
            if prevHub ~= nil then genv.hubname = prevHub end
            if prevSub ~= nil then genv.hubsubname = prevSub end
            genv.script_key = prevKey
            genv.LRM_IsUserPremium = prevLrmPrem
            genv.LRM_KeyTier = prevLrmTier
        end
        self._loadingUniversal = false
        if not okRun then
            warn("[Moondiety]: Universal failed: " .. tostring(errRun))
            self:Notify({
                Title = "Universal",
                Content = "Could not start Universal script",
                Duration = 4,
                Type = "Error",
            })
        end
    end)
end

function Library:BuildBuiltinSettingsTab(tab)
    if not tab then return end

    tab.create_title({ name = "Theme & Color", section = "left" })

    tab.create_dropdown({
        name = "Theme",
        flag = "themeselector",
        section = "left",
        option = Library.Theme or "Crimson",
        options = { "Eclipse", "Girly", "Frosty", "Celestial", "Crimson", "Aurora", "Nebula", "Solar", "Starlight", "Cyberpunk", "Abyss" },
        callback = function(themeName)
            Library:SetTheme(themeName)
        end
    })

    tab.create_toggle_colorpicker({
        name = "Custom Accent",
        flag = "custom_accent_color",
        section = "left",
        enabled = Library.CustomAccent ~= nil,
        default_color = Library.CustomAccent or Color3.fromRGB(239, 68, 68),
        callback = function(state)
            if state then
                local obj = Library.Objects.custom_accent_color
                local col = (obj and obj.GetColor and obj:GetColor()) or Color3.fromRGB(239, 68, 68)
                Library:SetCustomAccent(col)
            else
                Library:SetCustomAccent(nil)
            end
        end,
        color_callback = function(color)
            local obj = Library.Objects.custom_accent_color
            if obj and obj.GetValue and obj:GetValue() then
                Library:SetCustomAccent(color)
            end
        end
    })

    tab.create_divider({ section = "left" })

    tab.create_title({ name = "Menu Settings", section = "left" })

    tab.create_slider({
        name = "Menu Size",
        flag = "window_scale_slider",
        section = "left",
        value = math.floor((Library.UIScale or 1) * 100),
        minimum_value = 40,
        maximum_value = 140,
        step = 5,
        suffix = "%",
        callback = function(val)
            Library:SetScale(val / 100)
        end
    })

    tab.create_slider({
        name = "Font Size",
        flag = "font_scale_slider",
        section = "left",
        value = math.floor((Library.FontScale or 1) * 100),
        minimum_value = 75,
        maximum_value = 130,
        step = 5,
        suffix = "%",
        callback = function(val)
            Library:SetFontScale(val / 100)
        end
    })

    tab.create_slider({
        name = "FPS Cap",
        flag = "universal_fps_cap",
        section = "left",
        value = Library.FPSCap or (Library.IsMobile and 60 or 144),
        minimum_value = 30,
        maximum_value = 360,
        step = 1,
        suffix = "fps",
        callback = function(val)
            Library:SetFPSCap(val)
        end
    })

    tab.create_keybind({
        name = "Menu Key",
        flag = "toggleui",
        section = "left",
        keycode = Enum.KeyCode.H,
        callback = function() end
    })

    tab.create_keybind({
        name = "Search Key",
        flag = "search_ui_keybind",
        section = "left",
        keycode = "Ctrl+F",
        callback = function() end
    })

    tab.create_toggle({
        name = "Translate Menu",
        description = "Auto matches your Roblox language",
        flag = "multi_language_toggle",
        noPin = true,
        section = "left",
        enabled = Library.MultiLanguageEnabled == true,
        callback = function(v)
            Library.Flags.language_prompt_seen = true
            Library:SetMultiLanguage(v, Library.Flags.language_selector or "Auto (Roblox)")
            Library:SaveSettings()
        end
    })

    tab.create_dropdown({
        name = "Language",
        flag = "language_selector",
        section = "left",
        option = (Library.SavedSettings and Library.SavedSettings.language_selector) or "Auto (Roblox)",
        options = Library.SupportedLanguages,
        callback = function(val)
            Library.Flags.language_prompt_seen = true
            if Library.Flags.multi_language_toggle then
                Library:SetMultiLanguage(true, val)
            end
            Library:SaveSettings()
        end
    })

    tab.create_toggle({
        name = "Re-Run on Hop",
        description = "Runs menu again after server hop",
        flag = "universal_autoload_script",
        noPin = true,
        section = "left",
        enabled = Library:GetAutoLoadScript(),
        callback = function(v)
            Library:SetAutoLoadScript(v)
        end
    })

    tab.create_toggle({
        name = "Click Sounds",
        flag = "click_sfx_toggle",
        noPin = true,
        section = "left",
        enabled = Library.SFXEnabled == true,
        callback = function(val)
            Library:SetSFXEnabled(val)
        end
    })

    tab.create_title({ name = "HUD & Window", section = "right" })

    tab.create_toggle({
        name = "Keybind HUD",
        description = "Shows pinned shortcuts box",
        flag = "keybind_hud_toggle",
        noPin = true,
        section = "right",
        enabled = Library.KeybindListEnabled == true,
        callback = function(val)
            Library:SetKeybindListVisible(val)
        end
    })

    tab.create_toggle({
        name = "Dynamic Island",
        description = "Top pill bar for FPS and Ping",
        flag = "island_toggle",
        noPin = true,
        section = "right",
        enabled = Library.IslandEnabled ~= false,
        callback = function(val)
            Library:SetIslandVisible(val)
        end
    })

    tab.create_dropdown({
        name = "Island Style",
        flag = "island_style_dropdown",
        section = "right",
        option = Library.IslandStyle or "Show on Hover",
        options = { "Always Show", "Show on Hover", "Expand on Hover", "Compact Pill", "Click to Expand" },
        callback = function(style)
            Library:SetIslandStyle(style)
        end
    })

    tab.create_toggle({
        name = "Drag Island",
        flag = "setting_island_draggable",
        noPin = true,
        section = "right",
        enabled = Library.IslandDraggable ~= false,
        callback = function(val)
            Library:SetIslandDraggable(val)
        end
    })

    tab.create_toggle({
        name = "Watermark HUD",
        description = "Shows top FPS and Ping badge",
        flag = "watermark_toggle",
        noPin = true,
        section = "right",
        enabled = Library.WatermarkEnabled ~= false,
        callback = function(val)
            Library:SetWatermarkVisible(val)
        end
    })

    tab.create_toggle({
        name = "Mobile Button",
        description = "Floating button to open menu",
        flag = "mobile_toggle_button",
        noPin = true,
        section = "right",
        enabled = Library.ToggleBarEnabled ~= false,
        callback = function(val)
            Library:SetToggleBarVisible(val)
        end
    })

    tab.create_dropdown({
        name = "Button Mode",
        flag = "mobile_toggle_style",
        section = "right",
        option = Library.ToggleBarStyle or "Floating Button",
        options = { "Floating Button", "Top Notch", "Disabled" },
        callback = function(style)
            Library:SetToggleBarStyle(style)
        end
    })

    tab.create_slider({
        name = "Toggle Size",
        flag = "setting_toggle_bar_size",
        section = "right",
        value = Library.ToggleBarSize or 40,
        minimum_value = 32,
        maximum_value = 60,
        step = 1,
        suffix = "px",
        callback = function(val)
            Library:SetToggleBarSize(val)
        end
    })

    tab.create_dropdown({
        name = "Show Toggle On",
        flag = "setting_toggle_bar_platform",
        section = "right",
        option = Library.ToggleBarPlatform or "Both",
        options = { "Both", "Mobile Only", "PC Only" },
        callback = function(platform)
            Library:SetToggleBarPlatform(platform)
        end
    })

    tab.create_button({
        name = "Reset Island",
        noPin = true,
        section = "right",
        callback = function()
            Library:ResetIslandPosition()
        end
    })

    tab.create_button({
        name = "Reset Toggle",
        noPin = true,
        section = "right",
        callback = function()
            Library:ResetToggleBarPosition()
        end
    })

    tab.create_divider({ section = "middle" })

    tab.create_title({ name = "Configs", section = "left" })

    tab.create_input({
        name = "Config Name",
        flag = "configname_input",
        section = "left",
        default = "default",
        placeholder = "Config name",
        callback = function() end
    })

    tab.create_dropdown({
        name = "Saved Configs",
        flag = "savedconfigs",
        section = "left",
        option = "None",
        options = (function()
            local list = Library:ListConfigs()
            local opts = { "None" }
            for _, name in ipairs(list) do
                if name ~= "None" then table.insert(opts, name) end
            end
            return opts
        end)(),
        callback = function(val)
            if not val or val == "None" then
                if Library.ActiveConfig ~= "None" then
                    Library:SetActiveConfig("None")
                end
                return
            end
            if Library.ActiveConfig == val then return end
            Library.Flags.configname_input = val
            local inObj = Library.Objects.configname_input
            if inObj and inObj.SetValue then inObj:SetValue(val) end
            Library:LoadConfig(val)
        end
    })

    tab.create_button({
        name = "Save Config",
        description = "Saves current settings",
        noPin = true,
        section = "left",
        callback = function()
            local name = Library.Flags.configname_input
            if not name or name == "" then name = "default" end
            Library:SaveConfig(name)
        end
    })

    tab.create_button({
        name = "Load Config",
        description = "Loads saved settings",
        noPin = true,
        section = "left",
        callback = function()
            local name = Library.Flags.configname_input
            if not name or name == "" then name = "default" end
            Library:LoadConfig(name)
        end
    })

    tab.create_button({
        name = "Delete Config",
        description = "Removes selected config",
        noPin = true,
        section = "left",
        callback = function()
            local name = Library.Flags.configname_input
            if not name or name == "" then name = "default" end
            Library:DeleteConfig(name)
        end
    })

    tab.create_button({
        name = "Refresh Configs",
        noPin = true,
        section = "left",
        callback = function()
            Library:RefreshConfigs()
            Library:Notify({
                Title = "Refreshed",
                Content = "Saved config list updated",
                Duration = 2,
                Type = "Info"
            })
        end
    })

    tab.create_button({
        name = "Export Config",
        description = "Copies config code to clipboard",
        noPin = true,
        section = "left",
        callback = function()
            local name = Library.Flags.configname_input
            if not name or name == "" then name = Library.ActiveConfig end
            Library:ExportConfig(name)
        end
    })

    tab.create_toggle({
        name = "Auto Load Config",
        flag = "autoload_config_toggle",
        noPin = true,
        section = "left",
        enabled = (select(2, Library:GetAutoload()) == true),
        callback = function(enabled)
            local _, isEnabled = Library:GetAutoload()
            if isEnabled == enabled then return end
            local target = Library.ActiveConfig or Library.Flags.configname_input or "default"
            if target == "None" or target == "" then target = "default" end
            Library:SetAutoload(target, enabled)
            Library:Notify({
                Title = enabled and "Auto Load On" or "Auto Load Off",
                Content = enabled and ("Auto load set to: " .. target) or "Auto load turned off",
                Duration = 3,
                Type = enabled and "Success" or "Info"
            })
        end
    })

    tab.create_toggle({
        name = "Auto Save Config",
        flag = "autosave_config_toggle",
        noPin = true,
        section = "left",
        enabled = (Library:GetAutosave() == true),
        callback = function(enabled)
            if Library:GetAutosave() == enabled then return end
            Library:SetAutosave(enabled)
            Library:Notify({
                Title = enabled and "Auto Save On" or "Auto Save Off",
                Content = enabled and "Config will auto-save on change" or "Config auto-save turned off",
                Duration = 3,
                Type = enabled and "Success" or "Info"
            })
        end
    })

    tab.create_title({ name = "Pinned Buttons", section = "right" })

    tab.create_toggle({
        name = "Lock Buttons",
        flag = "hud_lock_positions",
        noPin = true,
        section = "right",
        enabled = Library.HudPositionsLocked == true,
        callback = function(state)
            Library.HudPositionsLocked = (state == true)
            Library:save_settings_auto()
        end
    })

    tab.create_toggle({
        name = "Save Pinned Buttons",
        description = "Saves pinned buttons in your config",
        flag = "hud_save_pinned_buttons",
        noPin = true,
        section = "right",
        enabled = Library.SavePinnedButtons == true,
        callback = function(state)
            Library.SavePinnedButtons = (state == true)
            Library:save_settings_auto()
        end
    })

    tab.create_dropdown({
        name = "Button Style",
        flag = "hud_button_style",
        section = "right",
        option = Library.HudButtonStyle or "Card",
        options = { "Card", "Capsule", "Orb" },
        callback = function(val)
            Library:SetHudButtonStyle(val)
        end
    })

    tab.create_slider({
        name = "Button Size",
        flag = "hud_button_size",
        section = "right",
        value = Library.HudButtonSize or 58,
        minimum_value = 40,
        maximum_value = 80,
        suffix = "px",
        callback = function(val)
            Library:SetHudButtonSize(val)
        end
    })

    tab.create_slider({
        name = "Corner Round",
        flag = "hud_button_rounding",
        section = "right",
        value = Library.HudButtonRounding or 16,
        minimum_value = 0,
        maximum_value = 30,
        suffix = "px",
        callback = function(val)
            Library:SetHudButtonRounding(val)
        end
    })

    tab.create_slider({
        name = "Button Fade",
        flag = "hud_button_transparency",
        section = "right",
        value = math.floor((Library.HudButtonTransparency or 0.2) * 100),
        minimum_value = 0,
        maximum_value = 80,
        suffix = "%",
        callback = function(val)
            Library:SetHudButtonTransparency(val / 100)
        end
    })

    tab.create_toggle({
        name = "Button Glow",
        flag = "hud_button_glow",
        noPin = true,
        section = "right",
        enabled = Library.HudGlowEnabled ~= false,
        callback = function(state)
            Library:SetHudGlowEnabled(state)
        end
    })

    tab.create_slider({
        name = "Glow Strength",
        flag = "hud_button_glow_intensity",
        section = "right",
        value = math.floor((Library.HudGlowIntensity or 1) * 100),
        minimum_value = 10,
        maximum_value = 100,
        suffix = "%",
        callback = function(val)
            Library:SetHudGlowIntensity(val / 100)
        end
    })

    tab.create_button({
        name = "Reset Buttons",
        flag = "hud_reset_positions_btn",
        noPin = true,
        section = "right",
        callback = function()
            Library:ResetHudPositions()
            Library:Notify({
                Title = "Reset",
                Content = "Pinned button positions reset",
                Duration = 2,
                Type = "Info"
            })
        end
    })

    tab.create_divider({ section = "middle" })

    tab.create_input({
        name = "Import Config Code",
        flag = "import_config_code",
        section = "middle",
        default = "",
        placeholder = "Paste code or leave blank for clipboard",
        callback = function() end
    })

    tab.create_button({
        name = "Import Config",
        description = "Loads config from code or clipboard",
        noPin = true,
        section = "middle",
        callback = function()
            local saveName = Library.Flags.configname_input
            if saveName == "" or saveName == "None" then saveName = nil end
            Library:ImportConfig(Library.Flags.import_config_code, saveName)
        end
    })

    tab.create_divider({ section = "middle" })

    tab.create_title({ name = "Custom Cursor", section = "left" })

    tab.create_toggle_colorpicker({
        name = "Custom Cursor",
        flag = "custom_cursor_toggle",
        section = "left",
        enabled = Library.Flags.custom_cursor_toggle == true,
        default_color = Color3.fromRGB(255, 255, 255),
        callback = function(v)
            Library:SetCustomCursor(v, Library.Flags.cursor_style or "Sleek Pointer", Library.Flags.cursor_size or 20, Library.Flags.cursor_color or Color3.fromRGB(255, 255, 255), Library.Flags.custom_cursor_url)
        end,
        color_callback = function(col)
            Library.Flags.cursor_color = col
            if Library.Flags.custom_cursor_toggle then
                Library:SetCustomCursor(true, Library.Flags.cursor_style or "Sleek Pointer", Library.Flags.cursor_size or 20, col, Library.Flags.custom_cursor_url)
            end
        end
    })

    tab.create_dropdown({
        name = "Cursor Look",
        flag = "cursor_style",
        section = "left",
        option = "Sleek Pointer",
        options = Library.CursorPresetNames or {
            "Sleek Pointer", "Classic Pointer", "Click Pointer", "Hand Pointer",
            "Navigation", "Text Cursor", "Classic Arrow", "Crosshair", "Target",
            "Locate Scope", "Focus Reticle", "Scan Reticle", "Scan Eye", "Radar",
            "Circle Dot", "Precision Cross", "Dot", "Circle", "Swords", "Skull",
            "Sparkle", "Moon Star", "Custom Image"
        },
        callback = function(val)
            if Library.Flags.custom_cursor_toggle then
                Library:SetCustomCursor(true, val, Library.Flags.cursor_size or 20, Library.Flags.cursor_color or Color3.fromRGB(255, 255, 255), Library.Flags.custom_cursor_url)
            end
        end
    })

    tab.create_slider({
        name = "Cursor Size",
        flag = "cursor_size",
        section = "left",
        value = 20,
        minimum_value = 10,
        maximum_value = 50,
        callback = function(v)
            if Library.Flags.custom_cursor_toggle then
                Library:SetCustomCursor(true, Library.Flags.cursor_style or "Sleek Pointer", v, Library.Flags.cursor_color or Color3.fromRGB(255, 255, 255), Library.Flags.custom_cursor_url)
            end
        end
    })

    tab.create_divider({ section = "left" })

    tab.create_title({ name = "Window Background", section = "left" })

    tab.create_toggle({
        name = "Window Background",
        flag = "window_bg_image_toggle",
        noPin = true,
        section = "left",
        enabled = Library.Flags.window_bg_image_toggle == true,
        callback = function(v)
            Library:SetWindowBg(v, Library.Flags.window_bg_image_url, (Library.Flags.window_bg_transparency or 30) / 100)
        end
    })

    tab.create_slider({
        name = "Background Fade",
        flag = "window_bg_transparency",
        section = "left",
        value = 30,
        minimum_value = 0,
        maximum_value = 90,
        suffix = "%",
        callback = function(v)
            if Library.Flags.window_bg_image_toggle then
                Library:SetWindowBg(true, Library.Flags.window_bg_image_url, v / 100)
            end
        end
    })

    tab.create_title({ name = "Screen Ambience", section = "right" })

    tab.create_toggle({
        name = "Screen Ambience",
        flag = "setting_ambience_enabled",
        noPin = true,
        section = "right",
        enabled = Library.AtmosphereEnabled ~= false,
        tooltip = "Turns screen effects on or off",
        callback = function(val)
            Library:SetAtmosphereEnabled(val)
        end
    })

    tab.create_dropdown({
        name = "Atmosphere",
        flag = "setting_ambience",
        section = "right",
        option = Library.CurrentAtmosphere or "Christmas",
        options = { "Christmas", "Pookie Kitty", "Astral Fog", "Celestial Stardust", "Cyber Grid Sparks", "Autumn Breeze", "None" },
        tooltip = "Picks which screen effect shows",
        callback = function(val)
            Library:SetAtmosphere(val)
        end
    })

    tab.create_slider({
        name = "Ambience Fade",
        flag = "setting_ambience_opacity",
        section = "right",
        value = math.floor((Library.AtmosphereOpacity or 0.35) * 100),
        minimum_value = 10,
        maximum_value = 100,
        step = 5,
        suffix = "%",
        callback = function(val)
            Library:SetAtmosphereOpacity(val / 100)
        end
    })

    tab.create_toggle({
        name = "Only When Open",
        flag = "setting_ambience_hide",
        noPin = true,
        section = "right",
        enabled = Library.AtmosphereVisibleWithUI ~= false,
        tooltip = "Hides screen effect when menu is closed",
        callback = function(val)
            Library:SetAtmosphereVisibleWithUI(val)
        end
    })

    tab.create_divider({ section = "right" })

    tab.create_title({ name = "Community", section = "right" })

    tab.create_button({
        name = "Join Discord",
        description = "Copies link and opens Discord",
        noPin = true,
        section = "right",
        callback = function()
            Library:JoinDiscord("moondiety")
        end
    })

    tab.create_button({
        name = "Check Executor",
        noPin = true,
        section = "right",
        callback = function()
            local caps = Library.Caps or {}
            local exec = (identifyexecutor and identifyexecutor()) or "Unknown"
            local level = Library.IsWeak and "Basic" or "Full"
            Library:Notify({
                Title = "Executor: " .. tostring(exec),
                Content = string.format("Level: %s | Hooks: %s | Memory: %s | Files: %s", level, tostring(caps.hookmetamethod == true), tostring(Library.CanMemoryHack == true), tostring(caps.writefile == true)),
                Duration = 5,
                Type = "Info"
            })
        end
    })

    tab.create_divider({ name = "Custom Links", section = "middle" })

    tab.create_input({
        name = "Cursor Image Link",
        flag = "custom_cursor_url",
        section = "middle",
        placeholder = "rbxassetid:// or direct image link",
        callback = function(v)
            if Library.Flags.custom_cursor_toggle then
                Library:SetCustomCursor(true, Library.Flags.cursor_style or "Custom Image", Library.Flags.cursor_size or 20, Library.Flags.cursor_color or Color3.fromRGB(255, 255, 255), v)
            end
        end
    })

    tab.create_input({
        name = "Background Image Link",
        flag = "window_bg_image_url",
        section = "middle",
        placeholder = "rbxassetid:// or direct image link",
        callback = function(v)
            if Library.Flags.window_bg_image_toggle then
                Library:SetWindowBg(true, v, (Library.Flags.window_bg_transparency or 30) / 100)
            end
        end
    })
end

function Library:GetPinnedButtonIds()
    local out = {}
    for id, entry in pairs(self.ActionButtons or {}) do
        if entry and entry.isPinned == true and entry.btn and entry.btn.Parent and entry.btn.Visible then
            table.insert(out, id)
        end
    end
    table.sort(out)
    return out
end

function Library:ApplyPinnedButtons(list)
    if type(list) ~= "table" or type(self.PinControls) ~= "table" then return end
    local want = {}
    for _, id in ipairs(list) do
        want[tostring(id)] = true
    end
    for id, setFn in pairs(self.PinControls) do
        if type(setFn) == "function" then
            pcall(setFn, want[id] == true, true)
        end
    end
end

function Library:SaveConfig(name)
    name = (type(name) == "string" and name:match("^%s*(.-)%s*$")) or ""
    if name == "" or name == "None" then
        name = (self.ActiveConfig and self.ActiveConfig ~= "" and self.ActiveConfig ~= "None") and self.ActiveConfig or "default"
    end
    local lowerName = name:lower()
    if lowerName == "autoload" or lowerName == "autosave" then
        Library:Notify({
            Title = "Invalid Name",
            Content = "Please pick a different config name",
            Duration = 3,
            Type = "Error"
        })
        return false
    end
    local data = {}
    for flag, value in pairs(self.Flags) do
        local fObj = self.Objects[flag]
        local isLockedFlag = fObj and fObj.isLocked and not self.IsPremium
        if not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" and not isLockedFlag and value ~= nil then
            data[flag] = value
        end
    end
    for flag, obj in pairs(self.Objects) do
        local isLockedFlag = obj.isLocked and not self.IsPremium
        if not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" and not isLockedFlag and obj.GetValue then
            local ok, val = pcall(function() return obj:GetValue() end)
            if ok and val ~= nil then
                data[flag] = val
            end
        end
    end
    for flag, kb in pairs(self.Keybinds) do
        local kbObj = self.Objects[flag]
        local isLockedFlag = kbObj and kbObj.isLocked and not self.IsPremium
        if not SystemSettings[flag] and not isLockedFlag and kb.key and kb.key ~= "" then
            data[flag] = kb.key
        end
    end
    if self.SavePinnedButtons == true then
        data.__pinned_buttons = self:GetPinnedButtonIds()
    end
    local folder = self:GetConfigFolder()
    ensureFolder(folder)
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    local wrote = false
    if ok and Capabilities.writefile then
        wrote = pcall(writefile, folder .. "/" .. name .. ".json", encoded)
    end
    if not ok or not wrote then
        Library:Notify({
            Title = "Save Failed",
            Content = "Could not save config: " .. name,
            Duration = 3,
            Type = "Error"
        })
        return false
    end
    self:SetActiveConfig(name)
    self:RefreshConfigs()
    if self.Flags.autoload_config_toggle then
        self:SetAutoload(name, true)
    end
    Library:Notify({
        Title = "Config Saved",
        Content = "Saved config: " .. name,
        Duration = 3,
        Type = "Success"
    })
    return true
end

function Library:LoadConfig(name)
    name = name or "default"
    local folder = self:GetConfigFolder()
    local path = folder .. "/" .. name .. ".json"
    if not isfile(path) then
        Library:Notify({
            Title = "Config Not Found",
            Content = "No config file for: " .. name,
            Duration = 3,
            Type = "Error"
        })
        return false
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then return false end
    self.isLoadingConfig = true
    local appliedData = {}
    for flag, value in pairs(data) do
        if not SystemSettings[flag] and flag ~= "__pinned_buttons" and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" then
            local obj = self.Objects[flag]
            local lockedObj = obj and obj.isLocked and not self.IsPremium
            if lockedObj then
                if type(value) == "boolean" then
                    self.Flags[flag] = false
                end
                if obj.SetValue then
                    pcall(function() obj:SetValue(false, true) end)
                elseif obj.Set then
                    pcall(function() obj:Set(false, true) end)
                end
            else
                appliedData[flag] = value
                self.Flags[flag] = value
                if obj then
                    if obj.SetValue then
                        pcall(function() obj:SetValue(value, true) end)
                    elseif obj.Set then
                        pcall(function() obj:Set(value, true) end)
                    end
                end
                if self.Keybinds and self.Keybinds[flag] then
                    self:UpdateKeybind(flag, value)
                end
            end
        end
    end
    self.savedFlags = appliedData
    self.isLoadingConfig = false
    if self.SavePinnedButtons == true and type(data.__pinned_buttons) == "table" then
        self:ApplyPinnedButtons(data.__pinned_buttons)
    end
    self:SetActiveConfig(name)
    if self.OnConfigLoaded then
        pcall(self.OnConfigLoaded, name)
    end

    for flag, obj in pairs(self.Objects) do
        if obj and obj.GetValue and not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" then
            if obj.isLocked and not self.IsPremium then
                continue
            end
            local ok, val = pcall(function() return obj:GetValue() end)
            if ok and val ~= nil then
                if obj.callback then
                    task.spawn(function()
                        pcall(obj.callback, val)
                    end)
                elseif obj.SetValue then
                    pcall(function() obj:SetValue(val, false) end)
                end
            end
        end
    end

    Library:Notify({
        Title = "Config Loaded",
        Content = "Loaded config: " .. name,
        Duration = 3,
        Type = "Success"
    })
    return true
end

function Library:ListConfigs()
    local folder = self:GetConfigFolder()
    local list = {}
    local seen = {}
    if isfolder(folder) then
        local ok, files = pcall(listfiles, folder)
        if ok and type(files) == "table" then
            for _, file in ipairs(files) do
                local fileName = tostring(file):match("([^/\\]+)%.json$")
                if fileName then
                    local lower = fileName:lower()
                    if lower ~= "autoload" and lower ~= "autosave" and not seen[fileName] then
                        seen[fileName] = true
                        table.insert(list, fileName)
                    end
                end
            end
        end
    end
    table.sort(list)
    return list
end

function Library:DeleteConfig(name)
    name = name or "default"
    local folder = self:GetConfigFolder()
    local path = folder .. "/" .. name .. ".json"
    if isfile(path) then pcall(delfile, path) end
    if self.ActiveConfig == name then
        self:SetActiveConfig("None")
    end
    local autoCfg, autoEnabled = self:GetAutoload()
    if autoCfg == name then
        if isfile(folder .. "/autoload.json") then
            pcall(delfile, folder .. "/autoload.json")
        end
        self:SetAutoload("None", false)
    end
    self:RefreshConfigs()
    Library:Notify({
        Title = "Config Deleted",
        Content = "Deleted config: " .. name,
        Duration = 3,
        Type = "Info"
    })
end

function Library:ExportConfig(name)
    local data = {}
    local usedFile = false
    if type(name) == "string" and name ~= "" and name ~= "None" then
        local path = self:GetConfigFolder() .. "/" .. name .. ".json"
        if isfile and readfile and isfile(path) then
            local ok, decoded = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
            if ok and type(decoded) == "table" then
                data = decoded
                usedFile = true
            end
        end
    end
    if not usedFile then
        for flag, value in pairs(self.Flags) do
            if not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" and value ~= nil then
                data[flag] = value
            end
        end
        for flag, obj in pairs(self.Objects) do
            if not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" and obj.GetValue then
                local ok, val = pcall(function() return obj:GetValue() end)
                if ok and val ~= nil then
                    data[flag] = val
                end
            end
        end
        for flag, kb in pairs(self.Keybinds) do
            if not SystemSettings[flag] and kb.key and kb.key ~= "" then
                data[flag] = kb.key
            end
        end
        if self.SavePinnedButtons == true then
            data.__pinned_buttons = self:GetPinnedButtonIds()
        end
    end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok or type(encoded) ~= "string" then
        Library:Notify({
            Title = "Copy Failed",
            Content = "Could not copy config code",
            Duration = 3,
            Type = "Error"
        })
        return nil
    end
    local clipFn = copyclipboard or setclipboard or toclipboard
    if type(clipFn) == "function" then
        pcall(clipFn, encoded)
    end
    Library:Notify({
        Title = "Copied",
        Content = "Config code copied to clipboard",
        Duration = 3,
        Type = "Success"
    })
    return encoded
end

function Library:ImportConfig(rawCode, saveName)
    local code = type(rawCode) == "string" and rawCode:match("^%s*(.-)%s*$") or ""
    if code == "" or not code:find("^%s*{") then
        local fromInput = type(self.Flags.configname_input) == "string" and self.Flags.configname_input:match("^%s*(.-)%s*$") or ""
        if fromInput:find("^{") then
            code = fromInput
        elseif type(getclipboard) == "function" then
            local okClip, clipStr = pcall(getclipboard)
            if okClip and type(clipStr) == "string" then
                code = clipStr:match("^%s*(.-)%s*$")
            end
        end
    end
    if code == "" or not code:find("^{") then
        Library:Notify({
            Title = "Paste Config",
            Content = "Paste the config code into the Config Name box first",
            Duration = 3,
            Type = "Warning"
        })
        return false
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(code) end)
    if not ok or type(data) ~= "table" then
        Library:Notify({
            Title = "Invalid Code",
            Content = "That config code is broken or invalid",
            Duration = 3,
            Type = "Error"
        })
        return false
    end
    self.isLoadingConfig = true
    local appliedData = {}
    for flag, value in pairs(data) do
        if not SystemSettings[flag] and flag ~= "__pinned_buttons" and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" then
            local obj = self.Objects[flag]
            local lockedObj = obj and obj.isLocked and not self.IsPremium
            if lockedObj then
                if type(value) == "boolean" then
                    self.Flags[flag] = false
                end
                if obj.SetValue then
                    pcall(function() obj:SetValue(false, true) end)
                elseif obj.Set then
                    pcall(function() obj:Set(false, true) end)
                end
            else
                appliedData[flag] = value
                self.Flags[flag] = value
                if obj then
                    if obj.SetValue then
                        pcall(function() obj:SetValue(value, true) end)
                    elseif obj.Set then
                        pcall(function() obj:Set(value, true) end)
                    end
                end
                if self.Keybinds and self.Keybinds[flag] then
                    self:UpdateKeybind(flag, value)
                end
            end
        end
    end
    self.savedFlags = appliedData
    self.isLoadingConfig = false
    if self.SavePinnedButtons == true and type(data.__pinned_buttons) == "table" then
        self:ApplyPinnedButtons(data.__pinned_buttons)
    end
    for flag, obj in pairs(self.Objects) do
        if obj and obj.GetValue and not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" then
            if obj.isLocked and not self.IsPremium then
                continue
            end
            local okVal, val = pcall(function() return obj:GetValue() end)
            if okVal and val ~= nil and obj.callback then
                task.spawn(function()
                    pcall(obj.callback, val)
                end)
            end
        end
    end
    if self.Objects.configname_input and self.Objects.configname_input.ClearInput and tostring(self.Flags.configname_input or ""):find("^{") then
        pcall(function() self.Objects.configname_input:ClearInput() end)
    end
    if type(saveName) == "string" and saveName ~= "" then
        self:SaveConfig(saveName)
    else
        Library:Notify({
            Title = "Loaded",
            Content = "Config code loaded",
            Duration = 3,
            Type = "Success"
        })
    end
    return true
end

function Library:GetAutoload()
    local selfObj = (self and type(self) == "table") and self or Library
    local folder = selfObj:GetConfigFolder()
    local path = folder .. "/autoload.json"
    if not isfile(path) then
        return "", false
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if ok and type(data) == "table" then
        local cfg = tostring(data.config or "")
        if cfg == "true" or cfg == "false" then
            local list = selfObj:ListConfigs()
            if #list > 0 and list[1] ~= "None" then
                cfg = list[1]
            else
                cfg = "default"
            end
        end
        local isEnabled = (data.enabled == true) and (cfg ~= "" and cfg ~= "None")
        return cfg, isEnabled
    end
    return "", false
end

function Library:SetAutoload(nameOrEnabled, enabledOrName)
    local selfObj = (self and type(self) == "table") and self or Library
    local folder = selfObj:GetConfigFolder()
    ensureFolder(folder)

    local targetName = nil
    local targetEnabled = nil

    if type(nameOrEnabled) == "boolean" then
        targetEnabled = nameOrEnabled
        if type(enabledOrName) == "string" and enabledOrName ~= "" and enabledOrName ~= "None" and enabledOrName ~= "true" and enabledOrName ~= "false" then
            targetName = enabledOrName
        end
    elseif type(enabledOrName) == "boolean" then
        targetEnabled = enabledOrName
        if type(nameOrEnabled) == "string" and nameOrEnabled ~= "" and nameOrEnabled ~= "None" and nameOrEnabled ~= "true" and nameOrEnabled ~= "false" then
            targetName = nameOrEnabled
        end
    elseif type(nameOrEnabled) == "string" then
        if nameOrEnabled ~= "" and nameOrEnabled ~= "None" and nameOrEnabled ~= "true" and nameOrEnabled ~= "false" then
            targetName = nameOrEnabled
            targetEnabled = true
        else
            targetName = "default"
            targetEnabled = false
        end
    end

    if targetEnabled == nil then
        targetEnabled = false
    end

    if not targetName or targetName == "" or targetName == "None" or targetName == "true" or targetName == "false" then
        local curCfg, curEnabled = selfObj:GetAutoload()
        if curCfg and curCfg ~= "" and curCfg ~= "None" and curCfg ~= "true" and curCfg ~= "false" then
            targetName = curCfg
        elseif selfObj.ActiveConfig and selfObj.ActiveConfig ~= "" and selfObj.ActiveConfig ~= "None" then
            targetName = selfObj.ActiveConfig
        elseif selfObj.Flags and selfObj.Flags.configname_input and selfObj.Flags.configname_input ~= "" and selfObj.Flags.configname_input ~= "None" then
            targetName = selfObj.Flags.configname_input
        else
            targetName = "default"
        end
    end

    local payload = {
        enabled = (targetEnabled == true),
        config = tostring(targetName)
    }

    local ok, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if ok then
        pcall(writefile, folder .. "/autoload.json", encoded)
    end
    selfObj.Flags.autoload_config_toggle = payload.enabled
    local toggleObj = selfObj.Objects.autoload_config_toggle
    if toggleObj and toggleObj.GetValue and toggleObj:GetValue() ~= payload.enabled then
        pcall(function() toggleObj:SetValue(payload.enabled, true) end)
    end
end

function Library:LoadAutoload()
    local selfObj = (self and type(self) == "table") and self or Library
    local cfg, isEnabled = selfObj:GetAutoload()
    if isEnabled and cfg ~= "" and cfg ~= "None" then
        local loaded = selfObj:LoadConfig(cfg)
        if loaded then
            selfObj:SetActiveConfig(cfg)
        else
            selfObj:SetActiveConfig("None")
        end
    else
        selfObj:SetActiveConfig("None")
    end
    local toggleObj = selfObj.Objects.autoload_config_toggle
    if toggleObj and toggleObj.SetValue then
        pcall(function() toggleObj:SetValue(isEnabled, true) end)
    end
end

function Library:GetAutosave()
    local selfObj = (self and type(self) == "table") and self or Library
    local folder = selfObj:GetConfigFolder()
    local path = folder .. "/autosave.json"
    if not isfile(path) then
        return selfObj.DefaultAutoSave == true
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if ok and type(data) == "table" and data.enabled ~= nil then
        return data.enabled == true
    end
    return selfObj.DefaultAutoSave == true
end

function Library:SetAutosave(enabled)
    local selfObj = (self and type(self) == "table") and self or Library
    local folder = selfObj:GetConfigFolder()
    ensureFolder(folder)
    local state = enabled and true or false
    local payload = {
        enabled = state
    }
    local ok, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if ok then
        pcall(writefile, folder .. "/autosave.json", encoded)
    end
    selfObj.Flags.autosave_config_toggle = state
    local toggleObj = selfObj.Objects.autosave_config_toggle
    if toggleObj and toggleObj.GetValue and toggleObj:GetValue() ~= state then
        pcall(function() toggleObj:SetValue(state, true) end)
    end
    if state then
        selfObj:save_flags()
    end
end

if not Library.SavedSettings then
    Library.SavedSettings = {}
end

function Library:disconnect()
    cleanupAtmosphere()
    if CursorConn then
        pcall(function() CursorConn:Disconnect() end)
        CursorConn = nil
    end
    if CursorGui then
        pcall(function() CursorGui:Destroy() end)
        CursorGui = nil
        CursorDot = nil
    end
    pcall(function() UserInputService.MouseIconEnabled = true end)
    for index, connection in ipairs(Library.connections) do
        pcall(function() connection:Disconnect() end)
        Library.connections[index] = nil
    end
    if Library.HudGui then
        pcall(function() Library.HudGui:Destroy() end)
        Library.HudGui = nil
    end
    Library.ActionButtons = {}
end

function Library:Unload()
    if Library.Unloading then return end
    Library.Unloading = true
    if not isDualWindow then
        if genv then
            genv._MoondietyLoaderActive = nil
        end
        if shared then
            shared._MoondietyLoaderActive = nil
        end
    end

    for flag, value in pairs(Library.Flags or {}) do
        if value == true and not SystemSettings[flag] then
            Library.Flags[flag] = false
        end
    end

    for flag, obj in pairs(Library.Objects or {}) do
        if obj and not SystemSettings[flag] and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" then
            if type(obj.SetValue) == "function" then
                pcall(function()
                    local current = type(obj.GetValue) == "function" and obj:GetValue() or nil
                    if current == true then
                        obj:SetValue(false)
                    end
                end)
            elseif type(obj.Set) == "function" then
                pcall(function()
                    local current = type(obj.GetValue) == "function" and obj:GetValue() or nil
                    if current == true or current == nil then
                        obj:Set(false)
                    end
                end)
            end
        end
    end

    for flag, keybind in pairs(Library.Keybinds or {}) do
        if keybind and not SystemSettings[flag] and type(keybind.toggle) == "function" then
            pcall(function()
                if keybind.getState and keybind.getState() == true then
                    keybind.toggle(false)
                end
            end)
        end
    end

    Library:disconnect()
    for k, snd in pairs(sfxCache) do
        pcall(function() if snd and snd.Parent then snd:Destroy() end end)
        sfxCache[k] = nil
    end
    if Library.HudGui then
        pcall(function() Library.HudGui:Destroy() end)
        Library.HudGui = nil
    end
    Library.ActionButtons = {}
    if Library.core then
        pcall(function() Library.core:Destroy() end)
        Library.core = nil
    end
end

function Library:clear()
    Library.Unloading = false
    Library:disconnect()
    Library.Keybinds = {}
    if Library.HudGui then
        pcall(function() Library.HudGui:Destroy() end)
        Library.HudGui = nil
    end
    Library.ActionButtons = {}
    local parentGui = getSafeGuiParent()
    for _, object in ipairs(parentGui:GetChildren()) do
        if isDualWindow then
            if object.Name == "MoondietyUniversal" or object.Name == "MoondietyUniversalHUD" then
                pcall(function() object:Destroy() end)
            end
        else
            if object.Name == "Moondiety" or object.Name == "MoondietyHUD" or object.Name == "MoondietyCursor" then
                pcall(function() object:Destroy() end)
            end
        end
    end
end

function Library:exist()
    if not Library.core then return end
    if not Library.core.Parent then return end
    return true
end

local saveSettingsPending = false
function Library:save_settings_auto()
    if Library.Unloading then return end
    if saveSettingsPending then return end
    saveSettingsPending = true
    task.delay(0.25, function()
        saveSettingsPending = false
        if Library.Unloading then return end
        Library:SaveSettings()
    end)
end

local savePending = false
local function doSave()
    if Library.Unloading then return end
    if not Library.exist() then return end
    if not Library:GetAutosave() then return end
    local data = {}
    for flag, value in pairs(Library.Flags) do
        local fObj = Library.Objects[flag]
        local isLockedFlag = fObj and fObj.isLocked and not Library.IsPremium
        if not SystemSettings[flag] and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "savedconfigs" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" and not isLockedFlag and value ~= nil then
            data[flag] = value
        end
    end
    for flag, obj in pairs(Library.Objects) do
        local isLockedFlag = obj.isLocked and not Library.IsPremium
        if flag ~= "savedconfigs" and flag ~= "configname_input" and flag ~= "import_config_code" and flag ~= "autoload_config_toggle" and flag ~= "autosave_config_toggle" and not SystemSettings[flag] and not isLockedFlag and obj.GetValue then
            local ok, value = pcall(function() return obj:GetValue() end)
            if ok and value ~= nil then data[flag] = value end
        end
    end
    for flag, kb in pairs(Library.Keybinds) do
        local kbObj = Library.Objects[flag]
        local isLockedFlag = kbObj and kbObj.isLocked and not Library.IsPremium
        if not SystemSettings[flag] and not isLockedFlag and kb.key and kb.key ~= "" then
            data[flag] = kb.key
        end
    end
    if Library.Container and Library.Container.Parent then data.__ui_position = {x = Library.Container.Position.X.Scale, xo = Library.Container.Position.X.Offset, y = Library.Container.Position.Y.Scale, yo = Library.Container.Position.Y.Offset} end
    if Library.SavePinnedButtons == true then
        data.__pinned_buttons = Library:GetPinnedButtonIds()
    end
    if Library.KeybindListFrame and Library.KeybindListFrame.Parent then data.__keybind_position = {x = Library.KeybindListFrame.Position.X.Scale, xo = Library.KeybindListFrame.Position.X.Offset, y = Library.KeybindListFrame.Position.Y.Scale, yo = Library.KeybindListFrame.Position.Y.Offset} end
    if Library.IslandFrame and Library.IslandFrame.Parent then
        local savedIslandPosition = Library.IslandCompactPosition or Library.IslandFrame.Position
        data.__island_position = {x = savedIslandPosition.X.Scale, xo = savedIslandPosition.X.Offset, y = savedIslandPosition.Y.Scale, yo = savedIslandPosition.Y.Offset}
    end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok then return end
    local dataFolder = ROOT_FOLDER .. "/Data"
    ensureFolder(dataFolder)
    pcall(writefile, dataFolder .. "/" .. game.GameId .. ".json", encoded)
    Library.savedFlags = data
    if Library.ActiveConfig and Library.ActiveConfig ~= "None" and Library.ActiveConfig ~= "" then
        local cfgFolder = Library:GetConfigFolder()
        ensureFolder(cfgFolder)
        pcall(writefile, cfgFolder .. "/" .. Library.ActiveConfig .. ".json", encoded)
    end
end

function Library.save_flags(selfOrFlag, flagOrNil)
    if Library.Unloading or Library.isLoadingConfig then return end
    local flag = (type(selfOrFlag) == "string") and selfOrFlag or ((type(flagOrNil) == "string") and flagOrNil or nil)
    if flag and SystemSettings[flag] then
        Library:save_settings_auto()
        return
    end
    if not Library:GetAutosave() then return end
    if savePending then return end
    savePending = true
    task.delay(0.25, function()
        savePending = false
        doSave()
    end)
end
Library.SaveFlags = Library.save_flags

function Library.load_flags(selfOrNil)
    if not Library:GetAutosave() then
        Library.savedFlags = {}
        return
    end
    local dataFolder = ROOT_FOLDER .. "/Data"
    local path = dataFolder .. "/" .. game.GameId .. ".json"
    if not isfile(path) then
        Library.savedFlags = {}
        return
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
    if not ok or type(data) ~= "table" then
        Library.savedFlags = {}
        return
    end
    data["savedconfigs"] = nil
    data["configname_input"] = nil
    data["autoload_config_toggle"] = nil
    data["autosave_config_toggle"] = nil
    Library.savedFlags = data
end
Library.LoadFlags = Library.load_flags

Library.load_flags()
Library.clear()

function Library:visible()
    if Library.setHidden then
        Library.setHidden(not Library.hidden)
    end
end

function Library:SetScale(scale)
    scale = math.clamp(tonumber(scale) or 1, 0.4, 1.4)
    Library.UIScale = scale
    if Library.ApplyResponsiveScale then
        Library.ApplyResponsiveScale(true)
    elseif Library.ContainerScale and not Library.hidden then
        TweenService:Create(Library.ContainerScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = scale}):Play()
    end
    self:save_settings_auto()
end

function Library:SetFontScale(scale)
    scale = math.clamp(tonumber(scale) or 1, 0.75, 1.3)
    Library.FontScale = scale
    local roots = { Library.core, Library.HudGui }
    for _, root in ipairs(roots) do
        if root and root.Parent then
            for _, d in ipairs(root:GetDescendants()) do
                local baseSize = d:GetAttribute("BaseTextSize")
                if type(baseSize) == "number" then
                    d.TextSize = math.clamp(math.floor(baseSize * scale + 0.5), 7, 42)
                end
            end
        end
    end
    if Library.RefreshHeaderTierLayout then
        pcall(Library.RefreshHeaderTierLayout)
    end
    self:save_settings_auto()
end

function Library:SetIslandVisible(state)
    Library.IslandEnabled = state
    if Library.IslandFrame then
        Library.IslandFrame.Visible = state and Library.hidden
        if state and Library.hidden and (Library.IslandStyle == "Always Show" or Library.IslandStyle == "Always Expanded") and Library.SetIslandExpanded then
            Library.SetIslandExpanded(true)
        end
    end
end

function Library:SetIslandStyle(style)
    Library.IslandStyle = style
    if Library.IslandFrame and Library.IslandFrame.Visible and Library.SetIslandExpanded then
        if style == "Always Show" or style == "Always Expanded" then
            Library.SetIslandExpanded(true)
        else
            Library.SetIslandExpanded(false)
        end
    end
end

function Library:SetIslandDraggable(enabled)
    Library.IslandDraggable = (enabled ~= false)
end

function Library:ResetIslandPosition()
    Library.IslandCompactPosition = UDim2.new(0.5, 0, 0, 14)
    if Library.IslandFrame then
        TweenService:Create(Library.IslandFrame, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0.5, 0, 0, 14),
            AnchorPoint = Vector2.new(0.5, 0)
        }):Play()
    end
    self:save_flags("__island_position")
end

function Library:ResetToggleBarPosition()
    if Library.ToggleBarBtn then
        TweenService:Create(Library.ToggleBarBtn, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 16, 0.5, 0),
            AnchorPoint = Vector2.new(0, 0.5)
        }):Play()
    end
    if Library.NotchBarBtn then
        TweenService:Create(Library.NotchBarBtn, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0.5, 0, 0, 0),
            AnchorPoint = Vector2.new(0.5, 0)
        }):Play()
    end
end

function Library:SetWatermarkVisible(state)
    Library.WatermarkEnabled = state
    if Library.WatermarkFrame then
        Library.WatermarkFrame.Visible = state
    end
end

function Library:SetKeybindListVisible(state)
    local visible = (state == true)
    Library.KeybindListEnabled = visible
    local mode = Library.HudMode or ((Library.IsMobile or IsMobile) and "None" or "Keybind HUD Only")
    local hasButtons = (mode == "Both" or mode == "Floating Buttons Only")
    if Library.FloatingButtonsVisible == false then
        hasButtons = false
    elseif Library.FloatingButtonsVisible == true then
        hasButtons = true
    end
    local nextMode
    if visible and hasButtons then
        nextMode = "Both"
    elseif visible then
        nextMode = "Keybind HUD Only"
    elseif hasButtons then
        nextMode = "Floating Buttons Only"
    else
        nextMode = "None"
    end
    Library.HudMode = nextMode
    if Library.Objects and Library.Objects["keybind_hud_toggle"] and Library.Objects["keybind_hud_toggle"].SetValue then
        if Library.Objects["keybind_hud_toggle"]:GetValue() ~= visible then
            Library.Objects["keybind_hud_toggle"]:SetValue(visible, true)
        end
    end
    if Library.Objects and Library.Objects["hud_display_mode"] and Library.Objects["hud_display_mode"].SetValue then
        if Library.Objects["hud_display_mode"]:GetValue() ~= nextMode then
            Library.Objects["hud_display_mode"]:SetValue(nextMode, true)
        end
    end
    Library:UpdateHudVisibility()
end

function Library:UpdateToggleBarVisibility()
    local isMobileUser = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile
    local enabled = Library.ToggleBarEnabled == true and Library.ToggleBarStyle ~= "Disabled"
    local platform = Library.ToggleBarPlatform or "Both"
    local style = Library.ToggleBarStyle or "Floating Button"
    local platformMatches = platform == "Both"
    if platform == "Mobile Only" or platform == "Mobile" then
        platformMatches = isMobileUser
    elseif platform == "PC Only" then
        platformMatches = not isMobileUser
    end
    local active = enabled and platformMatches
    if Library.ToggleBarBtn then
        Library.ToggleBarBtn.Visible = active and (style == "Floating Button")
    end
    if Library.NotchBarBtn then
        Library.NotchBarBtn.Visible = active and (style == "Top Notch")
    end
end

function Library:SetToggleBarVisible(state)
    Library.ToggleBarEnabled = (state == true)
    Library:UpdateToggleBarVisibility()
    if not Library.ToggleBarEnabled then
        if Library.ToggleBarBtn then Library.ToggleBarBtn.Visible = false end
        if Library.NotchBarBtn then Library.NotchBarBtn.Visible = false end
    end
end

function Library:SetToggleBarStyle(style)
    Library.ToggleBarStyle = style
    Library:UpdateToggleBarVisibility()
end

function Library:SetToggleBarPlatform(platform)
    Library.ToggleBarPlatform = platform
    Library:UpdateToggleBarVisibility()
end

local hasFinishedLoading = false
function Library:FinishLoading()
    if hasFinishedLoading then return end
    hasFinishedLoading = true
    self:LoadSettings()
    self:LoadAutoload()
    if self.CheckFirstTimeLanguagePrompt then
        self:CheckFirstTimeLanguagePrompt()
    end
end


local function buildUserAvatar(parent, premium)
        local image = new("ImageLabel", {
            Name = "Avatar",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 8, 0.5, 0),
            Size = UDim2.new(0, 34, 0, 34),
            BackgroundColor3 = Color3.fromRGB(18, 19, 24),
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=100&h=100",
            ZIndex = 21,
        }, parent)
        corner(image, 8)
        local imageStroke = stroke(image, premium and (genv.accent or Color3.fromRGB(168, 85, 247)) or Color3.fromRGB(44, 46, 58), 1, premium and 0.2 or 0.6)
        Library.UserAvatar = image
        Library.UserAvatarStroke = imageStroke

        local dot = new("Frame", {
            Name = "StatusDot",
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, 1, 1, 1),
            Size = UDim2.new(0, 9, 0, 9),
            BackgroundColor3 = premium and (genv.accent or Color3.fromRGB(168, 85, 247)) or Color3.fromRGB(34, 197, 94),
            BorderSizePixel = 0,
            ZIndex = 23,
        }, image)
        corner(dot, 5)
        stroke(dot, genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29), 1.5, 0)
        Library.UserAvatarStatusDot = dot
        return image, dot
    end


local function buildUserCard(parent, attachTooltip)
    local userCard = new("TextButton", {
        Name = "UserCard",
        BackgroundColor3 = genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Position = UDim2.new(0, 10, 1, -68),
        Size = UDim2.new(0.21, -10, 0, 56),
        ZIndex = 20,
    }, parent)
    table.insert(genv.UIElements, userCard)
    userCard.Visible = false
    userCard.Size = UDim2.new(0, 0, 0, 0)
    corner(userCard, 9)
    local userCardStroke = stroke(userCard, genv.uiline or Color3.fromRGB(36, 38, 48), 1, 0.5)

    buildUserAvatar(userCard, Library.IsPremium == true)
    TweenService:Create(Library.UserAvatarStatusDot, TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
        BackgroundTransparency = 0.45,
    }):Play()

    new("TextLabel", {
        Name = "NickLabel",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 50, 0.35, 0),
        Size = UDim2.new(1, -72, 0, 16),
        FontFace = font(Enum.FontWeight.Bold),
        TextColor3 = Color3.fromRGB(242, 244, 250),
        TextSize = 12,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = LocalPlayer.DisplayName,
        ZIndex = 21,
    }, userCard)
    userCard:FindFirstChild("NickLabel"):SetAttribute("ThemeText", true)
    userCard:FindFirstChild("NickLabel"):SetAttribute("SkipTranslate", true)
    table.insert(genv.UIElements, userCard:FindFirstChild("NickLabel"))

    new("TextLabel", {
        Name = "UserLabel",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 50, 0.65, 0),
        Size = UDim2.new(1, -72, 0, 14),
        FontFace = font(Enum.FontWeight.Regular),
        TextColor3 = Color3.fromRGB(145, 150, 165),
        TextSize = 11,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "@" .. LocalPlayer.Name,
        ZIndex = 21,
    }, userCard)
    userCard:FindFirstChild("UserLabel"):SetAttribute("ThemeText", true)
    userCard:FindFirstChild("UserLabel"):SetAttribute("SkipTranslate", true)
    table.insert(genv.UIElements, userCard:FindFirstChild("UserLabel"))

    new("ImageLabel", {
        Name = "UserChevron",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.new(0, 12, 0, 12),
        BackgroundTransparency = 1,
        Image = "rbxassetid://92473583511724",
        ImageColor3 = Color3.fromRGB(120, 124, 138),
        ZIndex = 21,
    }, userCard)

    userCard.MouseEnter:Connect(function()
        local baseCol = genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29)
        TweenService:Create(userCard, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {BackgroundColor3 = baseCol:lerp(WHITE, 0.08)}):Play()
        if userCardStroke then
            TweenService:Create(userCardStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.2}):Play()
        end
        TweenService:Create(userCard:FindFirstChild("UserChevron"), TweenInfo.new(0.2, Enum.EasingStyle.Back), {Position = UDim2.new(1, -7, 0.5, 0), ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
    end)

    userCard.MouseLeave:Connect(function()
        local baseCol = genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29)
        TweenService:Create(userCard, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {BackgroundColor3 = baseCol}):Play()
        if userCardStroke then
            TweenService:Create(userCardStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(36, 38, 48), Transparency = 0.5}):Play()
        end
        TweenService:Create(userCard:FindFirstChild("UserChevron"), TweenInfo.new(0.2, Enum.EasingStyle.Quint), {Position = UDim2.new(1, -10, 0.5, 0), ImageColor3 = Color3.fromRGB(120, 124, 138)}):Play()
    end)

    attachTooltip(userCard, "@" .. LocalPlayer.Name)

    task.spawn(function()
        local ok, content = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and content then Library.UserAvatar.Image = content end
    end)

    return userCard, userCardStroke
end

function Library.new(selfOrOpts, options)
    syncSupportedGamesFromLoader()
    Library:clear()
    Library:disconnect()
    if genv and isDualWindow then
        genv._MoondietyDualWindow = nil
    end
    hasFinishedLoading = false
    local opts = (type(selfOrOpts) == "table" and selfOrOpts ~= Library) and selfOrOpts or (type(options) == "table" and options or {})
    options = opts
    if opts.AutoSave ~= nil then
        Library.DefaultAutoSave = (opts.AutoSave == true)
    end
    Library.load_flags()
    local openInfoModal, closeInfoModal
    local isInfoModalOpen = false
    local screen = new("ScreenGui", {
        Name = isDualWindow and "MoondietyUniversal" or "Moondiety",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    screen.Parent = getSafeGuiParent()
    Library.core = screen
    if isDualWindow then
        genv.CloseUiUniversal = screen
    else
        genv.CloseUi = screen
    end
    screen.Destroying:Connect(function()
        Library:disconnect()
        if Library.HudGui then
            pcall(function() Library.HudGui:Destroy() end)
            Library.HudGui = nil
        end
        Library.ActionButtons = {}
    end)

    local atmosphereHolder = new("Frame", {
        Name = "AtmosphereHolder",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 2,
        Active = false,
        ClipsDescendants = false,
    }, screen)
    Library.AtmosphereHolder = atmosphereHolder

    local savedAtmo = (type(Library.SavedSettings) == "table" and Library.SavedSettings.setting_ambience_custom == true) and Library.SavedSettings.setting_ambience or nil
    local defaultAtmo = savedAtmo or opts.Atmosphere or "Christmas"
    if defaultAtmo == "Spooky Halloween" then
        defaultAtmo = "Celestial Stardust"
    elseif defaultAtmo == "Moondiety Astral" then
        defaultAtmo = "Pookie Kitty"
    elseif defaultAtmo == "Snowy Christmas" or defaultAtmo == "Frost Snowfall" or defaultAtmo == "Winter Wonderland" then
        defaultAtmo = "Christmas"
    end

    local isMobileUser = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile
    if opts.KeybindListEnabled ~= nil then
        Library.KeybindListEnabled = opts.KeybindListEnabled
    else
        Library.KeybindListEnabled = not isMobileUser
    end
    local baseW = isMobileUser and 580 or 660
    local baseH = isMobileUser and 365 or 395
    local fullSize = UDim2.fromOffset(baseW, baseH)

    local MainHolder = new("Frame", {
        Name = "MainHolder",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = isDualWindow and UDim2.new(0.5, 28, 0.5, 28) or UDim2.new(0.5, 0, 0.5, 0),
        Size = fullSize,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 10,
    }, screen)
    Library.MainHolder = MainHolder
    Library.Container = MainHolder

    local mainScale = new("UIScale", {
        Scale = 1,
    }, MainHolder)
    Library.ContainerScale = mainScale
    local kbWasDragged = false
    Library.ApplyResponsiveScale = function(animated)
        local vp = screen.AbsoluteSize
        if vp.X <= 1 or vp.Y <= 1 then
            local cam = workspace.CurrentCamera
            vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        end
        local userScale = math.clamp(tonumber(Library.UIScale) or 1, 0.4, 1.4)
        local maxFit = math.max(0.28, math.min((vp.X * 0.94) / baseW, (vp.Y * 0.88) / baseH))
        local isSmallScreen = (vp.X < 920) or (vp.Y < 540) or (vp.X < vp.Y)
        local autoFit = isSmallScreen
            and math.min(maxFit, 1)
            or math.min(maxFit, math.clamp(math.min(vp.X / 1500, vp.Y / 880), 0.85, 1.18))
        local targetMain = math.clamp(autoFit * userScale, 0.25, maxFit)
        local hudAuto = isSmallScreen and math.clamp(math.min(vp.X / 960, vp.Y / 560), 0.45, 0.85) or 1
        local targetHud = math.clamp(hudAuto * math.clamp(userScale, 0.65, 1.2), 0.42, 1.25)

        if animated and not Library.hidden then
            TweenService:Create(mainScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = targetMain}):Play()
        else
            mainScale.Scale = targetMain
        end
        if Library.KeybindListScale then Library.KeybindListScale.Scale = targetHud end
        if Library.WatermarkScale then Library.WatermarkScale.Scale = targetHud end
        if Library.IslandScale then Library.IslandScale.Scale = targetHud end
        if Library.KeybindListFrame and not kbWasDragged then
            Library.KeybindListFrame.Position = UDim2.new(1, -(math.floor(224 * targetHud) + 14), 0.45, -100)
        end
    end
    Library.ApplyResponsiveScale(false)
    bind(screen:GetPropertyChangedSignal("AbsoluteSize"), function()
        Library.ApplyResponsiveScale(false)
    end)
    if workspace.CurrentCamera then
        bind(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
            Library.ApplyResponsiveScale(false)
        end)
    end

    local Shadow = new("ImageLabel", {
        Name = "Shadow",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(1, 48, 1, 48),
        ZIndex = 0,
        Image = "rbxassetid://17290899982",
        ImageColor3 = genv.shadowcolor or Color3.fromRGB(0, 0, 0),
    }, MainHolder)
    table.insert(genv.UIElements, Shadow)

    local Container = new("Frame", {
        Name = "Container",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(19, 20, 24),
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 2,
    }, MainHolder)
    table.insert(genv.UIElements, Container)
    corner(Container, 20)

    local WindowBgImage = new("ImageLabel", {
        Name = "WindowBgImage",
        Size = UDim2.new(1, 0, 1, 0),
        Position = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1,
        Image = (defaultMainBgId ~= "") and ("rbxassetid://" .. defaultMainBgId) or "",
        ImageColor3 = (defaultMainBgId ~= "") and (genv.accent or Color3.fromRGB(239, 68, 68)):lerp(WHITE, 0.35) or WHITE,
        ImageTransparency = (defaultMainBgId ~= "") and 0.22 or 0.3,
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 1,
        Visible = (defaultMainBgId ~= ""),
    }, Container)
    if defaultMainBgId ~= "" then
        WindowBgImage:SetAttribute("IsDefaultMainBg", true)
    end
    corner(WindowBgImage, 20)
    Library.WindowBgImage = WindowBgImage
    applyAtmosphere(defaultAtmo)
    local containerStroke = stroke(Container, genv.uiline or Color3.fromRGB(34, 35, 42), 1, 0.5)

    local containerGlowLine = new("Frame", {
        Name = "ContainerGlowLine",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        Size = UDim2.new(0.7, 0, 0, 1),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, Container)
    new("UIGradient", {
        Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, genv.accent or Color3.fromRGB(168, 85, 247)),
            ColorSequenceKeypoint.new(0.5, WHITE),
            ColorSequenceKeypoint.new(1, genv.accent or Color3.fromRGB(168, 85, 247)),
        },
        Transparency = NumberSequence.new{
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.5, 0.3),
            NumberSequenceKeypoint.new(1, 1),
        },
    }, containerGlowLine)

    Container.MouseEnter:Connect(function()
        if containerStroke then
            TweenService:Create(containerStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.2}):Play()
        end
        TweenService:Create(containerGlowLine, TweenInfo.new(0.28, Enum.EasingStyle.Quint), {BackgroundTransparency = 0.2}):Play()
    end)
    Container.MouseLeave:Connect(function()
        if containerStroke then
            TweenService:Create(containerStroke, TweenInfo.new(0.35, Enum.EasingStyle.Quint), {Color = genv.uiline or Color3.fromRGB(34, 35, 42), Transparency = 0.5}):Play()
        end
        TweenService:Create(containerGlowLine, TweenInfo.new(0.35, Enum.EasingStyle.Quint), {BackgroundTransparency = 0.5}):Play()
    end)

    local Top = new("Frame", {
        Name = "Top",
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 52),
        ZIndex = 99,
        Active = true,
    }, Container)

    local topDivider = new("Frame", {
        Name = "TopDivider",
        Position = UDim2.new(0, 12, 1, -1),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        ZIndex = 99,
    }, Top)
    Library.TopDivider = topDivider

    local positionX = 0.0938254446
    local mainName = (options.Name and #tostring(options.Name) > 0) and options.Name or genv.hubname or "Moondiety"
    local subName = (options.SubName and #tostring(options.SubName) > 0) and options.SubName or genv.hubsubname
    do
        local initAccent = genv.accent or Color3.fromRGB(244, 63, 94)
        local initLine = genv.uiline or Color3.fromRGB(48, 50, 64)

        new("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, initAccent),
                ColorSequenceKeypoint.new(0.24, initAccent:lerp(WHITE, 0.25)),
                ColorSequenceKeypoint.new(0.55, initLine:lerp(initAccent, 0.35)),
                ColorSequenceKeypoint.new(1, initLine),
            }),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.35),
                NumberSequenceKeypoint.new(0.08, 0.05),
                NumberSequenceKeypoint.new(0.226, 0.05),
                NumberSequenceKeypoint.new(0.65, 0.35),
                NumberSequenceKeypoint.new(1, 0.7),
            }),
        }, topDivider)

        local topDividerGlow = new("Frame", {
            Name = "TopDividerGlow",
            Position = UDim2.new(0, 12, 1, -1),
            Size = UDim2.new(1, -24, 0, 7),
            BackgroundColor3 = initAccent,
            BackgroundTransparency = 0.86,
            BorderSizePixel = 0,
            ZIndex = 97,
        }, Top)
        Library.TopDividerGlow = topDividerGlow
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.15),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }, topDividerGlow)


        local junctionNode = new("Frame", {
            Name = "JunctionNode",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.226, 0, 1, -1),
            Size = UDim2.new(0, 5, 0, 5),
            Rotation = 45,
            BackgroundColor3 = initAccent:lerp(WHITE, 0.25),
            BorderSizePixel = 0,
            ZIndex = 101,
        }, Top)
        Library.JunctionNode = junctionNode

        local sidebarDivider = new("Frame", {
            Name = "SidebarDivider",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.226, 0, 0, 51),
            Size = UDim2.new(0, 1, 1, -61),
            BackgroundColor3 = WHITE,
            BorderSizePixel = 0,
            ZIndex = 15,
        }, Container)
        Library.SidebarDivider = sidebarDivider
        new("UIGradient", {
            Rotation = 90,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, initAccent),
                ColorSequenceKeypoint.new(0.4, initLine:lerp(initAccent, 0.4)),
                ColorSequenceKeypoint.new(1, initLine),
            }),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.08),
                NumberSequenceKeypoint.new(0.5, 0.32),
                NumberSequenceKeypoint.new(1, 0.88),
            }),
        }, sidebarDivider)

        local sidebarDividerGlow = new("Frame", {
            Name = "SidebarDividerGlow",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.226, 0, 0, 51),
            Size = UDim2.new(0, 6, 1, -61),
            BackgroundColor3 = initAccent,
            BackgroundTransparency = 0.92,
            BorderSizePixel = 0,
            ZIndex = 14,
        }, Container)
        Library.SidebarDividerGlow = sidebarDividerGlow

        local isMWordmark = tostring(mainName):sub(1, 1):lower() == "m"
        local displayRest = isMWordmark and tostring(mainName):sub(2) or tostring(mainName)
        local trackedSub = nil
        if subName and #tostring(subName) > 0 then
            local rawSub = string.upper(tostring(subName))
            if #rawSub <= 12 then
                trackedSub = rawSub:gsub(".", "%0 "):match("^%s*(.-)%s*$")
            else
                trackedSub = rawSub
            end
        end

        local brandContainer = new("Frame", {
            Name = "HeaderLogoFrame",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 12, 0.5, 0),
            Size = UDim2.new(0, isMobileUser and 170 or 215, 0, 42),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Active = true,
            ZIndex = 98,
        }, Top)

        local HeaderLogo = new("ImageLabel", {
            Name = "HeaderLogo",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 17, 0.5, trackedSub and -2 or 0),
            Size = UDim2.new(0, 34, 0, 34),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Image = "rbxassetid://85678543701264",
            ImageColor3 = initAccent,
            Active = true,
            ZIndex = 100,
        }, brandContainer)
        Library.HeaderLogo = HeaderLogo

        local brandTitle = new("TextLabel", {
            Name = "BrandTitle",
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(0, isMWordmark and 32 or 37, 0.5, trackedSub and -1 or 0),
            Size = UDim2.new(1, -36, 0, 22),
            FontFace = font(Enum.FontWeight.ExtraBold),
            Text = displayRest,
            TextColor3 = WHITE,
            TextSize = 19,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 99,
        }, brandContainer)
        brandTitle:SetAttribute("SkipTranslate", true)
        new("UIGradient", {
            Rotation = 0,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, WHITE),
                ColorSequenceKeypoint.new(0.42, WHITE:lerp(initAccent, 0.35)),
                ColorSequenceKeypoint.new(1, initAccent),
            }),
        }, brandTitle)

        if trackedSub then
            local brandSub = new("TextLabel", {
                Name = "BrandSub",
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Position = UDim2.new(0, isMWordmark and 33 or 38, 0.5, 11),
                Size = UDim2.new(1, -38, 0, 11),
                FontFace = font(Enum.FontWeight.Bold),
                Text = trackedSub,
                TextColor3 = initAccent:lerp(Color3.fromRGB(175, 182, 202), 0.55),
                TextSize = 8,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 99,
            }, brandContainer)
            brandSub:SetAttribute("SkipTranslate", true)
        end

        local logoWobbling = false
        local logoHovering = false
        local function playLogoWobble()
            if logoWobbling or not HeaderLogo or not HeaderLogo.Parent then return end
            logoWobbling = true
            task.spawn(function()
                local function pulse(size, duration, style, direction)
                    if not HeaderLogo or not HeaderLogo.Parent then return false end
                    local tween = TweenService:Create(
                        HeaderLogo,
                        TweenInfo.new(duration, style or Enum.EasingStyle.Sine, direction or Enum.EasingDirection.Out),
                        {Size = UDim2.new(0, size, 0, size)}
                    )
                    tween:Play()
                    tween.Completed:Wait()
                    return HeaderLogo and HeaderLogo.Parent ~= nil
                end

                                                                                                    
                while logoHovering and HeaderLogo and HeaderLogo.Parent do
                    local base = 34
                    local beatCount = math.random(2, 3)
                    for beat = 1, beatCount do
                        if not logoHovering or not HeaderLogo or not HeaderLogo.Parent then break end
                        local strength = math.random(35, 75) / 100
                        local peak = base + math.random(3, 7) * strength
                        local attack = math.random(75, 135) / 1000
                        local relax = math.random(105, 185) / 1000
                        if not pulse(peak, attack, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) then break end
                        if not pulse(base - math.random(0, 1), relax, Enum.EasingStyle.Sine, Enum.EasingDirection.Out) then break end
                        if beat < beatCount then
                            task.wait(math.random(75, 155) / 1000)
                        end
                    end
                    if logoHovering and HeaderLogo and HeaderLogo.Parent then
                        task.wait(math.random(28, 82) / 100)
                    end
                end
                if HeaderLogo and HeaderLogo.Parent then
                    TweenService:Create(HeaderLogo, TweenInfo.new(0.12, Enum.EasingStyle.Sine), {
                        Size = UDim2.new(0, 34, 0, 34)
                    }):Play()
                end
                logoWobbling = false
                                                                                                   
                if logoHovering and HeaderLogo and HeaderLogo.Parent then
                    playLogoWobble()
                end
            end)
        end
        local function beginLogoHover()
            logoHovering = true
            playLogoWobble()
        end
        local function endLogoHover()
            logoHovering = false
        end
        brandContainer.MouseEnter:Connect(beginLogoHover)
        HeaderLogo.MouseEnter:Connect(beginLogoHover)
        brandContainer.MouseLeave:Connect(endLogoHover)
        brandContainer.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                beginLogoHover()
                task.delay(0.9, endLogoHover)
            end
        end)

        local searchHolder = new("Frame", {
            Name = "GlobalSearchHolder",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, ((Library.IsPremium == true) or (Library.IsCreator == true)) and -174 or -154, 0.5, 0),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05),
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 100,
        }, Top)
        corner(searchHolder, 7)
        local searchStroke = stroke(searchHolder, genv.uiline or Color3.fromRGB(48, 50, 64), 1, 0.25)

        local searchIcon = new("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 13, 0.5, 0),
            Size = UDim2.new(0, 12, 0, 12),
            BackgroundTransparency = 1,
            Image = "rbxassetid://10734943674",
            ImageColor3 = Color3.fromRGB(150, 155, 172),
            ZIndex = 101,
        }, searchHolder)

        local globalSearchBox = new("TextBox", {
            Name = "GlobalSearchBox",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 25, 0.5, 0),
            Size = UDim2.new(1, -44, 1, 0),
            BackgroundTransparency = 1,
            ClearTextOnFocus = false,
            FontFace = font(Enum.FontWeight.Medium),
            PlaceholderText = "Search features...",
            PlaceholderColor3 = Color3.fromRGB(130, 135, 150),
            Text = "",
            TextColor3 = WHITE,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Visible = false,
            ZIndex = 101,
        }, searchHolder)

        local clearSearchBtn = new("TextButton", {
            Name = "ClearSearch",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -5, 0.5, 0),
            Size = UDim2.new(0, 14, 0, 14),
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "x",
            TextColor3 = Color3.fromRGB(156, 163, 185),
            TextSize = 11,
            Visible = false,
            ZIndex = 102,
        }, searchHolder)

        Library.GlobalSearchHolder = searchHolder
        Library.GlobalSearchBox = globalSearchBox
        Library.ClearSearchBtn = clearSearchBtn
        Library.HeaderSearchExpanded = false

        do
            local searchHover = false
            local searchFocused = false
            local collapseSerial = 0
            local langHover = false

            local langBtn = new("TextButton", {
                Name = "HeaderLangBtn",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -206, 0.5, 0),
                Size = UDim2.new(0, 26, 0, 26),
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 100,
            }, Top)
            corner(langBtn, 7)
            local langStroke = stroke(langBtn, genv.uiline or Color3.fromRGB(48, 50, 64), 1, 0.35)

            local langGlyphTop = new("TextLabel", {
                Name = "GlyphTop",
                Position = UDim2.new(0, 4, 0, 4),
                Size = UDim2.new(0, 11, 0, 11),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Bold),
                Text = "文",
                TextColor3 = Color3.fromRGB(185, 192, 212),
                TextSize = 10,
                ZIndex = 101,
            }, langBtn)
            langGlyphTop:SetAttribute("SkipTranslate", true)

            local langGlyphBot = new("TextLabel", {
                Name = "GlyphBot",
                Position = UDim2.new(0, 12, 0, 11),
                Size = UDim2.new(0, 10, 0, 10),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Bold),
                Text = "A",
                TextColor3 = Color3.fromRGB(150, 158, 178),
                TextSize = 9,
                ZIndex = 101,
            }, langBtn)
            langGlyphBot:SetAttribute("SkipTranslate", true)

            local langActiveDot = new("Frame", {
                Name = "LangActiveDot",
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -3, 0, 3),
                Size = UDim2.new(0, 4, 0, 4),
                BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                BorderSizePixel = 0,
                Visible = false,
                ZIndex = 102,
            }, langBtn)
            pill(langActiveDot)

            Library.HeaderLangBtn = langBtn
            Library.HeaderLangGlyphTop = langGlyphTop
            Library.HeaderLangGlyphBot = langGlyphBot

            local langPickerOpen = false
            local langPicker = new("Frame", {
                Name = "HeaderLangPicker",
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(0, 0, 0, 50),
                Size = UDim2.new(0, 176, 0, 0),
                BackgroundColor3 = genv.uicontainer or Color3.fromRGB(22, 23, 28),
                BorderSizePixel = 0,
                ClipsDescendants = true,
                Visible = false,
                ZIndex = 360,
            }, Container)
            corner(langPicker, 10)
            local pickerStroke = stroke(langPicker, genv.uiline or Color3.fromRGB(48, 50, 64), 1, 0.2)
            Library.HeaderLangPicker = langPicker

            local pickerList = new("ScrollingFrame", {
                Position = UDim2.new(0, 6, 0, 6),
                Size = UDim2.new(1, -12, 1, -12),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ScrollBarThickness = 2,
                ScrollBarImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                CanvasSize = UDim2.new(0, 0, 0, 0),
                AutomaticCanvasSize = Enum.AutomaticSize.Y,
                ZIndex = 361,
            }, langPicker)
            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 3),
            }, pickerList)

            local optionButtons = {}

            local function updateLangVisual()
                local active = Library.MultiLanguageEnabled == true and Library.CurrentLanguage ~= "English"
                local cAcc = genv.accent or Color3.fromRGB(244, 63, 94)
                local cLine = genv.uiline or Color3.fromRGB(48, 50, 64)
                local cBase = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, langHover and 0.12 or 0.05)
                if langBtn and langBtn.Parent then
                    langBtn.BackgroundColor3 = active and cBase:lerp(cAcc, 0.12) or cBase
                    langStroke.Color = (langHover or langPickerOpen) and cAcc or cLine
                    langStroke.Transparency = (langHover or langPickerOpen) and 0.1 or 0.35
                    langGlyphTop.TextColor3 = active and WHITE or (langHover and WHITE or Color3.fromRGB(185, 192, 212))
                    langGlyphBot.TextColor3 = active and cAcc:lerp(WHITE, 0.4) or (langHover and WHITE or Color3.fromRGB(150, 158, 178))
                    langActiveDot.Visible = active
                    langActiveDot.BackgroundColor3 = cAcc
                end
                if langPicker and langPicker.Parent then
                    langPicker.BackgroundColor3 = genv.uicontainer or Color3.fromRGB(22, 23, 28)
                    pickerStroke.Color = cLine
                    pickerList.ScrollBarImageColor3 = cAcc
                end
                local selectedKey = (Library.MultiLanguageEnabled == true) and (Library.Flags.language_selector or "Auto (Roblox)") or "English"
                for _, entry in ipairs(optionButtons) do
                    local isSel = (entry.key == selectedKey)
                    entry.btn.BackgroundColor3 = isSel and cAcc:lerp(genv.uicontainer or Color3.fromRGB(22, 23, 28), 0.72) or (genv.uicontainer or Color3.fromRGB(22, 23, 28)):lerp(WHITE, 0.04)
                    entry.lbl.TextColor3 = isSel and WHITE or Color3.fromRGB(205, 210, 224)
                    entry.dot.Visible = isSel
                    entry.dot.BackgroundColor3 = cAcc
                end
            end
            Library.UpdateHeaderLangVisual = updateLangVisual

            local function setPickerOpen(state)
                langPickerOpen = state == true
                if langPickerOpen then
                    local s = (Library.ContainerScale and Library.ContainerScale.Scale > 0) and Library.ContainerScale.Scale or 1
                    local btnPos = langBtn.AbsolutePosition
                    local contPos = Container.AbsolutePosition
                    local contW = Container.AbsoluteSize.X / s
                    local relRight = ((btnPos.X + langBtn.AbsoluteSize.X) - contPos.X) / s
                    local relTop = ((btnPos.Y + langBtn.AbsoluteSize.Y) - contPos.Y) / s + 6
                    relRight = math.clamp(relRight, 184, math.max(184, contW - 8))
                    langPicker.Position = UDim2.new(0, relRight, 0, relTop)
                    langPicker.Visible = true
                    updateLangVisual()
                    TweenService:Create(langPicker, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                        Size = UDim2.new(0, 176, 0, 240)
                    }):Play()
                else
                    updateLangVisual()
                    local tw = TweenService:Create(langPicker, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                        Size = UDim2.new(0, 176, 0, 0)
                    })
                    tw:Play()
                    tw.Completed:Once(function()
                        if not langPickerOpen and langPicker and langPicker.Parent then
                            langPicker.Visible = false
                        end
                    end)
                end
            end

            local pickerListItems = Library.SupportedLanguages or {"Auto (Roblox)", "English"}
            for idx, langKey in ipairs(pickerListItems) do
                local optBtn = new("TextButton", {
                    Name = "LangOpt_" .. tostring(langKey),
                    Size = UDim2.new(1, -4, 0, 24),
                    BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(22, 23, 28)):lerp(WHITE, 0.04),
                    BorderSizePixel = 0,
                    AutoButtonColor = false,
                    Text = "",
                    LayoutOrder = idx,
                    ZIndex = 362,
                }, pickerList)
                corner(optBtn, 6)

                local optDot = new("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 7, 0.5, 0),
                    Size = UDim2.new(0, 5, 0, 5),
                    BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                    BorderSizePixel = 0,
                    Visible = false,
                    ZIndex = 363,
                }, optBtn)
                pill(optDot)

                local optLbl = new("TextLabel", {
                    Position = UDim2.new(0, 17, 0, 0),
                    Size = UDim2.new(1, -22, 1, 0),
                    BackgroundTransparency = 1,
                    FontFace = font(Enum.FontWeight.Medium),
                    Text = (Library.LanguageNativeNames and Library.LanguageNativeNames[langKey]) or langKey,
                    TextColor3 = Color3.fromRGB(205, 210, 224),
                    TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 363,
                }, optBtn)
                optLbl:SetAttribute("SkipTranslate", true)

                table.insert(optionButtons, {key = langKey, btn = optBtn, lbl = optLbl, dot = optDot})

                optBtn.MouseEnter:Connect(function()
                    optBtn.BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(22, 23, 28)):lerp(WHITE, 0.1)
                end)
                optBtn.MouseLeave:Connect(function()
                    updateLangVisual()
                end)
                bindTap(optBtn, function()
                    local enableTrans = (langKey ~= "English")
                    Library.Flags.language_prompt_seen = true
                    Library.Flags.multi_language_toggle = enableTrans
                    Library.Flags.language_selector = langKey
                    local tObj = Library.Objects and Library.Objects.multi_language_toggle
                    if tObj and tObj.SetValue then pcall(tObj.SetValue, tObj, enableTrans, true) end
                    local dObj = Library.Objects and Library.Objects.language_selector
                    if dObj and dObj.SetValue then pcall(dObj.SetValue, dObj, langKey, true) end
                    Library:SetMultiLanguage(enableTrans, langKey)
                    Library:SaveSettings()
                    setPickerOpen(false)
                end)
            end

            langBtn.MouseEnter:Connect(function()
                langHover = true
                updateLangVisual()
            end)
            langBtn.MouseLeave:Connect(function()
                langHover = false
                updateLangVisual()
            end)
            bindTap(langBtn, function()
                setPickerOpen(not langPickerOpen)
            end)
            bind(UserInputService.InputBegan, function(input)
                if not langPickerOpen then return end
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    local mp
                    if input.UserInputType == Enum.UserInputType.MouseButton1 then
                        mp = UserInputService:GetMouseLocation()
                    else
                        local inset = game:GetService("GuiService"):GetGuiInset()
                        mp = Vector2.new(input.Position.X + inset.X, input.Position.Y + inset.Y)
                    end
                    local inBtn = mp.X >= langBtn.AbsolutePosition.X and mp.X <= langBtn.AbsolutePosition.X + langBtn.AbsoluteSize.X
                        and mp.Y >= langBtn.AbsolutePosition.Y and mp.Y <= langBtn.AbsolutePosition.Y + langBtn.AbsoluteSize.Y
                    local inPop = mp.X >= langPicker.AbsolutePosition.X and mp.X <= langPicker.AbsolutePosition.X + langPicker.AbsoluteSize.X
                        and mp.Y >= langPicker.AbsolutePosition.Y and mp.Y <= langPicker.AbsolutePosition.Y + langPicker.AbsoluteSize.Y
                    if not inBtn and not inPop then
                        setPickerOpen(false)
                    end
                elseif input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
                    setPickerOpen(false)
                end
            end)
            updateLangVisual()

            local function setSearchExpanded(expand, focusBox)
                expand = expand == true
                if Library.HeaderSearchExpanded == expand then
                    if expand and focusBox then
                        globalSearchBox.Visible = true
                        task.defer(function()
                            if globalSearchBox and globalSearchBox.Parent then
                                globalSearchBox:CaptureFocus()
                            end
                        end)
                    end
                    return
                end
                Library.HeaderSearchExpanded = expand
                local fullW = isMobileUser and 118 or 154
                local targetW = expand and fullW or 26
                if expand then
                    globalSearchBox.Visible = true
                    clearSearchBtn.Visible = (globalSearchBox.Text ~= "")
                else
                    clearSearchBtn.Visible = false
                end
                TweenService:Create(searchHolder, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                    Size = UDim2.new(0, targetW, 0, 26)
                }):Play()
                if not expand then
                    task.delay(0.16, function()
                        if not Library.HeaderSearchExpanded and globalSearchBox and globalSearchBox.Parent then
                            globalSearchBox.Visible = false
                        end
                    end)
                elseif focusBox then
                    task.defer(function()
                        if globalSearchBox and globalSearchBox.Parent then
                            globalSearchBox:CaptureFocus()
                        end
                    end)
                end
                if Library.RefreshHeaderTierLayout then
                    Library.RefreshHeaderTierLayout(true)
                end
            end

            local function checkCollapse()
                collapseSerial = collapseSerial + 1
                local mySerial = collapseSerial
                task.delay(0.18, function()
                    if mySerial ~= collapseSerial then return end
                    if not searchHover and not searchFocused and globalSearchBox.Text == "" then
                        setSearchExpanded(false, false)
                    end
                end)
            end

            Library.ExpandHeaderSearch = function(focusBox)
                setSearchExpanded(true, focusBox ~= false)
            end

            searchHolder.MouseEnter:Connect(function()
                searchHover = true
                collapseSerial = collapseSerial + 1
                setSearchExpanded(true, false)
            end)
            searchHolder.MouseLeave:Connect(function()
                searchHover = false
                checkCollapse()
            end)
            searchHolder.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    collapseSerial = collapseSerial + 1
                    setSearchExpanded(true, true)
                end
            end)
            globalSearchBox.Focused:Connect(function()
                searchFocused = true
                collapseSerial = collapseSerial + 1
                setSearchExpanded(true, false)
                TweenService:Create(searchStroke, TweenInfo.new(0.18), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.05}):Play()
                TweenService:Create(searchIcon, TweenInfo.new(0.18), {ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
            end)
            globalSearchBox.FocusLost:Connect(function()
                searchFocused = false
                TweenService:Create(searchStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(48, 50, 64), Transparency = 0.25}):Play()
                TweenService:Create(searchIcon, TweenInfo.new(0.2), {ImageColor3 = Color3.fromRGB(150, 155, 172)}):Play()
                checkCollapse()
            end)
            globalSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
                clearSearchBtn.Visible = Library.HeaderSearchExpanded and (globalSearchBox.Text ~= "")
            end)
            bindTap(clearSearchBtn, function()
                globalSearchBox.Text = ""
                checkCollapse()
            end)
        end

        local curSubName = tostring((options and options.SubName) or (genv and genv.hubsubname) or ""):lower()
        local isUnivHeaderMode = isDualWindow or (curSubName:find("universal") ~= nil)
        if not isUnivHeaderMode then
            local univHeaderBtn = new("TextButton", {
                Name = "HeaderUniversalBtn",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -238, 0.5, 0),
                Size = UDim2.new(0, 26, 0, 26),
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 100,
            }, Top)
            corner(univHeaderBtn, 7)
            local univHeaderStroke = stroke(univHeaderBtn, genv.uiline or Color3.fromRGB(48, 50, 64), 1, 0.25)
            local univHeaderIcon = new("ImageLabel", {
                Name = "Icon",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.new(0, 14, 0, 14),
                BackgroundTransparency = 1,
                Image = "rbxassetid://10723404337",
                ImageColor3 = (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(WHITE, 0.2),
                ZIndex = 101,
            }, univHeaderBtn)
            Library.HeaderUniversalBtn = univHeaderBtn
            Library.HeaderUniversalIcon = univHeaderIcon

            univHeaderBtn.MouseEnter:Connect(function()
                TweenService:Create(univHeaderBtn, TweenInfo.new(0.16), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.12)}):Play()
                TweenService:Create(univHeaderStroke, TweenInfo.new(0.16), {Color = genv.accent or Color3.fromRGB(244, 63, 94), Transparency = 0.05}):Play()
                TweenService:Create(univHeaderIcon, TweenInfo.new(0.16), {ImageColor3 = WHITE}):Play()
            end)
            univHeaderBtn.MouseLeave:Connect(function()
                TweenService:Create(univHeaderBtn, TweenInfo.new(0.2), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05)}):Play()
                TweenService:Create(univHeaderStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(48, 50, 64), Transparency = 0.25}):Play()
                TweenService:Create(univHeaderIcon, TweenInfo.new(0.2), {ImageColor3 = (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(WHITE, 0.2)}):Play()
            end)
            bindTap(univHeaderBtn, function()
                Library:Prompt({
                    Title = "Load Universal?",
                    Message = "Load Moondiety Universal alongside this game script? Both menus will stay open at the same time.",
                    ConfirmText = "Load",
                    CancelText = "Cancel",
                    Danger = false,
                    OnConfirm = function()
                        Library:LoadUniversalScript()
                    end,
                })
            end)
        end
    end

    local isDeveloperHeader = (Library.IsDeveloper == true)
    local isPremHeader = (Library.IsPremium == true) or isDeveloperHeader
    local isCreatorHeader = (Library.IsCreator == true)
    local developerCyan = genv.accent or Color3.fromRGB(168, 85, 247)
    local creatorGold = Color3.fromRGB(251, 191, 36)
    local creatorGoldDeep = Color3.fromRGB(245, 158, 11)
    local headerTierHovered = false
    local initHeaderCol = isDeveloperHeader and (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(developerCyan, 0.34)
        or (isCreatorHeader and (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(creatorGoldDeep, 0.34)
        or (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(genv.accent or Color3.fromRGB(168, 85, 247), isPremHeader and 0.48 or 0.18))
    local headerTierTag = new("TextButton", {
        Name = "HeaderTierTag",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -78, 0.5, 0),
        Size = UDim2.new(0, isDeveloperHeader and 88 or ((isCreatorHeader or isPremHeader) and 88 or 68), 0, 26),
        BackgroundColor3 = initHeaderCol,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 100,
    }, Top)
    corner(headerTierTag, 7)
    new("UIGradient", {
        Rotation = 90,
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
    }, headerTierTag)
    local headerTierStroke = stroke(headerTierTag, isDeveloperHeader and developerCyan or (isCreatorHeader and creatorGold or (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(WHITE, isPremHeader and 0 or 0.15)), 1.1, 0.05)

    local headerTierCrown = new("ImageLabel", {
        Name = "TierCrown",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 10, 0.5, 0),
        Size = UDim2.new(0, 12, 0, 12),
        BackgroundTransparency = 1,
        Image = isDeveloperHeader and "rbxassetid://79541605299928" or (isCreatorHeader and "rbxassetid://10734966248" or "rbxassetid://10709818626"),
        ImageColor3 = isDeveloperHeader and WHITE or (isCreatorHeader and Color3.fromRGB(253, 224, 71) or (isPremHeader and WHITE or (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(WHITE, 0.3))),
        ZIndex = 101,
    }, headerTierTag)

    local headerTierLabel = new("TextLabel", {
        Name = "TierLabel",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 25, 0.5, -1),
        Size = UDim2.new(1, -31, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Bold),
        Text = isDeveloperHeader and "DEVELOPER" or (isCreatorHeader and "CREATOR" or (isPremHeader and "PREMIUM" or "FREE")),
        TextColor3 = WHITE,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        ZIndex = 101,
    }, headerTierTag)
    headerTierLabel:SetAttribute("SkipTranslate", true)
    local tierLayoutTweens = {}
    local function tierLayoutTween(object, info, properties)
        if not object or not object.Parent then return end
        local oldTween = tierLayoutTweens[object]
        if oldTween then pcall(function() oldTween:Cancel() end) end
        local tween = TweenService:Create(object, info, properties)
        tierLayoutTweens[object] = tween
        tween:Play()
    end
    local function layoutTierContent(text, animated)
        local badgeFontSz = math.clamp(math.floor(10 * (Library.FontScale or 1) + 0.5), 7, 16)
        local measured = TextService:GetTextSize(text, badgeFontSz, Enum.Font.GothamBold, Vector2.new(220, 26)).X
        local textWidth = math.ceil(measured) + 1
        local clusterWidth = 12 + 5 + textWidth
        local badgeWidth = math.max(62, clusterWidth + 20)
        local startX = math.floor((badgeWidth - clusterWidth) * 0.5)
        local badgeSize = UDim2.new(0, badgeWidth, 0, 26)
        local crownPosition = UDim2.new(0, startX, 0.5, 0)
        local labelPosition = UDim2.new(0, startX + 17, 0.5, -1)
        local labelSize = UDim2.new(0, textWidth + 1, 1, 0)
        local searchPosition = UDim2.new(1, -(badgeWidth + 86), 0.5, 0)
        local searchW = Library.HeaderSearchExpanded and (isMobileUser and 118 or 154) or 26
        local langPos = UDim2.new(1, -(badgeWidth + 86 + searchW + 6), 0.5, 0)
        local univPos = UDim2.new(1, -(badgeWidth + 86 + searchW + 6 + 26 + 6), 0.5, 0)
        if animated then
            local info = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            tierLayoutTween(headerTierTag, info, {Size = badgeSize})
            tierLayoutTween(headerTierCrown, info, {Position = crownPosition})
            tierLayoutTween(headerTierLabel, info, {Position = labelPosition, Size = labelSize})
            if Library.GlobalSearchHolder and Library.GlobalSearchHolder.Parent then
                tierLayoutTween(Library.GlobalSearchHolder, info, {Position = searchPosition})
            end
            if Library.HeaderLangBtn and Library.HeaderLangBtn.Parent then
                tierLayoutTween(Library.HeaderLangBtn, info, {Position = langPos})
            end
            if Library.HeaderUniversalBtn and Library.HeaderUniversalBtn.Parent then
                tierLayoutTween(Library.HeaderUniversalBtn, info, {Position = univPos})
            end
        else
            headerTierTag.Size = badgeSize
            headerTierCrown.Position = crownPosition
            headerTierLabel.Position = labelPosition
            headerTierLabel.Size = labelSize
            if Library.GlobalSearchHolder and Library.GlobalSearchHolder.Parent then
                Library.GlobalSearchHolder.Position = searchPosition
            end
            if Library.HeaderLangBtn and Library.HeaderLangBtn.Parent then
                Library.HeaderLangBtn.Position = langPos
            end
            if Library.HeaderUniversalBtn and Library.HeaderUniversalBtn.Parent then
                Library.HeaderUniversalBtn.Position = univPos
            end
        end
        headerTierLabel.TextXAlignment = Enum.TextXAlignment.Center
    end
    layoutTierContent(headerTierLabel.Text)
    Library.RefreshHeaderTierLayout = function(animated)
        layoutTierContent(headerTierLabel.Text, animated == true)
    end
    local tierLabelTween = nil
    local tierLabelVersion = 0
    local function animateTierLabel(text, color)
        if not headerTierLabel or not headerTierLabel.Parent then return end
        if headerTierLabel.Text == text then
            tierLabelVersion += 1
            if tierLabelTween then pcall(function() tierLabelTween:Cancel() end); tierLabelTween = nil end
            TweenService:Create(headerTierLabel, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                TextColor3 = color,
                TextTransparency = 0
            }):Play()
            return
        end
        tierLabelVersion += 1
        local version = tierLabelVersion
        if tierLabelTween then pcall(function() tierLabelTween:Cancel() end) end
        tierLabelTween = TweenService:Create(headerTierLabel, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            TextTransparency = 1
        })
        tierLabelTween:Play()
        tierLabelTween.Completed:Connect(function()
            if version ~= tierLabelVersion or not headerTierLabel.Parent then return end
            headerTierLabel.Text = text
            headerTierLabel.TextColor3 = color
            tierLabelTween = TweenService:Create(headerTierLabel, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                TextTransparency = 0
            })
            tierLabelTween:Play()
        end)
    end

    headerTierTag.MouseEnter:Connect(function()
        headerTierHovered = true
        if Library.UpdateHUDThemes then Library.UpdateHUDThemes() end
    end)
    headerTierTag.MouseLeave:Connect(function()
        headerTierHovered = false
        if Library.UpdateHUDThemes then Library.UpdateHUDThemes() end
    end)
    headerTierTag.MouseButton1Click:Connect(function()
        if isUserDeveloper and Auth.isHwidDev == true then
            local nextMode = (Auth.devMode == "Developer" and "Premium")
                or (Auth.devMode == "Premium" and "Free")
                or "Developer"
            Auth.devMode = nextMode
            Auth.isDev = (nextMode == "Developer")
            Auth.isPrem = (nextMode ~= "Free")
            Library.IsCreator = false
            saveDeveloperMode(nextMode)

            if genv then
                genv._MoondietyPremium = (Auth.isPrem == true)
                genv._MoondietyDeveloperMode = nextMode
            end
            if shared then shared._MoondietyDeveloperMode = nextMode end
            if Library.ApplyPremiumAccess then pcall(Library.ApplyPremiumAccess, Library) end
            if Library.UpdateTierTags then Library:UpdateTierTags() end
            if Library.UpdateHUDThemes then pcall(Library.UpdateHUDThemes) end

            local tierName = nextMode
            Library:Notify({
                Title = "Moondiety " .. tierName,
                Content = tierName .. " mode enabled.",
                Duration = 2,
                Type = "Success"
            })
        elseif Library.IsCreator then
            Library:Notify({
                Title = "Moondiety Creator",
                Content = Auth.isPrem and "Creator badge and Lifetime Premium active." or "Creator badge active.",
                Duration = 2.5,
                Type = "Success"
            })
        elseif not Library.IsPremium then
            Library:ShowPremiumPrompt()
        else
            Library:Notify({
                Title = "Moondiety Premium",
                Content = "Lifetime Premium active.",
                Duration = 2,
                Type = "Success"
            })
        end
    end)
    Library.HeaderTierTag = headerTierTag

    local controls = new("Frame", {
        Name = "Controls",
        BackgroundTransparency = 1,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.new(0, 58, 0, 26),
        ZIndex = 100,
    }, Top)

    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, controls)

    local minimizeBtn = new("TextButton", {
        Name = "Minimize",
        BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 26, 0, 26),
        AutoButtonColor = false,
        Text = "",
        ZIndex = 100,
        LayoutOrder = 1,
    }, controls)
    corner(minimizeBtn, 7)
    local minStroke = stroke(minimizeBtn, genv.uiline or Color3.fromRGB(48, 50, 64), 1, 0.25)

     local minBar = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 10, 0, 2),
        BackgroundColor3 = Color3.fromRGB(170, 176, 196),
        BorderSizePixel = 0,
        ZIndex = 101,
    }, minimizeBtn)
    pill(minBar)

    minimizeBtn.MouseEnter:Connect(function()
        TweenService:Create(minimizeBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(42, 45, 58), BackgroundTransparency = 0.05}):Play()
        if minStroke then TweenService:Create(minStroke, TweenInfo.new(0.15), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.15}):Play() end
       TweenService:Create(minBar, TweenInfo.new(0.15), {BackgroundColor3 = WHITE}):Play()
    end)
    minimizeBtn.MouseLeave:Connect(function()
        TweenService:Create(minimizeBtn, TweenInfo.new(0.2), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05), BackgroundTransparency = 0}):Play()
        if minStroke then TweenService:Create(minStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(48, 50, 64), Transparency = 0.25}):Play() end
        TweenService:Create(minBar, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(170, 176, 196)}):Play()
    end)

      local closeBtn = new("TextButton", {
        Name = "Close",
        BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 26, 0, 26),
        AutoButtonColor = false,
        Text = "",
        ZIndex = 100,
        LayoutOrder = 2,
    }, controls)
    corner(closeBtn, 7)
    local closeStroke = stroke(closeBtn, genv.uiline or Color3.fromRGB(48, 50, 64), 1, 0.25)

     local closeBar1 = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 10, 0, 2),
        Rotation = 45,
        BackgroundColor3 = Color3.fromRGB(170, 176, 196),
        BorderSizePixel = 0,
        ZIndex = 101,
    }, closeBtn)
    pill(closeBar1)

    local closeBar2 = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 10, 0, 2),
        Rotation = -45,
        BackgroundColor3 = Color3.fromRGB(170, 176, 196),
        BorderSizePixel = 0,
        ZIndex = 101,
    }, closeBtn)
    pill(closeBar2)

    closeBtn.MouseEnter:Connect(function()
        TweenService:Create(closeBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(220, 38, 38), BackgroundTransparency = 0}):Play()
        if closeStroke then TweenService:Create(closeStroke, TweenInfo.new(0.15), {Color = Color3.fromRGB(239, 68, 68), Transparency = 0}):Play() end
      TweenService:Create(closeBar1, TweenInfo.new(0.15), {BackgroundColor3 = WHITE}):Play()
TweenService:Create(closeBar2, TweenInfo.new(0.15), {BackgroundColor3 = WHITE}):Play()
    end)
    closeBtn.MouseLeave:Connect(function()
        TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 30)):lerp(WHITE, 0.05), BackgroundTransparency = 0}):Play()
        if closeStroke then TweenService:Create(closeStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(48, 50, 64), Transparency = 0.25}):Play() end
        TweenService:Create(closeBar1, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(170, 176, 196)}):Play()
        TweenService:Create(closeBar2, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(170, 176, 196)}):Play()
    end)

    local NotifLayout = new("Frame", {
        Name = "NotifLayout",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -20, 0, 20),
        Size = UDim2.new(0, 300, 1, -40),
        BackgroundTransparency = 1,
        ZIndex = 950,
    }, screen)

    new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Top,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        Padding = UDim.new(0, 10),
    }, NotifLayout)

    function Library:Prompt(options)
        options = options or {}
        local promptTitle = options.Title or options.title or "Warning"
        local promptMsg = options.Message or options.message or options.Content or options.Text or "Are you sure you want to proceed?"
        local confirmText = options.ConfirmText or options.confirmText or "Confirm"
        local cancelText = options.CancelText or options.cancelText or "Cancel"
        local promptTag = options.Tag or options.tag
        local isDanger = (options.Danger == true)
        local onConfirm = options.OnConfirm or options.callback
        local onCancel = options.OnCancel

        if Library.MultiLanguageEnabled and Library.CurrentLanguage ~= "English" and not promptTag then
            promptTitle = Library:TranslateText(promptTitle, nil, true)
            promptMsg = Library:TranslateText(promptMsg, nil, true)
            confirmText = Library:TranslateText(confirmText, nil, true)
            cancelText = Library:TranslateText(cancelText, nil, true)
        end

        local msgBounds = TextService:GetTextSize(promptMsg, 13, Enum.Font.Gotham, Vector2.new(316, 9999))
        local msgH = math.max(50, math.ceil(msgBounds.Y * 1.18) + 4)
        local cardH = math.max(186, 76 + msgH + 60)

        local themeAccent = genv.accent or Color3.fromRGB(168, 85, 247)
        local statusColor = isDanger and Color3.fromRGB(244, 63, 94) or themeAccent
        local cardBg = genv.uicontainer or Color3.fromRGB(19, 20, 24)
        local cardLine = genv.uiline or Color3.fromRGB(34, 35, 42)
        local btnBg = genv.buttoncolor or Color3.fromRGB(27, 28, 33)

        local promptOverlay = new("TextButton", {
            Name = "PromptOverlay",
            Size = UDim2.fromScale(1, 1),
            Position = UDim2.new(0, 0, 0, 0),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 1200,
        }, screen)

        local promptCard = new("Frame", {
            Name = "PromptCard",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 356, 0, cardH),
            BackgroundColor3 = cardBg,
            BorderSizePixel = 0,
            ClipsDescendants = false,
            ZIndex = 1201,
        }, promptOverlay)
        corner(promptCard, 16)
        local promptCardStroke = stroke(promptCard, cardLine, 1, 0.5)

        local cardGlowLine = new("Frame", {
            Name = "CardGlowLine",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 0),
            Size = UDim2.new(0.7, 0, 0, 1),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 0.45,
            BorderSizePixel = 0,
            ZIndex = 1205,
        }, promptCard)
        new("UIGradient", {
            Color = ColorSequence.new{
                ColorSequenceKeypoint.new(0, statusColor),
                ColorSequenceKeypoint.new(0.5, WHITE),
                ColorSequenceKeypoint.new(1, statusColor),
            },
            Transparency = NumberSequence.new{
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.5, 0.25),
                NumberSequenceKeypoint.new(1, 1),
            },
        }, cardGlowLine)

        local cardShadow = new("ImageLabel", {
            Name = "CardShadow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(1, 48, 1, 48),
            BackgroundTransparency = 1,
            Image = "rbxassetid://17290899982",
            ImageColor3 = genv.shadowcolor or Color3.fromRGB(0, 0, 0),
            ImageTransparency = 0.5,
            ZIndex = 1200,
        }, promptCard)

        local badgeBg = isDanger and Color3.fromRGB(42, 16, 22) or (themeAccent:lerp(Color3.fromRGB(15, 16, 20), 0.82))
        local iconBadge = new("Frame", {
            Name = "IconBadge",
            Position = UDim2.new(0, 20, 0, 18),
            Size = UDim2.new(0, 38, 0, 38),
            BackgroundColor3 = badgeBg,
            BorderSizePixel = 0,
            ZIndex = 1202,
        }, promptCard)
        corner(iconBadge, 10)
        stroke(iconBadge, statusColor, 1, 0.5)

        local iconImg = new("ImageLabel", {
            Name = "Icon",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 20, 0, 20),
            BackgroundTransparency = 1,
            Image = isDanger and "rbxassetid://125920361880643" or (options.Icon or "rbxassetid://125920361880643"),
            ImageColor3 = statusColor,
            ZIndex = 1204,
        }, iconBadge)

        local headerContainer = new("Frame", {
            Name = "HeaderInfo",
            Position = UDim2.new(0, 68, 0, 18),
            Size = UDim2.new(1, -88, 0, 38),
            BackgroundTransparency = 1,
            ZIndex = 1202,
        }, promptCard)

        local tagLabel = new("TextLabel", {
            Name = "Tag",
            Position = UDim2.new(0, 0, 0, 1),
            Size = UDim2.new(1, 0, 0, 12),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            Text = promptTag or (isDanger and "ACTION CONFIRMATION" or "CONFIRMATION"),
            TextColor3 = statusColor,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 1202,
        }, headerContainer)

        local titleLabel = new("TextLabel", {
            Name = "Title",
            Position = UDim2.new(0, 0, 0, 15),
            Size = UDim2.new(1, 0, 0, 22),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.SemiBold),
            Text = promptTitle,
            TextColor3 = WHITE,
            TextSize = 15,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 1202,
        }, headerContainer)

        local divider = new("Frame", {
            Name = "Divider",
            Position = UDim2.new(0, 20, 0, 66),
            Size = UDim2.new(1, -40, 0, 1),
            BackgroundColor3 = cardLine,
            BackgroundTransparency = 0.3,
            BorderSizePixel = 0,
            ZIndex = 1202,
        }, promptCard)

        local messageLabel = new("TextLabel", {
            Name = "Message",
            Position = UDim2.new(0, 20, 0, 76),
            Size = UDim2.new(1, -40, 0, msgH),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Regular),
            Text = promptMsg,
            TextColor3 = Color3.fromRGB(175, 180, 195),
            TextSize = 13,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            LineHeight = 1.18,
            ZIndex = 1202,
        }, promptCard)

        local footer = new("Frame", {
            Name = "Footer",
            Position = UDim2.new(0, 20, 1, -46),
            Size = UDim2.new(1, -40, 0, 32),
            BackgroundTransparency = 1,
            ZIndex = 1202,
        }, promptCard)

        local cancelBtn = new("TextButton", {
            Name = "CancelBtn",
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0.5, -3, 1, 0),
            BackgroundColor3 = btnBg,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = cancelText,
            TextColor3 = Color3.fromRGB(200, 205, 220),
            TextSize = 13,
            FontFace = font(Enum.FontWeight.Medium),
            ZIndex = 1203,
        }, footer)
        corner(cancelBtn, 8)
        local cancelStroke = stroke(cancelBtn, cardLine, 1, 0.5)

        local btnBase = isDanger and Color3.fromRGB(225, 29, 72) or themeAccent
        local btnLum = 0.299 * btnBase.R + 0.587 * btnBase.G + 0.114 * btnBase.B
        local confirmTxtCol = btnLum > 0.72 and Color3.fromRGB(16, 18, 24) or WHITE

        local confirmBtn = new("TextButton", {
            Name = "ConfirmBtn",
            Position = UDim2.new(0.5, 3, 0, 0),
            Size = UDim2.new(0.5, -3, 1, 0),
            BackgroundColor3 = btnBase,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 1203,
        }, footer)
        corner(confirmBtn, 8)
        local confirmLbl = new("TextLabel", {
            Name = "ConfirmLabel",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = confirmText,
            TextColor3 = confirmTxtCol,
            TextSize = 13,
            FontFace = font(Enum.FontWeight.Bold),
            ZIndex = 1204,
        }, confirmBtn)
        if isDanger then
            stroke(confirmBtn, Color3.fromRGB(255, 90, 100), 1, 0.35)
        else
            new("UIGradient", {
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(220, 220, 220)),
                Rotation = 45,
            }, confirmBtn)
            stroke(confirmBtn, WHITE, 1, 0.65)
        end

        cancelBtn.MouseEnter:Connect(function()
            TweenService:Create(cancelBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = btnBg:lerp(WHITE, 0.08),
                TextColor3 = WHITE,
            }):Play()
            TweenService:Create(cancelStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Color = statusColor, Transparency = 0.4}):Play()
        end)
        cancelBtn.MouseLeave:Connect(function()
            TweenService:Create(cancelBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = btnBg,
                TextColor3 = Color3.fromRGB(200, 205, 220),
            }):Play()
            TweenService:Create(cancelStroke, TweenInfo.new(0.2), {Color = cardLine, Transparency = 0.5}):Play()
        end)

        confirmBtn.MouseEnter:Connect(function()
            local base = isDanger and Color3.fromRGB(225, 29, 72) or (genv.accent or themeAccent)
            TweenService:Create(confirmBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                BackgroundColor3 = isDanger and Color3.fromRGB(255, 75, 85) or base:lerp(WHITE, 0.15),
            }):Play()
        end)
        confirmBtn.MouseLeave:Connect(function()
            local base = isDanger and Color3.fromRGB(225, 29, 72) or (genv.accent or themeAccent)
            TweenService:Create(confirmBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = base,
            }):Play()
        end)

        local promptHoveredCancel = false
        local promptHoveredConfirm = false
        cancelBtn.MouseEnter:Connect(function() promptHoveredCancel = true end)
        cancelBtn.MouseLeave:Connect(function() promptHoveredCancel = false end)
        confirmBtn.MouseEnter:Connect(function() promptHoveredConfirm = true end)
        confirmBtn.MouseLeave:Connect(function() promptHoveredConfirm = false end)

        Library.ActivePromptThemeUpdater = function()
            if not promptCard or not promptCard.Parent then return end
            local currentContainer = genv.uicontainer or Color3.fromRGB(19, 20, 24)
            local currentLine = genv.uiline or Color3.fromRGB(34, 35, 42)
            local currentAccent = genv.accent or Color3.fromRGB(168, 85, 247)
            local currentButton = genv.buttoncolor or Color3.fromRGB(27, 28, 33)
            local currentStatus = isDanger and Color3.fromRGB(244, 63, 94) or currentAccent
            local curBase = isDanger and Color3.fromRGB(225, 29, 72) or currentAccent
            local curLum = 0.299 * curBase.R + 0.587 * curBase.G + 0.114 * curBase.B
            promptCard.BackgroundColor3 = currentContainer
            if promptCardStroke then promptCardStroke.Color = currentLine end
            divider.BackgroundColor3 = currentLine
            if cancelStroke then cancelStroke.Color = currentLine end
            cancelBtn.BackgroundColor3 = promptHoveredCancel and currentButton:lerp(WHITE, 0.08) or currentButton
            confirmBtn.BackgroundColor3 = isDanger
                and (promptHoveredConfirm and Color3.fromRGB(255, 75, 85) or Color3.fromRGB(225, 29, 72))
                or (promptHoveredConfirm and currentAccent:lerp(WHITE, 0.15) or currentAccent)
            confirmLbl.TextColor3 = curLum > 0.72 and Color3.fromRGB(16, 18, 24) or WHITE
            tagLabel.TextColor3 = currentStatus
            iconImg.ImageColor3 = currentStatus
            local glowGradient = cardGlowLine:FindFirstChildOfClass("UIGradient")
            if glowGradient then
                glowGradient.Color = ColorSequence.new{
                    ColorSequenceKeypoint.new(0, currentStatus),
                    ColorSequenceKeypoint.new(0.5, WHITE),
                    ColorSequenceKeypoint.new(1, currentStatus),
                }
            end
        end
        Library.ActivePromptThemeUpdater()

        local cardScale = new("UIScale", {
            Scale = 1,
        }, promptCard)

        TweenService:Create(promptOverlay, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.55,
        }):Play()
        TweenService:Create(cardScale, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Scale = 1,
        }):Play()

        local closing = false
        local function dismiss(confirmed)
            if closing then return end
            closing = true
            TweenService:Create(promptOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundTransparency = 1,
            }):Play()
            local closeTween = TweenService:Create(cardScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Scale = 0.98,
            })
            closeTween:Play()
            closeTween.Completed:Once(function()
                if Library.ActivePromptThemeUpdater then
                    Library.ActivePromptThemeUpdater = nil
                end
                promptOverlay:Destroy()
                if confirmed then
                    if onConfirm then onConfirm() end
                else
                    if onCancel then onCancel() end
                end
            end)
        end

        bindTap(cancelBtn, function()
            dismiss(false)
        end)
        bindTap(confirmBtn, function()
            dismiss(true)
        end)
    end

    function Library:UpdateTierTags()
        if not Auth.isHwidDev then
            Auth.isDev = false
            Auth.devMode = nil
        else
            Auth.isDev = (Auth.devMode == "Developer")
        end
        local isDeveloper = (Auth.isDev == true)
        local isCreator = (self.IsCreator == true)
        local isPrem = Auth.isPremNow()
        Auth.isPrem = isPrem

        local goldCol = Color3.fromRGB(251, 191, 36)
        local goldDeep = Color3.fromRGB(245, 158, 11)

        if self.HeaderTierTag and self.HeaderTierTag.Parent then
            local tagBtn = self.HeaderTierTag
            local tagLabel = tagBtn:FindFirstChild("TierLabel")
            local tagCrown = tagBtn:FindFirstChild("TierCrown")
            local tagStroke = tagBtn:FindFirstChildOfClass("UIStroke")

            local cContainer = genv.uicontainer or Color3.fromRGB(19, 20, 24)
            local cLine = genv.uiline or Color3.fromRGB(34, 35, 42)
            local cAccent = genv.accent or Color3.fromRGB(168, 85, 247)
            local showUpgrade = (not isPrem) and headerTierHovered and not (self.IsHWIDDeveloper == true)
            local developerCol = cAccent
            local targetTierText = isDeveloper and "DEVELOPER" or (isCreator and "CREATOR" or (isPrem and "PREMIUM" or (showUpgrade and "UPGRADE" or "FREE")))
            layoutTierContent(targetTierText, true)

            local targetBackground = isDeveloper
                and cContainer:lerp(developerCol, 0.34)
                or (isCreator and cContainer:lerp(goldDeep, 0.34)
                or (isPrem and cAccent:lerp(cContainer, 0.55) or cContainer:lerp(WHITE, showUpgrade and 0.08 or 0.05)))

            TweenService:Create(
                tagBtn,
                TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                {BackgroundColor3 = targetBackground}
            ):Play()

            if tagStroke then
                TweenService:Create(
                    tagStroke,
                    TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    {
                        Color = isCreator and goldCol or cAccent:lerp(WHITE, 0.15),
                        Transparency = isCreator and 0.08 or (isPrem and 0.1 or 0.05)
                    }
                ):Play()
            end

            if tagCrown then
                tagCrown.Image = isDeveloper and "rbxassetid://79541605299928" or (isCreator and "rbxassetid://10734966248" or "rbxassetid://10709818626")
                tagCrown.ImageColor3 = isDeveloper and WHITE or (isCreator and Color3.fromRGB(253, 224, 71) or ((isPrem or showUpgrade) and WHITE or cAccent:lerp(WHITE, 0.3)))
            end

            if tagLabel then
                animateTierLabel(targetTierText, WHITE)
                tagLabel.TextSize = 10
            end
        end

        if self.UserAvatarStatusDot and self.UserAvatarStatusDot.Parent then
            self.UserAvatarStatusDot.BackgroundColor3 = isDeveloper and (genv.accent or Color3.fromRGB(168, 85, 247)) or (isCreator and goldCol or (isPrem and (genv.accent or Color3.fromRGB(168, 85, 247)) or Color3.fromRGB(34, 197, 94)))
        end

        if self.UserAvatarStroke and self.UserAvatarStroke.Parent then
            self.UserAvatarStroke.Color = isDeveloper and (genv.accent or Color3.fromRGB(168, 85, 247)) or (isCreator and goldCol or (isPrem and (genv.accent or Color3.fromRGB(168, 85, 247)) or Color3.fromRGB(44, 46, 58)))
            self.UserAvatarStroke.Transparency = isDeveloper and 0.1 or (isCreator and 0.1 or (isPrem and 0.2 or 0.6))
        end

        if modalData and modalData.userTierTag then
            local cContainer = genv.uicontainer or Color3.fromRGB(19, 20, 24)
            local cAccent = genv.accent or Color3.fromRGB(168, 85, 247)
            local developerCol = cAccent
            modalData.userTierTag.BackgroundColor3 = self.IsDeveloper and developerCol:lerp(cContainer, 0.55) or (isCreator and goldDeep:lerp(cContainer, 0.55) or (isPrem and cAccent:lerp(cContainer, 0.45) or cContainer:lerp(cAccent, 0.12)))
            if modalData.userTierStroke then
                modalData.userTierStroke.Color = self.IsDeveloper and developerCol or (isCreator and goldCol or cAccent)
            end
            if modalData.userTierLabel then
                modalData.userTierLabel.Text = self.IsDeveloper and "DEVELOPER" or (isCreator and "Content Creator" or (isPrem and "Lifetime Premium" or "Free Tier"))
                modalData.userTierLabel.TextColor3 = self.IsDeveloper and Color3.fromRGB(125, 211, 252) or (isCreator and Color3.fromRGB(254, 243, 199) or (isPrem and WHITE or Color3.fromRGB(200, 205, 225)))
            end
        end
    end

    function Library:SetCreatorMode(enabled)
        if Auth.isHwidDev == true then
            self.IsCreator = false
            Auth.isPrem = (Auth.devMode ~= "Free")
        else
            self.IsCreator = (enabled == true)
            Auth.isPrem = Auth.isPremNow()
        end
        if self.UpdateTierTags then self:UpdateTierTags() end
        if updateHUDThemes then pcall(updateHUDThemes) end
    end

    function Library:ApplyPremiumAccess()
        local premium = Auth.isPremNow()
        Auth.isPrem = premium
        self.PremiumGatedControls = self.PremiumGatedControls or {}
        for _, item in ipairs(self.PremiumGatedControls) do
            local frame, obj = item.frame, item.obj
            if obj then
                if not premium and obj.state == true then
                                                                                 
                    obj.isLocked = false
                    if type(obj.UpdateToggle) == "function" then
                        pcall(obj.UpdateToggle, obj, false, true)
                    elseif type(obj.SetValue) == "function" then
                        pcall(obj.SetValue, obj, false, true)
                    else
                        obj.state = false
                    end
                    obj.state = false
                    if obj.flag and self.Flags then self.Flags[obj.flag] = false end
                    if type(obj.callback) == "function" then pcall(obj.callback, false) end
                end
                obj.isLocked = not premium
                if obj._box and typeof(obj._box) == "Instance" and obj._box:IsA("TextBox") then
                    obj._box.TextEditable = premium
                end
            end
            if frame and frame.Parent then
                if premium then
                    local overlay = frame:FindFirstChild("BlockedOverlay")
                    if overlay then pcall(function() overlay:Destroy() end) end
                    local premStroke = frame:FindFirstChild("MoondietyPremiumStroke")
                    if premStroke then pcall(function() premStroke:Destroy() end) end
                    self:LockElement(frame, obj)
                    local pin = frame:FindFirstChild("PinBtn")
                    if pin then pin.Visible = true end
                else
                    if not frame:FindFirstChild("BlockedOverlay") then
                        self:LockElement(frame, obj)
                    end
                end
            end
        end
        if self.UpdateTierTags then pcall(self.UpdateTierTags, self) end
        if self.UpdateHUDThemes then pcall(self.UpdateHUDThemes) end
    end

    function Library:UnlockAll(token)
        local ba = Auth.getBoot()
        local tokenOk = (type(ba) == "table" and type(ba.checkToken) == "function" and ba.checkToken(token) == true)
        local devOk = (Auth.isHwidDev == true and Auth.devMode ~= "Free")
        if not tokenOk and not devOk then return end
        if tokenOk then Auth.unlockedPrem = true end
        Auth.isPrem = true
        if genv then
            genv._MoondietyPremium = true
        end
        self:ApplyPremiumAccess()
    end

    function Library:LockElement(frame, obj)
        if not frame or not frame:IsA("GuiObject") then return end
        self.PremiumGatedControls = self.PremiumGatedControls or {}
        local record = nil
        for _, item in ipairs(self.PremiumGatedControls) do
            if item.frame == frame and item.obj == obj then record = item break end
        end
        if not record then
            record = {frame = frame, obj = obj}
            table.insert(self.PremiumGatedControls, record)
        end
        if obj then
            obj.isLocked = (Auth.isPrem ~= true)
            if not table.find(self.LockedObjects, obj) then table.insert(self.LockedObjects, obj) end
        end
        if Auth.isPrem then
            for _, markerName in ipairs({"MoondietyPremiumAccent", "MoondietyPremiumTag", "MoondietyPremiumGlow"}) do
                local marker = frame:FindFirstChild(markerName)
                if marker then pcall(function() marker:Destroy() end) end
            end
            local premiumStroke = frame:FindFirstChild("MoondietyPremiumStroke")
            if not premiumStroke then
                local accentColor = genv.accent or Color3.fromRGB(190, 82, 96)
                premiumStroke = stroke(frame, accentColor, 0.85, 0.48)
                premiumStroke.Name = "MoondietyPremiumStroke"
                table.insert(self.LockedElements, premiumStroke)
            end
            return
        end

        for _, markerName in ipairs({"MoondietyPremiumAccent", "MoondietyPremiumTag", "MoondietyPremiumGlow"}) do
            local marker = frame:FindFirstChild(markerName)
            if marker then pcall(function() marker:Destroy() end) end
        end

        local premStroke = frame:FindFirstChild("MoondietyPremiumStroke")
        if not premStroke then
            premStroke = stroke(frame, genv.accent or Color3.fromRGB(244, 63, 94), 1.25, 0.12)
            premStroke.Name = "MoondietyPremiumStroke"
            table.insert(self.LockedElements, premStroke)
        end

        local overlay = new("TextButton", {
            Name = "BlockedOverlay",
            BackgroundColor3 = genv.blockedoverlay or Color3.fromRGB(12, 13, 18),
            BackgroundTransparency = 0.88,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 15,
            Active = true,
            AutoButtonColor = false,
            Text = "",
        }, frame)
        table.insert(genv.UIElements, overlay)
        corner(overlay, 10)

        local overlayStroke = stroke(overlay, genv.accent or Color3.fromRGB(244, 63, 94), 1.15, 0.35)
        overlayStroke.Name = "MoondietyPremiumStroke"
        table.insert(self.LockedElements, overlayStroke)

        local pinChild = frame:FindFirstChild("PinBtn")
        if pinChild then pinChild.Visible = false end

        local lockBadge = new("Frame", {
            Name = "LockBadge",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.new(0, 0, 0, 22),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(244, 63, 94), 0.18),
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            ZIndex = 16,
        }, overlay)
        table.insert(genv.UIElements, lockBadge)
        corner(lockBadge, 6)
        local badgeStroke = stroke(lockBadge, genv.accent or Color3.fromRGB(244, 63, 94), 1, 0.25)
        badgeStroke.Name = "MoondietyPremiumStroke"
        table.insert(self.LockedElements, badgeStroke)

        new("UIPadding", {
            PaddingLeft = UDim.new(0, 7),
            PaddingRight = UDim.new(0, 7),
        }, lockBadge)

        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 5),
        }, lockBadge)

        local lockIcon = new("ImageLabel", {
            Name = "LockIcon",
            Size = UDim2.new(0, 12, 0, 12),
            BackgroundTransparency = 1,
            Image = "rbxassetid://134724289526879",
            ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            LayoutOrder = 1,
            ZIndex = 17,
        }, lockBadge)
        table.insert(genv.UIElements, lockIcon)

        local lockLabel = new("TextLabel", {
            Name = "BlockedText",
            BackgroundTransparency = 1,
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            FontFace = font(Enum.FontWeight.SemiBold),
            TextColor3 = genv.blockedtext or (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(WHITE, 0.35),
            TextSize = 11,
            Text = "LOCKED",
            LayoutOrder = 2,
            ZIndex = 17,
        }, lockBadge)
        table.insert(genv.UIElements, lockLabel)

        overlay.MouseEnter:Connect(function()
            local cAcc = genv.accent or Color3.fromRGB(244, 63, 94)
            TweenService:Create(overlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundTransparency = 0.78,
            }):Play()
            TweenService:Create(overlayStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Color = cAcc,
                Transparency = 0.05,
            }):Play()
            TweenService:Create(lockBadge, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                BackgroundColor3 = cAcc:lerp(Color3.fromRGB(18, 18, 24), 0.25),
                BackgroundTransparency = 0,
            }):Play()
            TweenService:Create(badgeStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Color = cAcc:lerp(WHITE, 0.35),
                Transparency = 0,
            }):Play()
            TweenService:Create(lockIcon, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                ImageColor3 = WHITE,
            }):Play()
            lockLabel.Text = "UNLOCK"
            lockLabel.TextColor3 = WHITE
        end)

        overlay.MouseLeave:Connect(function()
            local cAcc = genv.accent or Color3.fromRGB(244, 63, 94)
            local cCont = genv.uicontainer or Color3.fromRGB(18, 19, 24)
            TweenService:Create(overlay, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundTransparency = 0.88,
            }):Play()
            TweenService:Create(overlayStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Color = cAcc,
                Transparency = 0.35,
            }):Play()
            TweenService:Create(lockBadge, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                BackgroundColor3 = cCont:lerp(cAcc, 0.18),
                BackgroundTransparency = 0,
            }):Play()
            TweenService:Create(badgeStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Color = cAcc,
                Transparency = 0.25,
            }):Play()
            TweenService:Create(lockIcon, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                ImageColor3 = cAcc,
            }):Play()
            lockLabel.Text = "LOCKED"
            lockLabel.TextColor3 = genv.blockedtext or cAcc:lerp(WHITE, 0.35)
        end)

        local badgeShaking = false
        bindTap(overlay, function()
            if not badgeShaking and lockBadge and lockBadge.Parent then
                badgeShaking = true
                task.spawn(function()
                    local basePos = UDim2.new(1, -10, 0.5, 0)
                    local offsets = {-6, 6, -4, 4, -2, 0}
                    local rots = {-18, 18, -12, 12, -6, 0}
                    for i, off in ipairs(offsets) do
                        if not (lockBadge and lockBadge.Parent) then break end
                        lockBadge.Position = UDim2.new(1, -10 + off, 0.5, 0)
                        if lockIcon then lockIcon.Rotation = rots[i] or 0 end
                        task.wait(0.022)
                    end
                    if lockBadge and lockBadge.Parent then
                        lockBadge.Position = basePos
                    end
                    if lockIcon and lockIcon.Parent then
                        lockIcon.Rotation = 0
                    end
                    badgeShaking = false
                end)
            end
            Library:ShowPremiumPrompt()
        end)

        table.insert(self.LockedElements, overlay)
        return overlay
    end

    function Library:ShowPremiumPrompt()
        local verifiedPrem = Auth.isPremNow()
        Auth.isPrem = verifiedPrem
        if verifiedPrem then return end
        if self.ActivePremiumPrompt and self.ActivePremiumPrompt.Parent then return end

        local targetParent = screen or getSafeGuiParent()
        if not targetParent then return end

        local promptGui = new("TextButton", {
            Name = "MoondietyPremiumModal",
            Size = UDim2.fromScale(1, 1),
            Position = UDim2.new(0, 0, 0, 0),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 5000,
        }, targetParent)
        self.ActivePremiumPrompt = promptGui

        local root = new("Frame", {
            Name = "Root",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 484, 0, 326),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 5001,
        }, promptGui)

        local cardScale = new("UIScale", {
            Scale = 0.88,
        }, root)

        local shadow = new("ImageLabel", {
            Name = "Shadow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 6),
            Size = UDim2.new(1, 72, 1, 72),
            BackgroundTransparency = 1,
            Image = "rbxassetid://17290899982",
            ImageColor3 = Color3.fromRGB(0, 0, 0),
            ImageTransparency = 0.28,
            ZIndex = 5001,
        }, root)

        local ambientGlow = new("Frame", {
            Name = "AmbientGlow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(1, 16, 1, 16),
            BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            BackgroundTransparency = 0.88,
            BorderSizePixel = 0,
            ZIndex = 5001,
        }, root)
        corner(ambientGlow, 22)

        local card = new("Frame", {
            Name = "Card",
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundColor3 = Color3.fromRGB(18, 19, 26),
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 5002,
        }, root)
        corner(card, 16)
        local cardStroke = stroke(card, genv.accent or Color3.fromRGB(244, 63, 94), 1.35, 0.14)

        new("UIGradient", {
            Rotation = 90,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, WHITE),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 222, 232)),
            }),
        }, card)

        local topGlowBar = new("Frame", {
            Name = "TopGlowBar",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 0),
            Size = UDim2.new(0.78, 0, 0, 2),
            BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            BorderSizePixel = 0,
            ZIndex = 5006,
        }, card)
        new("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.25, 0.25),
                NumberSequenceKeypoint.new(0.5, 0),
                NumberSequenceKeypoint.new(0.75, 0.25),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }, topGlowBar)

        local watermark = new("ImageLabel", {
            Name = "Watermark",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            Image = "rbxassetid://70761672716907",
            ImageColor3 = (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(WHITE, 0.35),
            ImageTransparency = 0.2,
            ImageRectOffset = Vector2.new(476, 0),
            ImageRectSize = Vector2.new(484, 320),
            ScaleType = Enum.ScaleType.Stretch,
            ZIndex = 5003,
        }, card)
        corner(watermark, 16)

        local header = new("Frame", {
            Name = "Header",
            Size = UDim2.new(1, 0, 0, 54),
            Position = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 1,
            ZIndex = 5004,
        }, card)

        local isMWordmark = tostring(mainName or "Moondiety"):sub(1, 1):lower() == "m"
        local displayRest = isMWordmark and tostring(mainName or "Moondiety"):sub(2) or tostring(mainName or "Moondiety")
        local initModalAccent = genv.accent or Color3.fromRGB(244, 63, 94)

        local modalLogo = new("ImageLabel", {
            Name = "Logo",
            Size = UDim2.new(0, 34, 0, 34),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 29, 0.5, -2),
            BackgroundTransparency = 1,
            Image = "rbxassetid://85678543701264",
            ImageColor3 = initModalAccent,
            ZIndex = 5006,
        }, header)

        local titleLabel = new("TextLabel", {
            Name = "Title",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, isMWordmark and 44 or 49, 0.5, -1),
            Size = UDim2.new(0, 190, 0, 22),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.ExtraBold),
            Text = displayRest,
            TextColor3 = WHITE,
            TextSize = 19,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5005,
        }, header)
        local titleGrad = new("UIGradient", {
            Rotation = 0,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, WHITE),
                ColorSequenceKeypoint.new(0.42, WHITE:lerp(initModalAccent, 0.35)),
                ColorSequenceKeypoint.new(1, initModalAccent),
            }),
        }, titleLabel)

        local subTitleLabel = new("TextLabel", {
            Name = "SubTitle",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, isMWordmark and 45 or 50, 0.5, 11),
            Size = UDim2.new(0, 200, 0, 11),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "P R E M I U M   A C C E S S",
            TextColor3 = initModalAccent:lerp(WHITE, 0.22),
            TextSize = 8,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5005,
        }, header)

        local pricePill = new("Frame", {
            Name = "PricePill",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -50, 0.5, 0),
            Size = UDim2.new(0, 98, 0, 26),
            BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(genv.accent or Color3.fromRGB(244, 63, 94), 0.18),
            BorderSizePixel = 0,
            ZIndex = 5005,
        }, header)
        corner(pricePill, 8)
        local priceStroke = stroke(pricePill, genv.accent or Color3.fromRGB(244, 63, 94), 1, 0.22)

        local priceCrown = new("ImageLabel", {
            Name = "CrownIcon",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 8, 0.5, 0),
            Size = UDim2.new(0, 12, 0, 12),
            BackgroundTransparency = 1,
            Image = "rbxassetid://10709818626",
            ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            ZIndex = 5006,
        }, pricePill)

        local priceLabel = new("TextLabel", {
            Name = "PriceLabel",
            Position = UDim2.new(0, 24, 0, 0),
            Size = UDim2.new(1, -28, 1, 0),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "$10 LIFETIME",
            TextColor3 = WHITE,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5006,
        }, pricePill)

        local closeBtn = new("TextButton", {
            Name = "CloseButton",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -16, 0.5, 0),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundColor3 = Color3.fromRGB(26, 28, 38),
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 5005,
        }, header)
        corner(closeBtn, 7)
        local closeStroke = stroke(closeBtn, Color3.fromRGB(46, 50, 66), 1, 0.3)

        local pCloseBar1 = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 10, 0, 2),
            Rotation = 45,
            BackgroundColor3 = Color3.fromRGB(170, 176, 196),
            BorderSizePixel = 0,
            ZIndex = 5006,
        }, closeBtn)
        pill(pCloseBar1)

        local pCloseBar2 = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 10, 0, 2),
            Rotation = -45,
            BackgroundColor3 = Color3.fromRGB(170, 176, 196),
            BorderSizePixel = 0,
            ZIndex = 5006,
        }, closeBtn)
        pill(pCloseBar2)

        closeBtn.MouseEnter:Connect(function()
            local hoverAccent = genv.accent or Color3.fromRGB(244, 63, 94)
            TweenService:Create(closeBtn, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = hoverAccent,
            }):Play()
            TweenService:Create(pCloseBar1, TweenInfo.new(0.16), {BackgroundColor3 = WHITE}):Play()
            TweenService:Create(pCloseBar2, TweenInfo.new(0.16), {BackgroundColor3 = WHITE}):Play()
            if closeStroke then
                TweenService:Create(closeStroke, TweenInfo.new(0.16), {Color = hoverAccent, Transparency = 0}):Play()
            end
        end)
        closeBtn.MouseLeave:Connect(function()
            local baseContainer = genv.uicontainer or Color3.fromRGB(18, 19, 24)
            local baseLine = genv.uiline or Color3.fromRGB(46, 50, 66)
            TweenService:Create(closeBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = baseContainer:lerp(WHITE, 0.06),
            }):Play()
            TweenService:Create(pCloseBar1, TweenInfo.new(0.18), {BackgroundColor3 = Color3.fromRGB(170, 176, 196)}):Play()
            TweenService:Create(pCloseBar2, TweenInfo.new(0.18), {BackgroundColor3 = Color3.fromRGB(170, 176, 196)}):Play()
            if closeStroke then
                TweenService:Create(closeStroke, TweenInfo.new(0.18), {Color = baseLine, Transparency = 0.25}):Play()
            end
        end)

        local headerDivider = new("Frame", {
            Name = "HeaderDivider",
            Position = UDim2.new(0, 16, 0, 54),
            Size = UDim2.new(1, -32, 0, 1),
            BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            BorderSizePixel = 0,
            ZIndex = 5004,
        }, card)
        new("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.85),
                NumberSequenceKeypoint.new(0.5, 0.35),
                NumberSequenceKeypoint.new(1, 0.85),
            }),
        }, headerDivider)

        local infoCard = new("Frame", {
            Name = "InfoCard",
            Position = UDim2.new(0, 16, 0, 62),
            Size = UDim2.new(1, -32, 0, 120),
            BackgroundColor3 = Color3.fromRGB(25, 27, 36),
            BackgroundTransparency = 0.34,
            BorderSizePixel = 0,
            ZIndex = 5004,
        }, card)
        corner(infoCard, 10)
        local infoStroke = stroke(infoCard, Color3.fromRGB(48, 52, 68), 1, 0.35)
        local noteAccent = new("Frame", {
            Name = "NoteAccent",
            Position = UDim2.new(0, 10, 0, 10),
            Size = UDim2.new(0, 3, 0, 28),
            BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            BorderSizePixel = 0,
            ZIndex = 5006,
        }, infoCard)
        pill(noteAccent)

        new("TextLabel", {
            Name = "InfoTitle",
            Position = UDim2.new(0, 20, 0, 8),
            Size = UDim2.new(1, -28, 0, 16),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "What You Get?",
            TextColor3 = WHITE,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5005,
        }, infoCard)

        new("TextLabel", {
            Name = "InfoDesc",
            Position = UDim2.new(0, 20, 0, 24),
            Size = UDim2.new(1, -28, 0, 16),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Medium),
            Text = "Support us to keep the script keyless & unlock every Premium perk",
            TextColor3 = Color3.fromRGB(180, 185, 200),
            TextSize = 11,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5005,
        }, infoCard)

        local infoInnerDivider = new("Frame", {
            Name = "InfoDivider",
            Position = UDim2.new(0, 12, 0, 46),
            Size = UDim2.new(1, -24, 0, 1),
            BackgroundColor3 = Color3.fromRGB(48, 52, 68),
            BackgroundTransparency = 0.45,
            BorderSizePixel = 0,
            ZIndex = 5005,
        }, infoCard)

        local perksGrid = new("Frame", {
            Name = "PerksGrid",
            Position = UDim2.new(0, 12, 0, 54),
            Size = UDim2.new(1, -24, 0, 56),
            BackgroundTransparency = 1,
            ZIndex = 5005,
        }, infoCard)

        local perkChips = {}
        local perkData = {
            {icon = "rbxassetid://10709818626", text = "All Premium Features (All Games)", pos = UDim2.new(0, 0, 0, 0)},
            {icon = "rbxassetid://10734966248", text = "Priority for Suggested Features", pos = UDim2.new(0.5, 4, 0, 0)},
            {icon = "rbxassetid://10734951847", text = "Lifetime Permanent Premium", pos = UDim2.new(0, 0, 0, 30)},
            {icon = "rbxassetid://10723406885", text = "Meow by Dev", pos = UDim2.new(0.5, 4, 0, 30)},
        }
        for idx, pInfo in ipairs(perkData) do
            local chip = new("Frame", {
                Name = "Perk" .. idx,
                Position = pInfo.pos,
                Size = UDim2.new(0.5, -4, 0, 25),
                BackgroundColor3 = Color3.fromRGB(18, 20, 28),
                BackgroundTransparency = 0.28,
                BorderSizePixel = 0,
                ZIndex = 5005,
            }, perksGrid)
            corner(chip, 6)
            local chipStroke = stroke(chip, genv.accent or Color3.fromRGB(244, 63, 94), 1, 0.55)
            local chipIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 8, 0.5, 0),
                Size = UDim2.new(0, 11, 0, 11),
                BackgroundTransparency = 1,
                Image = pInfo.icon,
                ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                ZIndex = 5006,
            }, chip)
            local chipText = new("TextLabel", {
                Position = UDim2.new(0, 24, 0, 0),
                Size = UDim2.new(1, -28, 1, 0),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.SemiBold),
                Text = pInfo.text,
                TextColor3 = Color3.fromRGB(228, 232, 244),
                TextSize = 10,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5006,
            }, chip)
            table.insert(perkChips, {chip = chip, stroke = chipStroke, icon = chipIcon, text = chipText})
        end

        local inputContainer = new("Frame", {
            Name = "InputContainer",
            Position = UDim2.new(0, 16, 0, 192),
            Size = UDim2.new(1, -32, 0, 42),
            BackgroundColor3 = Color3.fromRGB(25, 27, 36),
            BackgroundTransparency = 0.28,
            BorderSizePixel = 0,
            ZIndex = 5004,
        }, card)
        corner(inputContainer, 10)
        local inputStroke = stroke(inputContainer, Color3.fromRGB(48, 52, 68), 1, 0.35)

        local inputIcon = new("ImageLabel", {
            Name = "InputIcon",
            Size = UDim2.new(0, 15, 0, 15),
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 13, 0.5, 0),
            BackgroundTransparency = 1,
            Image = "rbxassetid://10723416652",
            ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            ZIndex = 5005,
        }, inputContainer)

        local showPaste = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile
        local textBox = new("TextBox", {
            Name = "KeyInput",
            Position = UDim2.new(0, 36, 0, 0),
            Size = UDim2.new(1, showPaste and -104 or -46, 1, 0),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Medium),
            PlaceholderText = "Paste or enter your license key...",
            PlaceholderColor3 = Color3.fromRGB(125, 130, 148),
            Text = "",
            TextColor3 = WHITE,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ClearTextOnFocus = false,
            ZIndex = 5005,
        }, inputContainer)

        local pasteBtn = new("TextButton", {
            Name = "PasteButton",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -7, 0.5, 0),
            Size = UDim2.new(0, 56, 0, 28),
            BackgroundColor3 = Color3.fromRGB(32, 34, 46),
            BorderSizePixel = 0,
            AutoButtonColor = false,
            FontFace = font(Enum.FontWeight.SemiBold),
            Text = "Paste",
            TextColor3 = Color3.fromRGB(210, 215, 230),
            TextSize = 11,
            Visible = showPaste,
            ZIndex = 5005,
        }, inputContainer)
        corner(pasteBtn, 7)
        local pasteStroke = stroke(pasteBtn, Color3.fromRGB(56, 60, 78), 1, 0.35)

        pasteBtn.MouseEnter:Connect(function()
            local cAcc = genv.accent or Color3.fromRGB(244, 63, 94)
            TweenService:Create(pasteBtn, TweenInfo.new(0.15), {
                BackgroundColor3 = cAcc:lerp(Color3.fromRGB(24, 26, 36), 0.55),
                TextColor3 = WHITE,
            }):Play()
            if pasteStroke then
                TweenService:Create(pasteStroke, TweenInfo.new(0.15), {Color = cAcc, Transparency = 0.15}):Play()
            end
        end)
        pasteBtn.MouseLeave:Connect(function()
            local cContainer = genv.uicontainer or Color3.fromRGB(18, 19, 24)
            local cLine = genv.uiline or Color3.fromRGB(48, 52, 68)
            TweenService:Create(pasteBtn, TweenInfo.new(0.18), {
                BackgroundColor3 = cContainer:lerp(WHITE, 0.08),
                TextColor3 = Color3.fromRGB(210, 215, 230),
            }):Play()
            if pasteStroke then
                TweenService:Create(pasteStroke, TweenInfo.new(0.18), {Color = cLine, Transparency = 0.3}):Play()
            end
        end)

        textBox.Focused:Connect(function()
            TweenService:Create(inputStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(244, 63, 94), Transparency = 0.05}):Play()
            TweenService:Create(inputIcon, TweenInfo.new(0.2), {ImageColor3 = WHITE}):Play()
        end)
        textBox.FocusLost:Connect(function()
            TweenService:Create(inputStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(48, 52, 68), Transparency = 0.35}):Play()
            TweenService:Create(inputIcon, TweenInfo.new(0.2), {ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94)}):Play()
        end)

        local defaultStoreNote = "Instant delivery at moondiety.com/shop  •  Robux, PayPal, Crypto & more"
        local statusLabel = new("TextLabel", {
            Name = "StatusLabel",
            Position = UDim2.new(0, 18, 0, 240),
            Size = UDim2.new(1, -36, 0, 16),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Medium),
            Text = defaultStoreNote,
            TextColor3 = Color3.fromRGB(165, 172, 192),
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Center,
            ZIndex = 5004,
        }, card)

        bindTap(pasteBtn, function()
            local clipFn = (typeof(getclipboard) == "function" and getclipboard) or (typeof(fromclipboard) == "function" and fromclipboard)
            if clipFn then
                local ok, clip = pcall(clipFn)
                if ok and type(clip) == "string" and #clip > 0 then
                    textBox.Text = clip:match("^%s*(.-)%s*$") or clip
                    statusLabel.TextColor3 = Color3.fromRGB(52, 211, 153)
                    statusLabel.Text = "Pasted key from clipboard."
                    return
                end
            end
            textBox:CaptureFocus()
        end)

        local btnContainer = new("Frame", {
            Name = "ButtonContainer",
            Position = UDim2.new(0, 16, 0, 264),
            Size = UDim2.new(1, -32, 0, 44),
            BackgroundTransparency = 1,
            ZIndex = 5004,
        }, card)

        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
            VerticalAlignment = Enum.VerticalAlignment.Center,
        }, btnContainer)

        local buyBtn = new("TextButton", {
            Name = "BuyKeyButton",
            Size = UDim2.new(0.46, -5, 1, 0),
            BackgroundColor3 = Color3.fromRGB(30, 33, 46),
            BorderSizePixel = 0,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "Buy Lifetime Key",
            TextColor3 = WHITE,
            TextSize = 13,
            AutoButtonColor = false,
            LayoutOrder = 1,
            ZIndex = 5005,
        }, btnContainer)
        corner(buyBtn, 10)
        local buyStroke = stroke(buyBtn, genv.accent or Color3.fromRGB(244, 63, 94), 1.2, 0.2)

        local checkBtn = new("TextButton", {
            Name = "CheckKeyButton",
            Size = UDim2.new(0.54, -5, 1, 0),
            BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            BorderSizePixel = 0,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "Activate Key",
            TextColor3 = WHITE,
            TextSize = 13,
            AutoButtonColor = false,
            LayoutOrder = 2,
            ZIndex = 5005,
        }, btnContainer)
        corner(checkBtn, 10)
        new("UIGradient", {
            Rotation = 90,
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, WHITE),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 215, 225)),
            }),
        }, checkBtn)
        local activateStroke = stroke(checkBtn, WHITE, 1.2, 0.55)

        local activateHovered = false
        local function refreshActivateVisual()
            local cAcc = genv.accent or Color3.fromRGB(244, 63, 94)
            local hasText = #textBox.Text:gsub("%s", "") > 0
            local activeVisual = activateHovered or hasText
            local baseColor = activeVisual and cAcc:lerp(WHITE, 0.14) or cAcc
            TweenService:Create(checkBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = baseColor,
                TextColor3 = WHITE,
            }):Play()
            if activateStroke then
                TweenService:Create(activateStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    Color = cAcc:lerp(WHITE, 0.45),
                    Transparency = activeVisual and 0.12 or 0.45,
                    Thickness = activeVisual and 1.4 or 1.15,
                }):Play()
            end
        end
        checkBtn.MouseEnter:Connect(function()
            activateHovered = true
            refreshActivateVisual()
        end)
        checkBtn.MouseLeave:Connect(function()
            activateHovered = false
            refreshActivateVisual()
        end)
        textBox.Focused:Connect(refreshActivateVisual)
        textBox:GetPropertyChangedSignal("Text"):Connect(refreshActivateVisual)
        textBox.FocusLost:Connect(refreshActivateVisual)

        local buyHovered = false
        local buyCopied = false
        local function refreshBuyVisual()
            local accent = genv.accent or Color3.fromRGB(244, 63, 94)
            local container = genv.uicontainer or Color3.fromRGB(18, 19, 24)
            local base = container:lerp(accent, 0.16)
            local hover = container:lerp(accent, 0.32)
            local copied = container:lerp(Color3.fromRGB(52, 211, 153), 0.34)
            local target = buyCopied and copied or (buyHovered and hover or base)
            TweenService:Create(buyBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundColor3 = target,
                TextColor3 = WHITE,
            }):Play()
            if buyStroke then
                TweenService:Create(buyStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    Color = buyCopied and Color3.fromRGB(52, 211, 153) or accent,
                    Transparency = buyHovered and 0.05 or 0.22,
                    Thickness = buyHovered and 1.4 or 1.2,
                }):Play()
            end
        end
        buyBtn.MouseEnter:Connect(function()
            buyHovered = true
            refreshBuyVisual()
        end)
        buyBtn.MouseLeave:Connect(function()
            buyHovered = false
            refreshBuyVisual()
        end)

        Library.UpdatePremiumPromptTheme = function()
            if not (promptGui and promptGui.Parent) then return end
            local cAccent = genv.accent or Color3.fromRGB(244, 63, 94)
            local cContainer = genv.uicontainer or Color3.fromRGB(18, 19, 24)
            local cLine = genv.uiline or Color3.fromRGB(48, 52, 68)
            local cText = genv.tabtextcolor or WHITE
            ambientGlow.BackgroundColor3 = cAccent
            topGlowBar.BackgroundColor3 = cAccent
            watermark.ImageColor3 = cAccent:lerp(WHITE, 0.35)
            watermark.ImageTransparency = 0.2
            card.BackgroundColor3 = cContainer
            card.BackgroundTransparency = 0
            if cardStroke then
                cardStroke.Color = cAccent:lerp(cLine, 0.35)
                cardStroke.Transparency = 0.14
            end
            titleLabel.TextColor3 = WHITE
            if titleGrad then
                titleGrad.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, WHITE),
                    ColorSequenceKeypoint.new(0.42, WHITE:lerp(cAccent, 0.35)),
                    ColorSequenceKeypoint.new(1, cAccent),
                })
            end
            modalLogo.ImageColor3 = cAccent
            subTitleLabel.TextColor3 = cAccent:lerp(WHITE, 0.22)
            pricePill.BackgroundColor3 = cContainer:lerp(cAccent, 0.18)
            if priceStroke then
                priceStroke.Color = cAccent
                priceStroke.Transparency = 0.2
            end
            priceCrown.ImageColor3 = cAccent
            priceLabel.TextColor3 = WHITE
            closeBtn.BackgroundColor3 = cContainer:lerp(WHITE, 0.06)
            if closeStroke then closeStroke.Color = cLine; closeStroke.Transparency = 0.25 end
            headerDivider.BackgroundColor3 = cAccent
            noteAccent.BackgroundColor3 = cAccent
            infoCard.BackgroundColor3 = cContainer:lerp(WHITE, 0.04)
            if infoStroke then
                infoStroke.Color = cAccent:lerp(cLine, 0.55)
                infoStroke.Transparency = 0.35
            end
            infoInnerDivider.BackgroundColor3 = cLine
            local infoTitle = infoCard:FindFirstChild("InfoTitle")
            local infoDesc = infoCard:FindFirstChild("InfoDesc")
            if infoTitle then infoTitle.TextColor3 = cText end
            if infoDesc then infoDesc.TextColor3 = cText:lerp(cContainer, 0.32) end
            for _, pk in ipairs(perkChips) do
                pk.chip.BackgroundColor3 = cContainer:lerp(cAccent, 0.1)
                pk.stroke.Color = cAccent
                pk.stroke.Transparency = 0.45
                pk.icon.ImageColor3 = cAccent
            end
            inputContainer.BackgroundColor3 = cContainer:lerp(WHITE, 0.03)
            inputStroke.Color = cLine
            inputIcon.ImageColor3 = cAccent
            pasteBtn.BackgroundColor3 = cContainer:lerp(WHITE, 0.08)
            if pasteStroke then pasteStroke.Color = cLine end
            refreshActivateVisual()
            refreshBuyVisual()
        end
        Library.UpdatePremiumPromptTheme()

        TweenService:Create(promptGui, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.55,
        }):Play()
        TweenService:Create(cardScale, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Scale = 1,
        }):Play()

        local isClosing = false
        local isVerifying = false
        local function dismiss()
            if isClosing or isVerifying then return end
            isClosing = true
            local tBackdrop = TweenService:Create(promptGui, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                BackgroundTransparency = 1,
            })
            local tCard = TweenService:Create(cardScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
                Scale = 0.85,
            })
            tBackdrop:Play()
            tCard:Play()
            task.delay(0.22, function()
                if promptGui and promptGui.Parent then
                    promptGui:Destroy()
                end
                if self.ActivePremiumPrompt == promptGui then
                    self.ActivePremiumPrompt = nil
                end
            end)
        end

        local function shakeCard()
            task.spawn(function()
                local orig = UDim2.new(0.5, 0, 0.5, 0)
                local offsets = {-7, 7, -5, 5, -2, 2, 0}
                for _, off in ipairs(offsets) do
                    root.Position = UDim2.new(0.5, off, 0.5, 0)
                    task.wait(0.025)
                end
                root.Position = orig
            end)
        end

        bindTap(closeBtn, dismiss)
        promptGui.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                local mousePos = input.Position
                local rootPos = root.AbsolutePosition
                local rootSz = root.AbsoluteSize
                if mousePos.X < rootPos.X or mousePos.X > (rootPos.X + rootSz.X) or mousePos.Y < rootPos.Y or mousePos.Y > (rootPos.Y + rootSz.Y) then
                    dismiss()
                end
            end
        end)

        bindTap(buyBtn, function()
            local shopUrl = "https://moondiety.com/shop"
            pcall(function()
                if typeof(setclipboard) == "function" then
                    setclipboard(shopUrl)
                end
            end)
            pcall(function()
                if typeof(openurl) == "function" then
                    openurl(shopUrl)
                end
            end)
            buyBtn.Text = "Link Copied!"
            buyCopied = true
            refreshBuyVisual()
            task.delay(2, function()
                if buyBtn and buyBtn.Parent then
                    buyBtn.Text = "Buy Lifetime Key"
                    buyCopied = false
                    refreshBuyVisual()
                end
            end)
            statusLabel.TextColor3 = Color3.fromRGB(52, 211, 153)
            statusLabel.Text = "Store link copied (moondiety.com/shop)"
            Library:Notify({
                Title = "Moondiety Store",
                Content = "Store link copied (moondiety.com/shop). Instant automated delivery.",
                Duration = 4,
                Type = "Success",
            })
        end)

        bindTap(checkBtn, function()
            if isVerifying then return end
            local raw = textBox.Text or ""
            local trimmed = raw:match("^%s*(.-)%s*$")
            if not trimmed or #trimmed < 6 then
                statusLabel.TextColor3 = Color3.fromRGB(244, 63, 94)
                statusLabel.Text = "Please enter a valid license key."
                TweenService:Create(inputStroke, TweenInfo.new(0.15), {Color = Color3.fromRGB(244, 63, 94), Transparency = 0}):Play()
                task.delay(1, function()
                    if inputStroke and inputStroke.Parent then
                        TweenService:Create(inputStroke, TweenInfo.new(0.3), {Color = genv.uiline or Color3.fromRGB(48, 52, 68), Transparency = 0.35}):Play()
                    end
                end)
                shakeCard()
                return
            end

            if genv and typeof(genv._MoondietyValidateAndActivateKey) == "function" then
                isVerifying = true
                checkBtn.Text = "Verifying..."
                TweenService:Create(checkBtn, TweenInfo.new(0.2), {
                    BackgroundColor3 = Color3.fromRGB(210, 115, 35),
                }):Play()
                statusLabel.TextColor3 = Color3.fromRGB(230, 235, 245)
                statusLabel.Text = "Checking your license key..."

                genv._MoondietyValidateAndActivateKey(trimmed, function(success, msg)
                    isVerifying = false
                    if success then
                        local activeLib = (genv and type(genv.Moondiety) == "table" and genv.Moondiety) or self
                        if activeLib and type(activeLib.UnlockAll) == "function" then
                            pcall(activeLib.UnlockAll, activeLib)
                        end
                        if promptGui and promptGui.Parent then
                            checkBtn.Text = "Activated!"
                            refreshActivateVisual()
                            statusLabel.TextColor3 = Color3.fromRGB(52, 211, 153)
                            statusLabel.Text = "Key verified! All exclusive features unlocked."
                            Library:Notify({
                                Title = "Moondiety Premium",
                                Content = "Key activated! All features unlocked.",
                                Duration = 4,
                                Type = "Success",
                            })
                            task.delay(0.45, dismiss)
                        elseif activeLib and type(activeLib.Notify) == "function" then
                            activeLib:Notify({
                                Title = "Moondiety Premium",
                                Content = "Key activated! All features unlocked.",
                                Duration = 4,
                                Type = "Success",
                            })
                        end
                    else
                        checkBtn.Text = "Activate Key"
                        refreshActivateVisual()
                        statusLabel.TextColor3 = Color3.fromRGB(244, 63, 94)
                        statusLabel.Text = msg or "Invalid or expired license key."
                        TweenService:Create(inputStroke, TweenInfo.new(0.15), {Color = Color3.fromRGB(244, 63, 94), Transparency = 0}):Play()
                        task.delay(1.5, function()
                            if inputStroke and inputStroke.Parent then
                                TweenService:Create(inputStroke, TweenInfo.new(0.3), {Color = genv.uiline or Color3.fromRGB(48, 52, 68), Transparency = 0.35}):Play()
                            end
                        end)
                        shakeCard()
                    end
                end)
                return
            end

            local cacheFolder = "Moondiety/V2/Cache"
            local isFld = (typeof(isfolder) == "function" and isfolder) or isFolderFn
            local makeFld = (typeof(makefolder) == "function" and makefolder) or makeFolderFn
            local wrtF = (typeof(writefile) == "function" and writefile) or writeFileFn

            if isFld and not isFld(cacheFolder) and makeFld then
                pcall(makeFld, cacheFolder)
            end
            if wrtF then
                pcall(wrtF, cacheFolder .. "/key.txt", trimmed)
            end

            statusLabel.TextColor3 = Color3.fromRGB(245, 165, 35)
            statusLabel.Text = "Key saved. Re-run via Moondiety loader to authenticate."
            Library:Notify({
                Title = "Moondiety Premium",
                Content = "Key saved. Please execute via Moondiety loader to verify.",
                Duration = 4,
                Type = "Warning",
            })
            task.delay(1.5, dismiss)
        end)
    end

    local notifyCount = 0
    function Library:Notify(options)
        if genv.hide_notifications then return end
        options = options or {}
        local title = options.Title or "Notification"
        local text = options.Content or options.Text or "This is a notification"
        local rawTitle = title
        local rawText = text
        local needAsyncNotif = false
        if Library.MultiLanguageEnabled and Library.CurrentLanguage ~= "English" then
            title = Library:TranslateText(rawTitle, nil, true)
            text = Library:TranslateText(rawText, nil, true)
            if title == rawTitle or text == rawText then
                needAsyncNotif = true
            end
        end
        local duration = tonumber(options.Duration) or 4
        local nType = options.Type or "Info"

        local typeColors = {
            Success = SUCCESS_COLOR,
            Warning = WARNING_COLOR,
            Error = ERROR_COLOR,
            Info = genv.accent or INFO_COLOR,
        }
        local accent = typeColors[nType] or genv.accent or INFO_COLOR

        notifyCount += 1
        local NotifCard = new("Frame", {
            Name = "NotifCard",
            Size = UDim2.new(1, 0, 0, 0),
            Position = UDim2.new(1, 60, 0, 0),
            BackgroundColor3 = genv.uicontainer or Color3.fromRGB(19, 20, 24),
            BorderSizePixel = 0,
            BackgroundTransparency = 1,
            ClipsDescendants = true,
            LayoutOrder = notifyCount,
            ZIndex = 951,
        }, NotifLayout)
        corner(NotifCard, 16)
        stroke(NotifCard, genv.uiline or Color3.fromRGB(34, 35, 42), 1, 0.5)

        local accentBar = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 6, 0.5, 0),
            Size = UDim2.new(0, 4, 1, -16),
            BackgroundColor3 = accent,
            BorderSizePixel = 0,
            ZIndex = 952,
        }, NotifCard)
        corner(accentBar, 2)

        local NotifLogo = new("ImageLabel", {
            Name = "NotifLogo",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 15, 0.5, 0),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundTransparency = 1,
            Image = "rbxassetid://85678543701264",
            ImageTransparency = 1,
            ZIndex = 952,
        }, NotifCard)

        local TitleLabel = new("TextLabel", {
            Name = "Title",
            Position = UDim2.new(0, 48, 0, 11),
            Size = UDim2.new(1, -78, 0, 16),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.SemiBold),
            Text = title,
            TextColor3 = WHITE,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTransparency = 1,
            ZIndex = 952,
        }, NotifCard)

        local TextLabel = new("TextLabel", {
            Name = "Text",
            Position = UDim2.new(0, 48, 0, 30),
            Size = UDim2.new(1, -78, 0, 0),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Medium),
            Text = text,
            TextColor3 = Color3.fromRGB(170, 170, 170),
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true,
            TextTransparency = 1,
            ZIndex = 952,
        }, NotifCard)

        local CloseButton = new("TextButton", {
            Name = "CloseButton",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            Size = UDim2.new(0, 20, 0, 20),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            Text = "x",
            TextColor3 = Color3.fromRGB(170, 170, 170),
            TextSize = 13,
            TextTransparency = 1,
            ZIndex = 953,
        }, NotifCard)

        Library.activeNotifications = Library.activeNotifications or {}
        Library.activeNotifications[NotifCard] = {
            card = NotifCard,
            stroke = NotifCard:FindFirstChildOfClass("UIStroke"),
            accentBar = accentBar,
            nType = nType
        }
        local textBounds = TextService:GetTextSize(text, 12, Enum.Font.GothamMedium, Vector2.new(218, 9999))
        TextLabel.Size = UDim2.new(1, -78, 0, textBounds.Y)

        local targetHeight = math.max(58, 11 + 19 + textBounds.Y + 11)
        if needAsyncNotif then
            task.spawn(function()
                local trTitle = (title == rawTitle) and Library:TranslateText(rawTitle, nil, false) or title
                local trText = (text == rawText) and Library:TranslateText(rawText, nil, false) or text
                if TitleLabel and TitleLabel.Parent and trTitle and trTitle ~= "" then
                    TitleLabel.Text = trTitle
                end
                if TextLabel and TextLabel.Parent and trText and trText ~= "" then
                    TextLabel.Text = trText
                    local newBounds = TextService:GetTextSize(trText, 12, Enum.Font.GothamMedium, Vector2.new(218, 9999))
                    TextLabel.Size = UDim2.new(1, -78, 0, newBounds.Y)
                    if NotifCard and NotifCard.Parent then
                        NotifCard.Size = UDim2.new(1, 0, 0, math.max(58, 11 + 19 + newBounds.Y + 11))
                    end
                end
            end)
        end
        local slideIn = TweenService:Create(NotifCard, TweenInfo.new(0.5, Enum.EasingStyle.Circular, Enum.EasingDirection.Out), {
            Size = UDim2.new(1, 0, 0, targetHeight),
            Position = UDim2.new(0, 0, 0, 0),
            BackgroundTransparency = 0,
        })
        TweenService:Create(NotifLogo, TweenInfo.new(0.4), {ImageTransparency = 0}):Play()
        TweenService:Create(TitleLabel, TweenInfo.new(0.4), {TextTransparency = 0}):Play()
        TweenService:Create(TextLabel, TweenInfo.new(0.4), {TextTransparency = 0}):Play()
        TweenService:Create(CloseButton, TweenInfo.new(0.4), {TextTransparency = 0}):Play()
        slideIn:Play()

        local dismissed = false
        local function dismiss()
            if dismissed or not NotifCard.Parent then return end
            dismissed = true
            Library.activeNotifications[NotifCard] = nil
            local slideOut = TweenService:Create(NotifCard, TweenInfo.new(0.4, Enum.EasingStyle.Circular, Enum.EasingDirection.In), {
                Size = UDim2.new(1, 0, 0, 0),
                Position = UDim2.new(1, 60, 0, 0),
                BackgroundTransparency = 1,
            })
            TweenService:Create(NotifLogo, TweenInfo.new(0.3), {ImageTransparency = 1}):Play()
            TweenService:Create(TitleLabel, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
            TweenService:Create(TextLabel, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
            TweenService:Create(CloseButton, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
            slideOut:Play()
            slideOut.Completed:Wait()
            if NotifCard.Parent then
                NotifCard:Destroy()
            end
        end

        CloseButton.MouseButton1Click:Connect(dismiss)
        task.delay(duration, dismiss)
    end

    local tooltip = new("Frame", {
        Name = "Tooltip",
        Size = UDim2.new(0, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.XY,
        BackgroundColor3 = Color3.fromRGB(16, 17, 21),
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 900,
    }, screen)
    corner(tooltip, 6)
    stroke(tooltip, genv.uiline or Color3.fromRGB(45, 45, 55), 1, 0.3)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 6),
    }, tooltip)

    local tipLabel = new("TextLabel", {
        Size = UDim2.new(0, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.XY,
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextColor3 = WHITE,
        TextSize = 11,
        TextWrapped = true,
        ZIndex = 901,
    }, tooltip)
    new("UISizeConstraint", {MaxSize = Vector2.new(260, 220)}, tipLabel)

    local function attachTooltip(targetGui, tipText, titleText, descText, titleLbl, descLbl)
        if isMobileUser then return end
        local hasStatic = (tipText and tipText ~= "") or (descText and descText ~= "")
        if not hasStatic and not titleLbl and not descLbl then return end
        local hover = false
        targetGui.MouseEnter:Connect(function()
            if Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent then
                tooltip.Visible = false
                return
            end
            local resolvedTip = tipText
            if not resolvedTip or resolvedTip == "" then
                local tTxt = (titleLbl and titleLbl.Parent and titleLbl.Text ~= "" and titleLbl.Text) or titleText
                local dTxt = (descLbl and descLbl.Parent and descLbl.Text ~= "" and descLbl.Text) or descText
                if dTxt and dTxt ~= "" then
                    resolvedTip = (tTxt and tTxt ~= "") and (tTxt .. "\n" .. dTxt) or dTxt
                elseif (titleLbl and titleLbl.Parent and not titleLbl.TextFits) or (descLbl and descLbl.Parent and not descLbl.TextFits) then
                    resolvedTip = tTxt
                end
            end
            if not resolvedTip or resolvedTip == "" then return end
            hover = true
            task.delay(0.2, function()
                if not hover or not targetGui.Parent or isInfoModalOpen or (Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent) then return end
                tipLabel.Text = resolvedTip
                tooltip.Visible = true
                local mouse = UserInputService:GetMouseLocation()
                local view = screen.AbsoluteSize
                local px = math.clamp(mouse.X + 12, 10, view.X - tooltip.AbsoluteSize.X - 10)
                local py = math.clamp(mouse.Y + 12, 10, view.Y - tooltip.AbsoluteSize.Y - 10)
                tooltip.Position = UDim2.fromOffset(px, py)
            end)
        end)
        targetGui.MouseLeave:Connect(function()
            hover = false
            tooltip.Visible = false
        end)
    end

    if Library.HeaderUniversalBtn then
        attachTooltip(Library.HeaderUniversalBtn, "Load Universal Script")
    end

    local watermark = new("Frame", {
        Name = "Watermark",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -20, 0, 14),
        Size = UDim2.new(0, 0, 0, 28),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 24),
        BorderSizePixel = 0,
        Visible = Library.WatermarkEnabled,
        Active = true,
        ZIndex = 850,
    }, screen)
    pill(watermark)
    local wmStroke = stroke(watermark, genv.uiline or Color3.fromRGB(42, 45, 56), 1, 0.4)
    local wmScale = new("UIScale", {Scale = 1}, watermark)
    Library.WatermarkScale = wmScale
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 12),
        PaddingTop = UDim.new(0, 2),
        PaddingBottom = UDim.new(0, 2),
    }, watermark)

    local wmLayout = new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
    }, watermark)

    local wmAvatar = new("ImageLabel", {
        Name = "WMAvatar",
        LayoutOrder = 1,
        Size = UDim2.new(0, 18, 0, 18),
        BackgroundColor3 = Color3.fromRGB(24, 26, 32),
        BorderSizePixel = 0,
        Image = "rbxassetid://85678543701264",
        ZIndex = 851,
    }, watermark)
    pill(wmAvatar)
    task.spawn(function()
        local ok, url = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and url then wmAvatar.Image = url end
    end)

    local wmHubLabel = new("TextLabel", {
        Name = "WMHubLabel",
        LayoutOrder = 2,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Bold),
        TextColor3 = WHITE,
        TextSize = 11,
        Text = LocalPlayer.DisplayName,
        ZIndex = 851,
    }, watermark)

    local wmDiv1 = new("Frame", {
        Name = "WMDiv1",
        LayoutOrder = 3,
        Size = UDim2.new(0, 1, 0, 12),
        BackgroundColor3 = genv.uiline or Color3.fromRGB(42, 45, 56),
        BorderSizePixel = 0,
        ZIndex = 851,
    }, watermark)
    if isMobileUser then
        wmHubLabel.Visible = false
        wmDiv1.Visible = false
    end

    local wmPingFrame = new("Frame", {
        Name = "WMPingFrame",
        LayoutOrder = 4,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        ZIndex = 851,
    }, watermark)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 4),
    }, wmPingFrame)

    local wmPingIcon = new("ImageLabel", {
        Size = UDim2.new(0, 13, 0, 13),
        BackgroundTransparency = 1,
        Image = "rbxassetid://7743878148",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 852,
    }, wmPingFrame)

    local wmPingText = new("TextLabel", {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        RichText = true,
        Text = "<font color=\"#ffffff\"><b>0</b></font> <font color=\"#8e92a4\">ms</font>",
        ZIndex = 852,
    }, wmPingFrame)

    local wmDiv2 = new("Frame", {
        Name = "WMDiv2",
        LayoutOrder = 5,
        Size = UDim2.new(0, 1, 0, 12),
        BackgroundColor3 = genv.uiline or Color3.fromRGB(42, 45, 56),
        BorderSizePixel = 0,
        ZIndex = 851,
    }, watermark)

    local wmFpsFrame = new("Frame", {
        Name = "WMFpsFrame",
        LayoutOrder = 6,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        ZIndex = 851,
    }, watermark)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 4),
    }, wmFpsFrame)

    local wmFpsIcon = new("ImageLabel", {
        Size = UDim2.new(0, 13, 0, 13),
        BackgroundTransparency = 1,
        Image = "rbxassetid://110273524101447",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 852,
    }, wmFpsFrame)

    local wmFpsText = new("TextLabel", {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        RichText = true,
        Text = "<font color=\"#ffffff\"><b>60</b></font> <font color=\"#8e92a4\">fps</font>",
        ZIndex = 852,
    }, wmFpsFrame)

    local wmDiv3 = new("Frame", {
        Name = "WMDiv3",
        LayoutOrder = 7,
        Size = UDim2.new(0, 1, 0, 12),
        BackgroundColor3 = genv.uiline or Color3.fromRGB(42, 45, 56),
        BorderSizePixel = 0,
        ZIndex = 851,
    }, watermark)

    local wmPlrBtn = new("TextButton", {
        Name = "WMPlrBtn",
        LayoutOrder = 8,
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 851,
    }, watermark)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 4),
    }, wmPlrBtn)

    local wmPlrIcon = new("ImageLabel", {
        Size = UDim2.new(0, 13, 0, 13),
        BackgroundTransparency = 1,
        Image = "rbxassetid://115398113982385",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 852,
    }, wmPlrBtn)

    local wmPlrText = new("TextLabel", {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        RichText = true,
        Text = string.format("<font color=\"#ffffff\"><b>%d</b></font> <font color=\"#8e92a4\">players</font>", #Players:GetPlayers()),
        ZIndex = 852,
    }, wmPlrBtn)


    Library.WatermarkFrame = watermark

    local nearbyFrame = new("Frame", {
        Name = "NearbyPlayers",
        Position = UDim2.new(1, -234, 0, 50),
        Size = UDim2.new(0, 224, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 24),
        BorderSizePixel = 0,
        Visible = false,
        ClipsDescendants = true,
        Active = true,
        ZIndex = 890,
    }, screen)
    corner(nearbyFrame, 12)
    local nearbyStroke = stroke(nearbyFrame, genv.uiline or Color3.fromRGB(42, 45, 56), 1, 0.4)

    local nearbyHeader = new("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        ZIndex = 891,
    }, nearbyFrame)
    new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, nearbyHeader)

    local nearbyHeadIcon = new("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        Image = "rbxassetid://81589895647169",
        ImageColor3 = MUTED,
        ZIndex = 892,
    }, nearbyHeader)

    local nearbyHeadTitle = new("TextLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 20, 0.5, 0),
        Size = UDim2.new(1, -20, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextColor3 = Color3.fromRGB(190, 194, 205),
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Nearby players",
        ZIndex = 892,
    }, nearbyHeader)

    local nearbySep = new("Frame", {
        Position = UDim2.new(0, 0, 0, 28),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = genv.uiline or Color3.fromRGB(35, 38, 48),
        BorderSizePixel = 0,
        ZIndex = 891,
    }, nearbyFrame)

    local nearbyScroll = new("ScrollingFrame", {
        Position = UDim2.new(0, 0, 0, 30),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Color3.fromRGB(50, 54, 68),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 891,
    }, nearbyFrame)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 10),
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 8),
    }, nearbyScroll)
    new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
    }, nearbyScroll)

    local nearbyRows = {}
    local function updateNearbyPlayers()
        if not nearbyFrame.Visible then return end
        local myChar = LocalPlayer.Character
        local myHrp = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
        local playersList = {}
        for _, p in ipairs(Players:GetPlayers()) do
            local dist = 999999
            local pChar = p.Character
            local pHrp = pChar and (pChar:FindFirstChild("HumanoidRootPart") or pChar.PrimaryPart)
            if myHrp and pHrp then
                dist = math.floor((myHrp.Position - pHrp.Position).Magnitude)
            end
            table.insert(playersList, {
                player = p,
                isLocal = (p == LocalPlayer),
                dist = dist
            })
        end
        table.sort(playersList, function(a, b)
            if a.isLocal then return true end
            if b.isLocal then return false end
            return a.dist < b.dist
        end)

        for i = 1, math.max(#playersList, #nearbyRows) do
            local data = playersList[i]
            local item = nearbyRows[i]
            if data then
                if not item then
                    local row = new("Frame", {
                        Name = "Row_" .. i,
                        Size = UDim2.new(1, 0, 0, 24),
                        BackgroundTransparency = 1,
                        ZIndex = 892,
                    }, nearbyScroll)
                    local rowAvatar = new("ImageLabel", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, 0, 0.5, 0),
                        Size = UDim2.new(0, 20, 0, 20),
                        BackgroundColor3 = Color3.fromRGB(24, 26, 34),
                        BorderSizePixel = 0,
                        ZIndex = 893,
                    }, row)
                    pill(rowAvatar)
                    local rowName = new("TextLabel", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, 26, 0.5, 0),
                        Size = UDim2.new(1, -74, 1, 0),
                        BackgroundTransparency = 1,
                        FontFace = font(Enum.FontWeight.Medium),
                        TextColor3 = WHITE,
                        TextSize = 11,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 893,
                    }, row)
                    local rowDist = new("TextLabel", {
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.new(1, 0, 0.5, 0),
                        Size = UDim2.new(0, 48, 1, 0),
                        BackgroundTransparency = 1,
                        FontFace = font(Enum.FontWeight.Medium),
                        TextSize = 11,
                        TextXAlignment = Enum.TextXAlignment.Right,
                        ZIndex = 893,
                    }, row)
                    item = {
                        frame = row,
                        avatar = rowAvatar,
                        name = rowName,
                        dist = rowDist,
                        lastUserId = nil,
                    }
                    nearbyRows[i] = item
                end
                item.frame.Visible = true
                item.frame.LayoutOrder = i
                item.name.Text = data.player.DisplayName
                if data.isLocal then
                    item.dist.Text = "you"
                    item.dist.TextColor3 = genv.accent or Color3.fromRGB(168, 85, 247)
                else
                    item.dist.Text = (data.dist < 99990 and (data.dist .. "m") or "?m")
                    item.dist.TextColor3 = MUTED
                end
                if item.lastUserId ~= data.player.UserId then
                    item.lastUserId = data.player.UserId
                    task.spawn(function()
                        local ok, url = pcall(function()
                            return Players:GetUserThumbnailAsync(data.player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
                        end)
                        if ok and url and item.avatar then
                            item.avatar.Image = url
                        end
                    end)
                end
            elseif item then
                item.frame.Visible = false
            end
        end
    end

    local function toggleNearbyPopup()
        nearbyFrame.Visible = not nearbyFrame.Visible
        if nearbyFrame.Visible then
            local wx = watermark.AbsolutePosition.X
            local wy = watermark.AbsolutePosition.Y + watermark.AbsoluteSize.Y + 6
            local view = screen.AbsoluteSize
            if wx + 224 > view.X - 10 then
                wx = view.X - 224 - 10
            end
            if wx < 10 then wx = 10 end
            if wy + 200 > view.Y - 10 then
                wy = math.max(10, watermark.AbsolutePosition.Y - 210)
            end
            nearbyFrame.Position = UDim2.fromOffset(wx, wy)
            updateNearbyPlayers()
        end
    end

    wmPlrBtn.MouseEnter:Connect(function()
        wmPlrIcon.ImageColor3 = WHITE
    end)
    wmPlrBtn.MouseLeave:Connect(function()
        wmPlrIcon.ImageColor3 = Color3.fromRGB(150, 155, 170)
    end)
    wmPlrBtn.MouseButton1Click:Connect(toggleNearbyPopup)


    do
        local watermarkPositionFile = ROOT_FOLDER .. "/watermark_position.json"
        pcall(function()
            if isfile and isfile(watermarkPositionFile) and readfile then
                local savedPosition = HttpService:JSONDecode(readfile(watermarkPositionFile))
                if type(savedPosition) == "table" and tonumber(savedPosition.x) and tonumber(savedPosition.y) then
                    local view = screen.AbsoluteSize
                    local x = math.clamp(tonumber(savedPosition.x), watermark.AbsoluteSize.X + 10, view.X - 10)
                    local y = math.clamp(tonumber(savedPosition.y), 10, view.Y - watermark.AbsoluteSize.Y - 10)
                    watermark.Position = UDim2.fromOffset(x, y)
                end
            end
        end)

        local function saveWatermarkPosition()
            pcall(function()
                ensureFolder(ROOT_FOLDER)
                local pos = watermark.Position
                local view = screen.AbsoluteSize
                local data = {
                    x = pos.X.Scale * view.X + pos.X.Offset,
                    y = pos.Y.Scale * view.Y + pos.Y.Offset,
                }
                writefile(watermarkPositionFile, HttpService:JSONEncode(data))
            end)
        end

        local wmDragging = false
        local wmDragStart, wmStartPos, wmMoved
        watermark.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if wmPlrBtn and wmPlrBtn.Parent then
                    local pPos, pSize = wmPlrBtn.AbsolutePosition, wmPlrBtn.AbsoluteSize
                    if input.Position.X >= pPos.X and input.Position.X <= pPos.X + pSize.X and input.Position.Y >= pPos.Y and input.Position.Y <= pPos.Y + pSize.Y then
                        return
                    end
                end
                wmDragging = true
                wmMoved = false
                wmDragStart = input.Position
                wmStartPos = watermark.Position
                TweenService:Create(wmScale, TweenInfo.new(0.08), {Scale = 0.96}):Play()
            end
        end)
        watermark.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                TweenService:Create(wmScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
            end
        end)
        watermark.MouseEnter:Connect(function()
            TweenService:Create(watermark, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(26, 28, 36)}):Play()
            if wmStroke then
                TweenService:Create(wmStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0}):Play()
            end
        end)
        watermark.MouseLeave:Connect(function()
            TweenService:Create(watermark, TweenInfo.new(0.2), {BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 24)}):Play()
            if wmStroke then
                TweenService:Create(wmStroke, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(42, 45, 56), Transparency = 0.4}):Play()
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if not wmDragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local delta = input.Position - wmDragStart
                if math.abs(delta.X) > 4 or math.abs(delta.Y) > 4 then
                    wmMoved = true
                end
                local view = screen.AbsoluteSize
                local curX = wmStartPos.X.Scale * view.X + wmStartPos.X.Offset + delta.X
                local curY = wmStartPos.Y.Scale * view.Y + wmStartPos.Y.Offset + delta.Y
                local wmW = watermark.AbsoluteSize.X
                curX = math.clamp(curX, wmW + 10, view.X - 10)
                curY = math.clamp(curY, 10, view.Y - watermark.AbsoluteSize.Y - 10)
                watermark.Position = UDim2.fromOffset(curX, curY)
                if nearbyFrame.Visible then
                    local nX = math.clamp(curX - 224, 10, view.X - 234)
                    local nY = curY + watermark.AbsoluteSize.Y + 6
                    if nY + 200 > view.Y - 10 then
                        nY = math.max(10, curY - 210)
                    end
                    nearbyFrame.Position = UDim2.fromOffset(nX, nY)
                end
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if wmDragging and not wmMoved then
                    if openInfoModal then openInfoModal() end
                end
                if wmDragging and wmMoved then
                    saveWatermarkPosition()
                end
                wmDragging = false
            end
        end)
    end

    local keybindList = new("Frame", {
        Name = "KeybindList",
        Position = UDim2.new(1, -244, 0.45, -100),
        Size = UDim2.new(0, 224, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 24),
        BorderSizePixel = 0,
        Visible = Library.KeybindListEnabled,
        Active = true,
        ZIndex = 850,
    }, screen)
    corner(keybindList, 10)
    local kbStroke = stroke(keybindList, genv.uiline or Color3.fromRGB(42, 45, 56), 1, 0.4)
    local kbCountStroke, kbCountText, kbLine
    do
        local kbScale = new("UIScale", {Scale = 1}, keybindList)
        Library.KeybindListScale = kbScale
        local kbDragging = false
        local kbDragStart, kbStartPos

        keybindList.MouseEnter:Connect(function()
            local containerColor = genv.uicontainer or Color3.fromRGB(18, 19, 24)
            local accentColor = genv.accent or Color3.fromRGB(34, 197, 94)
            TweenService:Create(keybindList, TweenInfo.new(0.22), {BackgroundColor3 = containerColor:lerp(accentColor, 0.08)}):Play()
            if kbStroke then
                TweenService:Create(kbStroke, TweenInfo.new(0.22), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.15}):Play()
            end
        end)
        keybindList.MouseLeave:Connect(function()
            if not kbDragging then
                TweenService:Create(keybindList, TweenInfo.new(0.25), {BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 24)}):Play()
                if kbStroke then
                    TweenService:Create(kbStroke, TweenInfo.new(0.25), {Color = genv.uiline or Color3.fromRGB(42, 45, 56), Transparency = 0.4}):Play()
                end
            end
        end)

        local kbTop = new("Frame", {
            Size = UDim2.new(1, 0, 0, 28),
            BackgroundTransparency = 1,
            Active = true,
            ZIndex = 851,
        }, keybindList)

        local kbLogo = new("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 8, 0.5, 0),
            Size = UDim2.new(0, 15, 0, 15),
            BackgroundTransparency = 1,
            Image = "rbxassetid://85678543701264",
            ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            ZIndex = 852,
        }, kbTop)
        Library.KeybindHUDLogo = kbLogo

        local kbTitleLabel = new("TextLabel", {
            Position = UDim2.new(0, 28, 0, 0),
            Size = UDim2.new(1, -70, 1, 0),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            TextColor3 = WHITE,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = "Active Keybinds",
            ZIndex = 852,
        }, kbTop)

        local kbCountBadge = new("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.new(0, 24, 0, 16),
            BackgroundColor3 = Color3.fromRGB(24, 25, 32),
            BorderSizePixel = 0,
            ZIndex = 852,
        }, kbTop)
        pill(kbCountBadge)
        kbCountStroke = stroke(kbCountBadge, genv.accent or Color3.fromRGB(50, 52, 64), 1, 0.4)

        kbCountText = new("TextLabel", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            TextColor3 = genv.accent or WHITE,
            TextSize = 10,
            Text = "0",
            ZIndex = 853,
        }, kbCountBadge)

        kbLine = new("Frame", {
            Position = UDim2.new(0, 0, 1, -1),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = genv.uiline or Color3.fromRGB(32, 34, 42),
            BorderSizePixel = 0,
            ZIndex = 851,
        }, kbTop)

        kbTop.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                kbDragging = true
                kbDragStart = input.Position
                kbStartPos = keybindList.Position
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if not kbDragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                kbWasDragged = true
                local delta = input.Position - kbDragStart
                local view = screen.AbsoluteSize
                local curX = kbStartPos.X.Scale * view.X + kbStartPos.X.Offset + delta.X
                local curY = kbStartPos.Y.Scale * view.Y + kbStartPos.Y.Offset + delta.Y
                local minRightMargin = math.max(60, math.floor(210 * kbScale.Scale))
                curX = math.clamp(curX, 10, math.max(10, view.X - minRightMargin))
                curY = math.clamp(curY, 10, math.max(10, view.Y - 50))
                keybindList.Position = UDim2.fromOffset(curX, curY)
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                kbDragging = false
            end
        end)

        local kbHolder = new("Frame", {
            Position = UDim2.new(0, 0, 0, 30),
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            ZIndex = 851,
        }, keybindList)

        new("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 4),
        }, kbHolder)
        new("UIPadding", {
            PaddingLeft = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 10),
            PaddingBottom = UDim.new(0, 8),
        }, kbHolder)

        Library.KeybindListFrame = keybindList

    local keybindHudRows = {}
    local activeCaptureConn, activeCaptureCancel
    local function stopActiveCapture()
        Library.IsCapturingKeybind = false
        if activeCaptureConn then
            pcall(function() activeCaptureConn:Disconnect() end)
            activeCaptureConn = nil
        end
        if activeCaptureCancel then
            pcall(activeCaptureCancel)
            activeCaptureCancel = nil
        end
    end
local function updateKeybindHudStates()
    for _, item in pairs(keybindHudRows) do
        if item.switchTrack and item.switchTrack.Parent and item.switchKnob and item.switchKnob.Parent and item.getState then
            local isChecked = item.getState() == true
            if item.lastState ~= isChecked then
                item.lastState = isChecked
                local targetPos = isChecked and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
                local targetCol = isChecked and (genv.togglecoloron or genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.togglecoloroff or Color3.fromRGB(38, 40, 50))
                TweenService:Create(item.switchKnob, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = targetPos}):Play()
                TweenService:Create(item.switchTrack, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = targetCol}):Play()
                if item.rowStrk and item.rowStrk.Parent then
                    local strkCol = isChecked and (genv.accent or Color3.fromRGB(168, 85, 247)) or Color3.fromRGB(38, 40, 52)
                    TweenService:Create(item.rowStrk, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Color = strkCol}):Play()
                end
            end
        end
    end
end
    Library.UpdateKeybindHudStates = updateKeybindHudStates

    local function refreshKeybindList()
        stopActiveCapture()
        table.clear(keybindHudRows)
        for _, child in ipairs(kbHolder:GetChildren()) do
            if child:IsA("Frame") or child:IsA("TextButton") then child:Destroy() end
        end
        local count = 0
        local sortedKeybinds = {}
        local seenKeybinds = {}
        for _, kb in pairs(Library.Keybinds) do
            local kId = kb.flag or kb.name
            local shouldShow = (kb.pinned == true) or (kb.hasExplicitKey == true and kb.key and kb.key ~= "" and kb.key ~= "None")
            if shouldShow and not seenKeybinds[kId] then
                seenKeybinds[kId] = true
                table.insert(sortedKeybinds, kb)
            end
        end
        table.sort(sortedKeybinds, function(a, b)
            local aIsToggleUI = (a.flag == "toggleui") or (string.lower(tostring(a.name)):find("toggle ui") ~= nil) or (string.lower(tostring(a.name)):find("open / close menu") ~= nil)
            local bIsToggleUI = (b.flag == "toggleui") or (string.lower(tostring(b.name)):find("toggle ui") ~= nil) or (string.lower(tostring(b.name)):find("open / close menu") ~= nil)
            if aIsToggleUI ~= bIsToggleUI then
                return aIsToggleUI
            end
            return (a.order or 1000) < (b.order or 1000)
        end)
        for idx, kb in ipairs(sortedKeybinds) do
            count += 1
            local badgePressedAt = 0
            local row = new("TextButton", {
                LayoutOrder = idx,
                Size = UDim2.new(1, 0, 0, 26),
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.055),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 852,
            }, kbHolder)
                corner(row, 6)
                local rowStrk = stroke(row, Color3.fromRGB(38, 40, 52), 1, 0.4)
                new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 6)}, row)

                local rScale = new("UIScale", {Scale = 1}, row)
                row.MouseEnter:Connect(function()
                    TweenService:Create(row, TweenInfo.new(0.15), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.13)}):Play()
                    TweenService:Create(rScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.014}):Play()
                end)
                row.MouseLeave:Connect(function()
                    TweenService:Create(row, TweenInfo.new(0.2), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.055)}):Play()
                    TweenService:Create(rScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {Scale = 1}):Play()
                end)

                local nameLabel = new("TextLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 0, 0.5, 0),
                    Size = UDim2.new(1, -92, 1, 0),
                    BackgroundTransparency = 1,
                    FontFace = font(Enum.FontWeight.Medium),
                    TextColor3 = WHITE,
                    TextSize = 11,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = kb.name,
                    ZIndex = 853,
                }, row)

                local rightHolder = new("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, 0, 0.5, 0),
                    Size = UDim2.new(0, 88, 1, 0),
                    BackgroundTransparency = 1,
                    ZIndex = 853,
                }, row)

                new("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    HorizontalAlignment = Enum.HorizontalAlignment.Right,
                    VerticalAlignment = Enum.VerticalAlignment.Center,
                    Padding = UDim.new(0, 5),
                }, rightHolder)

                if kb.isButton then
                    local actBtn = new("TextButton", {
                        Size = UDim2.new(0, 34, 0, 16),
                        BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.14),
                        BorderSizePixel = 0,
                        AutoButtonColor = false,
                        Text = "",
                        ZIndex = 854,
                    }, rightHolder)
                    corner(actBtn, 4)
                    stroke(actBtn, genv.accent or Color3.fromRGB(60, 64, 80), 1, 0.4)

                    local actText = new("TextLabel", {
                        Size = UDim2.new(1, 0, 1, 0),
                        BackgroundTransparency = 1,
                        FontFace = font(Enum.FontWeight.Bold),
                        TextColor3 = genv.accent or WHITE,
                        TextSize = 9,
                        Text = "RUN",
                        ZIndex = 855,
                    }, actBtn)

                    local lastRun = 0
                    local function runAct()
                        if Library.IsCapturingKeybind or (tick() - badgePressedAt) < 0.35 then return end
                        if tick() - lastRun < 0.15 then return end
                        lastRun = tick()
                        TweenService:Create(rScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 0.95}):Play()
                        TweenService:Create(actBtn, TweenInfo.new(0.08), {BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
                        actText.TextColor3 = WHITE
                        if kb.toggle then kb.toggle() elseif kb.callback then kb.callback() end
                        task.delay(0.12, function()
                            if actBtn and actBtn.Parent then
                                TweenService:Create(actBtn, TweenInfo.new(0.15), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.14)}):Play()
                                actText.TextColor3 = genv.accent or WHITE
                                TweenService:Create(rScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
                            end
                        end)
                    end
                    actBtn.MouseButton1Click:Connect(runAct)
                    actBtn.TouchTap:Connect(runAct)
                    row.MouseButton1Click:Connect(runAct)
                    row.TouchTap:Connect(runAct)
                else
                    local state = kb.getState and kb.getState()
                    local switchTrack = new("Frame", {
                        Size = UDim2.new(0, 28, 0, 16),
                        BackgroundColor3 = (state == true) and (genv.togglecoloron or genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.togglecoloroff or Color3.fromRGB(38, 40, 50)),
                        BorderSizePixel = 0,
                        ZIndex = 854,
                    }, rightHolder)
                    pill(switchTrack)
                    stroke(switchTrack, genv.uiline or Color3.fromRGB(50, 53, 66), 1, 0.4)

                    local switchKnob = new("Frame", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = (state == true) and UDim2.new(1, -13, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
                        Size = UDim2.new(0, 11, 0, 11),
                        BackgroundColor3 = WHITE,
                        BorderSizePixel = 0,
                        ZIndex = 855,
                    }, switchTrack)
                    pill(switchKnob)

                    local initialChecked = false
                    if kb.getState then
                        local okInit, valInit = pcall(kb.getState)
                        if okInit and valInit == true then initialChecked = true end
                    end
                    keybindHudRows[kb.flag or kb.name] = {
                        switchTrack = switchTrack,
                        switchKnob = switchKnob,
                        rowStrk = rowStrk,
                        rScale = rScale,
                        getState = kb.getState,
                        lastState = initialChecked
                    }

                    local lastTog = 0
                    local function toggleRow()
                        if Library.IsCapturingKeybind or (tick() - badgePressedAt) < 0.35 then return end
                        if tick() - lastTog < 0.15 then return end
                        lastTog = tick()
                        TweenService:Create(row, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.18)}):Play()
                        task.delay(0.1, function()
                            if row and row.Parent then
                                TweenService:Create(row, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.055)}):Play()
                            end
                        end)
                        if kb.toggle then
                            kb.toggle()
                        elseif kb.callback then
                            kb.callback(not (kb.getState and kb.getState() or false))
                        end
                        updateKeybindHudStates()
                    end
                    row.MouseButton1Click:Connect(toggleRow)
                    row.TouchTap:Connect(toggleRow)
                end

                local isUnbound = (not kb.key or kb.key == "" or kb.key == "None")
                local badge = new("TextButton", {
                    Size = UDim2.new(0, 0, 0, 17),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.10),
                    BorderSizePixel = 0,
                    AutoButtonColor = false,
                    Text = "",
                    ZIndex = 856,
                }, rightHolder)
                corner(badge, 4)
                local badgeStroke = stroke(badge, genv.uiline or Color3.fromRGB(48, 52, 66), 1, 0.35)
                new("UIPadding", {PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5)}, badge)

                local badgeLabel = new("TextLabel", {
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundTransparency = 1,
                    FontFace = font(Enum.FontWeight.Bold),
                    TextColor3 = isUnbound and MUTED or (genv.accent or WHITE),
                    TextSize = 10,
                    Text = isUnbound and "Bind" or formatKeybindDisplay(kb.key),
                    ZIndex = 857,
                }, badge)

                local function applyBoundKey(newKey)
                    local strVal = tostring(newKey or "None")
                    Library.Flags[kb.flag] = strVal
                    local objRef = Library.Objects and Library.Objects[kb.flag]
                    if objRef and objRef.SetValue then
                        objRef:SetValue(strVal)
                    else
                        Library:UpdateKeybind(kb.flag, strVal)
                    end
                    Library.save_flags(kb.flag)
                end

                badge.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseButton2 or inp.UserInputType == Enum.UserInputType.Touch then
                        badgePressedAt = tick()
                    end
                end)

                bindTap(badge, function()
                    badgePressedAt = tick()
                    stopActiveCapture()
                    local prevText = badgeLabel.Text
                    local prevCol = badgeLabel.TextColor3
                    Library.IsCapturingKeybind = true
                    badgeLabel.Text = "..."
                    badgeLabel.TextColor3 = WHITE
                    if badgeStroke then badgeStroke.Color = genv.accent or WHITE end
                    activeCaptureCancel = function()
                        if badgeLabel and badgeLabel.Parent then
                            badgeLabel.Text = prevText
                            badgeLabel.TextColor3 = prevCol
                        end
                        if badgeStroke and badgeStroke.Parent then
                            badgeStroke.Color = genv.uiline or Color3.fromRGB(48, 52, 66)
                        end
                    end
                    task.defer(function()
                        if not badge or not badge.Parent then
                            stopActiveCapture()
                            return
                        end
                        activeCaptureConn = startKeybindCapture(function()
                            stopActiveCapture()
                        end, function(bound)
                            stopActiveCapture()
                            applyBoundKey(bound)
                        end)
                    end)
                end)

                badge.MouseButton2Click:Connect(function()
                    badgePressedAt = tick()
                    stopActiveCapture()
                    applyBoundKey("None")
                end)

                row.MouseEnter:Connect(function()
                    TweenService:Create(row, TweenInfo.new(0.15), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.13)}):Play()
                end)
                row.MouseLeave:Connect(function()
                    TweenService:Create(row, TweenInfo.new(0.2), {BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.055)}):Play()
                end)
            end
        kbCountText.Text = tostring(count)
        if count == 0 then
            local emptyRow = new("Frame", {
                Size = UDim2.new(1, 0, 0, 18),
                BackgroundTransparency = 1,
                ZIndex = 852,
            }, kbHolder)
            new("TextLabel", {
                Size = UDim2.new(1, 0, 1, 0),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Regular),
                TextColor3 = MUTED,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Pin features or set binds",
                ZIndex = 853,
            }, emptyRow)
        end
    end
    Library.UpdateKeybindList = refreshKeybindList
    refreshKeybindList()
    end

    local execName = "Unknown"
    local okExec, resExec = pcall(function()
        return (identifyexecutor and identifyexecutor()) or (getexecutorname and getexecutorname())
    end)
    if okExec and type(resExec) == "string" and #resExec > 0 then
        execName = resExec
    end

    local islandUserPfp, islandWifiIcon, islandMascot, bar1, bar2, bar3, bar4

    local island = new("Frame", {
        Name = "DynamicIsland",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 14),
        Size = UDim2.new(0, 204, 0, 32),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Visible = false,
        Active = true,
        ZIndex = 850,
    }, screen)
    local islandCorner = corner(island, 17)
    local islandStroke = stroke(island, Color3.fromRGB(36, 38, 48), 1, 0.45)

    island.MouseEnter:Connect(function()
        if islandStroke then
            TweenService:Create(islandStroke, TweenInfo.new(0.25), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.2}):Play()
        end
    end)
    island.MouseLeave:Connect(function()
        if islandStroke then
            TweenService:Create(islandStroke, TweenInfo.new(0.25), {Color = genv.uiline or Color3.fromRGB(36, 38, 48), Transparency = 0.25}):Play()
        end
    end)
    local islandScale = new("UIScale", {Scale = 1}, island)
    Library.IslandScale = islandScale
    Library.IslandFrame = island
    if Library.ApplyResponsiveScale then
        Library.ApplyResponsiveScale(false)
    end

    local islandCompact = new("Frame", {
        Name = "CompactView",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Visible = true,
        ZIndex = 851,
    }, island)
    new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, islandCompact)

      local islandDot = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 7, 0, 7),
        BackgroundColor3 = SUCCESS_COLOR,
        BorderSizePixel = 0,
        ZIndex = 852,
    }, islandCompact)
    pill(islandDot)

    local islandLogo = new("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 13, 0.5, 0),
        Size = UDim2.new(0, 16, 0, 16),
        BackgroundTransparency = 1,
        Image = "rbxassetid://85678543701264",
        ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
        ZIndex = 852,
    }, islandCompact)
    Library.IslandLogo = islandLogo

    local islandTitle = new("TextLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 35, 0.5, 0),
        Size = UDim2.new(0, 75, 0, 16),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Bold),
        TextColor3 = WHITE,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = mainName,
        ZIndex = 852,
    }, islandCompact)

    local islandVisualizer = new("Frame", {
        Name = "IslandVisualizer",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 20, 0, 16),
        BackgroundTransparency = 1,
        ZIndex = 852,
    }, islandCompact)

    local islandSignalIcon = new("ImageLabel", {
        Name = "SignalIcon",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        Image = "rbxassetid://7743878148",
        ImageColor3 = SUCCESS_COLOR,
        ZIndex = 853,
    }, islandVisualizer)

    local islandExpanded = new("Frame", {
        Name = "ExpandedView",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 851,
    }, island)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 14),
        PaddingRight = UDim.new(0, 14),
        PaddingTop = UDim.new(0, 12),
        PaddingBottom = UDim.new(0, 12),
    }, islandExpanded)

    local expHeader = new("Frame", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundTransparency = 1,
        ZIndex = 852,
    }, islandExpanded)

    local playerHead = new("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 36, 0, 36),
        BackgroundColor3 = Color3.fromRGB(28, 30, 38),
        BorderSizePixel = 0,
        ZIndex = 853,
    }, expHeader)
    corner(playerHead, 8)
    stroke(playerHead, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.4)
    task.spawn(function()
        local ok, url = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and url then playerHead.Image = url end
    end)

    local function getExecName()
        local ok, res = pcall(function()
            return (identifyexecutor and identifyexecutor()) or (getexecutorname and getexecutorname())
        end)
        if ok and type(res) == "string" and #res > 0 then
            return res
        end
        return execName or "Unknown"
    end

    local islandPlayerName = new("TextLabel", {
        Position = UDim2.new(0, 44, 0, 0),
        Size = UDim2.new(1, -78, 0, 15),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Bold),
        TextColor3 = WHITE,
        TextSize = 12,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = LocalPlayer.DisplayName,
        ZIndex = 853,
    }, expHeader)

    local islandUsername = new("TextLabel", {
        Position = UDim2.new(0, 44, 0, 15),
        Size = UDim2.new(1, -78, 0, 13),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextColor3 = MUTED,
        TextSize = 10,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "@" .. LocalPlayer.Name .. "  •  " .. getExecName(),
        ZIndex = 853,
    }, expHeader)

    local islandGameLabel = new("TextLabel", {
        Position = UDim2.new(0, 44, 0, 28),
        Size = UDim2.new(1, -125, 0, 13),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        TextSize = 10,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = detectedGameName,
        ZIndex = 853,
    }, expHeader)

    local islandSessionBadge = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0, 72, 0, 22),
        BackgroundColor3 = Color3.fromRGB(24, 26, 33),
        BorderSizePixel = 0,
        ZIndex = 853,
    }, expHeader)
    corner(islandSessionBadge, 6)
    stroke(islandSessionBadge, genv.uiline or Color3.fromRGB(38, 40, 50), 1, 0.3)

    local islandSession = new("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.SemiBold),
        TextColor3 = GRAY,
        TextSize = 10,
        Text = "0m 0s",
        ZIndex = 854,
    }, islandSessionBadge)

    local expSep = new("Frame", {
        Position = UDim2.new(0, 0, 0, 50),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = genv.uiline or Color3.fromRGB(35, 38, 48),
        BorderSizePixel = 0,
        ZIndex = 852,
    }, islandExpanded)

    local expMetrics = new("Frame", {
        Position = UDim2.new(0, 0, 0, 58),
        Size = UDim2.new(1, 0, 0, 68),
        BackgroundTransparency = 1,
        ZIndex = 852,
    }, islandExpanded)

    local fpsTile = new("Frame", {
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(0.485, 0, 0, 30),
        BackgroundColor3 = Color3.fromRGB(22, 24, 30),
        BorderSizePixel = 0,
        ZIndex = 853,
    }, expMetrics)
    corner(fpsTile, 7)
    stroke(fpsTile, genv.uiline or Color3.fromRGB(35, 37, 46), 1, 0.3)
    new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, fpsTile)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6),
    }, fpsTile)

    local fpsTileIcon = new("ImageLabel", {
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        Image = "rbxassetid://110273524101447",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 854,
    }, fpsTile)

    local islandFpsVal = new("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        RichText = true,
        Text = "<font color=\"#8e92a4\">FPS</font>  <font color=\"#ffffff\"><b>60</b></font>",
        ZIndex = 854,
    }, fpsTile)

    local pingTile = new("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0.485, 0, 0, 30),
        BackgroundColor3 = Color3.fromRGB(22, 24, 30),
        BorderSizePixel = 0,
        ZIndex = 853,
    }, expMetrics)
    corner(pingTile, 7)
    stroke(pingTile, genv.uiline or Color3.fromRGB(35, 37, 46), 1, 0.3)
    new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, pingTile)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6),
    }, pingTile)

    local pingTileIcon = new("ImageLabel", {
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        Image = "rbxassetid://7743878148",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 854,
    }, pingTile)

    local islandPingVal = new("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        RichText = true,
        Text = "<font color=\"#8e92a4\">Ping</font>  <font color=\"#ffffff\"><b>0</b><font color=\"#8e92a4\"> ms</font></font>",
        ZIndex = 854,
    }, pingTile)

    local plrTile = new("Frame", {
        Position = UDim2.new(0, 0, 0, 38),
        Size = UDim2.new(0.485, 0, 0, 30),
        BackgroundColor3 = Color3.fromRGB(22, 24, 30),
        BorderSizePixel = 0,
        ZIndex = 853,
    }, expMetrics)
    corner(plrTile, 7)
    stroke(plrTile, genv.uiline or Color3.fromRGB(35, 37, 46), 1, 0.3)
    new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, plrTile)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6),
    }, plrTile)

    local plrTileIcon = new("ImageLabel", {
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        Image = "rbxassetid://115398113982385",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 854,
    }, plrTile)

    local islandPlrVal = new("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        RichText = true,
        Text = "<font color=\"#8e92a4\">Players</font>  <font color=\"#ffffff\"><b>1</b></font>",
        ZIndex = 854,
    }, plrTile)

    local actTile = new("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 38),
        Size = UDim2.new(0.485, 0, 0, 30),
        BackgroundColor3 = Color3.fromRGB(22, 24, 30),
        BorderSizePixel = 0,
        ZIndex = 853,
    }, expMetrics)
    corner(actTile, 7)
    stroke(actTile, genv.uiline or Color3.fromRGB(35, 37, 46), 1, 0.3)
    new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, actTile)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 6),
    }, actTile)

    local actTileIcon = new("ImageLabel", {
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        Image = "rbxassetid://10723404337",
        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        ZIndex = 854,
    }, actTile)

    local islandActiveVal = new("TextLabel", {
        Size = UDim2.new(1, -22, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Medium),
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        RichText = true,
        Text = "<font color=\"#8e92a4\">Online users</font>  <font color=\"#ffffff\"><b>0</b></font>",
        ZIndex = 854,
    }, actTile)

    table.insert(gameNameListeners, function(name)
        if islandGameLabel and islandGameLabel.Parent then
            islandGameLabel.Text = name
        end
    end)

    local moreAboutHovered = false
    local moreAboutBtn = new("TextButton", {
        Name = "MoreAboutMoondietyButton",
        Position = UDim2.new(0, 0, 0, 140),
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(18, 19, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.12),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 853,
    }, islandExpanded)
    corner(moreAboutBtn, 10)
    local moreAboutStroke = stroke(moreAboutBtn, genv.uiline or Color3.fromRGB(44, 48, 64), 1, 0.35)
    local moreAboutLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(1, -20, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Bold),
        TextColor3 = WHITE,
        TextSize = 11,
        Text = "More about Moondiety",
        ZIndex = 854,
    }, moreAboutBtn)
    moreAboutBtn.MouseEnter:Connect(function()
        moreAboutHovered = true
        local containerColor = genv.uicontainer or Color3.fromRGB(18, 19, 24)
        local accentColor = genv.accent or Color3.fromRGB(34, 197, 94)
        TweenService:Create(moreAboutBtn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = containerColor:lerp(accentColor, 0.20)}):Play()
        if moreAboutStroke then TweenService:Create(moreAboutStroke, TweenInfo.new(0.18), {Color = accentColor, Transparency = 0.12}):Play() end
    end)
    moreAboutBtn.MouseLeave:Connect(function()
        moreAboutHovered = false
        local containerColor = genv.uicontainer or Color3.fromRGB(18, 19, 24)
        local accentColor = genv.accent or Color3.fromRGB(34, 197, 94)
        TweenService:Create(moreAboutBtn, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = containerColor:lerp(accentColor, 0.12)}):Play()
        if moreAboutStroke then TweenService:Create(moreAboutStroke, TweenInfo.new(0.22), {Color = genv.uiline or containerColor:lerp(accentColor, 0.24), Transparency = 0.35}):Play() end
    end)

    local restoreBtn = new("TextButton", {
        Position = UDim2.new(0, 0, 0, 178),
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(19, 20, 24)):lerp(genv.accent or Color3.fromRGB(34, 197, 94), 0.12),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 853,
    }, islandExpanded)
    corner(restoreBtn, 10)
    local restStrk = stroke(restoreBtn, genv.uiline or Color3.fromRGB(44, 48, 64), 1, 0.35)

    local restIcon = new("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, -48, 0.5, 0),
        Size = UDim2.new(0, 13, 0, 13),
        BackgroundTransparency = 1,
        Image = "rbxassetid://92473583511724",
        ImageColor3 = WHITE,
        ZIndex = 854,
    }, restoreBtn)

    local restLabel = new("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 8, 0.5, 0),
        Size = UDim2.new(0, 96, 1, 0),
        BackgroundTransparency = 1,
        FontFace = font(Enum.FontWeight.Bold),
        TextColor3 = WHITE,
        TextSize = 11,
        Text = "Restore Window",
        ZIndex = 854,
    }, restoreBtn)

    restoreBtn.MouseEnter:Connect(function()
        Library.IslandRestoreHovered = true
        local containerColor = genv.uicontainer or Color3.fromRGB(19, 20, 24)
        local accentColor = genv.accent or Color3.fromRGB(34, 197, 94)
        local base = containerColor:lerp(accentColor, 0.12)
        Library.IslandRestoreBaseColor = base
        TweenService:Create(restoreBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = base:lerp(accentColor, 0.10)}):Play()
        TweenService:Create(restLabel, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {TextColor3 = WHITE}):Play()
        if restStrk then TweenService:Create(restStrk, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.18}):Play() end
    end)
    restoreBtn.MouseLeave:Connect(function()
        Library.IslandRestoreHovered = false
        local containerColor = genv.uicontainer or Color3.fromRGB(19, 20, 24)
        local accentColor = genv.accent or Color3.fromRGB(34, 197, 94)
        local base = containerColor:lerp(accentColor, 0.12)
        Library.IslandRestoreBaseColor = base
        TweenService:Create(restoreBtn, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = base}):Play()
        if restStrk then TweenService:Create(restStrk, TweenInfo.new(0.22), {Color = genv.uiline or Color3.fromRGB(44, 48, 64), Transparency = 0.35}):Play() end
        TweenService:Create(restLabel, TweenInfo.new(0.2), {TextColor3 = WHITE}):Play()
    end)
    local setIslandExpanded
    do
        local islandExpandedState = false
        local islandCompactPosition = island.Position
        Library.IslandCompactPosition = islandCompactPosition
        Library.SetIslandCompactPosition = function(position)
            islandCompactPosition = position
            Library.IslandCompactPosition = position
            island.Position = position
        end
        local islandCompactAnchor = island.AnchorPoint
        local islandExpandedUpward = false
        local islandHoverTransition = false
        local islandDragging = false
        local islandMoved = false
        local islandDragStart, islandStartPos
        local islandSizeTween
        local islandPositionTween
        local islandCornerTween
        local islandHoverCheckToken = 0

        setIslandExpanded = function(state)
            if islandExpandedState == state or islandHoverTransition then return end

            islandHoverTransition = true
            islandExpandedState = state

            local compactHeight = 32
            local expandedHeight = 232
            local heightDifference = expandedHeight - compactHeight
            local targetSize = state
                and UDim2.new(0, 320, 0, expandedHeight)
                or UDim2.new(0, 204, 0, compactHeight)
            local targetRadius = state and 22 or 17
            local tweenInfo = TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            if state then
                islandCompactAnchor = island.AnchorPoint

                local viewHeight = screen.AbsoluteSize.Y
                local compactTop = islandCompactPosition.Y.Scale * viewHeight + islandCompactPosition.Y.Offset

                islandExpandedUpward = compactTop > viewHeight - expandedHeight - 6

                island.AnchorPoint = islandCompactAnchor
            end

            local targetPosition
            if state and islandExpandedUpward then
                targetPosition = UDim2.new(
                    islandCompactPosition.X.Scale,
                    islandCompactPosition.X.Offset,
                    islandCompactPosition.Y.Scale,
                    islandCompactPosition.Y.Offset - heightDifference
                )
            elseif not state then
                targetPosition = islandCompactPosition
            else
                targetPosition = islandCompactPosition
            end

            local alpha = state and 1 or 0

            TweenService:Create(islandTitle, TweenInfo.new(0.18), {
                TextTransparency = alpha
            }):Play()

            TweenService:Create(islandLogo, TweenInfo.new(0.18), {
                ImageTransparency = alpha
            }):Play()

            TweenService:Create(islandDot, TweenInfo.new(0.18), {
                BackgroundTransparency = alpha
            }):Play()

            if islandSignalIcon then
                TweenService:Create(islandSignalIcon, TweenInfo.new(0.18), {
                    ImageTransparency = alpha
                }):Play()
            end

            if state then
                islandExpanded.Visible = true
                islandCompact.Visible = true

                if islandUsername and islandUsername.Parent then
                    islandUsername.Text = "@" .. LocalPlayer.Name .. "  •  " .. getExecName()
                end
            else
                islandCompact.Visible = true
                islandExpanded.Visible = false
            end

            if islandSizeTween then islandSizeTween:Cancel() end
            if islandPositionTween then islandPositionTween:Cancel() end
            if islandCornerTween then islandCornerTween:Cancel() end

            if islandCorner then
                islandCornerTween = TweenService:Create(islandCorner, tweenInfo, {
                    CornerRadius = UDim.new(0, targetRadius)
                })
                islandCornerTween:Play()
            end

            islandSizeTween = TweenService:Create(island, tweenInfo, {
                Size = targetSize
            })
            islandPositionTween = TweenService:Create(island, tweenInfo, {
                Position = targetPosition
            })

            islandSizeTween:Play()
            islandPositionTween:Play()

            local completedState = state
            islandSizeTween.Completed:Once(function(playbackState)
                if playbackState ~= Enum.PlaybackState.Completed then return end
                if islandExpandedState ~= completedState then return end

                if completedState then
                    islandCompact.Visible = false
                else
                    island.AnchorPoint = islandCompactAnchor
                    islandExpandedUpward = false
                end

                islandHoverTransition = false
            end)
        end

        Library.SetIslandExpanded = setIslandExpanded

        island.MouseEnter:Connect(function()
            if islandDragging then return end
            islandHoverCheckToken += 1
            if Library.IslandStyle == "Expand on Hover" or Library.IslandStyle == "Show on Hover" then
                setIslandExpanded(true)
            end
        end)

        island.MouseLeave:Connect(function()
            if Library.IslandStyle ~= "Expand on Hover" and Library.IslandStyle ~= "Show on Hover" then
                return
            end
            if not islandExpandedState or islandDragging then return end

            islandHoverCheckToken += 1
            local checkToken = islandHoverCheckToken

            task.spawn(function()
                while islandHoverTransition do
                    task.wait(0.03)
                    if checkToken ~= islandHoverCheckToken then return end
                end

                task.wait(0.18)

                if checkToken ~= islandHoverCheckToken then return end
                if not islandExpandedState or islandDragging or islandHoverTransition then return end

                local mousePosition = UserInputService:GetMouseLocation()
                local islandPosition = island.AbsolutePosition
                local islandSize = island.AbsoluteSize
                local padding = 14

                local insideIsland =
                    mousePosition.X >= islandPosition.X - padding
                    and mousePosition.X <= islandPosition.X + islandSize.X + padding
                    and mousePosition.Y >= islandPosition.Y - padding
                    and mousePosition.Y <= islandPosition.Y + islandSize.Y + padding

                if not insideIsland then
                    setIslandExpanded(false)
                end
            end)
        end)

        island.InputBegan:Connect(function(input)
            if not Library.IslandDraggable then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                islandDragging = true
                islandMoved = false
                islandDragStart = input.Position
                islandStartPos = island.Position
                if not islandExpandedState then
                    islandCompactAnchor = island.AnchorPoint
                end
                TweenService:Create(islandScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {Scale = 0.96}):Play()
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if not islandDragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local delta = input.Position - islandDragStart
                if delta.Magnitude > 4 then islandMoved = true end

                local view = screen.AbsoluteSize
                local currentWidth = islandExpandedState and 320 or 204
                local compactHeight = 32
                local expandedHeight = 232
                local heightDifference = expandedHeight - compactHeight
                local halfWidth = currentWidth / 2

                local curX = islandStartPos.X.Scale * view.X + islandStartPos.X.Offset + delta.X
                local visualY = islandStartPos.Y.Scale * view.Y + islandStartPos.Y.Offset + delta.Y
                local compactY = visualY + ((islandExpandedState and islandExpandedUpward) and heightDifference or 0)

                local maxX = math.max(halfWidth + 6, view.X - halfWidth - 6)
                local bottomMargin = (islandExpandedState and not islandExpandedUpward) and expandedHeight or compactHeight
                local maxY = math.max(6, view.Y - bottomMargin)
                curX = math.clamp(curX, halfWidth + 6, maxX)
                compactY = math.clamp(compactY, 6, maxY)

                islandCompactPosition = UDim2.fromOffset(curX, compactY)
                Library.IslandCompactPosition = islandCompactPosition
                island.AnchorPoint = islandCompactAnchor

                if islandExpandedState then
                    local expandedVisualY = compactY - (islandExpandedUpward and heightDifference or 0)
                    island.Position = UDim2.fromOffset(curX, expandedVisualY)
                else
                    island.Position = islandCompactPosition
                end
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if islandDragging then
                    islandDragging = false
                    if islandMoved then
                        Library.IslandCompactPosition = islandCompactPosition
                        Library:save_flags("__island_position")
                    end
                    TweenService:Create(islandScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), {Scale = 1}):Play()
                    if not islandMoved then
                        if Library.IslandStyle == "Click to Expand" or ((Library.IslandStyle == "Expand on Hover" or Library.IslandStyle == "Show on Hover") and input.UserInputType == Enum.UserInputType.Touch) then
                            setIslandExpanded(not islandExpandedState)
                        elseif Library.IslandStyle == "Compact Pill" then
                            if Library.setHidden then Library.setHidden(false) end
                        end
                    end
                elseif islandExpandedState and (Library.IslandStyle == "Click to Expand" or ((Library.IslandStyle == "Expand on Hover" or Library.IslandStyle == "Show on Hover") and input.UserInputType == Enum.UserInputType.Touch)) then
                    local pos = input.Position
                    local aPos = island.AbsolutePosition
                    local aSize = island.AbsoluteSize
                    if pos.X < aPos.X or pos.X > aPos.X + aSize.X or pos.Y < aPos.Y or pos.Y > aPos.Y + aSize.Y then
                        setIslandExpanded(false)
                    end
                end
            end
        end)
    end

    local ToggleBtn = new("TextButton", {
        Name = "ToggleBar",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 16, 0.5, 0),
        Size = UDim2.new(0, 40, 0, 40),
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 25),
        BackgroundTransparency = Library.HudButtonTransparency or 0,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Visible = false,
        ZIndex = 800,
    }, screen)
    local toggleCorner = corner(ToggleBtn, 10)
    local toggleStroke = stroke(ToggleBtn, genv.accent or Color3.fromRGB(168, 85, 247), 1.2, 0.3)
    Library.ToggleBarBtn = ToggleBtn
    Library.ToggleBarCorner = toggleCorner
    Library.ToggleBarStroke = toggleStroke

    local toggleDot = new("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -5, 0, 5),
        Size = UDim2.new(0, 4, 0, 4),
        BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
        BorderSizePixel = 0,
        ZIndex = 802,
    }, ToggleBtn)
    pill(toggleDot)
    Library.ToggleBarDot = toggleDot
    TweenService:Create(toggleDot, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
        BackgroundTransparency = 0.55,
    }):Play()

    local toggleIcon = new("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 22, 0, 22),
        BackgroundTransparency = 1,
        Image = "rbxassetid://85678543701264",
        ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
        ZIndex = 801,
    }, ToggleBtn)
    Library.ToggleBarIcon = toggleIcon
    Library:UpdateToggleBarCustomization()

    do
        local toggleScale = new("UIScale", {Scale = 1}, ToggleBtn)

        local isIconWobbling = false
        local function wobbleToggleIcon()
            if isIconWobbling then return end
            isIconWobbling = true
            task.spawn(function()
                local w1 = TweenService:Create(toggleIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 14})
                w1:Play()
                w1.Completed:Wait()
                local w2 = TweenService:Create(toggleIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = -12})
                w2:Play()
                w2.Completed:Wait()
                local w3 = TweenService:Create(toggleIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 8})
                w3:Play()
                w3.Completed:Wait()
                local w4 = TweenService:Create(toggleIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 0})
                w4:Play()
                w4.Completed:Wait()
                isIconWobbling = false
            end)
        end

        ToggleBtn.MouseEnter:Connect(function()
            TweenService:Create(toggleScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.12}):Play()
            TweenService:Create(ToggleBtn, TweenInfo.new(0.2), {
                BackgroundColor3 = Color3.fromRGB(26, 28, 38),
                BackgroundTransparency = math.clamp((Library.HudButtonTransparency or 0) * 0.8, 0, 1)
            }):Play()
            if toggleStroke then
                TweenService:Create(toggleStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0}):Play()
            end
            wobbleToggleIcon()
        end)
        local toggleDragging = false
        local toggleDragStart, toggleStartPos, toggleMoved
        ToggleBtn.MouseLeave:Connect(function()
            if not toggleDragging then
                TweenService:Create(toggleScale, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {Scale = 1}):Play()
                TweenService:Create(ToggleBtn, TweenInfo.new(0.25), {
                    BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 25),
                    BackgroundTransparency = Library.HudButtonTransparency or 0
                }):Play()
                if toggleStroke then
                    local alpha = (Library.HudGlowEnabled ~= false) and math.clamp(0.4 * (1 - (Library.HudGlowIntensity or 1) * 0.7), 0, 0.8) or 0.7
                    TweenService:Create(toggleStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = alpha}):Play()
                end
            end
        end)

        ToggleBtn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                toggleDragging = true
                toggleMoved = false
                toggleDragStart = input.Position
                toggleStartPos = ToggleBtn.Position
                TweenService:Create(toggleScale, TweenInfo.new(0.12), {Scale = 0.88}):Play()
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if not toggleDragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local delta = input.Position - toggleDragStart
                if delta.Magnitude > 4 then toggleMoved = true end
                local view = screen.AbsoluteSize
                local curX = toggleStartPos.X.Scale * view.X + toggleStartPos.X.Offset + delta.X
                local curY = toggleStartPos.Y.Scale * view.Y + toggleStartPos.Y.Offset + delta.Y
                local btnW = ToggleBtn.AbsoluteSize.X > 0 and ToggleBtn.AbsoluteSize.X or 48
                local btnH = ToggleBtn.AbsoluteSize.Y > 0 and ToggleBtn.AbsoluteSize.Y or 48
                local halfH = btnH * 0.5
                curX = math.clamp(curX, 0, math.max(0, view.X - btnW))
                curY = math.clamp(curY, halfH, math.max(halfH, view.Y - halfH))
                ToggleBtn.Position = UDim2.fromOffset(curX, curY)
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if toggleDragging then
                    toggleDragging = false
                    TweenService:Create(toggleScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), {Scale = 1}):Play()
                    if not toggleMoved then
                        wobbleToggleIcon()
                        Library:visible()
                    end
                end
            end
        end)
    end

    local NotchBar = new("TextButton", {
        Name = "NotchBar",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        Size = UDim2.new(0, 134, 0, 28),
        BackgroundColor3 = genv.uicontainer or Color3.fromRGB(20, 22, 28),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        Visible = false,
        ZIndex = 850,
    }, screen)
    corner(NotchBar, 10)
    local notchStroke = stroke(NotchBar, genv.accent or Color3.fromRGB(55, 58, 70), 1, 0.4)
    Library.NotchBarBtn = NotchBar

    local notchDot
    do
        local notchDragging = false
        local notchDragStart, notchStartPos, notchMoved
        NotchBar.MouseEnter:Connect(function()
            TweenService:Create(NotchBar, TweenInfo.new(0.25, Enum.EasingStyle.Back), {Size = UDim2.new(0, 142, 0, 32)}):Play()
            if notchStroke then
                TweenService:Create(notchStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0}):Play()
            end
        end)
        NotchBar.MouseLeave:Connect(function()
            if not notchDragging then
                TweenService:Create(NotchBar, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {Size = UDim2.new(0, 134, 0, 28)}):Play()
                if notchStroke then
                    TweenService:Create(notchStroke, TweenInfo.new(0.2), {Color = genv.accent or Color3.fromRGB(55, 58, 70), Transparency = 0.4}):Play()
                end
            end
        end)

        local notchLogo = new("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 8, 0.5, 0),
            Size = UDim2.new(0, 16, 0, 16),
            BackgroundTransparency = 1,
            Image = "rbxassetid://85678543701264",
            ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
            ZIndex = 851,
        }, NotchBar)
        Library.NotchBarIcon = notchLogo

        new("TextLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 28, 0.5, 0),
            Size = UDim2.new(1, -44, 1, 0),
            BackgroundTransparency = 1,
            FontFace = font(Enum.FontWeight.Bold),
            TextColor3 = WHITE,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = mainName,
            ZIndex = 851,
        }, NotchBar)

        notchDot = new("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -8, 0.5, 0),
            Size = UDim2.new(0, 6, 0, 6),
            BackgroundColor3 = genv.accent or SUCCESS_COLOR,
            BorderSizePixel = 0,
            ZIndex = 851,
        }, NotchBar)
        pill(notchDot)

        NotchBar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                notchDragging = true
                notchMoved = false
                notchDragStart = input.Position
                notchStartPos = NotchBar.Position
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if not notchDragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                local delta = input.Position - notchDragStart
                if delta.Magnitude > 4 then notchMoved = true end
                local view = screen.AbsoluteSize
                local curX = notchStartPos.X.Scale * view.X + notchStartPos.X.Offset + delta.X
                curX = math.clamp(curX, 70, view.X - 70)
                NotchBar.Position = UDim2.new(0, curX, 0, 0)
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if notchDragging then
                    notchDragging = false
                    if not notchMoved then
                        Library:visible()
                    end
                end
            end
        end)
    end

    local function updateToggleVisibility()
        local isMobileUser = (Library.IsMobile ~= nil) and Library.IsMobile or IsMobile
        local enabled = Library.ToggleBarEnabled and (Library.ToggleBarStyle ~= "Disabled")
        local platformMatch = false
        if Library.ToggleBarPlatform == "Both" then
            platformMatch = true
        elseif Library.ToggleBarPlatform == "Mobile Only" or Library.ToggleBarPlatform == "Mobile" then
            platformMatch = isMobileUser
        elseif Library.ToggleBarPlatform == "PC Only" then
            platformMatch = not isMobileUser
        end
        local active = enabled and platformMatch
        if ToggleBtn then
            ToggleBtn.Visible = active and (Library.ToggleBarStyle == "Floating Button")
        end
        if NotchBar then
            NotchBar.Visible = active and (Library.ToggleBarStyle == "Top Notch")
        end
    end
    Library.UpdateToggleBarVisibility = updateToggleVisibility
    updateToggleVisibility()
    task.defer(function()
        if Library.UpdateHUDThemes then pcall(Library.UpdateHUDThemes) end
    end)

    local tabs

    local modalData = {
        actionButtons = {},
        linkRows = {},
        metricTiles = {},
        cardGradients = {},
        telemetryPills = {},
        accentStripes = {},
        gameRows = {}
    }
    local function updateHUDThemes()
        local cContainer = genv.uicontainer or Color3.fromRGB(19, 20, 24)
        local cLine = genv.uiline or Color3.fromRGB(34, 35, 42)
        local cAccent = genv.accent or Color3.fromRGB(59, 130, 246)
        local cShadow = genv.shadowcolor or Color3.fromRGB(0, 0, 0)

        if Library.ActivePromptThemeUpdater then
            pcall(Library.ActivePromptThemeUpdater)
        end
        if Library.CreatorThemeUpdater then
            pcall(Library.CreatorThemeUpdater)
        end
        if Library.UpdateKeybindList then
            pcall(Library.UpdateKeybindList)
        end

        for _, tabObject in ipairs(tabs:GetChildren()) do
            if tabObject.Name == "Tab" and tabObject:GetAttribute("MoondietyPremiumTab") == true then
                local tabStroke = tabObject:FindFirstChildOfClass("UIStroke")
                if tabStroke then
                    tabStroke.Color = cAccent
                    tabStroke.Transparency = 0.08
                    tabStroke.Thickness = 1.35
                end
                local tabTitle = tabObject:FindFirstChild("TextLabel")
                if tabTitle then tabTitle.TextColor3 = WHITE end
            end
        end

        if headerTierTag then
            local isDev = (Library.IsDeveloper == true)
            local isCre = (Library.IsCreator == true)
            local prem = (Library.IsPremium == true) or isCre or isDev
            local showUpgrade = (not prem) and headerTierHovered
            local goldCol = Color3.fromRGB(251, 191, 36)
            local goldDeep = Color3.fromRGB(245, 158, 11)
            local developerCol = cAccent
            local tierBaseColor = isDev and cContainer:lerp(developerCol, 0.34)
                or (isCre and cContainer:lerp(goldDeep, 0.34)
                or (prem and cAccent:lerp(cContainer, 0.42) or (showUpgrade and cAccent:lerp(cContainer, 0.28) or cContainer:lerp(cAccent, 0.18))))
            local targetTierText = isDev and "DEVELOPER" or (isCre and "CREATOR" or (prem and "PREMIUM" or (showUpgrade and "UPGRADE" or "FREE")))
            layoutTierContent(targetTierText, true)

            TweenService:Create(headerTierTag, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                BackgroundColor3 = tierBaseColor
            }):Play()
            if headerTierStroke then
                headerTierStroke.Color = isDev and developerCol or (isCre and goldCol or cAccent:lerp(WHITE, 0.15))
                headerTierStroke.Transparency = isDev and 0.06 or (isCre and 0.08 or (prem and 0.1 or 0.05))
            end
            if headerTierCrown then
                headerTierCrown.Image = isDev and "rbxassetid://79541605299928" or (isCre and "rbxassetid://10734966248" or "rbxassetid://10709818626")
                TweenService:Create(headerTierCrown, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                    ImageColor3 = isDev and WHITE or (isCre and Color3.fromRGB(253, 224, 71) or ((prem or showUpgrade) and WHITE or cAccent:lerp(WHITE, 0.3)))
                }):Play()
            end
            if headerTierLabel then
                animateTierLabel(
                    isDev and "DEVELOPER" or (isCre and "CREATOR" or (prem and "PREMIUM" or (showUpgrade and "UPGRADE" or "FREE"))),
                    WHITE
                )
                headerTierLabel.TextSize = 10
            end
        end
        if Library.GlobalSearchHolder then
            Library.GlobalSearchHolder.BackgroundColor3 = cContainer:lerp(WHITE, 0.06)
            local sStroke = Library.GlobalSearchHolder:FindFirstChildOfClass("UIStroke")
            if sStroke then
                sStroke.Color = cLine
                sStroke.Transparency = 0.25
            end
        end
        if Library.HeaderLangBtn and Library.HeaderLangBtn.Parent and Library.UpdateHeaderLangVisual then
            Library.UpdateHeaderLangVisual()
        end
        if Library.HeaderUniversalBtn and Library.HeaderUniversalBtn.Parent then
            Library.HeaderUniversalBtn.BackgroundColor3 = cContainer:lerp(WHITE, 0.06)
            local uStroke = Library.HeaderUniversalBtn:FindFirstChildOfClass("UIStroke")
            if uStroke then
                uStroke.Color = cLine
                uStroke.Transparency = 0.25
            end
            if Library.HeaderUniversalIcon and Library.HeaderUniversalIcon.Parent then
                Library.HeaderUniversalIcon.ImageColor3 = cAccent:lerp(WHITE, 0.2)
            end
        end
        if minimizeBtn then
            minimizeBtn.BackgroundColor3 = cContainer:lerp(WHITE, 0.06)
            if minStroke then minStroke.Color = cLine; minStroke.Transparency = 0.15 end
            if minBar then minBar.BackgroundColor3 = Color3.fromRGB(156, 163, 185) end
        end
        if closeBtn then
            closeBtn.BackgroundColor3 = cContainer:lerp(WHITE, 0.06)
            if closeStroke then closeStroke.Color = cLine; closeStroke.Transparency = 0.15 end
            if closeBar1 then closeBar1.BackgroundColor3 = Color3.fromRGB(156, 163, 185) end
            if closeBar2 then closeBar2.BackgroundColor3 = Color3.fromRGB(156, 163, 185) end
        end
        if Container then
            Container.BackgroundColor3 = cContainer
            local cStroke = Container:FindFirstChildOfClass("UIStroke")
            if cStroke then cStroke.Color = cLine end
        end
        if Shadow then
            Shadow.ImageColor3 = cShadow
        end
        if ToggleBtn then
            ToggleBtn.BackgroundColor3 = cContainer
            local tStroke = ToggleBtn:FindFirstChildOfClass("UIStroke")
            if tStroke then tStroke.Color = cAccent end
            if Library.ToggleBarIcon then Library.ToggleBarIcon.ImageColor3 = cAccent end
        end
        if NotchBar then
            NotchBar.BackgroundColor3 = cContainer
            if notchStroke then notchStroke.Color = cAccent end
            if notchDot then notchDot.BackgroundColor3 = cAccent end
            if Library.NotchBarIcon then Library.NotchBarIcon.ImageColor3 = cAccent end
        end
        if Library.IslandLogo then Library.IslandLogo.ImageColor3 = cAccent end
        if Library.KeybindHUDLogo then Library.KeybindHUDLogo.ImageColor3 = cAccent end
        if watermark then
            watermark.BackgroundColor3 = cContainer
            if wmStroke then wmStroke.Color = cLine end
            if wmDiv1 then wmDiv1.BackgroundColor3 = cLine end
            if wmDiv2 then wmDiv2.BackgroundColor3 = cLine end
            if wmDiv3 then wmDiv3.BackgroundColor3 = cLine end
            if wmPingIcon then wmPingIcon.ImageColor3 = cAccent end
            if wmFpsIcon then wmFpsIcon.ImageColor3 = cAccent end
            if wmPlrIcon then wmPlrIcon.ImageColor3 = cAccent end
            if wmPlrBtn then wmPlrBtn.BackgroundColor3 = cContainer end
        end
        if modalData.infoModal then
            modalData.infoModal.BackgroundColor3 = cContainer
            if modalData.modalStroke then modalData.modalStroke.Color = cAccent end
            if modalData.modalScroll then modalData.modalScroll.ScrollBarImageColor3 = cAccent end
            if modalData.headerDivider then modalData.headerDivider.BackgroundColor3 = cLine end
        end
        if modalData.universalThumb and modalData.universalThumb.Parent then
            modalData.universalThumb.ImageColor3 = cAccent
        end
        if modalData.modalAvatarStroke then
            modalData.modalAvatarStroke.Color = cAccent
        end
        if modalData.userTierTag then
            local isDev = (Library.IsDeveloper == true)
            local isCre = (Library.IsCreator == true)
            local isPrem = (Library.IsPremium == true) or isCre or isDev
            local goldCol = Color3.fromRGB(251, 191, 36)
            local goldDeep = Color3.fromRGB(245, 158, 11)
            local developerCol = cAccent
            modalData.userTierTag.BackgroundColor3 = isDev and developerCol:lerp(cContainer, 0.55) or (isCre and goldDeep:lerp(cContainer, 0.55) or (isPrem and cAccent:lerp(cContainer, 0.45) or cContainer:lerp(cAccent, 0.12)))
            if modalData.userTierStroke then modalData.userTierStroke.Color = isDev and developerCol or (isCre and goldCol or cAccent) end
            if modalData.userTierLabel then
                modalData.userTierLabel.Text = isDev and "DEVELOPER" or (isCre and "Content Creator" or (isPrem and "Lifetime Premium" or "Free Tier"))
                modalData.userTierLabel.TextColor3 = isDev and Color3.fromRGB(125, 211, 252) or (isCre and Color3.fromRGB(254, 243, 199) or (isPrem and WHITE or Color3.fromRGB(200, 205, 225)))
            end
        end
        if modalData.telemetryPills then
            for _, pill in ipairs(modalData.telemetryPills) do
                if pill and pill.pill then pill.pill.BackgroundColor3 = cContainer:lerp(WHITE, 0.05) end
                if pill and pill.stroke then pill.stroke.Color = cLine end
                if pill and pill.icon then pill.icon.ImageColor3 = cAccent end
            end
        end
        if modalData.accentStripes then
            for _, strp in ipairs(modalData.accentStripes) do
                if strp and strp.Parent then strp.BackgroundColor3 = cAccent end
            end
        end
        for _, obj in pairs(genv.UIElements) do
            if obj and obj.Parent then
                if obj:GetAttribute("IsUniversalThumb") then
                    obj.ImageColor3 = cAccent
                elseif obj.Name == "TitleAccentBar" then
                    obj.BackgroundColor3 = cAccent
                elseif obj.Name == "PinBtn" then
                    local isPinned = obj:GetAttribute("Pinned") == true
                    obj.BackgroundColor3 = isPinned and cAccent or (genv.KeybindBox or cContainer:lerp(WHITE, 0.06))
                    local pStroke = obj:FindFirstChildOfClass("UIStroke")
                    if pStroke then pStroke.Color = isPinned and cAccent or cLine end
                end
            end
        end
        local cardBg = cContainer:lerp(WHITE, 0.04)
        local rowBg = cContainer:lerp(WHITE, 0.06)
        for _, cardGradient in ipairs(modalData.cardGradients) do
            if cardGradient and cardGradient.Parent then
                cardGradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228))
            end
        end
        if modalData.commCard then
            modalData.commCard.BackgroundColor3 = cardBg
            if modalData.commStroke then modalData.commStroke.Color = cLine end
            if modalData.commHeaderIcon then modalData.commHeaderIcon.ImageColor3 = cAccent end
        end
        if modalData.supportedCard then
            modalData.supportedCard.BackgroundColor3 = cardBg
            if modalData.supportedStroke then modalData.supportedStroke.Color = cLine end
            if modalData.suppHeaderIcon then modalData.suppHeaderIcon.ImageColor3 = cAccent end
            if modalData.suppHeaderGlyph then modalData.suppHeaderGlyph.TextColor3 = cAccent end
            if modalData.scriptUsersPill then modalData.scriptUsersPill.BackgroundColor3 = rowBg end
            if modalData.scriptUsersStroke then modalData.scriptUsersStroke.Color = cAccent end
            if modalData.gameSearchHolder then modalData.gameSearchHolder.BackgroundColor3 = cContainer:lerp(WHITE, 0.03) end
            if modalData.gameSearchStroke then modalData.gameSearchStroke.Color = cLine end
        end
        for _, gr in ipairs(modalData.gameRows) do
            if gr.row and gr.row.Parent then
                gr.row.BackgroundColor3 = gr.isCurrent and cContainer:lerp(cAccent, 0.14) or cContainer:lerp(WHITE, 0.035)
                if gr.rowStrk then
                    gr.rowStrk.Color = gr.isCurrent and cAccent or cLine
                    gr.rowStrk.Transparency = gr.isCurrent and 0.22 or 0.55
                end
                if gr.thumbStrk then
                    gr.thumbStrk.Color = gr.isCurrent and cAccent:lerp(cLine, 0.4) or cLine
                end
                if gr.activeBadge then
                    gr.activeBadge.BackgroundColor3 = cAccent:lerp(cContainer, 0.58)
                    if gr.badgeStrk then gr.badgeStrk.Color = cAccent end
                end
                if gr.playBtn then
                    gr.playBtn.BackgroundColor3 = cContainer:lerp(cAccent, 0.15)
                    if gr.playStrk then
                        gr.playStrk.Color = cAccent:lerp(cLine, 0.5)
                        gr.playStrk.Transparency = 0.35
                    end
                end
            end
        end
        for _, sec in ipairs(allItemSections) do
            if sec and sec.Parent then
                sec.ScrollBarImageColor3 = cAccent
            end
        end
        if modalData.gameCard then
            modalData.gameCard.BackgroundColor3 = cardBg
            if modalData.gameStroke then modalData.gameStroke.Color = cLine end
            if modalData.gameHeaderIcon then modalData.gameHeaderIcon.ImageColor3 = cAccent end
            if modalData.gameHeaderGlyph then modalData.gameHeaderGlyph.TextColor3 = cAccent end
            if modalData.plrCount then modalData.plrCount.TextColor3 = cAccent end
            if modalData.plrBadge then modalData.plrBadge.BackgroundColor3 = rowBg end
            if modalData.plrBadgeStroke then modalData.plrBadgeStroke.Color = cLine end
            if modalData.gameIcon then
                local gStrk = modalData.gameIcon:FindFirstChildOfClass("UIStroke")
                if gStrk then gStrk.Color = cLine end
            end
        end
        if modalData.perfCard then
            modalData.perfCard.BackgroundColor3 = cardBg
            if modalData.perfStroke then modalData.perfStroke.Color = cLine end
            if modalData.perfHeaderIcon then modalData.perfHeaderIcon.ImageColor3 = cAccent end
            if modalData.perfHeaderGlyph then modalData.perfHeaderGlyph.TextColor3 = cAccent end
        end
        local copyBtnBg = cContainer:lerp(WHITE, 0.08)
        for _, lr in ipairs(modalData.linkRows) do
            if lr.row then lr.row.BackgroundColor3 = rowBg end
            if lr.rowStrk then lr.rowStrk.Color = cLine end
            if lr.icon then lr.icon.ImageColor3 = cAccent end
            if lr.copyBtn then lr.copyBtn.BackgroundColor3 = copyBtnBg end
            if lr.copyStrk then lr.copyStrk.Color = cLine; lr.copyStrk.Thickness = 1.15; lr.copyStrk.Transparency = 0.18 end
        end
        if modalData.modalClose then
            modalData.modalClose.BackgroundColor3 = copyBtnBg
            if modalData.modalCloseStroke then modalData.modalCloseStroke.Color = cLine end
        end
        if modalData.scriptUsersLabel and modalData.scriptUsersLabel.Parent then
            modalData.scriptUsersLabel.Text = string.format("<font color=\"#%s\"><b>%d</b></font>     Online users", colorToHex(cAccent), scriptActiveUsers)
        end
        for _, sb in ipairs(allCustomScrollbars) do
            if sb.thumb and sb.thumb.Parent then sb.thumb.BackgroundColor3 = cAccent end
            if sb.track and sb.track.Parent then sb.track.BackgroundColor3 = cContainer end
            if sb.up and sb.up.Parent then sb.up.BackgroundColor3 = cContainer end
            if sb.down and sb.down.Parent then sb.down.BackgroundColor3 = cContainer end
        end
        for _, ab in ipairs(modalData.actionButtons) do
            if ab.btn then ab.btn.BackgroundColor3 = rowBg end
            if ab.btnStrk then ab.btnStrk.Color = cLine end
            if ab.icon then ab.icon.ImageColor3 = Color3.fromRGB(180, 182, 195) end
        end
        for _, mt in ipairs(modalData.metricTiles) do
            if mt.tile then mt.tile.BackgroundColor3 = rowBg end
            if mt.stroke then mt.stroke.Color = cLine end
            if mt.icon then mt.icon.ImageColor3 = cAccent end
        end
        if bar1 then
            bar1.BackgroundColor3 = cAccent
            bar2.BackgroundColor3 = cAccent
            bar3.BackgroundColor3 = cAccent
            bar4.BackgroundColor3 = cAccent
        end
        if nearbyFrame then
            nearbyFrame.BackgroundColor3 = cContainer
            if nearbyStroke then nearbyStroke.Color = cLine end
            if nearbySep then nearbySep.BackgroundColor3 = cLine end
        end
        if keybindList then
            keybindList.BackgroundColor3 = cContainer
            if kbStroke then kbStroke.Color = cLine end
            if kbLine then kbLine.BackgroundColor3 = cLine end
            if kbCountStroke then kbCountStroke.Color = cAccent end
            if kbCountText then kbCountText.TextColor3 = cAccent end
        end
        if Library.MenuKeyHint and Library.MenuKeyHint.Parent then
            Library.MenuKeyHint.BackgroundColor3 = (genv.tabcolor or cContainer):lerp(WHITE, 0.03)
            local mStroke = Library.MenuKeyHint:FindFirstChildOfClass("UIStroke")
            if mStroke then mStroke.Color = cLine end
            local mBadge = Library.MenuKeyHint:FindFirstChild("KeyBadge")
            if mBadge then
                mBadge.BackgroundColor3 = cAccent:lerp(cContainer, 0.65)
                local bStroke = mBadge:FindFirstChildOfClass("UIStroke")
                if bStroke then bStroke.Color = cAccent end
            end
        end
        if modalData.userCard then
            modalData.userCard.BackgroundColor3 = genv.tabcolor or cContainer
            if modalData.userCardStroke then modalData.userCardStroke.Color = cLine end
        end
        if moreAboutBtn and moreAboutBtn.Parent then
            local moreAboutBase = cContainer:lerp(cAccent, 0.12)
            local moreAboutHover = cContainer:lerp(cAccent, 0.22)
            moreAboutBtn.BackgroundColor3 = moreAboutHovered and moreAboutHover or moreAboutBase
            if moreAboutStroke then
                moreAboutStroke.Color = moreAboutHovered and cAccent or cLine
                moreAboutStroke.Transparency = moreAboutHovered and 0.12 or 0.35
            end
        end
        if restoreBtn and restoreBtn.Parent then
            local restoreBase = cContainer:lerp(cAccent, 0.12)
            local restoreHover = restoreBase:lerp(cAccent, 0.10)
            Library.IslandRestoreBaseColor = restoreBase
            restoreBtn.BackgroundColor3 = Library.IslandRestoreHovered and restoreHover or restoreBase
            if restStrk then
                restStrk.Color = Library.IslandRestoreHovered and cAccent or cLine
                restStrk.Transparency = Library.IslandRestoreHovered and 0.18 or 0.35
            end
        end
        if island then
            island.BackgroundColor3 = cContainer
            if islandStroke then islandStroke.Color = cLine end

            local metricSurface = cContainer:lerp(cAccent, 0.07)
            for _, metricTile in ipairs({fpsTile, pingTile, plrTile, actTile}) do
                if metricTile and metricTile.Parent then
                    metricTile.BackgroundColor3 = metricSurface
                    local metricStroke = metricTile:FindFirstChildOfClass("UIStroke")
                    if metricStroke then metricStroke.Color = cLine; metricStroke.Transparency = 0.3 end
                end
            end
            if expSep then expSep.BackgroundColor3 = cLine end
            if islandGameLabel then islandGameLabel.TextColor3 = cAccent end
            if fpsTileIcon then fpsTileIcon.ImageColor3 = cAccent end
            if pingTileIcon then pingTileIcon.ImageColor3 = cAccent end
            if plrTileIcon then plrTileIcon.ImageColor3 = cAccent end
            if actTileIcon then actTileIcon.ImageColor3 = cAccent end
            if islandWifiIcon then islandWifiIcon.ImageColor3 = cAccent end
            if islandLogo then islandLogo.ImageColor3 = cAccent end
        end
        if Library.activeNotifications then
            for notif, data in pairs(Library.activeNotifications) do
                if notif and notif.Parent and data then
                    if data.card then data.card.BackgroundColor3 = cContainer end
                    if data.stroke then data.stroke.Color = cLine end
                    if data.accentBar and (data.nType == "Info" or not data.nType) then
                        data.accentBar.BackgroundColor3 = cAccent
                    end
                end
            end
        end
        if Library.ActionButtons then
            for _, ab in pairs(Library.ActionButtons) do
                if ab and ab.UpdateTheme then
                    ab:UpdateTheme(cContainer, cLine, cAccent)
                end
            end
        end
        if Library.UpdateKeybindList then
            Library:UpdateKeybindList()
        end
    end
    Library.UpdateHUDThemes = updateHUDThemes

    local sessionStart = tick()
    local frames, fpsClock, currentFps = 0, tick(), 60
    bind(RunService.RenderStepped, function()
        local showStats = (island and island.Visible) or (watermark and watermark.Visible) or (modalData.infoModal and modalData.infoModal.Visible)
        if not showStats then return end
        frames += 1
        local now = tick()
        if now - fpsClock >= 0.5 then
            currentFps = math.floor(frames / (now - fpsClock) + 0.5)
            frames = 0
            fpsClock = now
        end
    end)

    task.spawn(function()
        while screen and screen.Parent do
            local compactVis = island and island.Visible and islandCompact and islandCompact.Visible
            local expandedVis = island and island.Visible and islandExpanded and islandExpanded.Visible
            local wmVis = watermark and watermark.Visible
            local modalVis = modalData.infoModal and modalData.infoModal.Visible
            local nearbyVis = nearbyFrame and nearbyFrame.Visible
            if compactVis or expandedVis or wmVis or modalVis or nearbyVis then
                local ping = 0
                local okPing, rawPing = pcall(LocalPlayer.GetNetworkPing, LocalPlayer)
                local pVal = okPing and rawPing and math.floor(rawPing * 1000) or 0
                if okPing and pVal and pVal > 0 then
                    ping = pVal
                else
                    local okStat, sVal = pcall(function()
                        return math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
                    end)
                    if okStat and sVal then ping = sVal end
                end
                local playerCount = #Players:GetPlayers()
                local statusCol = (currentFps >= 45 and ping <= 120) and SUCCESS_COLOR or ((currentFps >= 25) and WARNING_COLOR or ERROR_COLOR)
                local sigCol = (ping <= 80) and SUCCESS_COLOR or ((ping <= 150) and Color3.fromRGB(251, 191, 36) or ERROR_COLOR)

                if compactVis then
                    islandDot.BackgroundColor3 = statusCol
                    if islandSignalIcon then
                        islandSignalIcon.ImageColor3 = sigCol
                    end
                    if islandStats then
                        islandStats.Text = currentFps .. " fps  •  " .. ping .. " ms"
                    end
                end
                if expandedVis then
                    local elapsed = math.floor(tick() - sessionStart)
                    islandSession.Text = math.floor(elapsed / 60) .. "m " .. (elapsed % 60) .. "s"
                    islandFpsVal.Text = string.format("<font color=\"#8e92a4\">FPS</font>  <font color=\"#ffffff\"><b>%d</b></font>", currentFps)
                    islandPingVal.Text = string.format("<font color=\"#8e92a4\">Ping</font>  <font color=\"#ffffff\"><b>%d</b><font color=\"#8e92a4\"> ms</font></font>", ping)
                    islandPlrVal.Text = string.format("<font color=\"#8e92a4\">Players</font>  <font color=\"#ffffff\"><b>%d</b></font>", playerCount)
                    islandActiveVal.Text = string.format("<font color=\"#8e92a4\">Online users</font>  <font color=\"#ffffff\"><b>%s</b></font>", (scriptActiveUsers >= 10000 and formatCount(scriptActiveUsers)) or tostring(scriptActiveUsers))
                end
                if wmVis then
                    wmPingText.Text = string.format("<font color=\"#ffffff\"><b>%d</b></font> <font color=\"#8e92a4\">ms</font>", ping)
                    wmFpsText.Text = string.format("<font color=\"#ffffff\"><b>%d</b></font> <font color=\"#8e92a4\">fps</font>", currentFps)
                    wmPlrText.Text = string.format("<font color=\"#ffffff\"><b>%d</b></font> <font color=\"#8e92a4\">players</font>", playerCount)
                end
                if nearbyVis then
                    updateNearbyPlayers()
                end
                if modalVis then
                    if modalData.pingVal then modalData.pingVal.Text = ping .. " ms" end
                    if modalData.fpsVal then modalData.fpsVal.Text = currentFps .. " fps" end
                    if modalData.memVal then
                        local okMem, mVal = pcall(function() return math.floor(StatsService:GetTotalMemoryUsageMb()) end)
                        if okMem and mVal then modalData.memVal.Text = mVal .. " MB" end
                    end
                    if modalData.plrCount then
                        modalData.plrCount.Text = playerCount .. "/" .. Players.MaxPlayers .. " Players"
                    end
                end
            end
            task.wait(0.5)
        end
    end)

    local showTweenInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local hideTweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    local activeHideTween = nil
    local hideToken = 0
    local savedOpenPos = nil
    local function setHidden(state)
        local wasHidden = Library.hidden
        local wasAnimating = Library.isAnimatingHide
        Library.hidden = state
        Library.enabled = not state
        hideToken += 1
        local myToken = hideToken
        if activeHideTween then
            pcall(function() activeHideTween:Cancel() end)
            activeHideTween = nil
        end
        Library.isAnimatingHide = true
        if not state then
            local openPos = savedOpenPos or MainHolder.Position
            savedOpenPos = openPos
            MainHolder.Position = UDim2.new(openPos.X.Scale, openPos.X.Offset, openPos.Y.Scale, openPos.Y.Offset + 14)
            MainHolder.Visible = true
            local tw = TweenService:Create(MainHolder, showTweenInfo, {Position = openPos})
            activeHideTween = tw
            tw:Play()
            tw.Completed:Connect(function()
                if hideToken ~= myToken then return end
                activeHideTween = nil
                Library.isAnimatingHide = false
                if not Library.hidden then
                    MainHolder.Position = openPos
                end
            end)
            if nearbyFrame then nearbyFrame.Visible = false end
        else
            if not wasHidden and not wasAnimating then
                savedOpenPos = MainHolder.Position
            end
            local openPos = savedOpenPos or MainHolder.Position
            savedOpenPos = openPos
            local tw = TweenService:Create(MainHolder, hideTweenInfo, {
                Position = UDim2.new(openPos.X.Scale, openPos.X.Offset, openPos.Y.Scale, openPos.Y.Offset + 12)
            })
            activeHideTween = tw
            tw:Play()
            tw.Completed:Connect(function()
                if hideToken ~= myToken then return end
                activeHideTween = nil
                Library.isAnimatingHide = false
                if Library.hidden then
                    MainHolder.Visible = false
                    MainHolder.Position = openPos
                end
            end)
        end
        if Library.IslandEnabled then
            island.Visible = state
            if state then
                if Library.IslandStyle == "Always Show" or Library.IslandStyle == "Always Expanded" then
                    setIslandExpanded(true)
                else
                    setIslandExpanded(false)
                end
            end
        else
            island.Visible = false
        end
        if Library.AtmosphereHolder then
            local showAtmo = atmosphereEnabled and (currentAtmosphere ~= "None") and ((not Library.AtmosphereVisibleWithUI) or (not state))
            Library.AtmosphereHolder.Visible = showAtmo
        end
        if Library.UpdateKeybindHudStates then
            Library:UpdateKeybindHudStates()
        end
    end
    Library.setHidden = setHidden

    bindTap(minimizeBtn, function()
        setHidden(true)
    end)
    bindTap(closeBtn, function()
        Library:Prompt({
            Title = "Unload Moondiety?",
            Message = "Are you sure you want to unload Moondiety? All active features, keybinds, and visual interfaces will be permanently destroyed.",
            ConfirmText = "Unload",
            CancelText = "Cancel",
            Danger = true,
            OnConfirm = function()
                pcall(function() Library:Unload() end)
                if screen and screen.Parent then
                    pcall(function() screen:Destroy() end)
                end
            end,
        })
    end)
    bindTap(restoreBtn, function()
        setHidden(false)
    end)

    bind(UserInputService.InputEnded, function(input)
        local tap = Library.activeTaps[input]
        if tap then
            Library.activeTaps[input] = nil
            if (input.Position - tap.pos).Magnitude < 12 then
                tap.fire(tap.pos)
            end
        end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            Library.dragging = false
            Library.drag_position = nil
            Library.start_position = nil
        end
    end)

    do
        local dragInput
        local function beginDrag(input)
            if Library.slider_drag then return end
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            local sh = Library.GlobalSearchHolder
            if sh and sh.Parent then
                local sPos, sSize = sh.AbsolutePosition, sh.AbsoluteSize
                if input.Position.X >= sPos.X and input.Position.X <= sPos.X + sSize.X and input.Position.Y >= sPos.Y and input.Position.Y <= sPos.Y + sSize.Y then
                    return
                end
            end
            Library.dragging = true
            dragInput = input
            Library.drag_position = input.Position
            Library.start_position = MainHolder.Position
        end

        Top.InputBegan:Connect(beginDrag)

        local seeThroughActive = false
        local lastSeeThroughCheck = 0
        local seeThroughInterval = isMobileUser and 0.2 or 0.16
        local cachedChar, cachedHum = nil, nil
        local seeThroughTweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        local lastSeeThroughTab = nil
        local function clearSectionSeeThrough(sec)
            if not sec or not sec.Parent then return end
            for _, child in sec:GetChildren() do
                if (child:IsA("Frame") or child:IsA("TextButton")) and child.Name ~= "Divider" and child.Name ~= "Title" then
                    child.BackgroundTransparency = 0
                end
            end
        end
        local function applySeeThrough(state)
            if seeThroughActive == state then return end
            seeThroughActive = state
            if Container and Container.Parent then
                TweenService:Create(Container, seeThroughTweenInfo, {BackgroundTransparency = state and 0.55 or 0}):Play()
            end
            if Shadow and Shadow.Parent then
                TweenService:Create(Shadow, seeThroughTweenInfo, {ImageTransparency = state and 0.85 or 0}):Play()
            end
            if modalData.userCard and modalData.userCard.Parent then
                TweenService:Create(modalData.userCard, seeThroughTweenInfo, {BackgroundTransparency = state and 0.55 or 0}):Play()
            end
            local curTab = Library.Tab and Library.Tab.current_tab
            local curSec = curTab and curTab.section
            if lastSeeThroughTab and lastSeeThroughTab ~= curSec then
                clearSectionSeeThrough(lastSeeThroughTab)
            end
            lastSeeThroughTab = curSec
            if curSec and curSec.Parent then
                local rowAlpha = state and 0.45 or 0
                for _, child in curSec:GetChildren() do
                    if (child:IsA("Frame") or child:IsA("TextButton")) and child.Name ~= "Divider" and child.Name ~= "Title" then
                        child.BackgroundTransparency = rowAlpha
                    end
                end
            end
        end
        Library.ClearSeeThroughTab = function()
            if lastSeeThroughTab and not seeThroughActive then
                clearSectionSeeThrough(lastSeeThroughTab)
                lastSeeThroughTab = nil
            end
        end

        bind(RunService.Heartbeat, function()
            if Library.hidden or Library.isAnimatingHide or not Container or not Container.Parent then
                if seeThroughActive then applySeeThrough(false) end
                return
            end
            local now = tick()
            if now - lastSeeThroughCheck < seeThroughInterval then return end
            lastSeeThroughCheck = now
            local moving = false
            local char = LocalPlayer and LocalPlayer.Character
            if char ~= cachedChar then
                cachedChar = char
                cachedHum = char and char:FindFirstChildOfClass("Humanoid") or nil
            elseif char and (not cachedHum or not cachedHum.Parent) then
                cachedHum = char:FindFirstChildOfClass("Humanoid")
            end
            if cachedHum and cachedHum.MoveDirection.Magnitude > 0.05 then
                moving = true
            end
            local wantSeeThrough = (Library.slider_drag == true) or moving
            if wantSeeThrough ~= seeThroughActive then
                applySeeThrough(wantSeeThrough)
            end
        end)

        bind(UserInputService.InputChanged, function(input)
            if not Library.dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement then
            elseif input.UserInputType == Enum.UserInputType.Touch then
                if input ~= dragInput then return end
            else
                return
            end
            if not Library.drag_position or not Library.start_position then return end
            local delta = input.Position - Library.drag_position
            local start = Library.start_position
            local view = screen.AbsoluteSize
            local px = start.X.Scale * view.X + start.X.Offset + delta.X
            local py = start.Y.Scale * view.Y + start.Y.Offset + delta.Y
            px = math.clamp(px, 60, math.max(60, view.X - 60))
            py = math.clamp(py, 40, math.max(40, view.Y - 40))
            MainHolder.Position = UDim2.fromOffset(px, py)
        end)
    end

    bind(UserInputService.InputBegan, function(input, processed)
        if Library.IsCapturingKeybind then return end
        if not Library.exist() then return end
        local focusedBox = UserInputService:GetFocusedTextBox()
        if not Library.hidden and not focusedBox and not (Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent) then
            local searchKey = Library.Flags.search_ui_keybind or "Ctrl+F"
            if matchesKeybind(input, searchKey) then
                if Library.ExpandHeaderSearch then
                    Library.ExpandHeaderSearch(true)
                end
                return
            end
        end
        if processed then return end
        local chosenKey = Library.Flags.toggleui or "H"
        if matchesKeybind(input, chosenKey) then
            setHidden(not Library.hidden)
            return
        end
        if Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent then return end
        for _, kb in pairs(Library.Keybinds) do
            if kb and kb.managedInput and (kb.pinned or kb.hasExplicitKey) and matchesKeybind(input, kb.key) then
                if kb.toggle then
                    task.spawn(kb.toggle)
                elseif kb.callback then
                    task.spawn(kb.callback)
                end
            end
        end
    end)


    tabs = new("ScrollingFrame", {
        Name = "Tabs",
        Active = true,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Position = UDim2.new(0, 10, 0, 60),
        Size = UDim2.new(0.216, -10, 1, isMobileUser and -70 or -102),
        ScrollBarThickness = 0,
        ScrollBarImageTransparency = 1,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollingDirection = Enum.ScrollingDirection.Y,
        ElasticBehavior = Enum.ElasticBehavior.Never,
        ZIndex = 10,
    }, Container)

    if not isMobileUser then
        do
            local menuKeyHint = new("TextButton", {
                Name = "MenuKeyHint",
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.new(0, 10, 1, -10),
                Size = UDim2.new(0.216, -10, 0, 24),
                BackgroundColor3 = (genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29)):lerp(WHITE, 0.03),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 20,
            }, Container)
            corner(menuKeyHint, 7)
            stroke(menuKeyHint, genv.uiline or Color3.fromRGB(40, 42, 54), 1, 0.45)

            local hintText = new("TextLabel", {
                Name = "HintLabel",
                Position = UDim2.new(0, 9, 0, 0),
                Size = UDim2.new(1, -54, 1, 0),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Medium),
                Text = "Toggle UI",
                TextColor3 = Color3.fromRGB(165, 170, 186),
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 21,
            }, menuKeyHint)

            local keyBadge = new("Frame", {
                Name = "KeyBadge",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -6, 0.5, 0),
                Size = UDim2.new(0, 28, 0, 16),
                BackgroundColor3 = (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(genv.uicontainer or Color3.fromRGB(22, 23, 29), 0.65),
                BorderSizePixel = 0,
                ZIndex = 21,
            }, menuKeyHint)
            corner(keyBadge, 4)
            stroke(keyBadge, genv.accent or Color3.fromRGB(244, 63, 94), 1, 0.45)

            local keyBadgeLbl = new("TextLabel", {
                Name = "KeyBadgeLbl",
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Bold),
                Text = formatKeybindDisplay(Library.Flags.toggleui or "H"),
                TextColor3 = WHITE,
                TextSize = 10,
                ZIndex = 22,
            }, keyBadge)
            keyBadgeLbl:SetAttribute("SkipTranslate", true)

            local function refreshHint()
                local k = Library.Flags.toggleui or "H"
                local txt = formatKeybindDisplay(k)
                if txt == "" then txt = "None" end
                keyBadgeLbl.Text = txt
                local tw = TextService:GetTextSize(txt, 10, Enum.Font.GothamBold, Vector2.new(120, 16)).X
                local bw = math.max(22, math.ceil(tw) + 10)
                keyBadge.Size = UDim2.new(0, bw, 0, 16)
                hintText.Size = UDim2.new(1, -(bw + 18), 1, 0)
            end
            Library.MenuKeyHint = menuKeyHint
            Library.UpdateMenuKeyHint = refreshHint
            refreshHint()

            local capturingMenuKey = false
            local captureMenuConn = nil
            local function stopMenuKeyCapture()
                capturingMenuKey = false
                Library.IsCapturingKeybind = false
                if captureMenuConn then
                    pcall(function() captureMenuConn:Disconnect() end)
                    captureMenuConn = nil
                end
                refreshHint()
            end

            local function applyMenuKey(newKey)
                Library.Flags.toggleui = newKey
                local tObj = Library.Objects and Library.Objects.toggleui
                if tObj and tObj.SetValue then
                    pcall(tObj.SetValue, tObj, newKey)
                end
                Library:UpdateKeybind("toggleui", newKey)
                Library:SaveSettings()
                refreshHint()
            end

            menuKeyHint.MouseEnter:Connect(function()
                TweenService:Create(menuKeyHint, TweenInfo.new(0.15), {
                    BackgroundColor3 = (genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29)):lerp(WHITE, 0.08)
                }):Play()
            end)
            menuKeyHint.MouseLeave:Connect(function()
                TweenService:Create(menuKeyHint, TweenInfo.new(0.18), {
                    BackgroundColor3 = (genv.tabcolor or genv.uicontainer or Color3.fromRGB(22, 23, 29)):lerp(WHITE, 0.03)
                }):Play()
            end)

            menuKeyHint.MouseButton2Click:Connect(function()
                stopMenuKeyCapture()
                applyMenuKey("None")
            end)

            bindTap(menuKeyHint, function()
                if capturingMenuKey then
                    stopMenuKeyCapture()
                    return
                end
                capturingMenuKey = true
                Library.IsCapturingKeybind = true
                keyBadgeLbl.Text = "..."
                keyBadge.Size = UDim2.new(0, 28, 0, 16)
                hintText.Size = UDim2.new(1, -46, 1, 0)
                task.defer(function()
                    if not capturingMenuKey or not menuKeyHint.Parent then
                        stopMenuKeyCapture()
                        return
                    end
                    captureMenuConn = startKeybindCapture(function()
                        stopMenuKeyCapture()
                    end, function(bound)
                        stopMenuKeyCapture()
                        applyMenuKey(bound)
                    end)
                end)
            end)
        end
    end

    local tabsLayout = new("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
    }, tabs)
    new("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8)}, tabs)
    corner(tabs, 8)

    tabsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        local s = (Library.ContainerScale and Library.ContainerScale.Scale > 0) and Library.ContainerScale.Scale or (Library.UIScale or 1)
        local need = (tabsLayout.AbsoluteContentSize.Y / s) + 16
        local avail = tabs.AbsoluteSize.Y / s
        tabs.CanvasSize = UDim2.new(0, 0, 0, math.max(need, avail))
        tabs.ScrollingEnabled = need > avail
    end)

    modalData.userCard, modalData.userCardStroke = buildUserCard(Container, attachTooltip)

    modalData.initModal = function()
        local isModalOpen = false
        local lastModalOpened = 0
        local modalAvatar = nil
        local infoModalOverlay = new("TextButton", {
            Name = "InfoModalOverlay",
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            Text = "",
            AutoButtonColor = false,
            Visible = false,
            ZIndex = 890,
        }, screen)

        local infoModal = new("Frame", {
            Name = "InfoModal",
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = genv.uicontainer or Color3.fromRGB(19, 20, 25),
            BorderSizePixel = 0,
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 520, 0, 404),
            Visible = false,
            ClipsDescendants = true,
            ZIndex = 891,
        }, screen)
        table.insert(genv.UIElements, infoModal)
        corner(infoModal, 14)
        modalData.infoModal = infoModal
        modalData.modalStroke = stroke(infoModal, genv.accent or Color3.fromRGB(60, 62, 78), 1.25, 0.35)

        local modalTopGlow = new("Frame", {
            Name = "TopGlassGlow",
            Size = UDim2.new(1, 0, 0, 1),
            Position = UDim2.new(0, 0, 0, 0),
            BackgroundColor3 = WHITE,
            BorderSizePixel = 0,
            ZIndex = 892,
        }, infoModal)
        new("UIGradient", {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.2, 0.4),
                NumberSequenceKeypoint.new(0.5, 0.1),
                NumberSequenceKeypoint.new(0.8, 0.4),
                NumberSequenceKeypoint.new(1, 1),
            }),
        }, modalTopGlow)

        local modalScale = new("UIScale", {
            Scale = 0.88,
        }, infoModal)
        modalData.modalScale = modalScale

        openInfoModal = function()
            syncSupportedGamesFromLoader()
            if isModalOpen then return end
            isModalOpen = true
            isInfoModalOpen = true
            lastModalOpened = os.clock()
            if modalAvatar then
                if Library.UserAvatar and Library.UserAvatar.Image ~= "" and modalAvatar.Image ~= Library.UserAvatar.Image then
                    modalAvatar.Image = Library.UserAvatar.Image
                elseif modalAvatar.Image == "" then
                    modalAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=100&h=100"
                end
            end
            if modalData.userTierLabel then
                local isDevNow = (Library.IsDeveloper == true)
                local isCreNow = (Library.IsCreator == true)
                local isPremNow = (Library.IsPremium == true) or isCreNow or isDevNow
                modalData.userTierLabel.Text = isDevNow and "DEVELOPER" or (isCreNow and "Content Creator" or (isPremNow and "Lifetime Premium" or "Free Tier"))
                modalData.userTierLabel.TextColor3 = isDevNow and Color3.fromRGB(125, 211, 252) or (isCreNow and Color3.fromRGB(254, 243, 199) or (isPremNow and WHITE or Color3.fromRGB(200, 205, 225)))
            end
            if updateHUDThemes then pcall(updateHUDThemes) end
            tooltip.Visible = false
            infoModalOverlay.Visible = true
            infoModal.Visible = true
            modalScale.Scale = 0.88
            infoModalOverlay.BackgroundTransparency = 1
            TweenService:Create(infoModalOverlay, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {BackgroundTransparency = 0.45}):Play()
            TweenService:Create(modalScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
        end

        closeInfoModal = function()
            if not isModalOpen then return end
            isModalOpen = false
            isInfoModalOpen = false
            tooltip.Visible = false
            local twO = TweenService:Create(infoModalOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {BackgroundTransparency = 1})
            local twM = TweenService:Create(modalScale, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {Scale = 0.88})
            twO:Play()
            twM:Play()
            twM.Completed:Connect(function()
                if not isModalOpen then
                    infoModal.Visible = false
                    infoModalOverlay.Visible = false
                end
            end)
        end

        infoModalOverlay.MouseButton1Click:Connect(closeInfoModal)
        bindTap(modalData.userCard, openInfoModal)
        bindTap(moreAboutBtn, function()
            if openInfoModal then openInfoModal() end
        end)

        UserInputService.InputBegan:Connect(function(input)
            if not isModalOpen or (os.clock() - lastModalOpened < 0.25) then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                local mousePos = input.Position
                local modalPos = infoModal.AbsolutePosition
                local modalSize = infoModal.AbsoluteSize
                if mousePos.X < modalPos.X or mousePos.X > modalPos.X + modalSize.X
                    or mousePos.Y < modalPos.Y or mousePos.Y > modalPos.Y + modalSize.Y then
                    closeInfoModal()
                end
            end
        end)

        local modalHeader = new("Frame", {
            Name = "ModalHeader",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 16, 0, 10),
            Size = UDim2.new(1, -32, 0, 44),
            ZIndex = 892,
        }, infoModal)

        modalAvatar = new("ImageLabel", {
            Name = "ModalAvatar",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 0, 0.5, 0),
            Size = UDim2.new(0, 36, 0, 36),
            BackgroundColor3 = Color3.fromRGB(28, 30, 38),
            BorderSizePixel = 0,
            Image = (Library.UserAvatar and Library.UserAvatar.Image ~= "") and Library.UserAvatar.Image or ("rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=100&h=100"),
            ZIndex = 893,
        }, modalHeader)
        corner(modalAvatar, 10)
        modalData.modalAvatarStroke = stroke(modalAvatar, genv.accent or Color3.fromRGB(244, 63, 94), 1.25, 0.25)

        local avatarOnlineDot = new("Frame", {
            Name = "OnlineDot",
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, 2, 1, 2),
            Size = UDim2.new(0, 9, 0, 9),
            BackgroundColor3 = Color3.fromRGB(34, 197, 94),
            BorderSizePixel = 0,
            ZIndex = 895,
        }, modalAvatar)
        corner(avatarOnlineDot, 5)
        stroke(avatarOnlineDot, Color3.fromRGB(15, 16, 22), 1.5, 0)

        task.spawn(function()
            local ok, content = pcall(function()
                return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
            end)
            if ok and content and content ~= "" then modalAvatar.Image = content end
        end)

        new("TextLabel", {
            Name = "ModalNick",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 48, 0, 2),
            Size = UDim2.new(0, 140, 0, 18),
            FontFace = font(Enum.FontWeight.Bold),
            TextColor3 = WHITE,
            TextSize = 14,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = LocalPlayer.DisplayName,
            ZIndex = 893,
        }, modalHeader)

        local modalUserRow = new("Frame", {
            Name = "ModalUserRow",
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 48, 0, 21),
            Size = UDim2.new(0, 180, 0, 16),
            ZIndex = 893,
        }, modalHeader)
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 6),
        }, modalUserRow)

        new("TextLabel", {
            Name = "ModalTag",
            BackgroundTransparency = 1,
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            FontFace = font(Enum.FontWeight.Regular),
            TextColor3 = Color3.fromRGB(150, 154, 168),
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = "@" .. LocalPlayer.Name,
            ZIndex = 894,
        }, modalUserRow)

        local isDevUser = (Library.IsDeveloper == true)
        local isCreUser = (Library.IsCreator == true)
        local isPremUser = (Library.IsPremium == true) or isCreUser or isDevUser
        local goldModalDeep = Color3.fromRGB(245, 158, 11)
        local goldModalCol = Color3.fromRGB(251, 191, 36)
        local developerModalCol = (genv.accent or Color3.fromRGB(168, 85, 247))
        local userTierTag = new("Frame", {
            Name = "UserTierTag",
            Size = UDim2.new(0, 0, 0, 16),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = isDevUser and developerModalCol:lerp(Color3.fromRGB(20, 22, 28), 0.55) or (isCreUser and goldModalDeep:lerp(Color3.fromRGB(20, 22, 28), 0.55) or (isPremUser and (genv.accent or Color3.fromRGB(244, 63, 94)):lerp(Color3.fromRGB(20, 22, 28), 0.45) or (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(genv.accent or Color3.fromRGB(244, 63, 94), 0.12))),
            BorderSizePixel = 0,
            ZIndex = 894,
        }, modalUserRow)
        corner(userTierTag, 4)
        new("UIPadding", {PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, userTierTag)
        local userTierStroke = stroke(userTierTag, isDevUser and developerModalCol or (isCreUser and goldModalCol or (genv.accent or Color3.fromRGB(244, 63, 94))), 1, 0.4)
        modalData.userTierTag = userTierTag
        modalData.userTierStroke = userTierStroke

        local userTierLabel = new("TextLabel", {
            Name = "TierLabel",
            BackgroundTransparency = 1,
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            FontFace = font(Enum.FontWeight.Bold),
            TextColor3 = isDevUser and Color3.fromRGB(125, 211, 252) or (isCreUser and Color3.fromRGB(254, 243, 199) or (isPremUser and WHITE or Color3.fromRGB(200, 205, 225))),
            TextSize = 9,
            Text = isDevUser and "DEVELOPER" or (isCreUser and "Content Creator" or (isPremUser and "Lifetime Premium" or "Free Tier")),
            ZIndex = 895,
        }, userTierTag)
        modalData.userTierLabel = userTierLabel

        local headerStats = new("Frame", {
            Name = "HeaderStats",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -34, 0.5, 0),
            Size = UDim2.new(0, 0, 0, 22),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            ZIndex = 893,
        }, modalHeader)
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            SortOrder = Enum.SortOrder.LayoutOrder,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 5),
        }, headerStats)

        local function createTelemetryPill(iconId, defaultVal)
            local pl = new("Frame", {
                Size = UDim2.new(0, 0, 0, 20),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.05),
                BorderSizePixel = 0,
                ZIndex = 894,
            }, headerStats)
            corner(pl, 5)
            new("UIPadding", {PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5)}, pl)
            local plStrk = stroke(pl, genv.uiline or Color3.fromRGB(44, 46, 58), 1, 0.45)
            local icon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 10, 0, 10),
                BackgroundTransparency = 1,
                Image = iconId,
                ImageColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                ZIndex = 895,
            }, pl)
            local valLabel = new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 13, 0, 0),
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                FontFace = font(Enum.FontWeight.Medium),
                TextColor3 = WHITE,
                TextSize = 10,
                Text = defaultVal,
                ZIndex = 895,
            }, pl)
            table.insert(modalData.telemetryPills, {pill = pl, stroke = plStrk, icon = icon, label = valLabel})
            return valLabel
        end

        createTelemetryPill("rbxassetid://10709810463", "v2.4")

        local modalClose = new("TextButton", {
            Name = "ModalClose",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08),
            BorderSizePixel = 0,
            AutoButtonColor = false,
            FontFace = font(Enum.FontWeight.Bold),
            TextColor3 = Color3.fromRGB(170, 172, 185),
            TextSize = 13,
            Text = "X",
            ZIndex = 893,
        }, modalHeader)
        corner(modalClose, 7)
        local modalCloseStroke = stroke(modalClose, genv.uiline or Color3.fromRGB(45, 47, 60), 1, 0.5)
        modalData.modalClose = modalClose
        modalData.modalCloseStroke = modalCloseStroke
        modalClose.MouseEnter:Connect(function()
            TweenService:Create(modalClose, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(220, 38, 38), TextColor3 = WHITE}):Play()
        end)
        modalClose.MouseLeave:Connect(function()
            local baseCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08)
            TweenService:Create(modalClose, TweenInfo.new(0.2), {BackgroundColor3 = baseCol, TextColor3 = Color3.fromRGB(170, 172, 185)}):Play()
        end)
        bindTap(modalClose, closeInfoModal)

        modalData.headerDivider = new("Frame", {
            BackgroundColor3 = genv.uiline or Color3.fromRGB(34, 35, 45),
            BorderSizePixel = 0,
            Position = UDim2.new(0, 16, 0, 56),
            Size = UDim2.new(1, -32, 0, 1),
            ZIndex = 892,
        }, infoModal)

        local modalScroll = new("ScrollingFrame", {
            Name = "ModalScroll",
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 14, 0, 62),
            Size = UDim2.new(1, -28, 1, -68),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
            ZIndex = 892,
        }, infoModal)
        modalData.modalScroll = modalScroll

        new("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 9),
        }, modalScroll)
        new("UIPadding", {
            PaddingBottom = UDim.new(0, 10),
            PaddingRight = UDim.new(0, 4),
        }, modalScroll)

        do
            local modalCommCard = new("Frame", {
                Name = "CommunityCard",
                BackgroundColor3 = Color3.fromRGB(24, 25, 33),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 1,
                ZIndex = 893,
            }, modalScroll)
            corner(modalCommCard, 10)
            modalData.commCard = modalCommCard
            modalData.commStroke = stroke(modalCommCard, genv.uiline or Color3.fromRGB(36, 38, 48), 1, 0.5)
            local modalCommCardGradient = new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
            }, modalCommCard)
            table.insert(modalData.cardGradients, modalCommCardGradient)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 9),
                PaddingBottom = UDim.new(0, 9),
                PaddingLeft = UDim.new(0, 11),
                PaddingRight = UDim.new(0, 11),
            }, modalCommCard)

            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 7),
            }, modalCommCard)

            local commTitleRow = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                LayoutOrder = 1,
                ZIndex = 894,
            }, modalCommCard)
            modalData.commHeaderIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 13, 0, 13),
                BackgroundTransparency = 1,
                Image = "rbxassetid://114238209622913",
                ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                ZIndex = 894,
            }, commTitleRow)
            new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 18, 0.5, 0),
                Size = UDim2.new(1, -18, 1, 0),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Community & Official Resources",
                ZIndex = 894,
            }, commTitleRow)

            local discordLink = options.Discord or (type(options.Home) == "table" and options.Home.Discord) or genv.discord or "discord.gg/moondiety"
            local websiteLink = options.Website or (type(options.Home) == "table" and options.Home.Website) or genv.website or "moondiety.com"

            local dRow = new("Frame", {
                BackgroundColor3 = Color3.fromRGB(28, 30, 40),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 48),
                LayoutOrder = 2,
                ZIndex = 894,
            }, modalCommCard)
            corner(dRow, 8)
            local dRowStrk = stroke(dRow, genv.uiline or Color3.fromRGB(40, 42, 54), 1, 0.6)
            local dStripe = new("Frame", {
                Name = "AccentStripe",
                Size = UDim2.new(0, 3, 1, -14),
                Position = UDim2.new(0, 3, 0, 7),
                BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                BorderSizePixel = 0,
                ZIndex = 895,
            }, dRow)
            corner(dStripe, 2)
            table.insert(modalData.accentStripes, dStripe)

            local dIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 10, 0.5, 0),
                Size = UDim2.new(0, 22, 0, 22),
                BackgroundTransparency = 1,
                Image = "rbxassetid://9750871469",
                ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                ZIndex = 895,
            }, dRow)

            task.spawn(function()
                local tw = TweenService:Create(dIcon, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {ImageTransparency = 0.3})
                tw:Play()
            end)

            local dWobbling = false
            local function wobbleDiscord()
                if dWobbling then return end
                dWobbling = true
                task.spawn(function()
                    local w1 = TweenService:Create(dIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 14, Size = UDim2.new(0, 24, 0, 24)})
                    w1:Play()
                    w1.Completed:Wait()
                    local w2 = TweenService:Create(dIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = -12})
                    w2:Play()
                    w2.Completed:Wait()
                    local w3 = TweenService:Create(dIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 8})
                    w3:Play()
                    w3.Completed:Wait()
                    local w4 = TweenService:Create(dIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = -4})
                    w4:Play()
                    w4.Completed:Wait()
                    local w5 = TweenService:Create(dIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 0, Size = UDim2.new(0, 22, 0, 22)})
                    w5:Play()
                    w5.Completed:Wait()
                    dWobbling = false
                end)
            end

            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 40, 0, 4),
                Size = UDim2.new(1, -120, 0, 14),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Official Discord",
                ZIndex = 895,
            }, dRow)

            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 40, 0, 18),
                Size = UDim2.new(1, -120, 0, 13),
                FontFace = font(Enum.FontWeight.Regular),
                TextColor3 = Color3.fromRGB(150, 154, 168),
                TextSize = 10,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = discordLink,
                ZIndex = 895,
            }, dRow)

            local dStatsRow = new("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 40, 0, 32),
                Size = UDim2.new(1, -120, 0, 12),
                ZIndex = 895,
            }, dRow)

            local dDot = new("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 6, 0, 6),
                BackgroundColor3 = Color3.fromRGB(34, 197, 94),
                BorderSizePixel = 0,
                ZIndex = 896,
            }, dStatsRow)
            corner(dDot, 3)

            local dStatsLabel = new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 11, 0.5, 0),
                Size = UDim2.new(1, -11, 1, 0),
                FontFace = font(Enum.FontWeight.Medium),
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                RichText = true,
                Text = discordFetched and string.format("<font color=\"#4ade80\"><b>%s</b></font>  <font color=\"#64748b\">•</font>  <font color=\"#cbd5e1\">%s</font>", discordOnlineCountStr, discordMemberCountStr) or "<font color=\"#4ade80\"><b>Join</b></font>  <font color=\"#64748b\">•</font>  <font color=\"#cbd5e1\">Official Community</font>",
                ZIndex = 896,
            }, dStatsRow)
            modalData.discordStatsLabel = dStatsLabel

            table.insert(discordStatsListeners, function(members, online)
                if dStatsLabel and dStatsLabel.Parent then
                    dStatsLabel.Text = string.format("<font color=\"#4ade80\"><b>%s</b></font>  <font color=\"#64748b\">•</font>  <font color=\"#cbd5e1\">%s</font>", online, members)
                end
            end)
            fetchDiscordStats(discordLink)

            local dCopyBtn = new("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -8, 0.5, 0),
                Size = UDim2.new(0, 78, 0, 26),
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 895,
            }, dRow)
            corner(dCopyBtn, 7)
            local dCopyStrk = stroke(dCopyBtn, genv.uiline or Color3.fromRGB(70, 73, 88), 1, 0.18)
            new("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 210, 228)),
                }),
                Rotation = 0,
            }, dCopyBtn)

            local dCopyIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 8, 0.5, 0),
                Size = UDim2.new(0, 12, 0, 12),
                BackgroundTransparency = 1,
                Image = "rbxassetid://78979572434545",
                ImageColor3 = WHITE,
                ZIndex = 896,
            }, dCopyBtn)

            local dCopyLabel = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 24, 0.5, 0),
                Size = UDim2.new(1, -26, 1, 0),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Medium),
                TextColor3 = WHITE,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Copy",
                ZIndex = 896,
            }, dCopyBtn)

            dRow.MouseEnter:Connect(function()
                local hoverCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.1)
                TweenService:Create(dRow, TweenInfo.new(0.15), {BackgroundColor3 = hoverCol}):Play()
                if dRowStrk then TweenService:Create(dRowStrk, TweenInfo.new(0.15), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.4}):Play() end
                wobbleDiscord()
            end)
            dRow.MouseLeave:Connect(function()
                local baseCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.06)
                TweenService:Create(dRow, TweenInfo.new(0.2), {BackgroundColor3 = baseCol}):Play()
                if dRowStrk then TweenService:Create(dRowStrk, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(40, 42, 54), Transparency = 0.6}):Play() end
            end)
            dRow.TouchTap:Connect(wobbleDiscord)

            dCopyBtn.MouseEnter:Connect(function()
                TweenService:Create(dCopyBtn, TweenInfo.new(0.15), {BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
            end)
            dCopyBtn.MouseLeave:Connect(function()
                if dCopyLabel.Text == "Copy" then
                    local baseCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08)
                    TweenService:Create(dCopyBtn, TweenInfo.new(0.2), {BackgroundColor3 = baseCol}):Play()
                end
            end)
            bindTap(dCopyBtn, function()
                joinDiscord(extractDiscordCode(discordLink) or "moondiety")
                dCopyLabel.Text = "Joined!"
                dCopyLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
                dCopyIcon.Image = "rbxassetid://134724289526879"
                dCopyIcon.ImageColor3 = Color3.fromRGB(74, 222, 128)
                dCopyBtn.BackgroundColor3 = Color3.fromRGB(24, 48, 32)
                if dCopyStrk then dCopyStrk.Color = Color3.fromRGB(34, 197, 94) end
                Library:Notify({
                    Title = "Discord Invite",
                    Content = "Copied invite link and opened Discord app",
                    Duration = 2.5,
                    Type = "Success",
                })
                task.delay(1.5, function()
                    if dCopyBtn and dCopyBtn.Parent then
                        dCopyLabel.Text = "Copy"
                        dCopyLabel.TextColor3 = WHITE
                        dCopyIcon.Image = "rbxassetid://78979572434545"
                        dCopyIcon.ImageColor3 = WHITE
                        dCopyBtn.BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.09)
                        if dCopyStrk then dCopyStrk.Color = genv.uiline or Color3.fromRGB(70, 73, 88); dCopyStrk.Thickness = 1.15; dCopyStrk.Transparency = 0.18 end
                    end
                end)
            end)

            table.insert(modalData.linkRows, {row = dRow, rowStrk = dRowStrk, icon = dIcon, copyBtn = dCopyBtn, copyStrk = dCopyStrk})

            local wRow = new("Frame", {
                BackgroundColor3 = Color3.fromRGB(28, 30, 40),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 42),
                LayoutOrder = 3,
                ZIndex = 894,
            }, modalCommCard)
            corner(wRow, 8)
            local wRowStrk = stroke(wRow, genv.uiline or Color3.fromRGB(40, 42, 54), 1, 0.6)
            local wStripe = new("Frame", {
                Name = "AccentStripe",
                Size = UDim2.new(0, 3, 1, -14),
                Position = UDim2.new(0, 3, 0, 7),
                BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                BorderSizePixel = 0,
                ZIndex = 895,
            }, wRow)
            corner(wStripe, 2)
            table.insert(modalData.accentStripes, wStripe)

            local wIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 10, 0.5, 0),
                Size = UDim2.new(0, 20, 0, 20),
                BackgroundTransparency = 1,
                Image = "rbxassetid://114238209622913",
                ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                ZIndex = 895,
            }, wRow)

            task.spawn(function()
                local tw = TweenService:Create(wIcon, TweenInfo.new(12, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Rotation = 360})
                tw:Play()
            end)

            local wWobbling = false
            local function wobbleWeb()
                if wWobbling then return end
                wWobbling = true
                task.spawn(function()
                    local w1 = TweenService:Create(wIcon, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(0, 23, 0, 23)})
                    w1:Play()
                    w1.Completed:Wait()
                    local w2 = TweenService:Create(wIcon, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(0, 20, 0, 20)})
                    w2:Play()
                    w2.Completed:Wait()
                    wWobbling = false
                end)
            end

            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 40, 0, 6),
                Size = UDim2.new(1, -120, 0, 15),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Official Website",
                ZIndex = 895,
            }, wRow)

            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 40, 0, 21),
                Size = UDim2.new(1, -120, 0, 14),
                FontFace = font(Enum.FontWeight.Regular),
                TextColor3 = Color3.fromRGB(150, 154, 168),
                TextSize = 10,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = websiteLink,
                ZIndex = 895,
            }, wRow)

            local wCopyBtn = new("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -8, 0.5, 0),
                Size = UDim2.new(0, 78, 0, 26),
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 895,
            }, wRow)
            corner(wCopyBtn, 7)
            local wCopyStrk = stroke(wCopyBtn, genv.uiline or Color3.fromRGB(70, 73, 88), 1, 0.18)
            new("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 210, 228)),
                }),
                Rotation = 0,
            }, wCopyBtn)

            local wCopyIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 8, 0.5, 0),
                Size = UDim2.new(0, 12, 0, 12),
                BackgroundTransparency = 1,
                Image = "rbxassetid://78979572434545",
                ImageColor3 = WHITE,
                ZIndex = 896,
            }, wCopyBtn)

            local wCopyLabel = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 24, 0.5, 0),
                Size = UDim2.new(1, -26, 1, 0),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.Medium),
                TextColor3 = WHITE,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Copy",
                ZIndex = 896,
            }, wCopyBtn)

            wRow.MouseEnter:Connect(function()
                local hoverCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.1)
                TweenService:Create(wRow, TweenInfo.new(0.15), {BackgroundColor3 = hoverCol}):Play()
                if wRowStrk then TweenService:Create(wRowStrk, TweenInfo.new(0.15), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.4}):Play() end
                wobbleWeb()
            end)
            wRow.MouseLeave:Connect(function()
                local baseCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.06)
                TweenService:Create(wRow, TweenInfo.new(0.2), {BackgroundColor3 = baseCol}):Play()
                if wRowStrk then TweenService:Create(wRowStrk, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(40, 42, 54), Transparency = 0.6}):Play() end
            end)
            wRow.TouchTap:Connect(wobbleWeb)

            wCopyBtn.MouseEnter:Connect(function()
                TweenService:Create(wCopyBtn, TweenInfo.new(0.15), {BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
            end)
            wCopyBtn.MouseLeave:Connect(function()
                if wCopyLabel.Text == "Copy" then
                    local baseCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08)
                    TweenService:Create(wCopyBtn, TweenInfo.new(0.2), {BackgroundColor3 = baseCol}):Play()
                end
            end)
            bindTap(wCopyBtn, function()
                if copyclipboard then pcall(copyclipboard, websiteLink) end
                wCopyLabel.Text = "Copied!"
                wCopyLabel.TextColor3 = Color3.fromRGB(74, 222, 128)
                wCopyIcon.Image = "rbxassetid://134724289526879"
                wCopyIcon.ImageColor3 = Color3.fromRGB(74, 222, 128)
                wCopyBtn.BackgroundColor3 = Color3.fromRGB(24, 48, 32)
                if wCopyStrk then wCopyStrk.Color = Color3.fromRGB(34, 197, 94) end
                Library:Notify({
                    Title = "Link Copied",
                    Content = "Copied Official Website to clipboard",
                    Duration = 2.5,
                    Type = "Success",
                })
                task.delay(1.5, function()
                    if wCopyBtn and wCopyBtn.Parent then
                        wCopyLabel.Text = "Copy"
                        wCopyLabel.TextColor3 = WHITE
                        wCopyIcon.Image = "rbxassetid://78979572434545"
                        wCopyIcon.ImageColor3 = WHITE
                        wCopyBtn.BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.09)
                        if wCopyStrk then wCopyStrk.Color = genv.uiline or Color3.fromRGB(70, 73, 88); wCopyStrk.Thickness = 1.15; wCopyStrk.Transparency = 0.18 end
                    end
                end)
            end)

            table.insert(modalData.linkRows, {row = wRow, rowStrk = wRowStrk, icon = wIcon, copyBtn = wCopyBtn, copyStrk = wCopyStrk})
        end

        do
            local modalSupportedCard = new("Frame", {
                Name = "SupportedGamesCard",
                BackgroundColor3 = Color3.fromRGB(24, 25, 33),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 2,
                ZIndex = 893,
            }, modalScroll)
            corner(modalSupportedCard, 10)
            modalData.supportedCard = modalSupportedCard
            modalData.supportedStroke = stroke(modalSupportedCard, genv.uiline or Color3.fromRGB(36, 38, 48), 1, 0.5)
            local modalSupportedCardGradient = new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
            }, modalSupportedCard)
            table.insert(modalData.cardGradients, modalSupportedCardGradient)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 9),
                PaddingBottom = UDim.new(0, 9),
                PaddingLeft = UDim.new(0, 11),
                PaddingRight = UDim.new(0, 11),
            }, modalSupportedCard)

            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 7),
            }, modalSupportedCard)

            local suppTitleRow = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 20),
                LayoutOrder = 1,
                ZIndex = 894,
            }, modalSupportedCard)

            local suppHeaderIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 13, 0, 13),
                BackgroundTransparency = 1,
                Image = "rbxassetid://99293705721130",
                ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                ZIndex = 894,
            }, suppTitleRow)
            modalData.suppHeaderIcon = suppHeaderIcon
            suppHeaderIcon.ImageTransparency = 0
            suppHeaderIcon.ImageColor3 = WHITE
            modalData.suppHeaderGlyph = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 14, 0, 16),
                BackgroundTransparency = 1, FontFace = font(Enum.FontWeight.Bold), Text = "", TextSize = 14,
                TextColor3 = genv.accent or Color3.fromRGB(168, 85, 247), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, ZIndex = 895,
            }, suppTitleRow)

            local isUnivMode = (options.SubName and tostring(options.SubName):lower():find("universal")) ~= nil or (genv.hubsubname and tostring(genv.hubsubname):lower():find("universal")) ~= nil
            local gamesList = {}
            for _, g in ipairs(SupportedGames) do
                table.insert(gamesList, g)
            end
            if isUnivMode then
                local alreadyListed = false
                for _, g in ipairs(gamesList) do
                    local placeMatch = g.PlaceId and game.PlaceId == g.PlaceId
                    if g.PlaceIds then
                        for _, placeId in ipairs(g.PlaceIds) do
                            if game.PlaceId == placeId then placeMatch = true break end
                        end
                    end
                    if (g.UniverseId and game.GameId == g.UniverseId) or placeMatch then
                        alreadyListed = true
                        break
                    end
                end
                if not alreadyListed then
                    table.insert(gamesList, 1, {
                        Name = "Universal",
                        UniverseId = game.GameId,
                        PlaceId = game.PlaceId,
                        Playing = #Players:GetPlayers(),
                        IsUniversal = true,
                    })
                end
            end

            modalData.suppTitleLabel = new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 18, 0.5, 0),
                Size = UDim2.new(1, -132, 1, 0),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Supported Games (" .. tostring(#gamesList) .. ")",
                ZIndex = 894,
            }, suppTitleRow)

            local scriptUsersPill = new("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.new(0, 0, 0, 22),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.06),
                BorderSizePixel = 0,
                ZIndex = 894,
            }, suppTitleRow)
            corner(scriptUsersPill, 6)
            new("UIPadding", {PaddingRight = UDim.new(0, 8)}, scriptUsersPill)
            new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
            }, scriptUsersPill)
            local scriptUsersStroke = stroke(scriptUsersPill, genv.accent or Color3.fromRGB(168, 85, 247), 1, 0.42)
            modalData.scriptUsersPill = scriptUsersPill
            modalData.scriptUsersStroke = scriptUsersStroke

            local userDot = new("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 8, 0.5, 1),
                Size = UDim2.new(0, 7, 0, 7),
                BackgroundColor3 = Color3.fromRGB(57, 255, 136),
                BorderSizePixel = 0,
                ZIndex = 895,
            }, scriptUsersPill)
            corner(userDot, 3)

            local scriptUsersLabel = new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 19, 0.5, 0),
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                FontFace = font(Enum.FontWeight.Medium),
                TextColor3 = WHITE,
                TextSize = 10,
                RichText = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Center,
                Text = string.format("<font color=\"#%s\"><b>%d</b></font>   Online users", colorToHex(genv.accent or Color3.fromRGB(168, 85, 247)), scriptActiveUsers),
                ZIndex = 895,
            }, scriptUsersPill)
            modalData.scriptUsersLabel = scriptUsersLabel

            table.insert(scriptUserListeners, function(count)
                if scriptUsersLabel and scriptUsersLabel.Parent then
                    scriptUsersLabel.Text = string.format("<font color=\"#%s\"><b>%d</b></font>   Online users", colorToHex(genv.accent or Color3.fromRGB(168, 85, 247)), count)
                end
            end)

            modalData.gameSearchHolder = new("Frame", {
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.03),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 26),
                LayoutOrder = 2,
                ZIndex = 894,
            }, modalSupportedCard)
            corner(modalData.gameSearchHolder, 7)
            modalData.gameSearchStroke = stroke(modalData.gameSearchHolder, genv.uiline or Color3.fromRGB(40, 42, 54), 1, 0.45)

            new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 9, 0.5, 0),
                Size = UDim2.new(0, 11, 0, 11),
                BackgroundTransparency = 1,
                Image = "rbxassetid://10734943674",
                ImageColor3 = Color3.fromRGB(145, 150, 170),
                ZIndex = 895,
            }, modalData.gameSearchHolder)

            local gameSearchBox = new("TextBox", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 25, 0, 0),
                Size = UDim2.new(1, -34, 1, 0),
                ClearTextOnFocus = false,
                FontFace = font(Enum.FontWeight.Medium),
                PlaceholderText = "Filter supported games...",
                PlaceholderColor3 = Color3.fromRGB(125, 130, 148),
                Text = "",
                TextColor3 = WHITE,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 895,
            }, modalData.gameSearchHolder)

            gameSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
                local query = string.lower(gameSearchBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
                local shown = 0
                for _, gr in ipairs(modalData.gameRows) do
                    if gr.row and gr.row.Parent then
                        local match = (query == "") or (string.find(string.lower(gr.name or ""), query, 1, true) ~= nil)
                        gr.row.Visible = match
                        if match then shown += 1 end
                    end
                end
                if modalData.suppTitleLabel and modalData.suppTitleLabel.Parent then
                    modalData.suppTitleLabel.Text = query == ""
                        and ("Supported Games (" .. tostring(#gamesList) .. ")")
                        or ("Supported Games (" .. tostring(shown) .. " / " .. tostring(#gamesList) .. ")")
                end
            end)

            local gamesContainer = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 3,
                ZIndex = 894,
            }, modalSupportedCard)

            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 5),
            }, gamesContainer)

            for idx, gInfo in ipairs(gamesList) do
                local placeMatch = gInfo.PlaceId and game.PlaceId == gInfo.PlaceId
                if gInfo.PlaceIds then
                    for _, placeId in ipairs(gInfo.PlaceIds) do
                        if game.PlaceId == placeId then placeMatch = true break end
                    end
                end
                local isCurrent = gInfo.IsUniversal or (gInfo.UniverseId and game.GameId == gInfo.UniverseId) or placeMatch
                local gRow = new("Frame", {
                    BackgroundColor3 = isCurrent
                        and (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(genv.accent or Color3.fromRGB(168, 85, 247), 0.14)
                        or (genv.uicontainer or Color3.fromRGB(20, 21, 28)):lerp(WHITE, 0.035),
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, 0, 0, 38),
                    LayoutOrder = isCurrent and 0 or idx,
                    ZIndex = 894,
                }, gamesContainer)
                corner(gRow, 7)
                local gRowStrk = stroke(gRow, isCurrent and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.uiline or Color3.fromRGB(38, 40, 50)), 1, isCurrent and 0.22 or 0.55)
                if isCurrent then
                    local curStripe = new("Frame", {
                        Name = "ActiveStripe",
                        Size = UDim2.new(0, 3, 1, -12),
                        Position = UDim2.new(0, 3, 0, 6),
                        BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                        BorderSizePixel = 0,
                        ZIndex = 896,
                    }, gRow)
                    corner(curStripe, 2)
                    table.insert(modalData.accentStripes, curStripe)
                else
                    gRow.MouseEnter:Connect(function()
                        local cC = genv.uicontainer or Color3.fromRGB(24, 25, 33)
                        local cA = genv.accent or Color3.fromRGB(168, 85, 247)
                        local cL = genv.uiline or Color3.fromRGB(38, 40, 50)
                        TweenService:Create(gRow, TweenInfo.new(0.15), {BackgroundColor3 = cC:lerp(WHITE, 0.07)}):Play()
                        if gRowStrk then TweenService:Create(gRowStrk, TweenInfo.new(0.15), {Color = cA:lerp(cL, 0.45), Transparency = 0.35}):Play() end
                    end)
                    gRow.MouseLeave:Connect(function()
                        local cC = genv.uicontainer or Color3.fromRGB(24, 25, 33)
                        local cL = genv.uiline or Color3.fromRGB(38, 40, 50)
                        TweenService:Create(gRow, TweenInfo.new(0.18), {BackgroundColor3 = cC:lerp(WHITE, 0.035)}):Play()
                        if gRowStrk then TweenService:Create(gRowStrk, TweenInfo.new(0.18), {Color = cL, Transparency = 0.55}):Play() end
                    end)
                end

                local thumbStrk
                if gInfo.IsUniversal then
                    local gThumbBox = new("Frame", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, isCurrent and 10 or 8, 0.5, 0),
                        Size = UDim2.new(0, 26, 0, 26),
                        BackgroundColor3 = Color3.fromRGB(15, 16, 22),
                        BorderSizePixel = 0,
                        ZIndex = 895,
                    }, gRow)
                    corner(gThumbBox, 6)
                    thumbStrk = stroke(gThumbBox, isCurrent and (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(genv.uiline or Color3.fromRGB(44, 46, 58), 0.4) or (genv.uiline or Color3.fromRGB(44, 46, 58)), 1, 0.5)
                    local gThumb = new("ImageLabel", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.new(0, 16, 0, 16),
                        BackgroundTransparency = 1,
                        Image = "rbxassetid://85678543701264",
                        ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                        ZIndex = 896,
                    }, gThumbBox)
                    modalData.universalThumb = gThumb
                    gThumb:SetAttribute("IsUniversalThumb", true)
                    table.insert(genv.UIElements, gThumb)
                else
                    local thumbUri = (gInfo.UniverseId and gInfo.UniverseId > 0)
                        and ("rbxthumb://type=GameIcon&id=" .. tostring(gInfo.UniverseId) .. "&w=150&h=150")
                        or ("rbxthumb://type=AutoGameIcon&id=" .. tostring(gInfo.PlaceId) .. "&w=150&h=150")
                    local gThumb = new("ImageLabel", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, isCurrent and 10 or 8, 0.5, 0),
                        Size = UDim2.new(0, 26, 0, 26),
                        BackgroundColor3 = Color3.fromRGB(15, 16, 22),
                        BorderSizePixel = 0,
                        Image = thumbUri,
                        ImageColor3 = WHITE,
                        ZIndex = 895,
                    }, gRow)
                    corner(gThumb, 6)
                    thumbStrk = stroke(gThumb, isCurrent and (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(genv.uiline or Color3.fromRGB(44, 46, 58), 0.4) or (genv.uiline or Color3.fromRGB(44, 46, 58)), 1, 0.5)
                end

                new("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, isCurrent and 42 or 40, 0, 4),
                    Size = UDim2.new(1, isCurrent and -138 or -50, 0, 15),
                    FontFace = font(Enum.FontWeight.Bold),
                    TextColor3 = WHITE,
                    TextSize = 11,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = gInfo.Name,
                    ZIndex = 895,
                }, gRow)

                local playText = gInfo.IsUniversal and "<font color=\"#4ade80\">●</font> Universal active" or string.format("<font color=\"#4ade80\">●</font> %s playing", formatCount(gInfo.Playing))
                local gPlayingLabel = new("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, isCurrent and 42 or 40, 0, 19),
                    Size = UDim2.new(1, isCurrent and -138 or -50, 0, 14),
                    FontFace = font(Enum.FontWeight.Medium),
                    TextColor3 = Color3.fromRGB(150, 155, 170),
                    TextSize = 10,
                    RichText = true,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = playText,
                    ZIndex = 895,
                }, gRow)

                if not gInfo.IsUniversal then
                    table.insert(supportedGamesListeners, function()
                        if gPlayingLabel and gPlayingLabel.Parent then
                            gPlayingLabel.Text = string.format("<font color=\"#4ade80\">●</font> %s playing", formatCount(gInfo.Playing))
                        end
                    end)
                end

                if isCurrent then
                    local activeBadge = new("Frame", {
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.new(1, -7, 0.5, 0),
                        Size = UDim2.new(0, 82, 0, 22),
                        BackgroundColor3 = (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(genv.uicontainer or Color3.fromRGB(24, 25, 33), 0.58),
                        BorderSizePixel = 0,
                        ZIndex = 895,
                    }, gRow)
                    corner(activeBadge, 6)
                    local badgeStrk = stroke(activeBadge, genv.accent or Color3.fromRGB(168, 85, 247), 1, 0.18)
                    local badgeDot = new("Frame", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, 8, 0.5, 0),
                        Size = UDim2.new(0, 6, 0, 6),
                        BackgroundColor3 = Color3.fromRGB(74, 222, 128),
                        BorderSizePixel = 0,
                        ZIndex = 896,
                    }, activeBadge)
                    corner(badgeDot, 3)
                    new("TextLabel", {
                        BackgroundTransparency = 1,
                        Position = UDim2.new(0, 18, 0, 0),
                        Size = UDim2.new(1, -22, 1, 0),
                        FontFace = font(Enum.FontWeight.Bold),
                        TextColor3 = WHITE,
                        TextSize = 9,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        Text = "Active Now",
                        ZIndex = 896,
                    }, activeBadge)
                    table.insert(modalData.gameRows, {
                        row = gRow,
                        rowStrk = gRowStrk,
                        thumbStrk = thumbStrk,
                        activeBadge = activeBadge,
                        badgeStrk = badgeStrk,
                        isCurrent = true,
                        name = gInfo.Name,
                    })
                else
                    table.insert(modalData.gameRows, {
                        row = gRow,
                        rowStrk = gRowStrk,
                        thumbStrk = thumbStrk,
                        isCurrent = false,
                        name = gInfo.Name,
                    })
                end
            end
        end

        do
            local modalGameCard = new("Frame", {
                Name = "GameCard",
                BackgroundColor3 = Color3.fromRGB(24, 25, 33),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 3,
                ZIndex = 893,
            }, modalScroll)
            corner(modalGameCard, 10)
            modalData.gameCard = modalGameCard
            modalData.gameStroke = stroke(modalGameCard, genv.uiline or Color3.fromRGB(36, 38, 48), 1, 0.5)
            local modalGameCardGradient = new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
            }, modalGameCard)
            table.insert(modalData.cardGradients, modalGameCardGradient)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 9),
                PaddingBottom = UDim.new(0, 9),
                PaddingLeft = UDim.new(0, 11),
                PaddingRight = UDim.new(0, 11),
            }, modalGameCard)

            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 7),
            }, modalGameCard)

            local gameTitleRow = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                LayoutOrder = 1,
                ZIndex = 894,
            }, modalGameCard)
            modalData.gameHeaderIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 13, 0, 13),
                BackgroundTransparency = 1,
                Image = "rbxassetid://106482186851411",
                ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                ZIndex = 894,
            }, gameTitleRow)
            modalData.gameHeaderIcon.ImageTransparency = 1
            modalData.gameHeaderGlyph = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 14, 0, 16),
                BackgroundTransparency = 1, FontFace = font(Enum.FontWeight.Bold), Text = "◈", TextSize = 14,
                TextColor3 = genv.accent or Color3.fromRGB(168, 85, 247), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 895,
            }, gameTitleRow)
            new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 18, 0.5, 0),
                Size = UDim2.new(1, -18, 1, 0),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Game & Server Details",
                ZIndex = 894,
            }, gameTitleRow)

            local gameInfoRow = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 42),
                LayoutOrder = 2,
                ZIndex = 894,
            }, modalGameCard)

            local modalGameIcon = new("ImageLabel", {
                Name = "GameThumbnail",
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 38, 0, 38),
                BackgroundColor3 = Color3.fromRGB(18, 19, 25),
                BorderSizePixel = 0,
                Image = detectedGameIcon,
                ZIndex = 895,
            }, gameInfoRow)
            corner(modalGameIcon, 8)
            stroke(modalGameIcon, genv.uiline or Color3.fromRGB(44, 46, 58), 1, 0.5)
            modalData.gameIcon = modalGameIcon

            local modalGameTitle = new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 46, 0, 4),
                Size = UDim2.new(1, -165, 0, 16),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 12,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = detectedGameName,
                ZIndex = 895,
            }, gameInfoRow)
            modalData.gameTitle = modalGameTitle

            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 46, 0, 22),
                Size = UDim2.new(1, -165, 0, 14),
                FontFace = font(Enum.FontWeight.Regular),
                TextColor3 = Color3.fromRGB(150, 154, 168),
                TextSize = 10,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "Place: " .. tostring(game.PlaceId) .. "  •  Job: " .. string.sub(game.JobId, 1, 8) .. "...",
                ZIndex = 895,
            }, gameInfoRow)

            local plrBadge = new("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.new(0, 100, 0, 24),
                BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.08),
                BorderSizePixel = 0,
                ZIndex = 895,
            }, gameInfoRow)
            modalData.plrBadge = plrBadge
            corner(plrBadge, 6)
            local plrBadgeStroke = stroke(plrBadge, genv.uiline or Color3.fromRGB(65, 68, 84), 1, 0.28)
            new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
            }, plrBadge)
            modalData.plrBadgeStroke = plrBadgeStroke

            local modalPlrCount = new("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 1, 0),
                FontFace = font(Enum.FontWeight.Medium),
                TextColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Center,
                Text = tostring(#Players:GetPlayers()) .. "/" .. tostring(Players.MaxPlayers) .. " Players",
                ZIndex = 896,
            }, plrBadge)
            modalData.plrCount = modalPlrCount

            table.insert(gameNameListeners, function(name, icon)
                if modalGameTitle and modalGameTitle.Parent then
                    modalGameTitle.Text = name
                end
                if modalGameIcon and modalGameIcon.Parent and icon then
                    modalGameIcon.Image = icon
                end
            end)

            local gameActionsRow = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 26),
                LayoutOrder = 3,
                ZIndex = 894,
            }, modalGameCard)
            new("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 6),
            }, gameActionsRow)

            local function createActionButton(order, text, iconId, callback)
                local btn = new("TextButton", {
                    BackgroundColor3 = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.06),
                    BorderSizePixel = 0,
                    AutoButtonColor = false,
                    Size = UDim2.new(0.333, -4, 1, 0),
                    Text = "",
                    LayoutOrder = order,
                    ZIndex = 895,
                }, gameActionsRow)
                corner(btn, 6)
                local btnStrk = stroke(btn, genv.uiline or Color3.fromRGB(65, 68, 84), 1, 0.28)

                local btnIcon = new("ImageLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 8, 0.5, 0),
                    Size = UDim2.new(0, 11, 0, 11),
                    BackgroundTransparency = 1,
                    Image = iconId,
                    ImageColor3 = Color3.fromRGB(180, 182, 195),
                    ZIndex = 896,
                }, btn)

                new("TextLabel", {
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 22, 0.5, 0),
                    Size = UDim2.new(1, -24, 1, 0),
                    FontFace = font(Enum.FontWeight.Medium),
                    TextColor3 = WHITE,
                    TextSize = 10,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = text,
                    ZIndex = 896,
                }, btn)

                btn.MouseEnter:Connect(function()
                    local hoverCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.12)
                    TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = hoverCol}):Play()
                    if btnStrk then TweenService:Create(btnStrk, TweenInfo.new(0.15), {Color = genv.accent or Color3.fromRGB(168, 85, 247)}):Play() end
                    TweenService:Create(btnIcon, TweenInfo.new(0.15), {ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
                end)
                btn.MouseLeave:Connect(function()
                    local baseCol = (genv.uicontainer or Color3.fromRGB(24, 25, 33)):lerp(WHITE, 0.06)
                    TweenService:Create(btn, TweenInfo.new(0.2), {BackgroundColor3 = baseCol}):Play()
                    if btnStrk then TweenService:Create(btnStrk, TweenInfo.new(0.2), {Color = genv.uiline or Color3.fromRGB(44, 46, 58)}):Play() end
                    TweenService:Create(btnIcon, TweenInfo.new(0.2), {ImageColor3 = Color3.fromRGB(180, 182, 195)}):Play()
                end)
                bindTap(btn, callback)
                table.insert(modalData.actionButtons, {btn = btn, btnStrk = btnStrk, icon = btnIcon})
                return btn
            end

            createActionButton(1, "Rejoin", "rbxassetid://138133190015277", function()
                if #Players:GetPlayers() <= 1 or game.JobId == "" then
                    TeleportService:Teleport(game.PlaceId, LocalPlayer)
                else
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
                end
            end)

            local serverHopBusy = false
            createActionButton(2, "Server Hop", "rbxassetid://114238209622913", function()
                if serverHopBusy then return end
                serverHopBusy = true
                task.spawn(function()
                    local ok, result = pcall(function()
                        local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Desc&limit=100"
                        if httpRequest then
                            local res = httpRequest({Url = url, Method = "GET"})
                            local body = res and (res.Body or res.body)
                            return body and HttpService:JSONDecode(body) or nil
                        elseif hasHttpGet then
                            return HttpService:JSONDecode(game:HttpGet(url))
                        end
                        return nil
                    end)
                    if ok and result and result.data then
                        local candidates = {}
                        for _, s in ipairs(result.data) do
                            if type(s) == "table" and s.id ~= game.JobId and s.playing < s.maxPlayers then
                                table.insert(candidates, s)
                            end
                        end
                        if #candidates > 0 then
                            local target = candidates[math.random(1, #candidates)]
                            pcall(function()
                                TeleportService:TeleportToPlaceInstance(game.PlaceId, target.id, LocalPlayer)
                            end)
                            task.delay(3, function() serverHopBusy = false end)
                            return
                        end
                    end
                    pcall(function()
                        TeleportService:Teleport(game.PlaceId, LocalPlayer)
                    end)
                    task.delay(3, function() serverHopBusy = false end)
                end)
            end)

            createActionButton(3, "Copy Job ID", "rbxassetid://78979572434545", function()
                if copyclipboard then pcall(copyclipboard, game.JobId) end
                Library:Notify({
                    Title = "Job ID Copied",
                    Content = "Copied server Job ID to clipboard",
                    Duration = 3,
                    Type = "Success",
                })
            end)
        end

        do
            local modalPerfCard = new("Frame", {
                Name = "PerfCard",
                BackgroundColor3 = Color3.fromRGB(24, 25, 33),
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                LayoutOrder = 4,
                ZIndex = 893,
            }, modalScroll)
            corner(modalPerfCard, 10)
            modalData.perfCard = modalPerfCard
            modalData.perfStroke = stroke(modalPerfCard, genv.uiline or Color3.fromRGB(36, 38, 48), 1, 0.5)
            local modalPerfCardGradient = new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 210, 228)),
            }, modalPerfCard)
            table.insert(modalData.cardGradients, modalPerfCardGradient)
            new("UIPadding", {
                PaddingTop = UDim.new(0, 9),
                PaddingBottom = UDim.new(0, 9),
                PaddingLeft = UDim.new(0, 11),
                PaddingRight = UDim.new(0, 11),
            }, modalPerfCard)

            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 7),
            }, modalPerfCard)

            local perfTitleRow = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 16),
                LayoutOrder = 1,
                ZIndex = 894,
            }, modalPerfCard)
            modalData.perfHeaderIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 13, 0, 13),
                BackgroundTransparency = 1,
                Image = "rbxassetid://94212016861936",
                ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                ZIndex = 894,
            }, perfTitleRow)
            new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 18, 0.5, 0),
                Size = UDim2.new(1, -18, 1, 0),
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = WHITE,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "System Performance",
                ZIndex = 894,
            }, perfTitleRow)

            local perfGrid = new("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 48),
                LayoutOrder = 2,
                ZIndex = 894,
            }, modalPerfCard)
            new("UIGridLayout", {
                CellPadding = UDim2.fromOffset(6, 0),
                CellSize = UDim2.new(0.25, -5, 1, 0),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, perfGrid)

            local function createMetricTile(order, iconId, labelText, defaultVal)
                local tile = new("Frame", {
                    BackgroundColor3 = Color3.fromRGB(28, 30, 40),
                    BorderSizePixel = 0,
                    LayoutOrder = order,
                    ZIndex = 895,
                }, perfGrid)
                corner(tile, 8)
                local tileStrk = stroke(tile, genv.uiline or Color3.fromRGB(40, 42, 54), 1, 0.6)
                local tileIcon = new("ImageLabel", {
                    Position = UDim2.new(0, 6, 0, 6),
                    Size = UDim2.new(0, 12, 0, 12),
                    BackgroundTransparency = 1,
                    Image = iconId,
                    ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                    ZIndex = 896,
                }, tile)
                new("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, 22, 0, 6),
                    Size = UDim2.new(1, -24, 0, 12),
                    FontFace = font(Enum.FontWeight.Regular),
                    TextColor3 = Color3.fromRGB(150, 154, 168),
                    TextSize = 9,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = labelText,
                    ZIndex = 896,
                }, tile)
                local valLabel = new("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, 6, 0, 20),
                    Size = UDim2.new(1, -12, 0, 22),
                    FontFace = font(Enum.FontWeight.Bold),
                    TextColor3 = WHITE,
                    TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    Text = defaultVal,
                    ZIndex = 896,
                }, tile)
                table.insert(modalData.metricTiles, {tile = tile, stroke = tileStrk, icon = tileIcon, label = valLabel})
                return valLabel
            end

            modalData.pingVal = createMetricTile(1, "rbxassetid://7743878148", "Ping", "0 ms")
            modalData.fpsVal = createMetricTile(2, "rbxassetid://110273524101447", "FPS", "60 fps")
            modalData.memVal = createMetricTile(3, "rbxassetid://77549309870247", "Memory", "0 MB")
            createMetricTile(4, "rbxassetid://138635884129147", "Executor", (identifyexecutor and identifyexecutor()) or "Potassium")
        end
    end
    modalData.initModal()
    function Library:OpenSupportedGames()
        syncSupportedGamesFromLoader()
        if openInfoModal then
            openInfoModal()
        end
        task.delay(0.08, function()
            if modalData.modalScroll and modalData.supportedCard and modalData.modalScroll.Parent then
                local offsetY = math.max(0, modalData.supportedCard.AbsolutePosition.Y - modalData.modalScroll.AbsolutePosition.Y + modalData.modalScroll.CanvasPosition.Y - 4)
                TweenService:Create(modalData.modalScroll, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                    CanvasPosition = Vector2.new(0, offsetY)
                }):Play()
            end
        end)
    end
    Library.WindowController = {}
    Library.Tab = {}
    Library.AllTabs = {}
    Library._tabCount = 0
    do
        local preSearchTab = nil
        local function applyGlobalSearch(rawQuery)
            local q = string.lower((tostring(rawQuery or "")):match("^%s*(.-)%s*$") or "")
            if Library.ClearSearchBtn then
                Library.ClearSearchBtn.Visible = (q ~= "")
            end
            if q == "" then
                for _, tEntry in ipairs(Library.AllTabs) do
                    if tEntry.tab then tEntry.tab.Visible = true end
                    if tEntry.items then
                        for _, item in ipairs(tEntry.items) do
                            item.hidden = false
                        end
                    end
                    if tEntry.relayout then tEntry.relayout(false) end
                end
                if preSearchTab and preSearchTab.tab and preSearchTab.tab.Parent then
                    Library.Tab.open_tab(preSearchTab)
                elseif Library.Tab.current_tab and Library.Tab.current_tab.tabModule and Library.Tab.current_tab.tabModule.relayout then
                    Library.Tab.current_tab.tabModule:relayout(false)
                end
                preSearchTab = nil
                return
            end
            if not preSearchTab then
                preSearchTab = Library.Tab.current_tab
            end
            local firstMatchTab = nil
            local currentTabMatches = false
            for _, tEntry in ipairs(Library.AllTabs) do
                local matches = 0
                if tEntry.items then
                    for _, item in ipairs(tEntry.items) do
                        local matched = (item.searchName ~= "" and string.find(item.searchName, q, 1, true) ~= nil)
                        if not matched and Library.MultiLanguageEnabled and item.obj and item.obj.Parent then
                            for _, desc in ipairs(item.obj:GetDescendants()) do
                                if (desc:IsA("TextLabel") or desc:IsA("TextButton")) and desc.Text ~= "" then
                                    if string.find(string.lower(desc.Text), q, 1, true) ~= nil then
                                        matched = true
                                        break
                                    end
                                end
                            end
                        end
                        item.hidden = not matched
                        if matched then
                            matches += 1
                        end
                    end
                end
                if tEntry.relayout then tEntry.relayout(false) end
                if tEntry.tab then
                    tEntry.tab.Visible = (matches > 0)
                end
                if matches > 0 then
                    if not firstMatchTab then
                        firstMatchTab = tEntry
                    end
                    if Library.Tab.current_tab and Library.Tab.current_tab.tab == tEntry.tab then
                        currentTabMatches = true
                    end
                end
            end
            if not currentTabMatches and firstMatchTab then
                Library.Tab.open_tab(firstMatchTab)
            end
        end
        Library.ApplyGlobalSearch = applyGlobalSearch
        if Library.GlobalSearchBox then
            Library.GlobalSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
                applyGlobalSearch(Library.GlobalSearchBox.Text)
            end)
        end
    end

    function Library.Tab.open_tab(selfOrData, tabData)
        local data = (type(selfOrData) == "table" and (selfOrData.section or selfOrData.tab)) and selfOrData or tabData
        if not data then return end
        if Library.OpenDropdown and Library.OpenDropdown.close then
            pcall(function() Library.OpenDropdown:close() end)
            Library.OpenDropdown = nil
        end
        Library.Tab.current_tab = data
        if Library.ClearSeeThroughTab then
            pcall(Library.ClearSeeThroughTab)
        end
        for _, object in ipairs(Container:GetChildren()) do
            local objName = object.Name
            if objName == "ItemsSection" or objName == "StickyLeft" or objName == "StickyRight" or objName == "StickyMerge" or objName == "ColorPalette" then
                object.Visible = false
            end
        end
        if data.section then
            data.section.Visible = true
            if data.tabModule and data.tabModule.relayout then
                task.defer(function()
                    data.tabModule:relayout(false)
                end)
            end
        end

        if data.tab then
            TweenService:Create(data.tab.Fill, TweenInfo.new(0.3), {BackgroundTransparency = 0}):Play()
            if data.tab:FindFirstChild("ActiveBar") then
                TweenService:Create(data.tab.ActiveBar, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                    Size = UDim2.new(0, 3, 0, 18),
                    BackgroundTransparency = 0,
                }):Play()
            end
            if data.tab:FindFirstChild("TextLabel") then
                local isPremiumTab = data.tab:GetAttribute("MoondietyPremiumTab") == true
                data.tab.TextLabel.TextColor3 = WHITE
                data.tab.TextLabel.FontFace = font(Enum.FontWeight.Bold)
                TweenService:Create(data.tab.TextLabel, TweenInfo.new(0.25), {TextTransparency = 0, Position = UDim2.new(0, data.isCreatorMiniTab and 29 or 35, 0.5, 0)}):Play()
            end
            if data.tab:FindFirstChild("Logo") then
                data.tab.Logo.ImageColor3 = WHITE
                TweenService:Create(data.tab.Logo, TweenInfo.new(0.25), {ImageTransparency = 0, Position = UDim2.new(0, data.isCreatorMiniTab and 11 or 12, 0.5, 0)}):Play()
            end
            if data.isCreatorMiniTab then
                local miniStroke = data.tab:FindFirstChildOfClass("UIStroke")
                if miniStroke then
                    TweenService:Create(miniStroke, TweenInfo.new(0.2), {Transparency = 0.3}):Play()
                end
            end
            for _, object in tabs:GetChildren() do
                if object.Name == "CreatorMiniTab" and object ~= data.tab then
                    local baseMiniBg = genv.tabcolor or Color3.fromRGB(27, 28, 33)
                    TweenService:Create(object, TweenInfo.new(0.25), {BackgroundColor3 = baseMiniBg}):Play()
                    if object:FindFirstChild("Fill") then
                        TweenService:Create(object.Fill, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
                    end
                    if object:FindFirstChild("ActiveBar") then
                        TweenService:Create(object.ActiveBar, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                            Size = UDim2.new(0, 3, 0, 6),
                            BackgroundTransparency = 1,
                        }):Play()
                    end
                    if object:FindFirstChild("TextLabel") then
                        object.TextLabel.TextColor3 = Color3.fromRGB(254, 243, 199)
                        object.TextLabel.FontFace = font(Enum.FontWeight.SemiBold)
                        TweenService:Create(object.TextLabel, TweenInfo.new(0.25), {TextTransparency = 0.08, Position = UDim2.new(0, 26, 0.5, 0)}):Play()
                    end
                    if object:FindFirstChild("Logo") then
                        object.Logo.ImageColor3 = Color3.fromRGB(251, 191, 36)
                        TweenService:Create(object.Logo, TweenInfo.new(0.25), {ImageTransparency = 0, Position = UDim2.new(0, 8, 0.5, 0)}):Play()
                    end
                    local miniStroke = object:FindFirstChildOfClass("UIStroke")
                    if miniStroke then
                        TweenService:Create(miniStroke, TweenInfo.new(0.2), {Transparency = 0.65}):Play()
                    end
                elseif object.Name == "Tab" and object ~= data.tab then
                    TweenService:Create(object, TweenInfo.new(0.25), {BackgroundColor3 = genv.tabcolor or Color3.fromRGB(27, 28, 33)}):Play()
                    TweenService:Create(object.Fill, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
                    if object:FindFirstChild("ActiveBar") then
                        TweenService:Create(object.ActiveBar, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                            Size = UDim2.new(0, 3, 0, 6),
                            BackgroundTransparency = 1,
                        }):Play()
                    end
                    if object:FindFirstChild("TextLabel") then
                        local isPremiumTab = object:GetAttribute("MoondietyPremiumTab") == true
                        object.TextLabel.TextColor3 = isPremiumTab and WHITE or Color3.fromRGB(150, 155, 170)
                        object.TextLabel.FontFace = font(isPremiumTab and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
                        TweenService:Create(object.TextLabel, TweenInfo.new(0.25), {TextTransparency = isPremiumTab and 0.2 or 0.55, Position = UDim2.new(0, 32, 0.5, 0)}):Play()
                    end
                    if object:FindFirstChild("Logo") then
                        object.Logo.ImageColor3 = Color3.fromRGB(150, 155, 170)
                        TweenService:Create(object.Logo, TweenInfo.new(0.25), {ImageTransparency = 0.55, Position = UDim2.new(0, 8, 0.5, 0)}):Play()
                    end
                end
            end
        end
    end

    function Library.Tab.create_tab(selfOrName, nameOrIcon, iconId)
        local name, rawIcon
        local cfgTable = (type(selfOrName) == "table" and type(selfOrName.name) == "string" and selfOrName) or (type(nameOrIcon) == "table" and type(nameOrIcon.name) == "string" and nameOrIcon) or nil
        if type(selfOrName) == "table" and type(selfOrName.name) == "string" then
            name = selfOrName.name
            rawIcon = selfOrName.icon
        elseif type(nameOrIcon) == "table" and type(nameOrIcon.name) == "string" then
            name = nameOrIcon.name
            rawIcon = nameOrIcon.icon
        else
            name = (type(selfOrName) == "string") and selfOrName or nameOrIcon
            rawIcon = (type(selfOrName) == "string") and nameOrIcon or iconId
        end
        local resolvedIcon = rawIcon
        if resolvedIcon and Library.Icons and Library.Icons[resolvedIcon] then
            resolvedIcon = Library.Icons[resolvedIcon]
        end
        local hasIcon = resolvedIcon and tostring(resolvedIcon) ~= "" and tostring(resolvedIcon) ~= "0"
        local normalizedTabName = (type(name) == "string") and string.lower(name) or ""
        local isBuiltinSettings = (cfgTable and cfgTable.isBuiltinSettingsTab == true)
        if normalizedTabName == "keybinds & hud" or normalizedTabName == "keybinds" then
            return Library:MakeNoOpTabStub()
        end
        if (not isBuiltinSettings) and (normalizedTabName == "settings" or normalizedTabName == "ui settings") and Library.BuiltinSettingsTab then
            return Library:MakeSettingsProxy(Library.BuiltinSettingsTab)
        end
        local isPremTab = (cfgTable and (cfgTable.premium == true or cfgTable.is_premium == true or cfgTable.premium_only == true))
            or normalizedTabName == "premium" or normalizedTabName == "exclusive" or normalizedTabName == "pro"
        local iconImage = ""
        if hasIcon then
            local raw = tostring(resolvedIcon)
            if raw:find("rbxassetid://") or raw:find("rbxasset://") or raw:find("http://") or raw:find("https://") then
                iconImage = raw
            else
                iconImage = "rbxassetid://" .. raw
            end
        end
        local isMiniBanner = (cfgTable and cfgTable.isCreatorMiniTab == true)
        local tabBtn = new("TextButton", {
            Name = isMiniBanner and "CreatorMiniTab" or "Tab",
            LayoutOrder = isMiniBanner and -10 or (isBuiltinSettings and 9999 or (Library._tabCount + 1)),
            BackgroundColor3 = genv.tabcolor or Color3.fromRGB(27, 28, 33),
            BorderSizePixel = 0,
            Size = UDim2.new(1, -8, 0, isMiniBanner and 30 or 36),
            ZIndex = 2,
            AutoButtonColor = false,
            Text = "",
        }, tabs)
        table.insert(genv.UIElements, tabBtn)
        tabBtn.ClipsDescendants = true
        corner(tabBtn, 10)
        tabBtn:SetAttribute("MoondietyPremiumTab", isPremTab == true)
        local premiumTabStroke
        if isMiniBanner then
            premiumTabStroke = stroke(tabBtn, Color3.fromRGB(251, 191, 36), 1, 0.65)
        elseif isPremTab then
            premiumTabStroke = stroke(tabBtn, genv.accent or Color3.fromRGB(168, 85, 247), 1.25, 0.12)
        end
        local tabScale = new("UIScale", {Scale = 1}, tabBtn)
        pill(new("Frame", {
            Name = "ActiveBar",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 3, 0.5, 0),
            Size = UDim2.new(0, 3, 0, 6),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 5,
        }, tabBtn))

        local Logo = new("ImageLabel", {
            Name = "Logo",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 8, 0.5, 0),
            Size = UDim2.new(0, isMiniBanner and 14 or 16, 0, isMiniBanner and 14 or 16),
            BackgroundTransparency = 1,
            Image = iconImage,
            ImageColor3 = isMiniBanner and Color3.fromRGB(251, 191, 36) or Color3.fromRGB(150, 155, 170),
            ImageTransparency = isMiniBanner and 0 or 0.55,
            Visible = hasIcon,
            ZIndex = 4,
        }, tabBtn)

        local tabTextRightPad = 0
        local TabText = new("TextLabel", {
            Name = "TextLabel",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = hasIcon and UDim2.new(0, isMiniBanner and 26 or 32, 0.5, 0) or UDim2.new(0, 12, 0.5, 0),
            Size = hasIcon and UDim2.new(1, -(isMiniBanner and 30 or 40) - tabTextRightPad, 0, isMiniBanner and 12 or 14) or UDim2.new(1, -24 - tabTextRightPad, 0, 14),
            BackgroundTransparency = 1,
            FontFace = font((isMiniBanner or isPremTab) and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
            Text = name,
            TextColor3 = isMiniBanner and Color3.fromRGB(254, 243, 199) or (isPremTab and WHITE or Color3.fromRGB(150, 155, 170)),
            TextScaled = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTransparency = isMiniBanner and 0.08 or (isPremTab and 0.2 or 0.55),
            ZIndex = 4,
        }, tabBtn)



        local Fill = new("Frame", {
            Name = "Fill",
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 2,
        }, tabBtn)
        corner(Fill, 10)

        local gradient = new("UIGradient", {
            Name = "tabselectedcolor",
            Color = genv.tabselectedcolor,
            Rotation = 20,
        }, Fill)
        table.insert(genv.UIElements, gradient)

        local itemsSection = new("ScrollingFrame", {
            Name = "ItemsSection",
            Active = true,
            ScrollingEnabled = true,
            ClipsDescendants = true,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(0.238, 0, 0, 60),
            Size = UDim2.new(0.722, 0, 1, -68),
            ScrollBarThickness = 0,
            ScrollBarImageTransparency = 1,
            VerticalScrollBarInset = Enum.ScrollBarInset.None,
            VerticalScrollBarPosition = Enum.VerticalScrollBarPosition.Right,
            ElasticBehavior = Enum.ElasticBehavior.Never,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            Visible = false,
        }, Container)
        table.insert(allItemSections, itemsSection)

        local customScrollBar = new("Frame", {
            Name = "CustomScrollBar",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(0.988, 0, 0, 60),
            Size = UDim2.new(0, 14, 1, -68),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 80,
            Visible = false,
        }, Container)

        local upArrowBtn = new("TextButton", {
            Name = "ScrollBtn",
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(1, 0, 0, 14),
            BackgroundColor3 = genv.uicontainer or Color3.fromRGB(24, 25, 30),
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 81,
        }, customScrollBar)
        corner(upArrowBtn, 3)
        table.insert(genv.UIElements, upArrowBtn)

        local upArrowIcon = new("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 8, 0, 8),
            Rotation = 180,
            BackgroundTransparency = 1,
            Image = "rbxassetid://10709790948",
            ImageColor3 = Color3.fromRGB(150, 155, 175),
            ZIndex = 82,
        }, upArrowBtn)

        local downArrowBtn = new("TextButton", {
            Name = "ScrollBtn",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 0, 1, 0),
            Size = UDim2.new(1, 0, 0, 14),
            BackgroundColor3 = genv.uicontainer or Color3.fromRGB(24, 25, 30),
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 81,
        }, customScrollBar)
        corner(downArrowBtn, 3)
        table.insert(genv.UIElements, downArrowBtn)

        local downArrowIcon = new("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 8, 0, 8),
            Rotation = 0,
            BackgroundTransparency = 1,
            Image = "rbxassetid://10709790948",
            ImageColor3 = Color3.fromRGB(150, 155, 175),
            ZIndex = 82,
        }, downArrowBtn)

        local scrollTrack = new("TextButton", {
            Name = "ScrollTrack",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 17),
            Size = UDim2.new(0, 4, 1, -34),
            BackgroundColor3 = genv.uicontainer or Color3.fromRGB(26, 27, 34),
            BackgroundTransparency = 0.3,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 81,
        }, customScrollBar)
        corner(scrollTrack, 2)
        table.insert(genv.UIElements, scrollTrack)

        local scrollThumb = new("Frame", {
            Name = "ScrollThumb",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 17),
            Size = UDim2.new(0, 6, 0, 30),
            BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
            BackgroundTransparency = 0.35,
            BorderSizePixel = 0,
            Active = true,
            ZIndex = 82,
        }, customScrollBar)
        corner(scrollThumb, 3)
        table.insert(genv.UIElements, scrollThumb)
        table.insert(allCustomScrollbars, {thumb = scrollThumb, track = scrollTrack, up = upArrowBtn, down = downArrowBtn})

        local function safeClamp(val, minVal, maxVal)
            if minVal > maxVal then minVal, maxVal = maxVal, minVal end
            if val < minVal then return minVal end
            if val > maxVal then return maxVal end
            return val
        end

        local function getScrollbarScale()
            local scale = Library.ContainerScale and Library.ContainerScale.Scale
            return math.max(tonumber(scale) or tonumber(Library.UIScale) or 1, 0.01)
        end

        local function getScrollMetrics()
            local canvasH = itemsSection.AbsoluteCanvasSize.Y
            local windowH = itemsSection.AbsoluteWindowSize.Y
            local maxScroll = math.max(0, canvasH - windowH)
            return canvasH, windowH, maxScroll
        end

        local function updateCustomScroll()
            if not itemsSection.Visible or Library.isAnimatingHide or Library.hidden then return end
            local uiScale = getScrollbarScale()
            local canvasH, windowH, maxScroll = getScrollMetrics()
            local trackH = (customScrollBar.AbsoluteSize.Y / uiScale) - 34

            if canvasH <= windowH or canvasH <= 0 or trackH <= 0 then
                scrollThumb.Visible = false
                scrollTrack.BackgroundTransparency = 0.8
                upArrowIcon.ImageTransparency = 0.6
                downArrowIcon.ImageTransparency = 0.6
                return
            end

            scrollThumb.Visible = true
            scrollTrack.BackgroundTransparency = 0.3
            upArrowIcon.ImageTransparency = 0
            downArrowIcon.ImageTransparency = 0

            local minThumb = math.min(20, trackH)
            local thumbH = safeClamp((windowH / canvasH) * trackH, minThumb, trackH)
            local progress = maxScroll > 0 and safeClamp(itemsSection.CanvasPosition.Y / maxScroll, 0, 1) or 0
            local thumbY = 17 + progress * math.max(0, trackH - thumbH)

            scrollThumb.Size = UDim2.new(0, 6, 0, thumbH)
            scrollThumb.Position = UDim2.new(0.5, 0, 0, thumbY)
        end

        itemsSection:GetPropertyChangedSignal("CanvasPosition"):Connect(updateCustomScroll)
        itemsSection:GetPropertyChangedSignal("CanvasSize"):Connect(updateCustomScroll)
        itemsSection:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updateCustomScroll)
        customScrollBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateCustomScroll)
        if Library.ContainerScale then
            Library.ContainerScale:GetPropertyChangedSignal("Scale"):Connect(updateCustomScroll)
        end
        itemsSection:GetPropertyChangedSignal("Visible"):Connect(function()
            customScrollBar.Visible = itemsSection.Visible
            if customScrollBar.Visible then updateCustomScroll() end
        end)

        upArrowBtn.MouseEnter:Connect(function()
            TweenService:Create(upArrowBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(36, 38, 48)}):Play()
            TweenService:Create(upArrowIcon, TweenInfo.new(0.15), {ImageColor3 = genv.accent or WHITE}):Play()
        end)
        upArrowBtn.MouseLeave:Connect(function()
            TweenService:Create(upArrowBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(24, 25, 30)}):Play()
            TweenService:Create(upArrowIcon, TweenInfo.new(0.2), {ImageColor3 = Color3.fromRGB(150, 155, 175)}):Play()
        end)
        bindTap(upArrowBtn, function()
            local curY = itemsSection.CanvasPosition.Y
            local newY = math.max(0, curY - 50)
            TweenService:Create(itemsSection, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                CanvasPosition = Vector2.new(itemsSection.CanvasPosition.X, newY)
            }):Play()
        end)

        downArrowBtn.MouseEnter:Connect(function()
            TweenService:Create(downArrowBtn, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(36, 38, 48)}):Play()
            TweenService:Create(downArrowIcon, TweenInfo.new(0.15), {ImageColor3 = genv.accent or WHITE}):Play()
        end)
        downArrowBtn.MouseLeave:Connect(function()
            TweenService:Create(downArrowBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(24, 25, 30)}):Play()
            TweenService:Create(downArrowIcon, TweenInfo.new(0.2), {ImageColor3 = Color3.fromRGB(150, 155, 175)}):Play()
        end)
        bindTap(downArrowBtn, function()
            local _, _, maxScroll = getScrollMetrics()
            local curY = itemsSection.CanvasPosition.Y
            local newY = math.min(maxScroll, curY + 50)
            TweenService:Create(itemsSection, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                CanvasPosition = Vector2.new(itemsSection.CanvasPosition.X, newY)
            }):Play()
        end)

        bindTap(scrollTrack, function(pos)
            local uiScale = getScrollbarScale()
            local trackH = (customScrollBar.AbsoluteSize.Y / uiScale) - 34
            local canH, winH, maxScroll = getScrollMetrics()
            if canH > winH and trackH > 0 then
                local relY = safeClamp((pos.Y - (customScrollBar.AbsolutePosition.Y + 17 * uiScale)) / uiScale, 0, trackH)
                local ratio = relY / trackH
                maxScroll = math.max(1, maxScroll)
                TweenService:Create(itemsSection, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    CanvasPosition = Vector2.new(itemsSection.CanvasPosition.X, ratio * maxScroll)
                }):Play()
            end
        end)

        customScrollBar.MouseEnter:Connect(function()
            TweenService:Create(scrollThumb, TweenInfo.new(0.15), {
                BackgroundTransparency = 0.1,
                Size = UDim2.new(0, 8, 0, scrollThumb.Size.Y.Offset),
            }):Play()
        end)
        customScrollBar.MouseLeave:Connect(function()
            TweenService:Create(scrollThumb, TweenInfo.new(0.25), {
                BackgroundTransparency = 0.35,
                Size = UDim2.new(0, 6, 0, scrollThumb.Size.Y.Offset),
            }):Play()
        end)

        local thumbDragging = false
        local dragStartY = 0
        local dragStartScrollY = 0
        scrollThumb.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                thumbDragging = true
                Library.dragging = false
                Library.drag_position = nil
                Library.start_position = nil
                dragStartY = input.Position.Y
                dragStartScrollY = itemsSection.CanvasPosition.Y
                local moveConn, endConn
                moveConn = UserInputService.InputChanged:Connect(function(moveInput)
                    if not thumbDragging then
                        if moveConn then moveConn:Disconnect() end
                        return
                    end
                    if moveInput.UserInputType == Enum.UserInputType.MouseMovement or moveInput.UserInputType == Enum.UserInputType.Touch then
                        local uiScale = getScrollbarScale()
                        local trackH = (customScrollBar.AbsoluteSize.Y / uiScale) - 34
                        local canH, winH, maxScroll = getScrollMetrics()
                        if canH > winH and trackH > 0 then
                            local minThumb = math.min(20, trackH)
                            local maxThumb = math.max(minThumb, trackH)
                            local thumbH = safeClamp((winH / canH) * trackH, minThumb, trackH)
                            local scrollableTrack = trackH - thumbH
                            if scrollableTrack > 0 then
                                local deltaY = (moveInput.Position.Y - dragStartY) / uiScale
                                maxScroll = math.max(1, maxScroll)
                                local deltaScroll = (deltaY / scrollableTrack) * maxScroll
                                itemsSection.CanvasPosition = Vector2.new(itemsSection.CanvasPosition.X, safeClamp(dragStartScrollY + deltaScroll, 0, maxScroll))
                            end
                        end
                    end
                end)
                endConn = UserInputService.InputEnded:Connect(function(endInput)
                    if endInput.UserInputType == Enum.UserInputType.MouseButton1 or endInput.UserInputType == Enum.UserInputType.Touch then
                        thumbDragging = false
                        if moveConn then moveConn:Disconnect() end
                        if endConn then endConn:Disconnect() end
                    end
                end)
            end
        end)

        local GAP = 6
        local LEFT_W = 0.48993
        local RIGHT_X = 0.51007
        local ItemsList = {}
        local SCROLL_TWEEN = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

        local function relayout(animate)
            local leftY, rightY = 2, 2
            local info = {}
            for _, e in ipairs(ItemsList) do
                if not e.hidden then
                    local t = {h = e.height}
                    if e.side == "right" then
                        t.pos = UDim2.new(RIGHT_X, 0, 0, rightY)
                        t.w = LEFT_W - 0.014
                        rightY = rightY + e.height + GAP
                    elseif e.side == "middle" then
                        local y = math.max(leftY, rightY)
                        t.pos = UDim2.new(0, 2, 0, y)
                        t.w   = 0.976
                        leftY = y + e.height + GAP
                        rightY = leftY
                    else
                        t.pos = UDim2.new(0, 2, 0, leftY)
                        t.w = LEFT_W - 0.004
                        leftY = leftY + e.height + GAP
                    end
                    info[e] = t
                end
            end

            local totalY = math.max(leftY, rightY) + 18
            local windowScale = getScrollbarScale()
            local windowH = itemsSection.AbsoluteWindowSize.Y / windowScale
            local maxScroll = math.max(0, totalY - windowH)
            local targetScroll = math.min(itemsSection.CanvasPosition.Y, maxScroll)
            local targetCanvas = UDim2.new(0, 0, 0, totalY)

            if animate then
                TweenService:Create(itemsSection, SCROLL_TWEEN, {
                    CanvasSize = targetCanvas,
                    CanvasPosition = Vector2.new(itemsSection.CanvasPosition.X, targetScroll)
                }):Play()
            else
                itemsSection.CanvasSize = targetCanvas
                itemsSection.CanvasPosition = Vector2.new(itemsSection.CanvasPosition.X, targetScroll)
            end

            for _, e in ipairs(ItemsList) do
                local t = info[e]
                if t then
                    e.obj.Visible = true
                    local size = UDim2.new(t.w, 0, 0, t.h)
                    if animate then
                        TweenService:Create(e.obj, SCROLL_TWEEN, {Position = t.pos, Size = size}):Play()
                    else
                        e.obj.Position = t.pos
                        e.obj.Size = size
                    end
                else
                    e.obj.Visible = false
                end
            end
        end

        local relayoutQueued = false
        local function registerItem(obj, side, height, searchName)
            local itemData = {
                obj = obj,
                side = side or "left",
                height = height or ELEMENT_HEIGHT,
                searchName = string.lower(searchName or ""),
                hidden = false,
            }
            table.insert(ItemsList, itemData)
            if Library.MultiLanguageEnabled and Library.ScheduleTranslateRefresh then
                Library:ScheduleTranslateRefresh()
            end
            if not relayoutQueued then
                relayoutQueued = true
                task.defer(function()
                    relayoutQueued = false
                    relayout(false)
                end)
            end
            return obj
        end

        local function updateItemHeight(obj, newHeight, animate)
            for _, e in ipairs(ItemsList) do
                if e.obj == obj then
                    e.height = newHeight
                    break
                end
            end
            if animate == nil then animate = true end
            relayout(animate)
        end

        itemsSection:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(function()
            if not itemsSection.Visible or Library.isAnimatingHide or Library.hidden then return end
            relayout(false)
        end)

        local function makeSticky(stickyName, x, w, z)
            local frame = new("Frame", {
                Name = stickyName,
                BackgroundColor3 = genv.uicontainer or Color3.fromRGB(22, 23, 28),
                BorderSizePixel = 0,
                Position = UDim2.new(x, 0, 0, 60),
                Size = UDim2.new(w, 0, 0, 24),
                ZIndex = z,
                Visible = false,
            }, Container)
            table.insert(genv.UIElements, frame)
            return frame
        end

        local SECTION_X = 0.238
local SECTION_W = 0.722
local STICKY_W = LEFT_W * SECTION_W
local STICKY_RIGHT_X = SECTION_X + RIGHT_X * SECTION_W

local stickyLayerLeft = makeSticky("StickyLeft", SECTION_X, STICKY_W, 50)
local stickyLayerRight = makeSticky("StickyRight", STICKY_RIGHT_X, STICKY_W, 50)
local stickyMerge = makeSticky("StickyMerge", SECTION_X, SECTION_W, 49)
        local stickyLeftList, stickyRightList = {}, {}

       local function updateSticky(list, layer)
            if not itemsSection.Visible or not itemsSection.Parent then
                layer.Visible = false
                for _, e in ipairs(list) do e.clone.Visible = false end
                return
            end
            local secTop = itemsSection.AbsolutePosition.Y
            local anyStuck = false
            for i, entry in ipairs(list) do
                local relTop = entry.title.AbsolutePosition.Y - secTop
                local h = entry.title.AbsoluteSize.Y
                if relTop >= 0 then
                    entry.clone.Visible = false
                else
                    local nextEntry = list[i + 1]
                    local replaced = false
                    if nextEntry then
                        local nextTop = nextEntry.title.AbsolutePosition.Y - secTop
                        if nextTop < 0 then replaced = true end
                    end
                    if replaced then
                        entry.clone.Visible = false
                    else
                        entry.clone.Position = UDim2.new(0, 0, 0, 0)
                        entry.clone.Visible = true
                        anyStuck = true
                    end
                end
            end
            layer.Visible = anyStuck
        end

        local function refreshSticky()
            if Library and Library.hidden then
                stickyLayerLeft.Visible = false
                stickyLayerRight.Visible = false
                stickyMerge.Visible = false
                return
            end
            updateSticky(stickyLeftList, stickyLayerLeft)
            updateSticky(stickyRightList, stickyLayerRight)
            stickyMerge.Visible = stickyLayerLeft.Visible and stickyLayerRight.Visible
        end

        itemsSection:GetPropertyChangedSignal("CanvasPosition"):Connect(refreshSticky)
        itemsSection:GetPropertyChangedSignal("Visible"):Connect(refreshSticky)

        local iconRestX = 8
        local iconSelX = isMiniBanner and 11 or 12
        local textRestX = isMiniBanner and 26 or 32
        local textSelX = isMiniBanner and 29 or 35

        tabBtn.MouseEnter:Connect(function()
            if Library.Tab.current_tab and Library.Tab.current_tab.tab == tabBtn then
                TweenService:Create(tabScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.03}):Play()
                TweenService:Create(Logo, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, iconSelX + 1, 0.5, 0)}):Play()
                TweenService:Create(TabText, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, textSelX + 1, 0.5, 0)}):Play()
                return
            end
            local curTabBg = genv.tabcolor or Color3.fromRGB(27, 28, 33)
            TweenService:Create(tabScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.02}):Play()
            TweenService:Create(tabBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {BackgroundColor3 = curTabBg:lerp(WHITE, 0.08)}):Play()
            TweenService:Create(Logo, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, iconRestX + 2, 0.5, 0), ImageTransparency = isMiniBanner and 0 or 0.2}):Play()
            TweenService:Create(TabText, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, textRestX + 2, 0.5, 0), TextTransparency = isMiniBanner and 0 or 0.2}):Play()
        end)
        tabBtn.MouseLeave:Connect(function()
            TweenService:Create(tabScale, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {Scale = 1}):Play()
            if Library.Tab.current_tab and Library.Tab.current_tab.tab == tabBtn then
                TweenService:Create(Logo, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {Position = UDim2.new(0, iconSelX, 0.5, 0)}):Play()
                TweenService:Create(TabText, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {Position = UDim2.new(0, textSelX, 0.5, 0)}):Play()
                return
            end
            local curTabBg = genv.tabcolor or Color3.fromRGB(27, 28, 33)
            TweenService:Create(tabBtn, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {BackgroundColor3 = curTabBg}):Play()
            TweenService:Create(Logo, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {Position = UDim2.new(0, iconRestX, 0.5, 0), ImageTransparency = isMiniBanner and 0 or 0.55}):Play()
            TweenService:Create(TabText, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {Position = UDim2.new(0, textRestX, 0.5, 0), TextTransparency = isMiniBanner and 0.08 or (isPremTab and 0.2 or 0.55)}):Play()
        end)

        local Module = {}
        function Module:relayout(anim)
            relayout(anim)
        end

        local tabRecord = {
            name = name,
            tab = tabBtn,
            section = itemsSection,
            tabModule = Module,
            items = ItemsList,
            relayout = relayout,
            isCreatorMiniTab = isMiniBanner,
        }
        if not isMiniBanner then
            table.insert(Library.AllTabs, tabRecord)
        end

        bindTap(tabBtn, function()
            Library.Tab.open_tab(tabRecord)
        end)

        if not isMiniBanner and not isBuiltinSettings and tabBtn.Visible and not Library.Tab.current_tab then
            Library.Tab.open_tab(tabRecord)
        end
        if not isMiniBanner and not isBuiltinSettings then
            Library._tabCount += 1
        end

        local isPremOnlyTab = (cfgTable and cfgTable.premium_only == true) == true
        local function resolve(arg1, arg2)
            local res
            if type(arg1) == "table" and (arg1.name or arg1.title or arg1.flag or arg1.section or arg1.callback) then
                res = arg1
            elseif type(arg2) == "table" then
                res = arg2
            else
                res = arg1 or {}
            end
            if isPremOnlyTab and type(res) == "table" and res.locked == nil and res.premium == nil and res.is_premium == nil then
                res.locked = true
            end
            return res
        end

        local currentSide = "left"
        local function getSide(obj)
            local s = obj and obj.section
            if s == "right" then
                currentSide = "right"
                return "right"
            elseif s == "middle" then
                currentSide = "middle"
                return "middle"
            elseif s == "left" then
                currentSide = "left"
                return "left"
            end
            return currentSide or "left"
        end

       local function row(rowName, themeKey, fallback, noPress)
    local obj = new("TextButton", {
        Name = rowName,
        BackgroundColor3 = genv[themeKey] or fallback or Color3.fromRGB(27, 28, 33),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
        ClipsDescendants = true,
    }, itemsSection)
    corner(obj, 10)
    table.insert(genv.UIElements, obj)

    local rScale = new("UIScale", {Scale = 1}, obj)
    obj.MouseEnter:Connect(function()
        local baseCol = genv[themeKey] or fallback or Color3.fromRGB(27, 28, 33)
        TweenService:Create(obj, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {BackgroundColor3 = baseCol:lerp(WHITE, 0.06)}):Play()
        TweenService:Create(rScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.014}):Play()
    end)
    obj.MouseLeave:Connect(function()
        local baseCol = genv[themeKey] or fallback or Color3.fromRGB(27, 28, 33)
        TweenService:Create(obj, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {BackgroundColor3 = baseCol}):Play()
        TweenService:Create(rScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {Scale = 1}):Play()
    end)
    if not noPress then
        obj.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                local baseCol = genv[themeKey] or fallback or Color3.fromRGB(27, 28, 33)
                TweenService:Create(obj, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = baseCol:lerp(WHITE, 0.1)}):Play()
                TweenService:Create(rScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 0.98}):Play()
            end
        end)
        obj.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                local baseCol = genv[themeKey] or fallback or Color3.fromRGB(27, 28, 33)
                TweenService:Create(obj, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {BackgroundColor3 = baseCol}):Play()
                TweenService:Create(rScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
            end
        end)
    end
    return obj
end

        local function rowTexts(parent, rowTitle, rowDesc, rightPad)
            local hasDesc = rowDesc ~= nil and rowDesc ~= ""
            local pad = (rightPad or 20) + 12
            local titleLbl = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                ClipsDescendants = true,
                Position = UDim2.new(0, 10, hasDesc and 0.36 or 0.5, 0),
                Size = UDim2.new(1, -pad, 0, 14),
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = hasDesc and 12 or 13,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = rowTitle or "",
                ZIndex = 3,
            }, parent)
            local descLbl = nil
            if hasDesc then
                descLbl = new("TextLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    BackgroundTransparency = 1,
                    ClipsDescendants = true,
                    Position = UDim2.new(0, 10, 0.72, 0),
                    Size = UDim2.new(1, -pad, 0, 12),
                    FontFace = font(Enum.FontWeight.Regular),
                    TextColor3 = GRAY,
                    TextSize = 10,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = rowDesc,
                    ZIndex = 3,
                }, parent)
            end
            return titleLbl, descLbl
        end

        local function simpleLabel(parent, labelText, widthScale)
            return new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 10, 0.5, 0),
                Size = UDim2.new(widthScale or 0.55, 0, 0, 13),
                BackgroundTransparency = 1,
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = 13,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = labelText or "",
                ZIndex = 3,
            }, parent)
        end

        local function buildSwitch(parent)
            local Switch = new("Frame", {
                Name = "Switch",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.new(0, 30, 0, 15),
                BackgroundColor3 = Color3.fromRGB(23, 23, 27),
                BorderSizePixel = 0,
                ZIndex = 3,
            }, parent)
            table.insert(genv.UIElements, Switch)
            pill(Switch)
            local Circle = new("Frame", {
                Size = UDim2.new(0, 11, 0, 11),
                Position = UDim2.new(0, 2, 0.5, 0),
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundColor3 = WHITE,
                BorderSizePixel = 0,
                ZIndex = 4,
            }, Switch)
            pill(Circle)
            return Switch, Circle
        end

        local function makeToggleObject(cfg, Switch, Circle)
            local isLocked = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)
            local cfgDefault = (cfg.enabled ~= nil) and (cfg.enabled == true) or (cfg.default == true)
            local obj = {state = false, callback = cfg.callback, flag = cfg.flag, isLocked = isLocked}
            if isLocked then
                obj.state = false
            elseif cfg.flag and SystemSettings[cfg.flag] then
                if cfg.flag == "universal_autoload_script" or cfg.flag == "autoload_script_hop" then
                    obj.state = Library:GetAutoLoadScript()
                elseif Library.SavedSettings and Library.SavedSettings[cfg.flag] ~= nil then
                    local savedVal = (Library.SavedSettings[cfg.flag] == true)
                    local isCustom = Library.SavedSettings[cfg.flag .. "_custom"] == true
                    local defaultOnFlag = (cfg.flag == "watermark_toggle" or cfg.flag == "island_toggle" or cfg.flag == "mobile_toggle_button" or cfg.flag == "setting_island_draggable" or cfg.flag == "setting_ambience_enabled" or cfg.flag == "setting_ambience_hide" or (cfg.flag == "keybind_hud_toggle" and not (Library.IsMobile or IsMobile)))
                    if savedVal == false and defaultOnFlag and not isCustom then
                        obj.state = cfgDefault
                    else
                        obj.state = savedVal
                    end
                elseif Library.Flags and Library.Flags[cfg.flag] ~= nil then
                    obj.state = (Library.Flags[cfg.flag] == true)
                else
                    obj.state = cfgDefault
                end
            elseif cfg.flag == "autoload_config_toggle" then
                obj.state = (select(2, Library:GetAutoload()) == true)
            elseif cfg.flag and Library.savedFlags and type(Library.savedFlags[cfg.flag]) == "boolean" then
                obj.state = Library.savedFlags[cfg.flag]
            else
                obj.state = cfgDefault
            end
            if isLocked then
                obj.state = false
            end

            function obj:UpdateToggle(newState, skipCallback)
                if self.isLocked and not Library.IsPremium then
                    self.state = false
                    if self.flag then Library.Flags[self.flag] = false end
                    Switch:SetAttribute("State", false)
                    TweenService:Create(Switch, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = genv.togglecoloroff or Color3.fromRGB(60, 64, 72)}):Play()
                    TweenService:Create(Circle, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.new(0, 2, 0.5, 0)}):Play()
                    if not skipCallback then
                        Library:ShowPremiumPrompt()
                    end
                    return
                end
                if newState ~= nil then self.state = newState else self.state = not self.state end
                if self.flag then Library.Flags[self.flag] = self.state end
                if not skipCallback and self.flag and SystemSettings[self.flag] then
                    Library.SavedSettings = Library.SavedSettings or {}
                    Library.SavedSettings[self.flag .. "_custom"] = true
                end
                Switch:SetAttribute("State", self.state)
                local tiSlide = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                local colorTi = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                if self.state then
                    TweenService:Create(Switch, colorTi, {BackgroundColor3 = genv.togglecoloron or genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
                    TweenService:Create(Circle, tiSlide, {Position = UDim2.new(1, -13, 0.5, 0)}):Play()
                else
                    TweenService:Create(Switch, colorTi, {BackgroundColor3 = genv.togglecoloroff or Color3.fromRGB(60, 64, 72)}):Play()
                    TweenService:Create(Circle, tiSlide, {Position = UDim2.new(0, 2, 0.5, 0)}):Play()
                end
                if self.flag and Library.UpdateActionButtonStateByFlag then
                    Library:UpdateActionButtonStateByFlag(self.flag, self.state)
                end
                if not skipCallback and self.flag then
                    Library.save_flags(self.flag)
                end
                if Library.UpdateKeybindHudStates then
                    Library:UpdateKeybindHudStates()
                elseif Library.UpdateKeybindList then
                    Library:UpdateKeybindList()
                end
                if not skipCallback and self.callback then self.callback(self.state) end
            end

            function obj:GetValue() return self.state end
            function obj:SetValue(v, skipCallback)
                if self.isLocked and not Library.IsPremium then
                    self.state = false
                    return
                end
                if self.state == v and (not skipCallback) then return end
                self:UpdateToggle(v, skipCallback == true)
            end
            obj.Set = obj.SetValue

            if cfg.flag then
                Library.Flags[cfg.flag] = obj.state
                Library:RegisterObject(cfg.flag, obj)
            end
            obj:UpdateToggle(obj.state, true)

            if obj.state and cfg.callback and (not (cfg.flag and (SystemSettings[cfg.flag] or cfg.flag == "autoload_config_toggle" or cfg.flag == "autosave_config_toggle"))) then
                task.spawn(function()
                    pcall(cfg.callback, true)
                end)
            end

            return obj
        end

        function Module:create_title(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local isPremTitle = (cfg.premium or cfg.is_premium or cfg.locked) == true
            local title = new("TextLabel", {
                Name = "Title",
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                Size = UDim2.new(1, 0, 0, 16),
                ZIndex = 2,
                FontFace = font(),
                TextColor3 = WHITE,
                TextScaled = false,
                TextSize = 13,
                Text = cfg.name or "",
                TextXAlignment = side == "middle" and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
            }, itemsSection)
            new("UIPadding", {PaddingLeft = UDim.new(0, side == "middle" and 0 or 12)}, title)
            if side ~= "middle" then
                local bar = new("Frame", {
                    Name = "TitleAccentBar",
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, -10, 0.5, 0),
                    Size = UDim2.new(0, 3, 0, 11),
                    BackgroundColor3 = genv.accent or Color3.fromRGB(244, 63, 94),
                    BorderSizePixel = 0,
                    ZIndex = 3,
                }, title)
                corner(bar, 2)
                table.insert(genv.UIElements, bar)
            end
            registerItem(title, side, 16, cfg.name)

            if side ~= "middle" then
                local layer = side == "right" and stickyLayerRight or stickyLayerLeft
                local list = side == "right" and stickyRightList or stickyLeftList
                local clone = title:Clone()
                clone.Position = UDim2.new(0, 0, 0, 0)
                clone.Size = UDim2.new(1, 0, 0, 16)
                clone.Visible = false
                clone.ZIndex = 51
                clone.Parent = layer
                local cloneBar = clone:FindFirstChild("TitleAccentBar")
                if cloneBar then
                    table.insert(genv.UIElements, cloneBar)
                end
                table.insert(list, {title = title, clone = clone})
            end
        end

        local function buildPinIcon(parent, zIdx)
            local iconHolder = new("Frame", {
                Name = "PinIcon",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 0.5, 0),
                Size = UDim2.new(0, 14, 0, 14),
                Rotation = 35,
                BackgroundTransparency = 1,
                ZIndex = zIdx or 5,
            }, parent)
            local col = Color3.fromRGB(155, 160, 178)
            local p1 = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, 1),
                Size = UDim2.new(0, 7, 0, 2),
                BackgroundColor3 = col,
                BorderSizePixel = 0,
                ZIndex = (zIdx or 5) + 1,
            }, iconHolder)
            pill(p1)
            local p2 = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, 3),
                Size = UDim2.new(0, 5, 0, 4),
                BackgroundColor3 = col,
                BorderSizePixel = 0,
                ZIndex = (zIdx or 5) + 1,
            }, iconHolder)
            corner(p2, 1)
            local p3 = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, 7),
                Size = UDim2.new(0, 9, 0, 2),
                BackgroundColor3 = col,
                BorderSizePixel = 0,
                ZIndex = (zIdx or 5) + 1,
            }, iconHolder)
            pill(p3)
            local p4 = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, 9),
                Size = UDim2.new(0, 2, 0, 4),
                BackgroundColor3 = col,
                BorderSizePixel = 0,
                ZIndex = (zIdx or 5) + 1,
            }, iconHolder)
            pill(p4)
            local parts = {p1, p2, p3, p4}
            return iconHolder, parts
        end

        function Module:create_toggle(arg)
            local cfg = resolve(self, arg)
            local isAutoLoadCfg = (cfg.flag == "autoload_config_toggle" or cfg.name == "Auto Load on Execution")
            if isAutoLoadCfg then
                cfg.name = "Auto Load Config"
            end
            cfg.flag = cfg.flag or cfg.name or "toggle"
            local side = getSide(cfg)
            local toggle = row("Toggle", "togglecolor", nil, true)
            local Switch, Circle = buildSwitch(toggle)

            local canPin = (cfg.noPin ~= true) and (not tostring(cfg.flag):find("^hud_")) and (not isAutoLoadCfg) and (cfg.flag ~= "autosave_config_toggle")
            local rightPad = 50
            if cfg.colorpicker then rightPad = rightPad + 28 end
            if cfg.keybind and not IsMobile then rightPad = rightPad + 56 end
            if canPin then rightPad = rightPad + 24 end

            local tLbl, dLbl = rowTexts(toggle, cfg.name, cfg.description, rightPad)
            attachTooltip(toggle, cfg.tooltip or cfg.desc, cfg.name, cfg.description, tLbl, dLbl)
            registerItem(toggle, side, ELEMENT_HEIGHT, cfg.name)

            local obj = makeToggleObject(cfg, Switch, Circle)
            local inlineKbBox = nil
            local pinBtn = nil
            local pinKbFlag = (type(cfg.keybind) == "table" and cfg.keybind.flag) or ((cfg.flag or cfg.name or "toggle") .. "_bind")

            if canPin then
                local pinX = -48
                if cfg.keybind and not IsMobile then pinX = pinX - 54 end
                if cfg.colorpicker then pinX = pinX - 28 end
                local pinId = "pin_" .. tostring(cfg.flag or cfg.name)
                pinBtn = new("TextButton", {
                    Name = "PinBtn",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, pinX, 0.5, 0),
                    Size = UDim2.new(0, 20, 0, 20),
                    BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(24, 25, 30),
                    BorderSizePixel = 0,
                    AutoButtonColor = false,
                    Text = "",
                    ZIndex = 4,
                }, toggle)
                pinBtn:SetAttribute("Pinned", false)
                table.insert(genv.UIElements, pinBtn)
                corner(pinBtn, 5)
                local pinStroke = stroke(pinBtn, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.5)
                local pinIconHolder, pinParts = buildPinIcon(pinBtn, 5)
                attachTooltip(pinBtn, "Pin to screen & Keybind HUD")

                local function refreshPinVisual(pinned)
                    pinBtn:SetAttribute("Pinned", pinned == true)
                    TweenService:Create(pinBtn, TweenInfo.new(0.18), {
                        BackgroundColor3 = pinned and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.KeybindBox or Color3.fromRGB(24, 25, 30)),
                    }):Play()
                    TweenService:Create(pinIconHolder, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                        Rotation = pinned and 0 or 35,
                    }):Play()
                    local partCol = pinned and WHITE or Color3.fromRGB(155, 160, 178)
                    for _, pt in ipairs(pinParts) do
                        TweenService:Create(pt, TweenInfo.new(0.18), {BackgroundColor3 = partCol}):Play()
                    end
                    if pinStroke then
                        pinStroke.Color = pinned and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.uiline or Color3.fromRGB(45, 48, 60))
                    end
                end

                local function setTogglePinned(wantPinned, fromConfig)
                    if not fromConfig and obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    local existing = Library.ActionButtons and Library.ActionButtons[pinId]
                    if not wantPinned then
                        if existing and existing.btn and existing.btn.Parent then
                            existing.isPinned = false
                            Library:SetActionButtonVisible(pinId, false)
                        end
                        if Library.SetKeybindPinned then
                            Library:SetKeybindPinned(pinKbFlag, false)
                        end
                        refreshPinVisual(false)
                    else
                        if existing and existing.btn and existing.btn.Parent then
                            existing.isPinned = true
                            Library:SetActionButtonVisible(pinId, true)
                            existing:SetState(obj:GetValue())
                        else
                            local count = 0
                            for _ in pairs(Library.ActionButtons or {}) do count += 1 end
                            local rowIdx = count % 5
                            local colIdx = math.floor(count / 5)
                            Library:RegisterActionButton({
                                id = pinId,
                                name = cfg.name or pinId,
                                flag = cfg.flag,
                                isToggle = true,
                                isPinned = true,
                                visible = true,
                                state = obj:GetValue(),
                                defaultPos = UDim2.new(math.clamp(0.86 - colIdx * 0.08, 0.15, 0.9), 0, math.clamp(0.28 + rowIdx * 0.11, 0.18, 0.82), 0),
                                getState = function() return obj:GetValue() end,
                                callback = function(st)
                                    if cfg.callback then cfg.callback(st) end
                                end,
                            })
                        end
                        if Library.SetKeybindPinned then
                            local curKey = tostring((Library.Flags and Library.Flags[pinKbFlag]) or (Library.savedFlags and Library.savedFlags[pinKbFlag]) or "None")
                            if curKey == "" then curKey = "None" end
                            Library.Flags[pinKbFlag] = curKey
                            Library:SetKeybindPinned(pinKbFlag, true, {
                                name = cfg.name or pinId,
                                key = curKey,
                                isButton = false,
                                managedInput = (inlineKbBox == nil),
                                getState = function() return obj:GetValue() end,
                                toggle = function()
                                    if obj.isLocked and not Library.IsPremium then
                                        Library:ShowPremiumPrompt()
                                        return
                                    end
                                    obj:UpdateToggle(not obj:GetValue())
                                end,
                            })
                        end
                        refreshPinVisual(true)
                    end
                    if not fromConfig then
                        Library.save_flags()
                    end
                end
                Library.PinControls = Library.PinControls or {}
                Library.PinControls[pinId] = setTogglePinned

                bindTap(pinBtn, function()
                    local existing = Library.ActionButtons and Library.ActionButtons[pinId]
                    local currentlyOn = existing and existing.btn and existing.btn.Parent and existing.btn.Visible
                    setTogglePinned(not currentlyOn, false)
                end)
            end

            local function addInlineKeybind(kbOpts)
                kbOpts = kbOpts or {}
                local kbLocked = obj.isLocked or ((cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium))
                local kbFlag = kbOpts.flag or ((cfg.flag or "toggle") .. "_bind")
                pinKbFlag = kbFlag
                local rawKey = kbOpts.default or kbOpts.keycode or "None"
                local defaultKey = (typeof(rawKey) == "EnumItem" and rawKey.Name) or tostring(rawKey)
                local activeKey = defaultKey
                if not kbLocked then
                    if Library.savedFlags and Library.savedFlags[kbFlag] ~= nil and Library.savedFlags[kbFlag] ~= "" then
                        activeKey = tostring(Library.savedFlags[kbFlag])
                    elseif Library.Flags and Library.Flags[kbFlag] ~= nil and Library.Flags[kbFlag] ~= "" then
                        activeKey = tostring(Library.Flags[kbFlag])
                    end
                end

                local Box = new("TextButton", {
                    Name = "InlineKeybindBox",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -48, 0.5, 0),
                    Size = UDim2.new(0, 48, 0, 20),
                    BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(24, 25, 30),
                    BorderSizePixel = 0,
                    Text = "",
                    ZIndex = 4,
                }, toggle)
                inlineKbBox = Box
                if pinBtn then
                    pinBtn.Position = UDim2.new(1, cfg.colorpicker and -130 or -102, 0.5, 0)
                end
                table.insert(genv.UIElements, Box)
                corner(Box, 4)
                stroke(Box, Color3.fromRGB(45, 48, 60), 1, 0.5)

                local KeyText = new("TextLabel", {
                    Size = UDim2.new(1, 0, 1, 0),
                    BackgroundTransparency = 1,
                    TextColor3 = WHITE,
                    FontFace = font(),
                    TextSize = 10,
                    Text = formatKeybindDisplay(activeKey),
                    ZIndex = 5,
                }, Box)

                Library.Flags[kbFlag] = activeKey
                Library:RegisterKeybind(kbFlag, cfg.name or kbFlag, activeKey, function()
                    return obj:GetValue()
                end, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    obj:UpdateToggle(not obj:GetValue())
                end, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    obj:UpdateToggle(not obj:GetValue())
                end, false, { managedInput = false })

                local kbObj = {flag = kbFlag, isLocked = obj.isLocked}
                function kbObj:GetValue() return Library.Flags[kbFlag] end
                function kbObj:SetValue(v)
                    if obj.isLocked and not Library.IsPremium then return end
                    local strVal = tostring(v or "None")
                    Library.Flags[kbFlag] = strVal
                    Library:UpdateKeybind(kbFlag, strVal)
                    KeyText.Text = formatKeybindDisplay(strVal)
                end
                Library:RegisterObject(kbFlag, kbObj)

                local setting = false
                bindTap(Box, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    if setting then return end
                    setting = true
                    Library.IsCapturingKeybind = true
                    KeyText.Text = "..."
                    local conn
                    task.defer(function()
                    conn = startKeybindCapture(function()
                        KeyText.Text = formatKeybindDisplay(Library.Flags[kbFlag] or "None")
                        setting = false
                        Library.IsCapturingKeybind = false
                    end, function(pressed)
                        Library.Flags[kbFlag] = pressed
                        Library:UpdateKeybind(kbFlag, pressed)
                        KeyText.Text = formatKeybindDisplay(pressed)
                        Library.save_flags(kbFlag)
                        setting = false
                        Library.IsCapturingKeybind = false
                    end)
                    end)
                end)

                bind(UserInputService.InputBegan, function(input, processed)
                    if (Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent) or processed or setting or Library.IsCapturingKeybind then return end
                    local current = Library.Flags[kbFlag]
                    if matchesKeybind(input, current) then
                        if obj.isLocked and not Library.IsPremium then
                            Library:ShowPremiumPrompt()
                            return
                        end
                        obj:UpdateToggle()
                        if kbOpts.callback then kbOpts.callback(obj:GetValue()) end
                    end
                end)
            end

            if cfg.keybind and not IsMobile then
                addInlineKeybind(type(cfg.keybind) == "table" and cfg.keybind or {})
            end

            function obj:AddKeybind(kbOpts)
                addInlineKeybind(kbOpts)
                return self
            end

            bindTap(toggle, function(pos)
                if pos then
                    if pinBtn and pinBtn.Parent then
                        local pPos, pSize = pinBtn.AbsolutePosition, pinBtn.AbsoluteSize
                        if pos.X >= pPos.X - 2 and pos.X <= pPos.X + pSize.X + 2 and pos.Y >= pPos.Y - 2 and pos.Y <= pPos.Y + pSize.Y + 2 then
                            return
                        end
                    end
                    if inlineKbBox and inlineKbBox.Parent then
                        local kPos, kSize = inlineKbBox.AbsolutePosition, inlineKbBox.AbsoluteSize
                        if pos.X >= kPos.X - 2 and pos.X <= kPos.X + kSize.X + 2 and pos.Y >= kPos.Y - 2 and pos.Y <= kPos.Y + kSize.Y + 2 then
                            return
                        end
                    end
                end
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                obj:UpdateToggle()
            end)

            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(toggle, obj)
            end

            if isAutoLoadCfg and not Module._configShareAdded and not (Library.Objects and Library.Objects.import_config_code) then
                Module._configShareAdded = true
                task.defer(function()
                    if not itemsSection or not itemsSection.Parent or (Library.Objects and Library.Objects.import_config_code) then return end
                    Module:create_button({
                        name = "Copy Config Code",
                        section = side,
                        noPin = true,
                        description = "Copies your current settings to clipboard",
                        callback = function()
                            Library:ExportConfig(Library.Flags.savedconfigs)
                        end,
                    })
                    Module:create_button({
                        name = "Import Config Code",
                        section = side,
                        noPin = true,
                        description = "Loads settings from clipboard or Config Name box",
                        callback = function()
                            Library:ImportConfig()
                        end,
                    })
                end)
            end

            return obj
        end

        function Module:create_checkbox(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local checkbox = row("Checkbox1", "tabcolor", nil, true)
            checkbox.Name = "Checkbox1"

            local Checkbox = new("Frame", {
                Name = "Checkbox",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.new(0, 16, 0, 16),
                BackgroundColor3 = genv.checkboxturnoff or Color3.fromRGB(22, 23, 27),
                BorderSizePixel = 0,
            }, checkbox)
            table.insert(genv.UIElements, Checkbox)
            corner(Checkbox, 4)

            local Glow = new("ImageLabel", {
                Name = "Glow",
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(0.5, 0, 0.5, 0),
                Size = UDim2.new(0, 23, 0, 23),
                Image = "rbxassetid://17290798394",
                ImageTransparency = 1,
            }, Checkbox)

            local Fill = new("Frame", {
                Name = "Fill",
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 0.5, 0),
                Size = UDim2.new(0, 16, 0, 16),
                BackgroundColor3 = WHITE,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
            }, Checkbox)
            corner(Fill, 4)

            local gradient = new("UIGradient", {
                Name = "checkboxturnon",
                Color = genv.checkboxturnon,
                Rotation = 20,
            }, Fill)
            table.insert(genv.UIElements, gradient)

            local tLbl, dLbl = rowTexts(checkbox, cfg.name, cfg.description, 35)
            attachTooltip(checkbox, cfg.tooltip or cfg.desc, cfg.name, cfg.description, tLbl, dLbl)
            registerItem(checkbox, side, ELEMENT_HEIGHT, cfg.name)

            local isLocked = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)
            local obj = {state = cfg.enabled or false, callback = cfg.callback, flag = cfg.flag, isLocked = isLocked}
            if isLocked then
                obj.state = false
            elseif cfg.flag and Library.savedFlags and type(Library.savedFlags[cfg.flag]) == "boolean" then
                obj.state = Library.savedFlags[cfg.flag]
            end
            if isLocked then
                obj.state = false
            end

            function obj:UpdateToggle(newState, skipCallback)
                if self.isLocked and not Library.IsPremium then
                    self.state = false
                    if self.flag then Library.Flags[self.flag] = false end
                    Fill.BackgroundTransparency = 1
                    Glow.ImageTransparency = 1
                    if not skipCallback then
                        Library:ShowPremiumPrompt()
                    end
                    return
                end
                if newState ~= nil then self.state = newState else self.state = not self.state end
                if self.flag then Library.Flags[self.flag] = self.state end
                local ti = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                TweenService:Create(Fill, ti, {BackgroundTransparency = self.state and 0 or 1}):Play()
                TweenService:Create(Glow, ti, {ImageTransparency = self.state and 0 or 1}):Play()
                if not skipCallback then
                    if self.flag then Library.save_flags(self.flag) end
                end
                if not skipCallback and self.callback then self.callback(self.state) end
            end

            function obj:GetValue() return self.state end
            function obj:SetValue(v, skipCallback)
                if self.isLocked and not Library.IsPremium then
                    self.state = false
                    return
                end
                if self.state == v and (not skipCallback) then return end
                self:UpdateToggle(v, skipCallback == true)
            end
            obj.Set = obj.SetValue

            if cfg.flag then
                Library.Flags[cfg.flag] = obj.state
                Library:RegisterObject(cfg.flag, obj)
            end
            obj:UpdateToggle(obj.state, true)

    if obj.state and cfg.callback then
        task.spawn(function()
            pcall(cfg.callback, true)
        end)
    end

    bindTap(checkbox, function()
        if obj.isLocked and not Library.IsPremium then
            Library:ShowPremiumPrompt()
            return
        end
        obj:UpdateToggle()
    end)

    if (cfg.locked or cfg.premium or cfg.is_premium) then
        Library:LockElement(checkbox, obj)
    end

    return obj
end

        function Module:create_toggle_colorpicker(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local open = false
            local cflag = (cfg.flag or "colorpicker") .. "_color"
            local cpLocked = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)

            local toggle = row("Toggle", "togglecolor", nil, true)
            local Switch, Circle = buildSwitch(toggle)
            local tLbl, dLbl = rowTexts(toggle, cfg.name, cfg.description, 78)
            attachTooltip(toggle, cfg.tooltip or cfg.desc, cfg.name, cfg.description, tLbl, dLbl)

            local ColorSquare = new("Frame", {
                Name = "ColorSquare",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -50, 0.5, 0),
                Size = UDim2.new(0, 20, 0, 20),
                BackgroundColor3 = cfg.default_color or cfg.color or Color3.fromRGB(120, 120, 126),
                BorderSizePixel = 0,
                ZIndex = 3,
            }, toggle)
            corner(ColorSquare, 5)

            registerItem(toggle, side, ELEMENT_HEIGHT, cfg.name)

            local Palette = new("TextButton", {
                Name = "ColorPalette",
                BackgroundColor3 = genv.dropdownoptionscolor or Color3.fromRGB(22, 23, 27),
                BorderSizePixel = 0,
                Size = UDim2.new(0, 200, 0, 200),
                ZIndex = 100,
                Visible = false,
                AutoButtonColor = false,
                Text = "",
            }, Container)
            table.insert(genv.UIElements, Palette)
            corner(Palette, 8)
            stroke(Palette, genv.uiline or Color3.fromRGB(45, 45, 55), 1, 0.4)

            local HeaderRow = new("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 8, 0, 8),
                Size = UDim2.new(1, -16, 0, 20),
                ZIndex = 101,
            }, Palette)

            local Preview = new("Frame", {
                Name = "Preview",
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 22, 0, 18),
                BackgroundColor3 = ColorSquare.BackgroundColor3,
                BorderSizePixel = 0,
                ZIndex = 102,
            }, HeaderRow)
            corner(Preview, 5)

            local HexLabel = new("TextLabel", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 30, 0.5, 0),
                Size = UDim2.new(1, -60, 1, 0),
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = "#FFFFFF",
                ZIndex = 102,
            }, HeaderRow)

            local CloseBtn = new("TextButton", {
                Name = "CloseBtn",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.new(0, 24, 0, 24),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "x",
                FontFace = font(Enum.FontWeight.Bold),
                TextColor3 = Color3.fromRGB(220, 220, 220),
                TextSize = 18,
                ZIndex = 102,
            }, HeaderRow)

            local SV = new("TextButton", {
                Name = "SV",
                Position = UDim2.new(0, 8, 0, 36),
                Size = UDim2.new(1, -16, 0, 116),
                BackgroundColor3 = Color3.fromRGB(255, 0, 0),
                BorderSizePixel = 0,
                ZIndex = 101,
                ClipsDescendants = true,
                AutoButtonColor = false,
                Text = "",
            }, Palette)
            corner(SV, 6)

            local SatOverlay = new("Frame", {
                Size = UDim2.new(1, 0, 1, 0),
                BackgroundColor3 = WHITE,
                BorderSizePixel = 0,
                ZIndex = 102,
            }, SV)
            new("UIGradient", {
                Color = ColorSequence.new(Color3.new(1, 1, 1)),
                Transparency = NumberSequence.new{
                    NumberSequenceKeypoint.new(0, 0),
                    NumberSequenceKeypoint.new(1, 1)
                },
            }, SatOverlay)

            local ValOverlay = new("Frame", {
                Size = UDim2.new(1, 0, 1, 0),
                BackgroundColor3 = Color3.new(0, 0, 0),
                BorderSizePixel = 0,
                ZIndex = 103,
            }, SV)
            new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.new(0, 0, 0)),
                Transparency = NumberSequence.new{
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(1, 0)
                },
            }, ValOverlay)

            local SVCursor = new("Frame", {
                Size = UDim2.new(0, 10, 0, 10),
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 104,
            }, SV)
            new("UIStroke", {Thickness = 2, Color = Color3.new(1, 1, 1)}, SVCursor)
            pill(SVCursor)

            local HueBar = new("TextButton", {
                Name = "HueBar",
                Position = UDim2.new(0, 8, 0, 162),
                Size = UDim2.new(1, -16, 0, 18),
                BackgroundColor3 = Color3.fromRGB(255, 0, 0),
                BorderSizePixel = 0,
                ZIndex = 101,
                ClipsDescendants = true,
                AutoButtonColor = false,
                Text = "",
            }, Palette)
            corner(HueBar, 6)
            new("UIGradient", {
                Color = ColorSequence.new{
                    ColorSequenceKeypoint.new(0 / 12, Color3.fromRGB(255, 0, 0)),
                    ColorSequenceKeypoint.new(1 / 12, Color3.fromRGB(255, 128, 0)),
                    ColorSequenceKeypoint.new(2 / 12, Color3.fromRGB(255, 255, 0)),
                    ColorSequenceKeypoint.new(3 / 12, Color3.fromRGB(128, 255, 0)),
                    ColorSequenceKeypoint.new(4 / 12, Color3.fromRGB(0, 255, 0)),
                    ColorSequenceKeypoint.new(5 / 12, Color3.fromRGB(0, 255, 128)),
                    ColorSequenceKeypoint.new(6 / 12, Color3.fromRGB(0, 255, 255)),
                    ColorSequenceKeypoint.new(7 / 12, Color3.fromRGB(0, 128, 255)),
                    ColorSequenceKeypoint.new(8 / 12, Color3.fromRGB(0, 0, 255)),
                    ColorSequenceKeypoint.new(9 / 12, Color3.fromRGB(128, 0, 255)),
                    ColorSequenceKeypoint.new(10 / 12, Color3.fromRGB(255, 0, 255)),
                    ColorSequenceKeypoint.new(11 / 12, Color3.fromRGB(255, 0, 128)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
                },
            }, HueBar)

            local HueCursor = new("Frame", {
                Size = UDim2.new(0, 4, 1, 0),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                BackgroundColor3 = WHITE,
                BorderSizePixel = 0,
                ZIndex = 102,
            }, HueBar)

            local h, s, v = 0, 1, 1

            local function refreshVisuals(skipCallback, skipSave)
                SV.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
                SVCursor.Position = UDim2.new(s, 0, 1 - v, 0)
                HueCursor.Position = UDim2.new(h, 0, 0.5, 0)
                local c = Color3.fromHSV(h, s, v)
                local r = math.floor(c.R * 255 + 0.5)
                local g = math.floor(c.G * 255 + 0.5)
                local b = math.floor(c.B * 255 + 0.5)
                HexLabel.Text = string.format("#%02X%02X%02X", r, g, b)
                Preview.BackgroundColor3 = c
                ColorSquare.BackgroundColor3 = c
                if (not cpLocked) or Library.IsPremium then
                    Library.Flags[cflag] = {r, g, b}
                end
                if not skipCallback and cfg.color_callback then cfg.color_callback(c) end
                if not skipSave then Library.save_flags(cflag) end
            end

            local function setFromColor(color)
                h, s, v = color:ToHSV()
                refreshVisuals(true, true)
            end

            local savedColor = (not cpLocked) and ((Library.SavedSettings and Library.SavedSettings[cflag]) or (Library.savedFlags and Library.savedFlags[cflag])) or nil
            if type(savedColor) == "table" and #savedColor >= 3 then
                setFromColor(Color3.fromRGB(savedColor[1], savedColor[2], savedColor[3]))
            else
                setFromColor(ColorSquare.BackgroundColor3)
            end

            local draggingSV, draggingHue = false, false
            local pickInput

            local function updateSV(x, y)
                local pos, size = SV.AbsolutePosition, SV.AbsoluteSize
                if size.X <= 0 or size.Y <= 0 then return end
                s = math.clamp((x - pos.X) / size.X, 0, 1)
                v = 1 - math.clamp((y - pos.Y) / size.Y, 0, 1)
                refreshVisuals(false, true)
            end

            local function updateHue(x)
                local pos, size = HueBar.AbsolutePosition, HueBar.AbsoluteSize
                if size.X <= 0 then return end
                h = math.clamp((x - pos.X) / size.X, 0, 1)
                refreshVisuals(false, true)
            end

            SV.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    if cpLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    draggingSV = true
                    pickInput = input
                    updateSV(input.Position.X, input.Position.Y)
                end
            end)

            HueBar.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    if cpLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    draggingHue = true
                    pickInput = input
                    updateHue(input.Position.X)
                end
            end)

            bind(UserInputService.InputChanged, function(input)
                if not (draggingSV or draggingHue) then return end
                if input.UserInputType == Enum.UserInputType.Touch and input ~= pickInput then return end
                if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                    if draggingSV then
                        updateSV(input.Position.X, input.Position.Y)
                    else
                        updateHue(input.Position.X)
                    end
                end
            end)

            bind(UserInputService.InputEnded, function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    if draggingSV or draggingHue then
                        draggingSV, draggingHue = false, false
                        Library.save_flags(cflag)
                    end
                end
            end)

            local obj = makeToggleObject(cfg, Switch, Circle)

            local function addColorpickerKeybind(kbOpts)
                kbOpts = kbOpts or {}
                local kbLocked = obj.isLocked or cpLocked
                local kbFlag = kbOpts.flag or ((cfg.flag or "colorpicker") .. "_bind")
                local rawKey = kbOpts.default or kbOpts.keycode or "None"
                local defaultKey = (typeof(rawKey) == "EnumItem" and rawKey.Name) or tostring(rawKey)
                local activeKey = defaultKey
                if not kbLocked then
                    if Library.savedFlags and Library.savedFlags[kbFlag] ~= nil and Library.savedFlags[kbFlag] ~= "" then
                        activeKey = tostring(Library.savedFlags[kbFlag])
                    elseif Library.Flags and Library.Flags[kbFlag] ~= nil and Library.Flags[kbFlag] ~= "" then
                        activeKey = tostring(Library.Flags[kbFlag])
                    end
                end

                local Box = new("TextButton", {
                    Name = "InlineKeybindBox",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -78, 0.5, 0),
                    Size = UDim2.new(0, 48, 0, 20),
                    BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(24, 25, 30),
                    BorderSizePixel = 0,
                    Text = "",
                    ZIndex = 4,
                }, toggle)
                table.insert(genv.UIElements, Box)
                corner(Box, 4)
                stroke(Box, Color3.fromRGB(45, 48, 60), 1, 0.5)

                local KeyText = new("TextLabel", {
                    Size = UDim2.new(1, 0, 1, 0),
                    BackgroundTransparency = 1,
                    TextColor3 = WHITE,
                    FontFace = font(),
                    TextSize = 10,
                    Text = formatKeybindDisplay(activeKey),
                    ZIndex = 5,
                }, Box)

                Library.Flags[kbFlag] = activeKey
                Library:RegisterKeybind(kbFlag, cfg.name or kbFlag, activeKey, function()
                    return obj:GetValue()
                end, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    obj:UpdateToggle(not obj:GetValue())
                end, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    obj:UpdateToggle(not obj:GetValue())
                end)

                local kbObj = {flag = kbFlag, isLocked = obj.isLocked}
                function kbObj:GetValue() return Library.Flags[kbFlag] end
                function kbObj:SetValue(v)
                    if obj.isLocked and not Library.IsPremium then return end
                    local strVal = tostring(v or "None")
                    Library.Flags[kbFlag] = strVal
                    Library:UpdateKeybind(kbFlag, strVal)
                    KeyText.Text = formatKeybindDisplay(strVal)
                end
                Library:RegisterObject(kbFlag, kbObj)

                local setting = false
                bindTap(Box, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    if setting then return end
                    setting = true
                    Library.IsCapturingKeybind = true
                    KeyText.Text = "..."
                    local conn
                    task.defer(function()
                    conn = startKeybindCapture(function()
                        KeyText.Text = formatKeybindDisplay(Library.Flags[kbFlag] or "None")
                        setting = false
                        Library.IsCapturingKeybind = false
                    end, function(pressed)
                        Library.Flags[kbFlag] = pressed
                        Library:UpdateKeybind(kbFlag, pressed)
                        KeyText.Text = formatKeybindDisplay(pressed)
                        Library.save_flags(kbFlag)
                        setting = false
                        Library.IsCapturingKeybind = false
                    end)
                    end)
                end)

                bind(UserInputService.InputBegan, function(input, processed)
                    if (Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent) or processed or setting or Library.IsCapturingKeybind then return end
                    local current = Library.Flags[kbFlag]
                    if matchesKeybind(input, current) then
                        if obj.isLocked and not Library.IsPremium then
                            Library:ShowPremiumPrompt()
                            return
                        end
                        obj:UpdateToggle()
                        if kbOpts.callback then kbOpts.callback(obj:GetValue()) end
                    end
                end)
            end

            if cfg.keybind and not IsMobile then
                addColorpickerKeybind(type(cfg.keybind) == "table" and cfg.keybind or {})
            end

            function obj:AddKeybind(kbOpts)
                addColorpickerKeybind(kbOpts)
                return self
            end

            function obj:GetColor() return Color3.fromHSV(h, s, v) end
            function obj:SetColor(c)
                if self.isLocked and not Library.IsPremium then return end
                setFromColor(c)
                Library.save_flags(cflag)
            end

            Library:RegisterObject(cflag, {
                GetValue = function() return Library.Flags[cflag] end,
                SetValue = function(_, value)
                    if obj.isLocked and not Library.IsPremium then return end
                    if type(value) == "table" and #value >= 3 then
                        setFromColor(Color3.fromRGB(value[1], value[2], value[3]))
                    end
                end,
            })

            local syncConn
            local function syncPosition()
                if not toggle.Parent then return end
                local scale = Library.UIScale or 1
                if scale <= 0 then scale = 1 end
                local tAbs, tSize = toggle.AbsolutePosition, toggle.AbsoluteSize
                local cAbs, cSize = Container.AbsolutePosition, Container.AbsoluteSize
                local px = (tAbs.X - cAbs.X + tSize.X + 8) / scale
                local py = (tAbs.Y - cAbs.Y) / scale
                local palW = Palette.AbsoluteSize.X / scale
                local palH = Palette.AbsoluteSize.Y / scale
                local contW = cSize.X / scale
                local contH = cSize.Y / scale
                if px + palW > contW - 4 then
                    px = (tAbs.X - cAbs.X) / scale - palW - 8
                end
                if px < 4 then px = 4 end
                if py + palH > contH - 4 then
                    py = contH - palH - 4
                end
                if py < 4 then py = 4 end
                Palette.Position = UDim2.fromOffset(px, py)
            end

            local function closePalette()
                open = false
                Palette.Visible = false
                if syncConn then syncConn:Disconnect(); syncConn = nil end
            end

            local function openPalette()
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                open = true
                Palette.Visible = true
                syncPosition()
                if syncConn then syncConn:Disconnect() end
                syncConn = bind(RunService.Heartbeat, function()
                    if not open or not Palette.Visible then
                        open = false
                        if syncConn then syncConn:Disconnect(); syncConn = nil end
                        return
                    end
                    syncPosition()
                end)
            end

            bindTap(CloseBtn, closePalette)

            bindTap(toggle, function(pos)
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                local overSquare = false
                if pos then
                    local a, sz = ColorSquare.AbsolutePosition, ColorSquare.AbsoluteSize
                    overSquare = pos.X >= a.X - 6 and pos.X <= a.X + sz.X + 6 and pos.Y >= a.Y - 6 and pos.Y <= a.Y + sz.Y + 6
                end
                if overSquare then
                    if open then closePalette() else openPalette() end
                else
                    if open then closePalette() else obj:UpdateToggle() end
                end
            end)

            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(toggle, obj)
            end

            if obj.state and cfg.callback then
                task.spawn(function()
                    pcall(cfg.callback, true)
                end)
            end

            return obj
        end
        Module.create_colorpicker = Module.create_toggle_colorpicker

        function Module:create_note(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local isCustomColor = cfg.color ~= nil
            local accent = hexToColor(cfg.color, genv.accent or Color3.fromRGB(97, 62, 167))
            local STRIPE_INSET, STRIPE_W, PAD_RIGHT, PAD_Y, GAP_N = 8, 4, 12, 10, 6
            local TEXT_LEFT = STRIPE_INSET + STRIPE_W + 10

            local note = new("Frame", {
                Name = "Note",
                BackgroundColor3 = genv.tabcolor or Color3.fromRGB(27, 28, 33),
                BorderSizePixel = 0,
                ClipsDescendants = true,
            }, itemsSection)
            table.insert(genv.UIElements, note)
            corner(note, 10)

            local stripe = new("Frame", {
                Name = isCustomColor and "CustomStripe" or "NoteStripe",
                BackgroundColor3 = accent,
                BorderSizePixel = 0,
                Position = UDim2.new(0, STRIPE_INSET, 0, STRIPE_INSET),
                Size = UDim2.new(0, STRIPE_W, 1, -STRIPE_INSET * 2),
                ZIndex = 2,
            }, note)
            pill(stripe)
            if not isCustomColor then
                table.insert(genv.UIElements, stripe)
            end

            local content = new("Frame", {
                Name = "Content",
                BackgroundTransparency = 1,
                Position = UDim2.new(0, TEXT_LEFT, 0, PAD_Y),
                Size = UDim2.new(1, -TEXT_LEFT - PAD_RIGHT, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
            }, note)

            local contentLayout = new("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, GAP_N),
            }, content)

            local titleLabel = new("TextLabel", {
                Name = "Title",
                LayoutOrder = 1,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                FontFace = font(),
                TextColor3 = genv.tabtextcolor or WHITE,
                TextSize = 17,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
                TextWrapped = true,
                Text = cfg.title or "",
                Visible = cfg.title ~= nil and cfg.title ~= "",
            }, content)
            titleLabel:SetAttribute("ThemeText", true)
            table.insert(genv.UIElements, titleLabel)

            local descLabel = new("TextLabel", {
                Name = "Description",
                LayoutOrder = 2,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                FontFace = font(Enum.FontWeight.Medium),
                TextColor3 = GRAY,
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
                TextWrapped = true,
                Text = cfg.description or "",
                Visible = cfg.description ~= nil and cfg.description ~= "",
            }, content)

            registerItem(note, side, 40, cfg.title or cfg.description)

            local lastSetH = -1
            local applyingHeight = false
            local queuedApply = false
            local function applyHeight()
                queuedApply = false
                if applyingHeight then return end
                local ch = content.AbsoluteSize.Y
                if not ch or ch <= 0 then return end
                local targetH = ch + PAD_Y * 2
                if math.abs(targetH - lastSetH) < 1 then return end
                lastSetH = targetH
                applyingHeight = true
                pcall(updateItemHeight, note, targetH, false)
                applyingHeight = false
            end
            local function scheduleApply()
                if queuedApply then return end
                queuedApply = true
                task.defer(applyHeight)
            end

            content:GetPropertyChangedSignal("AbsoluteSize"):Connect(scheduleApply)
            contentLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(scheduleApply)
            task.defer(applyHeight)

            local obj = {flag = cfg.flag}
            function obj:GetValue() return descLabel.Text end
            function obj:SetValue(value)
                task.spawn(function()
                    local raw = tostring(value or "")
                    descLabel:SetAttribute("SourceText", raw)
                    if Library.MultiLanguageEnabled and Library.CurrentLanguage ~= "English" and raw ~= "" then
                        raw = Library:TranslateText(raw, nil, false)
                    end
                    descLabel.Text = raw
                    descLabel.Visible = raw ~= ""
                    task.defer(applyHeight)
                end)
            end
            function obj:SetTitle(value)
                task.spawn(function()
                    local raw = tostring(value or "")
                    titleLabel:SetAttribute("SourceText", raw)
                    if Library.MultiLanguageEnabled and Library.CurrentLanguage ~= "English" and raw ~= "" then
                        raw = Library:TranslateText(raw, nil, false)
                    end
                    titleLabel.Text = raw
                    titleLabel.Visible = raw ~= ""
                    task.defer(applyHeight)
                end)
            end
            function obj:SetColor(hex)
                task.spawn(function()
                    stripe.BackgroundColor3 = hexToColor(hex, accent)
                end)
            end

            if cfg.flag then Library:RegisterObject(cfg.flag, obj) end

            return obj
        end

        function Module:create_button(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local button = row("Button", "tabcolor")
            local canPin = (cfg.noPin ~= true) and (not tostring(cfg.flag or ""):find("^hud_"))
            local rightPad = (cfg.keybind and not IsMobile) and 68 or 20
            if canPin then rightPad = rightPad + 24 end
            local tLbl, dLbl = rowTexts(button, cfg.name, cfg.description, rightPad)
            attachTooltip(button, cfg.tooltip or cfg.desc, cfg.name, cfg.description, tLbl, dLbl)
            registerItem(button, side, ELEMENT_HEIGHT, cfg.name)

            local obj = {
                button = button,
                name = cfg.name,
                callback = cfg.callback,
            }
            local inlineKbBox = nil
            local pinBtn = nil
            local pinKbFlag = (type(cfg.keybind) == "table" and cfg.keybind.flag) or ((cfg.flag or cfg.name or "button") .. "_bind")

            local pressing = false
            local function fireButton()
                if obj and obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                if pressing then return end
                pressing = true
                local baseColor = genv.buttoncolor or genv.originalColor or Color3.fromRGB(27, 28, 33)
                local pressedColor = baseColor:lerp(WHITE, 0.12)
                TweenService:Create(button, TweenInfo.new(0.08), {BackgroundColor3 = pressedColor}):Play()
                task.delay(0.08, function()
                    TweenService:Create(button, TweenInfo.new(0.08), {BackgroundColor3 = genv.buttoncolor or baseColor}):Play()
                    pressing = false
                end)
                if cfg.flag then
                    Library.Flags[cfg.flag] = not Library.Flags[cfg.flag]
                    Library.save_flags()
                    if cfg.callback then task.spawn(cfg.callback, Library.Flags[cfg.flag]) end
                else
                    if cfg.callback then task.spawn(cfg.callback) end
                end
            end

            if canPin then
                local pinX = (cfg.keybind and not IsMobile) and -66 or -12
                local pinId = "pin_btn_" .. tostring(cfg.flag or cfg.name or "button")
                pinBtn = new("TextButton", {
                    Name = "PinBtn",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, pinX, 0.5, 0),
                    Size = UDim2.new(0, 20, 0, 20),
                    BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(24, 25, 30),
                    BorderSizePixel = 0,
                    AutoButtonColor = false,
                    Text = "",
                    ZIndex = 4,
                }, button)
                pinBtn:SetAttribute("Pinned", false)
                table.insert(genv.UIElements, pinBtn)
                corner(pinBtn, 5)
                local pinStroke = stroke(pinBtn, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.5)
                local pinIconHolder, pinParts = buildPinIcon(pinBtn, 5)
                attachTooltip(pinBtn, "Pin to screen & Keybind HUD")

                local function refreshPinVisual(pinned)
                    pinBtn:SetAttribute("Pinned", pinned == true)
                    TweenService:Create(pinBtn, TweenInfo.new(0.18), {
                        BackgroundColor3 = pinned and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.KeybindBox or Color3.fromRGB(24, 25, 30)),
                    }):Play()
                    TweenService:Create(pinIconHolder, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                        Rotation = pinned and 0 or 35,
                    }):Play()
                    local partCol = pinned and WHITE or Color3.fromRGB(155, 160, 178)
                    for _, pt in ipairs(pinParts) do
                        TweenService:Create(pt, TweenInfo.new(0.18), {BackgroundColor3 = partCol}):Play()
                    end
                    if pinStroke then
                        pinStroke.Color = pinned and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.uiline or Color3.fromRGB(45, 48, 60))
                    end
                end

                local function setBtnPinned(wantPinned, fromConfig)
                    if not fromConfig and obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    local existing = Library.ActionButtons and Library.ActionButtons[pinId]
                    if not wantPinned then
                        if existing and existing.btn and existing.btn.Parent then
                            existing.isPinned = false
                            Library:SetActionButtonVisible(pinId, false)
                        end
                        if Library.SetKeybindPinned then
                            Library:SetKeybindPinned(pinKbFlag, false)
                        end
                        refreshPinVisual(false)
                    else
                        if existing and existing.btn and existing.btn.Parent then
                            existing.isPinned = true
                            Library:SetActionButtonVisible(pinId, true)
                        else
                            local count = 0
                            for _ in pairs(Library.ActionButtons or {}) do count += 1 end
                            local rowIdx = count % 5
                            local colIdx = math.floor(count / 5)
                            Library:RegisterActionButton({
                                id = pinId,
                                name = cfg.name or pinId,
                                isToggle = false,
                                isPinned = true,
                                visible = true,
                                defaultPos = UDim2.new(math.clamp(0.86 - colIdx * 0.08, 0.15, 0.9), 0, math.clamp(0.28 + rowIdx * 0.11, 0.18, 0.82), 0),
                                callback = function()
                                    fireButton()
                                end,
                            })
                        end
                        if Library.SetKeybindPinned then
                            local curKey = tostring((Library.Flags and Library.Flags[pinKbFlag]) or (Library.savedFlags and Library.savedFlags[pinKbFlag]) or "None")
                            if curKey == "" then curKey = "None" end
                            Library.Flags[pinKbFlag] = curKey
                            Library:SetKeybindPinned(pinKbFlag, true, {
                                name = cfg.name or pinId,
                                key = curKey,
                                isButton = true,
                                managedInput = (inlineKbBox == nil),
                                toggle = fireButton,
                                callback = fireButton,
                            })
                        end
                        refreshPinVisual(true)
                    end
                    if not fromConfig then
                        Library.save_flags()
                    end
                end
                Library.PinControls = Library.PinControls or {}
                Library.PinControls[pinId] = setBtnPinned

                bindTap(pinBtn, function()
                    local existing = Library.ActionButtons and Library.ActionButtons[pinId]
                    local currentlyOn = existing and existing.btn and existing.btn.Parent and existing.btn.Visible
                    setBtnPinned(not currentlyOn, false)
                end)
            end

            bindTap(button, function(pos)
                if pos then
                    if pinBtn and pinBtn.Parent then
                        local pPos, pSize = pinBtn.AbsolutePosition, pinBtn.AbsoluteSize
                        if pos.X >= pPos.X - 2 and pos.X <= pPos.X + pSize.X + 2 and pos.Y >= pPos.Y - 2 and pos.Y <= pPos.Y + pSize.Y + 2 then
                            return
                        end
                    end
                    if inlineKbBox and inlineKbBox.Parent then
                        local kPos, kSize = inlineKbBox.AbsolutePosition, inlineKbBox.AbsoluteSize
                        if pos.X >= kPos.X - 2 and pos.X <= kPos.X + kSize.X + 2 and pos.Y >= kPos.Y - 2 and pos.Y <= kPos.Y + kSize.Y + 2 then
                            return
                        end
                    end
                end
                fireButton()
            end)

            local function addInlineKeybind(kbOpts)
                kbOpts = kbOpts or {}
                local kbLocked = obj.isLocked or ((cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium))
                local kbFlag = kbOpts.flag or ((cfg.flag or cfg.name or "button") .. "_bind")
                pinKbFlag = kbFlag
                local rawKey = kbOpts.default or kbOpts.keycode or "None"
                local defaultKey = (typeof(rawKey) == "EnumItem" and rawKey.Name) or tostring(rawKey)
                local activeKey = defaultKey
                if not kbLocked then
                    if Library.savedFlags and Library.savedFlags[kbFlag] ~= nil and Library.savedFlags[kbFlag] ~= "" then
                        activeKey = tostring(Library.savedFlags[kbFlag])
                    elseif Library.Flags and Library.Flags[kbFlag] ~= nil and Library.Flags[kbFlag] ~= "" then
                        activeKey = tostring(Library.Flags[kbFlag])
                    end
                end

                local Box = new("TextButton", {
                    Name = "InlineKeybindBox",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -12, 0.5, 0),
                    Size = UDim2.new(0, 48, 0, 20),
                    BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(24, 25, 30),
                    BorderSizePixel = 0,
                    Text = "",
                    ZIndex = 4,
                }, button)
                inlineKbBox = Box
                if pinBtn then
                    pinBtn.Position = UDim2.new(1, -66, 0.5, 0)
                end
                table.insert(genv.UIElements, Box)
                corner(Box, 4)
                stroke(Box, Color3.fromRGB(45, 48, 60), 1, 0.5)

                local KeyText = new("TextLabel", {
                    Size = UDim2.new(1, 0, 1, 0),
                    BackgroundTransparency = 1,
                    TextColor3 = WHITE,
                    FontFace = font(),
                    TextSize = 10,
                    Text = formatKeybindDisplay(activeKey),
                    ZIndex = 5,
                }, Box)

                Library.Flags[kbFlag] = activeKey
                Library:RegisterKeybind(kbFlag, cfg.name or kbFlag, activeKey, nil, fireButton, fireButton, true, { managedInput = false })

                local kbObj = {flag = kbFlag, isLocked = obj.isLocked}
                function kbObj:GetValue() return Library.Flags[kbFlag] end
                function kbObj:SetValue(v)
                    if obj.isLocked and not Library.IsPremium then return end
                    local strVal = tostring(v or "None")
                    Library.Flags[kbFlag] = strVal
                    Library:UpdateKeybind(kbFlag, strVal)
                    KeyText.Text = formatKeybindDisplay(strVal)
                end
                Library:RegisterObject(kbFlag, kbObj)

                local setting = false
                bindTap(Box, function()
                    if obj.isLocked and not Library.IsPremium then
                        Library:ShowPremiumPrompt()
                        return
                    end
                    if setting then return end
                    setting = true
                    Library.IsCapturingKeybind = true
                    KeyText.Text = "..."
                    local conn
                    task.defer(function()
                    conn = startKeybindCapture(function()
                        KeyText.Text = formatKeybindDisplay(Library.Flags[kbFlag] or "None")
                        setting = false
                        Library.IsCapturingKeybind = false
                    end, function(pressed)
                        Library.Flags[kbFlag] = pressed
                        Library:UpdateKeybind(kbFlag, pressed)
                        KeyText.Text = formatKeybindDisplay(pressed)
                        Library.save_flags(kbFlag)
                        setting = false
                        Library.IsCapturingKeybind = false
                    end)
                    end)
                end)

                bind(UserInputService.InputBegan, function(input, processed)
                    if (Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent) or processed or setting or Library.IsCapturingKeybind then return end
                    local current = Library.Flags[kbFlag]
                    if matchesKeybind(input, current) then
                        fireButton()
                    end
                end)
            end

            if cfg.keybind and not IsMobile then
                addInlineKeybind(type(cfg.keybind) == "table" and cfg.keybind or {})
            end

            function obj:AddKeybind(kbOpts)
                addInlineKeybind(kbOpts)
                return self
            end

            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(button, obj)
            end

            return obj
        end

        function Module.create_blocked_button(arg1, arg2)
            local cfg = resolve(arg1, arg2)
            local side = getSide(cfg)
            local button = row("Button", "tabcolor")
            local tLbl, dLbl = rowTexts(button, cfg.name or "Button", cfg.description, 20)
            attachTooltip(button, cfg.tooltip or cfg.desc, cfg.name or "Button", cfg.description, tLbl, dLbl)
            local obj = {isLocked = not Library.IsPremium}

            bindTap(button, function()
                if obj.isLocked and not Library.IsPremium then
                    if Library.ShowPremiumPrompt then
                        Library:ShowPremiumPrompt()
                    end
                    return
                end
                if cfg.callback then
                    pcall(cfg.callback)
                end
            end)

            Library:LockElement(button, obj)

            registerItem(button, side, ELEMENT_HEIGHT, cfg.name)
            return button
        end

        function Module:create_slider(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local PADL, PADR = 4, 4

            local slider = row("slider", "slider")

            local track = new("Frame", {
                Name = "trackcolor",
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 12, 0.78, 0),
                Size = UDim2.new(1, -24, 0, 5),
                BackgroundColor3 = genv.trackcolor or Color3.fromRGB(40, 40, 40),
                BorderSizePixel = 0,
                Active = true,
            }, slider)
            table.insert(genv.UIElements, track)
            pill(track)

            local fill = new("Frame", {
                Name = "sliderfill",
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.new(0, 0, 1, 0),
                BackgroundColor3 = genv.sliderfill or Color3.fromRGB(90, 90, 90),
                BorderSizePixel = 0,
            }, track)
            table.insert(genv.UIElements, fill)
            pill(fill)

            local knob = new("Frame", {
                Name = "knob",
                Size = UDim2.new(0, 15, 0, 15),
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                BackgroundColor3 = genv.knob or Color3.fromRGB(120, 120, 120),
                BorderSizePixel = 0,
                Active = true,
            }, track)
            table.insert(genv.UIElements, knob)
            pill(knob)

            local hole = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 0, 0.5, 0),
                Size = UDim2.new(0.5, 0, 0.5, 0),
                BackgroundColor3 = Color3.fromRGB(27, 28, 33),
                BorderSizePixel = 0,
            }, knob)
            pill(hole)

            local titleLbl = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 10, 0.32, 0),
                Size = UDim2.new(1, -92, 0, 13),
                BackgroundTransparency = 1,
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = 12,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = cfg.name or "",
            }, slider)

            local number = new("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -46, 0.32, 0),
                Size = UDim2.new(0, 44, 0, 13),
                BackgroundTransparency = 1,
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Right,
                Text = "0",
            }, slider)

            local minusBtn = new("TextButton", {
                Name = "SliderMinus",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -28, 0.32, 0),
                Size = UDim2.new(0, 16, 0, 16),
                BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(22, 23, 28),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                FontFace = font(Enum.FontWeight.Bold),
                Text = "-",
                TextColor3 = Color3.fromRGB(185, 190, 205),
                TextSize = 13,
                ZIndex = 5,
            }, slider)
            table.insert(genv.UIElements, minusBtn)
            corner(minusBtn, 4)
            stroke(minusBtn, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.5)

            local plusBtn = new("TextButton", {
                Name = "SliderPlus",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.32, 0),
                Size = UDim2.new(0, 16, 0, 16),
                BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(22, 23, 28),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                FontFace = font(Enum.FontWeight.Bold),
                Text = "+",
                TextColor3 = Color3.fromRGB(185, 190, 205),
                TextSize = 12,
                ZIndex = 5,
            }, slider)
            table.insert(genv.UIElements, plusBtn)
            corner(plusBtn, 4)
            stroke(plusBtn, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.5)

            attachTooltip(slider, cfg.tooltip or cfg.desc, cfg.name, cfg.description, titleLbl, nil)
            registerItem(slider, side, ELEMENT_HEIGHT, cfg.name)

            local min_v = tonumber(cfg.minimum_value or (cfg.range and cfg.range[1])) or 0
            local max_v = tonumber(cfg.maximum_value or (cfg.range and cfg.range[2])) or 100
            if max_v <= min_v then max_v = min_v + 1 end

            local step = tonumber(cfg.step or cfg.increment)
            if not step or step <= 0 then
                local range = max_v - min_v
                if min_v == math.floor(min_v) and max_v == math.floor(max_v) and range >= 1 then step = 1
                elseif range <= 1 then step = 0.01
                elseif range <= 10 then step = 0.1
                elseif range <= 100 then step = 0.5
                else step = 1 end
            end

            local decimals = 3
            if step >= 1 then decimals = 0
            elseif step >= 0.1 then decimals = 1
            elseif step >= 0.01 then decimals = 2 end

            local function roundValue(val)
                if type(val) ~= "number" then return min_v end
                local rounded = math.floor((val - min_v) / step + 0.5) * step + min_v
                rounded = math.clamp(rounded, min_v, max_v)
                if decimals > 0 then
                    rounded = tonumber(string.format("%." .. decimals .. "f", rounded)) or min_v
                else
                    rounded = math.floor(rounded + 0.5)
                end
                return math.clamp(rounded, min_v, max_v)
            end

            local function formatNumber(value)
                local sfx = cfg.suffix or ""
                if decimals > 0 then return string.format("%." .. decimals .. "f", value) .. sfx end
                return tostring(math.floor(value + 0.5)) .. sfx
            end

            local currentValue = roundValue(tonumber(cfg.value or cfg.default or cfg.currentvalue) or min_v)

            local function setFromPercent(percent, skipCallback)
                percent = math.clamp(tonumber(percent) or 0, 0, 1)
                fill.Size = UDim2.new(percent, 0, 1, 0)
                knob.Position = UDim2.new(percent, math.floor(7 - percent * 14), 0.5, 0)
                local final = roundValue(min_v + percent * (max_v - min_v))
                currentValue = final
                if cfg.flag then Library.Flags[cfg.flag] = final end
                number.Text = formatNumber(final)
                if not skipCallback and cfg.callback then cfg.callback(final) end
            end

            local function updateFromX(x)
                local trackWidth = track.AbsoluteSize.X
                if trackWidth <= 0 then return end
                local minX = track.AbsolutePosition.X
                setFromPercent((x - minX) / trackWidth)
            end

            local isLocked = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)
            local initialValue = currentValue
            if not isLocked then
                if cfg.flag and type(Library.Flags[cfg.flag]) == "number" then
                    initialValue = Library.Flags[cfg.flag]
                elseif cfg.flag and Library.savedFlags and type(Library.savedFlags[cfg.flag]) == "number" then
                    initialValue = Library.savedFlags[cfg.flag]
                end
            end
            currentValue = roundValue(initialValue)
            if cfg.flag then Library.Flags[cfg.flag] = currentValue end
            setFromPercent(math.clamp((currentValue - min_v) / (max_v - min_v), 0, 1), true)

            task.defer(function()
                if track.AbsoluteSize.X > 0 then
                    setFromPercent(math.clamp((currentValue - min_v) / (max_v - min_v), 0, 1), true)
                end
            end)

            local dragging = false
            local slideInput

            local function animate(sz)
                TweenService:Create(knob, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = sz}):Play()
            end

            local obj = {min = min_v, max = max_v, step = step, flag = cfg.flag, callback = cfg.callback, isLocked = isLocked}

            local function isOverStepBtn(pos)
                if not pos then return false end
                for _, sb in ipairs({minusBtn, plusBtn}) do
                    if sb and sb.Parent then
                        local bPos, bSize = sb.AbsolutePosition, sb.AbsoluteSize
                        if pos.X >= bPos.X - 2 and pos.X <= bPos.X + bSize.X + 2 and pos.Y >= bPos.Y - 2 and pos.Y <= bPos.Y + bSize.Y + 2 then
                            return true
                        end
                    end
                end
                return false
            end

            local function beginDrag(input)
                if dragging then return end
                if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
                if isOverStepBtn(input.Position) then return end
                if obj and obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                dragging = true
                slideInput = input
                Library.slider_drag = true
                Library.dragging = false
                itemsSection.ScrollingEnabled = false
                animate(UDim2.new(0, 19, 0, 19))
                TweenService:Create(fill, TweenInfo.new(0.12), {BackgroundColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
                TweenService:Create(number, TweenInfo.new(0.12), {TextColor3 = genv.accent or WHITE}):Play()
                updateFromX(input.Position.X)
            end

            local function endDrag()
                dragging = false
                Library.slider_drag = false
                itemsSection.ScrollingEnabled = true
                animate(UDim2.new(0, 15, 0, 15))
                TweenService:Create(fill, TweenInfo.new(0.2), {BackgroundColor3 = genv.sliderfill or genv.accent or Color3.fromRGB(90, 90, 90)}):Play()
                TweenService:Create(number, TweenInfo.new(0.2), {TextColor3 = WHITE}):Play()
                if cfg.flag then Library.save_flags(cfg.flag) end
            end

            track.InputBegan:Connect(beginDrag)
            knob.InputBegan:Connect(beginDrag)
            slider.InputBegan:Connect(beginDrag)

            bind(UserInputService.InputChanged, function(input)
                if not dragging then return end
                if input.UserInputType == Enum.UserInputType.Touch then
                    if input == slideInput then updateFromX(input.Position.X) end
                elseif input.UserInputType == Enum.UserInputType.MouseMovement then
                    updateFromX(input.Position.X)
                end
            end)

            bind(UserInputService.InputEnded, function(input)
                if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                    endDrag()
                end
            end)

            function obj:GetValue()
                if self.flag then return Library.Flags[self.flag] end
                return currentValue
            end
            function obj:SetValue(value, skipCallback)
                if self.isLocked and not Library.IsPremium then return end
                if type(value) ~= "number" or value ~= value then return end
                local span = self.max - self.min
                local pct = span > 0 and math.clamp((value - self.min) / span, 0, 1) or 0
                setFromPercent(pct, skipCallback == true)
                if not skipCallback and cfg.flag then
                    Library.save_flags(cfg.flag)
                end
            end
            obj.Set = obj.SetValue

            bindTap(minusBtn, function()
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                obj:SetValue(roundValue(currentValue - step))
            end)
            bindTap(plusBtn, function()
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                obj:SetValue(roundValue(currentValue + step))
            end)

            if cfg.flag then Library:RegisterObject(cfg.flag, obj) end
            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(slider, obj)
            end

            return obj
        end
        Module.create_slider2 = Module.create_slider

        local function buildTextEntry(cfg, side, nameKey, boxKey, rowName, boxName)
            local container = row(rowName, nameKey)
            local lbl = simpleLabel(container, cfg.name, 0.62)

            local box = new("TextBox", {
                Name = boxName,
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundColor3 = genv[boxKey] or Color3.fromRGB(22, 23, 27),
                BorderSizePixel = 0,
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.new(side == "middle" and 0.32 or 0.25, 0, 0, 24),
                ClearTextOnFocus = false,
                Text = "",
                PlaceholderText = cfg.placeholder or cfg.placeholdertext or "...",
                PlaceholderColor3 = Color3.fromRGB(150, 150, 150),
                TextColor3 = WHITE,
                TextSize = 13,
                FontFace = font(),
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ClipsDescendants = true,
                ZIndex = 3,
            }, container)
            table.insert(genv.UIElements, box)
            corner(box, 4)
            local boxStroke = stroke(box, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.4)
            local function updateBoxStroke(state)
                local targetCol = (state == "focus" or state == "hover") and (genv.accent or Color3.fromRGB(168, 85, 247)) or (genv.uiline or Color3.fromRGB(45, 48, 60))
                local targetTrans = state == "focus" and 0 or (state == "hover" and 0.15 or 0.4)
                TweenService:Create(boxStroke, TweenInfo.new(0.18), {Color = targetCol, Transparency = targetTrans}):Play()
            end
            box.Focused:Connect(function() updateBoxStroke("focus") end)
            box.FocusLost:Connect(function() updateBoxStroke("idle") end)
            box.MouseEnter:Connect(function() if not box:IsFocused() then updateBoxStroke("hover") end end)
            box.MouseLeave:Connect(function() if not box:IsFocused() then updateBoxStroke("idle") end end)
            attachTooltip(container, cfg.tooltip or cfg.desc, cfg.name, cfg.description, lbl, nil)
            registerItem(container, side, ELEMENT_HEIGHT, cfg.name)
            return box
        end

        function Module.create_input(arg1, arg2)
            local options = resolve(arg1, arg2)
            local cfg = {
                name = options.name or "Input",
                flag = options.flag or "input_flag",
                section = options.section or "left",
                placeholder = options.placeholder or options.placeholdertext or "",
                tooltip = options.tooltip or options.desc,
                locked = options.locked,
                premium = options.premium,
                is_premium = options.is_premium,
            }
            local side = getSide(cfg)
            local box = buildTextEntry(cfg, side, "inputButton", "InputBox", "Input", "InputBox")
            box.TextXAlignment = Enum.TextXAlignment.Center
            local isLockedInput = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)
            local initialText = isLockedInput and "" or (options.default or options.value or "")
            if not isLockedInput then
                if cfg.flag and Library.SavedSettings and type(Library.SavedSettings[cfg.flag]) == "string" then
                    initialText = Library.SavedSettings[cfg.flag]
                elseif cfg.flag and Library.savedFlags and type(Library.savedFlags[cfg.flag]) == "string" then
                    initialText = Library.savedFlags[cfg.flag]
                end
            end
            box.Text = initialText

            local obj = {value = box.Text, callback = options.callback, flag = cfg.flag, _box = box, isLocked = isLockedInput}

            function obj:UpdateInput(text, skipCallback)
                if self.isLocked and not Library.IsPremium then return end
                text = tostring(text or "")
                self.value = text
                box.Text = text
                Library.Flags[self.flag] = text
                if not skipCallback then
                    Library.save_flags(self.flag)
                    if self.callback then pcall(self.callback, text) end
                end
            end
            function obj:ClearInput() self:UpdateInput("") end
            function obj:GetInput() return box.Text end
            function obj:GetValue() return box.Text end
            function obj:SetValue(value, skipCallback) self:UpdateInput(value, skipCallback) end
            obj.Set = obj.SetValue

            Library.Flags[cfg.flag] = box.Text
            Library:RegisterObject(cfg.flag, obj)

            box:GetPropertyChangedSignal("Text"):Connect(function()
                if obj.isLocked and not Library.IsPremium then return end
                obj.value = box.Text
                Library.Flags[cfg.flag] = box.Text
                Library.save_flags(cfg.flag)
            end)

            box.FocusLost:Connect(function()
                if obj.isLocked and not Library.IsPremium then return end
                if obj.callback then obj.callback(box.Text) end
            end)

            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(box.Parent, obj)
                box.TextEditable = (Library.IsPremium == true)
            end

            return obj
        end

        function Module:create_keybind(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local isLockedKb = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)
            if IsMobile then
                local mobileKey = cfg.keycode or cfg.default or "H"
                local obj = {flag = cfg.flag, value = mobileKey, isLocked = isLockedKb}
                function obj:GetValue()
                    if self.flag then return Library.Flags[self.flag] end
                    return self.value
                end
                function obj:SetValue(value)
                    if self.isLocked and not Library.IsPremium then return end
                    self.value = value
                    if self.flag then Library.Flags[self.flag] = value end
                end
                if cfg.flag then Library:RegisterObject(cfg.flag, obj) end
                if isLockedKb and Library.LockedObjects then table.insert(Library.LockedObjects, obj) end
                return obj
            end
            local keybind = row("Keybind", "Keybind")
            local lbl = simpleLabel(keybind, cfg.name, 0.6)

            local Box = new("Frame", {
                Name = "KeybindBox",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.new(0, 50, 0, 22),
                BackgroundColor3 = genv.KeybindBox or Color3.fromRGB(24, 25, 30),
                BorderSizePixel = 0,
                ZIndex = 3,
            }, keybind)
            table.insert(genv.UIElements, Box)
            corner(Box, 4)
            stroke(Box, Color3.fromRGB(45, 48, 60), 1, 0.5)

            local KeyText = new("TextLabel", {
                Size = UDim2.new(1, -4, 1, -4),
                Position = UDim2.new(0.5, 0, 0.5, 0),
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundTransparency = 1,
                TextColor3 = WHITE,
                FontFace = font(),
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Center,
                ZIndex = 4,
            }, Box)

            attachTooltip(keybind, cfg.tooltip or cfg.desc, cfg.name, cfg.description, lbl, nil)
            registerItem(keybind, side, ELEMENT_HEIGHT, cfg.name)

            local function displayOf(value)
                if not value then return "" end
                return formatKeybindDisplay(value)
            end
            local rawDefault = cfg.keycode or cfg.default or "H"
            local defaultKey = (typeof(rawDefault) == "EnumItem" and rawDefault.Name) or tostring(rawDefault)
            local currentKey = defaultKey
            if not isLockedKb and cfg.flag then
                if Library.Flags[cfg.flag] then
                    currentKey = Library.Flags[cfg.flag]
                end
                if Library.savedFlags and Library.savedFlags[cfg.flag] then
                    currentKey = Library.savedFlags[cfg.flag]
                end
            end
            if cfg.flag then Library.Flags[cfg.flag] = currentKey end
            KeyText.Text = displayOf(currentKey)

            local kbState = false
            local isButtonKb = (cfg.isButton == true) or (cfg.flag == "toggleui")

            local obj = {flag = cfg.flag, callback = cfg.callback, value = currentKey, isLocked = isLockedKb}

            local function toggleKb()
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                if cfg.flag == "toggleui" then
                    Library:visible()
                    return
                end
                if isButtonKb then
                    if cfg.callback then
                        task.spawn(cfg.callback, nil, currentKey)
                    end
                    return
                end
                kbState = not kbState
                if cfg.callback then task.spawn(cfg.callback, kbState, currentKey) end
                if Library.UpdateKeybindList then Library:UpdateKeybindList() end
            end

            if cfg.flag then
                Library:RegisterKeybind(
                    cfg.flag,
                    cfg.name,
                    currentKey,
                    function()
                        if isButtonKb then return nil end
                        return kbState
                    end,
                    toggleKb,
                    toggleKb,
                    isButtonKb
                )
            end

            local function updateSize()
                Box.Size = UDim2.new(0, math.max(40, KeyText.TextBounds.X + 12), 0, 22)
            end
            KeyText:GetPropertyChangedSignal("Text"):Connect(updateSize)
            updateSize()

            local setting = false
            local lastBound = 0

            bindTap(keybind, function()
                if obj.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                if setting then return end
                if tick() - lastBound < 0.2 then return end
                setting = true
                Library.IsCapturingKeybind = true
                KeyText.Text = "..."
                task.defer(function()
                startKeybindCapture(function()
                    KeyText.Text = formatKeybindDisplay(currentKey)
                    updateSize()
                    setting = false
                    Library.IsCapturingKeybind = false
                    lastBound = tick()
                end, function(pressed)
                    currentKey = pressed
                    if cfg.flag then
                        Library.Flags[cfg.flag] = pressed
                        Library:UpdateKeybind(cfg.flag, pressed)
                        Library.save_flags(cfg.flag)
                    end
                    KeyText.Text = displayOf(pressed)
                    updateSize()
                    setting = false
                    Library.IsCapturingKeybind = false
                    lastBound = tick()
                end)
                end)
            end)

            bind(UserInputService.InputBegan, function(input, processed)
                if (Library.ActivePremiumPrompt and Library.ActivePremiumPrompt.Parent) or processed or setting or Library.IsCapturingKeybind then return end
                if cfg.flag == "toggleui" or cfg.flag == "search_ui_keybind" then return end
                if matchesKeybind(input, currentKey) then
                    toggleKb()
                end
            end)

            function obj:GetValue()
                if self.flag then return Library.Flags[self.flag] end
                return currentKey
            end
            function obj:SetValue(value)
                if self.isLocked and not Library.IsPremium then return end
                currentKey = value
                self.value = value
                if self.flag then
                    Library.Flags[self.flag] = value
                    Library:UpdateKeybind(self.flag, value)
                end
                KeyText.Text = displayOf(value)
                updateSize()
            end

            if cfg.flag then Library:RegisterObject(cfg.flag, obj) end
            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(keybind, obj)
            end

            return obj
        end

        local DropdownKeys = {
            inline_single = {row = "Dropdown", rowKey = "dropdowncolor", box = "Box", boxKey = "dropdownboxscolor", opt = "Options", optKey = "dropdownoptionscolor"},
            inline_multi = {row = "dropdown1", rowKey = "multidropdowncolor", box = "Box1", boxKey = "multidropdownboxcolor", opt = "Options1", optKey = "multidropdownoptioncolor"},
            side_single = {row = "SideDropdown", rowKey = "sidedropdowncolor", box = "SideBox", boxKey = "sidedropdownboxcolor", opt = "SideOptions", optKey = "sidedropdownoptionscolor"},
            side_multi = {row = "multisidedropdown", rowKey = "multisidedropdown", box = "multisidedropdownBox", boxKey = "multisidedropdownBox", opt = "multisidedropdownOptions", optKey = "multisidedropdownOptions"},
        }

        local function buildDropdown(cfg, multi, sideStyle)
            local side = getSide(cfg)
            sideStyle = sideStyle == true
            local keys = DropdownKeys[(sideStyle and "side_" or "inline_") .. (multi and "multi" or "single")]
            local OPT_H = sideStyle and 24 or 26
            local OPT_GAP, PT, PB, MAX_H = 4, 6, 6, 166
            local open = false
            local optionsHeight = 0
            local animToken = 0
            local searchQuery = ""

            local dropdownRow = row(keys.row, keys.rowKey)
            dropdownRow.ZIndex = 1
            if sideStyle then
                dropdownRow.ClipsDescendants = false
            end

            local Title
            if sideStyle then
                Title = new("TextLabel", {
                    Position = UDim2.new(0, 10, 0, (ELEMENT_HEIGHT - 15) / 2),
                    Size = UDim2.new(side == "middle" and 0.62 or 0.42, 0, 0, 15),
                    BackgroundTransparency = 1,
                    FontFace = font(),
                    TextColor3 = WHITE,
                    TextSize = 12,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = cfg.name or "",
                    ZIndex = 1,
                }, dropdownRow)
            end

            local Box = new("TextButton", {
                Name = keys.box,
                BackgroundColor3 = genv[keys.boxKey] or Color3.fromRGB(22, 23, 27),
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 2,
            }, dropdownRow)
            if sideStyle then
                Box.AnchorPoint = Vector2.new(1, 0)
                Box.Position = UDim2.new(1, -12, 0, (ELEMENT_HEIGHT - BOX_HEIGHT) / 2)
                local sideBoxWidth = side == "middle" and 0.32 or 0.55
                Box.Size = UDim2.new(sideBoxWidth, 0, 0, BOX_HEIGHT)
            else
                Box.AnchorPoint = Vector2.new(0.5, 0)
                Box.Position = UDim2.new(0.5, 0, 0, 5)
                Box.Size = UDim2.new(1, -12, 0, BOX_HEIGHT)
            end
            table.insert(genv.UIElements, Box)
            corner(Box, 6)
            local boxStroke = stroke(Box, genv.uiline or Color3.fromRGB(40, 42, 54), 1, 0.5)

            local Options
            if sideStyle then
                Options = new("ScrollingFrame", {
                    ScrollBarThickness = 2,
                    ScrollBarImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247),
                    ScrollBarImageTransparency = 0.25,
                    CanvasSize = UDim2.new(0, 0, 0, 0),
                    ScrollingDirection = Enum.ScrollingDirection.Y,
                    ElasticBehavior = Enum.ElasticBehavior.Never,
                    Active = true,
                }, Box)
            else
                Options = new("Frame", {}, Box)
            end
            Options.Name = keys.opt
            Options.BackgroundColor3 = genv[keys.optKey] or Color3.fromRGB(22, 23, 27)
            Options.BorderSizePixel = 0
            Options.ClipsDescendants = true
            Options.Position = UDim2.new(0, 0, 1, 5)
            Options.Size = UDim2.new(1, 0, 0, 0)
            Options.ZIndex = 3
            Options.Visible = false
            table.insert(genv.UIElements, Options)
            corner(Options, 8)
            local optStroke = stroke(Options, (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(genv.uiline or Color3.fromRGB(48, 52, 68), 0.55), 1, 0.2)

            new("UIPadding", {
                PaddingLeft = UDim.new(0, 6),
                PaddingRight = UDim.new(0, 6),
                PaddingTop = UDim.new(0, PT),
                PaddingBottom = UDim.new(0, PB),
            }, Options)

            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, OPT_GAP),
            }, Options)

            local rawOptions = type(cfg.options) == "table" and cfg.options or {}
            local filteredOptions = {}
            for _, optVal in ipairs(rawOptions) do
                if optVal ~= "Spooky Halloween" then
                    table.insert(filteredOptions, optVal)
                end
            end
            cfg.options = filteredOptions
            if cfg.option == "Spooky Halloween" then
                cfg.option = "Celestial Stardust"
            end
            local searchBox, searchStroke
            if #cfg.options > 6 or cfg.searchable then
                searchBox = new("TextBox", {
                    Name = "SearchBox",
                    Size = UDim2.new(1, 0, 0, 24),
                    BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 23),
                    BorderSizePixel = 0,
                    Text = "",
                    PlaceholderText = "Search...",
                    PlaceholderColor3 = Color3.fromRGB(140, 145, 160),
                    TextColor3 = WHITE,
                    TextSize = 11,
                    FontFace = font(),
                    TextXAlignment = Enum.TextXAlignment.Left,
                    LayoutOrder = 0,
                    ZIndex = 54,
                    ClipsDescendants = true,
                }, Options)
                corner(searchBox, 6)
                searchStroke = stroke(searchBox, genv.uiline or Color3.fromRGB(48, 52, 68), 1, 0.45)
                new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, searchBox)
                table.insert(genv.UIElements, searchBox)
            end

            local Selected = new("TextLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(0, sideStyle and 10 or 8, 0.5, 0),
                Size = UDim2.new(1, -34, 1, 0),
                ZIndex = 3,
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = 12,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, Box)

            local Arrow = new("ImageLabel", {
                Name = "Arrow",
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundTransparency = 1,
                Position = UDim2.new(1, -14, 0.5, 0),
                Size = UDim2.new(0, 10, 0, 10),
                ZIndex = 3,
                Image = "rbxassetid://17400678941",
            }, Box)

            Box.MouseEnter:Connect(function()
                local baseCol = genv[keys.boxKey] or Color3.fromRGB(22, 23, 27)
                TweenService:Create(Box, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    BackgroundColor3 = baseCol:lerp(WHITE, 0.08)
                }):Play()
                if boxStroke then
                    TweenService:Create(boxStroke, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                        Color = genv.accent or Color3.fromRGB(168, 85, 247),
                        Transparency = 0.25,
                    }):Play()
                end
                TweenService:Create(Arrow, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247)
                }):Play()
            end)
            Box.MouseLeave:Connect(function()
                if not open then
                    local baseCol = genv[keys.boxKey] or Color3.fromRGB(22, 23, 27)
                    TweenService:Create(Box, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                        BackgroundColor3 = baseCol
                    }):Play()
                    if boxStroke then
                        TweenService:Create(boxStroke, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                            Color = genv.uiline or Color3.fromRGB(40, 42, 54),
                            Transparency = 0.5,
                        }):Play()
                    end
                    TweenService:Create(Arrow, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                        ImageColor3 = WHITE
                    }):Play()
                end
            end)

            dropdownRow.MouseEnter:Connect(function()
                TweenService:Create(dropdownRow, TweenInfo.new(0.2), {
                    BackgroundColor3 = (genv[keys.rowKey] or Color3.fromRGB(27, 28, 33)):lerp(WHITE, 0.03)
                }):Play()
            end)
            dropdownRow.MouseLeave:Connect(function()
                TweenService:Create(dropdownRow, TweenInfo.new(0.3), {
                    BackgroundColor3 = genv[keys.rowKey] or Color3.fromRGB(27, 28, 33)
                }):Play()
            end)

            attachTooltip(dropdownRow, cfg.tooltip or cfg.desc, cfg.name, cfg.description, Title or Selected, nil)
            registerItem(dropdownRow, side, ELEMENT_HEIGHT, cfg.name)

            local placeholder
            if sideStyle then
                placeholder = multi and ((cfg.option and cfg.option ~= "") and cfg.option or "Select...") or (cfg.option or "")
            else
                placeholder = multi and (cfg.name or "") or (cfg.option or cfg.name or "")
            end

            local isLockedDrop = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)
            local D = {
                options = cfg.options or {},
                selectedOption = nil,
                selectedOptions = {},
                flag = cfg.flag,
                callback = cfg.callback,
                name = cfg.name,
                isLocked = isLockedDrop,
            }

            local function isSelected(value)
                if multi then return table.find(D.selectedOptions, value) ~= nil end
                return D.selectedOption == value
            end

            local function setText()
                if multi then
                    local hasVals = #D.selectedOptions > 0
                    Selected.Text = hasVals and table.concat(D.selectedOptions, ", ") or placeholder
                    Selected.TextColor3 = hasVals and WHITE or Color3.fromRGB(160, 165, 180)
                else
                    local hasVal = D.selectedOption ~= nil
                    Selected.Text = hasVal and tostring(D.selectedOption) or placeholder
                    Selected.TextColor3 = hasVal and WHITE or Color3.fromRGB(160, 165, 180)
                end
            end
            D.setText = setText

            local function setBump(active)
                if not sideStyle then return end
                dropdownRow.ZIndex = active and 50 or 1
                Box.ZIndex = active and 51 or 2
                Options.ZIndex = active and 52 or 3
                if Title then Title.ZIndex = active and 53 or 1 end
                Selected.ZIndex = active and 53 or 3
                Arrow.ZIndex = active and 53 or 3
                for _, child in ipairs(Options:GetChildren()) do
                    if child:IsA("TextButton") or child:IsA("TextBox") then
                        child.ZIndex = active and 53 or 4
                        local dot = child:FindFirstChild("SelDot")
                        if dot then dot.ZIndex = active and 54 or 5 end
                    end
                end
            end

            local function applyOpenSize()
                local h = sideStyle and math.min(optionsHeight, MAX_H) or optionsHeight
                TweenService:Create(Options, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Size = UDim2.new(1, 0, 0, h)}):Play()
                if not sideStyle then
                    local extra = (optionsHeight > 0) and (optionsHeight + 5) or 0
                    updateItemHeight(dropdownRow, ELEMENT_HEIGHT + extra)
                end
            end

            function D:open()
                if self.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                if Library.OpenDropdown and Library.OpenDropdown ~= D and Library.OpenDropdown.close then
                    pcall(function() Library.OpenDropdown:close() end)
                end
                Library.OpenDropdown = D
                open = true
                animToken += 1
                Options.Visible = true
                setBump(true)
                applyOpenSize()
                TweenService:Create(Arrow, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Rotation = 180, ImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247)}):Play()
                if boxStroke then
                    TweenService:Create(boxStroke, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Color = genv.accent or Color3.fromRGB(168, 85, 247), Transparency = 0.15}):Play()
                end
            end

            function D:close()
                if Library.OpenDropdown == D then
                    Library.OpenDropdown = nil
                end
                open = false
                animToken += 1
                local token = animToken
                itemsSection.ScrollingEnabled = true
                local tweenClose = TweenService:Create(Options, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Size = UDim2.new(1, 0, 0, 0)})
                tweenClose:Play()
                if not sideStyle then
                    updateItemHeight(dropdownRow, ELEMENT_HEIGHT)
                end
                TweenService:Create(Arrow, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Rotation = 0, ImageColor3 = WHITE}):Play()
                local baseCol = genv[keys.boxKey] or Color3.fromRGB(22, 23, 27)
                TweenService:Create(Box, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundColor3 = baseCol}):Play()
                if boxStroke then
                    TweenService:Create(boxStroke, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Color = genv.uiline or Color3.fromRGB(40, 42, 54), Transparency = 0.5}):Play()
                end
                tweenClose.Completed:Once(function()
                    if token ~= animToken then return end
                    Options.Visible = false
                    if sideStyle then
                        Options.CanvasPosition = Vector2.new(0, 0)
                        setBump(false)
                    end
                end)
            end

            function D:clear()
                for _, object in ipairs(Options:GetChildren()) do
                    if object:IsA("TextButton") then object:Destroy() end
                end
            end

            function D:update()
                self:clear()
                if optStroke then
                    optStroke.Color = (genv.accent or Color3.fromRGB(168, 85, 247)):lerp(genv.uiline or Color3.fromRGB(48, 52, 68), 0.55)
                end
                if sideStyle then
                    Options.ScrollBarImageColor3 = genv.accent or Color3.fromRGB(168, 85, 247)
                end
                if searchBox and searchBox.Parent then
                    searchBox.BackgroundColor3 = genv.uicontainer or Color3.fromRGB(18, 19, 23)
                    if searchStroke then searchStroke.Color = genv.uiline or Color3.fromRGB(48, 52, 68) end
                end
                local count = 0
                local cAccent = genv.accent or Color3.fromRGB(168, 85, 247)
                local isEclipse = (Library.Theme == "Eclipse" or Library.Theme == "Dark")
                local selTextColor = isEclipse and Color3.fromRGB(235, 238, 245) or cAccent
                for index, value in ipairs(self.options) do
                    local strVal = tostring(value)
                    if searchQuery == "" or string.find(string.lower(strVal), string.lower(searchQuery), 1, true) then
                        count += 1
                        local isSel = isSelected(value)
                        local btn = new("TextButton", {
                            Name = "Option",
                            LayoutOrder = index + 1,
                            BackgroundColor3 = isSel and cAccent or WHITE,
                            BackgroundTransparency = isSel and 0.85 or 1,
                            BorderSizePixel = 0,
                            AutoButtonColor = false,
                            Size = UDim2.new(1, 0, 0, OPT_H),
                            ZIndex = (sideStyle and open) and 53 or 4,
                            FontFace = font(isSel and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
                            TextColor3 = isSel and selTextColor or Color3.fromRGB(228, 232, 244),
                            TextSize = 12,
                            TextTransparency = isSel and 0 or 0.22,
                            TextTruncate = Enum.TextTruncate.AtEnd,
                            TextXAlignment = Enum.TextXAlignment.Left,
                            Text = strVal,
                        }, Options)
                        corner(btn, 6)
                        new("UIPadding", {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 22)}, btn)

                        local selDot = new("Frame", {
                            Name = "SelDot",
                            AnchorPoint = Vector2.new(1, 0.5),
                            Position = UDim2.new(1, 14, 0.5, 0),
                            Size = UDim2.new(0, 6, 0, 6),
                            BackgroundColor3 = selTextColor,
                            BorderSizePixel = 0,
                            Visible = isSel,
                            ZIndex = (sideStyle and open) and 54 or 5,
                        }, btn)
                        pill(selDot)

                        btn.MouseEnter:Connect(function()
                            local curSel = isSelected(value)
                            TweenService:Create(btn, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                                BackgroundColor3 = curSel and cAccent or WHITE,
                                BackgroundTransparency = curSel and 0.8 or 0.92,
                                TextTransparency = 0,
                            }):Play()
                        end)
                        btn.MouseLeave:Connect(function()
                            local curSel = isSelected(value)
                            local curEcl = (Library.Theme == "Eclipse" or Library.Theme == "Dark")
                            local curA = genv.accent or Color3.fromRGB(168, 85, 247)
                            local curSelCol = curEcl and Color3.fromRGB(235, 238, 245) or curA
                            btn.TextColor3 = curSel and curSelCol or Color3.fromRGB(228, 232, 244)
                            selDot.Visible = curSel
                            selDot.BackgroundColor3 = curSelCol
                            TweenService:Create(btn, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                                BackgroundColor3 = curSel and curA or WHITE,
                                BackgroundTransparency = curSel and 0.85 or 1,
                                TextTransparency = curSel and 0 or 0.22,
                            }):Play()
                        end)

                        bindTap(btn, function()
                            if multi then
                                local idx = table.find(D.selectedOptions, value)
                                if idx then
                                    table.remove(D.selectedOptions, idx)
                                else
                                    table.insert(D.selectedOptions, value)
                                end
                                if D.flag then Library.Flags[D.flag] = D.selectedOptions end
                                if D.callback then D.callback(D.selectedOptions) end
                                setText()
                                D:update()
                                if D.flag then Library.save_flags(D.flag) end
                            else
                                D.selectedOption = value
                                if D.flag then Library.Flags[D.flag] = value end
                                if D.callback then D.callback(value) end
                                setText()
                                D:update()
                                D:close()
                                if D.flag then Library.save_flags(D.flag) end
                            end
                        end)
                    end
                end

                local searchH = searchBox and (24 + OPT_GAP) or 0
                optionsHeight = 0
                if count > 0 or searchBox then
                    local itemsH = count > 0 and (count * OPT_H + (count - 1) * OPT_GAP) or 0
                    optionsHeight = itemsH + PT + PB + searchH
                end
                if sideStyle then
                    Options.CanvasSize = UDim2.new(0, 0, 0, optionsHeight)
                end
                if open then applyOpenSize() end
            end

            if searchBox then
                searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                    searchQuery = searchBox.Text
                    D:update()
                end)
            end

            function D:UpdateOptions(newOptions)
                self.options = newOptions or {}
                if multi then self.selectedOptions = {} end
                if self.flag == "savedconfigs" then
                    self.selectedOption = Library.ActiveConfig or "None"
                end
                setText()
                self:update()
            end

            function D:GetValue()
                if multi then return self.selectedOptions end
                return self.selectedOption
            end

            function D:SetValue(value, ignoreCallback)
                if self.isLocked and not Library.IsPremium then return end
                if multi then
                    if type(value) ~= "table" then return end
                    self.selectedOptions = value
                    if self.flag then Library.Flags[self.flag] = value end
                    if not ignoreCallback and self.callback then pcall(self.callback, value) end
                else
                    self.selectedOption = value
                    if self.flag then Library.Flags[self.flag] = value end
                    if not ignoreCallback and self.callback then pcall(self.callback, value) end
                end
                setText()
                self:update()
            end
            D.Set = D.SetValue

            function D:SetOption(newOptions, default)
                self:UpdateOptions(newOptions)
                if default ~= nil then
                    self:SetValue(default)
                end
            end
            D.SetOptions = D.SetOption
            D.set_options = D.UpdateOptions
            D.update_options = D.UpdateOptions

            table.insert(allRegisteredDropdowns, D)

            if cfg.flag == "savedconfigs" then
                D.selectedOption = Library.ActiveConfig or "None"
            elseif not D.isLocked then
                local saved = (cfg.flag and Library.SavedSettings and Library.SavedSettings[cfg.flag]) or (cfg.flag and Library.savedFlags and Library.savedFlags[cfg.flag])
                if saved == "Spooky Halloween" then
                    saved = "Celestial Stardust"
                elseif cfg.flag == "setting_ambience" and (saved == "Frost Snowfall" or saved == "Winter Wonderland" or saved == "Snowy Christmas") then
                    saved = "Christmas"
                end
                if multi then
                    if type(saved) == "table" then D.selectedOptions = saved end
                else
                    if saved ~= nil then D.selectedOption = saved end
                end
            end

            setText()
            D:update()

            if cfg.flag then
                Library.Flags[cfg.flag] = multi and D.selectedOptions or D.selectedOption
                Library:RegisterObject(cfg.flag, D)
            end

            if sideStyle then
                Options.MouseEnter:Connect(function()
                    itemsSection.ScrollingEnabled = false
                end)
                Options.MouseLeave:Connect(function()
                    itemsSection.ScrollingEnabled = true
                end)
            end

            bindTap(Box, function(pos)
                if pos and open and pos.Y > Box.AbsolutePosition.Y + Box.AbsoluteSize.Y then
                    return
                end
                if D.isLocked and not Library.IsPremium then
                    Library:ShowPremiumPrompt()
                    return
                end
                if open then D:close() else D:open() end
            end)

            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(dropdownRow, D)
            end

            return D
        end

        function Module:create_dropdown(arg)
            local cfg = resolve(self, arg)
            return buildDropdown(cfg, cfg and cfg.multi == true, false)
        end

        function Module:create_multidropdown(arg)
            return buildDropdown(resolve(self, arg), true, false)
        end

        function Module:create_sidedropdown(arg)
            return buildDropdown(resolve(self, arg), false, true)
        end

        function Module:create_multisidedropdown(arg)
            return buildDropdown(resolve(self, arg), true, true)
        end

        function Module:create_priority(arg)
            local cfg = resolve(self, arg)
            local side = getSide(cfg)
            local flag = cfg.flag or cfg.name or "priority_list"
            local isLocked = (cfg.locked == true or cfg.premium == true or cfg.is_premium == true) and (not Library.IsPremium)

            local defaultItems = {}
            local rawItems = cfg.items or cfg.options or cfg.default or {}
            if type(rawItems) == "table" then
                for _, item in ipairs(rawItems) do
                    local s = tostring(item)
                    if s ~= "" and not table.find(defaultItems, s) then
                        table.insert(defaultItems, s)
                    end
                end
            end

            local function normalizeOrder(saved)
                local out = {}
                if type(saved) == "table" then
                    for _, item in ipairs(saved) do
                        local s = tostring(item)
                        if table.find(defaultItems, s) and not table.find(out, s) then
                            table.insert(out, s)
                        elseif #defaultItems == 0 and s ~= "" and not table.find(out, s) then
                            table.insert(out, s)
                        end
                    end
                end
                for _, item in ipairs(defaultItems) do
                    if not table.find(out, item) then
                        table.insert(out, item)
                    end
                end
                return out
            end

            local currentOrder
            if not isLocked and Library.savedFlags and type(Library.savedFlags[flag]) == "table" then
                currentOrder = normalizeOrder(Library.savedFlags[flag])
            else
                currentOrder = normalizeOrder(defaultItems)
            end

            local ROW_H = 26
            local ROW_GAP = 4
            local hasDesc = cfg.description ~= nil and cfg.description ~= ""
            local HEADER_H = hasDesc and 42 or 30
            local PAD_B = 8
            local function calcHeight(count)
                if count <= 0 then return HEADER_H + PAD_B end
                return HEADER_H + count * ROW_H + math.max(0, count - 1) * ROW_GAP + PAD_B
            end

            local card = new("Frame", {
                Name = "PriorityList",
                BackgroundColor3 = genv.tabcolor or Color3.fromRGB(27, 28, 33),
                BorderSizePixel = 0,
                ClipsDescendants = true,
                ZIndex = 2,
            }, itemsSection)
            table.insert(genv.UIElements, card)
            corner(card, 8)
            stroke(card, genv.uiline or Color3.fromRGB(45, 48, 60), 1, 0.5)

            local titleLbl = new("TextLabel", {
                Position = UDim2.new(0, 10, 0, hasDesc and 7 or 8),
                Size = UDim2.new(1, -66, 0, 14),
                BackgroundTransparency = 1,
                FontFace = font(),
                TextColor3 = WHITE,
                TextSize = 13,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = cfg.name or "Priority",
                ZIndex = 3,
            }, card)

            local descLbl = nil
            if hasDesc then
                descLbl = new("TextLabel", {
                    Position = UDim2.new(0, 10, 0, 23),
                    Size = UDim2.new(1, -20, 0, 12),
                    BackgroundTransparency = 1,
                    FontFace = font(Enum.FontWeight.Regular),
                    TextColor3 = GRAY,
                    TextSize = 10,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    Text = cfg.description,
                    ZIndex = 3,
                }, card)
            end

            new("TextLabel", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -10, 0, 8),
                Size = UDim2.new(0, 48, 0, 13),
                BackgroundTransparency = 1,
                FontFace = font(Enum.FontWeight.SemiBold),
                Text = "#1 Top",
                TextColor3 = GRAY,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = 3,
            }, card)

            local listHolder = new("Frame", {
                Name = "PriorityItems",
                Position = UDim2.new(0, 8, 0, HEADER_H),
                Size = UDim2.new(1, -16, 1, -(HEADER_H + PAD_B)),
                BackgroundTransparency = 1,
                ZIndex = 3,
            }, card)
            new("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, ROW_GAP),
            }, listHolder)

            attachTooltip(card, cfg.tooltip or cfg.desc, cfg.name, cfg.description, titleLbl, descLbl)
            registerItem(card, side, calcHeight(#currentOrder), cfg.name)

            local function copyOrder(src)
                local out = {}
                for i, v in ipairs(src) do out[i] = v end
                return out
            end

            local obj = {
                value = copyOrder(currentOrder),
                flag = flag,
                callback = cfg.callback,
                isLocked = isLocked,
                name = cfg.name,
            }

            local rowUiRefs = {}
            local rebuildRows

            local function pruneRowRefs()
                for ref in pairs(rowUiRefs) do
                    local idx = table.find(genv.UIElements, ref)
                    if idx then
                        table.remove(genv.UIElements, idx)
                    end
                end
                table.clear(rowUiRefs)
            end

            local function applyOrder(newOrder, skipCallback)
                currentOrder = normalizeOrder(newOrder)
                obj.value = copyOrder(currentOrder)
                Library.Flags[flag] = copyOrder(currentOrder)
                rebuildRows()
                updateItemHeight(card, calcHeight(#currentOrder), false)
                if not skipCallback then
                    Library.save_flags(flag)
                    if obj.callback then
                        task.spawn(obj.callback, copyOrder(currentOrder))
                    end
                end
            end

            rebuildRows = function()
                pruneRowRefs()
                for _, child in ipairs(listHolder:GetChildren()) do
                    if not child:IsA("UIListLayout") then
                        child:Destroy()
                    end
                end
                local n = #currentOrder
                local acc = genv.accent or Color3.fromRGB(239, 68, 68)
                local boxCol = genv.KeybindBox or Color3.fromRGB(24, 25, 30)
                local rowBg = genv.uicontainer or Color3.fromRGB(18, 19, 23)
                local lineCol = genv.uiline or Color3.fromRGB(45, 48, 60)

                for i, itemName in ipairs(currentOrder) do
                    local rowFrame = new("Frame", {
                        Name = "PriorityRow",
                        LayoutOrder = i,
                        Size = UDim2.new(1, 0, 0, ROW_H),
                        BackgroundColor3 = rowBg,
                        BorderSizePixel = 0,
                        ZIndex = 4,
                    }, listHolder)
                    rowUiRefs[rowFrame] = true
                    table.insert(genv.UIElements, rowFrame)
                    corner(rowFrame, 6)
                    stroke(rowFrame, lineCol, 1, 0.55)

                    local isTop = (i == 1)
                    local badge = new("TextLabel", {
                        Name = isTop and "PriorityTopBadge" or "PriorityBadge",
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, 5, 0.5, 0),
                        Size = UDim2.new(0, 18, 0, 18),
                        BackgroundColor3 = isTop and acc or boxCol,
                        BorderSizePixel = 0,
                        FontFace = font(Enum.FontWeight.Bold),
                        Text = tostring(i),
                        TextColor3 = WHITE,
                        TextSize = 10,
                        ZIndex = 5,
                    }, rowFrame)
                    rowUiRefs[badge] = true
                    table.insert(genv.UIElements, badge)
                    corner(badge, 5)

                    new("TextLabel", {
                        AnchorPoint = Vector2.new(0, 0.5),
                        Position = UDim2.new(0, 29, 0.5, 0),
                        Size = UDim2.new(1, -78, 0, 14),
                        BackgroundTransparency = 1,
                        FontFace = font(isTop and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
                        Text = itemName,
                        TextColor3 = isTop and WHITE or Color3.fromRGB(210, 214, 226),
                        TextSize = 12,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 5,
                    }, rowFrame)

                    local canUp = (i > 1)
                    local upBtn = new("TextButton", {
                        Name = "PriorityBtn",
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.new(1, -26, 0.5, 0),
                        Size = UDim2.new(0, 18, 0, 18),
                        BackgroundColor3 = boxCol,
                        BorderSizePixel = 0,
                        AutoButtonColor = false,
                        FontFace = font(Enum.FontWeight.Bold),
                        Text = "^",
                        TextColor3 = canUp and WHITE or GRAY,
                        TextTransparency = canUp and 0 or 0.65,
                        TextSize = 11,
                        ZIndex = 5,
                    }, rowFrame)
                    rowUiRefs[upBtn] = true
                    table.insert(genv.UIElements, upBtn)
                    corner(upBtn, 4)
                    stroke(upBtn, lineCol, 1, 0.5)

                    local canDown = (i < n)
                    local downBtn = new("TextButton", {
                        Name = "PriorityBtn",
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.new(1, -5, 0.5, 0),
                        Size = UDim2.new(0, 18, 0, 18),
                        BackgroundColor3 = boxCol,
                        BorderSizePixel = 0,
                        AutoButtonColor = false,
                        FontFace = font(Enum.FontWeight.Bold),
                        Text = "v",
                        TextColor3 = canDown and WHITE or GRAY,
                        TextTransparency = canDown and 0 or 0.65,
                        TextSize = 10,
                        ZIndex = 5,
                    }, rowFrame)
                    rowUiRefs[downBtn] = true
                    table.insert(genv.UIElements, downBtn)
                    corner(downBtn, 4)
                    stroke(downBtn, lineCol, 1, 0.5)

                    if canUp then
                        bindTap(upBtn, function()
                            if obj.isLocked and not Library.IsPremium then
                                Library:ShowPremiumPrompt()
                                return
                            end
                            local nextOrder = copyOrder(currentOrder)
                            nextOrder[i], nextOrder[i - 1] = nextOrder[i - 1], nextOrder[i]
                            applyOrder(nextOrder, false)
                        end)
                    end

                    if canDown then
                        bindTap(downBtn, function()
                            if obj.isLocked and not Library.IsPremium then
                                Library:ShowPremiumPrompt()
                                return
                            end
                            local nextOrder = copyOrder(currentOrder)
                            nextOrder[i], nextOrder[i + 1] = nextOrder[i + 1], nextOrder[i]
                            applyOrder(nextOrder, false)
                        end)
                    end
                end
            end

            function obj:GetValue()
                return copyOrder(currentOrder)
            end
            function obj:GetTop()
                return currentOrder[1]
            end
            function obj:SetValue(newOrder, skipCallback)
                if self.isLocked and not Library.IsPremium then return end
                applyOrder(newOrder, skipCallback == true)
            end
            obj.Set = obj.SetValue
            function obj:SetItems(newItems, skipCallback)
                defaultItems = {}
                if type(newItems) == "table" then
                    for _, item in ipairs(newItems) do
                        local s = tostring(item)
                        if s ~= "" and not table.find(defaultItems, s) then
                            table.insert(defaultItems, s)
                        end
                    end
                end
                applyOrder(defaultItems, skipCallback == true)
            end

            Library.Flags[flag] = copyOrder(currentOrder)
            Library:RegisterObject(flag, obj)
            rebuildRows()

            if (cfg.locked or cfg.premium or cfg.is_premium) then
                Library:LockElement(card, obj)
            end

            return obj
        end

        function Module.create_divider(arg1, arg2)
            local cfg
            if arg1 == Module and type(arg2) == "string" then
                local low = arg2:lower()
                if low == "left" or low == "right" or low == "middle" then
                    cfg = { section = low }
                else
                    cfg = { name = arg2 }
                end
            elseif arg1 ~= Module and type(arg1) == "string" then
                local low = arg1:lower()
                if low == "left" or low == "right" or low == "middle" then
                    cfg = { section = low }
                else
                    cfg = resolve(arg1, arg2)
                end
            else
                cfg = resolve(arg1, arg2)
            end
            local side = getSide(cfg)
            local labelText = cfg.name or cfg.text or cfg.title
            local hasLabel = type(labelText) == "string" and labelText ~= ""
            local dividerHeight = hasLabel and 18 or 14

            local div = new("Frame", {
                Name = "Divider",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, dividerHeight),
                ZIndex = 2,
            }, itemsSection)

            if hasLabel then
                local lbl = new("TextLabel", {
                    Name = "DividerLabel",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(0.5, 0, 0.5, 0),
                    Size = UDim2.new(0, 0, 0, 14),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundTransparency = 1,
                    FontFace = font(Enum.FontWeight.SemiBold),
                    Text = string.upper(labelText),
                    TextColor3 = GRAY,
                    TextSize = 10,
                    ZIndex = 3,
                }, div)

                local leftLine = new("Frame", {
                    Name = "DividerLine",
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 4, 0.5, 0),
                    Size = UDim2.new(0.5, -16, 0, 1),
                    BackgroundColor3 = genv.uiline or Color3.fromRGB(74, 57, 103),
                    BackgroundTransparency = 0.15,
                    BorderSizePixel = 0,
                    ZIndex = 3,
                }, div)
                corner(leftLine, 1)

                local rightLine = new("Frame", {
                    Name = "DividerLine",
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -4, 0.5, 0),
                    Size = UDim2.new(0.5, -16, 0, 1),
                    BackgroundColor3 = genv.uiline or Color3.fromRGB(74, 57, 103),
                    BackgroundTransparency = 0.15,
                    BorderSizePixel = 0,
                    ZIndex = 3,
                }, div)
                corner(rightLine, 1)

                local function syncLabelLines()
                    if not lbl or not lbl.Parent or not div.Parent then return end
                    local halfWidth = div.AbsoluteSize.X * 0.5
                    local lineW = math.max(8, math.floor(halfWidth - (lbl.AbsoluteSize.X * 0.5 + 14)))
                    leftLine.Size = UDim2.new(0, lineW, 0, 1)
                    rightLine.Size = UDim2.new(0, lineW, 0, 1)
                end
                div:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncLabelLines)
                lbl:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncLabelLines)
                task.defer(syncLabelLines)
                table.insert(genv.UIElements, leftLine)
                table.insert(genv.UIElements, rightLine)
            else
                local lineDiv = new("Frame", {
                    Name = "DividerLine",
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 4, 0.5, 0),
                    Size = UDim2.new(1, -8, 0, 1),
                    BackgroundColor3 = genv.uiline or Color3.fromRGB(74, 57, 103),
                    BackgroundTransparency = 0.15,
                    BorderSizePixel = 0,
                    ZIndex = 3,
                }, div)
                corner(lineDiv, 1)
                new("UIGradient", {
                    Transparency = NumberSequence.new{
                        NumberSequenceKeypoint.new(0, 0.7),
                        NumberSequenceKeypoint.new(0.5, 0.05),
                        NumberSequenceKeypoint.new(1, 0.7),
                    },
                }, lineDiv)
                table.insert(genv.UIElements, lineDiv)
            end

            registerItem(div, side, dividerHeight, "")
            return div
        end

        function Module.create_devider(arg1, arg2)
            return Module.create_divider(arg1, arg2)
        end

        function Module:create_custom_card(side, height, buildFn)
            local cardFrame = new("Frame", {
                Name = "CustomCard",
                BackgroundColor3 = genv.tabcolor or Color3.fromRGB(24, 25, 32),
                BorderSizePixel = 0,
                ClipsDescendants = true,
                ZIndex = 3,
            }, itemsSection)
            corner(cardFrame, 12)
            table.insert(genv.UIElements, cardFrame)
            registerItem(cardFrame, side or "middle", height or 120, "")
            if buildFn then
                buildFn(cardFrame, function(newH)
                    updateItemHeight(cardFrame, newH, false)
                end)
            end
            return cardFrame
        end

        return Module
    end


    task.defer(function()
        if not hasFinishedLoading then
            Library:FinishLoading()
        end
    end)

    Library.WindowController.create_tab = function(selfOrName, nameOrIcon, iconId)
        if type(selfOrName) == "table" and type(selfOrName.name) == "string" then
            return Library.Tab.create_tab(Library.Tab, selfOrName)
        elseif type(nameOrIcon) == "table" and type(nameOrIcon.name) == "string" then
            return Library.Tab.create_tab(Library.Tab, nameOrIcon)
        end
        local tabName = (type(selfOrName) == "string") and selfOrName or nameOrIcon
        local tabIcon = (type(selfOrName) == "string") and nameOrIcon or iconId
        return Library.Tab.create_tab(Library.Tab, tabName, tabIcon)
    end
    Library.WindowController.Tab = Library.WindowController.create_tab
    Library.WindowController.FinishLoading = function()
        Library:FinishLoading()
    end
    Library.WindowController.Notify = function(_, opts)
        return Library:Notify(opts)
    end
    Library.WindowController.Prompt = function(_, opts)
        return Library:Prompt(opts)
    end
    Library.WindowController.SetAtmosphereEnabled = function(_, val)
        return Library:SetAtmosphereEnabled(val)
    end
    Library.WindowController.SetAtmosphere = function(_, val)
        return Library:SetAtmosphere(val)
    end
    Library.WindowController.SetAtmosphereColor = function(_, val)
        return Library:SetAtmosphereColor(val)
    end
    Library.WindowController.SetScale = function(_, s)
        return Library:SetScale(s)
    end
    Library.WindowController.SetFPSCap = function(_, v)
        return Library:SetFPSCap(v)
    end
    Library.WindowController.Toggle = function(_)
        Library:visible()
    end
    Library.WindowController.toggle = Library.WindowController.Toggle
    Library.WindowController.destroy = function(_)
        Library:Unload()
    end
    Library.WindowController.Destroy = Library.WindowController.destroy
    Library.WindowController.Unload = Library.WindowController.destroy
    Library.WindowController.ListConfigs = function(_)
        return Library:ListConfigs()
    end
    Library.WindowController.SaveConfig = function(_, name)
        return Library:SaveConfig(name)
    end
    Library.WindowController.LoadConfig = function(_, name)
        return Library:LoadConfig(name)
    end
    Library.WindowController.DeleteConfig = function(_, name)
        return Library:DeleteConfig(name)
    end
    Library.WindowController.RefreshConfigs = function(_)
        return Library:RefreshConfigs()
    end
    Library.WindowController.ExportConfig = function(_, name)
        return Library:ExportConfig(name)
    end
    Library.WindowController.ImportConfig = function(_, rawCode, saveName)
        return Library:ImportConfig(rawCode, saveName)
    end
    Library.WindowController.Caps = Library.Caps
    Library.WindowController.IsWeak = Library.IsWeak
    Library.WindowController.CanMemoryHack = Library.CanMemoryHack
    Library.WindowController.CheckCapability = function(_, name)
        return Library:CheckCapability(name)
    end

    do
        local creatorTab = Library.Tab.create_tab(Library.Tab, {
            name = "Creator",
            icon = "Star",
            isCreatorMiniTab = true,
        })

        local accent = genv.accent or Color3.fromRGB(244, 63, 94)
        local goldCol = Color3.fromRGB(251, 191, 36)
        local goldDeep = Color3.fromRGB(245, 158, 11)
        local mintCol = Color3.fromRGB(52, 211, 153)
        local cardBg = Color3.fromRGB(20, 21, 28)
        local tileBg = Color3.fromRGB(27, 28, 37)
        local lineCol = Color3.fromRGB(48, 50, 66)
        local subCol = Color3.fromRGB(154, 160, 180)
        local creatorThemeRefs = { accentBtns = {}, accentStrokes = {}, accentIcons = {} }
        local nGames = tostring(#SupportedGames)
        local BANNER_URL = "https://raw.githubusercontent.com/m00ndiety/Visual/main/banner.jpg"
        local BANNER_CACHE = "Moondiety/V2/Assets/discord_banner.jpg"

        local function loadRemoteBanner(imgLabel, url, localPath)
            local getAsset = getcustomasset or getsynasset
            if not getAsset then return end
            if isfile and isfile(localPath) then
                local okRead, data = pcall(readfile, localPath)
                if okRead and type(data) == "string" and #data > 1000 then
                    local okAsset, asset = pcall(getAsset, localPath)
                    if okAsset and asset and imgLabel and imgLabel.Parent then
                        imgLabel.Image = asset
                        return
                    end
                end
            end
            task.spawn(function()
                local body = nil
                if httpRequest then
                    local okReq, res = pcall(httpRequest, {Url = url, Method = "GET"})
                    if okReq and type(res) == "table" and type(res.Body) == "string" and #res.Body > 1000 then
                        body = res.Body
                    end
                end
                if not body and type(game.HttpGet) == "function" then
                    local okGet, res = pcall(game.HttpGet, game, url)
                    if okGet and type(res) == "string" and #res > 1000 then
                        body = res
                    end
                end
                if body and writefile then
                    ensureFolder("Moondiety")
                    ensureFolder("Moondiety/V2")
                    ensureFolder("Moondiety/V2/Assets")
                    pcall(writefile, localPath, body)
                    if isfile and isfile(localPath) then
                        local okAsset, asset = pcall(getAsset, localPath)
                        if okAsset and asset and imgLabel and imgLabel.Parent then
                            imgLabel.Image = asset
                        end
                    end
                end
            end)
        end

        local function inviteCopy()
            if setclipboard then
                pcall(setclipboard, "https://discord.gg/moondiety")
            elseif copyclipboard then
                pcall(copyclipboard, "https://discord.gg/moondiety")
            end
            if Library.JoinDiscord then
                pcall(function() Library:JoinDiscord("moondiety") end)
            end
            Library:Notify({
                Title = "Copied",
                Content = "Discord link copied",
                Duration = 3,
                Type = "Success",
            })
        end

        local function txt(parent, text, size, weight, color, pos, sz, extra)
            local props = {
                BackgroundTransparency = 1,
                FontFace = font(weight),
                Text = text,
                TextSize = size,
                TextColor3 = color,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Top,
                Position = pos,
                Size = sz,
                ZIndex = 6,
            }
            if extra then
                for k, v in pairs(extra) do props[k] = v end
            end
            return new("TextLabel", props, parent)
        end

        local function solidButton(parent, label, pos, sz, anchor, color, hoverColor, textColor, onTap, useAccent)
            local initCol = useAccent and (genv.accent or Color3.fromRGB(244, 63, 94)) or color
            local b = new("TextButton", {
                AnchorPoint = anchor,
                Position = pos,
                Size = sz,
                BackgroundColor3 = initCol,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 8,
            }, parent)
            corner(b, 9)
            if useAccent then
                table.insert(creatorThemeRefs.accentBtns, b)
            end
            new("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                FontFace = font(Enum.FontWeight.Bold),
                Text = label,
                TextColor3 = textColor,
                TextSize = 12,
                ZIndex = 9,
            }, b)
            b.MouseEnter:Connect(function()
                local c = useAccent and (genv.accent or Color3.fromRGB(244, 63, 94)) or color
                local hc = useAccent and c:lerp(WHITE, 0.15) or hoverColor
                TweenService:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = hc}):Play()
            end)
            b.MouseLeave:Connect(function()
                local c = useAccent and (genv.accent or Color3.fromRGB(244, 63, 94)) or color
                TweenService:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = c}):Play()
            end)
            bindTap(b, onTap)
            return b
        end

        local function verifiedTick(parent, order)
            return new("TextLabel", {
                LayoutOrder = order,
                BackgroundTransparency = 1,
                Size = UDim2.new(0, 20, 0, 20),
                Font = Enum.Font.GothamBold,
                Text = utf8.char(0xE000),
                TextColor3 = WHITE,
                TextSize = 17,
                TextYAlignment = Enum.TextYAlignment.Center,
                ZIndex = 9,
            }, parent)
        end

        local function dot(parent, order, color)
            local d = new("Frame", {
                LayoutOrder = order,
                Size = UDim2.new(0, 7, 0, 7),
                BackgroundColor3 = color,
                BorderSizePixel = 0,
                ZIndex = 9,
            }, parent)
            corner(d, 4)
            return d
        end

        local function rowLayout(parent, gap)
            new("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                SortOrder = Enum.SortOrder.LayoutOrder,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Padding = UDim.new(0, gap),
            }, parent)
        end

        creatorTab:create_custom_card("middle", 156, function(card)
            card.BackgroundColor3 = cardBg
            stroke(card, lineCol, 1, 0.3)

            local banner = new("Frame", {
                Name = "BannerHolder",
                Size = UDim2.new(1, 0, 0, 98),
                BackgroundColor3 = Color3.fromRGB(48, 16, 36),
                BorderSizePixel = 0,
                ClipsDescendants = true,
                ZIndex = 4,
            }, card)
            new("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 24, 52)),
            }, banner)

            local bannerImg = new("ImageLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Image = "",
                ScaleType = Enum.ScaleType.Crop,
                ZIndex = 5,
            }, banner)
            loadRemoteBanner(bannerImg, BANNER_URL, BANNER_CACHE)

            local fade = new("Frame", {
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.new(0, 0, 1, 0),
                Size = UDim2.new(1, 0, 0, 48),
                BackgroundColor3 = cardBg,
                BorderSizePixel = 0,
                ZIndex = 6,
            }, banner)
            new("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(1, 0),
                }),
            }, fade)

            local iconWrap = new("Frame", {
                Position = UDim2.new(0, 16, 0, 68),
                Size = UDim2.new(0, 56, 0, 56),
                BackgroundColor3 = Color3.fromRGB(11, 11, 15),
                BorderSizePixel = 0,
                ZIndex = 8,
            }, card)
            corner(iconWrap, 14)
            stroke(iconWrap, cardBg, 4, 0)
            new("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.new(0, 38, 0, 38),
                BackgroundTransparency = 1,
                Image = "rbxassetid://85678543701264",
                ImageColor3 = Color3.fromRGB(230, 35, 65),
                ZIndex = 9,
            }, iconWrap)

            local nameRow = new("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 84, 0, 105),
                Size = UDim2.new(1, -218, 0, 22),
                ZIndex = 8,
            }, card)
            rowLayout(nameRow, 5)
            txt(nameRow, "Moondiety", 18, Enum.FontWeight.ExtraBold, WHITE, nil, UDim2.new(0, 0, 1, 0), {
                AutomaticSize = Enum.AutomaticSize.X,
                LayoutOrder = 1,
                TextYAlignment = Enum.TextYAlignment.Center,
                ZIndex = 9,
            })
            verifiedTick(nameRow, 2)

            local statsRow = new("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 84, 0, 130),
                Size = UDim2.new(1, -218, 0, 16),
                ZIndex = 8,
            }, card)
            rowLayout(statsRow, 6)
            dot(statsRow, 1, Color3.fromRGB(34, 197, 94))
            local onlineLbl = txt(statsRow, discordFetched and discordOnlineCountStr or "5.0k Online", 11, Enum.FontWeight.Medium, Color3.fromRGB(226, 232, 240), nil, UDim2.new(0, 0, 1, 0), {
                AutomaticSize = Enum.AutomaticSize.X,
                LayoutOrder = 2,
                TextYAlignment = Enum.TextYAlignment.Center,
                ZIndex = 9,
            })
            dot(statsRow, 3, Color3.fromRGB(110, 116, 135))
            local membersLbl = txt(statsRow, discordFetched and discordMemberCountStr or "153.3k Members", 11, Enum.FontWeight.Medium, subCol, nil, UDim2.new(0, 0, 1, 0), {
                AutomaticSize = Enum.AutomaticSize.X,
                LayoutOrder = 4,
                TextYAlignment = Enum.TextYAlignment.Center,
                ZIndex = 9,
            })
            table.insert(discordStatsListeners, function(members, online)
                if onlineLbl and onlineLbl.Parent then onlineLbl.Text = online end
                if membersLbl and membersLbl.Parent then membersLbl.Text = members end
            end)

            solidButton(card, "Join Server", UDim2.new(1, -16, 0, 108), UDim2.new(0, 114, 0, 34), Vector2.new(1, 0), accent, accent:lerp(WHITE, 0.15), WHITE, inviteCopy, true)
        end)

        creatorTab:create_custom_card("middle", 88, function(card)
            card.BackgroundColor3 = cardBg
            stroke(card, lineCol, 1, 0.3)

            new("ImageLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Image = "rbxassetid://109797740454839",
                ScaleType = Enum.ScaleType.Crop,
                ImageTransparency = 0.12,
                ZIndex = 3,
            }, card)
            local shade = new("Frame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundColor3 = cardBg,
                BorderSizePixel = 0,
                ZIndex = 4,
            }, card)
            new("UIGradient", {
                Rotation = 0,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.02),
                    NumberSequenceKeypoint.new(0.55, 0.16),
                    NumberSequenceKeypoint.new(1, 0.78),
                }),
            }, shade)

            txt(card, "100% Keyless scripts hub", 15, Enum.FontWeight.Bold, WHITE, UDim2.new(0, 16, 0, 14), UDim2.new(1, -200, 0, 18))
            txt(card, "Skip the daily key links other hubs force on you. Moondiety runs keyless across " .. nGames .. " games.", 11, Enum.FontWeight.Medium, Color3.fromRGB(190, 196, 214), UDim2.new(0, 16, 0, 36), UDim2.new(1, -200, 0, 36), {TextWrapped = true})

            local gb = new("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -16, 0.5, 0),
                Size = UDim2.new(0, 156, 0, 36),
                BackgroundColor3 = tileBg,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 8,
            }, card)
            corner(gb, 9)
            local gbStroke = stroke(gb, accent, 1, 0.35)
            local gbIcon = new("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 11, 0.5, 0),
                Size = UDim2.new(0, 14, 0, 14),
                BackgroundTransparency = 1,
                Image = "rbxassetid://10723395215",
                ImageColor3 = accent:lerp(WHITE, 0.25),
                ZIndex = 9,
            }, gb)
            table.insert(creatorThemeRefs.accentStrokes, gbStroke)
            table.insert(creatorThemeRefs.accentIcons, gbIcon)
            new("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 29, 0, 0),
                Size = UDim2.new(1, -35, 1, 0),
                FontFace = font(Enum.FontWeight.Bold),
                Text = "All " .. nGames .. " Games",
                TextColor3 = WHITE,
                TextSize = 12,
                ZIndex = 9,
            }, gb)
            gb.MouseEnter:Connect(function()
                TweenService:Create(gb, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(36, 37, 48)}):Play()
                TweenService:Create(gbStroke, TweenInfo.new(0.15), {Transparency = 0.05}):Play()
            end)
            gb.MouseLeave:Connect(function()
                TweenService:Create(gb, TweenInfo.new(0.15), {BackgroundColor3 = tileBg}):Play()
                TweenService:Create(gbStroke, TweenInfo.new(0.15), {Transparency = 0.35}):Play()
            end)
            bindTap(gb, function()
                Library:OpenSupportedGames()
            end)
        end)

        creatorTab:create_custom_card("middle", 306, function(card)
            card.BackgroundColor3 = cardBg
            stroke(card, goldCol, 1, 0.55)

            local glow = new("Frame", {
                Size = UDim2.new(1, 0, 0, 74),
                BackgroundColor3 = goldCol,
                BorderSizePixel = 0,
                ZIndex = 3,
            }, card)
            new("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.85),
                    NumberSequenceKeypoint.new(1, 1),
                }),
            }, glow)

            new("ImageLabel", {
                Position = UDim2.new(0, 16, 0, 14),
                Size = UDim2.new(0, 30, 0, 30),
                BackgroundTransparency = 1,
                Image = "rbxassetid://85526302253445",
                ZIndex = 6,
            }, card)
            txt(card, "Creator Program", 16, Enum.FontWeight.Bold, WHITE, UDim2.new(0, 54, 0, 12), UDim2.new(1, -130, 0, 19))
            txt(card, "Post a video on TikTok, YouTube, Instagram, etc. to get perks", 11, Enum.FontWeight.Medium, subCol, UDim2.new(0, 54, 0, 32), UDim2.new(1, -120, 0, 15))

            local viewsPill = new("Frame", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -16, 0, 17),
                Size = UDim2.new(0, 48, 0, 21),
                BackgroundColor3 = goldCol,
                BackgroundTransparency = 0.86,
                BorderSizePixel = 0,
                ZIndex = 6,
            }, card)
            corner(viewsPill, 10)
            stroke(viewsPill, goldCol, 1, 0.45)
            new("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                FontFace = font(Enum.FontWeight.Bold),
                Text = "NEW",
                TextColor3 = Color3.fromRGB(253, 224, 71),
                TextSize = 10,
                ZIndex = 7,
            }, viewsPill)

            local tilesRow = new("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 16, 0, 62),
                Size = UDim2.new(1, -32, 0, 88),
                ZIndex = 6,
            }, card)
            new("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 8),
            }, tilesRow)

            local perks = {
                {icon = "rbxassetid://10709818626", title = "Lifetime Premium", sub = "All paid features unlocked"},
                {icon = "rbxassetid://10747373426", title = "Discord Roles", sub = "Creator & Premium roles"},
                {icon = "rbxassetid://10734966248", title = "Creator Badge", sub = "Gold icon on your GUI"},
            }
            for i, perk in ipairs(perks) do
                local tile = new("Frame", {
                    LayoutOrder = i,
                    Size = UDim2.new(1 / 3, -16 / 3, 1, 0),
                    BackgroundColor3 = tileBg,
                    BorderSizePixel = 0,
                    ZIndex = 6,
                }, tilesRow)
                corner(tile, 10)
                stroke(tile, lineCol, 1, 0.45)
                local ring = new("Frame", {
                    Position = UDim2.new(0, 11, 0, 11),
                    Size = UDim2.new(0, 28, 0, 28),
                    BackgroundColor3 = goldCol,
                    BackgroundTransparency = 0.85,
                    BorderSizePixel = 0,
                    ZIndex = 7,
                }, tile)
                corner(ring, 14)
                new("ImageLabel", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.new(0, 15, 0, 15),
                    BackgroundTransparency = 1,
                    Image = perk.icon,
                    ImageColor3 = goldCol,
                    ZIndex = 8,
                }, ring)
                txt(tile, perk.title, 12, Enum.FontWeight.Bold, WHITE, UDim2.new(0, 11, 0, 46), UDim2.new(1, -22, 0, 15), {ZIndex = 7})
                txt(tile, perk.sub, 10, Enum.FontWeight.Medium, subCol, UDim2.new(0, 11, 0, 63), UDim2.new(1, -22, 0, 18), {TextWrapped = true, ZIndex = 7})
            end

            new("Frame", {
                Position = UDim2.new(0, 16, 0, 162),
                Size = UDim2.new(1, -32, 0, 1),
                BackgroundColor3 = lineCol,
                BackgroundTransparency = 0.35,
                BorderSizePixel = 0,
                ZIndex = 6,
            }, card)

            local rules = {
                "Post on TikTok, YouTube, Insta, etc. using any Moondiety game script",
                "Include discord.gg/moondiety in the video or description",
                "Hit 1,000 views (long video) or 5,000 (short), then open a ticket",
            }
            for i, ruleText in ipairs(rules) do
                local yPos = 172 + (i - 1) * 24
                local badge = new("Frame", {
                    Position = UDim2.new(0, 16, 0, yPos + 4),
                    Size = UDim2.new(0, 15, 0, 15),
                    BackgroundColor3 = mintCol,
                    BackgroundTransparency = 0.82,
                    BorderSizePixel = 0,
                    ZIndex = 6,
                }, card)
                corner(badge, 8)
                new("TextLabel", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    FontFace = font(Enum.FontWeight.Bold),
                    Text = tostring(i),
                    TextColor3 = mintCol,
                    TextSize = 9,
                    ZIndex = 7,
                }, badge)
                txt(card, ruleText, 11, Enum.FontWeight.Medium, Color3.fromRGB(216, 222, 236), UDim2.new(0, 38, 0, yPos), UDim2.new(1, -54, 0, 23), {
                    TextWrapped = true,
                    TextYAlignment = Enum.TextYAlignment.Center,
                    ZIndex = 7,
                })
            end

            solidButton(card, "Apply in Discord", UDim2.new(0, 16, 0, 256), UDim2.new(1, -32, 0, 36), Vector2.new(0, 0), goldDeep, goldCol, Color3.fromRGB(18, 15, 10), inviteCopy)
        end)
        local curSubName = tostring((options and options.SubName) or (genv and genv.hubsubname) or ""):lower()
        local isUnivMode = isDualWindow or (curSubName:find("universal") ~= nil)
        if not isUnivMode then
            creatorTab:create_custom_card("middle", 84, function(card)
                card.BackgroundColor3 = cardBg
                stroke(card, lineCol, 1, 0.3)

                txt(card, "Universal Script", 15, Enum.FontWeight.Bold, WHITE, UDim2.new(0, 16, 0, 14), UDim2.new(1, -200, 0, 18))
                txt(card, "Run Moondiety Universal at the same time as this game script.", 11, Enum.FontWeight.Medium, Color3.fromRGB(190, 196, 214), UDim2.new(0, 16, 0, 36), UDim2.new(1, -200, 0, 34), {TextWrapped = true})

                local ub = new("TextButton", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -16, 0.5, 0),
                    Size = UDim2.new(0, 156, 0, 36),
                    BackgroundColor3 = tileBg,
                    BorderSizePixel = 0,
                    AutoButtonColor = false,
                    Text = "",
                    ZIndex = 8,
                }, card)
                corner(ub, 9)
                local ubStroke = stroke(ub, accent, 1, 0.35)
                local ubIcon = new("ImageLabel", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 11, 0.5, 0),
                    Size = UDim2.new(0, 14, 0, 14),
                    BackgroundTransparency = 1,
                    Image = "rbxassetid://10723404337",
                    ImageColor3 = accent:lerp(WHITE, 0.25),
                    ZIndex = 9,
                }, ub)
                table.insert(creatorThemeRefs.accentStrokes, ubStroke)
                table.insert(creatorThemeRefs.accentIcons, ubIcon)
                new("TextLabel", {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, 29, 0, 0),
                    Size = UDim2.new(1, -35, 1, 0),
                    FontFace = font(Enum.FontWeight.Bold),
                    Text = "Load Universal",
                    TextColor3 = WHITE,
                    TextSize = 12,
                    ZIndex = 9,
                }, ub)
                ub.MouseEnter:Connect(function()
                    TweenService:Create(ub, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(36, 37, 48)}):Play()
                    TweenService:Create(ubStroke, TweenInfo.new(0.15), {Transparency = 0.05}):Play()
                end)
                ub.MouseLeave:Connect(function()
                    TweenService:Create(ub, TweenInfo.new(0.15), {BackgroundColor3 = tileBg}):Play()
                    TweenService:Create(ubStroke, TweenInfo.new(0.15), {Transparency = 0.35}):Play()
                end)
                bindTap(ub, function()
                    Library:LoadUniversalScript()
                end)
            end)
        end

        Library.CreatorThemeUpdater = function()
            local cAccent = genv.accent or Color3.fromRGB(244, 63, 94)
            for _, b in ipairs(creatorThemeRefs.accentBtns) do
                if b and b.Parent then b.BackgroundColor3 = cAccent end
            end
            for _, s in ipairs(creatorThemeRefs.accentStrokes) do
                if s and s.Parent then s.Color = cAccent end
            end
            for _, ic in ipairs(creatorThemeRefs.accentIcons) do
                if ic and ic.Parent then ic.ImageColor3 = cAccent:lerp(WHITE, 0.25) end
            end
        end
    end

    do
        local builtinSettings = Library.Tab.create_tab(Library.Tab, {
            name = "Settings",
            icon = Library.Icons.Settings,
            isBuiltinSettingsTab = true,
        })
        Library.BuiltinSettingsTab = builtinSettings
        Library:BuildBuiltinSettingsTab(builtinSettings)
    end

    return Library.WindowController
end


return Library
