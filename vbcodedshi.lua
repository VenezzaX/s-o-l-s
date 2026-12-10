--[[
    BIOME HOP • SOL'S RNG x ADO (FAST + MARI/JESTER UI TELEPORTER + MONEY + SHOW BIOME LOCK)
    Save as biomehop.lua in your executor's workspace folder (or host on GitHub).
]]

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TS = game:GetService("TeleportService")
local HS = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local LogService = game:GetService("LogService")

local lp = Players.LocalPlayer

local FOLDER = "Sols_Webhook"
local WEBHOOK_FILE = FOLDER .. "/webhook.json"
local CONFIG_FILE = FOLDER .. "/config.json"
local SESSION_FILE = FOLDER .. "/session.json"
local BG_FILE = FOLDER .. "/carbon_bg.png"
local BG_URL = "https://github.com/MizunoSync/WASOR/blob/main/WASOR_Assets/carbon_bg.png?raw=true"

-- Configure seu link RAW do GitHub aqui quando subir o arquivo:
-- Exemplo: "https://raw.githubusercontent.com/SEU_USUARIO/SEU_REPO/main/biomehop.lua"
local GITHUB_RAW_URL = ""
local AUTOEXEC_ENABLED = true

local MAX_SAFE_INT = 9007199254740991 -- 2^53 - 1 (evita integer limit / overflow)

local globalEnv = (type(getgenv) == "function" and getgenv()) or _G
local runToken = tostring(os.clock()) .. "_" .. tostring(math.random(100000, 999999))
globalEnv.BIOMEHOP_RUN_TOKEN = runToken

local function isCurrentInstance(): boolean
    return globalEnv.BIOMEHOP_RUN_TOKEN == runToken
end

-- =========================================================
-- HELPERS & FILE PERSISTENCE
-- =========================================================

local function isFiniteNumber(n: any): boolean
    return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

local function clampSafeInt(n: number, minVal: number?, maxVal: number?): number
    if not isFiniteNumber(n) then
        return minVal or 0
    end
    local lo = minVal or -MAX_SAFE_INT
    local hi = maxVal or MAX_SAFE_INT
    local clamped = math.clamp(n, lo, hi)
    if clamped >= 0 then
        return math.floor(clamped)
    end
    return math.ceil(clamped)
end

local function toSafeNumber(v: any, fallback: number?): number?
    local num = tonumber(v)
    if type(num) == "number" and isFiniteNumber(num) then
        return math.clamp(num, -MAX_SAFE_INT, MAX_SAFE_INT)
    end
    return fallback
end

local function ensureFolder(path: string?)
    local target = path or FOLDER
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" then
            if not isfolder(target) then
                makefolder(target)
            end
        end
    end)
end

ensureFolder(FOLDER)

local function cleanText(s: any): string
    if type(s) ~= "string" and type(s) ~= "number" then
        return ""
    end
    local ok, res = pcall(function()
        return tostring(s)
            :gsub("<[^>]+>", "")
            :gsub("^%s+", "")
            :gsub("%s+$", "")
    end)
    return (ok and type(res) == "string") and res or ""
end

local function safeGetText(obj: Instance?): string
    if not obj then
        return ""
    end
    local ok, res = pcall(function()
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            return cleanText(obj.Text)
        end
        return ""
    end)
    return (ok and type(res) == "string") and res or ""
end

local function norm(s: any): string
    local ok, res = pcall(function()
        local str = cleanText(s):upper():gsub("[^A-Z0-9]", "")
        str = str:gsub("^THE", "")
        return str
    end)
    return (ok and type(res) == "string") and res or ""
end

local function formatDuration(seconds: any): string
    local raw = toSafeNumber(seconds, 0) or 0
    local sec = clampSafeInt(raw, 0, MAX_SAFE_INT)
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then
        return ("%dh %02dm %02ds"):format(h, m, s)
    end
    return ("%dm %02ds"):format(m, s)
end

local function formatMoney(n: any): string
    local raw = toSafeNumber(n, 0) or 0
    local ok, formatted = pcall(function()
        local num = clampSafeInt(raw, -MAX_SAFE_INT, MAX_SAFE_INT)
        local sign = num < 0 and "-" or ""
        local absNum = math.abs(num)
        local s = ("%.0f"):format(absNum)
        local iterations = 0
        while iterations < 10 do
            iterations += 1
            local k
            s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
            if k == 0 then
                break
            end
        end
        return sign .. "$" .. s
    end)
    return (ok and type(formatted) == "string") and formatted or "$0"
end

local function parseFormattedNumber(raw: any): number?
    if type(raw) == "number" then
        if not isFiniteNumber(raw) then
            return nil
        end
        return clampSafeInt(raw, 0, MAX_SAFE_INT)
    end
    if type(raw) ~= "string" then
        return nil
    end

    local ok, parsed = pcall(function()
        local s = cleanText(raw):upper()
        if s == "" or #s > 32 then
            return nil
        end

        local mult = 1
        if s:match("K$") then
            mult = 1e3
            s = s:gsub("K$", "")
        elseif s:match("M$") then
            mult = 1e6
            s = s:gsub("M$", "")
        elseif s:match("B$") then
            mult = 1e9
            s = s:gsub("B$", "")
        elseif s:match("T$") then
            mult = 1e12
            s = s:gsub("T$", "")
        elseif s:match("QD$") or s:match("QA$") then
            mult = 1e15
            s = s:gsub("Q[DA]$", "")
        end

        s = s:gsub("[%$€£¥%s,]", "")
        if s == "" or not s:match("^[%+%-]?%d+%.?%d*$") then
            return nil
        end

        local num = tonumber(s)
        if type(num) ~= "number" or not isFiniteNumber(num) then
            return nil
        end

        local total = num * mult
        if not isFiniteNumber(total) or total < 0 then
            return nil
        end

        return clampSafeInt(total, 0, MAX_SAFE_INT)
    end)

    return (ok and type(parsed) == "number") and parsed or nil
end

local function getHttpRequestFn()
    return request
        or http_request
        or (syn and syn.request)
        or (fluxus and fluxus.request)
        or (http and http.request)
end

local function httpGetRaw(url: string)
    local body: string? = nil
    local statusCode = 200

    local req = getHttpRequestFn()
    if type(req) == "function" then
        local ok, res = pcall(req, {
            Url = url,
            Method = "GET"
        })
        if ok and type(res) == "table" then
            statusCode = toSafeNumber(res.StatusCode, 200) or 200
            if type(res.Body) == "string" and res.Body ~= "" then
                body = res.Body
            end
        end
    end

    if not body and statusCode ~= 429 then
        local ok, resBody = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(resBody) == "string" and resBody ~= "" then
            body = resBody
        end
    end

    return body, statusCode
end

local function buildReloadPayload(): string
    local cleanGitUrl = cleanText(GITHUB_RAW_URL)
    local lines = {
        "repeat task.wait(0.5) until game:IsLoaded() and game:GetService('Players').LocalPlayer",
        "task.wait(1.2)"
    }

    if cleanGitUrl:match("^https?://") then
        lines[#lines + 1] = ([[
            local okRemote, src = pcall(function()
                if request then
                    local r = request({ Url = %q, Method = "GET" })
                    if type(r) == "table" and type(r.Body) == "string" and #r.Body > 50 then
                        return r.Body
                    end
                end
                return game:HttpGet(%q)
            end)
            if okRemote and type(src) == "string" and #src > 50 then
                if writefile then
                    pcall(writefile, "biomehop.lua", src)
                end
                local fn = loadstring(src)
                if type(fn) == "function" then
                    fn()
                    return
                end
            end
        ]]):format(cleanGitUrl, cleanGitUrl)
    end

    lines[#lines + 1] = [[
        if isfile and readfile and isfile("biomehop.lua") then
            local localSrc = readfile("biomehop.lua")
            local fn = loadstring(localSrc)
            if type(fn) == "function" then
                fn()
            end
        end
    ]]

    return table.concat(lines, "\n")
end

local queueArmedAt = 0
local function armQueueOnTeleport(force: boolean?)
    if not isCurrentInstance() then
        return
    end
    if not force and (os.clock() - queueArmedAt < 1.5) then
        return
    end
    queueArmedAt = os.clock()

    local qot = queue_on_teleport
        or (syn and syn.queue_on_teleport)
        or (fluxus and fluxus.queue_on_teleport)
        or (queueonteleport)

    if type(qot) == "function" then
        pcall(qot, buildReloadPayload())
    end
end

local function syncAutoexecFile()
    if not AUTOEXEC_ENABLED or type(writefile) ~= "function" then
        return
    end
    pcall(function()
        ensureFolder("autoexec")
        local cleanGitUrl = cleanText(GITHUB_RAW_URL)
        if cleanGitUrl:match("^https?://") then
            writefile("autoexec/biomehop.lua", buildReloadPayload())
        elseif type(isfile) == "function" and type(readfile) == "function" and isfile("biomehop.lua") then
            local src = readfile("biomehop.lua")
            if type(src) == "string" and #src > 50 then
                writefile("autoexec/biomehop.lua", src)
            end
        end
    end)
end

armQueueOnTeleport(true)
syncAutoexecFile()

-- =========================================================
-- DYNAMIC EXECUTOR & IDENTITY CHECK
-- =========================================================

local function sendCoreGuiNotification(title: string, text: string, duration: number?)
    local dur = toSafeNumber(duration, 8) or 8
    task.spawn(function()
        for _ = 1, 12 do
            local ok = pcall(function()
                StarterGui:SetCore("SendNotification", {
                    Title = cleanText(title),
                    Text = cleanText(text),
                    Duration = dur
                })
            end)
            if ok then
                break
            end
            task.wait(0.5)
        end
    end)
end

local function detectExecutorEnvironment()
    local execName = "Unknown Executor"
    local execVersion = ""

    local idExec = identifyexecutor or getexecutorname
    if type(idExec) == "function" then
        local ok, name, ver = pcall(idExec)
        if ok and type(name) == "string" and cleanText(name) ~= "" then
            execName = cleanText(name)
            if type(ver) == "string" and cleanText(ver) ~= "" then
                execVersion = cleanText(ver)
            end
        end
    end

    local level: number? = nil
    local getIdFn = getthreadidentity
        or getidentity
        or getthreadcontext
        or (syn and syn.get_thread_identity)

    if type(getIdFn) == "function" then
        local ok, res = pcall(getIdFn)
        if ok then
            level = toSafeNumber(res, nil)
        end
    end

    if not level and type(printidentity) == "function" then
        local captured: number? = nil
        local msgConn = LogService.MessageOut:Connect(function(message)
            local numStr = tostring(message):match("identity is%s*(%d+)")
            if numStr then
                captured = toSafeNumber(numStr, nil)
            end
        end)

        pcall(printidentity)
        task.wait(0.05)

        if msgConn then
            pcall(function()
                msgConn:Disconnect()
            end)
        end
        level = captured
    end

    local isOptimal = (type(level) == "number" and level >= 8)
    local displayExec = execVersion ~= "" and (execName .. " " .. execVersion) or execName

    return {
        name = execName,
        version = execVersion,
        display = displayExec,
        level = level,
        isOptimal = isOptimal
    }
end

local EXEC_INFO = detectExecutorEnvironment()

if not EXEC_INFO.isOptimal then
    local lvlNum = EXEC_INFO.level
    local lvlText = lvlNum and ("Level " .. tostring(lvlNum)) or "Unknown Level"
    sendCoreGuiNotification(
        ("Executor Warning • %s"):format(lvlText),
        ("%s (%s) may not handle many consecutive server hops without crashing."):format(EXEC_INFO.display, lvlText),
        9
    )
end

-- =========================================================
-- BIOME, SHOW & SHOP DEFINITIONS
-- =========================================================

local BIOMES = {
    "WINDY",
    "SNOWY",
    "RAINY",
    "SANDSTORM",
    "HELL",
    "STARFALL",
    "HEAVEN",
    "LOST FOREST",
    "CORRUPTION",
    "NULL",
    "GLITCHED",
    "DREAMSPACE",
    "CYBERSPACE",
    "SINGULARITY",
    "THE RADIANT FOREST"
}

local USELESS_BIOMES = {
    "NORMAL"
}

local IGNORED_NAMES = {
    "LIMBO",
    "EDEN",
    "BLAZING SUN",
    "AURORA",
    "GRAVEYARD",
    "PUMPKIN MOON",
    "BLOOD RAIN",
    "BLOODRAIN",
    "STARLIGHT"
}

local SHOWS = {
    "Usseewa", "Show", "Odo", "Vivarium", "Monstruo"
}

local KNOWN_SHOPS = {
    { key = "MARI",   label = "Mari" },
    { key = "JESTER", label = "Jester" },
    { key = "JACK",   label = "Jack" }
}

local SHOP_ITEMS = {
    { shop = "JESTER", id = "RANDOM_POTION_PACK", name = "Potion Pack", price = 25000 },
    { shop = "JESTER", id = "VOID_COIN", name = "Void Coin", price = 50000 },
    { shop = "JESTER", id = "OBLIVION_POTION", name = "Oblivion Potion", price = 150000 },
    { shop = "JESTER", id = "STRANGE_CONTROLLER", name = "Strange Controller", price = 250000 },
    { shop = "MARI",   id = "LUCKY_POTION", name = "Lucky Potion", price = 10000 },
    { shop = "MARI",   id = "SPEED_POTION", name = "Speed Potion", price = 15000 },
    { shop = "MARI",   id = "FORTUNE_SPENDER", name = "Fortune Spender", price = 75000 },
    { shop = "MARI",   id = "GEAR_BASIN", name = "Gear Basin", price = 120000 }
}

local DELAY_OPTIONS = { 4, 6, 8, 12, 15, 25 }

local IGNORED = {}
for _, name in ipairs(IGNORED_NAMES) do
    IGNORED[norm(name)] = true
end

local KNOWN = {}
local DISPLAY_BIOME = {}

for _, name in ipairs(BIOMES) do
    local key = norm(name)
    KNOWN[key] = true
    DISPLAY_BIOME[key] = name
end

for _, name in ipairs(USELESS_BIOMES) do
    local key = norm(name)
    KNOWN[key] = true
    DISPLAY_BIOME[key] = name
end

local DISPLAY_SHOW = {}
for _, name in ipairs(SHOWS) do
    DISPLAY_SHOW[norm(name)] = name
end

local cfg = {
    sel = {},
    shopSel = {},
    shopMinMoney = 0,
    autoShopTp = false,
    autoSkip = true,
    running = false,
    visited = {},
    hopDelay = 6,
    webhook = "",
    webhookPing = false
}

pcall(function()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(CONFIG_FILE) then
        local saved = HS:JSONDecode(readfile(CONFIG_FILE))
        if type(saved) == "table" then
            for k, v in pairs(saved) do
                cfg[k] = v
            end
        end
    end
end)

pcall(function()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(WEBHOOK_FILE) then
        local whData = HS:JSONDecode(readfile(WEBHOOK_FILE))
        if type(whData) == "table" then
            if type(whData.webhook) == "string" then
                cfg.webhook = whData.webhook
            elseif type(whData.url) == "string" then
                cfg.webhook = whData.url
            end
            if type(whData.pingEveryone) == "boolean" then
                cfg.webhookPing = whData.pingEveryone
            end
        end
    end
end)

cfg.sel = type(cfg.sel) == "table" and cfg.sel or {}
cfg.shopSel = type(cfg.shopSel) == "table" and cfg.shopSel or {}
local minMoneyNum = toSafeNumber(cfg.shopMinMoney, 0) or 0
cfg.shopMinMoney = clampSafeInt(minMoneyNum, 0, MAX_SAFE_INT)
cfg.autoShopTp = (cfg.autoShopTp == true)
cfg.autoSkip = (cfg.autoSkip ~= false)
cfg.visited = type(cfg.visited) == "table" and cfg.visited or {}
cfg.running = (cfg.running == true)
local delayNum = toSafeNumber(cfg.hopDelay, 6) or 6
cfg.hopDelay = math.clamp(delayNum, 3, 60)
cfg.webhook = type(cfg.webhook) == "string" and cleanText(cfg.webhook) or ""
cfg.webhookPing = (cfg.webhookPing == true)

for k in pairs(cfg.sel) do
    local biomeKey = k:match("^B:(.+)$")
    if k:match("^ACTION:") or k == "B:" or k == "S:" or (biomeKey and IGNORED[biomeKey]) then
        cfg.sel[k] = nil
    end
end

local function countSelectedTargets(): number
    local total = 0
    for k, enabled in pairs(cfg.sel) do
        if enabled == true and (k:sub(1, 2) == "B:" or k:sub(1, 2) == "S:") then
            total += 1
        end
    end
    return total
end

if countSelectedTargets() == 0 then
    cfg.running = false
end

-- =========================================================
-- PERSISTENT SESSION TRACKING
-- =========================================================

local function createFreshSession()
    return {
        startedAt = os.time(),
        hops = 0,
        messageId = "",
        webhookUrl = cfg.webhook,
        lastJobId = "",
        biomeStats = {},
        shopStats = {},
        showStats = {},
        boughtItems = {}
    }
end

local session = createFreshSession()

pcall(function()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(SESSION_FILE) then
        local decoded = HS:JSONDecode(readfile(SESSION_FILE))
        if type(decoded) == "table" and type(decoded.startedAt) == "number" and isFiniteNumber(decoded.startedAt) then
            if (os.time() - decoded.startedAt) < 43200 then
                session.startedAt = decoded.startedAt
                session.hops = clampSafeInt(toSafeNumber(decoded.hops, 0) or 0, 0, MAX_SAFE_INT)
                session.messageId = type(decoded.messageId) == "string" and decoded.messageId or ""
                session.webhookUrl = type(decoded.webhookUrl) == "string" and decoded.webhookUrl or ""
                session.lastJobId = type(decoded.lastJobId) == "string" and decoded.lastJobId or ""
                session.biomeStats = type(decoded.biomeStats) == "table" and decoded.biomeStats or {}
                session.shopStats = type(decoded.shopStats) == "table" and decoded.shopStats or {}
                session.showStats = type(decoded.showStats) == "table" and decoded.showStats or {}
                session.boughtItems = type(decoded.boughtItems) == "table" and decoded.boughtItems or {}
            end
        end
    end
end)

local function saveSession()
    ensureFolder(FOLDER)
    pcall(function()
        if type(writefile) == "function" then
            writefile(SESSION_FILE, HS:JSONEncode(session))
        end
    end)
end

local function resetSessionStats()
    session = createFreshSession()
    saveSession()
end

local function saveWebhookFile()
    ensureFolder(FOLDER)
    pcall(function()
        if type(writefile) == "function" then
            local payload = {
                webhook = cfg.webhook,
                pingEveryone = cfg.webhookPing,
                updatedAt = os.date("!%Y-%m-%dT%H:%M:%SZ")
            }
            writefile(WEBHOOK_FILE, HS:JSONEncode(payload))
        end
    end)
end

local function save()
    ensureFolder(FOLDER)
    saveWebhookFile()
    saveSession()
    pcall(function()
        if type(writefile) == "function" then
            local mainData = {
                sel = cfg.sel,
                shopSel = cfg.shopSel,
                shopMinMoney = cfg.shopMinMoney,
                autoShopTp = cfg.autoShopTp,
                autoSkip = cfg.autoSkip,
                running = cfg.running,
                visited = cfg.visited,
                hopDelay = cfg.hopDelay
            }
            writefile(CONFIG_FILE, HS:JSONEncode(mainData))
        end
    end)
end

pcall(function()
    if type(isfile) == "function" and not isfile(WEBHOOK_FILE) then
        saveWebhookFile()
    end
end)

-- =========================================================
-- THEME & SHARED STATE
-- =========================================================

local UI_COLORS = {
    bg               = Color3.fromRGB(9, 10, 13),
    panel            = Color3.fromRGB(13, 14, 18),
    surface          = Color3.fromRGB(18, 20, 26),
    row              = Color3.fromRGB(16, 18, 23),
    rowHover         = Color3.fromRGB(24, 27, 35),
    rowSelected      = Color3.fromRGB(19, 33, 29),
    rowSelectedHover = Color3.fromRGB(25, 43, 38),
    warnBg           = Color3.fromRGB(34, 15, 18),
    border           = Color3.fromRGB(36, 39, 48),
    borderActive     = Color3.fromRGB(72, 78, 94),
    accent           = Color3.fromRGB(232, 236, 244),
    subAccent        = Color3.fromRGB(165, 172, 188),
    text             = Color3.fromRGB(244, 246, 250),
    muted            = Color3.fromRGB(124, 130, 145),
    green            = Color3.fromRGB(72, 224, 138),
    red              = Color3.fromRGB(238, 78, 92),
    amber            = Color3.fromRGB(240, 186, 82)
}

local scriptAlive = true
local connections = {}
local activeTweens = {}

local function trackConn(conn: RBXScriptConnection?): RBXScriptConnection?
    if conn then
        connections[#connections + 1] = conn
    end
    return conn
end

local function trackTween(tw: Tween?): Tween?
    if tw then
        activeTweens[tw] = true
        tw.Completed:Connect(function()
            activeTweens[tw] = nil
        end)
    end
    return tw
end

local currentBiome: string? = nil
local currentShow: string? = nil
local showEndsAt: number? = nil
local currentShops = {}
local lastMoney = 0
local lastMoneySource = "loading"
local shopBusy = false
local handledMerchantServers = {}
local lastError = ""
local hopping = false
local hopStartedAt = 0
local lastTargetJobId: string? = nil
local serverPool = {}
local minimized = false
local activeTab = "BIOMES"
local searchText = ""
local joinedAt = os.clock()
local biomeDetectedAt: number? = nil
local nextHopAt = 0
local alertedTarget: string? = nil
local sessionSyncInFlight = false
local sessionDirty = false

local serverRecordedBiomes = {}
local serverRecordedShops = {}
local serverRecordedShows = {}

local statusLabel: TextLabel
local statusRail: Frame
local statusStroke: UIStroke
local search: TextBox

local function updateStatus(text: string, color: Color3?, borderColor: Color3?)
    if not statusLabel or not statusLabel.Parent then
        return
    end
    statusLabel.Text = cleanText(text)
    statusLabel.TextColor3 = color or UI_COLORS.muted
    if statusRail then
        statusRail.BackgroundColor3 = color or UI_COLORS.muted
    end
    if statusStroke then
        statusStroke.Color = borderColor or UI_COLORS.border
    end
end

local function isShowActive(): boolean
    local ok, active = pcall(function()
        local now = workspace:GetServerTimeNow()
        return type(currentShow) == "string"
            and currentShow ~= ""
            and type(showEndsAt) == "number"
            and isFiniteNumber(now)
            and now < showEndsAt
    end)
    return ok and active == true
end

local function lockBiomeDuringShow()
    if isShowActive() then
        currentBiome = nil
        biomeDetectedAt = nil
    end
end

-- =========================================================
-- WEBHOOK & SESSION SYNC
-- =========================================================

local function httpGetJson(url: string)
    local body, statusCode = httpGetRaw(url)

    if statusCode == 429 then
        return nil, 429
    end

    if type(body) ~= "string" or body == "" then
        return nil, statusCode
    end

    local ok, decoded = pcall(function()
        return HS:JSONDecode(body)
    end)

    if not ok or type(decoded) ~= "table" then
        return nil, statusCode
    end

    if type(decoded.errors) == "table" and #decoded.errors > 0 then
        local errCode = toSafeNumber(decoded.errors[1].code, 429) or 429
        return nil, errCode
    end

    return decoded, 200
end

local function normalizeBaseWebhookUrl(rawUrl: any): string
    local url = cleanText(rawUrl)
    if url == "" or not url:match("^https?://") then
        return ""
    end
    url = url:gsub("%?.*$", ""):gsub("/+$", "")
    return url
end

local function getPlayerMoney(): number
    if not isFiniteNumber(lastMoney) then
        lastMoney = 0
    end

    if not lp or not game:IsLoaded() then
        return lastMoney
    end

    local ok, foundValue, foundSource = pcall(function()
        local attrs = lp:GetAttributes()
        if type(attrs) == "table" then
            for k, v in pairs(attrs) do
                if type(k) == "string" and isFiniteNumber(v) and v >= 0 then
                    local kl = k:lower()
                    if kl:find("coin") or kl:find("cash") or kl:find("money") or kl:find("point") then
                        return clampSafeInt(v, 0, MAX_SAFE_INT), "attr:" .. k
                    end
                end
            end
        end

        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, child in ipairs(ls:GetChildren()) do
                if child:IsA("IntValue") or child:IsA("NumberValue") then
                    local val = toSafeNumber(child.Value, nil)
                    if val and val >= 0 then
                        local nl = child.Name:lower()
                        if nl:find("coin") or nl:find("cash") or nl:find("money") or nl:find("point") then
                            return clampSafeInt(val, 0, MAX_SAFE_INT), "leaderstats:" .. child.Name
                        end
                    end
                end
            end
        end

        local pg = lp:FindFirstChildOfClass("PlayerGui")
        if pg then
            for _, obj in ipairs(pg:GetDescendants()) do
                if obj:IsA("TextLabel") and obj.Visible then
                    local txt = safeGetText(obj)
                    if txt ~= "" and #txt <= 22 then
                        local parentName = (obj.Parent and obj.Parent.Name) or ""
                        local nl = (obj.Name .. " " .. parentName):lower()
                        if nl:find("coin") or nl:find("money") or nl:find("cash") or txt:match("^%$[%d,]+$") then
                            if txt:find(",", 1, true) or nl:find("coin") or nl:find("money") or nl:find("cash") then
                                local parsed = parseFormattedNumber(txt)
                                if parsed and isFiniteNumber(parsed) and parsed >= 0 then
                                    return clampSafeInt(parsed, 0, MAX_SAFE_INT), "ui:" .. obj.Name
                                end
                            end
                        end
                    end
                end
            end
        end

        return nil, nil
    end)

    if ok and isFiniteNumber(foundValue) and type(foundSource) == "string" then
        lastMoney = clampSafeInt(foundValue, 0, MAX_SAFE_INT)
        lastMoneySource = foundSource
    end

    return lastMoney
end

local function buildSessionEmbedPayload()
    local elapsed = math.max(0, os.time() - session.startedAt)
    local showActive = isShowActive()
    local biomeLabel = showActive
        and "Locked (Ado Show Active)"
        or (currentBiome and (DISPLAY_BIOME[currentBiome] or currentBiome) or "Detecting HUD...")
    local showNameStr = currentShow or ""
    local showLabel = showActive and (DISPLAY_SHOW[norm(showNameStr)] or showNameStr) or "None"

    local activeShopNames = {}
    for _, shopDef in ipairs(KNOWN_SHOPS) do
        if currentShops[shopDef.key] then
            activeShopNames[#activeShopNames + 1] = shopDef.label
        end
    end
    local shopCurrentLabel = #activeShopNames > 0 and table.concat(activeShopNames, ", ") or "None"

    local biomeKeys = {}
    for k in pairs(session.biomeStats) do
        biomeKeys[#biomeKeys + 1] = k
    end
    table.sort(biomeKeys, function(a, b)
        local ca = toSafeNumber(session.biomeStats[a] and session.biomeStats[a].count, 0) or 0
        local cb = toSafeNumber(session.biomeStats[b] and session.biomeStats[b].count, 0) or 0
        if ca ~= cb then
            return ca > cb
        end
        return a < b
    end)

    local biomeLines = {}
    for _, k in ipairs(biomeKeys) do
        local st = session.biomeStats[k]
        local name = DISPLAY_BIOME[k] or k
        local firstTime = formatDuration(st.firstElapsed or 0)
        local firstHops = clampSafeInt(toSafeNumber(st.firstHops, 0) or 0, 0, MAX_SAFE_INT)
        local countVal = clampSafeInt(toSafeNumber(st.count, 1) or 1, 0, MAX_SAFE_INT)
        biomeLines[#biomeLines + 1] = ("• **%s**: `%dx` (1st at `%s` • `%d` hops)"):format(
            name, countVal, firstTime, firstHops
        )
    end
    local biomeText = #biomeLines > 0
        and table.concat(biomeLines, "\n")
        or "_No biomes recorded yet._"
    if #biomeText > 1000 then
        biomeText = biomeText:sub(1, 997) .. "..."
    end

    local shopKeys = {}
    for k in pairs(session.shopStats) do
        shopKeys[#shopKeys + 1] = k
    end
    table.sort(shopKeys)

    local shopLines = {}
    for _, k in ipairs(shopKeys) do
        local st = session.shopStats[k]
        local label = st.label or k
        local firstTime = formatDuration(st.firstElapsed or 0)
        local firstHops = clampSafeInt(toSafeNumber(st.firstHops, 0) or 0, 0, MAX_SAFE_INT)
        local lastTime = formatDuration(st.lastElapsed or st.firstElapsed or 0)
        local lastHops = clampSafeInt(toSafeNumber(st.lastHops, firstHops) or firstHops, 0, MAX_SAFE_INT)
        local countVal = clampSafeInt(toSafeNumber(st.count, 1) or 1, 0, MAX_SAFE_INT)
        shopLines[#shopLines + 1] = ("• **%s**: `%dx` (1st: `%s` / `%d` hops • Last: `%s` / `%d` hops)"):format(
            label, countVal, firstTime, firstHops, lastTime, lastHops
        )
    end
    local shopText = #shopLines > 0
        and table.concat(shopLines, "\n")
        or "_No traveling shops detected yet._"
    if #shopText > 1000 then
        shopText = shopText:sub(1, 997) .. "..."
    end

    local showKeys = {}
    for k in pairs(session.showStats) do
        showKeys[#showKeys + 1] = k
    end
    table.sort(showKeys)

    local showLines = {}
    for _, k in ipairs(showKeys) do
        local st = session.showStats[k]
        local label = st.label or k
        local firstTime = formatDuration(st.firstElapsed or 0)
        local firstHops = clampSafeInt(toSafeNumber(st.firstHops, 0) or 0, 0, MAX_SAFE_INT)
        local countVal = clampSafeInt(toSafeNumber(st.count, 1) or 1, 0, MAX_SAFE_INT)
        showLines[#showLines + 1] = ("• **%s**: `%dx` (1st at `%s` • `%d` hops)"):format(
            label, countVal, firstTime, firstHops
        )
    end
    local showText = #showLines > 0
        and table.concat(showLines, "\n")
        or "_No Ado shows recorded yet._"

    local boughtLines = {}
    for _, b in ipairs(session.boughtItems) do
        if type(b) == "table" then
            boughtLines[#boughtLines + 1] = ("• **%s** (%s) — `%s`"):format(
                tostring(b.name or "?"), tostring(b.shop or "?"), formatMoney(b.price or 0)
            )
        end
    end
    local boughtText = #boughtLines > 0 and table.concat(boughtLines, "\n") or "_No items bought yet._"

    return {
        username = "Biome Hop • Live Session",
        embeds = {
            {
                title = "Sol's RNG • Session Telemetry",
                description = ("**Status:** %s\n**Current Server:** `%s`"):format(
                    cfg.running and "Running Hopper" or "Idle / Paused",
                    game.JobId
                ),
                color = 4776074,
                fields = {
                    { name = "Session Time", value = ("`%s`"):format(formatDuration(elapsed)), inline = true },
                    { name = "Server Hops", value = ("`%d`"):format(clampSafeInt(session.hops, 0, MAX_SAFE_INT)), inline = true },
                    { name = "Current Biome", value = ("**%s**"):format(biomeLabel), inline = true },
                    { name = "Active Show", value = showLabel, inline = true },
                    { name = "Active Shops", value = shopCurrentLabel, inline = true },
                    { name = "Balance / Limit", value = ("`%s` / `%s`"):format(formatMoney(getPlayerMoney()), formatMoney(cfg.shopMinMoney)), inline = true },
                    { name = "Biome Counts & Time to First", value = biomeText, inline = false },
                    { name = "Shops Found & Time/Hops Taken", value = shopText, inline = false },
                    { name = "Ado Shows Seen", value = showText, inline = false },
                    { name = "Shop Purchases", value = boughtText, inline = false }
                },
                footer = { text = "Live Session Message • Auto-updates across hops" },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ")
            }
        }
    }
end

local function syncSessionWebhook(forceNow: boolean?)
    local baseUrl = normalizeBaseWebhookUrl(cfg.webhook)
    if baseUrl == "" then
        return false, "No valid webhook URL"
    end

    local req = getHttpRequestFn()
    if type(req) ~= "function" then
        return false, "Executor missing HTTP request"
    end

    if sessionSyncInFlight and not forceNow then
        sessionDirty = true
        return true, "Queued"
    end

    sessionSyncInFlight = true
    sessionDirty = false

    if session.webhookUrl ~= baseUrl then
        session.webhookUrl = baseUrl
        session.messageId = ""
        saveSession()
    end

    local bodyJson = HS:JSONEncode(buildSessionEmbedPayload())
    local success = false
    local info = "Unknown"

    if session.messageId ~= "" then
        local patchUrl = baseUrl .. "/messages/" .. session.messageId
        local ok, res = pcall(req, {
            Url = patchUrl,
            Method = "PATCH",
            Headers = {
                ["Content-Type"] = "application/json"
            },
            Body = bodyJson
        })

        if ok and type(res) == "table" then
            local code = toSafeNumber(res.StatusCode, 0) or 0
            if code >= 200 and code < 300 then
                success = true
                info = "Updated"
            elseif code == 404 then
                session.messageId = ""
                saveSession()
            else
                info = ("PATCH HTTP %d"):format(code)
            end
        end
    end

    if not success and session.messageId == "" then
        local postUrl = baseUrl .. "?wait=true"
        local ok, res = pcall(req, {
            Url = postUrl,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json"
            },
            Body = bodyJson
        })

        if ok and type(res) == "table" then
            local code = toSafeNumber(res.StatusCode, 0) or 0
            if code >= 200 and code < 300 and type(res.Body) == "string" then
                local decOk, msgObj = pcall(function()
                    return HS:JSONDecode(res.Body)
                end)
                if decOk and type(msgObj) == "table" and type(msgObj.id) == "string" then
                    session.messageId = msgObj.id
                    session.webhookUrl = baseUrl
                    saveSession()
                    success = true
                    info = "Created"
                else
                    success = true
                    info = "Sent (no ID)"
                end
            else
                info = ("POST HTTP %d"):format(code)
            end
        else
            info = "Request failed"
        end
    end

    sessionSyncInFlight = false

    if sessionDirty and scriptAlive and isCurrentInstance() then
        task.spawn(function()
            task.wait(0.75)
            if scriptAlive and isCurrentInstance() then
                syncSessionWebhook(false)
            end
        end)
    end

    return success, info
end

local function enqueueSessionSync()
    if not scriptAlive or not isCurrentInstance() or normalizeBaseWebhookUrl(cfg.webhook) == "" then
        return
    end
    task.spawn(function()
        if scriptAlive and isCurrentInstance() then
            syncSessionWebhook(false)
        end
    end)
end

local function sendDiscordWebhook(title: string, description: string, colorInt: number?, includePing: boolean?)
    local baseUrl = normalizeBaseWebhookUrl(cfg.webhook)
    if baseUrl == "" then
        return false, "No valid webhook URL"
    end

    local req = getHttpRequestFn()
    if type(req) ~= "function" then
        return false, "Executor missing HTTP request"
    end

    local showActive = isShowActive()
    local biomeLabel = showActive
        and "Locked (Ado Show Active)"
        or (currentBiome and (DISPLAY_BIOME[currentBiome] or currentBiome) or "Unknown")
    local showNameStr = currentShow or ""
    local showLabel = showActive and (DISPLAY_SHOW[norm(showNameStr)] or showNameStr) or "None"
    local elapsed = math.max(0, os.time() - session.startedAt)

    local payload = {
        username = "Biome Hop",
        content = (includePing and cfg.webhookPing) and "@everyone" or nil,
        embeds = {
            {
                title = title,
                description = description,
                color = colorInt or 4776074,
                fields = {
                    { name = "Biome", value = biomeLabel, inline = true },
                    { name = "Ado Show", value = showLabel, inline = true },
                    { name = "Money", value = ("`%s`"):format(formatMoney(getPlayerMoney())), inline = true },
                    { name = "Time / Hops", value = ("`%s` • `%d` hops"):format(formatDuration(elapsed), clampSafeInt(session.hops, 0, MAX_SAFE_INT)), inline = true },
                    { name = "Job ID", value = ("`%s`"):format(game.JobId), inline = false },
                    {
                        name = "Join Script",
                        value = ("```lua\ngame:GetService(\"TeleportService\"):TeleportToPlaceInstance(%d, \"%s\", game.Players.LocalPlayer)\n```"):format(game.PlaceId, game.JobId),
                        inline = false
                    }
                },
                footer = { text = "Sol's RNG • Biome Hop" },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ")
            }
        }
    }

    local ok, res = pcall(req, {
        Url = baseUrl,
        Method = "POST",
        Headers = {
            ["Content-Type"] = "application/json"
        },
        Body = HS:JSONEncode(payload)
    })

    if not ok or type(res) ~= "table" then
        return false, "Request error"
    end

    local code = toSafeNumber(res.StatusCode, 0) or 0
    if code >= 200 and code < 300 then
        return true, tostring(code)
    end

    return false, ("HTTP %d"):format(code)
end

-- =========================================================
-- BIOME, SHOP & TELEPORTER ENGINE
-- =========================================================

local function extractBiome(text: string, allowAnyBracket: boolean): string?
    if isShowActive() then
        return nil
    end

    local cleaned = cleanText(text)
    if cleaned == "" or #cleaned > 64 then
        return nil
    end

    local bracketed = cleaned:match("^%[(.-)%]$")
    if bracketed then
        local key = norm(bracketed)
        if key == "" or IGNORED[key] then
            return nil
        end
        if KNOWN[key] or allowAnyBracket then
            if not DISPLAY_BIOME[key] then
                DISPLAY_BIOME[key] = cleanText(bracketed):upper()
            end
            return key
        end
    end

    local directKey = norm(cleaned)
    if directKey ~= "" and not IGNORED[directKey] and KNOWN[directKey] then
        return directKey
    end

    local upperText = cleaned:upper()
    for _, name in ipairs(BIOMES) do
        local key = norm(name)
        if key ~= "" and not IGNORED[key] then
            if upperText == name or upperText:match("%f[%a]" .. name:gsub("%s+", "%%s+") .. "%f[^%a]") then
                return key
            end
        end
    end

    for _, name in ipairs(USELESS_BIOMES) do
        local key = norm(name)
        if key ~= "" and not IGNORED[key] then
            if upperText == name or upperText:match("%f[%a]" .. name:gsub("%s+", "%%s+") .. "%f[^%a]") then
                return key
            end
        end
    end

    return nil
end

local function getBiome(): string?
    if isShowActive() then
        return nil
    end

    local playerGui = lp and lp:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        return nil
    end

    local namedMatch: string? = nil
    local exactMatch: string? = nil

    for _, obj in ipairs(playerGui:GetDescendants()) do
        if obj:IsA("TextLabel") then
            local raw = safeGetText(obj)
            if raw ~= "" and #raw <= 64 then
                local parentName = (obj.Parent and obj.Parent.Name) or ""
                local isBiomeNamed = obj.Name:lower():find("biome", 1, true) ~= nil
                    or parentName:lower():find("biome", 1, true) ~= nil

                if isBiomeNamed then
                    local key = extractBiome(raw, true)
                    if key then
                        namedMatch = key
                        if obj.Visible then
                            return key
                        end
                    end
                elseif not exactMatch then
                    local key = extractBiome(raw, false)
                    if key then
                        exactMatch = key
                    end
                end
            end
        end
    end

    return namedMatch or exactMatch
end

local function scanActiveShops()
    local detected = {}

    for _, child in ipairs(workspace:GetChildren()) do
        local upperName = child.Name:upper()
        for _, shopDef in ipairs(KNOWN_SHOPS) do
            if upperName == shopDef.key or upperName:find(shopDef.key, 1, true) then
                detected[shopDef.key] = true
            end
        end
    end

    local playerGui = lp and lp:FindFirstChildOfClass("PlayerGui")
    if playerGui then
        for _, obj in ipairs(playerGui:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Visible then
                local t = safeGetText(obj):upper()
                if t ~= "" and #t <= 64 then
                    for _, shopDef in ipairs(KNOWN_SHOPS) do
                        if t:find(shopDef.key, 1, true) and (
                            t:find("ARRIVED", 1, true)
                            or t:find("MERCHANT", 1, true)
                            or t:find("SHOP", 1, true)
                            or t:find("SPAWNED", 1, true)
                        ) then
                            detected[shopDef.key] = true
                        end
                    end
                end
            end
        end
    end

    return detected
end

local function recordBiomeInSession(biomeKey: string): boolean
    if isShowActive() or not biomeKey or serverRecordedBiomes[biomeKey] then
        return false
    end
    serverRecordedBiomes[biomeKey] = true

    local elapsed = math.max(0, os.time() - session.startedAt)
    local entry = session.biomeStats[biomeKey]
    if type(entry) ~= "table" then
        session.biomeStats[biomeKey] = {
            count = 1,
            firstElapsed = elapsed,
            firstHops = session.hops,
            lastElapsed = elapsed,
            lastHops = session.hops
        }
    else
        entry.count = clampSafeInt((toSafeNumber(entry.count, 0) or 0) + 1, 0, MAX_SAFE_INT)
        entry.lastElapsed = elapsed
        entry.lastHops = session.hops
    end

    saveSession()
    return true
end

local function recordShopInSession(shopKey: string, shopLabel: string): boolean
    if not shopKey or serverRecordedShops[shopKey] then
        return false
    end
    serverRecordedShops[shopKey] = true

    local elapsed = math.max(0, os.time() - session.startedAt)
    local entry = session.shopStats[shopKey]
    if type(entry) ~= "table" then
        session.shopStats[shopKey] = {
            label = shopLabel,
            count = 1,
            firstElapsed = elapsed,
            firstHops = session.hops,
            lastElapsed = elapsed,
            lastHops = session.hops
        }
    else
        entry.label = shopLabel
        entry.count = clampSafeInt((toSafeNumber(entry.count, 0) or 0) + 1, 0, MAX_SAFE_INT)
        entry.lastElapsed = elapsed
        entry.lastHops = session.hops
    end

    saveSession()
    return true
end

local function recordShowInSession(showName: string): boolean
    local showKey = norm(showName)
    if showKey == "" or serverRecordedShows[showKey] then
        return false
    end
    serverRecordedShows[showKey] = true

    local label = DISPLAY_SHOW[showKey] or showName
    local elapsed = math.max(0, os.time() - session.startedAt)
    local entry = session.showStats[showKey]
    if type(entry) ~= "table" then
        session.showStats[showKey] = {
            label = label,
            count = 1,
            firstElapsed = elapsed,
            firstHops = session.hops,
            lastElapsed = elapsed,
            lastHops = session.hops
        }
    else
        entry.label = label
        entry.count = clampSafeInt((toSafeNumber(entry.count, 0) or 0) + 1, 0, MAX_SAFE_INT)
        entry.lastElapsed = elapsed
        entry.lastHops = session.hops
    end

    saveSession()
    return true
end

local function canAffordWithLimit(price: number)
    local cost = clampSafeInt(toSafeNumber(price, 0) or 0, 0, MAX_SAFE_INT)
    local cur = getPlayerMoney()
    local after = cur - cost
    local floorVal = clampSafeInt(toSafeNumber(cfg.shopMinMoney, 0) or 0, 0, MAX_SAFE_INT)
    return (cur >= cost and after >= floorVal), cur, after, floorVal
end

local function clickGuiButton(btn: GuiObject?): boolean
    if not btn then
        return false
    end
    local clicked = false
    if btn:IsA("GuiButton") then
        pcall(function()
            btn:Activate()
            clicked = true
        end)
        if type(firesignal) == "function" then
            pcall(function()
                firesignal(btn.Activated)
                clicked = true
            end)
            pcall(function()
                firesignal(btn.MouseButton1Click)
                clicked = true
            end)
        end
    end
    return clicked
end

local function hasChildTextMatch(root: Instance?, needleUpper: string): boolean
    if not root then
        return false
    end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local t = safeGetText(d):upper()
            if t == needleUpper or t:find(needleUpper, 1, true) then
                return true
            end
        end
    end
    return false
end

local function findInventoryTeleporterUI()
    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    if not pg then
        return nil, nil, nil
    end

    local itemLabel: GuiObject? = nil
    local itemSlotBtn: GuiButton? = nil
    local useBtn: GuiButton? = nil
    local invRoot: Instance? = nil

    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") then
            local up = safeGetText(obj):upper()
            if up == "MERCHANT TELEPORTER" or up:find("MERCHANT TELEPORTER", 1, true) then
                itemLabel = obj
                itemSlotBtn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton")
                invRoot = obj:FindFirstAncestorOfClass("ScreenGui") or obj.Parent
                break
            end
        elseif obj:IsA("ImageButton") and hasChildTextMatch(obj, "MERCHANT TELEPORTER") then
            itemLabel = obj
            itemSlotBtn = obj
            invRoot = obj:FindFirstAncestorOfClass("ScreenGui") or obj.Parent
            break
        end
    end

    local searchScope = invRoot or pg
    for _, obj in ipairs(searchScope:GetDescendants()) do
        if obj:IsA("TextButton") then
            local upTxt = safeGetText(obj):upper()
            local upName = obj.Name:upper()
            if upTxt == "USE" or upName == "USE" then
                useBtn = obj
                break
            end
        elseif obj:IsA("ImageButton") then
            if obj.Name:upper() == "USE" or hasChildTextMatch(obj, "USE") then
                useBtn = obj
                break
            end
        elseif obj:IsA("TextLabel") then
            local upTxt = safeGetText(obj):upper()
            if upTxt == "USE" then
                local b = obj:FindFirstAncestorWhichIsA("GuiButton")
                if b then
                    useBtn = b
                    break
                end
            end
        end
    end

    return itemLabel, itemSlotBtn, useBtn
end

local function useMerchantTeleporter(shopLabel: string)
    local itemLabel, itemSlotBtn, useBtn = findInventoryTeleporterUI()
    if not itemLabel and not useBtn then
        return false, ("Merchant Teleporter not found in Inventory UI (for %s)"):format(shopLabel)
    end

    local used = false
    if itemSlotBtn then
        used = clickGuiButton(itemSlotBtn) or used
        task.wait(0.15)
    end

    if not useBtn then
        _, _, useBtn = findInventoryTeleporterUI()
    end

    if useBtn then
        used = clickGuiButton(useBtn) or used
    end

    if not used then
        return false, "Found Merchant Teleporter in UI, but could not click Use"
    end

    return true, ("Used Merchant Teleporter via Inventory UI (%s)"):format(shopLabel)
end

local function tryBuyShopItem(shopKey: string, itemDef)
    local okMoney, curM, afterM, floorM = canAffordWithLimit(itemDef.price)
    if not okMoney then
        return false, ("Skipped %s (bal %s, after %s < limit %s)"):format(
            itemDef.name, formatMoney(curM), formatMoney(afterM), formatMoney(floorM)
        )
    end

    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    if not pg then
        return false, "No PlayerGui"
    end

    local clicked = false
    for _, obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Visible then
            local up = safeGetText(obj):upper()
            if up:find(itemDef.name:upper(), 1, true) then
                local btn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton")
                if btn and clickGuiButton(btn) then
                    clicked = true
                    task.wait(0.2)
                end
            end
        end
    end

    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("TextButton") and obj.Visible then
            local up = safeGetText(obj):upper()
            if up == "BUY" or up == "PURCHASE" then
                if clickGuiButton(obj) then
                    clicked = true
                end
            end
        elseif obj:IsA("ImageButton") and obj.Visible then
            local upName = obj.Name:upper()
            if upName == "BUY" or upName == "PURCHASE" or hasChildTextMatch(obj, "BUY") or hasChildTextMatch(obj, "PURCHASE") then
                if clickGuiButton(obj) then
                    clicked = true
                end
            end
        end
    end

    if clicked then
        session.boughtItems[#session.boughtItems + 1] = {
            name = itemDef.name,
            shop = shopKey,
            price = itemDef.price,
            elapsed = math.max(0, os.time() - session.startedAt),
            hops = session.hops
        }
        saveSession()
        return true, ("Bought %s (%s)"):format(itemDef.name, formatMoney(itemDef.price))
    end

    return false, ("No Buy button found for %s"):format(itemDef.name)
end

local function handleMerchantVisit(shopKey: string, shopLabel: string)
    if shopBusy or not cfg.autoShopTp then
        return
    end
    local visitKey = tostring(game.JobId) .. ":" .. shopKey
    if handledMerchantServers[visitKey] then
        return
    end
    handledMerchantServers[visitKey] = true

    local okTp, msgTp = useMerchantTeleporter(shopLabel)
    if not okTp then
        cfg.autoShopTp = false
        save()
        updateStatus(msgTp .. " • Auto TP disabled", UI_COLORS.amber, UI_COLORS.amber)
        sendCoreGuiNotification("Merchant Teleporter Required", msgTp, 8)
        return
    end

    shopBusy = true
    hopping = false

    task.spawn(function()
        if not scriptAlive or not isCurrentInstance() then
            shopBusy = false
            return
        end
        updateStatus(msgTp, UI_COLORS.amber, UI_COLORS.amber)
        task.wait(0.8)

        local boughtAny = false
        for _, itemDef in ipairs(SHOP_ITEMS) do
            if not scriptAlive or not isCurrentInstance() then
                break
            end
            if itemDef.shop == shopKey and cfg.shopSel[itemDef.id] == true then
                local okBuy, msg = tryBuyShopItem(shopKey, itemDef)
                if okBuy then
                    boughtAny = true
                    updateStatus(msg, UI_COLORS.green, UI_COLORS.green)
                else
                    updateStatus(msg, UI_COLORS.amber, UI_COLORS.amber)
                end
                task.wait(0.4)
            end
        end

        if boughtAny then
            enqueueSessionSync()
        end

        nextHopAt = os.clock() + math.max(2, cfg.hopDelay)
        shopBusy = false
    end)
end

-- =========================================================
-- PASSIVE ADO EVENT MONITOR & AUTO-SKIP
-- =========================================================

task.spawn(function()
    local remoteFolder = RS:WaitForChild("Remote", 30)
    if not remoteFolder or not scriptAlive or not isCurrentInstance() then
        return
    end

    local adoFolder = remoteFolder:WaitForChild("AdoTakeover", 30)
    if not adoFolder or not scriptAlive or not isCurrentInstance() then
        return
    end

    local event = adoFolder:WaitForChild("ConcertState", 30)
    if not event or not event:IsA("RemoteEvent") or not scriptAlive or not isCurrentInstance() then
        return
    end

    trackConn(event.OnClientEvent:Connect(function(rev, data)
        if not scriptAlive or not isCurrentInstance() then
            return
        end
        if type(rev) == "number" and type(data) == "table" then
            local rawSong = cleanText(data.songName)
            currentShow = rawSong ~= "" and rawSong or nil
            showEndsAt = toSafeNumber(data.endsAt, nil)
            lockBiomeDuringShow()
            local activeShowName = currentShow
            if activeShowName and isShowActive() and recordShowInSession(activeShowName) then
                enqueueSessionSync()
            end
        end
    end))
end)

local lastSkipAt = 0

local function findSkip(): GuiObject?
    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    if not pg then
        return nil
    end

    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible and safeGetText(obj):lower():find("skip", 1, true) then
            local parent = obj.Parent
            if parent then
                for _, child in ipairs(parent:GetDescendants()) do
                    if (child:IsA("ImageButton") or child:IsA("TextButton")) and child.Visible then
                        return child
                    end
                end
            end
        end
    end
    return nil
end

local function tryAutoSkip()
    if not cfg.autoSkip or (os.clock() - lastSkipAt < 0.75) then
        return
    end
    local button = findSkip()
    if button then
        lastSkipAt = os.clock()
        clickGuiButton(button)
    end
end

-- =========================================================
-- SHARP / SQUARE UI CONSTRUCTION & REJOIN PERSISTENCE
-- =========================================================

local function create(className: string, props: { [string]: any }?, parent: Instance?)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        (inst :: any)[k] = v
    end
    inst.Parent = parent
    return inst
end

local function addStroke(parent: GuiObject, color: Color3, thickness: number?, transparency: number?)
    return create("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        LineJoinMode = Enum.LineJoinMode.Miter
    }, parent)
end

local function tween(inst: GuiObject?, dur: number?, props: { [string]: any }): Tween?
    if not inst or not inst.Parent then
        return nil
    end
    local tw = TweenService:Create(
        inst,
        TweenInfo.new(dur or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        props
    )
    trackTween(tw)
    tw:Play()
    return tw
end

local function resolveGuiParent(): Instance
    local okGethui, customParent = pcall(function()
        if type(gethui) == "function" then
            return gethui()
        end
        return nil
    end)
    if okGethui and typeof(customParent) == "Instance" then
        return customParent
    end
    return CoreGui
end

local guiParent = resolveGuiParent()

pcall(function()
    for _, container in ipairs({ guiParent, CoreGui }) do
        local old = container and container:FindFirstChild("BiomeHopUI")
        if old then
            old:Destroy()
        end
    end
end)

local gui = create("ScreenGui", {
    Name = "BiomeHopUI",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    Enabled = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling
}, guiParent) :: ScreenGui

local WIN_W = 428
local WIN_H = 524
local TOP_H = 46

local FULL_SIZE = UDim2.fromOffset(WIN_W, WIN_H)
local MINI_SIZE = UDim2.fromOffset(WIN_W, TOP_H)

local frame = create("Frame", {
    Name = "MainFrame",
    Size = FULL_SIZE,
    Position = UDim2.fromOffset(28, 84),
    BackgroundColor3 = UI_COLORS.bg,
    BorderSizePixel = 0,
    Visible = true,
    ClipsDescendants = true
}, gui) :: Frame
local frameStroke = addStroke(frame, UI_COLORS.borderActive, 1, 0)

local topAccentLine = create("Frame", {
    Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = UI_COLORS.accent,
    BorderSizePixel = 0,
    ZIndex = 10
}, frame) :: Frame

local bgImage = create("ImageLabel", {
    Name = "BackgroundTexture",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Image = "",
    ImageTransparency = 1,
    ScaleType = Enum.ScaleType.Crop,
    ZIndex = 1
}, frame) :: ImageLabel

task.spawn(function()
    local getAsset = getcustomasset or getsynasset
    if type(getAsset) ~= "function" or not scriptAlive or not isCurrentInstance() then
        return
    end

    ensureFolder(FOLDER)
    local exists = false
    pcall(function()
        exists = (type(isfile) == "function" and isfile(BG_FILE))
    end)

    if not exists then
        local raw = httpGetRaw(BG_URL)
        if type(raw) == "string" and #raw > 100 and type(writefile) == "function" and scriptAlive and isCurrentInstance() then
            pcall(writefile, BG_FILE, raw)
            exists = true
        end
    end

    if exists and scriptAlive and isCurrentInstance() and bgImage and bgImage.Parent then
        local ok, assetUri = pcall(getAsset, BG_FILE)
        if ok and type(assetUri) == "string" and assetUri ~= "" then
            bgImage.Image = assetUri
            tween(bgImage, 0.25, { ImageTransparency = 0.22 })
        end
    end
end)

local top = create("Frame", {
    Name = "Header",
    Position = UDim2.fromOffset(0, 2),
    Size = UDim2.new(1, 0, 0, TOP_H - 2),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.14,
    BorderSizePixel = 0,
    ZIndex = 5
}, frame) :: Frame

local dragHandle = create("Frame", {
    Name = "DragHandle",
    Size = UDim2.new(1, -42, 1, 0),
    BackgroundTransparency = 1,
    ZIndex = 6
}, top) :: Frame

create("Frame", {
    Position = UDim2.new(0, 0, 1, -1),
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = UI_COLORS.border,
    BorderSizePixel = 0,
    ZIndex = 6
}, top)

create("TextLabel", {
    Position = UDim2.fromOffset(12, 6),
    Size = UDim2.new(1, -140, 0, 18),
    BackgroundTransparency = 1,
    Text = "BIOME HOP",
    TextColor3 = UI_COLORS.text,
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 7
}, top)

create("TextLabel", {
    Position = UDim2.fromOffset(12, 24),
    Size = UDim2.new(1, -140, 0, 13),
    BackgroundTransparency = 1,
    Text = "SOL'S RNG  //  MARI & JESTER TP",
    TextColor3 = UI_COLORS.muted,
    Font = Enum.Font.Code,
    TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 7
}, top)

local targetPill = create("Frame", {
    Position = UDim2.new(1, -118, 0.5, -11),
    Size = UDim2.fromOffset(72, 22),
    BackgroundColor3 = UI_COLORS.surface,
    BackgroundTransparency = 0.1,
    BorderSizePixel = 0,
    ZIndex = 7
}, top) :: Frame
addStroke(targetPill, UI_COLORS.border, 1, 0)

local targetPillLabel = create("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "0 TARGETS",
    TextColor3 = UI_COLORS.subAccent,
    Font = Enum.Font.Code,
    TextSize = 9.5,
    ZIndex = 8
}, targetPill) :: TextLabel

local minimizeBtn = create("TextButton", {
    Name = "MinimizeButton",
    Position = UDim2.new(1, -36, 0.5, -12),
    Size = UDim2.fromOffset(24, 24),
    BackgroundColor3 = UI_COLORS.surface,
    BackgroundTransparency = 0.08,
    Text = "",
    AutoButtonColor = false,
    ZIndex = 9
}, top) :: TextButton
addStroke(minimizeBtn, UI_COLORS.borderActive, 1, 0)

create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(10, 2),
    BackgroundColor3 = UI_COLORS.accent,
    BorderSizePixel = 0,
    ZIndex = 10
}, minimizeBtn)

local minBarV = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(2, 10),
    BackgroundColor3 = UI_COLORS.accent,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 10
}, minimizeBtn) :: Frame

trackConn(minimizeBtn.MouseEnter:Connect(function()
    tween(minimizeBtn, 0.12, { BackgroundColor3 = UI_COLORS.rowHover })
end))
trackConn(minimizeBtn.MouseLeave:Connect(function()
    tween(minimizeBtn, 0.12, { BackgroundColor3 = UI_COLORS.surface })
end))

local body = create("Frame", {
    Name = "BodyContainer",
    Position = UDim2.fromOffset(0, TOP_H),
    Size = UDim2.new(1, 0, 1, -TOP_H),
    BackgroundTransparency = 1,
    Visible = true,
    ZIndex = 2
}, frame) :: Frame

local statusBox = create("Frame", {
    Position = UDim2.fromOffset(12, 10),
    Size = UDim2.new(1, -24, 0, 26),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.14,
    BorderSizePixel = 0,
    ZIndex = 3
}, body) :: Frame
statusStroke = addStroke(statusBox, UI_COLORS.border, 1, 0)

statusRail = create("Frame", {
    Size = UDim2.new(0, 3, 1, 0),
    BackgroundColor3 = UI_COLORS.muted,
    BorderSizePixel = 0,
    ZIndex = 4
}, statusBox) :: Frame

statusLabel = create("TextLabel", {
    Position = UDim2.fromOffset(11, 0),
    Size = UDim2.new(1, -18, 1, 0),
    BackgroundTransparency = 1,
    Text = "Initializing scanner...",
    TextColor3 = UI_COLORS.muted,
    Font = Enum.Font.GothamMedium,
    TextSize = 11,
    TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4
}, statusBox) :: TextLabel

local telemetryRow = create("Frame", {
    Position = UDim2.fromOffset(12, 44),
    Size = UDim2.new(1, -24, 0, 44),
    BackgroundTransparency = 1,
    ZIndex = 3
}, body) :: Frame

local biomeCard = create("Frame", {
    Size = UDim2.new(0.5, -3, 1, 0),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.14,
    BorderSizePixel = 0,
    ZIndex = 3
}, telemetryRow) :: Frame
addStroke(biomeCard, UI_COLORS.border, 1, 0)

create("TextLabel", {
    Position = UDim2.fromOffset(10, 5),
    Size = UDim2.new(1, -16, 0, 12),
    BackgroundTransparency = 1,
    Text = "CURRENT BIOME",
    TextColor3 = UI_COLORS.muted,
    Font = Enum.Font.Code,
    TextSize = 8.5,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4
}, biomeCard)

local biomeInfo = create("TextLabel", {
    Position = UDim2.fromOffset(10, 19),
    Size = UDim2.new(1, -16, 0, 18),
    BackgroundTransparency = 1,
    Text = "Waiting for HUD",
    TextColor3 = UI_COLORS.text,
    Font = Enum.Font.GothamBold,
    TextSize = 11.5,
    TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4
}, biomeCard) :: TextLabel

local showCard = create("Frame", {
    Position = UDim2.new(0.5, 3, 0, 0),
    Size = UDim2.new(0.5, -3, 1, 0),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.14,
    BorderSizePixel = 0,
    ZIndex = 3
}, telemetryRow) :: Frame
addStroke(showCard, UI_COLORS.border, 1, 0)

create("TextLabel", {
    Position = UDim2.fromOffset(10, 5),
    Size = UDim2.new(1, -16, 0, 12),
    BackgroundTransparency = 1,
    Text = "MARI / JESTER & MONEY",
    TextColor3 = UI_COLORS.muted,
    Font = Enum.Font.Code,
    TextSize = 8.5,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4
}, showCard)

local showInfo = create("TextLabel", {
    Position = UDim2.fromOffset(10, 19),
    Size = UDim2.new(1, -16, 0, 18),
    BackgroundTransparency = 1,
    Text = formatMoney(getPlayerMoney()),
    TextColor3 = UI_COLORS.green,
    Font = Enum.Font.GothamBold,
    TextSize = 11.5,
    TextTruncate = Enum.TextTruncate.AtEnd,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 4
}, showCard) :: TextLabel

local tabsContainer = create("Frame", {
    Position = UDim2.fromOffset(12, 96),
    Size = UDim2.new(1, -24, 0, 30),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.14,
    BorderSizePixel = 0,
    ZIndex = 3
}, body) :: Frame
addStroke(tabsContainer, UI_COLORS.border, 1, 0)

local function makeTab(text: string, x: number, width: number, activeColor: Color3)
    local b = create("TextButton", {
        Position = UDim2.new(x, 0, 0, 0),
        Size = UDim2.new(width, 0, 1, 0),
        BackgroundColor3 = UI_COLORS.surface,
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = UI_COLORS.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 8.5,
        AutoButtonColor = false,
        ZIndex = 4
    }, tabsContainer) :: TextButton

    local underline = create("Frame", {
        Name = "ActiveLine",
        Position = UDim2.new(0, 0, 1, -2),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = activeColor,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 5
    }, b) :: Frame

    return b, underline
end

local biomeTab, biomeLine = makeTab("BIOMES", 0.00, 0.17, UI_COLORS.accent)
local showTab, showLine = makeTab("SHOWS", 0.17, 0.17, UI_COLORS.accent)
local shopsTab, shopsLine = makeTab("SHOPS", 0.34, 0.17, UI_COLORS.green)
local uselessTab, uselessLine = makeTab("USELESS", 0.51, 0.28, UI_COLORS.red)
local settingsTab, settingsLine = makeTab("SETTINGS", 0.79, 0.21, UI_COLORS.accent)

search = create("TextBox", {
    Position = UDim2.fromOffset(12, 134),
    Size = UDim2.new(1, -24, 0, 28),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.14,
    Text = "",
    PlaceholderText = "Filter biomes or shows...",
    PlaceholderColor3 = UI_COLORS.muted,
    TextColor3 = UI_COLORS.text,
    Font = Enum.Font.Gotham,
    TextSize = 11,
    ClearTextOnFocus = false,
    ClipsDescendants = true,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 3
}, body) :: TextBox
local searchStroke = addStroke(search, UI_COLORS.border, 1, 0)
create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, search)

trackConn(search.Focused:Connect(function()
    tween(searchStroke, 0.12, { Color = UI_COLORS.accent })
end))
trackConn(search.FocusLost:Connect(function()
    tween(searchStroke, 0.12, { Color = UI_COLORS.border })
end))

local list = create("ScrollingFrame", {
    Position = UDim2.fromOffset(12, 170),
    Size = UDim2.new(1, -24, 1, -228),
    BackgroundColor3 = UI_COLORS.panel,
    BackgroundTransparency = 0.18,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = UI_COLORS.subAccent,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ZIndex = 3
}, body) :: ScrollingFrame
addStroke(list, UI_COLORS.border, 1, 0)
create("UIPadding", {
    PaddingTop = UDim.new(0, 6),
    PaddingBottom = UDim.new(0, 6),
    PaddingLeft = UDim.new(0, 6),
    PaddingRight = UDim.new(0, 6)
}, list)

create("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
}, list)

local footer = create("Frame", {
    Position = UDim2.new(0, 12, 1, -48),
    Size = UDim2.new(1, -24, 0, 36),
    BackgroundTransparency = 1,
    ZIndex = 3
}, body) :: Frame

local runBtn = create("TextButton", {
    Size = UDim2.new(0.64, -3, 1, 0),
    BackgroundColor3 = UI_COLORS.green,
    Text = "START HOP",
    TextColor3 = UI_COLORS.bg,
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    AutoButtonColor = false,
    ZIndex = 4
}, footer) :: TextButton
addStroke(runBtn, UI_COLORS.borderActive, 1, 0.4)

local hopNowBtn = create("TextButton", {
    Position = UDim2.new(0.64, 3, 0, 0),
    Size = UDim2.new(0.36, -3, 1, 0),
    BackgroundColor3 = UI_COLORS.surface,
    BackgroundTransparency = 0.08,
    Text = "HOP NOW",
    TextColor3 = UI_COLORS.accent,
    Font = Enum.Font.GothamBold,
    TextSize = 11,
    AutoButtonColor = false,
    ZIndex = 4
}, footer) :: TextButton
addStroke(hopNowBtn, UI_COLORS.borderActive, 1, 0)

trackConn(hopNowBtn.MouseEnter:Connect(function()
    tween(hopNowBtn, 0.12, { BackgroundColor3 = UI_COLORS.rowHover })
end))
trackConn(hopNowBtn.MouseLeave:Connect(function()
    tween(hopNowBtn, 0.12, { BackgroundColor3 = UI_COLORS.surface })
end))

local function ensureGuiMounted()
    if not scriptAlive or not isCurrentInstance() then
        return
    end
    local targetParent = resolveGuiParent()
    if gui and gui.Parent ~= targetParent then
        pcall(function()
            gui.Parent = targetParent
        end)
    end
    if gui then
        gui.Enabled = true
    end
    if frame then
        frame.Visible = true
    end
    if not minimized and body then
        body.Visible = true
    end
end

local function playAlertSound()
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://4590662766"
        s.Volume = 1
        s.Parent = SoundService
        s:Play()
        task.delay(4, function()
            pcall(function()
                s:Destroy()
            end)
        end)
    end)
end

local function updateTargetCounter()
    local total = countSelectedTargets()
    targetPillLabel.Text = total == 1 and "1 TARGET" or (total .. " TARGETS")
end

local function refreshRunButton()
    runBtn.Text = cfg.running and "STOP HOP" or "START HOP"
    tween(runBtn, 0.12, {
        BackgroundColor3 = cfg.running and UI_COLORS.red or UI_COLORS.green
    })
    runBtn.TextColor3 = UI_COLORS.bg
end

local function clearList()
    for _, obj in ipairs(list:GetChildren()) do
        if obj:IsA("GuiObject") then
            obj:Destroy()
        end
    end
end

local function addHeader(text: string, color: Color3?)
    create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or UI_COLORS.subAccent,
        Font = Enum.Font.Code,
        TextSize = 9.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4
    }, list)
end

local function addWarningBanner(titleText: string, bodyText: string)
    local box = create("Frame", {
        Size = UDim2.new(1, 0, 0, 68),
        BackgroundColor3 = UI_COLORS.warnBg,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        ZIndex = 4
    }, list) :: Frame
    addStroke(box, UI_COLORS.red, 1, 0)

    create("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = UI_COLORS.red,
        BorderSizePixel = 0,
        ZIndex = 5
    }, box)

    create("TextLabel", {
        Position = UDim2.fromOffset(11, 6),
        Size = UDim2.new(1, -18, 0, 14),
        BackgroundTransparency = 1,
        Text = titleText,
        TextColor3 = UI_COLORS.red,
        Font = Enum.Font.GothamBold,
        TextSize = 10.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5
    }, box)

    create("TextLabel", {
        Position = UDim2.fromOffset(11, 22),
        Size = UDim2.new(1, -18, 0, 40),
        BackgroundTransparency = 1,
        Text = bodyText,
        TextColor3 = UI_COLORS.text,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5
    }, box)
end

local function addInfoRow(text: string, color: Color3?, tagText: string?, tagColor: Color3?)
    local box = create("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = UI_COLORS.row,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        ZIndex = 4
    }, list) :: Frame
    addStroke(box, UI_COLORS.border, 1, 0)

    local hasTag = type(tagText) == "string" and tagText ~= ""
    local rightPad = hasTag and 88 or 20

    create("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -rightPad, 1, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or UI_COLORS.muted,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5
    }, box)

    if hasTag then
        local tagBox = create("Frame", {
            Position = UDim2.new(1, -80, 0.5, -9),
            Size = UDim2.fromOffset(72, 18),
            BackgroundColor3 = UI_COLORS.bg,
            BorderSizePixel = 0,
            ZIndex = 5
        }, box) :: Frame
        addStroke(tagBox, tagColor or UI_COLORS.border, 1, 0)

        create("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = tagText,
            TextColor3 = tagColor or UI_COLORS.subAccent,
            Font = Enum.Font.Code,
            TextSize = 9,
            ZIndex = 6
        }, tagBox)
    end
end

local function renderListView()
    if not list or not list.Parent then
        return
    end
    clearList()

    if activeTab == "BIOMES" then
        addHeader("TARGET BIOMES")

        local matches = 0
        for _, name in ipairs(BIOMES) do
            if searchText == "" or norm(name):find(searchText, 1, true) then
                matches += 1
                local key = "B:" .. norm(name)
                local selected = cfg.sel[key] == true
                local baseColor = selected and UI_COLORS.rowSelected or UI_COLORS.row
                local hoverColor = selected and UI_COLORS.rowSelectedHover or UI_COLORS.rowHover
                local strokeColor = selected and UI_COLORS.green or UI_COLORS.border

                local b = create("TextButton", {
                    Size = UDim2.new(1, 0, 0, 32),
                    BackgroundColor3 = baseColor,
                    BackgroundTransparency = 0.1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 4
                }, list) :: TextButton
                local rowStroke = addStroke(b, strokeColor, 1, selected and 0.25 or 0)

                trackConn(b.MouseEnter:Connect(function()
                    tween(b, 0.1, { BackgroundColor3 = hoverColor })
                    tween(rowStroke, 0.1, { Color = selected and UI_COLORS.green or UI_COLORS.borderActive })
                end))
                trackConn(b.MouseLeave:Connect(function()
                    tween(b, 0.1, { BackgroundColor3 = baseColor })
                    tween(rowStroke, 0.1, { Color = strokeColor })
                end))

                local checkOuter = create("Frame", {
                    Position = UDim2.new(0, 10, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundColor3 = UI_COLORS.bg,
                    BorderSizePixel = 0,
                    ZIndex = 5
                }, b) :: Frame
                addStroke(checkOuter, selected and UI_COLORS.green or UI_COLORS.borderActive, 1, 0)

                if selected then
                    create("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = UI_COLORS.green,
                        BorderSizePixel = 0,
                        ZIndex = 6
                    }, checkOuter)
                end

                create("TextLabel", {
                    Position = UDim2.fromOffset(32, 0),
                    Size = UDim2.new(1, -44, 1, 0),
                    BackgroundTransparency = 1,
                    Text = name,
                    TextColor3 = selected and UI_COLORS.text or UI_COLORS.accent,
                    Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                    TextSize = 11,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 5
                }, b)

                trackConn(b.MouseButton1Click:Connect(function()
                    cfg.sel[key] = (not cfg.sel[key]) or nil
                    save()
                    updateTargetCounter()
                    renderListView()
                end))
            end
        end

        if matches == 0 then
            addInfoRow("No biomes match your filter.")
        end

        addHeader("ACTIVE SERVER BIOME")
        local activeBiome = currentBiome
        if isShowActive() then
            addInfoRow("Biome scan locked while Ado show is active", UI_COLORS.amber, "LOCKED", UI_COLORS.amber)
        elseif activeBiome then
            addInfoRow(DISPLAY_BIOME[activeBiome] or activeBiome, UI_COLORS.green, "ACTIVE", UI_COLORS.green)
        else
            addInfoRow("Reading game HUD...", UI_COLORS.amber)
        end

    elseif activeTab == "SHOWS" then
        addHeader("TARGET ADO SHOWS")

        local matches = 0
        for _, name in ipairs(SHOWS) do
            if searchText == "" or norm(name):find(searchText, 1, true) then
                matches += 1
                local key = "S:" .. norm(name)
                local selected = cfg.sel[key] == true
                local baseColor = selected and UI_COLORS.rowSelected or UI_COLORS.row
                local hoverColor = selected and UI_COLORS.rowSelectedHover or UI_COLORS.rowHover
                local strokeColor = selected and UI_COLORS.green or UI_COLORS.border

                local b = create("TextButton", {
                    Size = UDim2.new(1, 0, 0, 32),
                    BackgroundColor3 = baseColor,
                    BackgroundTransparency = 0.1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 4
                }, list) :: TextButton
                local rowStroke = addStroke(b, strokeColor, 1, selected and 0.25 or 0)

                trackConn(b.MouseEnter:Connect(function()
                    tween(b, 0.1, { BackgroundColor3 = hoverColor })
                    tween(rowStroke, 0.1, { Color = selected and UI_COLORS.green or UI_COLORS.borderActive })
                end))
                trackConn(b.MouseLeave:Connect(function()
                    tween(b, 0.1, { BackgroundColor3 = baseColor })
                    tween(rowStroke, 0.1, { Color = strokeColor })
                end))

                local checkOuter = create("Frame", {
                    Position = UDim2.new(0, 10, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundColor3 = UI_COLORS.bg,
                    BorderSizePixel = 0,
                    ZIndex = 5
                }, b) :: Frame
                addStroke(checkOuter, selected and UI_COLORS.green or UI_COLORS.borderActive, 1, 0)

                if selected then
                    create("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = UI_COLORS.green,
                        BorderSizePixel = 0,
                        ZIndex = 6
                    }, checkOuter)
                end

                create("TextLabel", {
                    Position = UDim2.fromOffset(32, 0),
                    Size = UDim2.new(1, -44, 1, 0),
                    BackgroundTransparency = 1,
                    Text = name,
                    TextColor3 = selected and UI_COLORS.text or UI_COLORS.accent,
                    Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                    TextSize = 11,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 5
                }, b)

                trackConn(b.MouseButton1Click:Connect(function()
                    cfg.sel[key] = (not cfg.sel[key]) or nil
                    save()
                    updateTargetCounter()
                    renderListView()
                end))
            end
        end

        if matches == 0 then
            addInfoRow("No shows match your filter.")
        end

        addHeader("ACTIVE CONCERT EVENT")
        local liveShow = currentShow
        if isShowActive() and liveShow then
            addInfoRow(liveShow, UI_COLORS.green, "LIVE", UI_COLORS.green)
        else
            addInfoRow("No active ConcertState event.")
        end

    elseif activeTab == "SHOPS" then
        local tpLabel, _, useBtn = findInventoryTeleporterUI()
        local hasTpUI = (tpLabel ~= nil or useBtn ~= nil)

        addHeader("INVENTORY UI TELEPORTER (MARI & JESTER)")
        addInfoRow(
            hasTpUI and "Merchant Teleporter detected in Inventory UI" or "Open Inventory > Gears > Tool (Merchant Teleporter)",
            hasTpUI and UI_COLORS.green or UI_COLORS.amber,
            hasTpUI and "READY" or "OPEN INV",
            hasTpUI and UI_COLORS.green or UI_COLORS.amber
        )

        local tpRow = create("TextButton", {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = cfg.autoShopTp and UI_COLORS.rowSelected or UI_COLORS.row,
            BackgroundTransparency = 0.1,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 4
        }, list) :: TextButton
        addStroke(tpRow, cfg.autoShopTp and UI_COLORS.green or UI_COLORS.border, 1, 0)

        create("TextLabel", {
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -90, 1, 0),
            BackgroundTransparency = 1,
            Text = "Auto Use Merchant Teleporter on Mari/Jester",
            TextColor3 = UI_COLORS.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5
        }, tpRow)

        local tpTag = create("Frame", {
            Position = UDim2.new(1, -74, 0.5, -9),
            Size = UDim2.fromOffset(66, 18),
            BackgroundColor3 = UI_COLORS.bg,
            BorderSizePixel = 0,
            ZIndex = 5
        }, tpRow) :: Frame
        addStroke(tpTag, cfg.autoShopTp and UI_COLORS.green or UI_COLORS.muted, 1, 0)
        create("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = cfg.autoShopTp and "ON" or "OFF",
            TextColor3 = cfg.autoShopTp and UI_COLORS.green or UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            ZIndex = 6
        }, tpTag)

        trackConn(tpRow.MouseButton1Click:Connect(function()
            if not cfg.autoShopTp then
                local okTp, msgTp = useMerchantTeleporter("Test/Enable")
                if not okTp then
                    cfg.autoShopTp = false
                    save()
                    updateStatus(msgTp, UI_COLORS.red, UI_COLORS.red)
                    sendCoreGuiNotification("Merchant Teleporter Required", msgTp, 8)
                    renderListView()
                    return
                end
                cfg.autoShopTp = true
                save()
                updateStatus("Auto Merchant Teleporter enabled", UI_COLORS.green, UI_COLORS.green)
            else
                cfg.autoShopTp = false
                save()
                updateStatus("Auto Merchant Teleporter disabled", UI_COLORS.muted)
            end
            renderListView()
        end))

        local limitBox = create("Frame", {
            Size = UDim2.new(1, 0, 0, 72),
            BackgroundColor3 = UI_COLORS.row,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 4
        }, list) :: Frame
        addStroke(limitBox, UI_COLORS.border, 1, 0)

        create("TextLabel", {
            Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(0.55, -10, 0, 14),
            BackgroundTransparency = 1,
            Text = "MIN BALANCE LIMIT",
            TextColor3 = UI_COLORS.text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5
        }, limitBox)

        create("TextLabel", {
            Position = UDim2.new(0.55, 0, 0, 6),
            Size = UDim2.new(0.45, -10, 0, 14),
            BackgroundTransparency = 1,
            Text = "BAL: " .. formatMoney(getPlayerMoney()),
            TextColor3 = UI_COLORS.green,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 5
        }, limitBox)

        local limitInput = create("TextBox", {
            Position = UDim2.fromOffset(8, 24),
            Size = UDim2.new(1, -72, 0, 26),
            BackgroundColor3 = UI_COLORS.bg,
            BackgroundTransparency = 0.05,
            Text = ("%.0f"):format(cfg.shopMinMoney),
            PlaceholderText = "Min money to keep after buy (e.g. 50000)",
            PlaceholderColor3 = UI_COLORS.muted,
            TextColor3 = UI_COLORS.accent,
            Font = Enum.Font.Code,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false,
            ClipsDescendants = true,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 5
        }, limitBox) :: TextBox
        addStroke(limitInput, UI_COLORS.border, 1, 0)
        create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, limitInput)

        local setLimitBtn = create("TextButton", {
            Position = UDim2.new(1, -60, 0, 24),
            Size = UDim2.fromOffset(52, 26),
            BackgroundColor3 = UI_COLORS.surface,
            Text = "SET",
            TextColor3 = UI_COLORS.accent,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
            ZIndex = 5
        }, limitBox) :: TextButton
        addStroke(setLimitBtn, UI_COLORS.borderActive, 1, 0)

        create("TextLabel", {
            Position = UDim2.fromOffset(10, 53),
            Size = UDim2.new(1, -20, 0, 14),
            BackgroundTransparency = 1,
            Text = "Source: " .. tostring(lastMoneySource or "none"),
            TextColor3 = UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5
        }, limitBox)

        local function applyMoneyLimit()
            local parsed = parseFormattedNumber(limitInput.Text)
            if parsed and isFiniteNumber(parsed) then
                cfg.shopMinMoney = clampSafeInt(parsed, 0, MAX_SAFE_INT)
                limitInput.Text = ("%.0f"):format(cfg.shopMinMoney)
                save()
                updateStatus("Money limit set to " .. formatMoney(cfg.shopMinMoney), UI_COLORS.green, UI_COLORS.green)
            else
                limitInput.Text = ("%.0f"):format(cfg.shopMinMoney)
                updateStatus("Invalid or out-of-range number for money limit", UI_COLORS.red, UI_COLORS.red)
            end
            renderListView()
        end

        trackConn(limitInput.FocusLost:Connect(applyMoneyLimit))
        trackConn(setLimitBtn.MouseButton1Click:Connect(applyMoneyLimit))

        for _, merchantKey in ipairs({ "JESTER", "MARI" }) do
            addHeader((merchantKey == "JESTER") and "JESTER ITEMS" or "MARI ITEMS")
            for _, itemDef in ipairs(SHOP_ITEMS) do
                if itemDef.shop == merchantKey then
                    local selected = cfg.shopSel[itemDef.id] == true
                    local okBuy, _, afterM = canAffordWithLimit(itemDef.price)
                    local itemRow = create("TextButton", {
                        Size = UDim2.new(1, 0, 0, 32),
                        BackgroundColor3 = selected and UI_COLORS.rowSelected or UI_COLORS.row,
                        BackgroundTransparency = 0.1,
                        Text = "",
                        AutoButtonColor = false,
                        ZIndex = 4
                    }, list) :: TextButton
                    addStroke(itemRow, selected and UI_COLORS.green or UI_COLORS.border, 1, 0)

                    create("TextLabel", {
                        Position = UDim2.fromOffset(12, 0),
                        Size = UDim2.new(1, -92, 1, 0),
                        BackgroundTransparency = 1,
                        Text = ("%s (After: %s)"):format(itemDef.name, formatMoney(afterM)),
                        TextColor3 = selected and UI_COLORS.text or UI_COLORS.accent,
                        Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                        TextSize = 11,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 5
                    }, itemRow)

                    local priceTag = create("Frame", {
                        Position = UDim2.new(1, -74, 0.5, -9),
                        Size = UDim2.fromOffset(66, 18),
                        BackgroundColor3 = UI_COLORS.bg,
                        BorderSizePixel = 0,
                        ZIndex = 5
                    }, itemRow) :: Frame
                    addStroke(priceTag, okBuy and UI_COLORS.green or UI_COLORS.amber, 1, 0)
                    create("TextLabel", {
                        Size = UDim2.fromScale(1, 1),
                        BackgroundTransparency = 1,
                        Text = formatMoney(itemDef.price),
                        TextColor3 = okBuy and UI_COLORS.green or UI_COLORS.amber,
                        Font = Enum.Font.Code,
                        TextSize = 9,
                        ZIndex = 6
                    }, priceTag)

                    trackConn(itemRow.MouseButton1Click:Connect(function()
                        cfg.shopSel[itemDef.id] = (not cfg.shopSel[itemDef.id]) or nil
                        save()
                        renderListView()
                    end))
                end
            end
        end

    elseif activeTab == "USELESS" then
        addHeader("WARNING // DO NOT USE", UI_COLORS.red)
        addWarningBanner(
            "DO NOT ENABLE NORMAL BIOME",
            "Nearly 100% of public servers default to NORMAL. If you enable this, the hopper will immediately match on your first server, ping your webhook, and stop hopping — breaking all rare biome hunts."
        )

        addHeader("DEFAULT / USELESS BIOME")
        for _, name in ipairs(USELESS_BIOMES) do
            local key = "B:" .. norm(name)
            local selected = cfg.sel[key] == true
            local rowBtn = create("TextButton", {
                Size = UDim2.new(1, 0, 0, 32),
                BackgroundColor3 = selected and UI_COLORS.warnBg or UI_COLORS.row,
                BackgroundTransparency = 0.1,
                Text = "",
                AutoButtonColor = false,
                ZIndex = 4
            }, list) :: TextButton
            addStroke(rowBtn, selected and UI_COLORS.red or UI_COLORS.border, 1, 0)

            create("TextLabel", {
                Position = UDim2.fromOffset(12, 0),
                Size = UDim2.new(1, -90, 1, 0),
                BackgroundTransparency = 1,
                Text = name,
                TextColor3 = UI_COLORS.text,
                Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5
            }, rowBtn)

            local tag = create("Frame", {
                Position = UDim2.new(1, -74, 0.5, -9),
                Size = UDim2.fromOffset(66, 18),
                BackgroundColor3 = UI_COLORS.bg,
                BorderSizePixel = 0,
                ZIndex = 5
            }, rowBtn) :: Frame
            addStroke(tag, UI_COLORS.red, 1, 0)
            create("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = "DEFAULT",
                TextColor3 = UI_COLORS.red,
                Font = Enum.Font.Code,
                TextSize = 9,
                ZIndex = 6
            }, tag)

            trackConn(rowBtn.MouseButton1Click:Connect(function()
                local newState = not cfg.sel[key]
                cfg.sel[key] = newState or nil
                save()
                updateTargetCounter()
                if newState then
                    updateStatus("WARNING: NORMAL enabled — hopper will stop on almost every server!", UI_COLORS.red, UI_COLORS.red)
                    sendCoreGuiNotification(
                        "Useless Target Enabled (NORMAL)",
                        "Almost every server defaults to NORMAL. Enabling this will stop hopping immediately and break hunting for rare biomes!",
                        8
                    )
                end
                renderListView()
            end))
        end

    else
        addHeader("EXECUTOR & RELOAD")
        local lvlTag = EXEC_INFO.level and ("LVL " .. tostring(EXEC_INFO.level)) or "LVL ?"
        local stabilityText = EXEC_INFO.isOptimal
            and "Hop Stability: OPTIMAL"
            or "Hop Stability: LOW (May crash on hops)"
        local stabilityColor = EXEC_INFO.isOptimal and UI_COLORS.green or UI_COLORS.amber

        addInfoRow("Executor: " .. EXEC_INFO.display, UI_COLORS.text, lvlTag, stabilityColor)
        addInfoRow(
            cleanText(GITHUB_RAW_URL) ~= "" and "Source: GitHub RAW + Local Fallback" or "Source: Local biomehop.lua + Queue",
            UI_COLORS.subAccent,
            "QUEUE ON",
            UI_COLORS.green
        )

        addHeader("DISCORD WEBHOOK & LIVE SESSION")
        local whBox = create("Frame", {
            Size = UDim2.new(1, 0, 0, 74),
            BackgroundColor3 = UI_COLORS.row,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 4
        }, list) :: Frame
        addStroke(whBox, UI_COLORS.border, 1, 0)

        create("TextLabel", {
            Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(1, -90, 0, 14),
            BackgroundTransparency = 1,
            Text = "WEBHOOK URL",
            TextColor3 = UI_COLORS.text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5
        }, whBox)

        local hasWebhook = (cfg.webhook ~= "" and cfg.webhook:match("^https?://") ~= nil)
        create("TextLabel", {
            Position = UDim2.new(1, -84, 0, 6),
            Size = UDim2.fromOffset(74, 14),
            BackgroundTransparency = 1,
            Text = hasWebhook and "SAVED" or "EMPTY",
            TextColor3 = hasWebhook and UI_COLORS.green or UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 5
        }, whBox)

        local whInput = create("TextBox", {
            Position = UDim2.fromOffset(8, 24),
            Size = UDim2.new(1, -72, 0, 26),
            BackgroundColor3 = UI_COLORS.bg,
            BackgroundTransparency = 0.05,
            Text = cfg.webhook,
            PlaceholderText = "https://discord.com/api/webhooks/...",
            PlaceholderColor3 = UI_COLORS.muted,
            TextColor3 = UI_COLORS.accent,
            Font = Enum.Font.Code,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false,
            ClipsDescendants = true,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 5
        }, whBox) :: TextBox
        addStroke(whInput, UI_COLORS.border, 1, 0)
        create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, whInput)

        local saveWhBtn = create("TextButton", {
            Position = UDim2.new(1, -60, 0, 24),
            Size = UDim2.fromOffset(52, 26),
            BackgroundColor3 = UI_COLORS.surface,
            Text = "SAVE",
            TextColor3 = UI_COLORS.accent,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
            ZIndex = 5
        }, whBox) :: TextButton
        addStroke(saveWhBtn, UI_COLORS.borderActive, 1, 0)

        create("TextLabel", {
            Position = UDim2.fromOffset(10, 54),
            Size = UDim2.new(1, -20, 0, 14),
            BackgroundTransparency = 1,
            Text = "Path: " .. WEBHOOK_FILE,
            TextColor3 = UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5
        }, whBox)

        local function applyWebhookSave()
            local trimmed = cleanText(whInput.Text)
            if trimmed == "" then
                cfg.webhook = ""
                session.messageId = ""
                saveWebhookFile()
                saveSession()
                updateStatus("Webhook cleared in " .. WEBHOOK_FILE, UI_COLORS.muted)
            elseif trimmed:match("^https?://") then
                cfg.webhook = trimmed
                session.messageId = ""
                saveWebhookFile()
                saveSession()
                updateStatus("Saved • creating live session embed...", UI_COLORS.green, UI_COLORS.green)
                enqueueSessionSync()
            else
                whInput.Text = cfg.webhook
                updateStatus("Invalid URL (must start with https://)", UI_COLORS.red, UI_COLORS.red)
            end
            renderListView()
        end

        trackConn(whInput.FocusLost:Connect(applyWebhookSave))
        trackConn(saveWhBtn.MouseButton1Click:Connect(applyWebhookSave))

        local function makeSettingAction(labelText: string, tagStr: string, tagCol: Color3, cb: () -> ())
            local row = create("TextButton", {
                Size = UDim2.new(1, 0, 0, 32),
                BackgroundColor3 = UI_COLORS.row,
                BackgroundTransparency = 0.1,
                Text = "",
                AutoButtonColor = false,
                ZIndex = 4
            }, list) :: TextButton
            addStroke(row, UI_COLORS.border, 1, 0)

            create("TextLabel", {
                Position = UDim2.fromOffset(12, 0),
                Size = UDim2.new(1, -92, 1, 0),
                BackgroundTransparency = 1,
                Text = labelText,
                TextColor3 = UI_COLORS.accent,
                Font = Enum.Font.GothamMedium,
                TextSize = 11,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5
            }, row)

            local tagFrame = create("Frame", {
                Position = UDim2.new(1, -74, 0.5, -9),
                Size = UDim2.fromOffset(66, 18),
                BackgroundColor3 = UI_COLORS.bg,
                BorderSizePixel = 0,
                ZIndex = 5
            }, row) :: Frame
            addStroke(tagFrame, tagCol, 1, 0)
            create("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = tagStr,
                TextColor3 = tagCol,
                Font = Enum.Font.Code,
                TextSize = 9,
                ZIndex = 6
            }, tagFrame)

            trackConn(row.MouseButton1Click:Connect(function()
                cb()
                renderListView()
            end))
        end

        makeSettingAction(
            "Ping @everyone on target match",
            cfg.webhookPing and "ON" or "OFF",
            cfg.webhookPing and UI_COLORS.green or UI_COLORS.muted,
            function()
                cfg.webhookPing = not cfg.webhookPing
                saveWebhookFile()
            end
        )

        makeSettingAction(
            "Update live session message now",
            session.messageId ~= "" and "EDIT" or "POST",
            UI_COLORS.subAccent,
            function()
                updateStatus("Syncing live session message...", UI_COLORS.amber, UI_COLORS.amber)
                task.spawn(function()
                    if not scriptAlive or not isCurrentInstance() then
                        return
                    end
                    local ok, info = syncSessionWebhook(true)
                    if not scriptAlive or not isCurrentInstance() then
                        return
                    end
                    if ok then
                        updateStatus(("Session message %s"):format(tostring(info):lower()), UI_COLORS.green, UI_COLORS.green)
                    else
                        updateStatus(("Session sync failed (%s)"):format(tostring(info)), UI_COLORS.red, UI_COLORS.red)
                    end
                end)
            end
        )

        makeSettingAction(
            "Reset session stats (new message)",
            ("%d HOPS"):format(clampSafeInt(session.hops, 0, MAX_SAFE_INT)),
            UI_COLORS.subAccent,
            function()
                resetSessionStats()
                local activeBiome = currentBiome
                if activeBiome and not isShowActive() then
                    recordBiomeInSession(activeBiome)
                end
                for _, shopDef in ipairs(KNOWN_SHOPS) do
                    if currentShops[shopDef.key] then
                        recordShopInSession(shopDef.key, shopDef.label)
                    end
                end
                updateStatus("Session stats reset", UI_COLORS.green, UI_COLORS.green)
                enqueueSessionSync()
            end
        )

        addHeader("HOPPER SETTINGS")

        makeSettingAction(
            "Auto-skip cutscene / roll prompts",
            cfg.autoSkip and "ON" or "OFF",
            cfg.autoSkip and UI_COLORS.green or UI_COLORS.muted,
            function()
                cfg.autoSkip = not cfg.autoSkip
                save()
            end
        )

        makeSettingAction(
            "Hop interval (after biome read)",
            ("%ds"):format(cfg.hopDelay),
            UI_COLORS.accent,
            function()
                local nextIdx = 1
                for i, v in ipairs(DELAY_OPTIONS) do
                    if v == cfg.hopDelay then
                        nextIdx = (i % #DELAY_OPTIONS) + 1
                        break
                    end
                end
                cfg.hopDelay = DELAY_OPTIONS[nextIdx]
                save()
            end
        )

        makeSettingAction(
            "Clear visited servers",
            "RESET",
            UI_COLORS.amber,
            function()
                cfg.visited = {}
                table.clear(serverPool)
                save()
                updateStatus("Visited server history cleared", UI_COLORS.green, UI_COLORS.green)
            end
        )

        makeSettingAction(
            "Clear selected targets",
            ("%d SET"):format(countSelectedTargets()),
            UI_COLORS.red,
            function()
                cfg.sel = {}
                cfg.running = false
                refreshRunButton()
                save()
                updateTargetCounter()
                updateStatus("All targets cleared", UI_COLORS.amber, UI_COLORS.amber)
            end
        )

        if lastError ~= "" then
            addHeader("LAST DIAGNOSTIC")
            addInfoRow(lastError, UI_COLORS.red)
        end
    end
end

local function selectTab(tab: string)
    activeTab = tab

    local tabMap = {
        BIOMES = { btn = biomeTab, line = biomeLine, color = UI_COLORS.text },
        SHOWS = { btn = showTab, line = showLine, color = UI_COLORS.text },
        SHOPS = { btn = shopsTab, line = shopsLine, color = UI_COLORS.green },
        USELESS = { btn = uselessTab, line = uselessLine, color = UI_COLORS.red },
        SETTINGS = { btn = settingsTab, line = settingsLine, color = UI_COLORS.text }
    }

    for key, data in pairs(tabMap) do
        local isCurrent = (key == tab)
        data.line.Visible = isCurrent
        local inactiveColor = UI_COLORS.muted
        if key == "USELESS" then
            inactiveColor = UI_COLORS.red
        elseif key == "SHOPS" then
            inactiveColor = UI_COLORS.subAccent
        end
        tween(data.btn, 0.12, {
            BackgroundTransparency = isCurrent and 0 or 1,
            TextColor3 = isCurrent and data.color or inactiveColor
        })
    end

    if tab == "SETTINGS" or tab == "USELESS" or tab == "SHOPS" then
        search.TextEditable = false
        search.Text = ""
        searchText = ""
        if tab == "USELESS" then
            search.PlaceholderText = "Warning: enabling NORMAL breaks biome hunting"
        elseif tab == "SHOPS" then
            search.PlaceholderText = ("Balance: %s  |  Min Limit: %s"):format(formatMoney(getPlayerMoney()), formatMoney(cfg.shopMinMoney))
        else
            search.PlaceholderText = "Filter disabled in settings"
        end
    else
        search.TextEditable = true
        search.PlaceholderText = "Filter biomes or shows..."
    end

    renderListView()
end

trackConn(biomeTab.MouseButton1Click:Connect(function() selectTab("BIOMES") end))
trackConn(showTab.MouseButton1Click:Connect(function() selectTab("SHOWS") end))
trackConn(shopsTab.MouseButton1Click:Connect(function() selectTab("SHOPS") end))
trackConn(uselessTab.MouseButton1Click:Connect(function() selectTab("USELESS") end))
trackConn(settingsTab.MouseButton1Click:Connect(function() selectTab("SETTINGS") end))

trackConn(search:GetPropertyChangedSignal("Text"):Connect(function()
    if activeTab == "BIOMES" or activeTab == "SHOWS" then
        searchText = norm(search.Text)
        renderListView()
    end
end))

local activeSizeTween: Tween? = nil

trackConn(minimizeBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    minBarV.Visible = minimized

    if activeSizeTween then
        pcall(function()
            activeSizeTween:Cancel()
        end)
        activeSizeTween = nil
    end

    if minimized then
        body.Visible = false
        activeSizeTween = tween(frame, 0.14, { Size = MINI_SIZE })
    else
        activeSizeTween = tween(frame, 0.14, { Size = FULL_SIZE })
        task.delay(0.05, function()
            if scriptAlive and isCurrentInstance() and gui.Parent and not minimized then
                body.Visible = true
            end
        end)
    end
end))

local dragging = false
local dragStart = Vector3.zero
local startPosition = frame.Position

local function clampWindowPosition(pos: UDim2): UDim2
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
    local currentW = frame.AbsoluteSize.X > 0 and frame.AbsoluteSize.X or WIN_W
    local currentH = minimized and TOP_H or (frame.AbsoluteSize.Y > 0 and frame.AbsoluteSize.Y or WIN_H)

    local x = math.clamp(pos.X.Offset, 0, math.max(0, vp.X - currentW))
    local y = math.clamp(pos.Y.Offset, 0, math.max(0, vp.Y - currentH))
    return UDim2.fromOffset(x, y)
end

trackConn(dragHandle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = frame.Position
    end
end))

trackConn(UIS.InputChanged:Connect(function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
    ) then
        local delta = input.Position - dragStart
        local rawPos = UDim2.fromOffset(
            startPosition.X.Offset + delta.X,
            startPosition.Y.Offset + delta.Y
        )
        frame.Position = clampWindowPosition(rawPos)
    end
end))

trackConn(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end))

-- =========================================================
-- SERVER HOP ENGINE
-- =========================================================

trackConn(TS.TeleportInitFailed:Connect(function(player, teleportResult, errorMessage)
    if not scriptAlive or not isCurrentInstance() or player ~= lp then
        return
    end

    hopping = false
    armQueueOnTeleport(true)
    ensureGuiMounted()

    local targetId = lastTargetJobId
    if targetId then
        cfg.visited[targetId] = os.time()
        save()
    end

    local resName = tostring(teleportResult and teleportResult.Name or "Failed")
    lastError = ("Teleport failed (%s): %s"):format(resName, tostring(errorMessage or ""))

    local cooldown = (teleportResult == Enum.TeleportResult.Flooded) and 4 or 1.5
    nextHopAt = os.clock() + cooldown

    updateStatus(("%s • retrying in %.0fs..."):format(resName, cooldown), UI_COLORS.amber, UI_COLORS.amber)
end))

if lp and type(lp.OnTeleport) == "RBXScriptSignal" then
    trackConn(lp.OnTeleport:Connect(function(teleportState)
        if not scriptAlive or not isCurrentInstance() then
            return
        end
        armQueueOnTeleport(true)
        if teleportState == Enum.TeleportState.Failed then
            hopping = false
            ensureGuiMounted()
        end
    end))
end

local function refillServerPool()
    local found = {}
    local cursor = ""

    for _ = 1, 4 do
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s"):format(
            game.PlaceId,
            cursor ~= "" and ("&cursor=" .. HS:UrlEncode(cursor)) or ""
        )

        local result, code = httpGetJson(url)
        if not result then
            return false, code
        end

        if type(result.data) == "table" then
            for _, server in ipairs(result.data) do
                if type(server.id) == "string"
                    and server.id ~= ""
                    and server.id ~= game.JobId
                    and not cfg.visited[server.id]
                    and type(server.playing) == "number"
                    and type(server.maxPlayers) == "number"
                    and server.playing >= 1
                    and server.playing <= (server.maxPlayers - 2) then
                    found[#found + 1] = server.id
                end
            end
        end

        if #found >= 25 or type(result.nextPageCursor) ~= "string" or result.nextPageCursor == "" then
            break
        end
        cursor = result.nextPageCursor
    end

    for i = #found, 2, -1 do
        local j = math.random(1, i)
        found[i], found[j] = found[j], found[i]
    end

    serverPool = found
    return true, 200
end

local function popValidServer(): string?
    while #serverPool > 0 do
        local id = table.remove(serverPool)
        if type(id) == "string" and id ~= game.JobId and not cfg.visited[id] then
            return id
        end
    end
    return nil
end

local function triggerHop(force: boolean)
    if not scriptAlive or not isCurrentInstance() or hopping or shopBusy then
        return
    end
    if not force and not currentBiome and not isShowActive() and (os.clock() - joinedAt < 25) then
        return
    end
    if not force and os.clock() < nextHopAt then
        return
    end

    hopping = true
    hopStartedAt = os.clock()

    local now = os.time()
    cfg.visited[game.JobId] = now

    for id, timestamp in pairs(cfg.visited) do
        if type(timestamp) ~= "number" or now - timestamp > 1800 then
            cfg.visited[id] = nil
        end
    end

    armQueueOnTeleport(true)

    local destination = popValidServer()

    if not destination then
        updateStatus("Fetching public server list...", UI_COLORS.amber, UI_COLORS.amber)

        local ok, code = refillServerPool()
        destination = popValidServer()

        if ok and not destination then
            cfg.visited = { [game.JobId] = now }
            refillServerPool()
            destination = popValidServer()
        end

        if not destination then
            hopping = false
            if code == 429 or code == 0 then
                lastError = "Roblox API rate limited (429). Waiting 5s..."
                updateStatus("API rate limited (429) • retrying in 5s...", UI_COLORS.red, UI_COLORS.red)
                nextHopAt = os.clock() + 5
            else
                lastError = "No HTTP response; using fallback teleport..."
                updateStatus("Teleporting (fallback route)...", UI_COLORS.accent, UI_COLORS.borderActive)
                nextHopAt = os.clock() + 5
                armQueueOnTeleport(true)
                pcall(function()
                    TS:Teleport(game.PlaceId, lp)
                end)
            end
            return
        end
    end

    lastTargetJobId = destination
    cfg.visited[destination] = now
    save()

    updateStatus(("Joining server (%d queued)..."):format(#serverPool), UI_COLORS.accent, UI_COLORS.borderActive)

    nextHopAt = os.clock() + 6
    armQueueOnTeleport(true)

    local teleported, err = pcall(function()
        TS:TeleportToPlaceInstance(game.PlaceId, destination, lp)
    end)

    if not teleported then
        hopping = false
        lastError = tostring(err)
        nextHopAt = os.clock() + 1.5
        updateStatus("Teleport init failed; trying next...", UI_COLORS.red, UI_COLORS.red)
    end
end

trackConn(runBtn.MouseButton1Click:Connect(function()
    if not cfg.running and countSelectedTargets() == 0 then
        updateStatus("Select at least 1 biome or show first", UI_COLORS.red, UI_COLORS.red)
        return
    end

    cfg.running = not cfg.running
    alertedTarget = nil

    if cfg.running then
        armQueueOnTeleport(true)
        joinedAt = os.clock()
        if currentBiome and not isShowActive() then
            biomeDetectedAt = os.clock()
        end
        nextHopAt = 0
        frameStroke.Color = UI_COLORS.borderActive
        topAccentLine.BackgroundColor3 = UI_COLORS.accent
    end
    save()
    refreshRunButton()
    enqueueSessionSync()
end))

trackConn(hopNowBtn.MouseButton1Click:Connect(function()
    hopping = false
    nextHopAt = 0
    armQueueOnTeleport(true)
    task.spawn(function()
        if scriptAlive and isCurrentInstance() then
            triggerHop(true)
        end
    end)
end))

trackConn(gui.Destroying:Connect(function()
    scriptAlive = false
    if activeSizeTween then
        pcall(function()
            activeSizeTween:Cancel()
        end)
        activeSizeTween = nil
    end
    for tw in pairs(activeTweens) do
        pcall(function()
            tw:Cancel()
        end)
        activeTweens[tw] = nil
    end
    for _, conn in ipairs(connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(connections)
end))

-- =========================================================
-- MAIN LOOP (LIVE UI REFRESH + SHOW LOCK + SAFE MONEY)
-- =========================================================

local prevHops = clampSafeInt(toSafeNumber(session.hops, 0) or 0, 0, MAX_SAFE_INT)
if session.lastJobId ~= "" and session.lastJobId ~= game.JobId then
    session.hops = clampSafeInt(prevHops + 1, 0, MAX_SAFE_INT)
end
session.lastJobId = game.JobId
saveSession()
enqueueSessionSync()

ensureGuiMounted()
updateTargetCounter()
selectTab("BIOMES")
refreshRunButton()

local GRACE = 3
local HUD_FAILSAFE_TIMEOUT = 25
local lastLiveUiRefresh = 0

while scriptAlive and isCurrentInstance() and gui.Parent do
    task.wait(0.5)
    if not scriptAlive or not isCurrentInstance() or not gui.Parent then
        break
    end

    ensureGuiMounted()
    armQueueOnTeleport(false)
    tryAutoSkip()

    if hopping and (os.clock() - hopStartedAt > 6) then
        hopping = false
        nextHopAt = 0
        armQueueOnTeleport(true)
    end

    local uiStateChanged = false
    local showOn = isShowActive()
    if showOn then
        local hadBiome = currentBiome ~= nil
        lockBiomeDuringShow()
        if hadBiome then
            uiStateChanged = true
        end
    else
        local ok, biome = pcall(getBiome)
        if not ok then
            biome = nil
        end

        if biome and biome ~= currentBiome then
            currentBiome = biome
            biomeDetectedAt = os.clock()
            alertedTarget = nil
            recordBiomeInSession(biome)
            enqueueSessionSync()
            uiStateChanged = true
        end
    end

    local prevMoney = lastMoney
    pcall(getPlayerMoney)
    if lastMoney ~= prevMoney then
        uiStateChanged = true
        if activeTab == "SHOPS" then
            pcall(function()
                search.PlaceholderText = ("Balance: %s  |  Min Limit: %s"):format(formatMoney(lastMoney), formatMoney(cfg.shopMinMoney))
            end)
        end
    end

    local shopOk, foundShops = pcall(scanActiveShops)
    if shopOk and type(foundShops) == "table" then
        local shopChanged = false
        for _, shopDef in ipairs(KNOWN_SHOPS) do
            local isPresent = foundShops[shopDef.key] == true
            if isPresent and not currentShops[shopDef.key] then
                currentShops[shopDef.key] = true
                shopChanged = true
                if recordShopInSession(shopDef.key, shopDef.label) then
                    enqueueSessionSync()
                end
                if shopDef.key == "MARI" or shopDef.key == "JESTER" then
                    handleMerchantVisit(shopDef.key, shopDef.label)
                end
            elseif not isPresent and currentShops[shopDef.key] then
                currentShops[shopDef.key] = nil
                shopChanged = true
            end
        end
        if shopChanged then
            uiStateChanged = true
        end
    end

    local activeShowStr = currentShow
    if activeShowStr and showOn then
        if recordShowInSession(activeShowStr) then
            enqueueSessionSync()
            uiStateChanged = true
        end
    elseif activeShowStr and not showOn then
        currentShow = nil
        showEndsAt = nil
        uiStateChanged = true
    end

    local activeBiomeForCheck = currentBiome
    local targetBiome = (not showOn)
        and activeBiomeForCheck ~= nil
        and cfg.sel["B:" .. activeBiomeForCheck] == true

    local currentShowNormalized = activeShowStr and norm(activeShowStr) or ""
    local targetShow = showOn
        and currentShowNormalized ~= ""
        and cfg.sel["S:" .. currentShowNormalized] == true

    if showOn then
        biomeInfo.Text = "Locked (Ado Show)"
        biomeInfo.TextColor3 = UI_COLORS.amber
    elseif activeBiomeForCheck then
        biomeInfo.Text = DISPLAY_BIOME[activeBiomeForCheck] or activeBiomeForCheck
        biomeInfo.TextColor3 = targetBiome and UI_COLORS.green or UI_COLORS.text
    else
        biomeInfo.Text = "Waiting for HUD..."
        biomeInfo.TextColor3 = UI_COLORS.amber
    end

    local activeMerchants = {}
    if currentShops["MARI"] then
        activeMerchants[#activeMerchants + 1] = "Mari"
    end
    if currentShops["JESTER"] then
        activeMerchants[#activeMerchants + 1] = "Jester"
    end

    local moneyStr = formatMoney(lastMoney)
    if #activeMerchants > 0 then
        showInfo.Text = ("%s • %s"):format(table.concat(activeMerchants, "+"), moneyStr)
        showInfo.TextColor3 = UI_COLORS.green
    else
        showInfo.Text = moneyStr
        showInfo.TextColor3 = (isFiniteNumber(lastMoney) and lastMoney > 0) and UI_COLORS.accent or UI_COLORS.muted
    end

    if hopping or shopBusy then
        -- Waiting for teleport or merchant UI action
    elseif countSelectedTargets() == 0 then
        updateStatus("Select target biomes or shows, then click START HOP", UI_COLORS.amber, UI_COLORS.border)
    elseif not cfg.running then
        updateStatus("Ready • Click START HOP to begin", UI_COLORS.muted, UI_COLORS.border)
    elseif targetBiome or targetShow then
        local showDisplayName = activeShowStr and (DISPLAY_SHOW[currentShowNormalized] or activeShowStr) or ""
        local biomeDisplayName = activeBiomeForCheck and (DISPLAY_BIOME[activeBiomeForCheck] or activeBiomeForCheck) or ""
        local targetName = targetShow and showDisplayName or biomeDisplayName
        local reason = targetShow
            and ("Show: " .. targetName)
            or ("Biome: " .. targetName)

        updateStatus("TARGET FOUND  •  " .. reason, UI_COLORS.green, UI_COLORS.green)
        frameStroke.Color = UI_COLORS.green
        topAccentLine.BackgroundColor3 = UI_COLORS.green

        if alertedTarget ~= reason then
            alertedTarget = reason
            playAlertSound()
            enqueueSessionSync()

            if normalizeBaseWebhookUrl(cfg.webhook) ~= "" then
                task.spawn(function()
                    if scriptAlive and isCurrentInstance() then
                        sendDiscordWebhook(
                            targetShow and "Target Ado Show Active" or "Target Biome Found",
                            ("**%s** is active in the current server."):format(targetName),
                            4776074,
                            true
                        )
                    end
                end)
            end
        end
    elseif (not activeBiomeForCheck and not showOn) and (os.clock() - joinedAt < HUD_FAILSAFE_TIMEOUT) then
        local waited = math.floor(os.clock() - joinedAt)
        updateStatus(("Waiting for biome HUD before hopping (%ds)..."):format(waited), UI_COLORS.amber, UI_COLORS.amber)
    else
        frameStroke.Color = UI_COLORS.borderActive
        topAccentLine.BackgroundColor3 = UI_COLORS.accent

        local baseAnchor = biomeDetectedAt or joinedAt
        local checkDeadline = math.max(baseAnchor + math.max(GRACE, cfg.hopDelay), nextHopAt)
        local waitLeft = math.max(0, math.ceil(checkDeadline - os.clock()))

        if waitLeft > 0 then
            local bLabel = showOn
                and ("Show: " .. (activeShowStr and (DISPLAY_SHOW[currentShowNormalized] or activeShowStr) or "Show"))
                or (activeBiomeForCheck and (DISPLAY_BIOME[activeBiomeForCheck] or activeBiomeForCheck) or "HUD Timeout")
            local statusColor = (os.clock() - baseAnchor < GRACE) and UI_COLORS.amber or UI_COLORS.muted
            updateStatus(("%s  •  hopping in %ds"):format(bLabel, waitLeft), statusColor, UI_COLORS.border)
        else
            task.spawn(function()
                if scriptAlive and isCurrentInstance() then
                    triggerHop(false)
                end
            end)
        end
    end

    if not minimized and body.Visible and (uiStateChanged or (os.clock() - lastLiveUiRefresh >= 1.5)) then
        local focusedBox = UIS:GetFocusedTextBox()
        if not focusedBox or not focusedBox:IsDescendantOf(list) then
            lastLiveUiRefresh = os.clock()
            renderListView()
        end
    end
end
