-- ╔══════════════════════════════════════════════════════════════╗
-- ║  Z日行動 (Zombie Ops) 大廳 - 自動修練 · 2026/12/05            ║
-- ║  大廳 PlaceId 137591092988284                                 ║
-- ║  沿用 ZombieOps.lua 規格：Senko UI · 中英雙語 · 配置儲存      ║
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
    if typeof(queueFn) == "function" then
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

local SENKO_URL = "https://raw.githubusercontent.com/Tseting-nil/senko-ui/main/SenkoUI.lua"
local okUi, SenkoUI = pcall(function()
    local fn = loadstring(game:HttpGet(SENKO_URL))
    return fn and fn()
end)
if not okUi or type(SenkoUI) ~= "table" then SenkoUI = nil end

local Players     = game:GetService("Players")
local RunSvc      = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local RS          = game:GetService("ReplicatedStorage")
local LP          = Players.LocalPlayer

-- ══════════════════════════════════════════════════════════════
-- 重複注入守衛
-- ══════════════════════════════════════════════════════════════
if getgenv()._ZOL and getgenv()._ZOL.Unload then pcall(getgenv()._ZOL.Unload) end
getgenv()._ZOL = {}

-- ══════════════════════════════════════════════════════════════
-- 除錯日誌：只寫入 UI Console
-- ══════════════════════════════════════════════════════════════
local dbgLines, dbgConsole = {}, nil
local function dlog(...)
    local c = getgenv().ZOLConfig
    if not (c and c.DebugLog) then return end
    local parts = table.pack(...)
    for i = 1, parts.n do parts[i] = tostring(parts[i]) end
    local line = os.date("%H:%M:%S") .. "  " .. table.concat(parts, " ", 1, parts.n)
    dbgLines[#dbgLines + 1] = line
    if #dbgLines > 300 then table.remove(dbgLines, 1) end
    if dbgConsole then pcall(function() dbgConsole:AppendText(line) end) end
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
        DescTrain = "站上啞鈴墊開始修練後自動點擊（走遊戲自己的點擊流程，遊戲限制每秒最多 6 下）。移動或跳躍會離開修練",
        ClickRate = "每秒點擊數",
        SecRebirth = "自動重生", EnableRebirth = "啟用自動重生",
        DescRebirth = "力量等級達到重生門檻 (RebirthAt) 且未達重生上限時自動重生（等同按 REBIRTH! 並確認）。重生會把力量等級歸 0，換取技能點",
        InfoHow = "使用方式：走到啞鈴墊上開始修練，再打開此開關。擁有自動點擊通行證時遊戲已自動滿速，本功能會自動略過",
        Configuration = "配置儲存與載入", AutoLoadConfig = "自動載入配置",
        DebugLog = "除錯日誌 (只顯示於下方 Console)",
        SaveConfig = "儲存配置", LoadConfig = "載入配置", Unload = "卸載腳本",
        LangLabel = "Language / 語言", ConsoleTitle = "Z日行動 大廳 (v1.0)",
        ConfigSaveSuccess = "[ZOL] 配置已儲存 -> ", ConfigWriteFailed = "[ZOL] 寫入失敗: ",
        ConfigLoadSuccess = "[ZOL] 配置載入成功", ConfigAutoBypass = "[ZOL] 自動載入已關閉，略過",
        LoadedSuccess = "[ZOL] 載入完成", UnloadedSuccess = "已卸載",
    },
    ["en-us"] = {
        TabTrain = "Training", TabSettings = "Settings",
        SecTrain = "Auto Training", EnableTrain = "Enable auto-click training",
        DescTrain = "Clicks for you while you're training on a mat (uses the game's own click path; the game caps it at 6 per second). Moving or jumping ends training",
        ClickRate = "Clicks per second",
        SecRebirth = "Auto Rebirth", EnableRebirth = "Enable auto rebirth",
        DescRebirth = "Rebirths automatically once your strength level reaches the rebirth threshold (RebirthAt) and you are below the rebirth cap (same as pressing REBIRTH! and confirming). Rebirth resets strength level to 0 for skill points",
        InfoHow = "How to use: walk onto a weight mat and start training, then turn this on. If you own the Auto Click pass the game already clicks at full speed and this is skipped",
        Configuration = "Configuration", AutoLoadConfig = "Auto Load Config",
        DebugLog = "Debug log (console below only)",
        SaveConfig = "Save Config", LoadConfig = "Load Config", Unload = "Unload Script",
        LangLabel = "Language / 語言", ConsoleTitle = "Zombie Ops Lobby (v1.0)",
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

local Strength, Robux, VirtualInput, GymRemote = nil, nil, nil, nil
pcall(function() Strength = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Strength")) end)
pcall(function() Robux = require(RS.Shared.Config.Robux) end)
pcall(function() VirtualInput = require(Client.VirtualInput) end)
pcall(function() GymRemote = RS:WaitForChild("Remotes", 5):WaitForChild("Gym", 5) end)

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
    AutoLoadConfig = true, DebugLog = false,
}
local cfg = getgenv().ZOLConfig
local _unloaded = false

local CONFIG_PATH = "Tsetingnil_script\\ZombieOps\\lobby.json"
local rebuildGUI

local function saveConfig()
    pcall(function()
        pcall(function()
            if not isfolder("Tsetingnil_script") then makefolder("Tsetingnil_script") end
            if not isfolder("Tsetingnil_script\\ZombieOps") then makefolder("Tsetingnil_script\\ZombieOps") end
        end)
        local okJ, json = pcall(HttpService.JSONEncode, HttpService, cfg)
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
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then cfg[k] = v end
        end
        dlog(t("ConfigLoadSuccess"))
        if not isStartup and rebuildGUI then pcall(rebuildGUI) end
    end)
end

pcall(loadConfig, true)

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

local conn = RunSvc.Heartbeat:Connect(function()
    if _unloaded then return end
    local okR, errR = pcall(rebirthStep)
    if not okR then dlog("[rebirth] " .. tostring(errR)) end
    local ok, err = pcall(trainStep)
    if not ok then dlog("[step] " .. tostring(err)) end
end)

-- ══════════════════════════════════════════════════════════════
-- 卸載
-- ══════════════════════════════════════════════════════════════
local Window = nil
local function unload()
    _unloaded = true
    pcall(function() conn:Disconnect() end)
    pcall(function() if Window then Window:Destroy() end end)
    getgenv()._ZOL = nil
end
getgenv()._ZOL.Unload = unload

-- ══════════════════════════════════════════════════════════════
-- GUI：Senko UI
-- ══════════════════════════════════════════════════════════════
local rebuilding = false
rebuildGUI = function()
    if rebuilding or _unloaded then return end
    rebuilding = true
    local okBuild, buildErr = pcall(function()
        if Window then pcall(function() Window:Destroy() end); Window = nil end
        if not SenkoUI then return end

        pcall(function() SenkoUI:SetLanguage(cfg.Language == "en-us" and "en" or "zh-TW") end)
        local okWin, win = pcall(function()
            return SenkoUI:CreateWindow({
                Title = "Zombie Ops Lobby", Subtitle = t("ConsoleTitle"), Footer = "ZOL · 2026/12/05",
                Intro = false, Size = Vector2.new(560, 380), ToggleKey = Enum.KeyCode.RightShift,
            })
        end)
        if not okWin then dlog("[ZOL] window failed: " .. tostring(win)); return end
        Window = win

        local function toggle(sec, key, field, descKey)
            return sec:AddToggle({
                Title = t(key), Description = descKey and t(descKey) or nil,
                Default = cfg[field] and true or false,
                Callback = function(v) pcall(function() cfg[field] = v end) end,
            })
        end

        -- 修練
        local TabT = Window:AddTab({ Title = t("TabTrain"), Subtitle = "Gym", Icon = "dumbbell" })
        local SecT = TabT:AddSection({ Title = "Training", Caption = t("SecTrain") })
        toggle(SecT, "EnableTrain", "TrainEnabled", "DescTrain")
        SecT:AddSlider({
            Title = t("ClickRate"), Min = 1, Max = MAX_CLICKS, Default = cfg.ClickRate or MAX_CLICKS,
            Decimals = 0, Unit = "/s",
            Callback = function(v) pcall(function() cfg.ClickRate = v end) end,
        })
        SecT:AddLabel(t("InfoHow"))
        local SecR = TabT:AddSection({ Title = "Rebirth", Caption = t("SecRebirth") })
        toggle(SecR, "EnableRebirth", "AutoRebirth", "DescRebirth")

        -- 設定
        local TabSt = Window:AddTab({ Title = t("TabSettings"), Subtitle = "Config", Icon = "settings" })
        local SecLang = TabSt:AddSection({ Title = "Language", Caption = "Language / 語言" })
        SecLang:AddSegment({
            Title = t("LangLabel"), Options = { "English", "繁體中文" },
            Default = cfg.Language == "en-us" and "English" or "繁體中文",
            Callback = function(label)
                pcall(function()
                    local code = (label == "English") and "en-us" or "zh-tw"
                    if cfg.Language ~= code then
                        cfg.Language = code
                        saveConfig()
                        task.defer(function() pcall(rebuildGUI) end)
                    end
                end)
            end,
        })

        local SecCfg = TabSt:AddSection({ Title = "Config", Caption = t("Configuration") })
        toggle(SecCfg, "AutoLoadConfig", "AutoLoadConfig")
        toggle(SecCfg, "DebugLog", "DebugLog")
        dbgConsole = nil
        local okC, con = pcall(function()
            return SecCfg:AddConsole({
                Title = "Debug Console", Height = 120, ReadOnly = true, AutoScroll = true,
                MaxLines = 300, Placeholder = "-", Value = table.concat(dbgLines, "\n"),
            })
        end)
        if okC then dbgConsole = con end
        SecCfg:AddButton({ Title = t("SaveConfig"), Style = "Primary", Callback = function() pcall(saveConfig) end })
        SecCfg:AddButton({ Title = t("LoadConfig"), Callback = function() pcall(loadConfig, false) end })
        SecCfg:AddButton({ Title = t("Unload"), Callback = function() pcall(unload); dlog(t("UnloadedSuccess")) end })

        pcall(function() Window:AddThemeTab({ Configs = false }) end)
    end)
    rebuilding = false
    if not okBuild and buildErr then pcall(dlog, "[rebuildGUI] " .. tostring(buildErr)) end
end

if SenkoUI then pcall(function() SenkoUI:LoadPlugins() end) end
pcall(rebuildGUI)
pcall(dlog, t("LoadedSuccess"))
dlog(gymOnInput and "[ZOL] 已找到 Gym.onInput（走遊戲點擊流程）" or "[ZOL] 找不到 Gym.onInput，改用退回路徑")
