--[[
    BIOME HOP • SOL'S RNG x ADO (FAST + MARI/JESTER UI TELEPORTER + MONEY + SHOW BIOME LOCK)
    Save as biomehop.lua in your executor's workspace folder (or host on GitHub).
]]

-- =========================================================
-- SERVICES & CONSTANTS
-- =========================================================

local Svc = {
    Players = game:GetService("Players"),
    RS = game:GetService("ReplicatedStorage"),
    TS = game:GetService("TeleportService"),
    HS = game:GetService("HttpService"),
    UIS = game:GetService("UserInputService"),
    TweenService = game:GetService("TweenService"),
    CoreGui = game:GetService("CoreGui"),
    SoundService = game:GetService("SoundService"),
    StarterGui = game:GetService("StarterGui"),
    LogService = game:GetService("LogService"),
}

local Const = {
    FOLDER = "Sols_Webhook",
    WEBHOOK_FILE = "Sols_Webhook/webhook.json",
    CONFIG_FILE = "Sols_Webhook/config.json",
    SESSION_FILE = "Sols_Webhook/session.json",
    BG_FILE = "Sols_Webhook/carbon_bg.png",
    BG_URL = "https://github.com/MizunoSync/WASOR/blob/main/WASOR_Assets/carbon_bg.png?raw=true",

    -- Configure seu link RAW do GitHub aqui quando subir o arquivo:
    -- Exemplo: "https://raw.githubusercontent.com/SEU_USUARIO/SEU_REPO/main/biomehop.lua"
    GITHUB_RAW_URL = "",
    AUTOEXEC_ENABLED = true,

    MAX_SAFE_INT = 9007199254740991, -- 2^53 - 1 (evita integer limit / overflow)

    WIN_W = 428,
    WIN_H = 524,
    TOP_H = 46,
    FULL_SIZE = UDim2.fromOffset(428, 524),
    MINI_SIZE = UDim2.fromOffset(428, 46),

    GRACE = 3,
    HUD_FAILSAFE_TIMEOUT = 25,

    BIOMES = {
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
        "THE RADIANT FOREST",
    },

    USELESS_BIOMES = {
        "NORMAL",
    },

    IGNORED_NAMES = {
        "LIMBO",
        "EDEN",
        "BLAZING SUN",
        "AURORA",
        "GRAVEYARD",
        "PUMPKIN MOON",
        "BLOOD RAIN",
        "BLOODRAIN",
        "STARLIGHT",
    },

    SHOWS = {
        "Usseewa", "Show", "Odo", "Vivarium", "Monstruo",
    },

    KNOWN_SHOPS = {
        { key = "MARI",   label = "Mari" },
        { key = "JESTER", label = "Jester" },
        { key = "JACK",   label = "Jack" },
    },

    SHOP_ITEMS = {
        { shop = "JESTER", id = "RANDOM_POTION_PACK", name = "Potion Pack",        price = 25000 },
        { shop = "JESTER", id = "VOID_COIN",          name = "Void Coin",          price = 50000 },
        { shop = "JESTER", id = "OBLIVION_POTION",    name = "Oblivion Potion",    price = 150000 },
        { shop = "JESTER", id = "STRANGE_CONTROLLER", name = "Strange Controller", price = 250000 },
        { shop = "MARI",   id = "LUCKY_POTION",       name = "Lucky Potion",       price = 10000 },
        { shop = "MARI",   id = "SPEED_POTION",       name = "Speed Potion",       price = 15000 },
        { shop = "MARI",   id = "FORTUNE_SPENDER",    name = "Fortune Spender",    price = 75000 },
        { shop = "MARI",   id = "GEAR_BASIN",         name = "Gear Basin",         price = 120000 },
    },

    DELAY_OPTIONS = { 4, 6, 8, 12, 15, 25 },

    UI_COLORS = {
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
        amber            = Color3.fromRGB(240, 186, 82),
    },
}

local lp = Svc.Players.LocalPlayer

-- =========================================================
-- SHARED RUNTIME STATE & CONFIG
-- =========================================================

local State = {
    globalEnv = (type(getgenv) == "function" and getgenv()) or _G,
    runToken = tostring(os.clock()) .. "_" .. tostring(math.random(100000, 999999)),
    queueArmedAt = 0,
    scriptAlive = true,
    connections = {},
    activeTweens = {},

    currentBiome = nil :: string?,
    currentShow = nil :: string?,
    showEndsAt = nil :: number?,
    currentShops = {},
    lastMoney = 0,
    lastMoneySource = "loading",
    shopBusy = false,
    handledMerchantServers = {},
    lastError = "",
    hopping = false,
    hopStartedAt = 0,
    lastTargetJobId = nil :: string?,
    serverPool = {},
    minimized = false,
    activeTab = "BIOMES",
    searchText = "",
    joinedAt = os.clock(),
    biomeDetectedAt = nil :: number?,
    nextHopAt = 0,
    alertedTarget = nil :: string?,
    sessionSyncInFlight = false,
    sessionDirty = false,

    serverRecordedBiomes = {},
    serverRecordedShops = {},
    serverRecordedShows = {},

    lastSkipAt = 0,
    activeSizeTween = nil :: Tween?,
    dragging = false,
    dragStart = Vector3.zero,
    startPosition = UDim2.fromOffset(28, 84),

    IGNORED = {},
    KNOWN = {},
    DISPLAY_BIOME = {},
    DISPLAY_SHOW = {},
    EXEC_INFO = nil :: any,
}

State.globalEnv.BIOMEHOP_RUN_TOKEN = State.runToken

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
    webhookPing = false,
}

local session: any = nil

local Utils = {}
local Storage = {}
local Net = {}
local Engine = {}
local UI = {}

-- =========================================================
-- HELPERS & FILE PERSISTENCE
-- =========================================================

function Utils.isCurrentInstance(): boolean
    return State.globalEnv.BIOMEHOP_RUN_TOKEN == State.runToken
end

function Utils.isFiniteNumber(n: any): boolean
    return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

function Utils.clampSafeInt(n: number, minVal: number?, maxVal: number?): number
    if not Utils.isFiniteNumber(n) then
        return minVal or 0
    end
    local lo = minVal or -Const.MAX_SAFE_INT
    local hi = maxVal or Const.MAX_SAFE_INT
    local clamped = math.clamp(n, lo, hi)
    if clamped >= 0 then
        return math.floor(clamped)
    end
    return math.ceil(clamped)
end

function Utils.toSafeNumber(v: any, fallback: number?): number?
    local num = tonumber(v)
    if type(num) == "number" and Utils.isFiniteNumber(num) then
        return math.clamp(num, -Const.MAX_SAFE_INT, Const.MAX_SAFE_INT)
    end
    return fallback
end

function Utils.ensureFolder(path: string?)
    local target = path or Const.FOLDER
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" then
            if not isfolder(target) then
                makefolder(target)
            end
        end
    end)
end

function Utils.cleanText(s: any): string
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

function Utils.safeGetText(obj: Instance?): string
    if not obj then
        return ""
    end
    local ok, res = pcall(function()
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            return Utils.cleanText(obj.Text)
        end
        return ""
    end)
    return (ok and type(res) == "string") and res or ""
end

function Utils.norm(s: any): string
    local ok, res = pcall(function()
        local str = Utils.cleanText(s):upper():gsub("[^A-Z0-9]", "")
        str = str:gsub("^THE", "")
        return str
    end)
    return (ok and type(res) == "string") and res or ""
end

function Utils.formatDuration(seconds: any): string
    local raw = Utils.toSafeNumber(seconds, 0) or 0
    local sec = Utils.clampSafeInt(raw, 0, Const.MAX_SAFE_INT)
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then
        return ("%dh %02dm %02ds"):format(h, m, s)
    end
    return ("%dm %02ds"):format(m, s)
end

function Utils.formatMoney(n: any): string
    local raw = Utils.toSafeNumber(n, 0) or 0
    local ok, formatted = pcall(function()
        local num = Utils.clampSafeInt(raw, -Const.MAX_SAFE_INT, Const.MAX_SAFE_INT)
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

function Utils.parseFormattedNumber(raw: any): number?
    if type(raw) == "number" then
        if not Utils.isFiniteNumber(raw) then
            return nil
        end
        return Utils.clampSafeInt(raw, 0, Const.MAX_SAFE_INT)
    end
    if type(raw) ~= "string" then
        return nil
    end

    local ok, parsed = pcall(function()
        local s = Utils.cleanText(raw):upper()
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
        if type(num) ~= "number" or not Utils.isFiniteNumber(num) then
            return nil
        end

        local total = num * mult
        if not Utils.isFiniteNumber(total) or total < 0 then
            return nil
        end

        return Utils.clampSafeInt(total, 0, Const.MAX_SAFE_INT)
    end)

    return (ok and type(parsed) == "number") and parsed or nil
end

function Utils.getHttpRequestFn()
    return request
        or http_request
        or (syn and syn.request)
        or (fluxus and fluxus.request)
        or (http and http.request)
end

function Utils.httpGetRaw(url: string)
    local body: string? = nil
    local statusCode = 200

    local req = Utils.getHttpRequestFn()
    if type(req) == "function" then
        local ok, res = pcall(req, {
            Url = url,
            Method = "GET",
        })
        if ok and type(res) == "table" then
            statusCode = Utils.toSafeNumber(res.StatusCode, 200) or 200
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

function Utils.httpGetJson(url: string)
    local body, statusCode = Utils.httpGetRaw(url)

    if statusCode == 429 then
        return nil, 429
    end

    if type(body) ~= "string" or body == "" then
        return nil, statusCode
    end

    local ok, decoded = pcall(function()
        return Svc.HS:JSONDecode(body)
    end)

    if not ok or type(decoded) ~= "table" then
        return nil, statusCode
    end

    if type(decoded.errors) == "table" and #decoded.errors > 0 then
        local errCode = Utils.toSafeNumber(decoded.errors[1].code, 429) or 429
        return nil, errCode
    end

    return decoded, 200
end

function Utils.normalizeBaseWebhookUrl(rawUrl: any): string
    local url = Utils.cleanText(rawUrl)
    if url == "" or not url:match("^https?://") then
        return ""
    end
    url = url:gsub("%?.*$", ""):gsub("/+$", "")
    return url
end

function Utils.buildReloadPayload(): string
    local cleanGitUrl = Utils.cleanText(Const.GITHUB_RAW_URL)
    local lines = {
        "repeat task.wait(0.5) until game:IsLoaded() and game:GetService('Players').LocalPlayer",
        "task.wait(1.2)",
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

function Utils.armQueueOnTeleport(force: boolean?)
    if not Utils.isCurrentInstance() then
        return
    end
    if not force and (os.clock() - State.queueArmedAt < 1.5) then
        return
    end
    State.queueArmedAt = os.clock()

    local qot = queue_on_teleport
        or (syn and syn.queue_on_teleport)
        or (fluxus and fluxus.queue_on_teleport)
        or (queueonteleport)

    if type(qot) == "function" then
        pcall(qot, Utils.buildReloadPayload())
    end
end

function Utils.syncAutoexecFile()
    if not Const.AUTOEXEC_ENABLED or type(writefile) ~= "function" then
        return
    end
    pcall(function()
        Utils.ensureFolder("autoexec")
        local cleanGitUrl = Utils.cleanText(Const.GITHUB_RAW_URL)
        if cleanGitUrl:match("^https?://") then
            writefile("autoexec/biomehop.lua", Utils.buildReloadPayload())
        elseif type(isfile) == "function" and type(readfile) == "function" and isfile("biomehop.lua") then
            local src = readfile("biomehop.lua")
            if type(src) == "string" and #src > 50 then
                writefile("autoexec/biomehop.lua", src)
            end
        end
    end)
end

function Utils.sendCoreGuiNotification(title: string, text: string, duration: number?)
    local dur = Utils.toSafeNumber(duration, 8) or 8
    task.spawn(function()
        for _ = 1, 12 do
            local ok = pcall(function()
                Svc.StarterGui:SetCore("SendNotification", {
                    Title = Utils.cleanText(title),
                    Text = Utils.cleanText(text),
                    Duration = dur,
                })
            end)
            if ok then
                break
            end
            task.wait(0.5)
        end
    end)
end

function Utils.detectExecutorEnvironment()
    local execName = "Unknown Executor"
    local execVersion = ""

    local idExec = identifyexecutor or getexecutorname
    if type(idExec) == "function" then
        local ok, name, ver = pcall(idExec)
        if ok and type(name) == "string" and Utils.cleanText(name) ~= "" then
            execName = Utils.cleanText(name)
            if type(ver) == "string" and Utils.cleanText(ver) ~= "" then
                execVersion = Utils.cleanText(ver)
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
            level = Utils.toSafeNumber(res, nil)
        end
    end

    if not level and type(printidentity) == "function" then
        local captured: number? = nil
        local msgConn = Svc.LogService.MessageOut:Connect(function(message)
            local numStr = tostring(message):match("identity is%s*(%d+)")
            if numStr then
                captured = Utils.toSafeNumber(numStr, nil)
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
        isOptimal = isOptimal,
    }
end

function Utils.trackConn(conn: RBXScriptConnection?): RBXScriptConnection?
    if conn then
        State.connections[#State.connections + 1] = conn
    end
    return conn
end

function Utils.trackTween(tw: Tween?): Tween?
    if tw then
        State.activeTweens[tw] = true
        tw.Completed:Connect(function()
            State.activeTweens[tw] = nil
        end)
    end
    return tw
end

function Utils.playAlertSound()
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxassetid://4590662766"
        s.Volume = 1
        s.Parent = Svc.SoundService
        s:Play()
        task.delay(4, function()
            pcall(function()
                s:Destroy()
            end)
        end)
    end)
end

-- =========================================================
-- STORAGE & INITIALIZATION
-- =========================================================

function Storage.countSelectedTargets(): number
    local total = 0
    for k, enabled in pairs(cfg.sel) do
        if enabled == true and (k:sub(1, 2) == "B:" or k:sub(1, 2) == "S:") then
            total += 1
        end
    end
    return total
end

function Storage.createFreshSession()
    return {
        startedAt = os.time(),
        hops = 0,
        messageId = "",
        webhookUrl = cfg.webhook,
        lastJobId = "",
        biomeStats = {},
        shopStats = {},
        showStats = {},
        boughtItems = {},
    }
end

function Storage.saveSession()
    Utils.ensureFolder(Const.FOLDER)
    pcall(function()
        if type(writefile) == "function" then
            writefile(Const.SESSION_FILE, Svc.HS:JSONEncode(session))
        end
    end)
end

function Storage.resetSessionStats()
    session = Storage.createFreshSession()
    Storage.saveSession()
end

function Storage.saveWebhookFile()
    Utils.ensureFolder(Const.FOLDER)
    pcall(function()
        if type(writefile) == "function" then
            local payload = {
                webhook = cfg.webhook,
                pingEveryone = cfg.webhookPing,
                updatedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            }
            writefile(Const.WEBHOOK_FILE, Svc.HS:JSONEncode(payload))
        end
    end)
end

function Storage.save()
    Utils.ensureFolder(Const.FOLDER)
    Storage.saveWebhookFile()
    Storage.saveSession()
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
                hopDelay = cfg.hopDelay,
            }
            writefile(Const.CONFIG_FILE, Svc.HS:JSONEncode(mainData))
        end
    end)
end

function Storage.init()
    Utils.ensureFolder(Const.FOLDER)
    Utils.armQueueOnTeleport(true)
    Utils.syncAutoexecFile()

    State.EXEC_INFO = Utils.detectExecutorEnvironment()
    if not State.EXEC_INFO.isOptimal then
        local lvlNum = State.EXEC_INFO.level
        local lvlText = lvlNum and ("Level " .. tostring(lvlNum)) or "Unknown Level"
        Utils.sendCoreGuiNotification(
            ("Executor Warning • %s"):format(lvlText),
            ("%s (%s) may not handle many consecutive server hops without crashing."):format(State.EXEC_INFO.display, lvlText),
            9
        )
    end

    for _, name in ipairs(Const.IGNORED_NAMES) do
        State.IGNORED[Utils.norm(name)] = true
    end

    for _, name in ipairs(Const.BIOMES) do
        local key = Utils.norm(name)
        State.KNOWN[key] = true
        State.DISPLAY_BIOME[key] = name
    end

    for _, name in ipairs(Const.USELESS_BIOMES) do
        local key = Utils.norm(name)
        State.KNOWN[key] = true
        State.DISPLAY_BIOME[key] = name
    end

    for _, name in ipairs(Const.SHOWS) do
        State.DISPLAY_SHOW[Utils.norm(name)] = name
    end

    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile(Const.CONFIG_FILE) then
            local saved = Svc.HS:JSONDecode(readfile(Const.CONFIG_FILE))
            if type(saved) == "table" then
                for k, v in pairs(saved) do
                    cfg[k] = v
                end
            end
        end
    end)

    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile(Const.WEBHOOK_FILE) then
            local whData = Svc.HS:JSONDecode(readfile(Const.WEBHOOK_FILE))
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
    local minMoneyNum = Utils.toSafeNumber(cfg.shopMinMoney, 0) or 0
    cfg.shopMinMoney = Utils.clampSafeInt(minMoneyNum, 0, Const.MAX_SAFE_INT)
    cfg.autoShopTp = (cfg.autoShopTp == true)
    cfg.autoSkip = (cfg.autoSkip ~= false)
    cfg.visited = type(cfg.visited) == "table" and cfg.visited or {}
    cfg.running = (cfg.running == true)
    local delayNum = Utils.toSafeNumber(cfg.hopDelay, 6) or 6
    cfg.hopDelay = math.clamp(delayNum, 3, 60)
    cfg.webhook = type(cfg.webhook) == "string" and Utils.cleanText(cfg.webhook) or ""
    cfg.webhookPing = (cfg.webhookPing == true)

    for k in pairs(cfg.sel) do
        local biomeKey = k:match("^B:(.+)$")
        if k:match("^ACTION:") or k == "B:" or k == "S:" or (biomeKey and State.IGNORED[biomeKey]) then
            cfg.sel[k] = nil
        end
    end

    if Storage.countSelectedTargets() == 0 then
        cfg.running = false
    end

    session = Storage.createFreshSession()

    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile(Const.SESSION_FILE) then
            local decoded = Svc.HS:JSONDecode(readfile(Const.SESSION_FILE))
            if type(decoded) == "table" and type(decoded.startedAt) == "number" and Utils.isFiniteNumber(decoded.startedAt) then
                if (os.time() - decoded.startedAt) < 43200 then
                    session.startedAt = decoded.startedAt
                    session.hops = Utils.clampSafeInt(Utils.toSafeNumber(decoded.hops, 0) or 0, 0, Const.MAX_SAFE_INT)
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

    pcall(function()
        if type(isfile) == "function" and not isfile(Const.WEBHOOK_FILE) then
            Storage.saveWebhookFile()
        end
    end)
end

-- =========================================================
-- WEBHOOK & SESSION SYNC
-- =========================================================

function Net.buildSessionEmbedPayload()
    local elapsed = math.max(0, os.time() - session.startedAt)
    local showActive = Engine.isShowActive()
    local biomeLabel = showActive
        and "Locked (Ado Show Active)"
        or (State.currentBiome and (State.DISPLAY_BIOME[State.currentBiome] or State.currentBiome) or "Detecting HUD...")
    local showNameStr = State.currentShow or ""
    local showLabel = showActive and (State.DISPLAY_SHOW[Utils.norm(showNameStr)] or showNameStr) or "None"

    local activeShopNames = {}
    for _, shopDef in ipairs(Const.KNOWN_SHOPS) do
        if State.currentShops[shopDef.key] then
            activeShopNames[#activeShopNames + 1] = shopDef.label
        end
    end
    local shopCurrentLabel = #activeShopNames > 0 and table.concat(activeShopNames, ", ") or "None"

    local biomeKeys = {}
    for k in pairs(session.biomeStats) do
        biomeKeys[#biomeKeys + 1] = k
    end
    table.sort(biomeKeys, function(a, b)
        local ca = Utils.toSafeNumber(session.biomeStats[a] and session.biomeStats[a].count, 0) or 0
        local cb = Utils.toSafeNumber(session.biomeStats[b] and session.biomeStats[b].count, 0) or 0
        if ca ~= cb then
            return ca > cb
        end
        return a < b
    end)

    local biomeLines = {}
    for _, k in ipairs(biomeKeys) do
        local st = session.biomeStats[k]
        local name = State.DISPLAY_BIOME[k] or k
        local firstTime = Utils.formatDuration(st.firstElapsed or 0)
        local firstHops = Utils.clampSafeInt(Utils.toSafeNumber(st.firstHops, 0) or 0, 0, Const.MAX_SAFE_INT)
        local countVal = Utils.clampSafeInt(Utils.toSafeNumber(st.count, 1) or 1, 0, Const.MAX_SAFE_INT)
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
        local firstTime = Utils.formatDuration(st.firstElapsed or 0)
        local firstHops = Utils.clampSafeInt(Utils.toSafeNumber(st.firstHops, 0) or 0, 0, Const.MAX_SAFE_INT)
        local lastTime = Utils.formatDuration(st.lastElapsed or st.firstElapsed or 0)
        local lastHops = Utils.clampSafeInt(Utils.toSafeNumber(st.lastHops, firstHops) or firstHops, 0, Const.MAX_SAFE_INT)
        local countVal = Utils.clampSafeInt(Utils.toSafeNumber(st.count, 1) or 1, 0, Const.MAX_SAFE_INT)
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
        local firstTime = Utils.formatDuration(st.firstElapsed or 0)
        local firstHops = Utils.clampSafeInt(Utils.toSafeNumber(st.firstHops, 0) or 0, 0, Const.MAX_SAFE_INT)
        local countVal = Utils.clampSafeInt(Utils.toSafeNumber(st.count, 1) or 1, 0, Const.MAX_SAFE_INT)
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
                tostring(b.name or "?"), tostring(b.shop or "?"), Utils.formatMoney(b.price or 0)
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
                    { name = "Session Time", value = ("`%s`"):format(Utils.formatDuration(elapsed)), inline = true },
                    { name = "Server Hops", value = ("`%d`"):format(Utils.clampSafeInt(session.hops, 0, Const.MAX_SAFE_INT)), inline = true },
                    { name = "Current Biome", value = ("**%s**"):format(biomeLabel), inline = true },
                    { name = "Active Show", value = showLabel, inline = true },
                    { name = "Active Shops", value = shopCurrentLabel, inline = true },
                    { name = "Balance / Limit", value = ("`%s` / `%s`"):format(Utils.formatMoney(Engine.getPlayerMoney()), Utils.formatMoney(cfg.shopMinMoney)), inline = true },
                    { name = "Biome Counts & Time to First", value = biomeText, inline = false },
                    { name = "Shops Found & Time/Hops Taken", value = shopText, inline = false },
                    { name = "Ado Shows Seen", value = showText, inline = false },
                    { name = "Shop Purchases", value = boughtText, inline = false },
                },
                footer = { text = "Live Session Message • Auto-updates across hops" },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            },
        },
    }
end

function Net.syncSessionWebhook(forceNow: boolean?)
    local baseUrl = Utils.normalizeBaseWebhookUrl(cfg.webhook)
    if baseUrl == "" then
        return false, "No valid webhook URL"
    end

    local req = Utils.getHttpRequestFn()
    if type(req) ~= "function" then
        return false, "Executor missing HTTP request"
    end

    if State.sessionSyncInFlight and not forceNow then
        State.sessionDirty = true
        return true, "Queued"
    end

    State.sessionSyncInFlight = true
    State.sessionDirty = false

    if session.webhookUrl ~= baseUrl then
        session.webhookUrl = baseUrl
        session.messageId = ""
        Storage.saveSession()
    end

    local bodyJson = Svc.HS:JSONEncode(Net.buildSessionEmbedPayload())
    local success = false
    local info = "Unknown"

    if session.messageId ~= "" then
        local patchUrl = baseUrl .. "/messages/" .. session.messageId
        local ok, res = pcall(req, {
            Url = patchUrl,
            Method = "PATCH",
            Headers = {
                ["Content-Type"] = "application/json",
            },
            Body = bodyJson,
        })

        if ok and type(res) == "table" then
            local code = Utils.toSafeNumber(res.StatusCode, 0) or 0
            if code >= 200 and code < 300 then
                success = true
                info = "Updated"
            elseif code == 404 then
                session.messageId = ""
                Storage.saveSession()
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
                ["Content-Type"] = "application/json",
            },
            Body = bodyJson,
        })

        if ok and type(res) == "table" then
            local code = Utils.toSafeNumber(res.StatusCode, 0) or 0
            if code >= 200 and code < 300 and type(res.Body) == "string" then
                local decOk, msgObj = pcall(function()
                    return Svc.HS:JSONDecode(res.Body)
                end)
                if decOk and type(msgObj) == "table" and type(msgObj.id) == "string" then
                    session.messageId = msgObj.id
                    session.webhookUrl = baseUrl
                    Storage.saveSession()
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

    State.sessionSyncInFlight = false

    if State.sessionDirty and State.scriptAlive and Utils.isCurrentInstance() then
        task.spawn(function()
            task.wait(0.75)
            if State.scriptAlive and Utils.isCurrentInstance() then
                Net.syncSessionWebhook(false)
            end
        end)
    end

    return success, info
end

function Net.enqueueSessionSync()
    if not State.scriptAlive or not Utils.isCurrentInstance() or Utils.normalizeBaseWebhookUrl(cfg.webhook) == "" then
        return
    end
    task.spawn(function()
        if State.scriptAlive and Utils.isCurrentInstance() then
            Net.syncSessionWebhook(false)
        end
    end)
end

function Net.sendDiscordWebhook(title: string, description: string, colorInt: number?, includePing: boolean?)
    local baseUrl = Utils.normalizeBaseWebhookUrl(cfg.webhook)
    if baseUrl == "" then
        return false, "No valid webhook URL"
    end

    local req = Utils.getHttpRequestFn()
    if type(req) ~= "function" then
        return false, "Executor missing HTTP request"
    end

    local showActive = Engine.isShowActive()
    local biomeLabel = showActive
        and "Locked (Ado Show Active)"
        or (State.currentBiome and (State.DISPLAY_BIOME[State.currentBiome] or State.currentBiome) or "Unknown")
    local showNameStr = State.currentShow or ""
    local showLabel = showActive and (State.DISPLAY_SHOW[Utils.norm(showNameStr)] or showNameStr) or "None"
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
                    { name = "Money", value = ("`%s`"):format(Utils.formatMoney(Engine.getPlayerMoney())), inline = true },
                    { name = "Time / Hops", value = ("`%s` • `%d` hops"):format(Utils.formatDuration(elapsed), Utils.clampSafeInt(session.hops, 0, Const.MAX_SAFE_INT)), inline = true },
                    { name = "Job ID", value = ("`%s`"):format(game.JobId), inline = false },
                    {
                        name = "Join Script",
                        value = ("```lua\ngame:GetService(\"TeleportService\"):TeleportToPlaceInstance(%d, \"%s\", game.Players.LocalPlayer)\n```"):format(game.PlaceId, game.JobId),
                        inline = false,
                    },
                },
                footer = { text = "Sol's RNG • Biome Hop" },
                timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            },
        },
    }

    local ok, res = pcall(req, {
        Url = baseUrl,
        Method = "POST",
        Headers = {
            ["Content-Type"] = "application/json",
        },
        Body = Svc.HS:JSONEncode(payload),
    })

    if not ok or type(res) ~= "table" then
        return false, "Request error"
    end

    local code = Utils.toSafeNumber(res.StatusCode, 0) or 0
    if code >= 200 and code < 300 then
        return true, tostring(code)
    end

    return false, ("HTTP %d"):format(code)
end

-- =========================================================
-- BIOME, SHOP, TELEPORTER & HOP ENGINE
-- =========================================================

function Engine.isShowActive(): boolean
    local ok, active = pcall(function()
        local now = workspace:GetServerTimeNow()
        return type(State.currentShow) == "string"
            and State.currentShow ~= ""
            and type(State.showEndsAt) == "number"
            and Utils.isFiniteNumber(now)
            and now < State.showEndsAt
    end)
    return ok and active == true
end

function Engine.lockBiomeDuringShow()
    if Engine.isShowActive() then
        State.currentBiome = nil
        State.biomeDetectedAt = nil
    end
end

function Engine.getPlayerMoney(): number
    if not Utils.isFiniteNumber(State.lastMoney) then
        State.lastMoney = 0
    end

    if not lp or not game:IsLoaded() then
        return State.lastMoney
    end

    local ok, foundValue, foundSource = pcall(function()
        local attrs = lp:GetAttributes()
        if type(attrs) == "table" then
            for k, v in pairs(attrs) do
                if type(k) == "string" and Utils.isFiniteNumber(v) and v >= 0 then
                    local kl = k:lower()
                    if kl:find("coin") or kl:find("cash") or kl:find("money") or kl:find("point") then
                        return Utils.clampSafeInt(v, 0, Const.MAX_SAFE_INT), "attr:" .. k
                    end
                end
            end
        end

        local ls = lp:FindFirstChild("leaderstats")
        if ls then
            for _, child in ipairs(ls:GetChildren()) do
                if child:IsA("IntValue") or child:IsA("NumberValue") then
                    local val = Utils.toSafeNumber(child.Value, nil)
                    if val and val >= 0 then
                        local nl = child.Name:lower()
                        if nl:find("coin") or nl:find("cash") or nl:find("money") or nl:find("point") then
                            return Utils.clampSafeInt(val, 0, Const.MAX_SAFE_INT), "leaderstats:" .. child.Name
                        end
                    end
                end
            end
        end

        local pg = lp:FindFirstChildOfClass("PlayerGui")
        if pg then
            for _, obj in ipairs(pg:GetDescendants()) do
                if obj:IsA("TextLabel") and obj.Visible then
                    local txt = Utils.safeGetText(obj)
                    if txt ~= "" and #txt <= 22 then
                        local parentName = (obj.Parent and obj.Parent.Name) or ""
                        local nl = (obj.Name .. " " .. parentName):lower()
                        if nl:find("coin") or nl:find("money") or nl:find("cash") or txt:match("^%$[%d,]+$") then
                            if txt:find(",", 1, true) or nl:find("coin") or nl:find("money") or nl:find("cash") then
                                local parsed = Utils.parseFormattedNumber(txt)
                                if parsed and Utils.isFiniteNumber(parsed) and parsed >= 0 then
                                    return Utils.clampSafeInt(parsed, 0, Const.MAX_SAFE_INT), "ui:" .. obj.Name
                                end
                            end
                        end
                    end
                end
            end
        end

        return nil, nil
    end)

    if ok and Utils.isFiniteNumber(foundValue) and type(foundSource) == "string" then
        State.lastMoney = Utils.clampSafeInt(foundValue, 0, Const.MAX_SAFE_INT)
        State.lastMoneySource = foundSource
    end

    return State.lastMoney
end

function Engine.extractBiome(text: string, allowAnyBracket: boolean): string?
    if Engine.isShowActive() then
        return nil
    end

    local cleaned = Utils.cleanText(text)
    if cleaned == "" or #cleaned > 64 then
        return nil
    end

    local bracketed = cleaned:match("^%[(.-)%]$")
    if bracketed then
        local key = Utils.norm(bracketed)
        if key == "" or State.IGNORED[key] then
            return nil
        end
        if State.KNOWN[key] or allowAnyBracket then
            if not State.DISPLAY_BIOME[key] then
                State.DISPLAY_BIOME[key] = Utils.cleanText(bracketed):upper()
            end
            return key
        end
    end

    local directKey = Utils.norm(cleaned)
    if directKey ~= "" and not State.IGNORED[directKey] and State.KNOWN[directKey] then
        return directKey
    end

    local upperText = cleaned:upper()
    for _, name in ipairs(Const.BIOMES) do
        local key = Utils.norm(name)
        if key ~= "" and not State.IGNORED[key] then
            if upperText == name or upperText:match("%f[%a]" .. name:gsub("%s+", "%%s+") .. "%f[^%a]") then
                return key
            end
        end
    end

    for _, name in ipairs(Const.USELESS_BIOMES) do
        local key = Utils.norm(name)
        if key ~= "" and not State.IGNORED[key] then
            if upperText == name or upperText:match("%f[%a]" .. name:gsub("%s+", "%%s+") .. "%f[^%a]") then
                return key
            end
        end
    end

    return nil
end

function Engine.getBiome(): string?
    if Engine.isShowActive() then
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
            local raw = Utils.safeGetText(obj)
            if raw ~= "" and #raw <= 64 then
                local parentName = (obj.Parent and obj.Parent.Name) or ""
                local isBiomeNamed = obj.Name:lower():find("biome", 1, true) ~= nil
                    or parentName:lower():find("biome", 1, true) ~= nil

                if isBiomeNamed then
                    local key = Engine.extractBiome(raw, true)
                    if key then
                        namedMatch = key
                        if obj.Visible then
                            return key
                        end
                    end
                elseif not exactMatch then
                    local key = Engine.extractBiome(raw, false)
                    if key then
                        exactMatch = key
                    end
                end
            end
        end
    end

    return namedMatch or exactMatch
end

function Engine.scanActiveShops()
    local detected = {}

    for _, child in ipairs(workspace:GetChildren()) do
        local upperName = child.Name:upper()
        for _, shopDef in ipairs(Const.KNOWN_SHOPS) do
            if upperName == shopDef.key or upperName:find(shopDef.key, 1, true) then
                detected[shopDef.key] = true
            end
        end
    end

    local playerGui = lp and lp:FindFirstChildOfClass("PlayerGui")
    if playerGui then
        for _, obj in ipairs(playerGui:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Visible then
                local t = Utils.safeGetText(obj):upper()
                if t ~= "" and #t <= 64 then
                    for _, shopDef in ipairs(Const.KNOWN_SHOPS) do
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

function Engine.recordBiomeInSession(biomeKey: string): boolean
    if Engine.isShowActive() or not biomeKey or State.serverRecordedBiomes[biomeKey] then
        return false
    end
    State.serverRecordedBiomes[biomeKey] = true

    local elapsed = math.max(0, os.time() - session.startedAt)
    local entry = session.biomeStats[biomeKey]
    if type(entry) ~= "table" then
        session.biomeStats[biomeKey] = {
            count = 1,
            firstElapsed = elapsed,
            firstHops = session.hops,
            lastElapsed = elapsed,
            lastHops = session.hops,
        }
    else
        entry.count = Utils.clampSafeInt((Utils.toSafeNumber(entry.count, 0) or 0) + 1, 0, Const.MAX_SAFE_INT)
        entry.lastElapsed = elapsed
        entry.lastHops = session.hops
    end

    Storage.saveSession()
    return true
end

function Engine.recordShopInSession(shopKey: string, shopLabel: string): boolean
    if not shopKey or State.serverRecordedShops[shopKey] then
        return false
    end
    State.serverRecordedShops[shopKey] = true

    local elapsed = math.max(0, os.time() - session.startedAt)
    local entry = session.shopStats[shopKey]
    if type(entry) ~= "table" then
        session.shopStats[shopKey] = {
            label = shopLabel,
            count = 1,
            firstElapsed = elapsed,
            firstHops = session.hops,
            lastElapsed = elapsed,
            lastHops = session.hops,
        }
    else
        entry.label = shopLabel
        entry.count = Utils.clampSafeInt((Utils.toSafeNumber(entry.count, 0) or 0) + 1, 0, Const.MAX_SAFE_INT)
        entry.lastElapsed = elapsed
        entry.lastHops = session.hops
    end

    Storage.saveSession()
    return true
end

function Engine.recordShowInSession(showName: string): boolean
    local showKey = Utils.norm(showName)
    if showKey == "" or State.serverRecordedShows[showKey] then
        return false
    end
    State.serverRecordedShows[showKey] = true

    local label = State.DISPLAY_SHOW[showKey] or showName
    local elapsed = math.max(0, os.time() - session.startedAt)
    local entry = session.showStats[showKey]
    if type(entry) ~= "table" then
        session.showStats[showKey] = {
            label = label,
            count = 1,
            firstElapsed = elapsed,
            firstHops = session.hops,
            lastElapsed = elapsed,
            lastHops = session.hops,
        }
    else
        entry.label = label
        entry.count = Utils.clampSafeInt((Utils.toSafeNumber(entry.count, 0) or 0) + 1, 0, Const.MAX_SAFE_INT)
        entry.lastElapsed = elapsed
        entry.lastHops = session.hops
    end

    Storage.saveSession()
    return true
end

function Engine.canAffordWithLimit(price: number)
    local cost = Utils.clampSafeInt(Utils.toSafeNumber(price, 0) or 0, 0, Const.MAX_SAFE_INT)
    local cur = Engine.getPlayerMoney()
    local after = cur - cost
    local floorVal = Utils.clampSafeInt(Utils.toSafeNumber(cfg.shopMinMoney, 0) or 0, 0, Const.MAX_SAFE_INT)
    return (cur >= cost and after >= floorVal), cur, after, floorVal
end

function Engine.clickGuiButton(btn: GuiObject?): boolean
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

function Engine.hasChildTextMatch(root: Instance?, needleUpper: string): boolean
    if not root then
        return false
    end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local t = Utils.safeGetText(d):upper()
            if t == needleUpper or t:find(needleUpper, 1, true) then
                return true
            end
        end
    end
    return false
end

function Engine.findInventoryTeleporterUI()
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
            local up = Utils.safeGetText(obj):upper()
            if up == "MERCHANT TELEPORTER" or up:find("MERCHANT TELEPORTER", 1, true) then
                itemLabel = obj
                itemSlotBtn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton")
                invRoot = obj:FindFirstAncestorOfClass("ScreenGui") or obj.Parent
                break
            end
        elseif obj:IsA("ImageButton") and Engine.hasChildTextMatch(obj, "MERCHANT TELEPORTER") then
            itemLabel = obj
            itemSlotBtn = obj
            invRoot = obj:FindFirstAncestorOfClass("ScreenGui") or obj.Parent
            break
        end
    end

    local searchScope = invRoot or pg
    for _, obj in ipairs(searchScope:GetDescendants()) do
        if obj:IsA("TextButton") then
            local upTxt = Utils.safeGetText(obj):upper()
            local upName = obj.Name:upper()
            if upTxt == "USE" or upName == "USE" then
                useBtn = obj
                break
            end
        elseif obj:IsA("ImageButton") then
            if obj.Name:upper() == "USE" or Engine.hasChildTextMatch(obj, "USE") then
                useBtn = obj
                break
            end
        elseif obj:IsA("TextLabel") then
            local upTxt = Utils.safeGetText(obj):upper()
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

function Engine.useMerchantTeleporter(shopLabel: string)
    local itemLabel, itemSlotBtn, useBtn = Engine.findInventoryTeleporterUI()
    if not itemLabel and not useBtn then
        return false, ("Merchant Teleporter not found in Inventory UI (for %s)"):format(shopLabel)
    end

    local used = false
    if itemSlotBtn then
        used = Engine.clickGuiButton(itemSlotBtn) or used
        task.wait(0.15)
    end

    if not useBtn then
        _, _, useBtn = Engine.findInventoryTeleporterUI()
    end

    if useBtn then
        used = Engine.clickGuiButton(useBtn) or used
    end

    if not used then
        return false, "Found Merchant Teleporter in UI, but could not click Use"
    end

    return true, ("Used Merchant Teleporter via Inventory UI (%s)"):format(shopLabel)
end

function Engine.tryBuyShopItem(shopKey: string, itemDef: any)
    local okMoney, curM, afterM, floorM = Engine.canAffordWithLimit(itemDef.price)
    if not okMoney then
        return false, ("Skipped %s (bal %s, after %s < limit %s)"):format(
            itemDef.name, Utils.formatMoney(curM), Utils.formatMoney(afterM), Utils.formatMoney(floorM)
        )
    end

    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    if not pg then
        return false, "No PlayerGui"
    end

    local clicked = false
    for _, obj in ipairs(pg:GetDescendants()) do
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Visible then
            local up = Utils.safeGetText(obj):upper()
            if up:find(itemDef.name:upper(), 1, true) then
                local btn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton")
                if btn and Engine.clickGuiButton(btn) then
                    clicked = true
                    task.wait(0.2)
                end
            end
        end
    end

    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("TextButton") and obj.Visible then
            local up = Utils.safeGetText(obj):upper()
            if up == "BUY" or up == "PURCHASE" then
                if Engine.clickGuiButton(obj) then
                    clicked = true
                end
            end
        elseif obj:IsA("ImageButton") and obj.Visible then
            local upName = obj.Name:upper()
            if upName == "BUY" or upName == "PURCHASE" or Engine.hasChildTextMatch(obj, "BUY") or Engine.hasChildTextMatch(obj, "PURCHASE") then
                if Engine.clickGuiButton(obj) then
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
            hops = session.hops,
        }
        Storage.saveSession()
        return true, ("Bought %s (%s)"):format(itemDef.name, Utils.formatMoney(itemDef.price))
    end

    return false, ("No Buy button found for %s"):format(itemDef.name)
end

function Engine.handleMerchantVisit(shopKey: string, shopLabel: string)
    if State.shopBusy or not cfg.autoShopTp then
        return
    end
    local visitKey = tostring(game.JobId) .. ":" .. shopKey
    if State.handledMerchantServers[visitKey] then
        return
    end
    State.handledMerchantServers[visitKey] = true

    local okTp, msgTp = Engine.useMerchantTeleporter(shopLabel)
    if not okTp then
        cfg.autoShopTp = false
        Storage.save()
        UI.updateStatus(msgTp .. " • Auto TP disabled", Const.UI_COLORS.amber, Const.UI_COLORS.amber)
        Utils.sendCoreGuiNotification("Merchant Teleporter Required", msgTp, 8)
        return
    end

    State.shopBusy = true
    State.hopping = false

    task.spawn(function()
        if not State.scriptAlive or not Utils.isCurrentInstance() then
            State.shopBusy = false
            return
        end
        UI.updateStatus(msgTp, Const.UI_COLORS.amber, Const.UI_COLORS.amber)
        task.wait(0.8)

        local boughtAny = false
        for _, itemDef in ipairs(Const.SHOP_ITEMS) do
            if not State.scriptAlive or not Utils.isCurrentInstance() then
                break
            end
            if itemDef.shop == shopKey and cfg.shopSel[itemDef.id] == true then
                local okBuy, msg = Engine.tryBuyShopItem(shopKey, itemDef)
                if okBuy then
                    boughtAny = true
                    UI.updateStatus(msg, Const.UI_COLORS.green, Const.UI_COLORS.green)
                else
                    UI.updateStatus(msg, Const.UI_COLORS.amber, Const.UI_COLORS.amber)
                end
                task.wait(0.4)
            end
        end

        if boughtAny then
            Net.enqueueSessionSync()
        end

        State.nextHopAt = os.clock() + math.max(2, cfg.hopDelay)
        State.shopBusy = false
    end)
end

function Engine.initAdoListener()
    task.spawn(function()
        local remoteFolder = Svc.RS:WaitForChild("Remote", 30)
        if not remoteFolder or not State.scriptAlive or not Utils.isCurrentInstance() then
            return
        end

        local adoFolder = remoteFolder:WaitForChild("AdoTakeover", 30)
        if not adoFolder or not State.scriptAlive or not Utils.isCurrentInstance() then
            return
        end

        local event = adoFolder:WaitForChild("ConcertState", 30)
        if not event or not event:IsA("RemoteEvent") or not State.scriptAlive or not Utils.isCurrentInstance() then
            return
        end

        Utils.trackConn(event.OnClientEvent:Connect(function(rev, data)
            if not State.scriptAlive or not Utils.isCurrentInstance() then
                return
            end
            if type(rev) == "number" and type(data) == "table" then
                local rawSong = Utils.cleanText(data.songName)
                State.currentShow = rawSong ~= "" and rawSong or nil
                State.showEndsAt = Utils.toSafeNumber(data.endsAt, nil)
                Engine.lockBiomeDuringShow()
                local activeShowName = State.currentShow
                if activeShowName and Engine.isShowActive() and Engine.recordShowInSession(activeShowName) then
                    Net.enqueueSessionSync()
                end
            end
        end))
    end)
end

function Engine.findSkip(): GuiObject?
    local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
    if not pg then
        return nil
    end

    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible and Utils.safeGetText(obj):lower():find("skip", 1, true) then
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

function Engine.tryAutoSkip()
    if not cfg.autoSkip or (os.clock() - State.lastSkipAt < 0.75) then
        return
    end
    local button = Engine.findSkip()
    if button then
        State.lastSkipAt = os.clock()
        Engine.clickGuiButton(button)
    end
end

function Engine.refillServerPool()
    local found = {}
    local cursor = ""

    for _ = 1, 4 do
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s"):format(
            game.PlaceId,
            cursor ~= "" and ("&cursor=" .. Svc.HS:UrlEncode(cursor)) or ""
        )

        local result, code = Utils.httpGetJson(url)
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

    State.serverPool = found
    return true, 200
end

function Engine.popValidServer(): string?
    while #State.serverPool > 0 do
        local id = table.remove(State.serverPool)
        if type(id) == "string" and id ~= game.JobId and not cfg.visited[id] then
            return id
        end
    end
    return nil
end

function Engine.triggerHop(force: boolean)
    if not State.scriptAlive or not Utils.isCurrentInstance() or State.hopping or State.shopBusy then
        return
    end
    if not force and not State.currentBiome and not Engine.isShowActive() and (os.clock() - State.joinedAt < 25) then
        return
    end
    if not force and os.clock() < State.nextHopAt then
        return
    end

    State.hopping = true
    State.hopStartedAt = os.clock()

    local now = os.time()
    cfg.visited[game.JobId] = now

    for id, timestamp in pairs(cfg.visited) do
        if type(timestamp) ~= "number" or now - timestamp > 1800 then
            cfg.visited[id] = nil
        end
    end

    Utils.armQueueOnTeleport(true)

    local destination = Engine.popValidServer()

    if not destination then
        UI.updateStatus("Fetching public server list...", Const.UI_COLORS.amber, Const.UI_COLORS.amber)

        local ok, code = Engine.refillServerPool()
        destination = Engine.popValidServer()

        if ok and not destination then
            cfg.visited = { [game.JobId] = now }
            Engine.refillServerPool()
            destination = Engine.popValidServer()
        end

        if not destination then
            State.hopping = false
            if code == 429 or code == 0 then
                State.lastError = "Roblox API rate limited (429). Waiting 5s..."
                UI.updateStatus("API rate limited (429) • retrying in 5s...", Const.UI_COLORS.red, Const.UI_COLORS.red)
                State.nextHopAt = os.clock() + 5
            else
                State.lastError = "No HTTP response; using fallback teleport..."
                UI.updateStatus("Teleporting (fallback route)...", Const.UI_COLORS.accent, Const.UI_COLORS.borderActive)
                State.nextHopAt = os.clock() + 5
                Utils.armQueueOnTeleport(true)
                pcall(function()
                    Svc.TS:Teleport(game.PlaceId, lp)
                end)
            end
            return
        end
    end

    State.lastTargetJobId = destination
    cfg.visited[destination] = now
    Storage.save()

    UI.updateStatus(("Joining server (%d queued)..."):format(#State.serverPool), Const.UI_COLORS.accent, Const.UI_COLORS.borderActive)

    State.nextHopAt = os.clock() + 6
    Utils.armQueueOnTeleport(true)

    local teleported, err = pcall(function()
        Svc.TS:TeleportToPlaceInstance(game.PlaceId, destination, lp)
    end)

    if not teleported then
        State.hopping = false
        State.lastError = tostring(err)
        State.nextHopAt = os.clock() + 1.5
        UI.updateStatus("Teleport init failed; trying next...", Const.UI_COLORS.red, Const.UI_COLORS.red)
    end
end

function Engine.bindTeleportEvents()
    Utils.trackConn(Svc.TS.TeleportInitFailed:Connect(function(player, teleportResult, errorMessage)
        if not State.scriptAlive or not Utils.isCurrentInstance() or player ~= lp then
            return
        end

        State.hopping = false
        Utils.armQueueOnTeleport(true)
        UI.ensureGuiMounted()

        local targetId = State.lastTargetJobId
        if targetId then
            cfg.visited[targetId] = os.time()
            Storage.save()
        end

        local resName = tostring(teleportResult and teleportResult.Name or "Failed")
        State.lastError = ("Teleport failed (%s): %s"):format(resName, tostring(errorMessage or ""))

        local cooldown = (teleportResult == Enum.TeleportResult.Flooded) and 4 or 1.5
        State.nextHopAt = os.clock() + cooldown

        UI.updateStatus(("%s • retrying in %.0fs..."):format(resName, cooldown), Const.UI_COLORS.amber, Const.UI_COLORS.amber)
    end))

    if lp and type(lp.OnTeleport) == "RBXScriptSignal" then
        Utils.trackConn(lp.OnTeleport:Connect(function(teleportState)
            if not State.scriptAlive or not Utils.isCurrentInstance() then
                return
            end
            Utils.armQueueOnTeleport(true)
            if teleportState == Enum.TeleportState.Failed then
                State.hopping = false
                UI.ensureGuiMounted()
            end
        end))
    end
end

-- =========================================================
-- SHARP / SQUARE UI CONSTRUCTION & REJOIN PERSISTENCE
-- =========================================================

function UI.create(className: string, props: { [string]: any }?, parent: Instance?)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        (inst :: any)[k] = v
    end
    inst.Parent = parent
    return inst
end

function UI.addStroke(parent: GuiObject, color: Color3, thickness: number?, transparency: number?)
    return UI.create("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        LineJoinMode = Enum.LineJoinMode.Miter,
    }, parent)
end

function UI.tween(inst: GuiObject?, dur: number?, props: { [string]: any }): Tween?
    if not inst or not inst.Parent then
        return nil
    end
    local tw = Svc.TweenService:Create(
        inst,
        TweenInfo.new(dur or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        props
    )
    Utils.trackTween(tw)
    tw:Play()
    return tw
end

function UI.resolveGuiParent(): Instance
    local okGethui, customParent = pcall(function()
        if type(gethui) == "function" then
            return gethui()
        end
        return nil
    end)
    if okGethui and typeof(customParent) == "Instance" then
        return customParent
    end
    return Svc.CoreGui
end

function UI.updateStatus(text: string, color: Color3?, borderColor: Color3?)
    if not UI.statusLabel or not UI.statusLabel.Parent then
        return
    end
    UI.statusLabel.Text = Utils.cleanText(text)
    UI.statusLabel.TextColor3 = color or Const.UI_COLORS.muted
    if UI.statusRail then
        UI.statusRail.BackgroundColor3 = color or Const.UI_COLORS.muted
    end
    if UI.statusStroke then
        UI.statusStroke.Color = borderColor or Const.UI_COLORS.border
    end
end

function UI.ensureGuiMounted()
    if not State.scriptAlive or not Utils.isCurrentInstance() then
        return
    end
    local targetParent = UI.resolveGuiParent()
    if UI.gui and UI.gui.Parent ~= targetParent then
        pcall(function()
            UI.gui.Parent = targetParent
        end)
    end
    if UI.gui then
        UI.gui.Enabled = true
    end
    if UI.frame then
        UI.frame.Visible = true
    end
    if not State.minimized and UI.body then
        UI.body.Visible = true
    end
end

function UI.updateTargetCounter()
    local total = Storage.countSelectedTargets()
    UI.targetPillLabel.Text = total == 1 and "1 TARGET" or (total .. " TARGETS")
end

function UI.refreshRunButton()
    UI.runBtn.Text = cfg.running and "STOP HOP" or "START HOP"
    UI.tween(UI.runBtn, 0.12, {
        BackgroundColor3 = cfg.running and Const.UI_COLORS.red or Const.UI_COLORS.green,
    })
    UI.runBtn.TextColor3 = Const.UI_COLORS.bg
end

function UI.clearList()
    for _, obj in ipairs(UI.list:GetChildren()) do
        if obj:IsA("GuiObject") then
            obj:Destroy()
        end
    end
end

function UI.addHeader(text: string, color: Color3?)
    UI.create("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or Const.UI_COLORS.subAccent,
        Font = Enum.Font.Code,
        TextSize = 9.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    }, UI.list)
end

function UI.addWarningBanner(titleText: string, bodyText: string)
    local box = UI.create("Frame", {
        Size = UDim2.new(1, 0, 0, 68),
        BackgroundColor3 = Const.UI_COLORS.warnBg,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, UI.list) :: Frame
    UI.addStroke(box, Const.UI_COLORS.red, 1, 0)

    UI.create("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.red,
        BorderSizePixel = 0,
        ZIndex = 5,
    }, box)

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(11, 6),
        Size = UDim2.new(1, -18, 0, 14),
        BackgroundTransparency = 1,
        Text = titleText,
        TextColor3 = Const.UI_COLORS.red,
        Font = Enum.Font.GothamBold,
        TextSize = 10.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5,
    }, box)

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(11, 22),
        Size = UDim2.new(1, -18, 0, 40),
        BackgroundTransparency = 1,
        Text = bodyText,
        TextColor3 = Const.UI_COLORS.text,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5,
    }, box)
end

function UI.addInfoRow(text: string, color: Color3?, tagText: string?, tagColor: Color3?)
    local box = UI.create("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = Const.UI_COLORS.row,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, UI.list) :: Frame
    UI.addStroke(box, Const.UI_COLORS.border, 1, 0)

    local hasTag = type(tagText) == "string" and tagText ~= ""
    local rightPad = hasTag and 88 or 20

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -rightPad, 1, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or Const.UI_COLORS.muted,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5,
    }, box)

    if hasTag then
        local tagBox = UI.create("Frame", {
            Position = UDim2.new(1, -80, 0.5, -9),
            Size = UDim2.fromOffset(72, 18),
            BackgroundColor3 = Const.UI_COLORS.bg,
            BorderSizePixel = 0,
            ZIndex = 5,
        }, box) :: Frame
        UI.addStroke(tagBox, tagColor or Const.UI_COLORS.border, 1, 0)

        UI.create("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = tagText,
            TextColor3 = tagColor or Const.UI_COLORS.subAccent,
            Font = Enum.Font.Code,
            TextSize = 9,
            ZIndex = 6,
        }, tagBox)
    end
end

function UI.renderListView()
    if not UI.list or not UI.list.Parent then
        return
    end
    UI.clearList()

    if State.activeTab == "BIOMES" then
        UI.addHeader("TARGET BIOMES")

        local matches = 0
        for _, name in ipairs(Const.BIOMES) do
            if State.searchText == "" or Utils.norm(name):find(State.searchText, 1, true) then
                matches += 1
                local key = "B:" .. Utils.norm(name)
                local selected = cfg.sel[key] == true
                local baseColor = selected and Const.UI_COLORS.rowSelected or Const.UI_COLORS.row
                local hoverColor = selected and Const.UI_COLORS.rowSelectedHover or Const.UI_COLORS.rowHover
                local strokeColor = selected and Const.UI_COLORS.green or Const.UI_COLORS.border

                local b = UI.create("TextButton", {
                    Size = UDim2.new(1, 0, 0, 32),
                    BackgroundColor3 = baseColor,
                    BackgroundTransparency = 0.1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 4,
                }, UI.list) :: TextButton
                local rowStroke = UI.addStroke(b, strokeColor, 1, selected and 0.25 or 0)

                Utils.trackConn(b.MouseEnter:Connect(function()
                    UI.tween(b, 0.1, { BackgroundColor3 = hoverColor })
                    UI.tween(rowStroke, 0.1, { Color = selected and Const.UI_COLORS.green or Const.UI_COLORS.borderActive })
                end))
                Utils.trackConn(b.MouseLeave:Connect(function()
                    UI.tween(b, 0.1, { BackgroundColor3 = baseColor })
                    UI.tween(rowStroke, 0.1, { Color = strokeColor })
                end))

                local checkOuter = UI.create("Frame", {
                    Position = UDim2.new(0, 10, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundColor3 = Const.UI_COLORS.bg,
                    BorderSizePixel = 0,
                    ZIndex = 5,
                }, b) :: Frame
                UI.addStroke(checkOuter, selected and Const.UI_COLORS.green or Const.UI_COLORS.borderActive, 1, 0)

                if selected then
                    UI.create("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = Const.UI_COLORS.green,
                        BorderSizePixel = 0,
                        ZIndex = 6,
                    }, checkOuter)
                end

                UI.create("TextLabel", {
                    Position = UDim2.fromOffset(32, 0),
                    Size = UDim2.new(1, -44, 1, 0),
                    BackgroundTransparency = 1,
                    Text = name,
                    TextColor3 = selected and Const.UI_COLORS.text or Const.UI_COLORS.accent,
                    Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                    TextSize = 11,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 5,
                }, b)

                Utils.trackConn(b.MouseButton1Click:Connect(function()
                    cfg.sel[key] = (not cfg.sel[key]) or nil
                    Storage.save()
                    UI.updateTargetCounter()
                    UI.renderListView()
                end))
            end
        end

        if matches == 0 then
            UI.addInfoRow("No biomes match your filter.")
        end

        UI.addHeader("ACTIVE SERVER BIOME")
        local activeBiome = State.currentBiome
        if Engine.isShowActive() then
            UI.addInfoRow("Biome scan locked while Ado show is active", Const.UI_COLORS.amber, "LOCKED", Const.UI_COLORS.amber)
        elseif activeBiome then
            UI.addInfoRow(State.DISPLAY_BIOME[activeBiome] or activeBiome, Const.UI_COLORS.green, "ACTIVE", Const.UI_COLORS.green)
        else
            UI.addInfoRow("Reading game HUD...", Const.UI_COLORS.amber)
        end

    elseif State.activeTab == "SHOWS" then
        UI.addHeader("TARGET ADO SHOWS")

        local matches = 0
        for _, name in ipairs(Const.SHOWS) do
            if State.searchText == "" or Utils.norm(name):find(State.searchText, 1, true) then
                matches += 1
                local key = "S:" .. Utils.norm(name)
                local selected = cfg.sel[key] == true
                local baseColor = selected and Const.UI_COLORS.rowSelected or Const.UI_COLORS.row
                local hoverColor = selected and Const.UI_COLORS.rowSelectedHover or Const.UI_COLORS.rowHover
                local strokeColor = selected and Const.UI_COLORS.green or Const.UI_COLORS.border

                local b = UI.create("TextButton", {
                    Size = UDim2.new(1, 0, 0, 32),
                    BackgroundColor3 = baseColor,
                    BackgroundTransparency = 0.1,
                    Text = "",
                    AutoButtonColor = false,
                    ZIndex = 4,
                }, UI.list) :: TextButton
                local rowStroke = UI.addStroke(b, strokeColor, 1, selected and 0.25 or 0)

                Utils.trackConn(b.MouseEnter:Connect(function()
                    UI.tween(b, 0.1, { BackgroundColor3 = hoverColor })
                    UI.tween(rowStroke, 0.1, { Color = selected and Const.UI_COLORS.green or Const.UI_COLORS.borderActive })
                end))
                Utils.trackConn(b.MouseLeave:Connect(function()
                    UI.tween(b, 0.1, { BackgroundColor3 = baseColor })
                    UI.tween(rowStroke, 0.1, { Color = strokeColor })
                end))

                local checkOuter = UI.create("Frame", {
                    Position = UDim2.new(0, 10, 0.5, -7),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundColor3 = Const.UI_COLORS.bg,
                    BorderSizePixel = 0,
                    ZIndex = 5,
                }, b) :: Frame
                UI.addStroke(checkOuter, selected and Const.UI_COLORS.green or Const.UI_COLORS.borderActive, 1, 0)

                if selected then
                    UI.create("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5),
                        Position = UDim2.fromScale(0.5, 0.5),
                        Size = UDim2.fromOffset(8, 8),
                        BackgroundColor3 = Const.UI_COLORS.green,
                        BorderSizePixel = 0,
                        ZIndex = 6,
                    }, checkOuter)
                end

                UI.create("TextLabel", {
                    Position = UDim2.fromOffset(32, 0),
                    Size = UDim2.new(1, -44, 1, 0),
                    BackgroundTransparency = 1,
                    Text = name,
                    TextColor3 = selected and Const.UI_COLORS.text or Const.UI_COLORS.accent,
                    Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                    TextSize = 11,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 5,
                }, b)

                Utils.trackConn(b.MouseButton1Click:Connect(function()
                    cfg.sel[key] = (not cfg.sel[key]) or nil
                    Storage.save()
                    UI.updateTargetCounter()
                    UI.renderListView()
                end))
            end
        end

        if matches == 0 then
            UI.addInfoRow("No shows match your filter.")
        end

        UI.addHeader("ACTIVE CONCERT EVENT")
        local liveShow = State.currentShow
        if Engine.isShowActive() and liveShow then
            UI.addInfoRow(liveShow, Const.UI_COLORS.green, "LIVE", Const.UI_COLORS.green)
        else
            UI.addInfoRow("No active ConcertState event.")
        end

    elseif State.activeTab == "SHOPS" then
        local tpLabel, _, useBtn = Engine.findInventoryTeleporterUI()
        local hasTpUI = (tpLabel ~= nil or useBtn ~= nil)

        UI.addHeader("INVENTORY UI TELEPORTER (MARI & JESTER)")
        UI.addInfoRow(
            hasTpUI and "Merchant Teleporter detected in Inventory UI" or "Open Inventory > Gears > Tool (Merchant Teleporter)",
            hasTpUI and Const.UI_COLORS.green or Const.UI_COLORS.amber,
            hasTpUI and "READY" or "OPEN INV",
            hasTpUI and Const.UI_COLORS.green or Const.UI_COLORS.amber
        )

        local tpRow = UI.create("TextButton", {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = cfg.autoShopTp and Const.UI_COLORS.rowSelected or Const.UI_COLORS.row,
            BackgroundTransparency = 0.1,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 4,
        }, UI.list) :: TextButton
        UI.addStroke(tpRow, cfg.autoShopTp and Const.UI_COLORS.green or Const.UI_COLORS.border, 1, 0)

        UI.create("TextLabel", {
            Position = UDim2.fromOffset(12, 0),
            Size = UDim2.new(1, -90, 1, 0),
            BackgroundTransparency = 1,
            Text = "Auto Use Merchant Teleporter on Mari/Jester",
            TextColor3 = Const.UI_COLORS.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
        }, tpRow)

        local tpTag = UI.create("Frame", {
            Position = UDim2.new(1, -74, 0.5, -9),
            Size = UDim2.fromOffset(66, 18),
            BackgroundColor3 = Const.UI_COLORS.bg,
            BorderSizePixel = 0,
            ZIndex = 5,
        }, tpRow) :: Frame
        UI.addStroke(tpTag, cfg.autoShopTp and Const.UI_COLORS.green or Const.UI_COLORS.muted, 1, 0)
        UI.create("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = cfg.autoShopTp and "ON" or "OFF",
            TextColor3 = cfg.autoShopTp and Const.UI_COLORS.green or Const.UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            ZIndex = 6,
        }, tpTag)

        Utils.trackConn(tpRow.MouseButton1Click:Connect(function()
            if not cfg.autoShopTp then
                local okTp, msgTp = Engine.useMerchantTeleporter("Test/Enable")
                if not okTp then
                    cfg.autoShopTp = false
                    Storage.save()
                    UI.updateStatus(msgTp, Const.UI_COLORS.red, Const.UI_COLORS.red)
                    Utils.sendCoreGuiNotification("Merchant Teleporter Required", msgTp, 8)
                    UI.renderListView()
                    return
                end
                cfg.autoShopTp = true
                Storage.save()
                UI.updateStatus("Auto Merchant Teleporter enabled", Const.UI_COLORS.green, Const.UI_COLORS.green)
            else
                cfg.autoShopTp = false
                Storage.save()
                UI.updateStatus("Auto Merchant Teleporter disabled", Const.UI_COLORS.muted)
            end
            UI.renderListView()
        end))

        local limitBox = UI.create("Frame", {
            Size = UDim2.new(1, 0, 0, 72),
            BackgroundColor3 = Const.UI_COLORS.row,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 4,
        }, UI.list) :: Frame
        UI.addStroke(limitBox, Const.UI_COLORS.border, 1, 0)

        UI.create("TextLabel", {
            Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(0.55, -10, 0, 14),
            BackgroundTransparency = 1,
            Text = "MIN BALANCE LIMIT",
            TextColor3 = Const.UI_COLORS.text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
        }, limitBox)

        UI.create("TextLabel", {
            Position = UDim2.new(0.55, 0, 0, 6),
            Size = UDim2.new(0.45, -10, 0, 14),
            BackgroundTransparency = 1,
            Text = "BAL: " .. Utils.formatMoney(Engine.getPlayerMoney()),
            TextColor3 = Const.UI_COLORS.green,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 5,
        }, limitBox)

        local limitInput = UI.create("TextBox", {
            Position = UDim2.fromOffset(8, 24),
            Size = UDim2.new(1, -72, 0, 26),
            BackgroundColor3 = Const.UI_COLORS.bg,
            BackgroundTransparency = 0.05,
            Text = ("%.0f"):format(cfg.shopMinMoney),
            PlaceholderText = "Min money to keep after buy (e.g. 50000)",
            PlaceholderColor3 = Const.UI_COLORS.muted,
            TextColor3 = Const.UI_COLORS.accent,
            Font = Enum.Font.Code,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false,
            ClipsDescendants = true,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 5,
        }, limitBox) :: TextBox
        UI.addStroke(limitInput, Const.UI_COLORS.border, 1, 0)
        UI.create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, limitInput)

        local setLimitBtn = UI.create("TextButton", {
            Position = UDim2.new(1, -60, 0, 24),
            Size = UDim2.fromOffset(52, 26),
            BackgroundColor3 = Const.UI_COLORS.surface,
            Text = "SET",
            TextColor3 = Const.UI_COLORS.accent,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
            ZIndex = 5,
        }, limitBox) :: TextButton
        UI.addStroke(setLimitBtn, Const.UI_COLORS.borderActive, 1, 0)

        UI.create("TextLabel", {
            Position = UDim2.fromOffset(10, 53),
            Size = UDim2.new(1, -20, 0, 14),
            BackgroundTransparency = 1,
            Text = "Source: " .. tostring(State.lastMoneySource or "none"),
            TextColor3 = Const.UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
        }, limitBox)

        local function applyMoneyLimit()
            local parsed = Utils.parseFormattedNumber(limitInput.Text)
            if parsed and Utils.isFiniteNumber(parsed) then
                cfg.shopMinMoney = Utils.clampSafeInt(parsed, 0, Const.MAX_SAFE_INT)
                limitInput.Text = ("%.0f"):format(cfg.shopMinMoney)
                Storage.save()
                UI.updateStatus("Money limit set to " .. Utils.formatMoney(cfg.shopMinMoney), Const.UI_COLORS.green, Const.UI_COLORS.green)
            else
                limitInput.Text = ("%.0f"):format(cfg.shopMinMoney)
                UI.updateStatus("Invalid or out-of-range number for money limit", Const.UI_COLORS.red, Const.UI_COLORS.red)
            end
            UI.renderListView()
        end

        Utils.trackConn(limitInput.FocusLost:Connect(applyMoneyLimit))
        Utils.trackConn(setLimitBtn.MouseButton1Click:Connect(applyMoneyLimit))

        for _, merchantKey in ipairs({ "JESTER", "MARI" }) do
            UI.addHeader((merchantKey == "JESTER") and "JESTER ITEMS" or "MARI ITEMS")
            for _, itemDef in ipairs(Const.SHOP_ITEMS) do
                if itemDef.shop == merchantKey then
                    local selected = cfg.shopSel[itemDef.id] == true
                    local okBuy, _, afterM = Engine.canAffordWithLimit(itemDef.price)
                    local itemRow = UI.create("TextButton", {
                        Size = UDim2.new(1, 0, 0, 32),
                        BackgroundColor3 = selected and Const.UI_COLORS.rowSelected or Const.UI_COLORS.row,
                        BackgroundTransparency = 0.1,
                        Text = "",
                        AutoButtonColor = false,
                        ZIndex = 4,
                    }, UI.list) :: TextButton
                    UI.addStroke(itemRow, selected and Const.UI_COLORS.green or Const.UI_COLORS.border, 1, 0)

                    UI.create("TextLabel", {
                        Position = UDim2.fromOffset(12, 0),
                        Size = UDim2.new(1, -92, 1, 0),
                        BackgroundTransparency = 1,
                        Text = ("%s (After: %s)"):format(itemDef.name, Utils.formatMoney(afterM)),
                        TextColor3 = selected and Const.UI_COLORS.text or Const.UI_COLORS.accent,
                        Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                        TextSize = 11,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                        TextXAlignment = Enum.TextXAlignment.Left,
                        ZIndex = 5,
                    }, itemRow)

                    local priceTag = UI.create("Frame", {
                        Position = UDim2.new(1, -74, 0.5, -9),
                        Size = UDim2.fromOffset(66, 18),
                        BackgroundColor3 = Const.UI_COLORS.bg,
                        BorderSizePixel = 0,
                        ZIndex = 5,
                    }, itemRow) :: Frame
                    UI.addStroke(priceTag, okBuy and Const.UI_COLORS.green or Const.UI_COLORS.amber, 1, 0)
                    UI.create("TextLabel", {
                        Size = UDim2.fromScale(1, 1),
                        BackgroundTransparency = 1,
                        Text = Utils.formatMoney(itemDef.price),
                        TextColor3 = okBuy and Const.UI_COLORS.green or Const.UI_COLORS.amber,
                        Font = Enum.Font.Code,
                        TextSize = 9,
                        ZIndex = 6,
                    }, priceTag)

                    Utils.trackConn(itemRow.MouseButton1Click:Connect(function()
                        cfg.shopSel[itemDef.id] = (not cfg.shopSel[itemDef.id]) or nil
                        Storage.save()
                        UI.renderListView()
                    end))
                end
            end
        end

    elseif State.activeTab == "USELESS" then
        UI.addHeader("WARNING // DO NOT USE", Const.UI_COLORS.red)
        UI.addWarningBanner(
            "DO NOT ENABLE NORMAL BIOME",
            "Nearly 100% of public servers default to NORMAL. If you enable this, the hopper will immediately match on your first server, ping your webhook, and stop hopping — breaking all rare biome hunts."
        )

        UI.addHeader("DEFAULT / USELESS BIOME")
        for _, name in ipairs(Const.USELESS_BIOMES) do
            local key = "B:" .. Utils.norm(name)
            local selected = cfg.sel[key] == true
            local rowBtn = UI.create("TextButton", {
                Size = UDim2.new(1, 0, 0, 32),
                BackgroundColor3 = selected and Const.UI_COLORS.warnBg or Const.UI_COLORS.row,
                BackgroundTransparency = 0.1,
                Text = "",
                AutoButtonColor = false,
                ZIndex = 4,
            }, UI.list) :: TextButton
            UI.addStroke(rowBtn, selected and Const.UI_COLORS.red or Const.UI_COLORS.border, 1, 0)

            UI.create("TextLabel", {
                Position = UDim2.fromOffset(12, 0),
                Size = UDim2.new(1, -90, 1, 0),
                BackgroundTransparency = 1,
                Text = name,
                TextColor3 = Const.UI_COLORS.text,
                Font = selected and Enum.Font.GothamBold or Enum.Font.GothamMedium,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5,
            }, rowBtn)

            local tag = UI.create("Frame", {
                Position = UDim2.new(1, -74, 0.5, -9),
                Size = UDim2.fromOffset(66, 18),
                BackgroundColor3 = Const.UI_COLORS.bg,
                BorderSizePixel = 0,
                ZIndex = 5,
            }, rowBtn) :: Frame
            UI.addStroke(tag, Const.UI_COLORS.red, 1, 0)
            UI.create("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = "DEFAULT",
                TextColor3 = Const.UI_COLORS.red,
                Font = Enum.Font.Code,
                TextSize = 9,
                ZIndex = 6,
            }, tag)

            Utils.trackConn(rowBtn.MouseButton1Click:Connect(function()
                local newState = not cfg.sel[key]
                cfg.sel[key] = newState or nil
                Storage.save()
                UI.updateTargetCounter()
                if newState then
                    UI.updateStatus("WARNING: NORMAL enabled — hopper will stop on almost every server!", Const.UI_COLORS.red, Const.UI_COLORS.red)
                    Utils.sendCoreGuiNotification(
                        "Useless Target Enabled (NORMAL)",
                        "Almost every server defaults to NORMAL. Enabling this will stop hopping immediately and break hunting for rare biomes!",
                        8
                    )
                end
                UI.renderListView()
            end))
        end

    else
        UI.addHeader("EXECUTOR & RELOAD")
        local lvlTag = State.EXEC_INFO.level and ("LVL " .. tostring(State.EXEC_INFO.level)) or "LVL ?"
        local stabilityColor = State.EXEC_INFO.isOptimal and Const.UI_COLORS.green or Const.UI_COLORS.amber

        UI.addInfoRow("Executor: " .. State.EXEC_INFO.display, Const.UI_COLORS.text, lvlTag, stabilityColor)
        UI.addInfoRow(
            Utils.cleanText(Const.GITHUB_RAW_URL) ~= "" and "Source: GitHub RAW + Local Fallback" or "Source: Local biomehop.lua + Queue",
            Const.UI_COLORS.subAccent,
            "QUEUE ON",
            Const.UI_COLORS.green
        )

        UI.addHeader("DISCORD WEBHOOK & LIVE SESSION")
        local whBox = UI.create("Frame", {
            Size = UDim2.new(1, 0, 0, 74),
            BackgroundColor3 = Const.UI_COLORS.row,
            BackgroundTransparency = 0.08,
            BorderSizePixel = 0,
            ClipsDescendants = true,
            ZIndex = 4,
        }, UI.list) :: Frame
        UI.addStroke(whBox, Const.UI_COLORS.border, 1, 0)

        UI.create("TextLabel", {
            Position = UDim2.fromOffset(10, 6),
            Size = UDim2.new(1, -90, 0, 14),
            BackgroundTransparency = 1,
            Text = "WEBHOOK URL",
            TextColor3 = Const.UI_COLORS.text,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
        }, whBox)

        local hasWebhook = (cfg.webhook ~= "" and cfg.webhook:match("^https?://") ~= nil)
        UI.create("TextLabel", {
            Position = UDim2.new(1, -84, 0, 6),
            Size = UDim2.fromOffset(74, 14),
            BackgroundTransparency = 1,
            Text = hasWebhook and "SAVED" or "EMPTY",
            TextColor3 = hasWebhook and Const.UI_COLORS.green or Const.UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 5,
        }, whBox)

        local whInput = UI.create("TextBox", {
            Position = UDim2.fromOffset(8, 24),
            Size = UDim2.new(1, -72, 0, 26),
            BackgroundColor3 = Const.UI_COLORS.bg,
            BackgroundTransparency = 0.05,
            Text = cfg.webhook,
            PlaceholderText = "https://discord.com/api/webhooks/...",
            PlaceholderColor3 = Const.UI_COLORS.muted,
            TextColor3 = Const.UI_COLORS.accent,
            Font = Enum.Font.Code,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClearTextOnFocus = false,
            ClipsDescendants = true,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 5,
        }, whBox) :: TextBox
        UI.addStroke(whInput, Const.UI_COLORS.border, 1, 0)
        UI.create("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, whInput)

        local saveWhBtn = UI.create("TextButton", {
            Position = UDim2.new(1, -60, 0, 24),
            Size = UDim2.fromOffset(52, 26),
            BackgroundColor3 = Const.UI_COLORS.surface,
            Text = "SAVE",
            TextColor3 = Const.UI_COLORS.accent,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            AutoButtonColor = false,
            ZIndex = 5,
        }, whBox) :: TextButton
        UI.addStroke(saveWhBtn, Const.UI_COLORS.borderActive, 1, 0)

        UI.create("TextLabel", {
            Position = UDim2.fromOffset(10, 54),
            Size = UDim2.new(1, -20, 0, 14),
            BackgroundTransparency = 1,
            Text = "Path: " .. Const.WEBHOOK_FILE,
            TextColor3 = Const.UI_COLORS.muted,
            Font = Enum.Font.Code,
            TextSize = 9,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
        }, whBox)

        local function applyWebhookSave()
            local trimmed = Utils.cleanText(whInput.Text)
            if trimmed == "" then
                cfg.webhook = ""
                session.messageId = ""
                Storage.saveWebhookFile()
                Storage.saveSession()
                UI.updateStatus("Webhook cleared in " .. Const.WEBHOOK_FILE, Const.UI_COLORS.muted)
            elseif trimmed:match("^https?://") then
                cfg.webhook = trimmed
                session.messageId = ""
                Storage.saveWebhookFile()
                Storage.saveSession()
                UI.updateStatus("Saved • creating live session embed...", Const.UI_COLORS.green, Const.UI_COLORS.green)
                Net.enqueueSessionSync()
            else
                whInput.Text = cfg.webhook
                UI.updateStatus("Invalid URL (must start with https://)", Const.UI_COLORS.red, Const.UI_COLORS.red)
            end
            UI.renderListView()
        end

        Utils.trackConn(whInput.FocusLost:Connect(applyWebhookSave))
        Utils.trackConn(saveWhBtn.MouseButton1Click:Connect(applyWebhookSave))

        local function makeSettingAction(labelText: string, tagStr: string, tagCol: Color3, cb: () -> ())
            local row = UI.create("TextButton", {
                Size = UDim2.new(1, 0, 0, 32),
                BackgroundColor3 = Const.UI_COLORS.row,
                BackgroundTransparency = 0.1,
                Text = "",
                AutoButtonColor = false,
                ZIndex = 4,
            }, UI.list) :: TextButton
            UI.addStroke(row, Const.UI_COLORS.border, 1, 0)

            UI.create("TextLabel", {
                Position = UDim2.fromOffset(12, 0),
                Size = UDim2.new(1, -92, 1, 0),
                BackgroundTransparency = 1,
                Text = labelText,
                TextColor3 = Const.UI_COLORS.accent,
                Font = Enum.Font.GothamMedium,
                TextSize = 11,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5,
            }, row)

            local tagFrame = UI.create("Frame", {
                Position = UDim2.new(1, -74, 0.5, -9),
                Size = UDim2.fromOffset(66, 18),
                BackgroundColor3 = Const.UI_COLORS.bg,
                BorderSizePixel = 0,
                ZIndex = 5,
            }, row) :: Frame
            UI.addStroke(tagFrame, tagCol, 1, 0)
            UI.create("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = tagStr,
                TextColor3 = tagCol,
                Font = Enum.Font.Code,
                TextSize = 9,
                ZIndex = 6,
            }, tagFrame)

            Utils.trackConn(row.MouseButton1Click:Connect(function()
                cb()
                UI.renderListView()
            end))
        end

        makeSettingAction(
            "Ping @everyone on target match",
            cfg.webhookPing and "ON" or "OFF",
            cfg.webhookPing and Const.UI_COLORS.green or Const.UI_COLORS.muted,
            function()
                cfg.webhookPing = not cfg.webhookPing
                Storage.saveWebhookFile()
            end
        )

        makeSettingAction(
            "Update live session message now",
            session.messageId ~= "" and "EDIT" or "POST",
            Const.UI_COLORS.subAccent,
            function()
                UI.updateStatus("Syncing live session message...", Const.UI_COLORS.amber, Const.UI_COLORS.amber)
                task.spawn(function()
                    if not State.scriptAlive or not Utils.isCurrentInstance() then
                        return
                    end
                    local ok, info = Net.syncSessionWebhook(true)
                    if not State.scriptAlive or not Utils.isCurrentInstance() then
                        return
                    end
                    if ok then
                        UI.updateStatus(("Session message %s"):format(tostring(info):lower()), Const.UI_COLORS.green, Const.UI_COLORS.green)
                    else
                        UI.updateStatus(("Session sync failed (%s)"):format(tostring(info)), Const.UI_COLORS.red, Const.UI_COLORS.red)
                    end
                end)
            end
        )

        makeSettingAction(
            "Reset session stats (new message)",
            ("%d HOPS"):format(Utils.clampSafeInt(session.hops, 0, Const.MAX_SAFE_INT)),
            Const.UI_COLORS.subAccent,
            function()
                Storage.resetSessionStats()
                local activeBiome = State.currentBiome
                if activeBiome and not Engine.isShowActive() then
                    Engine.recordBiomeInSession(activeBiome)
                end
                for _, shopDef in ipairs(Const.KNOWN_SHOPS) do
                    if State.currentShops[shopDef.key] then
                        Engine.recordShopInSession(shopDef.key, shopDef.label)
                    end
                end
                UI.updateStatus("Session stats reset", Const.UI_COLORS.green, Const.UI_COLORS.green)
                Net.enqueueSessionSync()
            end
        )

        UI.addHeader("HOPPER SETTINGS")

        makeSettingAction(
            "Auto-skip cutscene / roll prompts",
            cfg.autoSkip and "ON" or "OFF",
            cfg.autoSkip and Const.UI_COLORS.green or Const.UI_COLORS.muted,
            function()
                cfg.autoSkip = not cfg.autoSkip
                Storage.save()
            end
        )

        makeSettingAction(
            "Hop interval (after biome read)",
            ("%ds"):format(cfg.hopDelay),
            Const.UI_COLORS.accent,
            function()
                local nextIdx = 1
                for i, v in ipairs(Const.DELAY_OPTIONS) do
                    if v == cfg.hopDelay then
                        nextIdx = (i % #Const.DELAY_OPTIONS) + 1
                        break
                    end
                end
                cfg.hopDelay = Const.DELAY_OPTIONS[nextIdx]
                Storage.save()
            end
        )

        makeSettingAction(
            "Clear visited servers",
            "RESET",
            Const.UI_COLORS.amber,
            function()
                cfg.visited = {}
                table.clear(State.serverPool)
                Storage.save()
                UI.updateStatus("Visited server history cleared", Const.UI_COLORS.green, Const.UI_COLORS.green)
            end
        )

        makeSettingAction(
            "Clear selected targets",
            ("%d SET"):format(Storage.countSelectedTargets()),
            Const.UI_COLORS.red,
            function()
                cfg.sel = {}
                cfg.running = false
                UI.refreshRunButton()
                Storage.save()
                UI.updateTargetCounter()
                UI.updateStatus("All targets cleared", Const.UI_COLORS.amber, Const.UI_COLORS.amber)
            end
        )

        if State.lastError ~= "" then
            UI.addHeader("LAST DIAGNOSTIC")
            UI.addInfoRow(State.lastError, Const.UI_COLORS.red)
        end
    end
end

function UI.selectTab(tab: string)
    State.activeTab = tab

    local tabMap = {
        BIOMES = { btn = UI.biomeTab, line = UI.biomeLine, color = Const.UI_COLORS.text },
        SHOWS = { btn = UI.showTab, line = UI.showLine, color = Const.UI_COLORS.text },
        SHOPS = { btn = UI.shopsTab, line = UI.shopsLine, color = Const.UI_COLORS.green },
        USELESS = { btn = UI.uselessTab, line = UI.uselessLine, color = Const.UI_COLORS.red },
        SETTINGS = { btn = UI.settingsTab, line = UI.settingsLine, color = Const.UI_COLORS.text },
    }

    for key, data in pairs(tabMap) do
        local isCurrent = (key == tab)
        data.line.Visible = isCurrent
        local inactiveColor = Const.UI_COLORS.muted
        if key == "USELESS" then
            inactiveColor = Const.UI_COLORS.red
        elseif key == "SHOPS" then
            inactiveColor = Const.UI_COLORS.subAccent
        end
        UI.tween(data.btn, 0.12, {
            BackgroundTransparency = isCurrent and 0 or 1,
            TextColor3 = isCurrent and data.color or inactiveColor,
        })
    end

    if tab == "SETTINGS" or tab == "USELESS" or tab == "SHOPS" then
        UI.search.TextEditable = false
        UI.search.Text = ""
        State.searchText = ""
        if tab == "USELESS" then
            UI.search.PlaceholderText = "Warning: enabling NORMAL breaks biome hunting"
        elseif tab == "SHOPS" then
            UI.search.PlaceholderText = ("Balance: %s  |  Min Limit: %s"):format(Utils.formatMoney(Engine.getPlayerMoney()), Utils.formatMoney(cfg.shopMinMoney))
        else
            UI.search.PlaceholderText = "Filter disabled in settings"
        end
    else
        UI.search.TextEditable = true
        UI.search.PlaceholderText = "Filter biomes or shows..."
    end

    UI.renderListView()
end

function UI.clampWindowPosition(pos: UDim2): UDim2
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
    local currentW = UI.frame.AbsoluteSize.X > 0 and UI.frame.AbsoluteSize.X or Const.WIN_W
    local currentH = State.minimized and Const.TOP_H or (UI.frame.AbsoluteSize.Y > 0 and UI.frame.AbsoluteSize.Y or Const.WIN_H)

    local x = math.clamp(pos.X.Offset, 0, math.max(0, vp.X - currentW))
    local y = math.clamp(pos.Y.Offset, 0, math.max(0, vp.Y - currentH))
    return UDim2.fromOffset(x, y)
end

function UI.makeTab(tabsContainer: Frame, text: string, x: number, width: number, activeColor: Color3)
    local b = UI.create("TextButton", {
        Position = UDim2.new(x, 0, 0, 0),
        Size = UDim2.new(width, 0, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.surface,
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Const.UI_COLORS.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 8.5,
        AutoButtonColor = false,
        ZIndex = 4,
    }, tabsContainer) :: TextButton

    local underline = UI.create("Frame", {
        Name = "ActiveLine",
        Position = UDim2.new(0, 0, 1, -2),
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = activeColor,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 5,
    }, b) :: Frame

    return b, underline
end

function UI.build()
    local guiParent = UI.resolveGuiParent()

    pcall(function()
        for _, container in ipairs({ guiParent, Svc.CoreGui }) do
            local old = container and container:FindFirstChild("BiomeHopUI")
            if old then
                old:Destroy()
            end
        end
    end)

    UI.gui = UI.create("ScreenGui", {
        Name = "BiomeHopUI",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        Enabled = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, guiParent) :: ScreenGui

    UI.frame = UI.create("Frame", {
        Name = "MainFrame",
        Size = Const.FULL_SIZE,
        Position = UDim2.fromOffset(28, 84),
        BackgroundColor3 = Const.UI_COLORS.bg,
        BorderSizePixel = 0,
        Visible = true,
        ClipsDescendants = true,
    }, UI.gui) :: Frame
    UI.frameStroke = UI.addStroke(UI.frame, Const.UI_COLORS.borderActive, 1, 0)

    UI.topAccentLine = UI.create("Frame", {
        Size = UDim2.new(1, 0, 0, 2),
        BackgroundColor3 = Const.UI_COLORS.accent,
        BorderSizePixel = 0,
        ZIndex = 10,
    }, UI.frame) :: Frame

    local bgImage = UI.create("ImageLabel", {
        Name = "BackgroundTexture",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = "",
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 1,
    }, UI.frame) :: ImageLabel

    task.spawn(function()
        local getAsset = getcustomasset or getsynasset
        if type(getAsset) ~= "function" or not State.scriptAlive or not Utils.isCurrentInstance() then
            return
        end

        Utils.ensureFolder(Const.FOLDER)
        local exists = false
        pcall(function()
            exists = (type(isfile) == "function" and isfile(Const.BG_FILE))
        end)

        if not exists then
            local raw = Utils.httpGetRaw(Const.BG_URL)
            if type(raw) == "string" and #raw > 100 and type(writefile) == "function" and State.scriptAlive and Utils.isCurrentInstance() then
                pcall(writefile, Const.BG_FILE, raw)
                exists = true
            end
        end

        if exists and State.scriptAlive and Utils.isCurrentInstance() and bgImage and bgImage.Parent then
            local ok, assetUri = pcall(getAsset, Const.BG_FILE)
            if ok and type(assetUri) == "string" and assetUri ~= "" then
                bgImage.Image = assetUri
                UI.tween(bgImage, 0.25, { ImageTransparency = 0.22 })
            end
        end
    end)

    local top = UI.create("Frame", {
        Name = "Header",
        Position = UDim2.fromOffset(0, 2),
        Size = UDim2.new(1, 0, 0, Const.TOP_H - 2),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.14,
        BorderSizePixel = 0,
        ZIndex = 5,
    }, UI.frame) :: Frame

    local dragHandle = UI.create("Frame", {
        Name = "DragHandle",
        Size = UDim2.new(1, -42, 1, 0),
        BackgroundTransparency = 1,
        ZIndex = 6,
    }, top) :: Frame

    UI.create("Frame", {
        Position = UDim2.new(0, 0, 1, -1),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Const.UI_COLORS.border,
        BorderSizePixel = 0,
        ZIndex = 6,
    }, top)

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(12, 6),
        Size = UDim2.new(1, -140, 0, 18),
        BackgroundTransparency = 1,
        Text = "BIOME HOP",
        TextColor3 = Const.UI_COLORS.text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 7,
    }, top)

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(12, 24),
        Size = UDim2.new(1, -140, 0, 13),
        BackgroundTransparency = 1,
        Text = "SOL'S RNG  //  MARI & JESTER TP",
        TextColor3 = Const.UI_COLORS.muted,
        Font = Enum.Font.Code,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 7,
    }, top)

    local targetPill = UI.create("Frame", {
        Position = UDim2.new(1, -118, 0.5, -11),
        Size = UDim2.fromOffset(72, 22),
        BackgroundColor3 = Const.UI_COLORS.surface,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        ZIndex = 7,
    }, top) :: Frame
    UI.addStroke(targetPill, Const.UI_COLORS.border, 1, 0)

    UI.targetPillLabel = UI.create("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "0 TARGETS",
        TextColor3 = Const.UI_COLORS.subAccent,
        Font = Enum.Font.Code,
        TextSize = 9.5,
        ZIndex = 8,
    }, targetPill) :: TextLabel

    local minimizeBtn = UI.create("TextButton", {
        Name = "MinimizeButton",
        Position = UDim2.new(1, -36, 0.5, -12),
        Size = UDim2.fromOffset(24, 24),
        BackgroundColor3 = Const.UI_COLORS.surface,
        BackgroundTransparency = 0.08,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 9,
    }, top) :: TextButton
    UI.addStroke(minimizeBtn, Const.UI_COLORS.borderActive, 1, 0)

    UI.create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(10, 2),
        BackgroundColor3 = Const.UI_COLORS.accent,
        BorderSizePixel = 0,
        ZIndex = 10,
    }, minimizeBtn)

    local minBarV = UI.create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(2, 10),
        BackgroundColor3 = Const.UI_COLORS.accent,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 10,
    }, minimizeBtn) :: Frame

    Utils.trackConn(minimizeBtn.MouseEnter:Connect(function()
        UI.tween(minimizeBtn, 0.12, { BackgroundColor3 = Const.UI_COLORS.rowHover })
    end))
    Utils.trackConn(minimizeBtn.MouseLeave:Connect(function()
        UI.tween(minimizeBtn, 0.12, { BackgroundColor3 = Const.UI_COLORS.surface })
    end))

    UI.body = UI.create("Frame", {
        Name = "BodyContainer",
        Position = UDim2.fromOffset(0, Const.TOP_H),
        Size = UDim2.new(1, 0, 1, -Const.TOP_H),
        BackgroundTransparency = 1,
        Visible = true,
        ZIndex = 2,
    }, UI.frame) :: Frame

    local statusBox = UI.create("Frame", {
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.new(1, -24, 0, 26),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.14,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, UI.body) :: Frame
    UI.statusStroke = UI.addStroke(statusBox, Const.UI_COLORS.border, 1, 0)

    UI.statusRail = UI.create("Frame", {
        Size = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.muted,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, statusBox) :: Frame

    UI.statusLabel = UI.create("TextLabel", {
        Position = UDim2.fromOffset(11, 0),
        Size = UDim2.new(1, -18, 1, 0),
        BackgroundTransparency = 1,
        Text = "Initializing scanner...",
        TextColor3 = Const.UI_COLORS.muted,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    }, statusBox) :: TextLabel

    local telemetryRow = UI.create("Frame", {
        Position = UDim2.fromOffset(12, 44),
        Size = UDim2.new(1, -24, 0, 44),
        BackgroundTransparency = 1,
        ZIndex = 3,
    }, UI.body) :: Frame

    local biomeCard = UI.create("Frame", {
        Size = UDim2.new(0.5, -3, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.14,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, telemetryRow) :: Frame
    UI.addStroke(biomeCard, Const.UI_COLORS.border, 1, 0)

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(10, 5),
        Size = UDim2.new(1, -16, 0, 12),
        BackgroundTransparency = 1,
        Text = "CURRENT BIOME",
        TextColor3 = Const.UI_COLORS.muted,
        Font = Enum.Font.Code,
        TextSize = 8.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    }, biomeCard)

    UI.biomeInfo = UI.create("TextLabel", {
        Position = UDim2.fromOffset(10, 19),
        Size = UDim2.new(1, -16, 0, 18),
        BackgroundTransparency = 1,
        Text = "Waiting for HUD",
        TextColor3 = Const.UI_COLORS.text,
        Font = Enum.Font.GothamBold,
        TextSize = 11.5,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    }, biomeCard) :: TextLabel

    local showCard = UI.create("Frame", {
        Position = UDim2.new(0.5, 3, 0, 0),
        Size = UDim2.new(0.5, -3, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.14,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, telemetryRow) :: Frame
    UI.addStroke(showCard, Const.UI_COLORS.border, 1, 0)

    UI.create("TextLabel", {
        Position = UDim2.fromOffset(10, 5),
        Size = UDim2.new(1, -16, 0, 12),
        BackgroundTransparency = 1,
        Text = "MARI / JESTER & MONEY",
        TextColor3 = Const.UI_COLORS.muted,
        Font = Enum.Font.Code,
        TextSize = 8.5,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    }, showCard)

    UI.showInfo = UI.create("TextLabel", {
        Position = UDim2.fromOffset(10, 19),
        Size = UDim2.new(1, -16, 0, 18),
        BackgroundTransparency = 1,
        Text = Utils.formatMoney(Engine.getPlayerMoney()),
        TextColor3 = Const.UI_COLORS.green,
        Font = Enum.Font.GothamBold,
        TextSize = 11.5,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
    }, showCard) :: TextLabel

    local tabsContainer = UI.create("Frame", {
        Position = UDim2.fromOffset(12, 96),
        Size = UDim2.new(1, -24, 0, 30),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.14,
        BorderSizePixel = 0,
        ZIndex = 3,
    }, UI.body) :: Frame
    UI.addStroke(tabsContainer, Const.UI_COLORS.border, 1, 0)

    UI.biomeTab, UI.biomeLine = UI.makeTab(tabsContainer, "BIOMES", 0.00, 0.17, Const.UI_COLORS.accent)
    UI.showTab, UI.showLine = UI.makeTab(tabsContainer, "SHOWS", 0.17, 0.17, Const.UI_COLORS.accent)
    UI.shopsTab, UI.shopsLine = UI.makeTab(tabsContainer, "SHOPS", 0.34, 0.17, Const.UI_COLORS.green)
    UI.uselessTab, UI.uselessLine = UI.makeTab(tabsContainer, "USELESS", 0.51, 0.28, Const.UI_COLORS.red)
    UI.settingsTab, UI.settingsLine = UI.makeTab(tabsContainer, "SETTINGS", 0.79, 0.21, Const.UI_COLORS.accent)

    UI.search = UI.create("TextBox", {
        Position = UDim2.fromOffset(12, 134),
        Size = UDim2.new(1, -24, 0, 28),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.14,
        Text = "",
        PlaceholderText = "Filter biomes or shows...",
        PlaceholderColor3 = Const.UI_COLORS.muted,
        TextColor3 = Const.UI_COLORS.text,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        ClearTextOnFocus = false,
        ClipsDescendants = true,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 3,
    }, UI.body) :: TextBox
    local searchStroke = UI.addStroke(UI.search, Const.UI_COLORS.border, 1, 0)
    UI.create("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, UI.search)

    Utils.trackConn(UI.search.Focused:Connect(function()
        UI.tween(searchStroke, 0.12, { Color = Const.UI_COLORS.accent })
    end))
    Utils.trackConn(UI.search.FocusLost:Connect(function()
        UI.tween(searchStroke, 0.12, { Color = Const.UI_COLORS.border })
    end))

    UI.list = UI.create("ScrollingFrame", {
        Position = UDim2.fromOffset(12, 170),
        Size = UDim2.new(1, -24, 1, -228),
        BackgroundColor3 = Const.UI_COLORS.panel,
        BackgroundTransparency = 0.18,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Const.UI_COLORS.subAccent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ZIndex = 3,
    }, UI.body) :: ScrollingFrame
    UI.addStroke(UI.list, Const.UI_COLORS.border, 1, 0)
    UI.create("UIPadding", {
        PaddingTop = UDim.new(0, 6),
        PaddingBottom = UDim.new(0, 6),
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6),
    }, UI.list)

    UI.create("UIListLayout", {
        Padding = UDim.new(0, 4),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, UI.list)

    local footer = UI.create("Frame", {
        Position = UDim2.new(0, 12, 1, -48),
        Size = UDim2.new(1, -24, 0, 36),
        BackgroundTransparency = 1,
        ZIndex = 3,
    }, UI.body) :: Frame

    UI.runBtn = UI.create("TextButton", {
        Size = UDim2.new(0.64, -3, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.green,
        Text = "START HOP",
        TextColor3 = Const.UI_COLORS.bg,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = false,
        ZIndex = 4,
    }, footer) :: TextButton
    UI.addStroke(UI.runBtn, Const.UI_COLORS.borderActive, 1, 0.4)

    local hopNowBtn = UI.create("TextButton", {
        Position = UDim2.new(0.64, 3, 0, 0),
        Size = UDim2.new(0.36, -3, 1, 0),
        BackgroundColor3 = Const.UI_COLORS.surface,
        BackgroundTransparency = 0.08,
        Text = "HOP NOW",
        TextColor3 = Const.UI_COLORS.accent,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = false,
        ZIndex = 4,
    }, footer) :: TextButton
    UI.addStroke(hopNowBtn, Const.UI_COLORS.borderActive, 1, 0)

    Utils.trackConn(hopNowBtn.MouseEnter:Connect(function()
        UI.tween(hopNowBtn, 0.12, { BackgroundColor3 = Const.UI_COLORS.rowHover })
    end))
    Utils.trackConn(hopNowBtn.MouseLeave:Connect(function()
        UI.tween(hopNowBtn, 0.12, { BackgroundColor3 = Const.UI_COLORS.surface })
    end))

    Utils.trackConn(UI.biomeTab.MouseButton1Click:Connect(function() UI.selectTab("BIOMES") end))
    Utils.trackConn(UI.showTab.MouseButton1Click:Connect(function() UI.selectTab("SHOWS") end))
    Utils.trackConn(UI.shopsTab.MouseButton1Click:Connect(function() UI.selectTab("SHOPS") end))
    Utils.trackConn(UI.uselessTab.MouseButton1Click:Connect(function() UI.selectTab("USELESS") end))
    Utils.trackConn(UI.settingsTab.MouseButton1Click:Connect(function() UI.selectTab("SETTINGS") end))

    Utils.trackConn(UI.search:GetPropertyChangedSignal("Text"):Connect(function()
        if State.activeTab == "BIOMES" or State.activeTab == "SHOWS" then
            State.searchText = Utils.norm(UI.search.Text)
            UI.renderListView()
        end
    end))

    Utils.trackConn(minimizeBtn.MouseButton1Click:Connect(function()
        State.minimized = not State.minimized
        minBarV.Visible = State.minimized

        if State.activeSizeTween then
            pcall(function()
                State.activeSizeTween:Cancel()
            end)
            State.activeSizeTween = nil
        end

        if State.minimized then
            UI.body.Visible = false
            State.activeSizeTween = UI.tween(UI.frame, 0.14, { Size = Const.MINI_SIZE })
        else
            State.activeSizeTween = UI.tween(UI.frame, 0.14, { Size = Const.FULL_SIZE })
            task.delay(0.05, function()
                if State.scriptAlive and Utils.isCurrentInstance() and UI.gui.Parent and not State.minimized then
                    UI.body.Visible = true
                end
            end)
        end
    end))

    Utils.trackConn(dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            State.dragging = true
            State.dragStart = input.Position
            State.startPosition = UI.frame.Position
        end
    end))

    Utils.trackConn(Svc.UIS.InputChanged:Connect(function(input)
        if State.dragging and (
            input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch
        ) then
            local delta = input.Position - State.dragStart
            local rawPos = UDim2.fromOffset(
                State.startPosition.X.Offset + delta.X,
                State.startPosition.Y.Offset + delta.Y
            )
            UI.frame.Position = UI.clampWindowPosition(rawPos)
        end
    end))

    Utils.trackConn(Svc.UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            State.dragging = false
        end
    end))

    Utils.trackConn(UI.runBtn.MouseButton1Click:Connect(function()
        if not cfg.running and Storage.countSelectedTargets() == 0 then
            UI.updateStatus("Select at least 1 biome or show first", Const.UI_COLORS.red, Const.UI_COLORS.red)
            return
        end

        cfg.running = not cfg.running
        State.alertedTarget = nil

        if cfg.running then
            Utils.armQueueOnTeleport(true)
            State.joinedAt = os.clock()
            if State.currentBiome and not Engine.isShowActive() then
                State.biomeDetectedAt = os.clock()
            end
            State.nextHopAt = 0
            UI.frameStroke.Color = Const.UI_COLORS.borderActive
            UI.topAccentLine.BackgroundColor3 = Const.UI_COLORS.accent
        end
        Storage.save()
        UI.refreshRunButton()
        Net.enqueueSessionSync()
    end))

    Utils.trackConn(hopNowBtn.MouseButton1Click:Connect(function()
        State.hopping = false
        State.nextHopAt = 0
        Utils.armQueueOnTeleport(true)
        task.spawn(function()
            if State.scriptAlive and Utils.isCurrentInstance() then
                Engine.triggerHop(true)
            end
        end)
    end))

    Utils.trackConn(UI.gui.Destroying:Connect(function()
        State.scriptAlive = false
        if State.activeSizeTween then
            pcall(function()
                State.activeSizeTween:Cancel()
            end)
            State.activeSizeTween = nil
        end
        for tw in pairs(State.activeTweens) do
            pcall(function()
                tw:Cancel()
            end)
            State.activeTweens[tw] = nil
        end
        for _, conn in ipairs(State.connections) do
            pcall(function()
                conn:Disconnect()
            end)
        end
        table.clear(State.connections)
    end))
end

-- =========================================================
-- MAIN LOOP (LIVE UI REFRESH + SHOW LOCK + SAFE MONEY)
-- =========================================================

function Engine.runMainLoop()
    local prevHops = Utils.clampSafeInt(Utils.toSafeNumber(session.hops, 0) or 0, 0, Const.MAX_SAFE_INT)
    if session.lastJobId ~= "" and session.lastJobId ~= game.JobId then
        session.hops = Utils.clampSafeInt(prevHops + 1, 0, Const.MAX_SAFE_INT)
    end
    session.lastJobId = game.JobId
    Storage.saveSession()
    Net.enqueueSessionSync()

    UI.ensureGuiMounted()
    UI.updateTargetCounter()
    UI.selectTab("BIOMES")
    UI.refreshRunButton()

    local lastLiveUiRefresh = 0

    while State.scriptAlive and Utils.isCurrentInstance() and UI.gui and UI.gui.Parent do
        task.wait(0.5)
        if not State.scriptAlive or not Utils.isCurrentInstance() or not UI.gui.Parent then
            break
        end

        UI.ensureGuiMounted()
        Utils.armQueueOnTeleport(false)
        Engine.tryAutoSkip()

        if State.hopping and (os.clock() - State.hopStartedAt > 6) then
            State.hopping = false
            State.nextHopAt = 0
            Utils.armQueueOnTeleport(true)
        end

        local uiStateChanged = false
        local showOn = Engine.isShowActive()
        if showOn then
            local hadBiome = State.currentBiome ~= nil
            Engine.lockBiomeDuringShow()
            if hadBiome then
                uiStateChanged = true
            end
        else
            local ok, biome = pcall(Engine.getBiome)
            if not ok then
                biome = nil
            end

            if biome and biome ~= State.currentBiome then
                State.currentBiome = biome
                State.biomeDetectedAt = os.clock()
                State.alertedTarget = nil
                Engine.recordBiomeInSession(biome)
                Net.enqueueSessionSync()
                uiStateChanged = true
            end
        end

        local prevMoney = State.lastMoney
        pcall(Engine.getPlayerMoney)
        if State.lastMoney ~= prevMoney then
            uiStateChanged = true
            if State.activeTab == "SHOPS" then
                pcall(function()
                    UI.search.PlaceholderText = ("Balance: %s  |  Min Limit: %s"):format(Utils.formatMoney(State.lastMoney), Utils.formatMoney(cfg.shopMinMoney))
                end)
            end
        end

        local shopOk, foundShops = pcall(Engine.scanActiveShops)
        if shopOk and type(foundShops) == "table" then
            local shopChanged = false
            for _, shopDef in ipairs(Const.KNOWN_SHOPS) do
                local isPresent = foundShops[shopDef.key] == true
                if isPresent and not State.currentShops[shopDef.key] then
                    State.currentShops[shopDef.key] = true
                    shopChanged = true
                    if Engine.recordShopInSession(shopDef.key, shopDef.label) then
                        Net.enqueueSessionSync()
                    end
                    if shopDef.key == "MARI" or shopDef.key == "JESTER" then
                        Engine.handleMerchantVisit(shopDef.key, shopDef.label)
                    end
                elseif not isPresent and State.currentShops[shopDef.key] then
                    State.currentShops[shopDef.key] = nil
                    shopChanged = true
                end
            end
            if shopChanged then
                uiStateChanged = true
            end
        end

        local activeShowStr = State.currentShow
        if activeShowStr and showOn then
            if Engine.recordShowInSession(activeShowStr) then
                Net.enqueueSessionSync()
                uiStateChanged = true
            end
        elseif activeShowStr and not showOn then
            State.currentShow = nil
            State.showEndsAt = nil
            uiStateChanged = true
        end

        local activeBiomeForCheck = State.currentBiome
        local targetBiome = (not showOn)
            and activeBiomeForCheck ~= nil
            and cfg.sel["B:" .. activeBiomeForCheck] == true

        local currentShowNormalized = activeShowStr and Utils.norm(activeShowStr) or ""
        local targetShow = showOn
            and currentShowNormalized ~= ""
            and cfg.sel["S:" .. currentShowNormalized] == true

        if showOn then
            UI.biomeInfo.Text = "Locked (Ado Show)"
            UI.biomeInfo.TextColor3 = Const.UI_COLORS.amber
        elseif activeBiomeForCheck then
            UI.biomeInfo.Text = State.DISPLAY_BIOME[activeBiomeForCheck] or activeBiomeForCheck
            UI.biomeInfo.TextColor3 = targetBiome and Const.UI_COLORS.green or Const.UI_COLORS.text
        else
            UI.biomeInfo.Text = "Waiting for HUD..."
            UI.biomeInfo.TextColor3 = Const.UI_COLORS.amber
        end

        local activeMerchants = {}
        if State.currentShops["MARI"] then
            activeMerchants[#activeMerchants + 1] = "Mari"
        end
        if State.currentShops["JESTER"] then
            activeMerchants[#activeMerchants + 1] = "Jester"
        end

        local moneyStr = Utils.formatMoney(State.lastMoney)
        if #activeMerchants > 0 then
            UI.showInfo.Text = ("%s • %s"):format(table.concat(activeMerchants, "+"), moneyStr)
            UI.showInfo.TextColor3 = Const.UI_COLORS.green
        else
            UI.showInfo.Text = moneyStr
            UI.showInfo.TextColor3 = (Utils.isFiniteNumber(State.lastMoney) and State.lastMoney > 0) and Const.UI_COLORS.accent or Const.UI_COLORS.muted
        end

        if State.hopping or State.shopBusy then
            -- Waiting for teleport or merchant UI action
        elseif Storage.countSelectedTargets() == 0 then
            UI.updateStatus("Select target biomes or shows, then click START HOP", Const.UI_COLORS.amber, Const.UI_COLORS.border)
        elseif not cfg.running then
            UI.updateStatus("Ready • Click START HOP to begin", Const.UI_COLORS.muted, Const.UI_COLORS.border)
        elseif targetBiome or targetShow then
            local showDisplayName = activeShowStr and (State.DISPLAY_SHOW[currentShowNormalized] or activeShowStr) or ""
            local biomeDisplayName = activeBiomeForCheck and (State.DISPLAY_BIOME[activeBiomeForCheck] or activeBiomeForCheck) or ""
            local targetName = targetShow and showDisplayName or biomeDisplayName
            local reason = targetShow
                and ("Show: " .. targetName)
                or ("Biome: " .. targetName)

            UI.updateStatus("TARGET FOUND  •  " .. reason, Const.UI_COLORS.green, Const.UI_COLORS.green)
            UI.frameStroke.Color = Const.UI_COLORS.green
            UI.topAccentLine.BackgroundColor3 = Const.UI_COLORS.green

            if State.alertedTarget ~= reason then
                State.alertedTarget = reason
                Utils.playAlertSound()
                Net.enqueueSessionSync()

                if Utils.normalizeBaseWebhookUrl(cfg.webhook) ~= "" then
                    task.spawn(function()
                        if State.scriptAlive and Utils.isCurrentInstance() then
                            Net.sendDiscordWebhook(
                                targetShow and "Target Ado Show Active" or "Target Biome Found",
                                ("**%s** is active in the current server."):format(targetName),
                                4776074,
                                true
                            )
                        end
                    end)
                end
            end
        elseif (not activeBiomeForCheck and not showOn) and (os.clock() - State.joinedAt < Const.HUD_FAILSAFE_TIMEOUT) then
            local waited = math.floor(os.clock() - State.joinedAt)
            UI.updateStatus(("Waiting for biome HUD before hopping (%ds)..."):format(waited), Const.UI_COLORS.amber, Const.UI_COLORS.amber)
        else
            UI.frameStroke.Color = Const.UI_COLORS.borderActive
            UI.topAccentLine.BackgroundColor3 = Const.UI_COLORS.accent

            local baseAnchor = State.biomeDetectedAt or State.joinedAt
            local checkDeadline = math.max(baseAnchor + math.max(Const.GRACE, cfg.hopDelay), State.nextHopAt)
            local waitLeft = math.max(0, math.ceil(checkDeadline - os.clock()))

            if waitLeft > 0 then
                local bLabel = showOn
                    and ("Show: " .. (activeShowStr and (State.DISPLAY_SHOW[currentShowNormalized] or activeShowStr) or "Show"))
                    or (activeBiomeForCheck and (State.DISPLAY_BIOME[activeBiomeForCheck] or activeBiomeForCheck) or "HUD Timeout")
                local statusColor = (os.clock() - baseAnchor < Const.GRACE) and Const.UI_COLORS.amber or Const.UI_COLORS.muted
                UI.updateStatus(("%s  •  hopping in %ds"):format(bLabel, waitLeft), statusColor, Const.UI_COLORS.border)
            else
                task.spawn(function()
                    if State.scriptAlive and Utils.isCurrentInstance() then
                        Engine.triggerHop(false)
                    end
                end)
            end
        end

        if not State.minimized and UI.body.Visible and (uiStateChanged or (os.clock() - lastLiveUiRefresh >= 1.5)) then
            local focusedBox = Svc.UIS:GetFocusedTextBox()
            if not focusedBox or not focusedBox:IsDescendantOf(UI.list) then
                lastLiveUiRefresh = os.clock()
                UI.renderListView()
            end
        end
    end
end

-- =========================================================
-- BOOTSTRAP
-- =========================================================

Storage.init()
Engine.initAdoListener()
Engine.bindTeleportEvents()
UI.build()
Engine.runMainLoop()
