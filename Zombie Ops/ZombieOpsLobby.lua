-- ╔══════════════════════════════════════════════════════════════╗
-- ║  Z日行動 (Zombie Ops) 大廳 - 自動修練 · 2026/12/05            ║
-- ║  大廳 PlaceId 137591092988284（任務伺服器依 ZY_Mission 排除）  ║
-- ║  介面：Dear-ReGui · 中英雙語 · 配置儲存 · RightShift 顯示/隱藏║
-- ╠══════════════════════════════════════════════════════════════╣
-- ║  遊戲機制（Client.Gym，唯讀分析）：                           ║
-- ║   · 站上啞鈴墊後 Character 屬性 Curling = true                ║
-- ║   · 每次點擊由 Gym.onInput 送 Remotes.Gym:FireServer("Click") ║
-- ║     並以 1 秒滑動視窗限制最多 Strength.Clicks (6) 下          ║
-- ║   · 角色移動/跳躍時遊戲自己送 "Stop" 離開修練                 ║
-- ║   · 擁有自動點擊通行證 (Robux.autoClicks) 時遊戲自動滿速      ║
-- ╠══════════════════════════════════════════════════════════════╣
-- ║  作法：從 VirtualInput 的處理清單找出 Gym 自己的 onInput，    ║
-- ║  只呼叫這一個（不廣播給武器/技能等其他模組），                ║
-- ║  封包、頻率限制、進度條特效全部由遊戲自己的程式處理。         ║
-- ║  找不到 onInput 時退回：自行以相同 1 秒視窗限制送 "Click"。   ║
-- ║  自動重生：條件同 REBIRTH! 按鈕（等級達 RebirthAt 且未達上限）║
-- ╠══════════════════════════════════════════════════════════════╣
-- ║  獎勵 / 箱子（Client.Rewards、Client.Store 唯讀分析）：       ║
-- ║   · 每日登入：DailyReady 時 Rewards:FireServer("Claim")       ║
-- ║   · 任務：Challenges 屬性(JSON) 已完成未領取 →                ║
-- ║     Rewards:FireServer("Quest", Daily/Weekly/Vault, 編號)     ║
-- ║   · 開箱：Crates 屬性有持有數 → Shop:FireServer("OpenCrate")  ║
-- ║     只開已持有的箱子，不送 BuyCrate                           ║
-- ╚══════════════════════════════════════════════════════════════╝

if typeof(gethui) ~= "function" then return end
local _okHui, _hui = pcall(function() return gethui() end)
if not _okHui or not _hui then return end

-- 傳送佇列：大廳 → 任務傳送後自動重新執行 keysystem（再由它載入任務腳本）
-- 與 ZombieOps.lua 共用同一個旗標 _ZO_TPQueued：先清空佇列再排入，
-- 不論由任務腳本轉載或單獨執行本腳本，同一 session 佇列裡都只會有一筆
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

local REGUI_URL = "https://gist.githubusercontent.com/Tseting-nil/169b7303e1418cb301bad5ab427e9351/raw/372563922422a685b9b10a8b9c65256107ce4b23/GUI:ReGui"
local okUi, ReGui = pcall(function()
    local fn = loadstring(game:HttpGet(REGUI_URL))
    return fn and fn()
end)
if not okUi or type(ReGui) ~= "table" then ReGui = nil end

local Players     = game:GetService("Players")
local RunSvc      = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local RS          = game:GetService("ReplicatedStorage")
local UIS         = game:GetService("UserInputService")
local LP         = Players.LocalPlayer

-- ══════════════════════════════════════════════════════════════
-- 重複注入守衛
-- ══════════════════════════════════════════════════════════════
if getgenv()._ZOL and getgenv()._ZOL.Unload then pcall(getgenv()._ZOL.Unload) end
getgenv()._ZOL = {}

-- ══════════════════════════════════════════════════════════════
-- 除錯日誌：只寫入 UI Console
-- ══════════════════════════════════════════════════════════════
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
    -- 不在呼叫端直接寫 UI：Heartbeat 內呼叫過遊戲函式的執行緒沒有 Plugin 權限，
    -- 改由 UI 執行緒（腳本底部的 flush 迴圈）統一寫入 Console
    dbgPending[#dbgPending + 1] = line
    if #dbgPending > 300 then table.remove(dbgPending, 1) end
end

-- ══════════════════════════════════════════════════════════════
-- i18n
-- ══════════════════════════════════════════════════════════════
local currentLang = "zh"
pcall(function()
    local path = "Tsetingnil_script/keysystem.json"
    if isfile and isfile(path) and readfile then
        local ok, data = pcall(HttpService.JSONDecode, HttpService, readfile(path))
        local sl = ok and type(data) == "table" and (data.script_language or data.language) or nil
        if sl then
            sl = tostring(sl):lower()
            if sl:find("chinese") or sl:find("zh") then currentLang = "zh"
            elseif sl:find("english") or sl:find("en") then currentLang = "en" end
        end
    end
end)

local i18n = {
    ["zh-tw"] = {
        TabTrain = "修練", TabSettings = "設定",
        SecTrain = "自動修練", EnableTrain = "啟用自動點擊修練",
        ClickRate = "每秒點擊數",
        SecRebirth = "自動重生", EnableRebirth = "啟用自動重生",
        TabRewards = "獎勵 / 箱子",
        SecDaily = "每日登入獎勵", EnableDaily = "自動領取每日登入獎勵",
        SecQuests = "每日 / 每週任務", EnableQuests = "自動領取已完成的任務獎勵",
        SecCrates = "自動開箱", EnableCrates = "自動開啟已持有的箱子",
        CrateInterval = "每次開箱間隔",
        CrateTiers = "要開啟的箱子種類",
        ColCrate = "箱子", ColHeld = "持有", ColOpen = "開啟", CrateTotal = "持有箱子總數：",
        CrateStandard = "Standard 標準箱", CrateMilitary = "Military 軍用箱", CratePrototype = "Prototype 原型箱",
        CrateMutagen = "Mutagen 突變箱", CrateMythic = "Mythic 神話箱",
        Configuration = "配置儲存與載入", AutoLoadConfig = "自動載入配置",
        DebugLog = "除錯日誌 (只顯示於下方 Console)",
        SaveConfig = "儲存配置", LoadConfig = "載入配置", Unload = "卸載腳本",
        SecGauntlet = "無盡模式掛機 (THE GAUNTLET)", EnableGauntlet = "回到大廳自動開下一局",
        GauntletMode = "開局方式", GauntletSolo = "單人 (PLAY SOLO)", GauntletQueue = "排隊配對 (JOIN QUEUE)",
        GauntletWave = "目標波次 (級距 5，任務端守住後離開)", GauntletStartDelay = "確認倒數 (秒，結束自動開局)",
        FarmDlgTitle = "Z日行動 無盡模式掛機", FarmDlgDesc = "即將自動開始 THE GAUNTLET\n%s · 守住第 %d 波後離開重開",
        FarmDlgHint = "倒數結束將自動開局；取消會關閉掛機", FarmDlgConfirm = "確認", FarmDlgCancel = "取消",
        FarmCancelled = "[Gauntlet] 使用者取消，已關閉無盡模式掛機（回大廳不再自動開局）",
        LangLabel = "Language / 語言", ThemeLabel = "主題", ConsoleTitle = "Z日行動 大廳 (v1.1)",
        ConfigSaveSuccess = "[ZOL] 配置已儲存 -> ", ConfigWriteFailed = "[ZOL] 寫入失敗: ",
        ConfigLoadSuccess = "[ZOL] 配置載入成功", ConfigAutoBypass = "[ZOL] 自動載入已關閉，略過",
        LoadedSuccess = "[ZOL] 載入完成", UnloadedSuccess = "已卸載",
    },
    ["en-us"] = {
        TabTrain = "Training", TabSettings = "Settings",
        SecTrain = "Auto Training", EnableTrain = "Enable auto-click training",
        ClickRate = "Clicks per second",
        SecRebirth = "Auto Rebirth", EnableRebirth = "Enable auto rebirth",
        TabRewards = "Rewards / Crates",
        SecDaily = "Daily Login Reward", EnableDaily = "Auto-claim daily login reward",
        SecQuests = "Daily / Weekly Challenges", EnableQuests = "Auto-claim completed challenge rewards",
        SecCrates = "Auto Open Crates", EnableCrates = "Auto-open crates you hold",
        CrateInterval = "Delay between crates",
        CrateTiers = "Crate types to open",
        ColCrate = "Crate", ColHeld = "Held", ColOpen = "Open", CrateTotal = "Total crates held: ",
        CrateStandard = "Standard crate", CrateMilitary = "Military crate", CratePrototype = "Prototype crate",
        CrateMutagen = "Mutagen crate", CrateMythic = "Mythic crate",
        Configuration = "Configuration", AutoLoadConfig = "Auto Load Config",
        DebugLog = "Debug log (console below only)",
        SaveConfig = "Save Config", LoadConfig = "Load Config", Unload = "Unload Script",
        SecGauntlet = "Endless farm (THE GAUNTLET)", EnableGauntlet = "Start the next run when back in the lobby",
        GauntletMode = "Start via", GauntletSolo = "Solo (PLAY SOLO)", GauntletQueue = "Matchmaking (JOIN QUEUE)",
        GauntletWave = "Target wave (step 5, mission side leaves once held)", GauntletStartDelay = "Confirm countdown (s, then auto start)",
        FarmDlgTitle = "Zombie Ops Gauntlet Farm", FarmDlgDesc = "THE GAUNTLET is about to start\n%s · leave and restart after wave %d",
        FarmDlgHint = "Starts automatically when the countdown ends; Cancel turns the farm off", FarmDlgConfirm = "Confirm", FarmDlgCancel = "Cancel",
        FarmCancelled = "[Gauntlet] Cancelled by user, Gauntlet farm turned off (no auto start in the lobby)",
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

-- ══════════════════════════════════════════════════════════════
-- 遊戲模組（唯讀 require；找不到 Gym 代表不在大廳，直接退出）
-- ══════════════════════════════════════════════════════════════
local Client = LP:WaitForChild("PlayerScripts"):WaitForChild("Client", 10)
if not Client or not Client:FindFirstChild("Gym") then return end
-- 註：Gauntlet 等任務會在大廳 Place 的同一個伺服器原地開局（ZY_Phase 由 "Lobby" 變成任務階段），
-- 本腳本在任務中照常常駐：修練要站上啞鈴墊、開箱要有 ShopCounter、掛機開局只在 ZY_Phase = "Lobby" 時動作

local Strength, Robux, VirtualInput, GymRemote = nil, nil, nil, nil
pcall(function() Strength = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Strength")) end)
pcall(function() Robux = require(RS.Shared.Config.Robux) end)
pcall(function() VirtualInput = require(Client.VirtualInput) end)
pcall(function() GymRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Gym", 5) end)

-- 獎勵 / 箱子（唯讀 require 設定模組；遠程名稱同 Client.Rewards / Client.Store 的 Net.get）
local RewardsRemote, ShopRemote, LootRemote, LootCfg, RewardsCfg = nil, nil, nil, nil, nil
pcall(function()
    local remotes = RS:WaitForChild("Remotes", 5)
    if not remotes then return end
    RewardsRemote = remotes:WaitForChild("Rewards", 5)
    ShopRemote = remotes:WaitForChild("Shop", 5)
    LootRemote = remotes:FindFirstChild("Loot")
end)
pcall(function() LootCfg = require(RS.Shared.Config.Loot) end)
pcall(function() RewardsCfg = require(RS.Shared.Config.Rewards) end)

local MAX_CLICKS = (Strength and tonumber(Strength.Clicks)) or 6

-- 從 VirtualInput.press 的 upvalue（按下處理清單）找出 Gym 的 onInput
local gymOnInput = nil
pcall(function()
    local getUps = (debug :: any).getupvalues   -- 執行器擴充
    if not VirtualInput or typeof(getUps) ~= "function" then return end
    for _, v in pairs(getUps(VirtualInput.press)) do
        if type(v) == "table" then
            for _, f in ipairs(v) do
                if type(f) == "function" then
                    local src = debug.info(f, "s")
                    if type(src) == "string" and src:sub(-4) == ".Gym" then gymOnInput = f end
                end
            end
        end
    end
end)

-- ══════════════════════════════════════════════════════════════
-- 設定
-- ══════════════════════════════════════════════════════════════
getgenv().ZOLConfig = {
    Language = (currentLang == "en") and "en-us" or "zh-tw",
    TrainEnabled = false, ClickRate = MAX_CLICKS, AutoRebirth = false,
    AutoDaily = false, AutoQuests = false,
    AutoCrates = false, CrateInterval = 2,
    CrateStandard = true, CrateMilitary = true, CratePrototype = true, CrateMutagen = true, CrateMythic = true,
    -- 無盡模式掛機（與任務腳本共用 gauntlet.json）
    GauntletFarm = false, GauntletMode = "Solo", GauntletWave = 30, GauntletStartDelay = 10,
    Theme = "DarkTheme",
    AutoLoadConfig = true, DebugLog = false,
}
local cfg = getgenv().ZOLConfig
local _unloaded = false

local CONFIG_PATH = "Tsetingnil_script\\ZombieOps\\lobby.json"
local rebuildGUI

-- 無盡模式掛機的設定獨立存在 gauntlet.json（依玩家 UserId 分開），lobby.json 不存也不讀
local FARM_KEYS = { GauntletFarm = true, GauntletMode = true, GauntletWave = true, GauntletStartDelay = true }

local function saveConfig()
    pcall(function()
        pcall(function()
            if not isfolder("Tsetingnil_script") then makefolder("Tsetingnil_script") end
            if not isfolder("Tsetingnil_script\\ZombieOps") then makefolder("Tsetingnil_script\\ZombieOps") end
        end)
        local out = {}
        for k, v in pairs(cfg) do
            if not FARM_KEYS[k] then out[k] = v end
        end
        local okJ, json = pcall(HttpService.JSONEncode, HttpService, out)
        if not okJ then return end
        local okW, err = pcall(writefile, CONFIG_PATH, json)
        dlog(okW and (t("ConfigSaveSuccess") .. CONFIG_PATH) or (t("ConfigWriteFailed") .. tostring(err)))
    end)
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
        dlog(t("ConfigLoadSuccess"))
        if not isStartup and rebuildGUI then pcall(rebuildGUI) end
    end)
end

pcall(loadConfig, true)

-- ══════════════════════════════════════════════════════════════
-- 無盡模式掛機 THE GAUNTLET（大廳端：自動開局）
--  · 大廳 PLAY SOLO / JOIN QUEUE = Remotes.Play:FireServer("Solo" / "Queue", 任務鍵, 1)（Client.Play 的 ask()），
--    任務鍵 = Config.Missions 中 Trials=true 的那個（Stadium）。
--  · 任務端腳本守住目標波次後送 Leave 回到這裡，本腳本讀 gauntlet.json 發現掛機開啟，等延遲後自動開局。
--  · 掛機設定獨立存在 gauntlet.json（{ [UserId] = {...} }），不寫進 lobby.json；與任務端共用同一筆。
--  · 每 25 秒仍在大廳就重送一次，最多 5 次（例如隊伍狀態不允許時不會一直送）。
-- ══════════════════════════════════════════════════════════════
local FARM_PATH = "Tsetingnil_script\\ZombieOps\\gauntlet.json"
local PlayRemote, TRIALS_KEY = nil, nil
pcall(function() PlayRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Play", 5) end)
pcall(function()
    local M = require(RS.Shared.Config.Missions)
    -- 優先 Stadium → 名稱 THE GAUNTLET → 任一 Trials（pairs 順序不固定，不能取最後一個）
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

-- gauntlet.json 格式：{ ["玩家 UserId"] = { GauntletFarm = ..., GauntletMode = ..., ... } }
-- 每個帳號一筆；寫入時先讀出整份檔案，只改自己這筆中本腳本負責的欄位（任務端的 GauntletContinue 等保留）
local function readFarmAll()
    local ok, tbl = pcall(function()
        if not (isfile and isfile(FARM_PATH)) then return nil end
        return HttpService:JSONDecode(readfile(FARM_PATH))
    end)
    if not ok or type(tbl) ~= "table" then return {} end
    if tbl.Enabled ~= nil or tbl.Mode ~= nil or tbl.TargetWave ~= nil then return {} end   -- 舊版單一格式：捨棄
    return tbl
end

local FARM_UID = tostring(LP.UserId)
local farmSynced = nil
local function writeFarmFile()
    local mine = {}
    for k in pairs(FARM_KEYS) do mine[k] = cfg[k] end
    local okM, mineJson = pcall(HttpService.JSONEncode, HttpService, mine)
    if not okM or mineJson == farmSynced then return end
    local all = readFarmAll()
    local rec = type(all[FARM_UID]) == "table" and all[FARM_UID] or {}
    for k, v in pairs(mine) do rec[k] = v end
    all[FARM_UID] = rec
    local ok, json = pcall(HttpService.JSONEncode, HttpService, all)
    if not ok then return end
    pcall(function()
        if not isfolder("Tsetingnil_script") then makefolder("Tsetingnil_script") end
        if not isfolder("Tsetingnil_script\\ZombieOps") then makefolder("Tsetingnil_script\\ZombieOps") end
        writefile(FARM_PATH, json)
        farmSynced = mineJson
    end)
end

-- 載入時讀自己這筆（任務端可能剛改過開關 / 目標）
do
    local rec = readFarmAll()[FARM_UID]
    if type(rec) == "table" then
        for k in pairs(FARM_KEYS) do
            local v = rec[k]
            if v ~= nil and type(v) == type(cfg[k]) then cfg[k] = v end
        end
    end
end

local farmSentAt, farmTries, farmSyncAt = 0, 0, 0

-- Heartbeat 只負責同步 gauntlet.json；開局（含確認對話框）在下方獨立執行緒處理
local function gauntletLobbyStep()
    local now = os.clock()
    if now >= farmSyncAt then farmSyncAt = now + 2; writeFarmFile() end
end

-- ══════════════════════════════════════════════════════════════
-- 自動確認進入戰鬥（做法同 GTD API Queueload 的 showConfirmDialog）：
--  · 回到大廳、掛機開啟時先跳確認對話框（玩家頭像 + 說明 + 「確認 (倒數)」/「取消」），
--    倒數 = 「開局前延遲」秒；倒數結束自動確認 → 送開局。
--  · 按「確認」立即開局；按「取消」= 關閉掛機並寫回 gauntlet.json（持久：之後回大廳都不會再自動開局，
--    要在大廳 Main 頁或任務端重新打開）。
--  · 對話框在載入時就開好的獨立執行緒建立：Heartbeat 會呼叫遊戲函式（修練），
--    同一執行緒建立 gethui UI 會報 lacking capability Plugin。
-- ══════════════════════════════════════════════════════════════
local function showFarmConfirm(seconds)
    local mode = cfg.GauntletMode == "Queue" and t("GauntletQueue") or t("GauntletSolo")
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
    title.Text = t("FarmDlgTitle")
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
    desc.Text = string.format(t("FarmDlgDesc"), mode, math.floor((tonumber(cfg.GauntletWave) or 30) / 5 + 0.5) * 5)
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
        if _unloaded or not cfg.GauntletFarm then decided = "off"; break end
        local left = math.max(0, math.ceil(deadline - os.clock()))
        okBtn.Text = string.format("%s (%d)", t("FarmDlgConfirm"), left)
        if os.clock() >= deadline then decided = "confirm"; break end
        task.wait(0.1)
    end
    pcall(function() gui:Destroy() end)
    return decided
end

-- 是否在大廳狀態：ZY_Phase = "Lobby"；沒有 ZY_Phase 時以「沒有任務 + 有 ShopCounter」判斷
local function inLobbyState()
    local ph = workspace:GetAttribute("ZY_Phase")
    if ph ~= nil then return ph == "Lobby" end
    if workspace:GetAttribute("ZY_Mission") ~= nil then return false end
    return #game:GetService("CollectionService"):GetTagged("ShopCounter") > 0
end

-- 重新讀 gauntlet.json 自己這筆（任務端可能改過開關 / 波次）
local function reloadFarmFile()
    local rec = readFarmAll()[FARM_UID]
    if type(rec) ~= "table" then return end
    for k in pairs(FARM_KEYS) do
        local v = rec[k]
        if v ~= nil and type(v) == type(cfg[k]) then cfg[k] = v end
    end
    pcall(function() farmSynced = HttpService:JSONEncode((function()
        local mine = {}
        for k in pairs(FARM_KEYS) do mine[k] = cfg[k] end
        return mine
    end)()) end)
end

local farmThreadStarted = false
local function startFarmThread()
    if farmThreadStarted then return end
    farmThreadStarted = true
    task.spawn(function()
        -- Gauntlet 在同一個伺服器原地開局 / 結束（不傳送）：每次「回到大廳」都重新計次、重讀設定、跳確認視窗；
        -- 不在大廳時（任務進行中）一律不送開局
        local wasLobby = false
        while not _unloaded do
            task.wait(0.5)
            local lobbyNow = inLobbyState()
            if lobbyNow and not wasLobby then
                farmTries, farmSentAt = 0, 0
                reloadFarmFile()
            end
            wasLobby = lobbyNow
            if not lobbyNow then continue end
            if cfg.GauntletFarm and PlayRemote and TRIALS_KEY and farmTries < 5
                and (farmSentAt == 0 or os.clock() - farmSentAt >= 25) then
                if farmTries == 0 then
                    dlog(string.format("[Gauntlet] 掛機開啟：跳出確認視窗，%d 秒後自動開局", tonumber(cfg.GauntletStartDelay) or 10))
                    local okD, r = pcall(showFarmConfirm, tonumber(cfg.GauntletStartDelay) or 10)
                    if not okD then
                        dlog("[Gauntlet] 確認視窗建立失敗，直接開局：" .. tostring(r))
                        r = "confirm"
                    end
                    if r == "cancel" then
                        cfg.GauntletFarm = false
                        writeFarmFile()
                        dlog(t("FarmCancelled"))
                        if rebuildGUI then task.defer(function() pcall(rebuildGUI) end) end
                        continue
                    elseif r ~= "confirm" then
                        continue
                    end
                end
                farmTries += 1
                farmSentAt = os.clock()
                local mode = cfg.GauntletMode == "Queue" and "Queue" or "Solo"
                dlog(string.format("[Gauntlet] 送出開局 %s %s（第 %d 次）", mode, TRIALS_KEY, farmTries))
                pcall(function() PlayRemote:FireServer(mode, TRIALS_KEY, 1) end)
            end
        end
    end)
end
startFarmThread()   -- 在主程式（尚未呼叫任何遊戲函式）的執行緒開出來

-- 開局狀態（Play 遠程 OnClientEvent）只記錄到日誌
local playConn = nil
if PlayRemote and PlayRemote:IsA("RemoteEvent") then
    playConn = PlayRemote.OnClientEvent:Connect(function(kind, a, b)
        if not cfg.GauntletFarm then return end
        dlog(string.format("[Gauntlet] 開局回應：%s %s %s", tostring(kind), tostring(a), tostring(b)))
    end)
end

-- ══════════════════════════════════════════════════════════════
-- 自動點擊修練
-- ══════════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════════
-- 自動重生：條件與遊戲 REBIRTH! 按鈕相同
--   StrengthLevel >= RebirthAt 且 Strength.canRebirth(Rebirths)
-- 符合時送與遊戲確認後相同的 Gym:FireServer("Rebirth")；
-- 送出後等 Rebirths 屬性變化（或 8 秒逾時）才允許下一次，避免重複送
-- ══════════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════════
-- 每日登入獎勵：DailyReady 屬性為 true 時送 Rewards:FireServer("Claim")
-- （等同 Client.Rewards 的 CLAIM 按鈕）。同一次可領取最多嘗試 3 次，每次間隔 8 秒
-- ══════════════════════════════════════════════════════════════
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

-- ══════════════════════════════════════════════════════════════
-- 每日 / 每週 / Vault 任務：Challenges 屬性是 JSON
--   { Daily = {{編號, 進度, 已完成, 已領取}, ...}, Weekly = {...}, Vault = {...}, ... }
-- 已完成且未領取時送 Rewards:FireServer("Quest", 類別, 編號)（同 CLAIM 按鈕）
-- 每筆最多嘗試 3 次、每次間隔 6 秒；已領取後清除紀錄，隔天同編號可再領
-- ══════════════════════════════════════════════════════════════
local questSent: { [string]: { t: number, n: number } } = {}
local nextQuestCheck = 0

local function questStep()
    local now = os.clock()
    if not cfg.AutoQuests or not RewardsRemote or now < nextQuestCheck then return end
    nextQuestCheck = now + 1.5
    local okJ, state = pcall(HttpService.JSONDecode, HttpService, LP:GetAttribute("Challenges") or "")
    if not okJ or type(state) ~= "table" then return end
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

-- ══════════════════════════════════════════════════════════════
-- 自動開箱：持有數量讀 Crates 屬性（"種類=數量,..."，同 Loot.held）
-- 與 Client.Store 相同的條件：在大廳（有 ShopCounter）且持有數量 > 0，
-- 送 Shop:FireServer("OpenCrate", 種類)。只開已持有的箱子，絕不送 BuyCrate。
-- 送出後等該種類數量減少（或 6 秒逾時）才送下一個；同種類連續逾時 3 次就停手
-- ══════════════════════════════════════════════════════════════
local CRATE_ORDER = { "Standard", "Military", "Prototype", "Mutagen", "Mythic" }

local function crateOrder()
    if LootCfg and type(LootCfg.Order) == "table" then return LootCfg.Order end
    return CRATE_ORDER
end

-- 自己解析 Crates 屬性（格式同 Loot.held）。不要呼叫遊戲模組的 Loot.held：
-- 從執行器執行緒呼叫遊戲 closure 後，該執行緒會失去 Plugin 權限，
-- 之後在同一執行緒建立 / 修改 gethui 底下的 UI 會報
-- "cannot access 'Instance' (lacking capability Plugin)"（Set 分頁因此建立失敗）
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

local conn = RunSvc.Heartbeat:Connect(function()
    if _unloaded then return end
    local okD, errD = pcall(dailyStep)
    if not okD then dlog("[daily] " .. tostring(errD)) end
    local okQ, errQ = pcall(questStep)
    if not okQ then dlog("[quest] " .. tostring(errQ)) end
    local okC, errC = pcall(crateStep)
    if not okC then dlog("[crate] " .. tostring(errC)) end
    local okG, errG = pcall(gauntletLobbyStep)
    if not okG then dlog("[gauntlet] " .. tostring(errG)) end
    local okR, errR = pcall(rebirthStep)
    if not okR then dlog("[rebirth] " .. tostring(errR)) end
    local ok, err = pcall(trainStep)
    if not ok then dlog("[step] " .. tostring(err)) end
end)

-- ══════════════════════════════════════════════════════════════
-- 卸載
-- ══════════════════════════════════════════════════════════════
local Window: any = nil
local uiConn: RBXScriptConnection? = nil
local crateConn: RBXScriptConnection? = nil
local function unload()
    _unloaded = true
    pcall(function() conn:Disconnect() end)
    pcall(function() if lootConn then lootConn:Disconnect() end end)
    pcall(function() if playConn then playConn:Disconnect() end end)
    pcall(function() if uiConn then uiConn:Disconnect() end end)
    pcall(function() if crateConn then crateConn:Disconnect() end end)
    pcall(function() if Window then Window:Close() end end)
    getgenv()._ZOL = nil
end
getgenv()._ZOL.Unload = unload

-- ══════════════════════════════════════════════════════════════
-- GUI：Dear-ReGui（API 參考：自製UI/Dear-ReGui修改/ReGui_API參考.md）
-- 分頁：Main（修練 / 重生 / 獎勵）· Box（箱子）· Set（設定）
-- 箱子表格寫法參考 花園塔房非上傳/介面/大廳介面.lua 的抽取頁：
--   Table + RowBackground，固定窄欄用 RawObject + UIFlexItem(None)，第一欄填滿
-- ══════════════════════════════════════════════════════════════
-- 中英文字體大小，數值同 GTD 大廳（花園塔房非上傳/介面/大廳介面.lua）：
--   內容文字 英文 14 / 中文 16；分頁標籤 英文 14 / 中文 18，字型 Ubuntu
local function fontSize() return cfg.Language == "en-us" and 14 or 16 end
local function tabFontSize() return cfg.Language == "en-us" and 14 or 18 end

-- 內容區所有文字（勾選框 / 單選框標籤、分隔線標題、表格、按鈕、下拉、Console）
-- 統一改成語言字體大小，最後再單獨設定分頁標籤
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
        if not ReGui then return end

        local themeName = "DarkTheme"
        if type(ReGui.ThemeConfigs) == "table" and ReGui.ThemeConfigs[cfg.Theme] ~= nil then
            themeName = cfg.Theme
        end
        local okWin, win = pcall(function()
            return ReGui:TabsWindow({
                Title = "Zombie Ops Lobby  ·  " .. t("ConsoleTitle"),
                Size = UDim2.fromOffset(430, 440),
                Theme = themeName,
                NoScroll = true,
                NoClose = true,   -- 用 RightShift 顯示/隱藏；要結束請按 Set 頁的「卸載腳本」
            })
        end)
        if not okWin or not win then dlog("[ZOL] window failed: " .. tostring(win)); return end
        Window = win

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

        local function check(parent, key, field)
            return parent:Checkbox({
                Label = t(key), Value = cfg[field] and true or false,
                Callback = function(_, v) pcall(function() cfg[field] = v end) end,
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
        CvM:SliderInt({
            Label = t("ClickRate"), Value = math.clamp(tonumber(cfg.ClickRate) or MAX_CLICKS, 1, MAX_CLICKS),
            Minimum = 1, Maximum = MAX_CLICKS, Format = "%d /s",
            Callback = function(_, v) pcall(function() cfg.ClickRate = v end) end,
        })

        CvM:Separator({ Text = t("SecRebirth") })
        radio(CvM, "EnableRebirth", "AutoRebirth")

        CvM:Separator({ Text = t("SecDaily") })
        radio(CvM, "EnableDaily", "AutoDaily")
        radio(CvM, "EnableQuests", "AutoQuests")

        CvM:Separator({ Text = t("SecGauntlet") })
        CvM:Radiobox({
            Label = t("EnableGauntlet"), Value = cfg.GauntletFarm == true,
            Callback = function(_, v)
                pcall(function()
                    cfg.GauntletFarm = v
                    farmTries, farmSentAt = 0, 0
                    writeFarmFile()
                end)
            end,
        })
        CvM:Combo({
            Label = t("GauntletMode"), Selected = cfg.GauntletMode == "Queue" and "Queue" or "Solo",
            Items = { Solo = t("GauntletSolo"), Queue = t("GauntletQueue") },
            Callback = function(_, v) pcall(function() cfg.GauntletMode = v; writeFarmFile() end) end,
        })
        CvM:SliderInt({
            Label = t("GauntletWave"), Value = math.clamp(tonumber(cfg.GauntletWave) or 30, 5, 150),
            Minimum = 5, Maximum = 150, Format = "%d",
            Callback = function(_, v) pcall(function() cfg.GauntletWave = math.clamp(math.floor(v / 5 + 0.5) * 5, 5, 150); writeFarmFile() end) end,
        })
        CvM:SliderInt({
            Label = t("GauntletStartDelay"), Value = math.clamp(tonumber(cfg.GauntletStartDelay) or 10, 3, 60),
            Minimum = 3, Maximum = 60, Format = "%d s",
            Callback = function(_, v) pcall(function() cfg.GauntletStartDelay = v end) end,
        })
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
                        task.defer(function() pcall(rebuildGUI) end)
                    end
                end)
            end,
        })
        end)

        -- 主題：ThemeConfigs 的值是設定表，下拉選單要用「名稱 → 名稱」的字串字典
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
        check(CvS, "DebugLog", "DebugLog")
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

pcall(rebuildGUI)

-- Console 寫入迴圈：在載入腳本的執行器執行緒內啟動（保有 UI 權限），
-- 只做 UI 寫入、絕不呼叫遊戲函式，避免權限被降
task.spawn(function()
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
end)

pcall(dlog, t("LoadedSuccess"))
dlog(gymOnInput and "[ZOL] 已找到 Gym.onInput（走遊戲點擊流程）" or "[ZOL] 找不到 Gym.onInput，改用退回路徑")
