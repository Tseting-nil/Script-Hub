-- Z日行動 (Zombie Ops) 大廳腳本 · ReGui · 中英雙語 · RightShift 顯示/隱藏
-- 大廳 PlaceId 137591092988284；功能：自動修練 / 重生 / 每日與任務獎勵 / 活動獎勵 / 開箱 / 自動化開局
-- 修練走 Gym 自己的 onInput（遊戲處理封包與頻率），找不到時自行以 1 秒 6 下送 "Click"

local print, warn
do
    local function appendLog(level, ...)
        local n = select("#", ...)
        local parts = table.create(n)
        for i = 1, n do
            parts[i] = tostring(select(i, ...))
        end
        local line = string.format("[%s][%s] %s", os.date("%H:%M:%S"), level, table.concat(parts, " "))
        local g = (type(getgenv) == "function") and getgenv() or nil
        if type(g) == "table" then
            if type(g.log) ~= "table" then
                g.log = {}
            end
            local buf = g.log
            buf[#buf + 1] = line
            if #buf > 500 then
                table.remove(buf, 1)
            end
        end
    end
    print = function(...) appendLog("INFO", ...) end
    warn = function(...) appendLog("WARN", ...) end
end

if typeof(gethui) ~= "function" then return end
local _okHui, _hui = pcall(function() return gethui() end)
if not _okHui or not _hui then return end

-- 傳送佇列：傳送後重跑 keysystem；與 ZombieOps.lua 共用 _ZO_TPQueued，佇列只留一筆
do
    local TP_CODE = "loadstring(game:HttpGet('https://raw.githubusercontent.com/Tseting-nil/Script-Hub/refs/heads/main/keysystem.lua'))()"
    local queueFn = queue_on_teleport or queueonteleport
        or (type(syn) == "table" and syn.queue_on_teleport)
        or (type(fluxus) == "table" and fluxus.queue_on_teleport)
    local clearFn = clear_teleport_queue or clearteleportqueue
        or (type(syn) == "table" and syn.clear_teleport_queue)
    local env = getgenv()
    if typeof(queueFn) == "function" and not env._ZO_TPQueued then
        if typeof(clearFn) == "function" then
            pcall(clearFn)
            env._ZO_TPQueued = nil
        end
        if not env._ZO_TPQueued then
            local ok = pcall(queueFn, TP_CODE)
            if ok then env._ZO_TPQueued = true end
        end
    end
end

local messageShown = false

-- 服務與初始化
local Players = game:GetService("Players")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer

-- 防掛機系統
LocalPlayer.Idled:Connect(function()
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())

	if not messageShown then
		--print("【系統】防掛機已觸發")
		messageShown = true
	end
end)

-- 下載文字：先試 game:HttpGet（只收字串），再退回執行器 request。
-- 經密鑰系統載入時（clonefunction(loadstring) 編譯的環境）game:HttpGet 會回傳 Instance，不能直接用
local function httpGet(url)
    local okG, body = pcall(function() return game:HttpGet(url) end)
    if okG and type(body) == "string" then return body end
    local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
        or (type(syn) == "table" and syn.request) or (type(fluxus) == "table" and fluxus.request)
    if req then
        local okR, res = pcall(req, { Url = url, Method = "GET" })
        if okR and type(res) == "table" and type(res.Body) == "string" then
            local code = tonumber(res.StatusCode)
            if code == nil or (code >= 200 and code < 300) then return res.Body end
        end
    end
    error("HTTP GET failed: " .. tostring(url))
end

local REGUI_URL = "https://gist.githubusercontent.com/Tseting-nil/169b7303e1418cb301bad5ab427e9351/raw/372563922422a685b9b10a8b9c65256107ce4b23/GUI:ReGui"
local okUi, ReGui = pcall(function()
    local fn = loadstring(httpGet(REGUI_URL))
    return fn and fn()
end)
if not okUi or type(ReGui) ~= "table" then
    warn("[ZOL] ReGui 下載 / 執行失敗: " .. tostring(ReGui))
    ReGui = nil
end

local Players     = game:GetService("Players")
local RunSvc      = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local RS          = game:GetService("ReplicatedStorage")
local UIS         = game:GetService("UserInputService")
local LP         = Players.LocalPlayer

-- ═══ 重複注入守衛 ═══
if getgenv()._ZOL and getgenv()._ZOL.Unload then pcall(getgenv()._ZOL.Unload) end
getgenv()._ZOL = {}

-- ═══ UI 執行緒 ═══
-- 必須在 require 遊戲模組前開出：傳送後先 require 會讓本執行緒降權，建介面失敗。
-- 介面一律 runOnUi(fn) 交給它；建好設 _ZOL.UiReady，傳送保險據此判斷是否重載
local UiQ = { tasks = {}, stop = false }
local function runOnUi(fn)
    table.insert(UiQ.tasks, fn)
end
task.spawn(function()
    while not UiQ.stop do
        local list = UiQ.tasks
        if #list > 0 then
            UiQ.tasks = {}
            for _, fn in ipairs(list) do
                local okT, errT = pcall(fn)
                if not okT then warn("[ZOL] UI task: " .. tostring(errT)) end
            end
        end
        task.wait(0.1)
    end
end)

-- ═══ 除錯日誌（只寫 UI Console）═══
local dbgLines, dbgConsole = {}, nil
local dbgPending = {}
local function dlog(...)
    local c = getgenv().ZOLConfig
    if not (c and c.DebugLog) then return end
    local parts = table.pack(...)
    for i = 1, parts.n do parts[i] = tostring(parts[i]) end
    local line = os.date("%H:%M:%S") .. "  " .. table.concat(parts, " ", 1, parts.n)
    dbgLines[#dbgLines + 1] = line
    if #dbgLines > 300 then table.remove(dbgLines, 1) end
    -- 先排入佇列，由 UI 執行緒寫入（呼叫端可能已降權）
    dbgPending[#dbgPending + 1] = line
    if #dbgPending > 300 then table.remove(dbgPending, 1) end
end

-- ═══ i18n ═══
local currentLang = "zh"
pcall(function()
	local path = "Tsetingnil_script/keysystem.json"
	if isfile and isfile(path) and readfile then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, readfile(path))
		local sl = ok and type(data) == "table" and (data.script_language or data.language) or nil
		if sl then
			sl = tostring(sl):lower()
			if sl:find("chinese") or sl:find("zh") then
				currentLang = "zh"
        task.spawn(function()
          pcall(loadstring(game:HttpGet("https://raw.githubusercontent.com/Tseting-nil/Script-Hub/refs/heads/main/Zombie%20Ops/ZombieOps_ZhTW.luau")))
        end)
			elseif sl:find("english") or sl:find("en") then
				currentLang = "en"
			end
		end
	end
end)

local i18n = {
    ["zh-tw"] = {
        TabTrain = "修練", TabSettings = "設定",
        SecTrain = "自動修練", EnableTrain = "啟用自動點擊修練", GoTrain = "去修練",
        ClickRate = "每秒點擊數",
        SecRebirth = "自動重生", EnableRebirth = "啟用自動重生",
        EnableRushAd = "自動領取免費力量衝刺 (+10X，需加入群組)",
        TabRewards = "獎勵 / 箱子",
        SecDaily = "每日登入獎勵", EnableDaily = "自動領取每日登入獎勵",
        SecQuests = "每日 / 每週 / 公會任務", EnableQuests = "自動領取已完成的任務 / 公會任務獎勵",
        SecEvent = "限時活動", EnableEventQuests = "自動領取活動任務獎勵", EnableEventTrack = "自動領取活動獎勵軌道 (REWARD TRACK)",
        SecCrates = "自動開箱", EnableCrates = "自動開啟已持有的箱子",
        CrateInterval = "每次開箱間隔",
        CrateTiers = "要開啟的箱子種類",
        ColCrate = "箱子", ColHeld = "持有", ColOpen = "開啟", CrateTotal = "持有箱子總數：",
        CrateStandard = "Standard 標準箱", CrateMilitary = "Military 軍用箱", CratePrototype = "Prototype 原型箱",
        CrateMutagen = "Mutagen 突變箱", CrateMythic = "Mythic 神話箱",
        Configuration = "配置儲存與載入", AutoLoadConfig = "自動載入配置",
        AutoSaveConfig = "自動儲存配置", ConfigAutoSaved = "[ZOL] 已自動儲存配置",
        DebugLog = "除錯日誌 (只顯示於下方 Console)",
        SaveConfig = "儲存配置", LoadConfig = "載入配置", Unload = "卸載腳本",
        SecGauntlet = "無盡模式掛機 (THE GAUNTLET)", EnableGauntlet = "回到大廳自動開下一局",
        GauntletMode = "開局方式", GauntletSolo = "單人 (PLAY SOLO)", GauntletQueue = "排隊配對 (JOIN QUEUE)",
        GauntletWave = "目標波次 (級距 5，任務端守住後離開)", GauntletStartDelay = "確認倒數 (秒，結束自動開局)",
        FarmDlgTitle = "Z日行動 無盡模式掛機", FarmDlgDesc = "即將自動開始 THE GAUNTLET\n%s · 守住第 %d 波後離開重開",
        FarmDlgHint = "倒數結束將自動開局；取消會關閉掛機", FarmDlgConfirm = "確認", FarmDlgCancel = "取消",
        FarmCancelled = "[Gauntlet] 使用者取消，已關閉無盡模式掛機（回大廳不再自動開局）",
        SecAutomation = "自動化", AutoMode = "回大廳自動開局", AutoOff = "關閉",
        AutoGauntlet = "無盡模式 (THE GAUNTLET)", AutoRaid = "突襲 (RAID)", AutoConquest = "征服模式 (CONQUEST)",
        AutoDescent = "下潛模式 (THE DESCENT)", DescentMode = "下潛開局方式", DescentSolo = "單人 (PLAY SOLO)", DescentQueue = "多人 (PLAY WITH OTHER PLAYERS)",
        DescentStart = "起始樓層", DescentStartAuto = "自動（最高檢查點）", DescentStartFloor = "第 %d 層", DescentLockedTag = " (未解鎖)",
        DescentFloor = "目標樓層",
        DescentDlgTitle = "Z日行動 下潛掛機", DescentDlgDesc = "即將自動開始 THE DESCENT\n%s · 從第 %d 層開始，通過第 %d 層後離開",
        DescentCancelled = "[Descent] 使用者取消，已關閉下潛掛機（回大廳不再自動開局）",
        DescentClosed = "[Descent] 下潛模式目前沒有開放，已攔截開局",
        RaidKind = "突襲種類", RaidDaily = "每日突襲 (DAILY RAID)", RaidHoliday = "節日突襲 (HOLIDAY RAID)", RaidClosedTag = " (未開放)",
        RaidNotOpen = "[Raid] 節日突襲目前沒有開放，已攔截開局；請改選每日突襲",
        RaidLevel = "突襲難度", RaidNightmare = "NIGHTMARE", RaidExtinction = "EXTINCTION (需等級 15)",
        RaidDlgTitle = "Z日行動 突襲掛機", RaidDlgDesc = "即將自動加入%s\n難度 %s · 任務端走進據點、結算自動 REPLAY",
        RaidCancelled = "[Raid] 使用者取消，已關閉突襲掛機（回大廳不再自動加入）",
        ConquestMap = "征服地圖", ConquestMapAuto = "自動（優先開放地圖）", ConquestLevel = "征服難度",
        ConquestMapLockedTag = " (未開放)", ConquestNotOpen = "[Conquest] 所選地圖尚未開放或戰區未開啟，已攔截開局",
        ConquestDlgTitle = "Z日行動 征服掛機", ConquestDlgDesc = "即將自動加入征服模式\n地圖 %s · 難度 %s",
        ConquestCancelled = "[Conquest] 使用者取消，已關閉征服掛機（回大廳不再自動加入）",
        AutoStart = "開始", AutoSave = "儲存", AutoEnable = "啟用自動化（總開關）",
        AutoSaved = "[自動化] 已儲存到 ", AutoSaveFailed = "[自動化] 儲存失敗",
        AutoNeedMode = "[自動化] 請先在下拉選單選擇模式", AutoStarting = "[自動化] 立即開局：",
        AutoNotLobby = "[自動化] 目前不在大廳，無法開局",
        SecImplantAuto = "植入物自動處理", ImplantAutoSell = "背包超量時自動賣出低分植入物（不可復原）",
        ImplantAutoLock = "自動鎖定高分植入物", ImplantAutoOpen = "自動開啟已持有的植入物箱",
        ImplantMaxBag = "背包保留件數（超過才賣）",
        SecImplantRule = "賣出規則", ImplantKeepScore = "幾分以上一律保留", ImplantLockScore = "幾分以上自動鎖定",
        ImplantKeepBest = "每種特效保留最高分幾件",
        ImplantSell3 = "可賣史詩", ImplantSell4 = "可賣傳奇", ImplantSell5 = "可賣神話",
        SecImplantStats = "想要的副詞條（其餘只算 4 成分數）",
        ImplantStatDamage = "槍械傷害", ImplantStatFireRate = "射速", ImplantStatHead = "爆頭傷害", ImplantStatMag = "彈匣容量",
        ImplantStatReload = "換彈速度", ImplantStatHealth = "最大生命", ImplantStatArmor = "受傷減免", ImplantStatAbility = "Q 冷卻",
        ImplantStatUltimate = "E 充能", ImplantStatGadget = "道具充能", ImplantStatSpeed = "移動速度",
        SecImplantList = "預覽（分數低到高）", ImplantSellNow = "賣出清單上所有可賣的",
        ImplantSummary = "背包 %d/%d · 可賣 %d 件（+%d）", ImplantNoData = "讀不到植入物資料，功能停用",
        ImplantChanged = "遊戲的植入物模組已更新，賣出暫停，請先更新腳本",
        ImplantConfirm = "5 秒內再按一次確認：賣出 %d 件（+%d），不可復原", ImplantNothing = "目前沒有可賣的植入物",
        ImplantNotLobby = "不在大廳，已停止", ImplantStopped = "連續 3 次沒有回應，已停止（關閉再開啟可重試）",
        ImplantSold = "已賣出 %d 件", ImplantLocked = "已鎖定 #%d（%d 分）", ImplantOpened = "已開啟 %s 植入物箱",
        KeepUnknown = "未知", KeepOffer = "重鑄待選", KeepLock = "已鎖定", KeepWorn = "使用中", KeepForged = "重鑄過",
        KeepTier = "階級保留", KeepScore = "高分", KeepBest = "同種最佳", SellTag = "可賣",
        LangLabel = "Language / 語言", ThemeLabel = "主題", ConsoleTitle = "Z日行動 大廳 (v1.1)",
        ConfigSaveSuccess = "[ZOL] 配置已儲存 -> ", ConfigWriteFailed = "[ZOL] 寫入失敗: ",
        ConfigLoadSuccess = "[ZOL] 配置載入成功", ConfigAutoBypass = "[ZOL] 自動載入已關閉，略過",
        LoadedSuccess = "[ZOL] 載入完成", UnloadedSuccess = "已卸載",
    },
    ["en-us"] = {
        TabTrain = "Training", TabSettings = "Settings",
        SecTrain = "Auto Training", EnableTrain = "Enable auto-click training", GoTrain = "Go Train",
        ClickRate = "Clicks per second",
        SecRebirth = "Auto Rebirth", EnableRebirth = "Enable auto rebirth",
        EnableRushAd = "Auto-claim free Strength Rush (+10X, group member)",
        TabRewards = "Rewards / Crates",
        SecDaily = "Daily Login Reward", EnableDaily = "Auto-claim daily login reward",
        SecQuests = "Daily / Weekly / Guild Quests", EnableQuests = "Auto-claim completed challenge / guild quest rewards",
        SecEvent = "Limited-time event", EnableEventQuests = "Auto-claim event quest rewards", EnableEventTrack = "Auto-claim event reward track",
        SecCrates = "Auto Open Crates", EnableCrates = "Auto-open crates you hold",
        CrateInterval = "Delay between crates",
        CrateTiers = "Crate types to open",
        ColCrate = "Crate", ColHeld = "Held", ColOpen = "Open", CrateTotal = "Total crates held: ",
        CrateStandard = "Standard crate", CrateMilitary = "Military crate", CratePrototype = "Prototype crate",
        CrateMutagen = "Mutagen crate", CrateMythic = "Mythic crate",
        Configuration = "Configuration", AutoLoadConfig = "Auto Load Config",
        AutoSaveConfig = "Auto Save Config", ConfigAutoSaved = "[ZOL] Config auto-saved",
        DebugLog = "Debug log (console below only)",
        SaveConfig = "Save Config", LoadConfig = "Load Config", Unload = "Unload Script",
        SecGauntlet = "Endless farm (THE GAUNTLET)", EnableGauntlet = "Start the next run when back in the lobby",
        GauntletMode = "Start via", GauntletSolo = "Solo (PLAY SOLO)", GauntletQueue = "Matchmaking (JOIN QUEUE)",
        GauntletWave = "Target wave (step 5, mission side leaves once held)", GauntletStartDelay = "Confirm countdown (s, then auto start)",
        FarmDlgTitle = "Zombie Ops Gauntlet Farm", FarmDlgDesc = "THE GAUNTLET is about to start\n%s · leave and restart after wave %d",
        FarmDlgHint = "Starts automatically when the countdown ends; Cancel turns the farm off", FarmDlgConfirm = "Confirm", FarmDlgCancel = "Cancel",
        FarmCancelled = "[Gauntlet] Cancelled by user, Gauntlet farm turned off (no auto start in the lobby)",
        SecAutomation = "Automation", AutoMode = "Auto start when back in the lobby", AutoOff = "Off",
        AutoGauntlet = "Endless (THE GAUNTLET)", AutoRaid = "Raid (RAID)", AutoConquest = "Conquest (CONQUEST)",
        AutoDescent = "Descent (THE DESCENT)", DescentMode = "Descent start via", DescentSolo = "Solo (PLAY SOLO)", DescentQueue = "Multiplayer (PLAY WITH OTHER PLAYERS)",
        DescentStart = "Start floor", DescentStartAuto = "Auto (highest checkpoint)", DescentStartFloor = "Floor %d", DescentLockedTag = " (Locked)",
        DescentFloor = "Target floor",
        DescentDlgTitle = "Zombie Ops Descent Farm", DescentDlgDesc = "THE DESCENT is about to start\n%s · from floor %d, leave after floor %d",
        DescentCancelled = "[Descent] Cancelled by user, Descent farm turned off (no auto start in the lobby)",
        DescentClosed = "[Descent] THE DESCENT is not open right now, start blocked",
        RaidKind = "Raid type", RaidDaily = "Daily raid (DAILY RAID)", RaidHoliday = "Holiday raid (HOLIDAY RAID)", RaidClosedTag = " (closed)",
        RaidNotOpen = "[Raid] No holiday raid is open right now, join blocked; pick the daily raid instead",
        RaidLevel = "Raid difficulty", RaidNightmare = "NIGHTMARE", RaidExtinction = "EXTINCTION (level 15)",
        RaidDlgTitle = "Zombie Ops Raid Farm", RaidDlgDesc = "Joining %s\nDifficulty %s · mission side walks to the point, REPLAY on results",
        RaidCancelled = "[Raid] Cancelled by user, Raid farm turned off (no auto join in the lobby)",
        ConquestMap = "Conquest map", ConquestMapAuto = "Auto (open front first)", ConquestLevel = "Conquest difficulty",
        ConquestMapLockedTag = " (Locked)", ConquestNotOpen = "[Conquest] Selected map is locked or war inactive, join blocked",
        ConquestDlgTitle = "Zombie Ops Conquest Farm", ConquestDlgDesc = "Joining Conquest\nMap %s · Difficulty %s",
        ConquestCancelled = "[Conquest] Cancelled by user, Conquest farm turned off (no auto join in the lobby)",
        AutoStart = "Start", AutoSave = "Save", AutoEnable = "Enable automation (master)",
        AutoSaved = "[Automation] Saved to ", AutoSaveFailed = "[Automation] Save failed",
        AutoNeedMode = "[Automation] Pick a mode in the dropdown first", AutoStarting = "[Automation] Starting now: ",
        AutoNotLobby = "[Automation] Not in the lobby, can't start",
        SecImplantAuto = "Implant automation", ImplantAutoSell = "Auto-sell low scores when over the bag limit (permanent)",
        ImplantAutoLock = "Auto-lock high scores", ImplantAutoOpen = "Auto-open implant cases you hold",
        ImplantMaxBag = "Bag size to keep (sells above this)",
        SecImplantRule = "Sell rules", ImplantKeepScore = "Always keep at or above score", ImplantLockScore = "Auto-lock at or above score",
        ImplantKeepBest = "Best copies kept per special",
        ImplantSell3 = "Epic can be sold", ImplantSell4 = "Legendary can be sold", ImplantSell5 = "Mythic can be sold",
        SecImplantStats = "Wanted stat lines (others count 40%)",
        ImplantStatDamage = "Gun damage", ImplantStatFireRate = "Fire rate", ImplantStatHead = "Headshot", ImplantStatMag = "Mag size",
        ImplantStatReload = "Reload", ImplantStatHealth = "Max health", ImplantStatArmor = "Damage taken", ImplantStatAbility = "Q cooldown",
        ImplantStatUltimate = "E charge", ImplantStatGadget = "Gadgets", ImplantStatSpeed = "Move speed",
        SecImplantList = "Preview (lowest score first)", ImplantSellNow = "Sell everything marked sellable",
        ImplantSummary = "Bag %d/%d · %d sellable (+%d)", ImplantNoData = "Can't read implant data, feature disabled",
        ImplantChanged = "The game's implant modules changed; selling is paused until the script is updated",
        ImplantConfirm = "Press again within 5 s: sell %d (+%d), permanent", ImplantNothing = "Nothing to sell",
        ImplantNotLobby = "Not in the lobby, stopped", ImplantStopped = "No response 3 times, stopped (toggle off and on to retry)",
        ImplantSold = "Sold %d", ImplantLocked = "Locked #%d (score %d)", ImplantOpened = "Opened %s implant case",
        KeepUnknown = "unknown", KeepOffer = "reroll pending", KeepLock = "locked", KeepWorn = "worn", KeepForged = "reforged",
        KeepTier = "tier kept", KeepScore = "high score", KeepBest = "best of kind", SellTag = "SELL",
        LangLabel = "Language / 語言", ThemeLabel = "Theme", ConsoleTitle = "Zombie Ops Lobby (v1.1)",
        ConfigSaveSuccess = "[ZOL] Config saved -> ", ConfigWriteFailed = "[ZOL] Write failed: ",
        ConfigLoadSuccess = "[ZOL] Config loaded", ConfigAutoBypass = "[ZOL] Auto load disabled, skipping",
        LoadedSuccess = "[ZOL] Loaded", UnloadedSuccess = "Unloaded",
    },
}

local function t(key)
    local cfg = getgenv().ZOLConfig
    local lang = cfg and cfg.Language or ((currentLang == "en") and "en-us" or "zh-tw")
    local data = i18n[lang] or i18n["zh-tw"]
    return data[key] or key
end

-- ═══ 遊戲模組（唯讀 require；找不到 Gym = 不在大廳，退出）═══
local Client = LP:WaitForChild("PlayerScripts"):WaitForChild("Client", 10)
if not Client or not Client:FindFirstChild("Gym") then return end
-- 任務可能在大廳伺服器原地開局；任務中各功能自行判斷條件，開局只在 ZY_Phase = "Lobby"

-- ═══ 執行器環境檢測與遊戲異動檢測（檔案檢測）═══
local EnvCheck = {}
do
    local function isFn(v)
        return type(v) == "function"
    end

    local function global(name)
        local ok, v = pcall(function()
            return getfenv(0)[name]
        end)
        return ok and v or nil
    end

    local CATALOG = {
        { Id = "getgenv", Label = "getgenv", Test = function()
            return isFn(global("getgenv")) and type(getgenv()) == "table"
        end },
        { Id = "loadstring", Label = "loadstring", Test = function()
            local f = isFn(global("loadstring")) and loadstring("return 1")
            return f ~= nil and f() == 1
        end },
        { Id = "HttpGet", Label = "game:HttpGet / request", Test = function()
            local ok, f = pcall(function()
                return game.HttpGet
            end)
            if ok and f ~= nil then return true end
            local synTbl, fluxTbl = global("syn"), global("fluxus")
            return isFn(global("request")) or isFn(global("http_request"))
                or (type(synTbl) == "table" and isFn(synTbl.request))
                or (type(fluxTbl) == "table" and isFn(fluxTbl.request))
        end },
        { Id = "gethui", Label = "gethui", Test = function()
            return isFn(global("gethui"))
        end },
        { Id = "file", Label = "writefile / readfile / isfile", Test = function()
            if not (isFn(global("writefile")) and isFn(global("readfile")) and isFn(global("isfile"))) then
                return false
            end
            local path = "envcheck_probe.txt"
            local ok = pcall(writefile, path, "ok")
            local same = ok and isfile(path) and readfile(path) == "ok"
            if isFn(global("delfile")) then
                pcall(delfile, path)
            end
            return same
        end },
        { Id = "folder", Label = "makefolder / isfolder", Test = function()
            return isFn(global("makefolder")) and isFn(global("isfolder"))
        end },
        { Id = "debug", Label = "debug.getupvalues / info", Test = function()
            local d = global("debug")
            return type(d) == "table" and isFn(d.getupvalues) and isFn(d.info)
        end },
        { Id = "getscriptbytecode", Label = "getscriptbytecode", Test = function()
            return isFn(global("getscriptbytecode"))
        end },
        { Id = "queue_on_teleport", Label = "queue_on_teleport", Test = function()
            local g = isFn(global("getgenv")) and getgenv() or nil
            local synTbl = global("syn")
            local fluxTbl = global("fluxus")
            return isFn(global("queue_on_teleport"))
                or isFn(global("queueonteleport"))
                or (type(g) == "table" and (isFn(g.queue_on_teleport) or isFn(g.queueonteleport)))
                or (type(synTbl) == "table" and (isFn(synTbl.queue_on_teleport) or isFn(synTbl.queueonteleport)))
                or (type(fluxTbl) == "table" and (isFn(fluxTbl.queue_on_teleport) or isFn(fluxTbl.queueonteleport)))
        end },
    }
    local CATALOG_BY_ID = {}
    for _, c in ipairs(CATALOG) do
        CATALOG_BY_ID[c.Id] = c
    end

    local TEXT = {
        zh = {
            ok = "可用", missing = "缺少", missingReq = "缺少（必要）", available = "%d / %d 項可用",
            tab = "環境", caption = "執行器環境檢測", cannot = "無法執行", close = "關閉",
            cannotBody = "此執行器缺少必要功能，腳本已停止，沒有修改任何遊戲狀態。請改用支援上述必要項目的執行器。",
            notifyBlocked = "執行器缺少必要功能，腳本未執行",
            subtitle = "環境檢測",
        },
        en = {
            ok = "OK", missing = "Missing", missingReq = "MISSING (required)", available = "%d / %d available",
            tab = "Environment", caption = "Executor check", cannot = "Cannot run", close = "Close",
            cannotBody = "This executor lacks a required feature. The script stopped without changing anything in the game. Use an executor that supports the required items above.",
            notifyBlocked = "Missing a required executor feature - script not started",
            subtitle = "Environment check",
        },
    }

    local function executorName()
        local name = "?"
        pcall(function()
            if isFn(global("identifyexecutor")) then
                local n, v = identifyexecutor()
                name = tostring(n) .. (v and (" " .. tostring(v)) or "")
            elseif isFn(global("getexecutorname")) then
                name = tostring(getexecutorname())
            end
        end)
        return name
    end

    local function pick(note, lang)
        if type(note) == "table" then
            return note[lang] or note.zh or note.en
        end
        return note
    end

    function EnvCheck.Run(opts)
        opts = opts or {}
        local lang = opts.Language == "en" and "en" or "zh"
        local envRes = {
            Language = lang,
            Executor = executorName(),
            Checks = {},
            Missing = {},
            Passed = 0,
            Total = 0,
            Blocked = false,
        }
        local function add(id, label, required, test, note)
            local ok, result = pcall(test)
            local pass = ok and result == true
            table.insert(envRes.Checks, { Id = id, Label = label, Required = required, Ok = pass, Note = note })
            envRes.Total = envRes.Total + 1
            if pass then
                envRes.Passed = envRes.Passed + 1
            else
                envRes.Missing[id] = true
                if required then
                    envRes.Blocked = true
                end
            end
        end
        local notes = opts.Notes or {}
        local function fromCatalog(id, required)
            local c = CATALOG_BY_ID[id]
            if not c then return end
            add(c.Id, c.Label, required, c.Test, pick(notes[id], lang) or pick(c.Note, lang))
        end
        for _, id in ipairs(opts.Required or {}) do
            fromCatalog(id, true)
        end
        for _, id in ipairs(opts.Optional or {}) do
            fromCatalog(id, false)
        end
        for _, c in ipairs(opts.Custom or {}) do
            add(c.Id, pick(c.Label, lang) or c.Id, c.Required == true, c.Test, pick(c.Note, lang))
        end
        return envRes
    end

    function EnvCheck.RenderReGui(envRes, canvas)
        local L = TEXT[envRes.Language] or TEXT.zh
        canvas:Separator({ Text = L.caption .. " (" .. envRes.Executor .. " · " .. string.format(L.available, envRes.Passed, envRes.Total) .. ")" })
        local lines = {}
        for _, c in ipairs(envRes.Checks) do
            local state = c.Ok and L.ok or (c.Required and L.missingReq or L.missing)
            lines[#lines + 1] = string.format("[%s] %s%s", state, c.Label,
                (not c.Ok and c.Note) and (" - " .. c.Note) or "")
        end
        canvas:Label({ Text = table.concat(lines, "\n"), TextWrapped = true })
        if envRes.Blocked then
            canvas:Separator({ Text = L.cannot })
            canvas:Label({ Text = L.cannotBody, TextWrapped = true })
        end
    end

    function EnvCheck.ShowBlocked(envRes, opts)
        opts = opts or {}
        local L = TEXT[envRes.Language] or TEXT.zh
        local missingList = {}
        for _, c in ipairs(envRes.Checks) do
            if c.Required and not c.Ok then
                missingList[#missingList + 1] = c.Label
            end
        end
        warn(string.format("[EnvCheck] %s：%s (%s) · %s",
            tostring(opts.Title or "Script"),
            L.notifyBlocked,
            table.concat(missingList, ", "),
            tostring(envRes.Executor)))

        if not ReGui or envRes.Missing.loadstring or envRes.Missing.HttpGet then
            return nil
        end

        runOnUi(function()
            local okWin, win = pcall(function()
                return ReGui:TabsWindow({
                    Title = (opts.Title or "EnvCheck") .. " - " .. L.subtitle,
                    Size = UDim2.fromOffset(540, 380),
                    Theme = "DarkTheme",
                    NoScroll = true,
                })
            end)
            if not okWin or not win then return end
            local tab = win:CreateTab({ Name = L.tab })
            local cv = tab:ScrollingCanvas({ Fill = true })
            EnvCheck.RenderReGui(envRes, cv)
            cv:Button({
                Text = L.close,
                Callback = function()
                    pcall(function() win:Close() end)
                end,
            })
        end)
        return true
    end
end

local envReport = EnvCheck.Run({
    Language = currentLang,
    Required = { "getgenv", "loadstring", "HttpGet", "gethui" },
    Optional = { "file", "folder", "debug", "getscriptbytecode", "queue_on_teleport" },
    Notes = {
        getgenv = { zh = "腳本核心狀態管理與防重複執行", en = "required for script state and cleanup" },
        loadstring = { zh = "無法載入 ReGui 與遠端腳本", en = "cannot load ReGui and remote scripts" },
        HttpGet = { zh = "無法下載 ReGui 與外部資源", en = "cannot fetch ReGui or external resources" },
        gethui = { zh = "無法安全掛載介面", en = "cannot mount UI safely" },
        file = { zh = "無法儲存／載入 lobby.json 與 automation.json", en = "cannot save/load lobby.json or automation.json" },
        folder = { zh = "無法自動建立配置資料夾", en = "cannot create config folders" },
        debug = { zh = "無法讀取 Gym.onInput upvalue（改用退回點擊路徑）", en = "cannot inspect Gym.onInput upvalue (uses fallback clicks)" },
        getscriptbytecode = { zh = "遊戲異動檢測略過腳本雜湊比對（只比對版本與遠程）", en = "game check skips script hash comparison" },
        queue_on_teleport = { zh = "傳送後無法自動重新載入腳本", en = "cannot auto-reload script after teleport" },
    },
})

if envReport.Blocked then
    EnvCheck.ShowBlocked(envReport, {
        Title = currentLang == "en" and "Zombie Ops Lobby" or "Z日行動 大廳",
    })
    UiQ.stop = true
    return
end

-- ═══ TTK 風格 Pre-Load Gate（主要模組雜湊 + 遠程存在性檢測，避免遊戲更新觸發異常）═══
-- 基準雜湊由 FPSGame/user-scripts/ZombieOps/ZombieOps_Dump.luau 產生，人工審查確認安全後填入 BASELINE_HASHES
-- @@GAMECHECK_BASELINE_BEGIN
local EXPECTED_PLACE_ID = 137591092988284
local EXPECTED_PLACE_VERSION = 110
local BASELINE_HASHES = {
    Gym          = "102689:c9be55d3",
    VirtualInput = "1941:692e903b",
    Strength     = "24040:7b33eff3",
    Robux        = "31965:cff6cd86",
    Missions     = "29647:5638b65a",
    Loot         = "7345:686b4a50",
    Rewards      = "7241:9d704ac4",
    Implants     = "24643:6a372fd4",
    ImplantPicker = "142688:4b4418a0",
}
-- @@GAMECHECK_BASELINE_END

-- ═══ 遊戲更新回報 ═══
-- 只有玩家開啟分享，且遊戲版本高於腳本基準時才下載客戶端並送出一次。
-- 客戶端讀取本機儲存的密鑰，建立短期 Session，送出後立即撤銷。
local UpdateReport = (function()
    local CLIENT_URL = "https://gist.githubusercontent.com/Tseting-nil/acf7cf9c2c666cabda0e45bf4954353b/raw/3082535e25d5435dae028bae60fcdf8b06811d6b/ks_v2_client.lua"
    local STATE_PATH = "Tsetingnil_script/ZombieOps/update_report.json"
    local PLACE_ID = "137591092988284"
    local SCENE = "lobby"
    local SHARE_DEFAULT = false
    local RESEND_SECONDS = 6 * 3600   -- 同一版本送達後，這段時間內不重送

    -- 以下 Reporter 取自 Keysystem 的 place_update_reporter.lua，請整段同步
    local Reporter = (function()
        local Reporter = {}

        type Settings = {
            enabled: boolean,
            scene: string,
            baselineVersion: number?, -- 也可由本地預載檢查直接提供
            allowSummary: boolean?,
            placeId: string?,
        }
        type Summary = {
            comparedVersion: number,
            added: number,
            changed: number,
            removed: number,
            failed: number,
            capturedAt: number,
        }
        type Observation = {
            baselineVersion: number?, -- 本地 EXPECTED_PLACE_VERSION，不能用當前版本替代
            criticalChanged: boolean?,
            changed: boolean?,
            incomplete: boolean?,
            diffSummary: Summary?,
        }
        type Sender = ({[string]: any}) -> (boolean, number)
        type Monitor = {
            observe: (Observation?) -> (boolean, string),
            pending: () -> boolean,
            disable: () -> (),
        }

        local function validCount(n: number): boolean
            return type(n) == "number" and n >= 0 and n <= 100000 and n % 1 == 0
        end

        local function summaryOf(s: Summary?, baseline: number): Summary?
            if not s or s.comparedVersion ~= baseline or type(s.capturedAt) ~= "number"
                or math.abs(os.time() - s.capturedAt) > 86400 or s.capturedAt % 1 ~= 0
                or not (validCount(s.added) and validCount(s.changed) and validCount(s.removed) and validCount(s.failed)) then
                return nil
            end
            -- 只複製數量與時間，其他鍵一律不進入請求。
            return {
                comparedVersion = s.comparedVersion,
                added = s.added,
                changed = s.changed,
                removed = s.removed,
                failed = s.failed,
                capturedAt = s.capturedAt,
            }
        end

        function Reporter.new(settings: Settings, send: Sender): Monitor
            local cfg = table.clone(settings)
            local enabled = cfg.enabled == true
            local queued = false
            local pending = false

            local function observe(result: Observation?): (boolean, string)
                if not enabled then return false, "DISABLED" end
                if queued then return false, "ALREADY_QUEUED" end
                local version = game.PlaceVersion
                local place = tostring(game.PlaceId)
                if cfg.placeId and cfg.placeId ~= place then return false, "OTHER_PLACE" end
                local baseline = (result and result.baselineVersion) or cfg.baselineVersion
                if not baseline or baseline <= 0 or baseline % 1 ~= 0 then
                    return false, "MISSING_LOCAL_BASELINE"
                end
                if version <= 0 or version < baseline then
                    return false, "OLD_OR_UNKNOWN_VERSION"
                end
                local reason: string
                if result and result.criticalChanged then
                    reason = "critical"
                elseif result and result.changed then
                    reason = "changed"
                elseif version == baseline then
                    return false, "UNCHANGED"
                elseif result and result.incomplete then
                    reason = "uncertain"
                else
                    reason = "version"
                end
                local event: {[string]: any} = {
                    eventId = string.lower((string.gsub(HttpService:GenerateGUID(false), "-", ""))),
                    ts = os.time(),
                    placeId = place,
                    scene = cfg.scene,
                    baselineVersion = baseline,
                    placeVersion = version,
                    reason = reason,
                }
                if cfg.allowSummary and result then
                    event.diffSummary = summaryOf(result.diffSummary, baseline)
                end
                queued = true
                pending = true
                task.defer(function()
                    if enabled then
                        local ok, success, status = pcall(send, event)
                        if not ok or (not success and (status == 0 or status == 503)) then
                            task.wait(1)
                            if enabled and os.time() - event.ts < 110 then pcall(send, event) end
                        end
                    end
                    pending = false
                end)
                return true, "QUEUED"
            end

            return {
                observe = function(result: Observation?): (boolean, string)
                    local ok, accepted, code = pcall(observe, result)
                    if not ok then return false, "LOCAL_CHECK_ERROR" end
                    return accepted, code
                end,
                pending = function(): boolean return pending end,
                disable = function() enabled = false end,
            }
        end

        return Reporter
    end)()

    local state: { [string]: any } = {}
    pcall(function()
        if isfile(STATE_PATH) then
            local data = HttpService:JSONDecode(readfile(STATE_PATH))
            if type(data) == "table" then state = data end
        end
    end)
    local function save()
        pcall(function()
            for _, p in ipairs({ "Tsetingnil_script", "Tsetingnil_script/ZombieOps" }) do
                if not isfolder(p) then makefolder(p) end
            end
            writefile(STATE_PATH, HttpService:JSONEncode(state))
        end)
    end

    local M = {}
    local started = false

    function M.shared(): boolean
        if state.share == nil then return SHARE_DEFAULT end
        return state.share == true
    end

    function M.setShared(value: boolean)
        state.share = value
        save()
    end

    function M.send(observation: { [string]: any })
        if started or not M.shared() then return end
        if tostring(game.PlaceId) ~= PLACE_ID or game.PlaceVersion <= EXPECTED_PLACE_VERSION then return end
        local reportKey = string.format("%s:%d:%d", PLACE_ID, EXPECTED_PLACE_VERSION, game.PlaceVersion)
        if type(state.sent) ~= "table" then state.sent = {} end
        local last = state.sent[SCENE]
        if type(last) == "table" and last.key == reportKey and os.time() - (tonumber(last.at) or 0) < RESEND_SECONDS then return end
        started = true
        observation.baselineVersion = EXPECTED_PLACE_VERSION
        task.spawn(function()
            local ok, err = pcall(function()
                local KsV2Client = assert(loadstring(httpGet(CLIENT_URL)))()
                -- 固定版客戶端的自動偵測在沒有 syn 的執行器會失敗，必須明確傳入
                local requestFn = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
                    or (type(syn) == "table" and syn.request) or (type(fluxus) == "table" and fluxus.request) or nil
                local client = KsV2Client.new({ placeReports = true, requestFn = requestFn })
                local monitor = client:createSavedKeyReporter(Reporter, {
                    enabled = true, placeId = PLACE_ID, scene = SCENE, allowSummary = true,
                }, function(sent, status, code)
                    if sent then
                        state.sent[SCENE] = { key = reportKey, at = os.time() }
                        save()
                    else
                        warn(string.format("[UpdateReport] 回報失敗 %s %s", tostring(status), tostring(code)))
                    end
                end)
                local queued, why = monitor.observe(observation)
                if not queued then warn("[UpdateReport] 未送出: " .. tostring(why)) end
            end)
            if not ok then warn("[UpdateReport] 客戶端載入失敗: " .. tostring(err)) end
        end)
    end

    return M
end)()

local ZOL_UPDATE_DATE = "2026/12/30"
local PRELOAD_SKIP_PATH = "Tsetingnil_script/ZombieOps/preload_skip.json"
local function readSkipGate()
    local ok, data = pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile(PRELOAD_SKIP_PATH) then
            return HttpService:JSONDecode(readfile(PRELOAD_SKIP_PATH))
        end
        return nil
    end)
    return ok and type(data) == "table" and data.skip == true
end

local function writeSkipGate(val)
    pcall(function()
        if type(writefile) ~= "function" then return end
        if type(makefolder) == "function" and type(isfolder) == "function" then
            for _, p in ipairs({ "Tsetingnil_script", "Tsetingnil_script/ZombieOps" }) do
                if not isfolder(p) then makefolder(p) end
            end
        end
        writefile(PRELOAD_SKIP_PATH, HttpService:JSONEncode({
            skip = val == true,
            updatedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        }))
    end)
end

local changedKeys: { [string]: boolean } = {}   -- 與基準雜湊不同的模組（植入物賣出會看這裡）
local function runPreloadGate()
    if readSkipGate() then
        warn("[ZOLPreloadGate] 已設定跳過遊戲異動檢測（不建議）")
        UpdateReport.send({ incomplete = true })
        return true
    end
    local isZh = (currentLang ~= "en")
    local hasBytecode = typeof(getscriptbytecode) == "function"

    local function fnv1aHex(str)
        local hash = 0x811C9DC5
        local bxor = bit32.bxor
        for i = 1, #str do
            hash = bxor(hash, string.byte(str, i))
            local lo = hash % 65536
            local hi = math.floor(hash / 65536)
            local pLo = lo * 0x0193
            local pHi = hi * 0x0193 + lo * 0x0100 + math.floor(pLo / 65536)
            hash = (pHi % 65536) * 65536 + (pLo % 65536)
        end
        return string.format("%d:%08x", #str, hash)
    end

    local function findBySegments(root, segments)
        local cur = root
        for _, seg in ipairs(segments) do
            if not cur then return nil end
            cur = cur:FindFirstChild(seg)
        end
        return cur
    end

    -- 1. 關鍵與功能模組檢查（僅 FindFirstChild，不額外 require）
    local moduleSpecs = {
        { key = "Gym",          critical = true,  hash = true, root = Client, segs = { "Gym" } },
        { key = "VirtualInput", critical = true,  hash = true, root = Client, segs = { "VirtualInput" } },
        { key = "Strength",     critical = false, hash = true, root = RS,     segs = { "Shared", "Config", "Strength" } },
        { key = "Robux",        critical = false, hash = true, root = RS,     segs = { "Shared", "Config", "Robux" } },
        { key = "Missions",     critical = false, hash = true, root = RS,     segs = { "Shared", "Config", "Missions" } },
        { key = "Loot",         critical = false, hash = true, root = RS,     segs = { "Shared", "Config", "Loot" } },
        { key = "Rewards",      critical = false, hash = true, root = RS,     segs = { "Shared", "Config", "Rewards" } },
        { key = "Implants",     critical = false, hash = true, root = RS,     segs = { "Shared", "Config", "Implants" } },
        { key = "ImplantPicker", critical = false, hash = true, root = Client, segs = { "ImplantPicker" } },
    }

    local missingModules = {}
    local changedModules = {}
    local criticalChanged = false
    local hashFailed = 0
    local hasBaseline = next(BASELINE_HASHES) ~= nil

    for _, spec in ipairs(moduleSpecs) do
        local inst = spec.root and findBySegments(spec.root, spec.segs) or nil
        if not inst then
            missingModules[#missingModules + 1] = spec.key .. (spec.critical and " [CRITICAL]" or "")
            if spec.critical then criticalChanged = true end
        elseif spec.hash and hasBytecode then
            local base = BASELINE_HASHES[spec.key]
            if base then
                local okB, bc = pcall(getscriptbytecode, inst)
                if not okB or type(bc) ~= "string" or #bc == 0 then hashFailed += 1 end
                if okB and type(bc) == "string" and #bc > 0 then
                    local cur = fnv1aHex(bc)
                    if cur ~= base then
                        changedKeys[spec.key] = true
                        if spec.critical then
                            criticalChanged = true
                            changedModules[#changedModules + 1] = string.format("%s (%s -> %s)%s", spec.key, base, cur, isZh and " [關鍵模組已變更!]" or " [CRITICAL CHANGED!]")
                        else
                            changedModules[#changedModules + 1] = string.format("%s (%s -> %s)%s", spec.key, base, cur, isZh and " [功能模組更新]" or " [module updated]")
                        end
                    end
                end
            end
        end
    end

    -- 2. 關鍵遠程存在性檢查
    local remotesFolder = RS:FindFirstChild("Remotes")
    for _, rName in ipairs({ "Gym", "Play", "Raid", "Rewards", "Loot", "Shop", "Guild" }) do
        if not (remotesFolder and remotesFolder:FindFirstChild(rName)) then
            missingModules[#missingModules + 1] = "Remotes." .. rName .. " [CRITICAL]"
            criticalChanged = true
        end
    end

    -- 3. 判斷是否需要彈窗攔截（已由 Client.Gym 確認場景，放寬 PlaceId 不擋）
    local curPlaceId = game.PlaceId
    local curVersion = game.PlaceVersion
    local placeMismatch = false
    local versionMismatch = (EXPECTED_PLACE_VERSION > 0 and curVersion ~= EXPECTED_PLACE_VERSION and curPlaceId == EXPECTED_PLACE_ID)
    local versionConcern = versionMismatch and (not hasBytecode or not hasBaseline)
    local severe = (#missingModules > 0) or criticalChanged or versionConcern
    local hasAnyIssue = severe or (#changedModules > 0)

    local observation = {
        criticalChanged = criticalChanged,
        changed = #changedModules > 0 or #missingModules > 0,
        incomplete = not hasBytecode or not hasBaseline or hashFailed > 0,
        diffSummary = hasBytecode and {
            comparedVersion = EXPECTED_PLACE_VERSION,
            added = 0,
            changed = #changedModules,
            removed = #missingModules,
            failed = hashFailed,
            capturedAt = os.time(),
        } or nil,
    }
    UpdateReport.send(observation)

    if not hasAnyIssue then
        return true
    end

    local gameLines = {}
    if placeMismatch then
        gameLines[#gameLines + 1] = isZh and "[異常] PlaceId 不符（非大廳場景）" or "[ERROR] PlaceId mismatch"
    end
    if versionMismatch then
        gameLines[#gameLines + 1] = string.format(isZh and "[更新] 目前版本 %s，腳本基準 %s" or "[Update] now %s, baseline %s",
            tostring(curVersion), tostring(EXPECTED_PLACE_VERSION))
    elseif EXPECTED_PLACE_VERSION > 0 then
        gameLines[#gameLines + 1] = isZh and "[正常] 遊戲版本與基準相符" or "[OK] Version matches"
    end
    if #missingModules > 0 then
        gameLines[#gameLines + 1] = (isZh and "[缺少] " or "[Missing] ") .. table.concat(missingModules, ", ")
    end
    if criticalChanged then
        gameLines[#gameLines + 1] = isZh and "[警告] 關鍵模組已變更，繼續載入可能失效或觸發遊戲異常，建議取消"
            or "[WARN] Critical modules changed - cancel recommended"
    elseif #changedModules > 0 then
        gameLines[#gameLines + 1] = isZh and "[提示] 僅次要功能模組更新，核心未變動" or "[Info] Non-critical modules updated"
    elseif not hasBaseline then
        gameLines[#gameLines + 1] = isZh and "[提示] 尚未設定雜湊基準，可先執行 ZombieOps_Dump.luau"
            or "[Info] No hash baseline set; run ZombieOps_Dump.luau"
    elseif not hasBytecode then
        gameLines[#gameLines + 1] = isZh and "[略過] 執行器缺少 getscriptbytecode" or "[Skipped] No getscriptbytecode"
    else
        gameLines[#gameLines + 1] = isZh and "[正常] 關鍵模組未變更" or "[OK] Critical modules unchanged"
    end
    if #changedModules > 0 then
        gameLines[#gameLines + 1] = table.concat(changedModules, "\n")
    end

    warn(string.format("[ZOLPreloadGate] v%s (base %s) missing=%d changed=%d critical=%s",
        tostring(curVersion), tostring(EXPECTED_PLACE_VERSION), #missingModules, #changedModules, tostring(criticalChanged)))

    if not ReGui then
        warn("[ZOLPreloadGate] ReGui unavailable")
        return not severe
    end

    local decision = nil
    local uiWin = nil
    local uiFailed = false
    runOnUi(function()
        local okWin, win = pcall(function()
            local W = ReGui:TabsWindow({
                Title = (isZh and "Z日行動 大廳 - 啟動前安全檢測" or "Zombie Ops Lobby - Pre-Load Gate") .. "  ·  " .. ZOL_UPDATE_DATE,
                Size = UDim2.fromOffset(560, 420),
                Theme = "DarkTheme",
                NoScroll = true,
                NoClose = true,
            })
            local tab = W:CreateTab({ Name = isZh and "安全檢測" or "Gate" })
            local cv = tab:ScrollingCanvas({ Fill = true })

            cv:Separator({ Text = isZh and "檢測結果" or "Check Result" })
            cv:Label({
                Text = severe
                    and (isZh and "檢測到遊戲異動或更新，為了帳號安全不得不暫停運行。\n你可以在底下勾選跳過檢測（不建議）。\n你可以直接找 https://tsetingnil.dpdns.org/discord 可以直接找到我，會盡快更新腳本。"
                        or "Game changes or updates detected. Execution was paused for account safety.\nYou can check \"Skip check (not recommended)\" below.\nYou can reach me at https://tsetingnil.dpdns.org/discord and I will update the script as soon as possible.")
                    or (isZh and "檢測到部分非核心模組更新，為了帳號安全已暫停確認。\n你可以在底下勾選跳過檢測（不建議）。\n你可以直接找 https://tsetingnil.dpdns.org/discord 可以直接找到我，會盡快更新腳本。"
                        or "Non-critical module updates detected. Execution was paused for safety.\nYou can check \"Skip check (not recommended)\" below.\nYou can reach me at https://tsetingnil.dpdns.org/discord and I will update the script as soon as possible."),
                TextWrapped = true,
            })
            cv:Label({ Text = table.concat(gameLines, "\n"), TextWrapped = true })

            EnvCheck.RenderReGui(envReport, cv)

            cv:Separator({ Text = isZh and "選擇動作" or "Action" })
            local skipChecked = false
            cv:Checkbox({
                Label = isZh and "跳過檢測（不建議）" or "Skip check (not recommended)",
                Value = false,
                Callback = function(_, v)
                    skipChecked = (v == true)
                    writeSkipGate(skipChecked)
                end,
            })
            cv:Checkbox({
                Label = isZh and "回報遊戲更新給作者（傳送密鑰驗證與版本）" or "Report game update to the author (sends key check and version)",
                Value = UpdateReport.shared(),
                Callback = function(_, v)
                    UpdateReport.setShared(v == true)
                    UpdateReport.send(observation)
                end,
            })
            cv:Button({
                Text = isZh and "取消載入（建議）" or "Cancel (recommended)",
                BackgroundColor3 = severe and Color3.fromRGB(170, 55, 55) or nil,
                Callback = function() decision = "cancel" end,
            })
            cv:Button({
                Text = isZh and "仍要載入（本次）" or "Load anyway",
                BackgroundColor3 = (not severe) and Color3.fromRGB(46, 160, 95) or nil,
                Callback = function()
                    if skipChecked then writeSkipGate(true) end
                    decision = "load"
                end,
            })
            cv:Label({ Text = (isZh and "上次更新：" or "Updated: ") .. ZOL_UPDATE_DATE })
            return W
        end)
        if okWin and win then
            uiWin = win
        else
            uiFailed = true
        end
    end)

    while decision == nil and not uiFailed do
        task.wait(0.05)
    end
    if uiWin then
        runOnUi(function() pcall(function() uiWin:Close() end) end)
    end
    if uiFailed then
        return not severe
    end
    return decision == "load"
end

local okGate, gatePass = pcall(runPreloadGate)
if not okGate or not gatePass then
    UiQ.stop = true
    return
end

local Strength, Robux, VirtualInput, GymRemote = nil, nil, nil, nil
pcall(function() Strength = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Strength")) end)
pcall(function() Robux = require(RS.Shared.Config.Robux) end)
pcall(function() VirtualInput = require(Client.VirtualInput) end)
pcall(function() GymRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Gym", 5) end)

-- 獎勵 / 箱子設定（唯讀）
local RewardsRemote, ShopRemote, LootRemote, GuildRemote, LootCfg, RewardsCfg = nil, nil, nil, nil, nil, nil
local EventRemote, EventsCfg, RobuxRemote = nil, nil, nil
pcall(function()
    local remotes = RS:WaitForChild("Remotes", 5)
    if not remotes then return end
    RewardsRemote = remotes:WaitForChild("Rewards", 5)
    ShopRemote = remotes:WaitForChild("Shop", 5)
    LootRemote = remotes:FindFirstChild("Loot")
    GuildRemote = remotes:FindFirstChild("Guild")
    EventRemote = remotes:FindFirstChild("Event")
    RobuxRemote = remotes:FindFirstChild("Robux")
end)
pcall(function() LootCfg = require(RS.Shared.Config.Loot) end)
pcall(function() RewardsCfg = require(RS.Shared.Config.Rewards) end)
pcall(function() EventsCfg = require(RS.Shared.Config.Events) end)

local MAX_CLICKS = (Strength and tonumber(Strength.Clicks)) or 6

-- 從 VirtualInput 的 upvalue 找出 Gym 的 onInput：v96 起清單只在 on / hand，舊版也在 press
local gymOnInput = nil
pcall(function()
    local getUps = (debug :: any).getupvalues   -- 執行器擴充
    if not VirtualInput or typeof(getUps) ~= "function" then return end
    for _, key in ipairs({ "on", "press" }) do
        local fn = VirtualInput[key]
        if gymOnInput == nil and type(fn) == "function" then
            for _, v in pairs(getUps(fn)) do
                if type(v) == "table" then
                    for _, f in ipairs(v) do
                        if type(f) == "function" then
                            local src = debug.info(f, "s")
                            if type(src) == "string" and src:sub(-4) == ".Gym" then gymOnInput = f end
                        end
                    end
                end
            end
        end
    end
end)

-- ═══ 設定 ═══
getgenv().ZOLConfig = {
    Language = (currentLang == "en") and "en-us" or "zh-tw",
    TrainEnabled = false, GoTrain = false, ClickRate = MAX_CLICKS, AutoRebirth = false, AutoRushAd = false,
    AutoDaily = false, AutoQuests = false,
    AutoEventQuests = false, AutoEventTrack = false,
    AutoCrates = false, CrateInterval = 2,
    CrateStandard = true, CrateMilitary = true, CratePrototype = true, CrateMutagen = true, CrateMythic = true,
    -- 無盡模式掛機（與任務腳本共用 gauntlet.json）
    GauntletFarm = false, GauntletMode = "Solo", GauntletWave = 30, GauntletStartDelay = 10,
    -- 突襲難度：3 = NIGHTMARE、4 = EXTINCTION
    RaidFarm = false, RaidLevel = 3, RaidKind = "Daily",   -- RaidKind："Daily" 每日 / "Holiday" 節日
    -- 征服模式（大廳入口）：Map = "Auto" 或地圖名，Level = 3 / 4
    ConquestFarm = false, ConquestMap = "Auto", ConquestLevel = 3,
    -- THE DESCENT：DescentStart 0 = 最高檢查點，其他 = 指定樓層
    DescentFarm = false, DescentMode = "Solo", DescentStart = 0, DescentFloor = 50,
    -- 總開關 + 模式；GauntletFarm / RaidFarm / ConquestFarm / DescentFarm 由兩者推導
    AutoEnabled = false, AutoMode = "Off",
    -- 植入物：賣出不可復原，全部預設關閉
    ImplantAutoSell = false, ImplantAutoLock = false, ImplantAutoOpen = false,
    ImplantMaxBag = 45, ImplantKeepScore = 65, ImplantLockScore = 80, ImplantKeepBest = 2,
    ImplantSell3 = true, ImplantSell4 = true, ImplantSell5 = false,
    ImplantStatDamage = true, ImplantStatFireRate = true, ImplantStatHead = true, ImplantStatMag = true,
    ImplantStatReload = false, ImplantStatHealth = false, ImplantStatArmor = false, ImplantStatAbility = false,
    ImplantStatUltimate = false, ImplantStatGadget = false, ImplantStatSpeed = false,
    Theme = "DarkTheme",
    AutoLoadConfig = true, AutoSaveConfig = false, DebugLog = false,
}
local cfg = getgenv().ZOLConfig
local _unloaded = false

local CONFIG_PATH = "Tsetingnil_script\\ZombieOps\\lobby.json"
local rebuildGUI
local lastSavedJson = nil
local autoSaveAutomation = nil

-- 自動化欄位存在 automation.json，lobby.json 不存不讀
local FARM_KEYS = { GauntletFarm = true, GauntletMode = true, GauntletWave = true, GauntletStartDelay = true,
    RaidFarm = true, RaidLevel = true, RaidKind = true, ConquestFarm = true, ConquestMap = true, ConquestLevel = true,
    DescentFarm = true, DescentMode = true, DescentStart = true, DescentFloor = true,
    AutoEnabled = true, AutoMode = true }

local function encodeConfig()
    local out = {}
    for k, v in pairs(cfg) do
        if not FARM_KEYS[k] then out[k] = v end
    end
    local okJ, json = pcall(HttpService.JSONEncode, HttpService, out)
    return okJ and json or nil
end

local function writeConfigJson(json)
    pcall(function()
        if not isfolder("Tsetingnil_script") then makefolder("Tsetingnil_script") end
        if not isfolder("Tsetingnil_script\\ZombieOps") then makefolder("Tsetingnil_script\\ZombieOps") end
    end)
    local okW, err = pcall(writefile, CONFIG_PATH, json)
    if okW then lastSavedJson = json end
    return okW, err
end

local function saveConfig()
    if autoSaveAutomation then pcall(autoSaveAutomation, true) end
    pcall(function()
        local json = encodeConfig()
        if not json then return end
        local okW, err = writeConfigJson(json)
        dlog(okW and (t("ConfigSaveSuccess") .. CONFIG_PATH) or (t("ConfigWriteFailed") .. tostring(err)))
    end)
end

-- 自動儲存：每 3 秒比對，有變動才寫入（與任務端同步）
local function autoSaveTick()
    if not cfg.AutoSaveConfig then return end
    if autoSaveAutomation then pcall(autoSaveAutomation, false) end
    local json = encodeConfig()
    if not json or json == lastSavedJson then return end
    local okW, err = writeConfigJson(json)
    dlog(okW and t("ConfigAutoSaved") or (t("ConfigWriteFailed") .. tostring(err)))
end

local function loadConfig(isStartup)
    pcall(function()
        if not isfile(CONFIG_PATH) then return end
        local okR, data = pcall(readfile, CONFIG_PATH)
        if not okR then return end
        local okD, tbl = pcall(HttpService.JSONDecode, HttpService, data)
        if not okD or type(tbl) ~= "table" then return end
        if isStartup and tbl.AutoLoadConfig == false then
            cfg.AutoLoadConfig = false
            dlog(t("ConfigAutoBypass"))
            return
        end
        for k, v in pairs(tbl) do
            if cfg[k] ~= nil and not FARM_KEYS[k] and type(v) == type(cfg[k]) then cfg[k] = v end
        end
        lastSavedJson = encodeConfig()
        dlog(t("ConfigLoadSuccess"))
        if not isStartup and rebuildGUI then runOnUi(rebuildGUI) end
    end)
end

pcall(loadConfig, true)
if not lastSavedJson then lastSavedJson = encodeConfig() end
task.spawn(function()
    while not _unloaded do
        task.wait(3)
        if _unloaded then break end
        pcall(autoSaveTick)
    end
end)

-- ═══ 自動化開局 ═══
-- 無盡：Play:FireServer("Solo"/"Queue", 任務鍵, 1)；突襲：Raid:FireServer("Join", 難度, 節日突襲地圖鍵 / nil = 今日突襲)
-- 回大廳後跳確認倒數再開局；仍在大廳每 25 秒重送，最多 5 次
local AUTO_PATH = "Tsetingnil_script\\ZombieOps\\automation.json"
local PlayRemote, TRIALS_KEY = nil, nil
pcall(function() PlayRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Play", 5) end)
-- 每日突襲由伺服器依日期決定，只送難度；節日突襲要另外送地圖鍵
local RaidRemote = nil
pcall(function() RaidRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Raid", 5) end)
local function raidLevel()
    return tonumber(cfg.RaidLevel) == 4 and 4 or 3
end
local function raidKind()
    return cfg.RaidKind == "Holiday" and "Holiday" or "Daily"
end
-- 目前開放的節日突襲 → 地圖鍵, 顯示名稱；沒有開放回傳 nil
-- 條件同遊戲 Rotation.eventRaids，自己讀設定表判斷，不呼叫遊戲函式
local MissionsCfg, CosmeticsCfg = nil, nil
pcall(function() MissionsCfg = require(RS.Shared.Config.Missions) end)
pcall(function() CosmeticsCfg = require(RS.Shared.Config.Cosmetics) end)
local function holidayRaid(): (string?, string?)
    if type(MissionsCfg) ~= "table" or type(EventsCfg) ~= "table" then return nil, nil end
    local events = type(CosmeticsCfg) == "table" and CosmeticsCfg.Events
    local best: string? = nil
    for key, m in pairs(MissionsCfg) do
        if type(m) == "table" and m.Raid and m.Event and not m.Off and m.Live ~= false
            and (tonumber(m.Opens) or 0) <= workspace:GetServerTimeNow() then
            local event = EventsCfg[m.Event]
            local state = type(events) == "table" and events[m.Event]
            if type(event) == "table" and os.time() < (tonumber(event.Ends) or 0)
                and type(state) == "table" and state.Live == true and (best == nil or key < best) then
                best = key
            end
        end
    end
    return best, best and tostring(MissionsCfg[best].Name) or nil
end
-- 征服模式加入（由遠程 Remotes.Conquest:FireServer("Join", level, mapName) 進入）
local ConquestRemote, ConquestCfg = nil, nil
pcall(function() ConquestRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Conquest", 5) end)
pcall(function() ConquestCfg = require(RS.Shared.Config.Conquest) end)
local function conquestLevel()
    return tonumber(cfg.ConquestLevel) == 4 and 4 or 3
end
local function conquestMapList()
    local ok, arc = pcall(function() return ConquestCfg and type(ConquestCfg.arc) == "function" and ConquestCfg.arc() end)
    if ok and type(arc) == "table" and type(arc.Maps) == "table" and #arc.Maps > 0 then
        return arc.Maps
    end
    return { "Millbrook", "Grainworks", "Rivercross", "Halvern" }
end
local function conquestMapState(mapName)
    local cqNode = RS:FindFirstChild("ZY_Conquest")
    if not cqNode then return nil, false end
    if cqNode:GetAttribute("On") == false then return "Off", false end
    for i, m in ipairs(conquestMapList()) do
        if m == mapName then
            local st = cqNode:GetAttribute("State" .. i)
            return st, (st ~= nil and st ~= "Locked")
        end
    end
    return nil, false
end
local function pickConquestMap()
    local maps = conquestMapList()
    local cqNode = RS:FindFirstChild("ZY_Conquest")
    if cqNode and cqNode:GetAttribute("On") == false then
        return nil, "off"
    end
    local chosen = cfg.ConquestMap
    if type(chosen) == "string" and chosen ~= "Auto" then
        for i, m in ipairs(maps) do
            if m == chosen then
                local st = cqNode and cqNode:GetAttribute("State" .. i)
                if st ~= nil and st ~= "Locked" then return m, nil end
                return nil, "locked"
            end
        end
    end
    local bestOpen, bestOpenShare = nil, -1
    local firstUnlocked = nil
    for i, m in ipairs(maps) do
        local st = cqNode and cqNode:GetAttribute("State" .. i)
        if st ~= nil and st ~= "Locked" then
            firstUnlocked = firstUnlocked or m
            if st == "Open" then
                local sh = tonumber(cqNode:GetAttribute("Share" .. i)) or 0
                if sh > bestOpenShare then
                    bestOpen, bestOpenShare = m, sh
                end
            end
        end
    end
    if bestOpen or firstUnlocked then
        return bestOpen or firstUnlocked, nil
    end
    return nil, "none"
end
pcall(function()
    local M = require(RS.Shared.Config.Missions)
    -- 優先 Stadium → THE GAUNTLET → 任一 Trials
    local named, any = nil, nil
    for k, v in pairs(M) do
        if type(v) == "table" and v.Trials == true then
            any = any or k
            if v.Name == "THE GAUNTLET" then named = named or k end
        end
    end
    local st = M.Stadium
    TRIALS_KEY = (type(st) == "table" and st.Trials == true and "Stadium") or named or any
end)

-- THE DESCENT：Play:FireServer("Solo"/"Queue", "Tower", 1, 起始樓層)；起始樓層 nil = 伺服器用最高檢查點。
-- 檢查點每 5 層一個，算法同遊戲 TowerPage（TowerBest = 最佳樓層、TowerFrom = 伺服器指定的續玩樓層）
local Descent = { KEY = "Tower", max = 50, check = 5, busyUntil = 0 }
pcall(function()
    local T = require(RS.Shared.Config.Tower)
    if type(T) == "table" then
        if type(T.Open) == "number" and T.Open >= 5 then Descent.max = T.Open end
        if type(T.Check) == "number" and T.Check >= 1 then Descent.check = T.Check end
    end
end)

function Descent.mode()
    return cfg.DescentMode == "Queue" and "Queue" or "Solo"
end

function Descent.target()
    local v: number = tonumber(cfg.DescentFloor) or 50
    return math.clamp(math.floor(v + 0.5), 1, Descent.max)
end

function Descent.checkpoint(floor: number)
    return math.max(1, floor - floor % Descent.check)
end

function Descent.isOpen()
    local m = type(MissionsCfg) == "table" and MissionsCfg[Descent.KEY]
    return type(m) == "table" and not m.Off and m.Live ~= false
        and (tonumber(m.Opens) or 0) <= workspace:GetServerTimeNow()
end

-- 已解鎖的最高檢查點, 是否已通過全部樓層
function Descent.limit(): (number, boolean)
    local best: number = tonumber(LP:GetAttribute("TowerBest")) or 0
    local from = tonumber(LP:GetAttribute("TowerFrom"))
    local nextFloor = from and math.clamp(from, 1, best + 1) or best + 1
    return Descent.checkpoint(math.min(nextFloor, Descent.max)), best >= Descent.max
end

-- 實際起始樓層, 要送給伺服器的參數；不超過已解鎖檢查點，也不超過目標樓層
function Descent.start(): (number, number?)
    local limit, finished = Descent.limit()
    local want: number = tonumber(cfg.DescentStart) or 0
    local floor = math.min(want > 0 and Descent.checkpoint(want) or limit, limit, Descent.checkpoint(Descent.target()))
    if floor == limit and not finished then return floor, nil end
    return floor, floor
end

-- automation.json：{ [UserId] = { Enabled, Mode, StartDelay, Gauntlet = {...}, Raid = {...}, Conquest = {...}, Descent = {...} } }
local FARM_UID = tostring(LP.UserId)

local function readAutoAll()
    local ok, tbl = pcall(function()
        if not (isfile and isfile(AUTO_PATH)) then return nil end
        return HttpService:JSONDecode(readfile(AUTO_PATH))
    end)
    return (ok and type(tbl) == "table") and tbl or {}
end

local function autoModeOf()
    local m = cfg.AutoMode
    return (m == "Gauntlet" or m == "Raid" or m == "Conquest" or m == "Descent") and m or "Off"
end

-- 由「總開關 + 模式」推導實際生效的掛機旗標
local function applyAutoFlags()
    local on = cfg.AutoEnabled == true
    local m = autoModeOf()
    cfg.GauntletFarm = on and m == "Gauntlet"
    cfg.RaidFarm = on and m == "Raid"
    cfg.ConquestFarm = on and m == "Conquest"
    cfg.DescentFarm = on and m == "Descent"
end

-- 寫入自己這筆（其他帳號的紀錄保留）；回傳是否成功
local function saveAutomation()
    local all = readAutoAll()
    -- 合併寫入：保留任務端負責的欄位
    local rec = type(all[FARM_UID]) == "table" and all[FARM_UID] or {}
    rec.Enabled = cfg.AutoEnabled == true
    rec.Mode = autoModeOf()
    rec.StartDelay = math.clamp(tonumber(cfg.GauntletStartDelay) or 10, 3, 60)
    local g = type(rec.Gauntlet) == "table" and rec.Gauntlet or {}
    g.Mode = cfg.GauntletMode == "Queue" and "Queue" or "Solo"
    g.Wave = math.clamp(math.floor((tonumber(cfg.GauntletWave) or 30) / 5 + 0.5) * 5, 5, 150)
    rec.Gauntlet = g
    local r = type(rec.Raid) == "table" and rec.Raid or {}
    r.Level = raidLevel()
    r.Kind = raidKind()
    rec.Raid = r
    local cq = type(rec.Conquest) == "table" and rec.Conquest or {}
    cq.Map = type(cfg.ConquestMap) == "string" and cfg.ConquestMap or "Auto"
    cq.Level = conquestLevel()
    rec.Conquest = cq
    local ds = type(rec.Descent) == "table" and rec.Descent or {}
    ds.Mode = Descent.mode()
    ds.Start = tonumber(cfg.DescentStart) or 0
    ds.Floor = Descent.target()
    rec.Descent = ds
    all[FARM_UID] = rec
    local okJ, json = pcall(HttpService.JSONEncode, HttpService, all)
    if not okJ then return false end
    local okW = pcall(function()
        if not isfolder("Tsetingnil_script") then makefolder("Tsetingnil_script") end
        if not isfolder("Tsetingnil_script\\ZombieOps") then makefolder("Tsetingnil_script\\ZombieOps") end
        writefile(AUTO_PATH, json)
    end)
    return okW
end

-- 載入自己這筆（腳本啟動時一次；傳送回大廳會重新執行腳本，自然重讀）
local function loadAutomation()
    local rec = readAutoAll()[FARM_UID]
    if type(rec) ~= "table" then return end
    local mode = rec.Mode
    cfg.AutoMode = (mode == "Gauntlet" or mode == "Raid" or mode == "Conquest" or mode == "Descent") and mode or "Off"
    -- 舊紀錄沒有 Enabled：選了模式就視為開啟
    if rec.Enabled ~= nil then cfg.AutoEnabled = rec.Enabled == true else cfg.AutoEnabled = cfg.AutoMode ~= "Off" end
    if tonumber(rec.StartDelay) then cfg.GauntletStartDelay = math.clamp(tonumber(rec.StartDelay) :: number, 3, 60) end
    local g = rec.Gauntlet
    if type(g) == "table" then
        if g.Mode == "Queue" or g.Mode == "Solo" then cfg.GauntletMode = g.Mode end
        if tonumber(g.Wave) then cfg.GauntletWave = tonumber(g.Wave) :: number end
    end
    local r = rec.Raid
    if type(r) == "table" then
        if tonumber(r.Level) then cfg.RaidLevel = tonumber(r.Level) == 4 and 4 or 3 end
        cfg.RaidKind = r.Kind == "Holiday" and "Holiday" or "Daily"   -- 舊紀錄沒有 Kind = 每日
    end
    local cq = rec.Conquest
    if type(cq) == "table" then
        if type(cq.Map) == "string" and cq.Map ~= "" then cfg.ConquestMap = cq.Map end
        if tonumber(cq.Level) then cfg.ConquestLevel = tonumber(cq.Level) == 4 and 4 or 3 end
    end
    local ds = rec.Descent
    if type(ds) == "table" then
        if ds.Mode == "Queue" or ds.Mode == "Solo" then cfg.DescentMode = ds.Mode end
        if tonumber(ds.Start) then cfg.DescentStart = tonumber(ds.Start) :: number end
        if tonumber(ds.Floor) then cfg.DescentFloor = tonumber(ds.Floor) :: number end
    end
end
pcall(loadAutomation)
applyAutoFlags()

local function autoStateSig()
    return string.format("%s|%s|%d|%s|%d|%d|%s|%s|%d|%s|%d|%d",
        tostring(cfg.AutoEnabled == true), autoModeOf(),
        math.clamp(tonumber(cfg.GauntletStartDelay) or 10, 3, 60),
        cfg.GauntletMode == "Queue" and "Queue" or "Solo",
        math.clamp(math.floor((tonumber(cfg.GauntletWave) or 30) / 5 + 0.5) * 5, 5, 150),
        raidLevel(),
        raidKind(),
        tostring(cfg.ConquestMap or "Auto"),
        conquestLevel(),
        Descent.mode(), tonumber(cfg.DescentStart) or 0, Descent.target())
end
local lastSavedAutoSig = autoStateSig()
autoSaveAutomation = function(force)
    local sig = autoStateSig()
    if not force and sig == lastSavedAutoSig then return end
    local ok = saveAutomation()
    if ok then
        lastSavedAutoSig = sig
        if not force then dlog(t("AutoSaved") .. AUTO_PATH) end
    end
end

local farmSentAt, farmTries = 0, 0
local farmStartNow = false
-- 開局是否已「上膛」：只有兩種來源 —— 回到大廳時 automation.json 的 Enabled 為 true（file），或按下「開始」（manual）。
-- 介面上切換下拉 / 總開關不會觸發確認視窗
local farmArmed, farmArmSource = false, nil

-- ═══ 開局確認視窗 ═══
-- 倒數結束自動開局；確認 = 立即開局，取消 = 關閉總開關並存檔
local function showFarmConfirm(seconds)
    local mode = cfg.GauntletMode == "Queue" and t("GauntletQueue") or t("GauntletSolo")
    local curAuto = autoModeOf()
    local isRaid = curAuto == "Raid"
    local isConquest = curAuto == "Conquest"
    local isDescent = curAuto == "Descent"
    local image = "rbxassetid://0"
    pcall(function()
        image = Players:GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
    end)

    local gui = Instance.new("ScreenGui")
    gui.Name = "ZOL_FarmConfirm"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.DisplayOrder = 50
    local old = _hui:FindFirstChild(gui.Name)
    if old then pcall(function() old:Destroy() end) end
    gui.Parent = _hui

    local overlay = Instance.new("Frame")
    overlay.Size = UDim2.fromScale(1, 1)
    overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    overlay.BackgroundTransparency = 0.5
    overlay.BorderSizePixel = 0
    overlay.Parent = gui

    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromOffset(360, 330)
    frame.Position = UDim2.fromScale(0.5, 0.5)
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
    frame.BorderSizePixel = 0
    frame.Parent = overlay
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
    local stroke = Instance.new("UIStroke", frame)
    stroke.Color = Color3.fromRGB(200, 150, 60)
    stroke.Thickness = 1.5

    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 40)
    titleBar.BackgroundColor3 = Color3.fromRGB(140, 95, 30)
    titleBar.BorderSizePixel = 0
    titleBar.Parent = frame
    Instance.new("UICorner", titleBar).CornerRadius = UDim.new(0, 12)
    local titleFix = Instance.new("Frame")
    titleFix.Size = UDim2.new(1, 0, 0, 12)
    titleFix.Position = UDim2.new(0, 0, 1, -12)
    titleFix.BackgroundColor3 = titleBar.BackgroundColor3
    titleFix.BorderSizePixel = 0
    titleFix.Parent = titleBar
    local title = Instance.new("TextLabel")
    title.Size = UDim2.fromScale(1, 1)
    title.BackgroundTransparency = 1
    title.Text = isDescent and t("DescentDlgTitle") or isConquest and t("ConquestDlgTitle") or (isRaid and t("RaidDlgTitle") or t("FarmDlgTitle"))
    title.TextColor3 = Color3.new(1, 1, 1)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16
    title.Parent = titleBar

    local avatar = Instance.new("ImageLabel")
    avatar.Size = UDim2.fromOffset(96, 96)
    avatar.Position = UDim2.new(0.5, 0, 0, 54)
    avatar.AnchorPoint = Vector2.new(0.5, 0)
    avatar.BackgroundColor3 = Color3.fromRGB(45, 48, 58)
    avatar.Image = image
    avatar.Parent = frame
    Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
    local aStroke = Instance.new("UIStroke", avatar)
    aStroke.Color = stroke.Color
    aStroke.Thickness = 2

    local desc = Instance.new("TextLabel")
    desc.Size = UDim2.new(1, -40, 0, 56)
    desc.Position = UDim2.new(0.5, 0, 0, 158)
    desc.AnchorPoint = Vector2.new(0.5, 0)
    desc.BackgroundTransparency = 1
    if isDescent then
        desc.Text = string.format(t("DescentDlgDesc"), t(Descent.mode() == "Queue" and "DescentQueue" or "DescentSolo"), (Descent.start()), Descent.target())
    elseif isConquest then
        desc.Text = string.format(t("ConquestDlgDesc"), tostring(pickConquestMap()), conquestLevel() == 4 and "EXTINCTION" or "NIGHTMARE")
    elseif isRaid then
        local _, holidayName = holidayRaid()
        local raidName = raidKind() == "Holiday" and t("RaidHoliday") .. " " .. tostring(holidayName) or t("RaidDaily")
        desc.Text = string.format(t("RaidDlgDesc"), raidName, raidLevel() == 4 and "EXTINCTION" or "NIGHTMARE")
    else
        desc.Text = string.format(t("FarmDlgDesc"), mode, math.floor((tonumber(cfg.GauntletWave) or 30) / 5 + 0.5) * 5)
    end
    desc.TextColor3 = Color3.fromRGB(230, 230, 235)
    desc.Font = Enum.Font.Gotham
    desc.TextSize = 15
    desc.TextWrapped = true
    desc.Parent = frame

    local hint = Instance.new("TextLabel")
    hint.Size = UDim2.new(1, -40, 0, 18)
    hint.Position = UDim2.new(0.5, 0, 0, 216)
    hint.AnchorPoint = Vector2.new(0.5, 0)
    hint.BackgroundTransparency = 1
    hint.Text = t("FarmDlgHint")
    hint.TextColor3 = Color3.fromRGB(150, 155, 165)
    hint.Font = Enum.Font.Gotham
    hint.TextSize = 12
    hint.Parent = frame

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -32, 0, 44)
    row.Position = UDim2.new(0.5, 0, 1, -20)
    row.AnchorPoint = Vector2.new(0.5, 1)
    row.BackgroundTransparency = 1
    row.Parent = frame
    local layout = Instance.new("UIListLayout", row)
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, 12)

    local function button(text, color, order)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(150, 44)
        b.BackgroundColor3 = color
        b.Text = text
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 15
        b.AutoButtonColor = true
        b.LayoutOrder = order
        b.Parent = row
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        return b
    end
    seconds = math.max(1, math.floor(tonumber(seconds) or 10))
    local okBtn = button(string.format("%s (%d)", t("FarmDlgConfirm"), seconds), Color3.fromRGB(46, 160, 95), 1)
    local noBtn = button(t("FarmDlgCancel"), Color3.fromRGB(90, 95, 110), 2)

    local decided = nil
    okBtn.MouseButton1Click:Connect(function() if decided == nil then decided = "confirm" end end)
    noBtn.MouseButton1Click:Connect(function() if decided == nil then decided = "cancel" end end)

    local deadline = os.clock() + seconds
    while decided == nil do
        if _unloaded or not farmArmed or autoModeOf() == "Off" then decided = "off"; break end
        if farmStartNow then decided = "confirm"; break end
        local left = math.max(0, math.ceil(deadline - os.clock()))
        okBtn.Text = string.format("%s (%d)", t("FarmDlgConfirm"), left)
        if os.clock() >= deadline then decided = "confirm"; break end
        task.wait(0.1)
    end
    pcall(function() gui:Destroy() end)
    return decided
end

-- 大廳判定：ZY_Phase = "Lobby"；沒有 ZY_Phase 時看「無任務 + 有 ShopCounter」
local function inLobbyState()
    local ph = workspace:GetAttribute("ZY_Phase")
    if ph ~= nil then return ph == "Lobby" end
    if workspace:GetAttribute("ZY_Mission") ~= nil then return false end
    return #game:GetService("CollectionService"):GetTagged("ShopCounter") > 0
end

local farmThreadStarted = false
local function startFarmThread()
    if farmThreadStarted then return end
    farmThreadStarted = true
    task.spawn(function()
        -- 每次回到大廳重新計次並跳確認視窗；任務中不送開局
        local wasLobby, firstLoop = false, true
        while not _unloaded do
            task.wait(0.5)
            local lobbyNow = inLobbyState()
            if lobbyNow and not wasLobby then
                -- 回到大廳：直接讀 automation.json 判斷要不要自動開局（不看介面狀態）
                farmTries, farmSentAt = 0, 0
                local rec = readAutoAll()[FARM_UID]
                local fileOn = type(rec) == "table" and rec.Enabled == true and (rec.Mode == "Gauntlet" or rec.Mode == "Raid" or rec.Mode == "Conquest" or rec.Mode == "Descent")
                if fileOn then
                    pcall(loadAutomation)
                    applyAutoFlags()
                    farmArmed, farmArmSource = true, "file"
                    dlog("[自動化] automation.json Enabled = true，自動開局：" .. autoModeOf())
                    if firstLoop == false and rebuildGUI then runOnUi(rebuildGUI) end   -- 原地回大廳：介面同步檔案內容
                else
                    farmArmed, farmArmSource = false, nil
                end
            end
            firstLoop = false
            wasLobby = lobbyNow
            if not lobbyNow then
                farmArmed, farmArmSource = false, nil
                if farmStartNow then farmStartNow = false; dlog(t("AutoNotLobby")) end
                continue
            end
            -- 「開始」按鈕：上膛並重新計次（一樣跳確認視窗）
            if farmStartNow then
                farmStartNow = false
                farmArmed, farmArmSource = true, "manual"
                farmTries, farmSentAt = 0, 0
            end
            local mode = autoModeOf()
            local doGt = farmArmed and mode == "Gauntlet" and PlayRemote ~= nil and TRIALS_KEY ~= nil
            local doRaid = farmArmed and mode == "Raid" and RaidRemote ~= nil
            local doCq = farmArmed and mode == "Conquest" and ConquestRemote ~= nil
            local doDs = farmArmed and mode == "Descent" and PlayRemote ~= nil
            if (doGt or doRaid or doCq or (doDs and os.clock() >= Descent.busyUntil)) and farmTries < 5
                and (farmSentAt == 0 or os.clock() - farmSentAt >= 25) then
                -- 節日突襲沒開放：不跳視窗也不改打別的，直接停下
                if doRaid and raidKind() == "Holiday" and not holidayRaid() then
                    dlog(t("RaidNotOpen"))
                    farmArmed, farmArmSource = false, nil
                    continue
                end
                if doDs and not Descent.isOpen() then
                    dlog(t("DescentClosed"))
                    farmArmed, farmArmSource = false, nil
                    continue
                end
                local tag = doDs and "[Descent]" or doCq and "[Conquest]" or (doRaid and "[Raid]" or "[Gauntlet]")
                if farmTries == 0 then
                    dlog(string.format("%s 跳出確認視窗，%d 秒後自動開局", tag, tonumber(cfg.GauntletStartDelay) or 10))
                    local okD, r = pcall(showFarmConfirm, tonumber(cfg.GauntletStartDelay) or 10)
                    if not okD then
                        dlog(tag .. " 確認視窗建立失敗，直接開局：" .. tostring(r))
                        r = "confirm"
                    end
                    if r == "cancel" then
                        local src = farmArmSource
                        farmArmed, farmArmSource = false, nil
                        if src == "file" then
                            -- 自動開局被取消：關閉總開關並存檔，否則下次回大廳又會自動開局
                            cfg.AutoEnabled = false
                            applyAutoFlags()
                            saveAutomation()
                            if rebuildGUI then runOnUi(rebuildGUI) end
                        end
                        dlog(t(doDs and "DescentCancelled" or doCq and "ConquestCancelled" or (doRaid and "RaidCancelled" or "FarmCancelled")))
                        continue
                    elseif r ~= "confirm" then
                        continue
                    end
                end
                -- 確認視窗期間可能被取消上膛或改模式：重新判斷
                mode = autoModeOf()
                doGt = farmArmed and mode == "Gauntlet" and PlayRemote ~= nil and TRIALS_KEY ~= nil
                doRaid = farmArmed and mode == "Raid" and RaidRemote ~= nil
                doCq = farmArmed and mode == "Conquest" and ConquestRemote ~= nil
                doDs = farmArmed and mode == "Descent" and PlayRemote ~= nil
                farmStartNow = false
                if not (doGt or doRaid or doCq or doDs) then continue end
                farmTries += 1
                farmSentAt = os.clock()
                if doDs then
                    local dm = Descent.mode()
                    local floor, arg = Descent.start()
                    dlog(string.format("[Descent] 送出開局 %s 第 %d 層（第 %d 次）", dm, floor, farmTries))
                    pcall(function() PlayRemote:FireServer(dm, Descent.KEY, 1, arg) end)
                elseif doCq then
                    local mapName = pickConquestMap()
                    if not mapName then
                        dlog(t("ConquestNotOpen"))
                        farmArmed, farmArmSource = false, nil
                        continue
                    end
                    local lv = conquestLevel()
                    dlog(string.format("[Conquest] 送出加入征服 %s 難度 %d（第 %d 次）", tostring(mapName), lv, farmTries))
                    pcall(function() ConquestRemote:FireServer("Join", lv, mapName) end)
                elseif doRaid then
                    local lv = raidLevel()
                    -- 倒數期間可能改選或活動剛好結束，送出前再查一次
                    local map = nil
                    if raidKind() == "Holiday" then
                        map = holidayRaid()
                        if not map then
                            dlog(t("RaidNotOpen"))
                            farmArmed, farmArmSource = false, nil
                            continue
                        end
                    end
                    dlog(string.format("[Raid] 送出加入突襲 %s 難度 %d（第 %d 次）", map or "Daily", lv, farmTries))
                    pcall(function() RaidRemote:FireServer("Join", lv, map) end)
                else
                    local gm = cfg.GauntletMode == "Queue" and "Queue" or "Solo"
                    dlog(string.format("[Gauntlet] 送出開局 %s %s（第 %d 次）", gm, TRIALS_KEY, farmTries))
                    pcall(function() PlayRemote:FireServer(gm, TRIALS_KEY, 1) end)
                end
            end
        end
    end)
end
-- 確認視窗也是介面：開局執行緒由 UI 執行緒開出（繼承乾淨的權限）
runOnUi(startFarmThread)

-- 開局狀態（Play 遠程 OnClientEvent）只記錄到日誌
local playConn = nil
if PlayRemote and PlayRemote:IsA("RemoteEvent") then
    playConn = PlayRemote.OnClientEvent:Connect(function(kind, a, b, _level, count, most, starts, floor)
        if autoModeOf() == "Descent" then
            -- ("Status", 狀態, 任務, 難度, 人數, 上限, 開始時間, 樓層)
            if kind ~= "Status" then return end
            dlog(string.format("[Descent] 開局回應：%s %s %s/%s 第 %s 層", tostring(a), tostring(b), tostring(count or "-"), tostring(most or "-"), tostring(floor or "-")))
            if a == "Waiting" or a == "Finding" or a == "Joining" then
                -- 配對中不重送；逾時時間同遊戲（開始時間 + 20 秒）
                local left = type(starts) == "number" and math.max(0, starts - workspace:GetServerTimeNow()) or 0
                Descent.busyUntil = os.clock() + left + 20
            else
                Descent.busyUntil = 0
                -- Failed 讓開局執行緒重試；其餘（取消、未解鎖、關閉、已到底）重送也沒用，停下
                if a ~= "Failed" then farmArmed, farmArmSource = false, nil end
            end
            return
        end
        if autoModeOf() ~= "Gauntlet" then return end
        dlog(string.format("[Gauntlet] 開局回應：%s %s %s", tostring(kind), tostring(a), tostring(b)))
    end)
end
local raidConn = nil
if RaidRemote and RaidRemote:IsA("RemoteEvent") then
    raidConn = RaidRemote.OnClientEvent:Connect(function(kind, a, b)
        if autoModeOf() ~= "Raid" then return end
        dlog(string.format("[Raid] 加入回應：%s %s %s", tostring(kind), tostring(a), tostring(b)))
    end)
end
local conquestConn = nil
if ConquestRemote and ConquestRemote:IsA("RemoteEvent") then
    conquestConn = ConquestRemote.OnClientEvent:Connect(function(kind, a, b)
        if autoModeOf() ~= "Conquest" then return end
        dlog(string.format("[Conquest] 加入回應：%s %s %s", tostring(kind), tostring(a), tostring(b)))
    end)
end

-- ═══ 自動修練 ═══
local FAKE_INPUT = {
    Position = Vector3.zero, Delta = Vector3.zero,
    KeyCode = Enum.KeyCode.ButtonA, UserInputType = Enum.UserInputType.Gamepad1,
    UserInputState = Enum.UserInputState.Begin,
}

local function isCurling()
    local ch = LP.Character
    return ch ~= nil and ch:GetAttribute("Curling") == true
end

local function hasAutoPass()
    local ok, v = pcall(function() return Robux and Robux.autoClicks(LP) end)
    return ok and v and true or false
end

-- 退回路徑用：與遊戲相同的 1 秒滑動視窗限制
local sentTimes = {}
local function fallbackClick(now)
    while sentTimes[1] and now - sentTimes[1] > 1 do table.remove(sentTimes, 1) end
    if #sentTimes >= MAX_CLICKS or not GymRemote then return false end
    sentTimes[#sentTimes + 1] = now
    GymRemote:FireServer("Click")
    return true
end

local nextClick, lastState, clickCount = 0, nil, 0
local function trainStep()
    local now = os.clock()
    local curling = isCurling()
    if curling ~= lastState then
        lastState = curling
        dlog("[Train] Curling = " .. tostring(curling))
    end
    if not cfg.TrainEnabled or not curling or hasAutoPass() then return end
    if now < nextClick then return end
    local rate = math.clamp(tonumber(cfg.ClickRate) or MAX_CLICKS, 1, MAX_CLICKS)
    -- 多留 5% 間隔，避免抖動時撞到遊戲 1 秒視窗上限而被丟棄
    nextClick = now + (1 / rate) * 1.05
    local ok = false
    if gymOnInput then
        ok = pcall(gymOnInput, FAKE_INPUT, false)
    end
    if not ok then ok = pcall(fallbackClick, now) end
    if ok then
        clickCount += 1
        if clickCount % 60 == 0 then dlog(string.format("[Train] 已點擊 %d 下", clickCount)) end
    end
end

-- ═══ 去修練（依序走過路徑點，再依 VIP 1.5x 倍率選擇對應修練點）═══
local MOVE_API_URL = "https://gist.githubusercontent.com/Tseting-nil/494a4830fa6d3466596e4e01ca25bdee/raw/%25E5%25B7%25A1%25E8%25B7%25AF%25E6%25A8%25A1%25E7%25B5%2584"
local TRAIN_WAYPOINTS = {
    Vector3.new(-4001, 12, 36),
    Vector3.new(-4000, 2, 3),
    Vector3.new(-4034, 2, 2),
    Vector3.new(-4035, 2, -42),
    Vector3.new(-4066, 2, -43),
}
local FALLBACK_HEAVY_POS = Vector3.new(-4057, 0, -30)
local FALLBACK_NORMAL_POS = Vector3.new(-4065, 0, -30)
local GYM_ENTRY_POS = TRAIN_WAYPOINTS[#TRAIN_WAYPOINTS]
local CollectionService = game:GetService("CollectionService")

local gymNavLoading = false
local gymNav = { idx = nil, navId = nil, navKey = nil, nextAt = 0, directAt = 0, promptAt = 0, targetStation = nil }

local function nearestWaypointIndex(pos)
    local bestIdx, bestDist = 1, math.huge
    for i, wp in ipairs(TRAIN_WAYPOINTS) do
        local d = (wp - pos).Magnitude
        if d < bestDist then
            bestIdx, bestDist = i, d
        end
    end
    return bestIdx
end

local function getMoveApi()
    local api = getgenv().MOVEAPI_MOB
    if type(api) == "table" then return api end
    if not gymNavLoading then
        gymNavLoading = true
        task.spawn(function()
            local ok, loaded = pcall(function()
                local MoveAPI = assert(loadstring(httpGet(MOVE_API_URL)))()
                MoveAPI:SetJumpEnabled(true)
                MoveAPI:SetDirectMovementDistance(5)
                return MoveAPI
            end)
            if ok and type(loaded) == "table" then
                getgenv().MOVEAPI_MOB = loaded
                dlog("[GoTrain] MoveAPI 載入完成")
            else
                dlog("[GoTrain] MoveAPI 載入失敗，改用直線走路：" .. tostring(loaded))
            end
            gymNavLoading = false
        end)
    end
    return nil
end

local function hasHeavyPass()
    if LP:GetAttribute("PassHeavy") == true then return true end
    local ok, owned = pcall(function()
        return Robux and type(Robux.owns) == "function" and Robux.owns(LP, "Heavy")
    end)
    return ok and owned == true
end

local function isStationOccupied(pos)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp and (hrp.Position - pos).Magnitude < 6 and plr.Character:GetAttribute("Curling") == true then
                return true
            end
        end
    end
    return false
end

local function pickTrainStation(wantHeavy)
    local bestInst, bestPos, bestDist = nil, nil, math.huge
    local occInst, occPos, occDist = nil, nil, math.huge
    for _, inst in ipairs(CollectionService:GetTagged("GymStation")) do
        local isHeavy = (inst:GetAttribute("Heavy") == true or inst.Name == "HeavyStation")
        if isHeavy == wantHeavy then
            local pos = inst:IsA("BasePart") and inst.Position or (inst:IsA("Model") and inst:GetPivot().Position)
            if pos then
                local d = (pos - GYM_ENTRY_POS).Magnitude
                if not isStationOccupied(pos) then
                    if d < bestDist then
                        bestInst, bestPos, bestDist = inst, pos, d
                    end
                elseif d < occDist then
                    occInst, occPos, occDist = inst, pos, d
                end
            end
        end
    end
    if bestPos then return bestPos, bestInst end
    if occPos then return occPos, occInst end
    return wantHeavy and FALLBACK_HEAVY_POS or FALLBACK_NORMAL_POS, nil
end

local function stopGymNav(reason)
    if gymNav.navId then
        local api = getgenv().MOVEAPI_MOB
        if type(api) == "table" then
            pcall(function()
                local s = api:GetNavigationStatus().singleNavigation
                if s and s.id == gymNav.navId then
                    api:StopSingleNavigation(reason or "zol_stop")
                end
            end)
        end
    end
    gymNav.navId = nil
    gymNav.navKey = nil
    gymNav.idx = nil
    gymNav.targetStation = nil
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if hum and hrp and reason then
        pcall(function() hum:MoveTo(hrp.Position) end)
    end
end

local function moveTowardsPoint(now, hrp, hum, pos, key)
    local dist = (pos - hrp.Position).Magnitude
    local api = getMoveApi()
    if dist <= 5 or not api then
        if gymNav.navId then
            pcall(function() api:StopSingleNavigation("direct") end)
            gymNav.navId, gymNav.navKey = nil, nil
        end
        if now >= gymNav.directAt then
            gymNav.directAt = now + 0.35
            hum:MoveTo(pos)
        end
        return
    end
    if gymNav.navKey == key and gymNav.navId then
        local okS, active = pcall(function()
            local s = api:GetNavigationStatus().singleNavigation
            return s and s.active and s.id == gymNav.navId
        end)
        if okS and active then return end
        if now < gymNav.nextAt then return end
    end
    gymNav.nextAt = now + 0.45
    local okN, started, id = pcall(function() return api:Navigate(pos) end)
    if okN and started then
        gymNav.navKey, gymNav.navId = key, id
    else
        gymNav.navKey, gymNav.navId = nil, nil
        hum:MoveTo(pos)
    end
end

local function triggerStationPrompt(stationInst)
    if not stationInst then return end
    for _, d in ipairs(stationInst:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then
            if typeof(fireproximityprompt) == "function" then
                pcall(fireproximityprompt, d)
            end
            break
        end
    end
end

local lastGoTrainOn = false
local function goTrainStep()
    if not cfg.GoTrain then
        if lastGoTrainOn then
            lastGoTrainOn = false
            stopGymNav("disabled")
        end
        return
    end
    if not lastGoTrainOn then
        lastGoTrainOn = true
        gymNav.idx = nil
        gymNav.navId = nil
        gymNav.navKey = nil
        gymNav.targetStation = nil
        dlog(string.format("[GoTrain] 啟動，VIP 1.5x 倍率 = %s", tostring(hasHeavyPass())))
    end
    if isCurling() then
        if gymNav.navId or gymNav.idx ~= nil then
            stopGymNav("curling")
        end
        return
    end
    local ch = LP.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end

    if gymNav.idx == nil then
        gymNav.idx = nearestWaypointIndex(hrp.Position)
        dlog(string.format("[GoTrain] 選擇最近路徑點 %d/%d", gymNav.idx, #TRAIN_WAYPOINTS))
    end

    local now = os.clock()
    if gymNav.idx <= #TRAIN_WAYPOINTS then
        local wp = TRAIN_WAYPOINTS[gymNav.idx]
        if (wp - hrp.Position).Magnitude <= 6 then
            dlog(string.format("[GoTrain] 到達路徑點 %d/%d", gymNav.idx, #TRAIN_WAYPOINTS))
            gymNav.idx += 1
            gymNav.navId, gymNav.navKey = nil, nil
            return
        end
        moveTowardsPoint(now, hrp, hum, wp, "wp_" .. gymNav.idx)
        return
    end

    local wantHeavy = hasHeavyPass()
    local targetPos, stationInst = pickTrainStation(wantHeavy)
    gymNav.targetStation = stationInst
    local flatDist = Vector3.new(targetPos.X - hrp.Position.X, 0, targetPos.Z - hrp.Position.Z).Magnitude
    if flatDist <= 6 then
        if gymNav.navId then
            local api = getgenv().MOVEAPI_MOB
            if type(api) == "table" then pcall(function() api:StopSingleNavigation("arrived") end) end
            gymNav.navId, gymNav.navKey = nil, nil
        end
        if now >= gymNav.promptAt then
            gymNav.promptAt = now + 0.8
            triggerStationPrompt(stationInst)
        end
        return
    end
    moveTowardsPoint(now, hrp, hum, targetPos, wantHeavy and "heavy_station" or "normal_station")
end

-- ═══ 自動重生 ═══
-- 條件同 REBIRTH! 按鈕；送出後等 Rebirths 變化（8 秒逾時）才送下一次
local rebirthPending, rebirthSentAt, rebirthFrom, nextRebirthCheck = false, 0, 0, 0

local function rebirthReady()
    if not Strength then return false end
    local str = LP:GetAttribute("Strength") or 0
    local lvl = LP:GetAttribute("StrengthLevel") or Strength.level(str)
    local need = LP:GetAttribute("RebirthAt") or Strength.First
    local rebirths = LP:GetAttribute("Rebirths") or 0
    return lvl >= need and Strength.canRebirth(rebirths) == true
end

local function rebirthStep()
    local now = os.clock()
    if rebirthPending then
        local cur = LP:GetAttribute("Rebirths") or 0
        if cur ~= rebirthFrom then
            rebirthPending = false
            dlog(string.format("[Rebirth] 完成 %d -> %d", rebirthFrom, cur))
        elseif now - rebirthSentAt > 8 then
            rebirthPending = false
            dlog("[Rebirth] 8 秒內未見 Rebirths 變化，稍後重試")
        else
            return
        end
    end
    if not cfg.AutoRebirth or not GymRemote or now < nextRebirthCheck then return end
    nextRebirthCheck = now + 1
    if not rebirthReady() then return end
    rebirthPending, rebirthSentAt = true, now
    rebirthFrom = LP:GetAttribute("Rebirths") or 0
    GymRemote:FireServer("Rebirth")
    dlog(string.format("[Rebirth] 送出重生 (目前 %d 次)", rebirthFrom))
end

-- ═══ 自動免費領取力量衝刺 (+10X，群組成員每小時冷卻結束自動 ClaimRush) ═══
local rushAdStep
do
    local CoreGui = game:GetService("CoreGui")
    local GuiService = game:GetService("GuiService")
    local VIM = nil
    pcall(function() VIM = game:GetService("VirtualInputManager") end)

    local nextAdCheck, adCooldownUntil, adTries = 0, 0, 0
    local adOpenedAt, adRushBefore, lastCloseClick, lastPlayClick = nil, 0, 0, 0
    local adDumped, groupWarned = false, false

    local function screenGuiOf(obj)
        local cur = obj
        while cur and not cur:IsA("LayerCollector") do cur = cur.Parent end
        return cur
    end

    -- 真實滑鼠點擊；AbsolutePosition 在 IgnoreGuiInset=false 的 ScreenGui 下不含頂欄，才需補 inset
    local function clickAt(btn)
        if not VIM or not btn:IsA("GuiObject") then return false end
        return pcall(function()
            local pos, sz = btn.AbsolutePosition, btn.AbsoluteSize
            local sg = screenGuiOf(btn)
            local ox, oy = 0, 0
            if sg and sg:IsA("ScreenGui") and not sg.IgnoreGuiInset then
                local inset = GuiService:GetGuiInset()
                ox, oy = inset.X, inset.Y
            end
            local cx = math.floor(pos.X + sz.X * 0.5 + ox)
            local cy = math.floor(pos.Y + sz.Y * 0.5 + oy)
            VIM:SendMouseMoveEvent(cx, cy, game)
            VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
            task.delay(0.06, function()
                pcall(function() VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 0) end)
            end)
        end)
    end

    local function triggerGuiButton(btn)
        -- CoreGui 按鈕的連線屬於 CoreScript，firesignal 不報錯但不會執行，只能用真實點擊
        if btn:IsDescendantOf(CoreGui) then
            return clickAt(btn)
        end
        local fired = false
        if typeof(firesignal) == "function" then
            if pcall(firesignal, btn.Activated) then fired = true end
            pcall(firesignal, btn.MouseButton1Click)
        elseif typeof(getconnections) == "function" then
            for _, evName in ipairs({ "Activated", "MouseButton1Click" }) do
                local okC, list = pcall(getconnections, btn[evName])
                if okC and type(list) == "table" then
                    for _, c in ipairs(list) do
                        if pcall(function() c:Fire() end) then fired = true end
                    end
                end
            end
        end
        if not fired then
            return clickAt(btn)
        end
        return true
    end

    local function findRushAdButton()
        local pg = LP:FindFirstChild("PlayerGui")
        local gymGui = pg and pg:FindFirstChild("ZY_Gym")
        if not gymGui then return nil, false end
        for _, d in ipairs(gymGui:GetDescendants()) do
            if d:IsA("TextButton") and d.Visible then
                local isRush, isReady = false, false
                for _, c in ipairs(d:GetDescendants()) do
                    if c:IsA("TextLabel") and type(c.Text) == "string" then
                        local u = c.Text:upper()
                        if u:find("STRENGTH RUSH") or c.Text:find("力量衝刺") then isRush = true end
                        if u == "CLAIM" or u:find("WATCH AD") or c.Text == "領取" or c.Text:find("免費領取") then
                            isReady = true
                        end
                    end
                end
                if isRush then return d, isReady end
            end
        end
        return nil, false
    end

    local function adRoots()
        return {
            CoreGui:FindFirstChild("RewardedVideoAdPlayer"),
            CoreGui:FindFirstChild("AdGuiInteractivityControls"),
        }
    end

    local function isShown(d)
        if not (d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X > 4 and d.AbsoluteSize.Y > 4) then return false end
        local cur = d.Parent
        while cur and not cur:IsA("LayerCollector") do
            if cur:IsA("GuiObject") and not cur.Visible then return false end
            cur = cur.Parent
        end
        return cur == nil or not cur:IsA("ScreenGui") or cur.Enabled
    end

    -- 按鈕本身沒字時，用子孫 TextLabel 的字當按鈕文字（React/Foundation 按鈕的字都在子節點）
    local function buttonText(btn)
        local t = (btn:IsA("TextButton") and type(btn.Text) == "string") and btn.Text or ""
        if t == "" then
            for _, c in ipairs(btn:GetDescendants()) do
                if c:IsA("TextLabel") and type(c.Text) == "string" and c.Text ~= "" then
                    t = c.Text
                    break
                end
            end
        end
        return (t:lower():gsub("<[^>]->", ""):gsub("^%s+", ""):gsub("%s+$", ""))
    end

    local function inspectAdOverlay()
        local hasVisible, hasCountdown = false, false
        local closeBtn, cornerBtn, playBtn, confirmBtn = nil, nil, nil, nil
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        for _, root in ipairs(adRoots()) do
            if root then
                for _, d in ipairs(root:GetDescendants()) do
                    if isShown(d) then
                        hasVisible = true
                        if d:IsA("TextLabel") and type(d.Text) == "string" then
                            local tx = d.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
                            if tx:find("reward in") or tx:find("second") or tx:find("秒") or tx:match("^%d+s?$") or tx:match("^%d+:%d%d$") then
                                hasCountdown = true
                            end
                        elseif d:IsA("GuiButton") and d.Active ~= false then
                            local nm = d.Name:lower()
                            local tx = buttonText(d)
                            if tx:find("leave") or tx:find("exit") or tx:find("end ad") or tx:find("skip") or tx:find("離開") or tx:find("結束") then
                                confirmBtn = confirmBtn or d
                            elseif nm:find("play") or nm:find("resume") or tx == "play" or tx:find("watch") or tx:find("播放") or tx:find("觀看") then
                                playBtn = playBtn or d
                            end
                            local nameMatch = nm:find("close") or nm:find("dismiss") or nm:find("exit") or nm:find("done") or nm:find("finish")
                            local textMatch = tx == "x" or tx == "×" or tx == "✕" or tx == "✖" or tx == "close" or tx == "done" or tx == "關閉" or tx == "完成"
                            if (nameMatch or textMatch) and not tx:match("^%d+s?$") then
                                closeBtn = closeBtn or d
                            end
                            -- 無名稱的圖示按鈕：右上角的小按鈕通常就是 ×
                            local p, s = d.AbsolutePosition, d.AbsoluteSize
                            if s.X <= 96 and s.Y <= 96 and p.X + s.X >= vp.X * 0.75 and p.Y <= vp.Y * 0.25 then
                                cornerBtn = cornerBtn or d
                            end
                        end
                    end
                end
            end
        end
        return hasVisible, hasCountdown, closeBtn or cornerBtn, playBtn, confirmBtn
    end

    -- 廣告第一次出現時把按鈕與文字寫進 log，方便日後 CoreGui 改版時對照
    local function dumpAdOverlay()
        local lines = {}
        for _, root in ipairs(adRoots()) do
            if root then
                for _, d in ipairs(root:GetDescendants()) do
                    if #lines >= 40 then break end
                    if isShown(d) and (d:IsA("GuiButton") or (d:IsA("TextLabel") and d.Text ~= "")) then
                        local p, s = d.AbsolutePosition, d.AbsoluteSize
                        lines[#lines + 1] = string.format("%s %s \"%s\" @%d,%d %dx%d", d.ClassName, d.Name,
                            d:IsA("GuiButton") and buttonText(d) or d.Text, p.X, p.Y, s.X, s.Y)
                    end
                end
            end
        end
        dlog("[RushAd] 廣告介面：\n  " .. table.concat(lines, "\n  "))
    end

    rushAdStep = function()
        local now = os.clock()
        if not cfg.AutoRushAd or now < nextAdCheck then return end
        nextAdCheck = now + 1
        if not inLobbyState() then
            adOpenedAt = nil
            return
        end

        local serverNow = workspace:GetServerTimeNow()
        local curRush = tonumber(LP:GetAttribute("RushUntil")) or 0
        local adOpen, hasCountdown, closeBtn, playBtn, confirmBtn = inspectAdOverlay()

        if adOpen then
            if not adOpenedAt then
                adOpenedAt = now
                dlog("[RushAd] 偵測到廣告播放中，等待結束後自動關閉")
            end
            if not adDumped and now - adOpenedAt >= 1 then
                adDumped = true
                dumpAdOverlay()
            end
            local elapsed = now - adOpenedAt
            local rewarded = (curRush > adRushBefore and curRush > serverNow) or (curRush > serverNow + 60)
            -- 沒拿到獎勵前不關：提早關會跳離開確認並放棄獎勵；40 秒仍無獎勵才視為卡住
            local canLeave = rewarded or (elapsed >= 40 and not hasCountdown)
            if canLeave and now - lastCloseClick >= 2 then
                local target = confirmBtn or closeBtn
                if target then
                    lastCloseClick = now
                    triggerGuiButton(target)
                    dlog("[RushAd] 廣告播完，自動點擊" .. (target == confirmBtn and "離開確認" or "關閉") .. " (" .. tostring(target.Name) .. ")")
                end
            elseif playBtn and not canLeave and elapsed >= 1.5 and lastPlayClick < adOpenedAt then
                -- 播放鍵可能是播放/暫停切換，每支廣告只點一次，避免反覆點到暫停
                lastPlayClick = now
                triggerGuiButton(playBtn)
                dlog("[RushAd] 自動點擊播放 (" .. tostring(playBtn.Name) .. ")")
            end
            return
        end
        adOpenedAt = nil
        adDumped = false

        if now < adCooldownUntil then return end
        local okCfg, rushOn, rushLeft, waitIn, adsDown = pcall(function()
            if not Robux then return false, 0, 1, true end
            local on = type(Robux.rushOn) == "function" and Robux.rushOn(LP) == true
            local left = (type(Robux.rushLeft) == "function" and tonumber(Robux.rushLeft(LP))) or 0
            local freeFn = type(Robux.freeIn) == "function" and Robux.freeIn or Robux.adIn
            local waitSec = (type(freeFn) == "function" and tonumber(freeFn(LP))) or 0
            local down = type(Robux.adsDown) == "function" and Robux.adsDown(LP) == true
            return on, left, waitSec, down
        end)
        if not okCfg or not rushOn or rushLeft > 0 or waitIn > 0 or adsDown then
            if curRush > serverNow then adTries = 0 end
            return
        end

        if LP:GetAttribute("InGroup") == false then
            if not groupWarned then
                groupWarned = true
                dlog("[Rush] 尚未加入官方群組 (InGroup=false)，無法免費領取力量衝刺")
            end
            return
        end
        groupWarned = false

        adRushBefore = curRush
        local btn, isClaimReady = findRushAdButton()
        if btn and isClaimReady then
            triggerGuiButton(btn)
            dlog("[Rush] 冷卻結束，自動點擊免費領取力量衝刺")
        elseif RobuxRemote and RobuxRemote:IsA("RemoteEvent") then
            RobuxRemote:FireServer("ClaimRush")
            dlog("[Rush] 冷卻結束，送出 ClaimRush 請求")
        else
            return
        end
        adTries += 1
        adCooldownUntil = now + (adTries >= 3 and 600 or 30)
        if adTries >= 3 then
            adTries = 0
            dlog("[Rush] 連續 3 次未成功領取力量衝刺，10 分鐘後重試")
        end
    end
end

-- ═══ 每日登入獎勵 ═══
-- DailyReady 時送 Claim；最多 3 次，間隔 8 秒
local dailySentAt, dailyTries, nextDailyCheck = -100, 0, 0

local function dailyStep()
    local now = os.clock()
    if not cfg.AutoDaily or not RewardsRemote or now < nextDailyCheck then return end
    nextDailyCheck = now + 1
    if LP:GetAttribute("DailyReady") ~= true then dailyTries = 0; return end
    if dailyTries >= 3 or now - dailySentAt < 8 then return end
    dailyTries += 1
    dailySentAt = now
    RewardsRemote:FireServer("Claim")
    dlog(string.format("[Daily] 送出每日獎勵領取 (第 %d 次，第 %s 天)", dailyTries, tostring(LP:GetAttribute("DailyNext"))))
end

-- ═══ 每日 / 每週 / Vault / 公會任務 ═══
-- Challenges 屬性(JSON) 已完成未領取 → Rewards:FireServer("Quest", kind, id)
-- GuildQuests 屬性(JSON) 已完成未領取 → Guild:FireServer("Claim", idx)
-- 每筆最多 3 次，間隔 6 秒
local questSent: { [string]: { t: number, n: number } } = {}
local nextQuestCheck = 0

local function questStep()
    local now = os.clock()
    if not cfg.AutoQuests or now < nextQuestCheck then return end
    nextQuestCheck = now + 1.5

    if RewardsRemote then
        local okJ, state = pcall(HttpService.JSONDecode, HttpService, LP:GetAttribute("Challenges") or "")
        if okJ and type(state) == "table" then
            local kinds = (RewardsCfg and type(RewardsCfg.Kinds) == "table" and RewardsCfg.Kinds) or { "Daily", "Weekly", "Vault" }
            for _, kind in ipairs(kinds) do
                local list = state[kind]
                if type(list) == "table" then
                    for _, e in ipairs(list) do
                        if type(e) == "table" and e[1] ~= nil then
                            local key = tostring(kind) .. ":" .. tostring(e[1])
                            if e[4] == true then
                                questSent[key] = nil
                            elseif e[3] == true then
                                local rec = questSent[key]
                                if not rec then rec = { t = -100, n = 0 }; questSent[key] = rec end
                                if rec.n < 3 and now - rec.t >= 6 then
                                    rec.n += 1
                                    rec.t = now
                                    RewardsRemote:FireServer("Quest", kind, e[1])
                                    dlog(string.format("[Quest] 領取 %s #%s (第 %d 次)", tostring(kind), tostring(e[1]), rec.n))
                                    nextQuestCheck = now + 0.8   -- 一次只送一筆
                                    return
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if GuildRemote then
        local guildId = LP:GetAttribute("GuildId")
        if type(guildId) == "string" and guildId ~= "" then
            local okG, gState = pcall(HttpService.JSONDecode, HttpService, LP:GetAttribute("GuildQuests") or "")
            if okG and type(gState) == "table" and type(gState.List) == "table" then
                local endsAt = tonumber(gState.Ends)
                if endsAt == nil or workspace:GetServerTimeNow() < endsAt then
                    for idx, q in ipairs(gState.List) do
                        if type(q) == "table" then
                            local key = string.format("Guild:%s:%d:%s", tostring(gState.Day or ""), idx, tostring(q.Key or ""))
                            if q.Claimed == true then
                                questSent[key] = nil
                            else
                                local need = tonumber(q.Need) or 0
                                local have = tonumber(q.Have) or 0
                                if need > 0 and have >= need then
                                    local rec = questSent[key]
                                    if not rec then rec = { t = -100, n = 0 }; questSent[key] = rec end
                                    if rec.n < 3 and now - rec.t >= 6 then
                                        rec.n += 1
                                        rec.t = now
                                        GuildRemote:FireServer("Claim", idx)
                                        dlog(string.format("[Quest] 領取 Guild #%d %s (第 %d 次)", idx, tostring(q.Key or ""), rec.n))
                                        nextQuestCheck = now + 0.8   -- 一次只送一筆
                                        return
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ═══ 限時活動：任務 / 獎勵軌道 ═══
-- EventQuests 屬性(JSON) List = { {任務索引, 進度, 已領} } → Event:FireServer("Quest", 任務索引)
-- EventTrack 屬性 = 已領格子序號(逗號分隔)，BellsEarned 達 Need → Event:FireServer("Claim", 格子序號)
-- 每筆最多 3 次，間隔 6 秒，一次只送一筆
local eventSent: { [string]: { t: number, n: number } } = {}
local nextEventCheck = 0

local function sendEventClaim(key: string, now: number, action: string, index: number): boolean
    local rec = eventSent[key]
    if not rec then rec = { t = -100, n = 0 }; eventSent[key] = rec end
    if rec.n >= 3 or now - rec.t < 6 then return false end
    rec.n += 1
    rec.t = now
    EventRemote:FireServer(action, index)
    dlog(string.format("[Event] 領取 %s (第 %d 次)", key, rec.n))
    return true
end

local function eventStep()
    local now = os.clock()
    if not (cfg.AutoEventQuests or cfg.AutoEventTrack) then
        if next(eventSent) then eventSent = {} end
        return
    end
    if not EventRemote or not EventsCfg or now < nextEventCheck then return end
    nextEventCheck = now + 1
    local event = EventsCfg[EventsCfg.Current]
    local serverNow = workspace:GetServerTimeNow()
    if type(event) ~= "table" or serverNow >= (tonumber(event.Ends) or 0) then return end

    if cfg.AutoEventQuests then
        local okJ, state = pcall(HttpService.JSONDecode, HttpService, LP:GetAttribute("EventQuests") or "")
        if okJ and type(state) == "table" and type(state.List) == "table" and serverNow < (tonumber(state.Ends) or math.huge) then
            for _, e in ipairs(state.List) do
                local def = type(e) == "table" and event.Quests.List[e[1]]
                if def and e[3] ~= true and (tonumber(e[2]) or 0) >= def.Goal then
                    local key = string.format("Quest:%s:%s", tostring(state.Ends), tostring(e[1]))
                    if sendEventClaim(key, now, "Quest", e[1]) then return end
                end
            end
        end
    end

    if cfg.AutoEventTrack then
        local claimed = {}
        for _, part in ipairs(string.split(LP:GetAttribute("EventTrack") or "", ",")) do
            local i = tonumber(part)
            if i then claimed[i] = true end
        end
        local earned = math.floor(tonumber(LP:GetAttribute("BellsEarned")) or 0)
        for i, step in ipairs(event.Track) do
            if not claimed[i] and earned >= step.Need then
                if sendEventClaim("Track:" .. i, now, "Claim", i) then return end
            end
        end
    end
end

-- ═══ 自動開箱 ═══
-- 只開持有的箱子（不送 BuyCrate）；等數量減少（6 秒逾時）再送下一個，連續逾時 3 次停手
local CRATE_ORDER = { "Standard", "Military", "Prototype", "Mutagen", "Mythic" }

local function crateOrder()
    if LootCfg and type(LootCfg.Order) == "table" then return LootCfg.Order end
    return CRATE_ORDER
end

-- 自己解析 Crates 屬性，不呼叫 Loot.held（呼叫遊戲 closure 會讓執行緒降權）
local function heldCrates()
    local out = {}
    for _, part in ipairs(string.split(LP:GetAttribute("Crates") or "", ",")) do
        local k, n = string.match(part, "^(%w+)=(%d+)$")
        if k then out[k] = tonumber(n) or 0 end
    end
    return out
end

local function inHq()
    local ch = LP.Character
    if not (ch and ch:FindFirstChild("HumanoidRootPart")) then return false end
    for _, v in ipairs(game:GetService("CollectionService"):GetTagged("ShopCounter")) do
        if v:IsDescendantOf(workspace) then return true end
    end
    return false
end

local cratePending, crateKind, crateHad, crateSentAt, nextCrateAt = false, "", 0, 0, 0
local crateFails: { [string]: number } = {}
local crateOpened = 0

local function crateStep()
    local now = os.clock()
    if not cfg.AutoCrates then
        if next(crateFails) then crateFails = {} end
        cratePending = false
        return
    end
    if not ShopRemote then return end
    if cratePending then
        local h = heldCrates()
        if (h[crateKind] or 0) < crateHad then
            cratePending = false
            crateFails[crateKind] = nil
            crateOpened += 1
            nextCrateAt = now + math.max(tonumber(cfg.CrateInterval) or 2, 1)
            dlog(string.format("[Crate] %s 已開啟（累計 %d 個，剩 %d）", crateKind, crateOpened, h[crateKind] or 0))
        elseif now - crateSentAt > 6 then
            cratePending = false
            crateFails[crateKind] = (crateFails[crateKind] or 0) + 1
            nextCrateAt = now + math.max(tonumber(cfg.CrateInterval) or 2, 1)
            dlog(string.format("[Crate] %s 6 秒內數量未減少 (連續 %d 次)", crateKind, crateFails[crateKind]))
        else
            return
        end
    end
    if now < nextCrateAt then return end
    nextCrateAt = now + 0.5
    if not inHq() then return end
    local h = heldCrates()
    for _, kind in ipairs(crateOrder()) do
        local n = h[kind] or 0
        if n > 0 and cfg["Crate" .. kind] == true and (crateFails[kind] or 0) < 3 then
            cratePending, crateKind, crateHad, crateSentAt = true, kind, n, now
            ShopRemote:FireServer("OpenCrate", kind)
            dlog(string.format("[Crate] 送出開箱 %s (持有 %d)", kind, n))
            return
        end
    end
end

-- 開箱結果（Loot 遠程 "Opened"）只記錄到日誌
local lootConn = nil
if LootRemote and LootRemote:IsA("RemoteEvent") then
    lootConn = LootRemote.OnClientEvent:Connect(function(kind, info)
        if kind ~= "Opened" or type(info) ~= "table" then return end
        dlog(string.format("[Crate] 開出 %s / %s / 星級 %s", tostring(info.Crate), tostring(info.Name), tostring(info.Tier)))
    end)
end

-- ═══ 植入物自動處理 ═══
-- 資料：LP 屬性 Implants(JSON) = { Items = { {Id, Tier, Special, Value, Lines = { {詞條, 數值, 階級} }, Lock, Offer, Forged} }, On = { 職業 = {Id, Id} }, Cases = { 箱種 = 數量 } }
-- 遠程 Implants：("Scrap", {Id...}) 賣出、("Lock", Id) 切換鎖定、("Open", 箱種) 開箱 —— 與遊戲 ImplantPicker 相同
-- 分數 0~100 = 特效數值在區間內的位置 40% + 副詞條（數值 ÷ 神話上限 × 是否想要）平均 60%
-- 一次只做一件事，等屬性真的變了才做下一件；8 秒沒反應算失敗，連續 3 次停手
local Implant: any = {
    STATS = { "Damage", "FireRate", "Head", "Mag", "Reload", "Health", "Armor", "Ability", "Ultimate", "Gadget", "Speed" },
    status = "", fails = 0, nextAt = 0, triedLock = {},
}
do
    local Cfg: any, Remote: any = nil, nil
    pcall(function() Cfg = require(RS.Shared.Config.Implants) end)
    pcall(function() Remote = RS.Remotes:FindFirstChild("Implants") end)
    if type(Cfg) ~= "table" or type(Cfg.Specials) ~= "table" or type(Cfg.Stats) ~= "table" or type(Cfg.Scrap) ~= "table" then Cfg = nil end
    local BATCH, TIMEOUT = 10, 8
    Implant.Most = Cfg and tonumber(Cfg.Most) or 60
    Implant.ready = Cfg ~= nil and Remote ~= nil
    Implant.changed = changedKeys.Implants == true or changedKeys.ImplantPicker == true

    local cacheRaw: string?, cacheData: any = nil, nil
    function Implant.read(): any
        local raw = LP:GetAttribute("Implants")
        if type(raw) ~= "string" then return nil end
        if raw ~= cacheRaw then
            local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
            cacheRaw = raw
            -- On（穿戴表）讀不到就無法判斷使用中，整份視為無效
            local valid = ok and type(data) == "table" and type(data.Items) == "table" and type(data.On) == "table"
            cacheData = valid and data or nil
        end
        return cacheData
    end

    function Implant.score(item): number?
        local def = Cfg and Cfg.Specials[item.Special]
        local value = tonumber(item.Value)
        if not def or not value or type(def.Range) ~= "table" or type(item.Lines) ~= "table" then return nil end
        local lo, hi = def.Range[1], def.Range[2]
        local roll
        if type(def.Was) == "table" and value < lo then
            -- 改版前的舊數值：遊戲把舊區間由低到高對應成新區間由差到好
            roll = (value - def.Was[1]) / math.max(1, def.Was[2] - def.Was[1])
        else
            roll = (value - lo) / math.max(1, hi - lo)
            if def.Least then roll = 1 - roll end
        end
        local sum, n = 0, 0
        for _, line in ipairs(item.Lines) do
            local stat = type(line) == "table" and Cfg.Stats[line[1]]
            local v = type(line) == "table" and tonumber(line[2])
            if not stat or not v then return nil end
            sum += math.min(v / stat.Range[#stat.Range][2], 1) * (cfg["ImplantStat" .. line[1]] == true and 1 or 0.4)
            n += 1
        end
        return math.floor(100 * (0.4 * math.clamp(roll, 0, 1) + 0.6 * (n > 0 and sum / n or 0)) + 0.5)
    end

    -- 全部植入物由低分到高分；keep = 保留原因鍵，nil = 可賣
    function Implant.plan(): ({ any }?, any)
        local data = Implant.read()
        if not data or not Cfg then return nil, nil end
        local worn: { [number]: boolean } = {}
        for _, slots in pairs(data.On) do
            if type(slots) == "table" then
                for _, id in pairs(slots) do
                    local n = tonumber(id)
                    if n then worn[n] = true end
                end
            end
        end
        local rows: { any } = {}
        for _, item in ipairs(data.Items) do
            if type(item) == "table" and tonumber(item.Id) then
                rows[#rows + 1] = { item = item, id = item.Id, score = Implant.score(item) }
            end
        end
        table.sort(rows, function(a, b)
            local sa, sb = a.score or 101, b.score or 101
            if sa ~= sb then return sa < sb end
            return a.id < b.id
        end)
        local seen: { [string]: number } = {}
        for i = #rows, 1, -1 do   -- 從高分往回數，算出同種第幾名
            local row = rows[i]
            local item = row.item
            local kind = tostring(item.Special)
            seen[kind] = (seen[kind] or 0) + 1
            local tier = tonumber(item.Tier) or 0
            row.keep = (not row.score or not Cfg.Scrap[tier]) and "KeepUnknown"
                or item.Offer ~= nil and "KeepOffer"
                or item.Lock and "KeepLock"
                or worn[item.Id] and "KeepWorn"
                or (tonumber(item.Forged) or 0) > 0 and "KeepForged"
                or cfg["ImplantSell" .. tier] ~= true and "KeepTier"
                or row.score >= cfg.ImplantKeepScore and "KeepScore"
                or seen[kind] <= cfg.ImplantKeepBest and "KeepBest"
                or nil
            row.price = tonumber(Cfg.Scrap[tier]) or 0
        end
        return rows, data
    end

    function Implant.sellable(rows: { any }): ({ number }, number)
        local ids, total = {}, 0
        for _, row in ipairs(rows) do
            if not row.keep then
                ids[#ids + 1] = row.id
                total += row.price
            end
        end
        return ids, total
    end

    function Implant.nameOf(item): string
        local def = Cfg and Cfg.Specials[item.Special]
        return def and tostring(def.Name) or tostring(item.Special)
    end

    function Implant.say(text: string)
        Implant.status = text
        dlog("[Implant] " .. text)
        if Implant.refresh then Implant.refresh() end
    end

    -- 等待中的動作完成了沒：看屬性，不看送出結果
    local function settled(p, data): boolean
        if p.kind == "open" then return (tonumber(type(data.Cases) == "table" and data.Cases[p.case]) or 0) < p.had end
        for _, item in ipairs(data.Items) do
            if p.kind == "sell" and p.ids[item.Id] then return false end
            if p.kind == "lock" and item.Id == p.id then return item.Lock and true or false end
        end
        return true
    end

    local function send(p, now: number, ...)
        p.at = now
        Implant.pending = p
        Remote:FireServer(...)
    end

    local function sell(ids: { number }, now: number)
        local batch, set = {}, {}
        for i = 1, math.min(#ids, BATCH) do
            batch[i] = ids[i]
            set[ids[i]] = true
        end
        send({ kind = "sell", ids = set, n = #batch, done = string.format(t("ImplantSold"), #batch) }, now, "Scrap", batch)
    end

    function Implant.step()
        local now = os.clock()
        local active = cfg.ImplantAutoSell or cfg.ImplantAutoLock or cfg.ImplantAutoOpen or Implant.queue ~= nil
        if not active and not Implant.pending then
            Implant.fails = 0
            return
        end
        if not Implant.ready or now < Implant.nextAt then return end
        Implant.nextAt = now + 0.5
        local data = Implant.read()
        if not data then return end

        local p = Implant.pending
        if p then
            if settled(p, data) then
                Implant.pending = nil
                Implant.fails = 0
                Implant.nextAt = now + (p.kind == "open" and 3 or 1.5)
                Implant.say(p.done)
            elseif now - p.at > TIMEOUT then
                Implant.pending = nil
                Implant.fails += 1
                if Implant.fails >= 3 then
                    Implant.queue = nil
                    Implant.say(t("ImplantStopped"))
                end
            end
            return
        end
        if Implant.fails >= 3 then return end
        if not (inLobbyState() and inHq()) then
            if Implant.queue then
                Implant.queue = nil
                Implant.say(t("ImplantNotLobby"))
            end
            return
        end

        local rows = Implant.plan()
        if not rows then return end

        if cfg.ImplantAutoLock then
            for i = #rows, 1, -1 do
                local row = rows[i]
                -- Lock 是切換：每件只送一次，使用者之後手動解鎖也不會再鎖回去
                if row.score and row.score >= cfg.ImplantLockScore and not row.item.Lock and not Implant.triedLock[row.id] then
                    Implant.triedLock[row.id] = true
                    send({ kind = "lock", id = row.id, done = string.format(t("ImplantLocked"), row.id, row.score) }, now, "Lock", row.id)
                    return
                end
            end
        end

        if not Implant.changed then
            local ids = Implant.sellable(rows)
            if Implant.queue then
                -- 手動清單：送出前逐件重查，期間被鎖定、穿上或規則改變的就跳過
                local still = {}
                for _, id in ipairs(ids) do
                    if Implant.queue[id] then still[#still + 1] = id end
                end
                if #still > 0 then sell(still, now); return end
                Implant.queue = nil
            end
            local over = #data.Items - cfg.ImplantMaxBag
            if cfg.ImplantAutoSell and over > 0 and #ids > 0 then
                local lowest = {}
                for i = 1, math.min(over, #ids) do lowest[i] = ids[i] end
                sell(lowest, now)
                return
            end
        end

        if cfg.ImplantAutoOpen and #data.Items < Implant.Most and type(data.Cases) == "table" then
            for _, kind in ipairs(Cfg.CaseOrder or {}) do
                local had = tonumber(data.Cases[kind]) or 0
                if had > 0 then
                    send({ kind = "open", case = kind, had = had, done = string.format(t("ImplantOpened"), kind) }, now, "Open", kind)
                    return
                end
            end
        end
    end

    -- 第一次按只列出數量，5 秒內再按一次才排入賣出；確認的是第一次按下時的那份清單
    function Implant.sellNow()
        if not Implant.ready then Implant.say(t("ImplantNoData")); return end
        if Implant.changed then Implant.say(t("ImplantChanged")); return end
        local rows = Implant.plan()
        if not rows then Implant.say(t("ImplantNoData")); return end
        local armed = Implant.armed
        Implant.armed = nil
        if armed and os.clock() < armed.till then
            Implant.fails = 0
            Implant.queue = armed.set
            return
        end
        local ids, total = Implant.sellable(rows)
        if #ids == 0 then Implant.say(t("ImplantNothing")); return end
        local set = {}
        for _, id in ipairs(ids) do set[id] = true end
        Implant.armed = { till = os.clock() + 5, set = set }
        Implant.say(string.format(t("ImplantConfirm"), #ids, total))
    end
end

local conn = RunSvc.Heartbeat:Connect(function()
    if _unloaded then return end
    local okI, errI = pcall(Implant.step)
    if not okI then dlog("[implant] " .. tostring(errI)) end
    local okD, errD = pcall(dailyStep)
    if not okD then dlog("[daily] " .. tostring(errD)) end
    local okQ, errQ = pcall(questStep)
    if not okQ then dlog("[quest] " .. tostring(errQ)) end
    local okE, errE = pcall(eventStep)
    if not okE then dlog("[event] " .. tostring(errE)) end
    local okC, errC = pcall(crateStep)
    if not okC then dlog("[crate] " .. tostring(errC)) end
    local okR, errR = pcall(rebirthStep)
    if not okR then dlog("[rebirth] " .. tostring(errR)) end
    local okA, errA = pcall(rushAdStep)
    if not okA then dlog("[rushAd] " .. tostring(errA)) end
    local okG, errG = pcall(goTrainStep)
    if not okG then dlog("[goTrain] " .. tostring(errG)) end
    local ok, err = pcall(trainStep)
    if not ok then dlog("[step] " .. tostring(err)) end
end)

-- ═══ 卸載 ═══
local Window: any = nil
local uiConn: RBXScriptConnection? = nil
local crateConn: RBXScriptConnection? = nil
local function unload()
    _unloaded = true
    pcall(stopGymNav, "unload")
    pcall(function() conn:Disconnect() end)
    pcall(function() if lootConn then lootConn:Disconnect() end end)
    pcall(function() if playConn then playConn:Disconnect() end end)
    pcall(function() if raidConn then raidConn:Disconnect() end end)
    pcall(function() if conquestConn then conquestConn:Disconnect() end end)
    pcall(function() if uiConn then uiConn:Disconnect() end end)
    pcall(function() if crateConn then crateConn:Disconnect() end end)
    pcall(function() if Implant.conn then Implant.conn:Disconnect() end end)
    pcall(function() if Window then Window:Close() end end)
    UiQ.stop = true
    getgenv()._ZOL = nil
end
getgenv()._ZOL.Unload = unload

-- ═══ GUI（Dear-ReGui）═══
-- 分頁：Main / Box / Implant / Set；字體大小同 GTD 大廳（內容 英 14 / 中 16，分頁 英 14 / 中 18）
local function fontSize() return cfg.Language == "en-us" and 14 or 16 end
local function tabFontSize() return cfg.Language == "en-us" and 14 or 18 end

-- 內容區文字套用語言字體大小，最後設定分頁標籤
local function applyFontSizes(tabs)
    if not Window then return end
    local root = Window.ContentFrame
    if typeof(root) ~= "Instance" then root = Window.WindowFrame end
    if typeof(root) ~= "Instance" then return end
    local size = fontSize()
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
            d.TextSize = size
        end
    end
    for _, tab in ipairs(tabs or {}) do
        local tabButton = tab.TabButton
        local button = tabButton and tabButton:FindFirstChild("Button")
        local label = button and button:FindFirstChildWhichIsA("TextLabel")
        if label then
            label.TextSize = tabFontSize()
            label.Font = Enum.Font.Ubuntu
        end
    end
end

local rebuilding = false
rebuildGUI = function()
    if rebuilding or _unloaded then return end
    rebuilding = true
    local okBuild, buildErr = pcall(function()
        if Window then pcall(function() Window:Close() end); Window = nil end
        if crateConn then pcall(function() crateConn:Disconnect() end); crateConn = nil end
        if Implant.conn then pcall(function() Implant.conn:Disconnect() end); Implant.conn = nil end
        Implant.refresh = nil
        if not ReGui then return end

        local themeName = "DarkTheme"
        if type(ReGui.ThemeConfigs) == "table" and ReGui.ThemeConfigs[cfg.Theme] ~= nil then
            themeName = cfg.Theme
        end
        local okWin, win = pcall(function()
            return ReGui:TabsWindow({
                Title = "Zombie Ops Lobby  ·  " .. t("ConsoleTitle") .. "  ·  " .. ZOL_UPDATE_DATE,
                Size = UDim2.fromOffset(430, 440),
                Theme = themeName,
                NoScroll = true,
                NoClose = true,   -- 用 RightShift 顯示/隱藏；要結束請按 Set 頁的「卸載腳本」
            })
        end)
        if not okWin or not win then
            warn("[ZOL] window failed: " .. tostring(win))
            dlog("[ZOL] window failed: " .. tostring(win))
            return
        end
        Window = win
        pcall(function() getgenv()._ZOL.UiReady = true end)

        -- 固定欄寬（退出 flex 平均分配；沒套用的欄自動填滿剩餘寬度）
        local function fixCol(col, widthPx)
            local frame = col.RawObject
            if frame then
                local flex = Instance.new("UIFlexItem")
                flex.FlexMode = Enum.UIFlexMode.None
                flex.Parent = frame
                frame.Size = UDim2.new(0, widthPx, 1, 0)
            end
            return col
        end

        -- 單選框當開關用（可獨立開關）
        local function radio(parent, key, field)
            local box = parent:Radiobox({
                Label = t(key), Value = cfg[field] and true or false,
                Callback = function(_, v) pcall(function() cfg[field] = v end) end,
            })
            return box
        end

        local function check(parent, key, field, onChange)
            return parent:Checkbox({
                Label = t(key), Value = cfg[field] and true or false,
                Callback = function(_, v)
                    pcall(function()
                        cfg[field] = v
                        if onChange then onChange(v) end
                    end)
                end,
            })
        end

        -- 每個分頁獨立 pcall：某一頁建立失敗不會影響其他分頁，錯誤一律 warn 出來
        local function safe(name, fn)
            local ok, err = pcall(fn)
            if not ok then
                warn("[ZOL] 介面 " .. name .. " 建立失敗: " .. tostring(err))
                dlog("[ZOL] " .. name .. " 建立失敗: " .. tostring(err))
            end
        end

        -- ══════════ Main ══════════
        local TabMain = nil
        local tabsList = {}
        safe("Main", function()
        TabMain = Window:CreateTab({ Name = "Main" })
        table.insert(tabsList, TabMain)
        local CvM = TabMain:ScrollingCanvas({ Fill = true })

        CvM:Separator({ Text = t("SecTrain") })
        radio(CvM, "EnableTrain", "TrainEnabled")
        radio(CvM, "GoTrain", "GoTrain")
        CvM:SliderInt({
            Label = t("ClickRate"), Value = math.clamp(tonumber(cfg.ClickRate) or MAX_CLICKS, 1, MAX_CLICKS),
            Minimum = 1, Maximum = MAX_CLICKS, Format = "%d /s",
            Callback = function(_, v) pcall(function() cfg.ClickRate = v end) end,
        })

        CvM:Separator({ Text = t("SecRebirth") })
        radio(CvM, "EnableRebirth", "AutoRebirth")
        radio(CvM, "EnableRushAd", "AutoRushAd")

        CvM:Separator({ Text = t("SecDaily") })
        radio(CvM, "EnableDaily", "AutoDaily")
        radio(CvM, "EnableQuests", "AutoQuests")

        CvM:Separator({ Text = t("SecEvent") })
        radio(CvM, "EnableEventQuests", "AutoEventQuests")
        radio(CvM, "EnableEventTrack", "AutoEventTrack")

        CvM:Separator({ Text = t("SecAutomation") })
        -- 用陣列（字典的預覽會顯示 key）；回呼拿到文字再對回值
        local AUTO_MODES = { { "Off", t("AutoOff") }, { "Gauntlet", t("AutoGauntlet") }, { "Raid", t("AutoRaid") }, { "Conquest", t("AutoConquest") }, { "Descent", t("AutoDescent") } }
        local RAID_LEVELS = { { 3, t("RaidNightmare") }, { 4, t("RaidExtinction") } }
        local RAID_KINDS = { { "Daily", t("RaidDaily") }, { "Holiday", t("RaidHoliday") .. (holidayRaid() and "" or t("RaidClosedTag")) } }
        local GT_MODES = { { "Solo", t("GauntletSolo") }, { "Queue", t("GauntletQueue") } }
        local DS_MODES = { { "Solo", t("DescentSolo") }, { "Queue", t("DescentQueue") } }
        local DS_STARTS: { { any } } = { { 0, t("DescentStartAuto") } }
        do
            local limit = Descent.limit()
            for f = 0, Descent.max, Descent.check do
                local floor = math.max(1, f)
                DS_STARTS[#DS_STARTS + 1] = { floor, string.format(t("DescentStartFloor"), floor) .. (floor > limit and t("DescentLockedTag") or "") }
            end
        end
        local CQ_MAPS = { { "Auto", t("ConquestMapAuto") } }
        for _, m in ipairs(conquestMapList()) do
            local st, open = conquestMapState(m)
            local label = (st ~= nil and not open) and (m .. t("ConquestMapLockedTag")) or m
            CQ_MAPS[#CQ_MAPS + 1] = { m, label }
        end
        local function labelsOf(list)
            local out = {}
            for i, it in ipairs(list) do out[i] = it[2] end
            return out
        end
        local function indexOf(list, value)
            for i, it in ipairs(list) do if it[1] == value then return i end end
            return 1
        end
        local function valueOf(list, label)
            for _, it in ipairs(list) do if it[2] == label then return it[1] end end
            return nil
        end
        -- ReGui Combo 回呼：建立時是 (索引, 文字)，從選單選是 (文字, 文字) → 一律取文字
        local function comboLabel(a, b)
            if type(b) == "string" then return b end
            return a
        end
        -- 直接讀控制項目前的值（不依賴回呼）：Combo.Value = 顯示文字、Radiobox.Value = 布林
        local ctl: any = {}
        local function syncFromControls()
            pcall(function()
                if ctl.enable and type(ctl.enable.Value) == "boolean" then cfg.AutoEnabled = ctl.enable.Value end
                local m = ctl.mode and valueOf(AUTO_MODES, ctl.mode.Value)
                if m then cfg.AutoMode = m end
                local lv = ctl.raid and valueOf(RAID_LEVELS, ctl.raid.Value)
                if lv then cfg.RaidLevel = lv end
                local rk = ctl.raidKind and valueOf(RAID_KINDS, ctl.raidKind.Value)
                if rk then cfg.RaidKind = rk end
                local cqm = ctl.cqMap and valueOf(CQ_MAPS, ctl.cqMap.Value)
                if cqm then cfg.ConquestMap = cqm end
                local cql = ctl.cqLevel and valueOf(RAID_LEVELS, ctl.cqLevel.Value)
                if cql then cfg.ConquestLevel = cql end
                local gm = ctl.gt and valueOf(GT_MODES, ctl.gt.Value)
                if gm then cfg.GauntletMode = gm end
                local dm = ctl.ds and valueOf(DS_MODES, ctl.ds.Value)
                if dm then cfg.DescentMode = dm end
                local dst = ctl.dsStart and valueOf(DS_STARTS, ctl.dsStart.Value)
                if dst then cfg.DescentStart = dst end
                applyAutoFlags()
            end)
        end
        local function curMode()
            return autoModeOf()
        end

        local gtEls, raidEls, cqEls, dsEls, anyEls = {}, {}, {}, {}, {}
        -- 依目前模式顯示對應選項（元素的 .Visible）
        local function applyAutoVisible()
            local m = curMode()
            for _, el in ipairs(gtEls) do pcall(function() el.Visible = m == "Gauntlet" end) end
            for _, el in ipairs(raidEls) do pcall(function() el.Visible = m == "Raid" end) end
            for _, el in ipairs(cqEls) do pcall(function() el.Visible = m == "Conquest" end) end
            for _, el in ipairs(dsEls) do pcall(function() el.Visible = m == "Descent" end) end
            for _, el in ipairs(anyEls) do pcall(function() el.Visible = m ~= "Off" end) end
        end

        -- 總開關 / 模式只改設定，不觸發確認視窗（要按「開始」或存檔後回大廳）
        ctl.enable = CvM:Radiobox({
            Label = t("AutoEnable"), Value = cfg.AutoEnabled == true,
            Callback = function(_, v)
                pcall(function()
                    cfg.AutoEnabled = v == true
                    applyAutoFlags()
                end)
            end,
        })
        ctl.mode = CvM:Combo({
            Label = t("AutoMode"), Items = labelsOf(AUTO_MODES), Selected = indexOf(AUTO_MODES, curMode()),
            Callback = function(_, a, b)
                pcall(function()
                    local v = valueOf(AUTO_MODES, comboLabel(a, b))
                    if v then cfg.AutoMode = v; applyAutoFlags() end
                end)
                applyAutoVisible()
            end,
        })
        -- 按鈕列：開始（略過倒數立即開局）| 儲存（寫 automation.json）
        local autoBtns = CvM:Table({ MaxColumns = 2 })
        local btnRow = autoBtns:NextRow()
        btnRow:NextColumn():Button({
            Text = t("AutoStart"), Size = UDim2.new(1, 0, 0, 26),
            BackgroundColor3 = Color3.fromRGB(46, 160, 95),
            Callback = function()
                syncFromControls()
                local m = autoModeOf()
                if m == "Off" then dlog(t("AutoNeedMode")); return end
                if m == "Conquest" then
                    local mapName = pickConquestMap()
                    if not mapName then
                        dlog(t("ConquestNotOpen"))
                        return
                    end
                end
                local okSave = saveAutomation()
                dlog(okSave and (t("AutoSaved") .. AUTO_PATH) or t("AutoSaveFailed"))
                dlog(t("AutoStarting") .. m)
                farmStartNow = true   -- 交給開局執行緒：跳確認視窗後開局
            end,
        })
        btnRow:NextColumn():Button({
            Text = t("AutoSave"), Size = UDim2.new(1, 0, 0, 26),
            Callback = function()
                syncFromControls()
                local ok = saveAutomation()
                dlog(ok and (t("AutoSaved") .. AUTO_PATH) or t("AutoSaveFailed"))
            end,
        })

        ctl.raidKind = CvM:Combo({
            Label = t("RaidKind"), Items = labelsOf(RAID_KINDS), Selected = indexOf(RAID_KINDS, raidKind()),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(RAID_KINDS, comboLabel(a, b)); if v then cfg.RaidKind = v end end)
            end,
        })
        raidEls[#raidEls + 1] = ctl.raidKind
        ctl.raid = CvM:Combo({
            Label = t("RaidLevel"), Items = labelsOf(RAID_LEVELS), Selected = indexOf(RAID_LEVELS, raidLevel()),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(RAID_LEVELS, comboLabel(a, b)); if v then cfg.RaidLevel = v end end)
            end,
        })
        raidEls[#raidEls + 1] = ctl.raid
        ctl.cqMap = CvM:Combo({
            Label = t("ConquestMap"), Items = labelsOf(CQ_MAPS),
            Selected = indexOf(CQ_MAPS, tostring(cfg.ConquestMap or "Auto")),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(CQ_MAPS, comboLabel(a, b)); if v then cfg.ConquestMap = v end end)
            end,
        })
        cqEls[#cqEls + 1] = ctl.cqMap
        ctl.cqLevel = CvM:Combo({
            Label = t("ConquestLevel"), Items = labelsOf(RAID_LEVELS), Selected = indexOf(RAID_LEVELS, conquestLevel()),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(RAID_LEVELS, comboLabel(a, b)); if v then cfg.ConquestLevel = v end end)
            end,
        })
        cqEls[#cqEls + 1] = ctl.cqLevel
        ctl.gt = CvM:Combo({
            Label = t("GauntletMode"), Items = labelsOf(GT_MODES),
            Selected = indexOf(GT_MODES, cfg.GauntletMode == "Queue" and "Queue" or "Solo"),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(GT_MODES, comboLabel(a, b)); if v then cfg.GauntletMode = v end end)
            end,
        })
        gtEls[#gtEls + 1] = ctl.gt
        gtEls[#gtEls + 1] = CvM:SliderInt({
            Label = t("GauntletWave"), Value = math.clamp(tonumber(cfg.GauntletWave) or 30, 5, 150),
            Minimum = 5, Maximum = 150, Format = "%d",
            Callback = function(_, v) pcall(function() cfg.GauntletWave = math.clamp(math.floor(v / 5 + 0.5) * 5, 5, 150) end) end,
        })
        ctl.ds = CvM:Combo({
            Label = t("DescentMode"), Items = labelsOf(DS_MODES), Selected = indexOf(DS_MODES, Descent.mode()),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(DS_MODES, comboLabel(a, b)); if v then cfg.DescentMode = v end end)
            end,
        })
        dsEls[#dsEls + 1] = ctl.ds
        ctl.dsStart = CvM:Combo({
            Label = t("DescentStart"), Items = labelsOf(DS_STARTS), Selected = indexOf(DS_STARTS, tonumber(cfg.DescentStart) or 0),
            Callback = function(_, a, b)
                pcall(function() local v = valueOf(DS_STARTS, comboLabel(a, b)); if v then cfg.DescentStart = v end end)
            end,
        })
        dsEls[#dsEls + 1] = ctl.dsStart
        dsEls[#dsEls + 1] = CvM:SliderInt({
            Label = t("DescentFloor"), Value = Descent.target(), Minimum = 1, Maximum = Descent.max, Format = "%d",
            Callback = function(_, v) pcall(function() cfg.DescentFloor = math.floor(v + 0.5) end) end,
        })
        anyEls[#anyEls + 1] = CvM:SliderInt({
            Label = t("GauntletStartDelay"), Value = math.clamp(tonumber(cfg.GauntletStartDelay) or 10, 3, 60),
            Minimum = 3, Maximum = 60, Format = "%d s",
            Callback = function(_, v) pcall(function() cfg.GauntletStartDelay = v end) end,
        })
        applyAutoVisible()
        end)

        -- ══════════ Box ══════════
        safe("Box", function()
        local TabBox = Window:CreateTab({ Name = "Box" })
        table.insert(tabsList, TabBox)
        local CvB = TabBox:ScrollingCanvas({ Fill = true })

        CvB:Separator({ Text = t("SecCrates") })
        radio(CvB, "EnableCrates", "AutoCrates")
        CvB:SliderFloat({
            Label = t("CrateInterval"), Value = math.clamp(tonumber(cfg.CrateInterval) or 2, 1, 10),
            Minimum = 1, Maximum = 10, Format = "%.1f s",
            Callback = function(_, v) pcall(function() cfg.CrateInterval = v end) end,
        })

        CvB:Separator({ Text = t("CrateTiers") })
        local W_HELD, W_OPEN = 56, 56
        local crateTable = CvB:Table({ MaxColumns = 3, RowBackground = true })
        local hdr = crateTable:NextRow()
        hdr:NextColumn():Label({ Text = t("ColCrate"), Bold = true })
        fixCol(hdr:NextColumn(), W_HELD):Label({ Text = t("ColHeld"), Bold = true })
        fixCol(hdr:NextColumn(), W_OPEN):Label({ Text = t("ColOpen"), Bold = true })

        local heldLabels = {}
        for _, kind in ipairs(CRATE_ORDER) do
            local row = crateTable:NextRow()
            row:NextColumn():Label({ Text = t("Crate" .. kind) })
            heldLabels[kind] = fixCol(row:NextColumn(), W_HELD):Label({ Text = "0" })
            fixCol(row:NextColumn(), W_OPEN):Radiobox({
                Label = "", Value = cfg["Crate" .. kind] == true,
                Callback = function(_, v) pcall(function() cfg["Crate" .. kind] = v end) end,
            })
        end
        local totalLabel = CvB:Label({ Text = t("CrateTotal") .. "0" })

        local function refreshHeld()
            local h = heldCrates()
            local total = 0
            for _, kind in ipairs(CRATE_ORDER) do
                local n = h[kind] or 0
                total += n
                local lb = heldLabels[kind]
                if lb then pcall(function() lb.Text = tostring(n) end) end
            end
            pcall(function() totalLabel.Text = t("CrateTotal") .. tostring(total) end)
        end
        refreshHeld()
        crateConn = LP:GetAttributeChangedSignal("Crates"):Connect(function() pcall(refreshHeld) end)
        end)

        -- ══════════ Implant ══════════
        safe("Implant", function()
        local TabImp = Window:CreateTab({ Name = "Implant" })
        table.insert(tabsList, TabImp)
        local CvI = TabImp:ScrollingCanvas({ Fill = true })
        local summary, status, list
        local queued = false

        local function render()
            queued = false
            if _unloaded or not summary then return end
            local rows = Implant.ready and Implant.plan() or nil
            if not rows then
                summary.Text = t("ImplantNoData")
                return
            end
            local ids, total = Implant.sellable(rows)
            summary.Text = string.format(t("ImplantSummary"), #rows, Implant.Most, #ids, total)
            status.Text = Implant.status ~= "" and Implant.status or (Implant.changed and t("ImplantChanged") or "-")
            local lines = {}
            for i, row in ipairs(rows) do
                local parts = {}
                for _, line in ipairs(type(row.item.Lines) == "table" and row.item.Lines or {}) do
                    parts[#parts + 1] = string.format("%s %s", t("ImplantStat" .. tostring(line[1])), tostring(line[2]))
                end
                lines[i] = string.format("[%s] %s  %s %s  (%s)", row.keep and t(row.keep) or t("SellTag"),
                    tostring(row.score or "?"), Implant.nameOf(row.item), tostring(row.item.Value), table.concat(parts, ", "))
            end
            list.Text = table.concat(lines, "\n")
        end
        -- 同一輪多次變動只重畫一次；一律交給 UI 執行緒
        local function refresh()
            if queued then return end
            queued = true
            runOnUi(render)
        end

        local function slider(key, lo, hi, format)
            CvI:SliderInt({
                Label = t(key), Value = math.clamp(tonumber(cfg[key]) or lo, lo, hi), Minimum = lo, Maximum = hi, Format = format,
                Callback = function(_, v) pcall(function() cfg[key] = math.floor(v + 0.5); refresh() end) end,
            })
        end

        CvI:Separator({ Text = t("SecImplantAuto") })
        check(CvI, "ImplantAutoSell", "ImplantAutoSell", function() Implant.fails = 0 end)
        slider("ImplantMaxBag", 0, Implant.Most, "%d")
        check(CvI, "ImplantAutoLock", "ImplantAutoLock", function() Implant.fails = 0 end)
        slider("ImplantLockScore", 50, 100, "%d")
        check(CvI, "ImplantAutoOpen", "ImplantAutoOpen", function() Implant.fails = 0 end)

        CvI:Separator({ Text = t("SecImplantRule") })
        slider("ImplantKeepScore", 0, 100, "%d")
        slider("ImplantKeepBest", 0, 5, "%d")
        for tier = 3, 5 do check(CvI, "ImplantSell" .. tier, "ImplantSell" .. tier, refresh) end

        CvI:Separator({ Text = t("SecImplantStats") })
        local statTable = CvI:Table({ MaxColumns = 2 })
        local statRow
        for i, stat in ipairs(Implant.STATS) do
            if i % 2 == 1 then statRow = statTable:NextRow() end
            check(statRow:NextColumn(), "ImplantStat" .. stat, "ImplantStat" .. stat, refresh)
        end

        CvI:Separator({ Text = t("SecImplantList") })
        summary = CvI:Label({ Text = "-", TextWrapped = true })
        status = CvI:Label({ Text = "-", TextWrapped = true })
        CvI:Button({
            Text = t("ImplantSellNow"), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = Color3.fromRGB(170, 55, 55),
            Callback = function() pcall(Implant.sellNow) end,
        })
        list = CvI:Label({ Text = "-", TextWrapped = true })

        Implant.refresh = refresh
        refresh()
        Implant.conn = LP:GetAttributeChangedSignal("Implants"):Connect(refresh)
        end)

        -- ══════════ Set ══════════
        safe("Set", function()
        local TabSet = Window:CreateTab({ Name = "Set" })
        table.insert(tabsList, TabSet)
        local CvS = TabSet:ScrollingCanvas({ Fill = true })

        safe("Set/Language", function()
        CvS:Separator({ Text = t("LangLabel") })
        CvS:Combo({
            Label = t("LangLabel"), Selected = cfg.Language == "en-us" and "en-us" or "zh-tw",
            Items = { ["en-us"] = "English", ["zh-tw"] = "繁體中文" },
            Callback = function(_, code)
                pcall(function()
                    if cfg.Language ~= code then
                        cfg.Language = code
                        saveConfig()
                        runOnUi(rebuildGUI)
                    end
                end)
            end,
        })
        end)

        -- 主題下拉要用「名稱 → 名稱」字典
        safe("Set/Theme", function()
        if type(ReGui.ThemeConfigs) ~= "table" then return end
        local themeItems = {}
        for name in pairs(ReGui.ThemeConfigs) do themeItems[name] = tostring(name) end
        CvS:Combo({
            Label = t("ThemeLabel"), Selected = themeName, Items = themeItems,
            Callback = function(_, name)
                pcall(function()
                    cfg.Theme = name
                    if Window then Window:SetTheme(name) end
                end)
                -- 換主題會把字體大小套回主題預設，稍後重新套用語言字體大小
                task.delay(0.1, function() pcall(applyFontSizes, tabsList) end)
            end,
        })
        end)

        safe("Set/Config", function()
        CvS:Separator({ Text = t("Configuration") })
        check(CvS, "AutoLoadConfig", "AutoLoadConfig")
        check(CvS, "AutoSaveConfig", "AutoSaveConfig", function() pcall(saveConfig) end)
        check(CvS, "DebugLog", "DebugLog")
        local isEn = (cfg.Language == "en-us")
        CvS:Checkbox({
            Label = isEn and "Skip Pre-Load Gate (not recommended)" or "跳過啟動安全檢測（不建議）",
            Value = readSkipGate(),
            Callback = function(_, v) writeSkipGate(v == true) end,
        })
        local GateRow = CvS:Row({ Expanded = true })
        GateRow:Button({
            Text = isEn and "Enable Check (rec.)" or "開啟檢測（建議）",
            Callback = function()
                writeSkipGate(false)
                dlog(isEn and "[Gate] Pre-Load Gate enabled" or "[安全檢測] 已開啟啟動前安全檢測")
                runOnUi(rebuildGUI)
            end,
        })
        GateRow:Button({
            Text = isEn and "Disable Check (not rec.)" or "關閉檢測（不建議）",
            Callback = function()
                writeSkipGate(true)
                dlog(isEn and "[Gate] Pre-Load Gate disabled" or "[安全檢測] 已關閉啟動前安全檢測（不建議）")
                runOnUi(rebuildGUI)
            end,
        })
        end)

        safe("Set/Console", function()
        dbgConsole = nil
        dbgConsole = CvS:Console({
            ReadOnly = true, AutoScroll = true, MaxLines = 300, Border = true,
            TextWrapped = true, Size = UDim2.new(1, 0, 0, 120),
            Value = table.concat(dbgLines, "\n"),   -- 已包含尚未寫入的行，下方清空待寫佇列
        })
        table.clear(dbgPending)
        end)

        safe("Set/Buttons", function()
        local BtnRow = CvS:Row({ Expanded = true })
        BtnRow:Button({ Text = t("SaveConfig"), Callback = function() pcall(saveConfig) end })
        BtnRow:Button({ Text = t("LoadConfig"), Callback = function() pcall(loadConfig, false) end })
        BtnRow:Button({ Text = t("Unload"), Callback = function() pcall(unload); dlog(t("UnloadedSuccess")) end })
        end)
        end)

        -- 建立完成後切回 Main（TabsWindow 預設會停在最後建立的分頁）
        if TabMain then pcall(function() Window:SetActiveTab(TabMain) end) end

        -- 中英文字體大小（同 GTD 大廳：主題套用完後再改，避免被主題覆蓋）
        task.delay(0.1, function() pcall(applyFontSizes, tabsList) end)
    end)
    rebuilding = false
    if not okBuild and buildErr then
        warn("[ZOL] rebuildGUI: " .. tostring(buildErr))
        pcall(dlog, "[rebuildGUI] " .. tostring(buildErr))
    end
end

-- RightShift 顯示 / 隱藏視窗
uiConn = UIS.InputBegan:Connect(function(input, processed)
    if processed or _unloaded then return end
    if input.KeyCode == Enum.KeyCode.RightShift and Window then
        pcall(function() Window:ToggleVisibility() end)
    end
end)

if not ReGui then warn("[ZOL] ReGui 載入失敗，大廳介面無法建立") end
runOnUi(rebuildGUI)

-- Console 寫入迴圈（由 UI 執行緒開出）
runOnUi(function() task.spawn(function()
    while not _unloaded do
        task.wait(0.2)
        if dbgConsole and #dbgPending > 0 then
            local lines = dbgPending
            dbgPending = {}
            for _, line in ipairs(lines) do
                pcall(function() dbgConsole:AppendText(line) end)
            end
        end
    end
end) end)

pcall(dlog, t("LoadedSuccess"))
dlog(gymOnInput and "[ZOL] 已找到 Gym.onInput（走遊戲點擊流程）" or "[ZOL] 找不到 Gym.onInput，改用退回路徑")
