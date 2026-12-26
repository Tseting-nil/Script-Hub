--[[
    ╔═══════════════════════════════════════════════════════════════╗
    ║  Industrialist Blueprint Copy & Paste System  v1.1           ║
    ║  無 GC 藍圖複製貼上系統（遊戲版本 1.1 適配版）                  ║
    ║                                                               ║
    ║  零 GC 依賴 · 100% 基於原生 DOM 與 UI 事件                     ║
    ║  支援 v1.1 ArrowBody<ModelId><PortName> 與舊版座標連線拓撲     ║
    ║  快捷鍵: Ctrl+C 複製 | Ctrl+V 貼上 | R 旋轉 | Esc 取消        ║
    ╚═══════════════════════════════════════════════════════════════╝
]]

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  0. 清理 & 防重入                                             ║
-- ╚═══════════════════════════════════════════════════════════════╝

if getgenv().__IndustrialistBP_Cleanup then
    pcall(getgenv().__IndustrialistBP_Cleanup)
    task.wait(0.15)
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  1. 服務 & 引用                                               ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Players       = game:GetService("Players")
local RS            = game:GetService("ReplicatedStorage")
local RunService    = game:GetService("RunService")
local UIS           = game:GetService("UserInputService")
local HttpService   = game:GetService("HttpService")
local CoreGui       = game:GetService("CoreGui")

local Player        = Players.LocalPlayer
local PlayerGui     = Player:WaitForChild("PlayerGui")

local PlacementSys  = RS:WaitForChild("PlacementSystem")
local PlaceBind     = PlacementSys:WaitForChild("PlaceBind")
local BuildingsRoot = PlacementSys:WaitForChild("Buildings")

local GROUND_Y      = 2.075    -- 全場建物統一 Y 軸高度

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  2. 全域配置                                                   ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Config = {
    PlacementDelay   = 0.1,    -- 每次放置間隔（秒）
    PreviewWait      = 0.5,    -- 等待選取標示出現（秒）
    GridSize         = 0,      -- 0=OFF, 2, 4
    PreviewMode      = "base", -- "base"=僅顯示地面底座（過濾風機葉片／高塔，方便定位） | "full"=完整外框
    BasePreviewHeight = 0.65,  -- 底座定位模式方塊高度
    BasePreviewInset  = 0.08,  -- 相鄰底座留縫，方便辨識每一台邊界
    GhostHeight      = 3.5,    -- 完整模式幽靈方塊最小高度
    GhostTransparency = 0.72,
    SaveFolder       = "Industrialist_Blueprints",
    RestoreConnections = true,
    RestorePipeConnections = true,  -- 先檢查既有連線；未連線時才呼叫 PipeBind
    DisableAutoConnect = true,    -- 藍圖建造時全面禁用伺服器 AutoConnect（防止水管/儲罐/機器放置時自動亂吸附，交由藍圖精確還原）
    ConnectionDelay    = 0.08,
    ConnectionWait     = 0.35,
}

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  3. 狀態                                                      ║
-- ╚═══════════════════════════════════════════════════════════════╝

local State = {
    blueprint    = nil,        -- 當前載入的藍圖表
    copyPasteEnabled = true,   -- 複製／貼上總開關
    captureCancelled = false,  -- 中斷進行中的捕獲
    rotation     = 0,          -- 0 / 90 / 180 / 270
    previewing   = false,      -- 預覽模式
    placing      = false,      -- 批次建造中
    previewPos   = Vector3.zero,
    ghostFolder  = nil,        -- 幽靈零件容器
    ghosts       = {},         -- 幽靈 Part 列表
    anchorParts  = {},         -- 定位中心點標記零件
}

local Connections = {} -- 儲存所有 RBXScriptConnection 以便統一清理

local function addConn(conn)
    table.insert(Connections, conn)
    return conn
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  4. 工具函式                                                   ║
-- ╚═══════════════════════════════════════════════════════════════╝

-- 四捨五入到 n 位小數
local function roundN(v, d)
    local m = 10 ^ d
    return math.round(v * m) / m
end

-- CFrame → 12-number 陣列
local function serializeCF(cf)
    local t = { cf:GetComponents() }
    for i = 1, 12 do t[i] = roundN(t[i], 4) end
    return t
end

-- 12-number 陣列 → CFrame
local function deserializeCF(arr)
    return CFrame.new(table.unpack(arr))
end

-- 正模除：Lua 的 math.fmod 對負座標會回傳負餘數，網格原點因此會漂移。
local function positiveModulo(value, divisor)
    return ((value % divisor) + divisor) % divisor
end

-- Grid Snap。origin 是藍圖錨點的網格相位，不一定是世界 0,0。
local function snapToGrid(v3, gridSize, origin)
    if gridSize <= 0 then return v3 end
    origin = origin or Vector3.zero
    return Vector3.new(
        origin.X + math.round((v3.X - origin.X) / gridSize) * gridSize,
        v3.Y,
        origin.Z + math.round((v3.Z - origin.Z) / gridSize) * gridSize
    )
end

local function getGridOriginFromPivot(pivot, gridSize)
    return {
        roundN(positiveModulo(pivot.X, gridSize), 4),
        roundN(positiveModulo(pivot.Z, gridSize), 4),
    }
end

-- 建物模板查找（RS.PlacementSystem.Buildings.{Category}.{Name}）
local function findTemplate(category, name)
    local catFolder = BuildingsRoot:FindFirstChild(category)
    if catFolder then
        local t = catFolder:FindFirstChild(name)
        if t then return t end
    end
    -- 後備：搜尋所有分類
    for _, folder in BuildingsRoot:GetChildren() do
        if folder:IsA("Folder") or folder:IsA("Model") then
            local t = folder:FindFirstChild(name)
            if t then return t end
        end
    end
    return nil
end

-- 解析舊版座標字串（"x, y, z"）
local function parseWorldPosition(text)
    if type(text) ~= "string" then return nil end
    local x, y, z = text:match("^%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*$")
    if not x then return nil end
    return Vector3.new(tonumber(x), tonumber(y), tonumber(z))
end

-- 解析 v1.1 連線 ObjectValue 名稱（"ArrowBody<ModelName><PortName>"，例如 "ArrowBody193PipeA"）
local function parseArrowBodyTarget(text)
    if type(text) ~= "string" then return nil, nil end
    local targetModelName, targetPortName = text:match("^ArrowBody(%d+)(.+)$")
    if targetModelName and targetPortName and targetPortName ~= "" then
        return targetModelName, targetPortName
    end
    return nil, nil
end

-- 判斷連線裝飾種類（PipeConnectionDecoration.Pipe = Pipe；Power / 其他 = Wire）
local function getConnectionKind(decoration)
    if not decoration then return nil end
    local decorationName = string.lower(decoration.Name)
    if decorationName == "pipe" then
        return "Pipe"
    elseif decorationName == "power" or decorationName == "wire" then
        return "Wire"
    end
    return nil
end

local function getOwningPortPart(valueObject, model)
    local cur = valueObject.Parent
    while cur and cur ~= model do
        if cur:IsA("BasePart") then return cur end
        cur = cur.Parent
    end
    return nil
end

-- 取得模板的底座尺寸（用於幽靈預覽）
local function getTemplateBaseSize(template)
    if not template then return Vector3.new(4, 0.15, 4) end
    local base = template:FindFirstChild("Base")
    if base and base:IsA("BasePart") then return base.Size end
    -- 後備：用 GetBoundingBox
    local ok, _, size = pcall(function() return template:GetBoundingBox() end)
    if ok and size then return size end
    return Vector3.new(4, 0.15, 4)
end

-- UI 工具：快速建立 Instance
local function new(className, props)
    local inst = Instance.new(className)
    for k, v in props do
        if k ~= "Parent" then
            inst[k] = v
        end
    end
    if props.Parent then inst.Parent = props.Parent end
    return inst
end

-- 通知（畫面頂部短暫浮現）
local toastGui, toastLabel
local function showToast(msg, color, duration)
    color = color or Color3.fromRGB(210, 215, 225)
    duration = duration or 3
    if toastLabel then
        toastLabel.Text = msg
        toastLabel.TextColor3 = color
        if toastGui then toastGui.Visible = true end
        task.delay(duration, function()
            if toastLabel and toastLabel.Text == msg and toastGui then
                toastGui.Visible = false
            end
        end)
    end
    print("[Blueprint]", msg)
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  5. BlueprintCapturer — 無 GC 藍圖捕獲器                       ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Capturer = {}

-- 找出使用者用遊戲刪除工具選到的建物，依序支援三種狀態：
--   1. 刪除確認框按過 Preview：每個建物裡有一個 SelectionBox
--   2. 點一下建物：遊戲在該建物放一個純紅色 Highlight
--   3. 拖曳框選、確認框還開著：用遊戲留下的框選範圍重算同一批建物
function Capturer.findSelectedModels()
    local plots = workspace:FindFirstChild("Plots")
    if not plots then return {} end

    local function modelOf(object)
        while object and object.Parent and object.Parent.Parent ~= plots do
            object = object.Parent
        end
        return object and object.Parent and object:IsA("Model") and object or nil
    end

    local function collect(objects, matches)
        local seen, list = {}, {}
        for _, object in objects do
            local model = matches(object) and modelOf(object)
            if model and not seen[model] then
                seen[model] = true
                table.insert(list, model)
            end
        end
        return list
    end

    local inPlots = plots:GetDescendants()
    local previewed = collect(inPlots, function(object)
        return object:IsA("SelectionBox") and object.Name == "SelectionBox"
    end)
    if #previewed > 0 then return previewed end

    local gui = PlayerGui:FindFirstChild("DeleteConfirmation")
    if gui and gui.Enabled then
        -- 框選用的 Part 放開滑鼠後會被遊戲移出場景，只能從 nil 物件裡找
        local expected = tonumber(string.match(gui.Frame.MainFrame.TextLabel.Text, "%d+"))
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Include
        params.FilterDescendantsInstances = { plots }
        for _, part in getnilinstances() do
            if part.Name == "DragSelectionPart" and part:IsA("BasePart") then
                local parts = workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.new(0, 4, 0), params)
                local dragged = collect(parts, function() return true end)
                -- 數量和確認框寫的一致才採用，避免複製到不同的建物
                if #dragged == expected then return dragged end
            end
        end
        return {}
    end

    -- 接口提示也會放 Highlight（紫色、黃色），只認刪除工具的純紅色
    return collect(inPlots, function(object)
        return object:IsA("Highlight") and object.FillColor == Color3.new(1, 0, 0)
    end)
end

-- 從 Model 提取藍圖所需資料
function Capturer.extractModelData(model)
    local attrs = model:GetAttributes()
    local pivot = model:GetPivot()
    -- SelectionBox 是套在整個 Model 上；只保存 pivot 會遺失模型自身的
    -- bounding box 偏移與旋轉，貼上時就會出現「紅框正、綠框歪」的情況。
    local boundsCF, boundsSize = model:GetBoundingBox()

    return {
        id          = attrs.ID or "0",
        name        = attrs.Name or model.Name,
        category    = attrs.Category or "Unknown",
        tier        = attrs.Tier or 1,
        price       = attrs.Price or 0,
        betterAngle = attrs.BetterAngle or false,
        pivot       = pivot,
        boundsCF    = pivot:ToObjectSpace(boundsCF),
        boundsSize  = boundsSize,
    }
end

-- 從遊戲實際建立的 ObjectValue 還原拓撲。
-- 同時支援：
--   1. v1.1 格式：端口底下 ObjectValue 名稱為 "ArrowBody<TargetModelName><TargetPortName>"
--   2. 舊版格式：端口底下 ObjectValue 名稱為目標端口世界座標 "x, y, z"
-- PipeConnectionDecoration.Pipe = 管線；PipeConnectionDecoration.Power = 電力線。
function Capturer.captureConnections(selectedModels)
    local modelByName = {}
    local ports = {}
    local portSeen = {}
    local rawArrowConnections = {}
    local rawPosConnections = {}

    for index, model in selectedModels do
        modelByName[model.Name] = { index = index, model = model }

        -- 進水口（InMainPipe）通常沒有 ObjectValue；連線資料會記在另一端
        -- 的 Pipe 模型。先收集所有直接掛在 Model 下的端口供後備座標比對使用。
        for _, child in model:GetChildren() do
            if child:IsA("BasePart") then
                local lowerName = string.lower(child.Name)
                if lowerName:find("pipe", 1, true) or lowerName:find("connector", 1, true) then
                    local key = tostring(index) .. ":" .. child.Name
                    if not portSeen[key] then
                        portSeen[key] = true
                        table.insert(ports, {
                            index = index,
                            part = child,
                            partName = child.Name,
                            position = child.Position,
                        })
                    end
                end
            end
        end

        for _, valueObject in model:GetDescendants() do
            if valueObject:IsA("ObjectValue") then
                local decoration = valueObject.Value
                local kind = getConnectionKind(decoration)
                local portPart = getOwningPortPart(valueObject, model)
                if kind and portPart then
                    local targetModelName, targetPortName = parseArrowBodyTarget(valueObject.Name)
                    if targetModelName and targetPortName then
                        table.insert(rawArrowConnections, {
                            fromIndex = index,
                            fromPart = portPart.Name,
                            targetModelName = targetModelName,
                            targetPortName = targetPortName,
                            kind = kind,
                        })
                    else
                        local endpoint = parseWorldPosition(valueObject.Name)
                        if endpoint then
                            local key = tostring(index) .. ":" .. portPart.Name
                            if not portSeen[key] then
                                portSeen[key] = true
                                table.insert(ports, {
                                    index = index,
                                    part = portPart,
                                    partName = portPart.Name,
                                    position = portPart.Position,
                                })
                            end
                            table.insert(rawPosConnections, {
                                fromIndex = index,
                                fromPart = portPart,
                                targetPosition = endpoint,
                                kind = kind,
                            })
                        end
                    end
                end
            end
        end
    end

    local connections = {}
    local seen = {}

    local function addConnection(kind, aIndex, aPart, bIndex, bPart)
        if aIndex == bIndex then return end
        local left = tostring(aIndex) .. ":" .. aPart
        local right = tostring(bIndex) .. ":" .. bPart
        local key = kind .. ":" .. (left < right and (left .. "|" .. right) or (right .. "|" .. left))
        if not seen[key] then
            seen[key] = true
            table.insert(connections, {
                kind = kind,
                fromIndex = aIndex,
                fromPart = aPart,
                toIndex = bIndex,
                toPart = bPart,
            })
        end
    end

    -- 1. 優先解析 v1.1 ArrowBody<ModelName><PortName> 拓撲
    for _, raw in rawArrowConnections do
        local targetEntry = modelByName[raw.targetModelName]
        if targetEntry and targetEntry.index ~= raw.fromIndex then
            local targetModel = targetEntry.model
            local targetPart = targetModel:FindFirstChild(raw.targetPortName)
                or targetModel:FindFirstChild(raw.targetPortName, true)
            if targetPart and targetPart:IsA("BasePart") then
                addConnection(raw.kind, raw.fromIndex, raw.fromPart, targetEntry.index, targetPart.Name)
            end
        end
    end

    -- 2. 向下相容舊版座標格式
    for _, raw in rawPosConnections do
        local best, bestDistance
        for _, candidate in ports do
            if candidate.index ~= raw.fromIndex then
                local distance = (candidate.position - raw.targetPosition).Magnitude
                local limit = raw.kind == "Pipe" and 2.0 or 0.8
                if distance <= limit and (not bestDistance or distance < bestDistance) then
                    best, bestDistance = candidate, distance
                end
            end
        end

        if best then
            addConnection(raw.kind, raw.fromIndex, raw.fromPart.Name, best.index, best.partName)
        end
    end

    return connections
end

-- 計算幾何中心（僅 XZ 平面平均，Y 固定）
function Capturer.calculateCenter(entries)
    if #entries == 0 then return CFrame.new(0, GROUND_Y, 0) end
    local sx, sz = 0, 0
    for _, e in entries do
        sx = sx + e.pivot.X
        sz = sz + e.pivot.Z
    end
    return CFrame.new(sx / #entries, GROUND_Y, sz / #entries)
end

-- 從遊戲原生預覽捕獲藍圖（主流程）
function Capturer.captureFromNativePreview()
    if not State.copyPasteEnabled then return nil end
    State.captureCancelled = false

    local function cancelled()
        return not State.copyPasteEnabled or State.captureCancelled
    end

    local function finish(result)
        State.captureCancelled = false
        return result
    end

    -- 只讀取刪除工具目前的選取狀態，不操作刪除確認面板。
    showToast("⏳ 讀取選取的建物中...", Color3.fromRGB(140, 145, 160))
    local selectedModels = Capturer.findSelectedModels()
    if #selectedModels == 0 then
        task.wait(Config.PreviewWait)
        if cancelled() then return finish(nil) end
        selectedModels = Capturer.findSelectedModels()
    end

    if #selectedModels == 0 then
        showToast("❌ 請先用刪除工具點選或框選建物", Color3.fromRGB(230, 70, 70))
        return finish(nil)
    end

    -- 提取所有元件資料
    local entries = {}
    local totalPrice = 0
    local categoryStats = {}
    local connections = Capturer.captureConnections(selectedModels)

    for _, model in selectedModels do
        local data = Capturer.extractModelData(model)
        table.insert(entries, data)
        totalPrice = totalPrice + data.price
        categoryStats[data.category] = (categoryStats[data.category] or 0) + 1
    end

    -- 計算中心與放置錨點。
    -- 不能用所有模型 Pivot 的平均值當真正的放置基準：不同水管模板
    -- 的 Root/Pivot 可能落在不同的網格相位，平均值反而可能是半格。
    -- 以第一個實際模型的 Pivot 作為錨點，中心只用來維持滑鼠預覽位置。
    local centerCF = Capturer.calculateCenter(entries)
    local anchorCF = CFrame.new(
        entries[1].pivot.X,
        GROUND_Y,
        entries[1].pivot.Z
    )
    local anchorToCenter = anchorCF:ToObjectSpace(centerCF).Position
    local gridReferencePivot = anchorCF
    local gridOrigins = {
        ["2"] = getGridOriginFromPivot(gridReferencePivot, 2),
        ["4"] = getGridOriginFromPivot(gridReferencePivot, 4),
    }

    for _, entry in entries do
        entry.cf = serializeCF(anchorCF:ToObjectSpace(entry.pivot))
        entry.boundsCF = serializeCF(entry.boundsCF)
        entry.pivot = nil
    end

    -- 構建藍圖
    local blueprint = {
        name           = "Blueprint_" .. os.date("%Y%m%d_%H%M%S"),
        created        = os.time(),
        version        = 1,
        totalParts     = #entries,
        estimatedCost  = totalPrice,
        categoryStats  = categoryStats,
        center         = { roundN(centerCF.X, 2), roundN(centerCF.Y, 4), roundN(centerCF.Z, 2) },
        -- 游標仍代表原本中心，但實際放置以有效模型 Pivot 為錨點。
        anchorToCenter = {
            roundN(anchorToCenter.X, 4),
            roundN(anchorToCenter.Y, 4),
            roundN(anchorToCenter.Z, 4),
        },
        -- 保存藍圖錨點的網格相位；避免平均中心被錯誤對齊到世界 0,0。
        gridOrigins    = gridOrigins,
        connections    = connections,
        entries        = {},
    }

    for _, entry in entries do
        table.insert(blueprint.entries, {
            id          = entry.id,
            name        = entry.name,
            category    = entry.category,
            tier        = entry.tier,
            price       = entry.price,
            betterAngle = entry.betterAngle,
            cf          = entry.cf,
            boundsCF    = entry.boundsCF,
            boundsSize  = {
                roundN(entry.boundsSize.X, 4),
                roundN(entry.boundsSize.Y, 4),
                roundN(entry.boundsSize.Z, 4),
            },
        })
    end

    showToast(
        string.format("✅ 已捕獲 %d 個元件、%d 條連線 (預估 $%s)", #entries, #connections, tostring(totalPrice)),
        Color3.fromRGB(70, 190, 110)
    )

    return finish(blueprint)
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  6. BlueprintStorage — 序列化與存儲                            ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Storage = {}

function Storage.serialize(blueprint)
    local ok, json = pcall(function()
        return HttpService:JSONEncode(blueprint)
    end)
    if ok then return json end
    warn("[Blueprint] Serialize error:", json)
    return nil
end

function Storage.deserialize(jsonStr)
    local ok, data = pcall(function()
        return HttpService:JSONDecode(jsonStr)
    end)
    if ok and data and data.entries then return data end
    warn("[Blueprint] Deserialize error:", data)
    return nil
end

function Storage.ensureFolder()
    if isfolder and not isfolder(Config.SaveFolder) then
        pcall(makefolder, Config.SaveFolder)
    end
end

function Storage.saveToFile(blueprint, filename)
    Storage.ensureFolder()
    filename = filename or blueprint.name
    filename = filename:gsub("[^%w%-%_]", "_")
    local path = Config.SaveFolder .. "/" .. filename .. ".json"
    local json = Storage.serialize(blueprint)
    if not json then
        showToast("❌ 序列化失敗", Color3.fromRGB(230, 70, 70))
        return false
    end
    local ok, err = pcall(writefile, path, json)
    if ok then
        showToast("💾 已儲存: " .. filename, Color3.fromRGB(70, 190, 110))
        return true
    else
        showToast("❌ 儲存失敗: " .. tostring(err), Color3.fromRGB(230, 70, 70))
        return false
    end
end

function Storage.loadFromFile(path)
    local ok, content = pcall(readfile, path)
    if not ok then
        showToast("❌ 讀取失敗: " .. tostring(content), Color3.fromRGB(230, 70, 70))
        return nil
    end
    local bp = Storage.deserialize(content)
    if bp then
        showToast(
            string.format("📂 已載入: %s (%d 元件)", bp.name or "?", bp.totalParts or 0),
            Color3.fromRGB(70, 190, 110)
        )
    end
    return bp
end

function Storage.listFiles()
    Storage.ensureFolder()
    local files = {}
    if not listfiles then return files end
    local ok, list = pcall(listfiles, Config.SaveFolder)
    if not ok then return files end
    for _, fpath in list do
        if type(fpath) == "string" and fpath:match("%.json$") then
            local name = fpath:match("([^/\\]+)%.json$") or fpath
            table.insert(files, { name = name, path = fpath })
        end
    end
    return files
end

function Storage.deleteFile(path)
    local ok = pcall(delfile, path)
    return ok
end

function Storage.copyToClipboard(blueprint)
    local json = Storage.serialize(blueprint)
    if json and setclipboard then
        pcall(setclipboard, json)
        showToast("📎 藍圖已複製到剪貼簿", Color3.fromRGB(70, 190, 110))
    end
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  7. BlueprintPreviewer — 幽靈預覽器                            ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Previewer = {}

function Previewer.createGhostFolder()
    if State.ghostFolder then
        pcall(function() State.ghostFolder:Destroy() end)
    end
    local folder = Instance.new("Folder")
    folder.Name = "BlueprintGhostPreview"
    folder.Parent = workspace
    State.ghostFolder = folder
    return folder
end

-- 計算單一元件在「底座定位模式」下的精準地面佔地尺寸與相對 CFrame（自動過濾風機葉片、電塔橫擔等空中模型）
local function getBaseFootprint(template, entry)
    if template then
        local base = template:FindFirstChild("Base")
        if base and base:IsA("BasePart") then
            local relCF = template:GetPivot():ToObjectSpace(base.CFrame)
            local h = Config.BasePreviewHeight
            local inset = Config.BasePreviewInset
            local sx = math.max(0.5, base.Size.X - inset)
            local sz = math.max(0.5, base.Size.Z - inset)
            -- 保留底座精準的水平偏移與朝向，高度統一壓低貼近地面以消除俯視透視誤差
            local _, ry, _ = relCF:ToOrientation()
            local flatCF = CFrame.new(relCF.Position.X, h / 2, relCF.Position.Z) * CFrame.Angles(0, ry, 0)
            return Vector3.new(sx, h, sz), flatCF
        end
    end
    local baseSize = getTemplateBaseSize(template)
    local h = Config.BasePreviewHeight
    local boundsCF = entry.boundsCF and deserializeCF(entry.boundsCF) or CFrame.new(0, h / 2, 0)
    local _, ry, _ = boundsCF:ToOrientation()
    local flatCF = CFrame.new(boundsCF.Position.X, h / 2, boundsCF.Position.Z) * CFrame.Angles(0, ry, 0)
    return Vector3.new(math.max(0.5, baseSize.X - Config.BasePreviewInset), h, math.max(0.5, baseSize.Z - Config.BasePreviewInset)), flatCF
end

function Previewer.createGhosts(blueprint)
    local folder = Previewer.createGhostFolder()
    State.ghosts = {}
    State.anchorParts = {}

    local useBaseMode = (Config.PreviewMode == "base")

    for i, entry in blueprint.entries do
        local template = findTemplate(entry.category, entry.name)
        local ghostSize, ghostRelCF

        if useBaseMode then
            ghostSize, ghostRelCF = getBaseFootprint(template, entry)
        else
            local baseSize = getTemplateBaseSize(template)
            local boundsSize = entry.boundsSize and Vector3.new(table.unpack(entry.boundsSize)) or baseSize
            local h = math.max(boundsSize.Y, Config.GhostHeight)
            local boundsCF = entry.boundsCF and deserializeCF(entry.boundsCF) or CFrame.new(0, h / 2, 0)
            if entry.boundsCF and h > boundsSize.Y then
                -- GhostHeight 只增加可視高度，底部仍要貼在原本 footprint 的底面。
                boundsCF = boundsCF + Vector3.new(0, (h - boundsSize.Y) / 2, 0)
            end
            ghostSize = Vector3.new(boundsSize.X, h, boundsSize.Z)
            ghostRelCF = boundsCF
        end

        local isPipe = (entry.category == "Pipes")
        local fillColor = isPipe and Color3.fromRGB(70, 185, 240) or Color3.fromRGB(65, 205, 130)
        local lineColor = isPipe and Color3.fromRGB(115, 225, 255) or Color3.fromRGB(100, 255, 165)

        local part = new("Part", {
            Name           = "Ghost_" .. i,
            Size           = ghostSize,
            Anchored       = true,
            CanCollide     = false,
            CanQuery       = false,
            CanTouch       = false,
            Material       = Enum.Material.SmoothPlastic,
            Transparency   = Config.GhostTransparency,
            Color          = fillColor,
            CastShadow     = false,
            Parent         = folder,
        })

        new("SelectionBox", {
            Adornee        = part,
            LineThickness  = useBaseMode and 0.055 or 0.03,
            Color3         = lineColor,
            Transparency   = 0.15,
            SurfaceColor3  = fillColor,
            SurfaceTransparency = 0.88,
            Parent         = part,
        })

        table.insert(State.ghosts, {
            part = part,
            relativeCF = deserializeCF(entry.cf),
            boundsCF = ghostRelCF,
            entry = entry,
        })
    end

    -- 醒目的金色定位中心十字準星 + 垂直標記柱（方便俯視精準對齊格線）
    local anchorColor = Color3.fromRGB(255, 215, 65)
    local function makeMarker(name, size, offset)
        local p = new("Part", {
            Name         = name,
            Size         = size,
            Anchored     = true,
            CanCollide   = false,
            CanQuery     = false,
            CanTouch     = false,
            Material     = Enum.Material.Neon,
            Transparency = 0.2,
            Color        = anchorColor,
            CastShadow   = false,
            Parent       = folder,
        })
        table.insert(State.anchorParts, { part = p, offset = offset })
    end
    makeMarker("AnchorCrossX", Vector3.new(4.5, 0.18, 0.28), Vector3.new(0, 0.8, 0))
    makeMarker("AnchorCrossZ", Vector3.new(0.28, 0.18, 4.5), Vector3.new(0, 0.8, 0))
    makeMarker("AnchorPin",    Vector3.new(0.25, 5.0, 0.25), Vector3.new(0, 3.3, 0))
end

function Previewer.getMouseWorldPos()
    local camera = workspace.CurrentCamera
    local mousePos = UIS:GetMouseLocation()
    local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { State.ghostFolder, Player.Character }

    local result = workspace:Raycast(ray.Origin, ray.Direction * 5000, params)
    if result then
        return Vector3.new(result.Position.X, GROUND_Y, result.Position.Z)
    end
    -- 後備：與 Y=GROUND_Y 平面求交
    local dir = ray.Direction
    if math.abs(dir.Y) > 0.001 then
        local t = (GROUND_Y - ray.Origin.Y) / dir.Y
        if t > 0 then
            local p = ray.Origin + dir * t
            return Vector3.new(p.X, GROUND_Y, p.Z)
        end
    end
    return Vector3.new(0, GROUND_Y, 0)
end

function Previewer.updatePositions()
    if not State.previewing or #State.ghosts == 0 then return end

    local cursorPos = Previewer.getMouseWorldPos()
    local anchorToCenterData = State.blueprint and State.blueprint.anchorToCenter
    local hasPhysicalAnchor = anchorToCenterData
        and #anchorToCenterData >= 3
    local anchorToCenter = hasPhysicalAnchor
        and Vector3.new(table.unpack(anchorToCenterData))
        or Vector3.zero
    local rotCF = CFrame.Angles(0, math.rad(State.rotation), 0)
    local rotatedCenterOffset = rotCF:VectorToWorldSpace(anchorToCenter)
    local originData = State.blueprint
        and State.blueprint.gridOrigins
        and State.blueprint.gridOrigins[tostring(Config.GridSize)]
    -- 舊版藍圖沒有 gridOrigins；用保存的中心座標還原原本錨點相位，
    -- 不要直接回退到世界 0，否則平均中心為奇數／半格時會整張偏移。
    if not originData and State.blueprint and State.blueprint.center and Config.GridSize > 0 then
        local center = State.blueprint.center
        originData = {
            roundN(positiveModulo(center[1], Config.GridSize), 4),
            roundN(positiveModulo(center[3], Config.GridSize), 4),
        }
    end
    local gridOrigin = originData
        and Vector3.new(originData[1], 0, originData[2])
        or Vector3.zero
    -- 新藍圖的游標位置代表中心，但 Grid/PlaceBind 的實際基準是物理錨點。
    -- 舊藍圖沒有 anchorToCenter，沿用舊的中心錨點行為以保持相容。
    local anchorPos = hasPhysicalAnchor
        and (cursorPos - rotatedCenterOffset)
        or cursorPos
    anchorPos = snapToGrid(anchorPos, Config.GridSize, gridOrigin)
    State.previewPos = anchorPos

    local baseCF = CFrame.new(anchorPos)

    for _, ghost in State.ghosts do
        local worldCF = baseCF * rotCF * ghost.relativeCF
        -- 用底座或包圍盒相對 CFrame，確保模型的 footprint、偏移與旋轉精準對齊
        ghost.part.CFrame = worldCF * ghost.boundsCF
    end

    -- 更新金色定位中心點標記位置
    local centerWorldPos = anchorPos + rotatedCenterOffset
    for _, marker in State.anchorParts do
        marker.part.CFrame = CFrame.new(centerWorldPos + marker.offset)
    end
end

function Previewer.start(blueprint)
    if State.previewing then Previewer.stop() end
    if not blueprint or not blueprint.entries or #blueprint.entries == 0 then
        showToast("❌ 無有效藍圖可預覽", Color3.fromRGB(230, 70, 70))
        return
    end

    State.previewing = true
    Previewer.createGhosts(blueprint)

    addConn(RunService.RenderStepped:Connect(function()
        Previewer.updatePositions()
    end))

    showToast(
        string.format("👻 預覽模式 | %d 元件 | R=旋轉 Enter/Click=確認 Esc=取消", #blueprint.entries),
        Color3.fromRGB(70, 140, 230), 5
    )
end

function Previewer.stop()
    State.previewing = false
    State.ghosts = {}
    State.anchorParts = {}
    if State.ghostFolder then
        pcall(function() State.ghostFolder:Destroy() end)
        State.ghostFolder = nil
    end
end

function Previewer.togglePreviewMode()
    Config.PreviewMode = (Config.PreviewMode == "base") and "full" or "base"
    local label = Config.PreviewMode == "base" and "底座定位（過濾葉片）" or "完整外框"
    if State.previewing and State.blueprint then
        Previewer.createGhosts(State.blueprint)
        Previewer.updatePositions()
    end
    showToast("👁️ 預覽模式: " .. label, Color3.fromRGB(70, 140, 230), 2)
end

function Previewer.rotate()
    State.rotation = (State.rotation + 90) % 360
    showToast("🔄 旋轉: " .. State.rotation .. "°", Color3.fromRGB(70, 140, 230), 1.5)
end

function Previewer.cycleGrid()
    if Config.GridSize == 0 then
        Config.GridSize = 2
    elseif Config.GridSize == 2 then
        Config.GridSize = 4
    else
        Config.GridSize = 0
    end
    local label = Config.GridSize == 0 and "OFF" or tostring(Config.GridSize)
    showToast("📐 Grid: " .. label, Color3.fromRGB(70, 140, 230), 1.5)
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  8. BlueprintPlacer — 智慧批次建造器                           ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Placer = {}

local function getPlotModels()
    local plots = workspace:FindFirstChild("Plots")
    local result = {}
    if not plots then return result end
    for _, folder in plots:GetChildren() do
        if folder:IsA("Folder") then
            for _, model in folder:GetChildren() do
                if model:IsA("Model") then
                    result[model] = true
                end
            end
        end
    end
    return result
end

local function findNewPlacedModel(entry, expectedPos, beforeModels, usedModels)
    local plots = workspace:FindFirstChild("Plots")
    local categoryFolder = plots and plots:FindFirstChild(entry.category)
    if not categoryFolder then return nil end

    local best, bestDistance
    for _, model in categoryFolder:GetChildren() do
        if model:IsA("Model") and not beforeModels[model] and not usedModels[model] then
            local nameAttr = model:GetAttribute("Name")
            local sameName = nameAttr == entry.name
                or model.Name == entry.name
                or (entry.id ~= nil and tostring(entry.id) ~= "0"
                    and tostring(model:GetAttribute("ID")) == tostring(entry.id))
            if sameName then
                local distance = (model:GetPivot().Position - expectedPos).Magnitude
                if distance <= 1.0 and (not bestDistance or distance < bestDistance) then
                    best, bestDistance = model, distance
                end
            end
        end
    end
    return best
end

local function portAlreadyConnected(portPart, targetPart, kind)
    if not portPart or not targetPart then return false end

    local model = portPart:FindFirstAncestorOfClass("Model")
    local targetModel = targetPart:FindFirstAncestorOfClass("Model")
    if not model then return false end

    local expectedArrowName = targetModel and ("ArrowBody" .. targetModel.Name .. targetPart.Name) or nil
    local targetPosition = targetPart.Position
    local maxDistance = kind == "Pipe" and 2.0 or 0.8

    -- 同時檢查 v1.1 的 ArrowBody<TargetModelName><TargetPortName> 與舊版座標 ObjectValue
    for _, valueObject in model:GetDescendants() do
        if valueObject:IsA("ObjectValue")
            and getOwningPortPart(valueObject, model) == portPart then
            local objKind = getConnectionKind(valueObject.Value)
            if objKind == kind then
                if expectedArrowName and valueObject.Name == expectedArrowName then
                    return true
                end

                local endpoint = parseWorldPosition(valueObject.Name)
                if endpoint and (endpoint - targetPosition).Magnitude <= maxDistance then
                    return true
                end
            end
        end
    end

    return false
end

function Placer.restoreConnections(blueprint, instanceMap)
    if not Config.RestoreConnections or not blueprint.connections then return 0, 0 end
    local pipeBind = PlacementSys:FindFirstChild("PipeBind")
    local wireBind = PlacementSys:FindFirstChild("WireBind")
    local success, skipped = 0, 0

    for _, connection in blueprint.connections do
        if connection.kind == "Pipe" and not Config.RestorePipeConnections then
            skipped = skipped + 1
            continue
        end

        local modelA = instanceMap[connection.fromIndex]
        local modelB = instanceMap[connection.toIndex]
        local bind = connection.kind == "Wire" and wireBind or pipeBind
        local partA = modelA and (modelA:FindFirstChild(connection.fromPart) or modelA:FindFirstChild(connection.fromPart, true))
        local partB = modelB and (modelB:FindFirstChild(connection.toPart) or modelB:FindFirstChild(connection.toPart, true))

        if bind and partA and partB then
            if portAlreadyConnected(partA, partB, connection.kind)
                or portAlreadyConnected(partB, partA, connection.kind) then
                -- PlaceBind 可能已經因遊戲 AutoConnect 建立這條線；
                -- PipeBind/WireBind 在這種情況下不是冪等操作，不能再次呼叫。
                success = success + 1
                continue
            end

            local ok = pcall(function()
                bind:InvokeServer(partA, partB)
            end)
            if ok then
                success = success + 1
            else
                skipped = skipped + 1
            end
            task.wait(Config.ConnectionDelay)
        else
            skipped = skipped + 1
        end
    end
    return success, skipped
end

function Placer.placeOne(entry, targetCFrame)
    local template = findTemplate(entry.category, entry.name)
    if not template then
        return false, "模板不存在: " .. tostring(entry.name)
    end

    -- 放置參數第 6 個為 AutoConnect.Value：
    -- 藍圖批次建造時全面傳入 false（受 Config.DisableAutoConnect 控制，預設 true）。
    local autoConnect = not (Config.DisableAutoConnect ~= false)

    local ok, result = pcall(function()
        -- PlaceBind:InvokeServer(template, cframe, nil, autobuy, true, autoConnect)
        return PlaceBind:InvokeServer(template, targetCFrame, nil, true, true, autoConnect)
    end)

    if not ok then
        return false, tostring(result)
    end
    return true, result
end

function Placer.startBatch(blueprint, basePos, rotationDeg, statusCallback)
    if State.placing then
        showToast("⚠️ 已有建造任務進行中", Color3.fromRGB(230, 170, 50))
        return
    end

    State.placing = true
    local baseCF = CFrame.new(basePos)
    local rotCF = CFrame.Angles(0, math.rad(rotationDeg), 0)

    local total = #blueprint.entries
    local success, fail = 0, 0
    local errors = {}
    local beforeModels = getPlotModels()
    local usedModels = {}
    local aborted = false

    showToast(
        string.format("🏗️ 開始建造 %d 個元件...", total),
        Color3.fromRGB(70, 140, 230)
    )

    for i, entry in blueprint.entries do
        if not State.placing then
            showToast("⛔ 建造已中止", Color3.fromRGB(230, 170, 50))
            aborted = true
            break
        end

        local relativeCF = deserializeCF(entry.cf)
        local targetCF = baseCF * rotCF * relativeCF

        local ok, err = Placer.placeOne(entry, targetCF)
        if ok then
            success = success + 1
        else
            fail = fail + 1
            if #errors < 5 then
                table.insert(errors, string.format("%s: %s", entry.name, tostring(err)))
            end
        end

        if statusCallback then
            statusCallback(string.format("🏗️ %d/%d (✅%d ❌%d)", i, total, success, fail))
        end

        if i < total then
            task.wait(Config.PlacementDelay)
        end
    end

    State.placing = false

    if not aborted and Config.RestoreConnections and blueprint.connections and #blueprint.connections > 0 then
        task.wait(Config.ConnectionWait)
        local instanceMap = {}
        for index, entry in blueprint.entries do
            local relativeCF = deserializeCF(entry.cf)
            local expectedCF = baseCF * rotCF * relativeCF
            local model = findNewPlacedModel(entry, expectedCF.Position, beforeModels, usedModels)
            if model then
                instanceMap[index] = model
                usedModels[model] = true
            end
        end

        local linked, skipped = Placer.restoreConnections(blueprint, instanceMap)
        showToast(
            string.format("🔗 連線還原: ✅ %d ❌ %d", linked, skipped),
            skipped > 0 and Color3.fromRGB(230, 170, 50) or Color3.fromRGB(70, 190, 110),
            5
        )
    end

    local summary = string.format("🏗️ 建造完成: ✅ %d 成功, ❌ %d 失敗 (共 %d)", success, fail, total)
    showToast(summary, fail > 0 and Color3.fromRGB(230, 170, 50) or Color3.fromRGB(70, 190, 110), 6)

    if #errors > 0 then
        for _, e in errors do
            warn("[Blueprint Placer]", e)
        end
    end
end

function Placer.stopBatch()
    State.placing = false
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  9. UIManager — 使用者介面                                     ║
-- ╚═══════════════════════════════════════════════════════════════╝

local UI = {}

local Theme = {
    bg         = Color3.fromRGB(18, 20, 28),
    panel      = Color3.fromRGB(25, 28, 38),
    btn        = Color3.fromRGB(38, 42, 56),
    btnHover   = Color3.fromRGB(52, 58, 76),
    btnActive  = Color3.fromRGB(60, 100, 180),
    accent     = Color3.fromRGB(70, 140, 230),
    success    = Color3.fromRGB(70, 190, 110),
    warn       = Color3.fromRGB(230, 170, 50),
    error      = Color3.fromRGB(230, 70, 70),
    text       = Color3.fromRGB(210, 215, 225),
    subtext    = Color3.fromRGB(130, 135, 150),
    border     = Color3.fromRGB(45, 50, 65),
    separator  = Color3.fromRGB(40, 44, 58),
}

local screenGui, mainPanel, statusLabel, bpInfoLabel
local blueprintListFrame, saveDialogFrame, importDialogFrame
local gridBtn, rotateBtn

local function createButton(text, parent, color, height)
    height = height or 30
    color = color or Theme.btn

    local btn = new("TextButton", {
        Name            = text,
        Text            = text,
        Font            = Enum.Font.GothamBold,
        TextSize        = 13,
        TextColor3      = Theme.text,
        BackgroundColor3 = color,
        Size            = UDim2.new(1, -16, 0, height),
        AutoButtonColor = false,
        Parent          = parent,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 5), Parent = btn })
    new("UIPadding", {
        PaddingLeft  = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        Parent       = btn,
    })

    btn.MouseEnter:Connect(function() btn.BackgroundColor3 = Theme.btnHover end)
    btn.MouseLeave:Connect(function() btn.BackgroundColor3 = color end)

    return btn
end

local function createSeparator(parent)
    return new("Frame", {
        Name             = "Sep",
        Size             = UDim2.new(1, -20, 0, 1),
        BackgroundColor3 = Theme.separator,
        BorderSizePixel  = 0,
        Parent           = parent,
    })
end

local function createLabel(text, parent, size, tcolor)
    return new("TextLabel", {
        Name             = "Label",
        Text             = text,
        Font             = Enum.Font.Gotham,
        TextSize         = 12,
        TextColor3       = tcolor or Theme.subtext,
        BackgroundTransparency = 1,
        Size             = size or UDim2.new(1, -16, 0, 18),
        TextXAlignment   = Enum.TextXAlignment.Left,
        TextTruncate     = Enum.TextTruncate.AtEnd,
        Parent           = parent,
    })
end

function UI.create()
    screenGui = new("ScreenGui", {
        Name           = "IndustrialistBlueprintUI",
        ResetOnSpawn   = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        DisplayOrder   = 100,
        IgnoreGuiInset = false,
    })
    local parentOk = pcall(function() screenGui.Parent = CoreGui end)
    if not parentOk then screenGui.Parent = PlayerGui end

    -- ── Toast 通知 ──
    toastGui = new("Frame", {
        Name                   = "ToastContainer",
        Size                   = UDim2.new(0, 400, 0, 32),
        Position               = UDim2.new(0.5, -200, 0, 8),
        BackgroundColor3       = Color3.fromRGB(15, 15, 22),
        BackgroundTransparency = 0.15,
        BorderSizePixel        = 0,
        Visible                = false,
        Parent                 = screenGui,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = toastGui })
    new("UIStroke", { Color = Theme.border, Thickness = 1, Parent = toastGui })
    toastLabel = new("TextLabel", {
        Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
        TextSize = 13, TextColor3 = Theme.text,
        TextXAlignment = Enum.TextXAlignment.Center, Parent = toastGui,
    })

    -- ── 主面板 ──
    mainPanel = new("Frame", {
        Name                   = "MainPanel",
        Size                   = UDim2.new(0, 215, 0, 524),
        Position               = UDim2.new(1, -225, 0, 80),
        BackgroundColor3       = Theme.panel,
        BackgroundTransparency = 0.05,
        BorderSizePixel        = 0,
        Parent                 = screenGui,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = mainPanel })
    new("UIStroke", { Color = Theme.border, Thickness = 1, Transparency = 0.3, Parent = mainPanel })

    -- ── 標題列（可拖動）──
    local dragging, dragStart, startPos
    local titleBar = new("Frame", {
        Name = "TitleBar", Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = Theme.bg, BorderSizePixel = 0, Parent = mainPanel,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = titleBar })
    new("Frame", {
        Size = UDim2.new(1, 0, 0, 10), Position = UDim2.new(0, 0, 1, -10),
        BackgroundColor3 = Theme.bg, BorderSizePixel = 0, Parent = titleBar,
    })
    new("TextLabel", {
        Text = "🏗️ Blueprint System v1.1", Font = Enum.Font.GothamBold, TextSize = 14,
        TextColor3 = Theme.accent, BackgroundTransparency = 1,
        Size = UDim2.new(1, -40, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        TextXAlignment = Enum.TextXAlignment.Left, Parent = titleBar,
    })

    local contentFrame -- forward declaration
    local minimized = false
    local minimizeBtn = new("TextButton", {
        Text = "—", Font = Enum.Font.GothamBold, TextSize = 16,
        TextColor3 = Theme.subtext, BackgroundTransparency = 1,
        Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, -32, 0, 1),
        Parent = titleBar,
    })

    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true; dragStart = input.Position; startPos = mainPanel.Position
        end
    end)
    titleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
    end)
    addConn(UIS.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            mainPanel.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))

    -- ── 內容區域 ──
    contentFrame = new("Frame", {
        Name = "Content", Size = UDim2.new(1, 0, 1, -34),
        Position = UDim2.new(0, 0, 0, 34), BackgroundTransparency = 1,
        ClipsDescendants = true, Parent = mainPanel,
    })
    new("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5),
        HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = contentFrame,
    })
    new("UIPadding", {
        PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = contentFrame,
    })

    minimizeBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        contentFrame.Visible = not minimized
        minimizeBtn.Text = minimized and "+" or "—"
        mainPanel.Size = minimized
            and UDim2.new(0, 215, 0, 34)
            or  UDim2.new(0, 215, 0, 524)
    end)

    -- ═══ 操作按鈕 ═══
    local copyBtn   = createButton("📋  Copy Selection", contentFrame);   copyBtn.LayoutOrder = 1
    local pasteBtn  = createButton("📌  Paste / Build", contentFrame);    pasteBtn.LayoutOrder = 2
    rotateBtn       = createButton("🔄  Rotate 90° (0°)", contentFrame);  rotateBtn.LayoutOrder = 3
    gridBtn         = createButton("📐  Grid: OFF", contentFrame);        gridBtn.LayoutOrder = 4
    local previewModeBtn = createButton("👁️  預覽: 底座定位", contentFrame); previewModeBtn.LayoutOrder = 5
    local cancelBtn = createButton("❌  Cancel Preview", contentFrame);   cancelBtn.LayoutOrder = 6
    local stopBtn   = createButton("⛔  Stop Build", contentFrame, Color3.fromRGB(60, 30, 30))
    stopBtn.LayoutOrder = 7

    local sep1 = createSeparator(contentFrame); sep1.LayoutOrder = 10

    local saveBtn     = createButton("💾  Save Blueprint", contentFrame);       saveBtn.LayoutOrder = 11
    local loadBtn     = createButton("📂  Load Blueprint", contentFrame);       loadBtn.LayoutOrder = 12
    local clipCopyBtn = createButton("📎  Copy to Clipboard", contentFrame);    clipCopyBtn.LayoutOrder = 13
    local clipPasteBtn = createButton("📥  Import from Clipboard", contentFrame); clipPasteBtn.LayoutOrder = 14

    local sep2 = createSeparator(contentFrame); sep2.LayoutOrder = 20

    -- ⚙️ 間隔控制
    local delayLabel = createLabel("⚙️ 放置間隔: " .. Config.PlacementDelay .. "s", contentFrame)
    delayLabel.LayoutOrder = 21
    local delayFrame = new("Frame", {
        Size = UDim2.new(1, -16, 0, 26), BackgroundTransparency = 1,
        LayoutOrder = 22, Parent = contentFrame,
    })
    local delaySlowBtn = createButton("- 慢", delayFrame, Theme.btn, 24)
    delaySlowBtn.Size = UDim2.new(0.48, 0, 1, 0); delaySlowBtn.Position = UDim2.new(0, 0, 0, 0)
    local delayFastBtn = createButton("+ 快", delayFrame, Theme.btn, 24)
    delayFastBtn.Size = UDim2.new(0.48, 0, 1, 0); delayFastBtn.Position = UDim2.new(0.52, 0, 0, 0)

    local sep3 = createSeparator(contentFrame); sep3.LayoutOrder = 25

    -- 狀態列
    statusLabel = createLabel("✅ 準備就緒", contentFrame, UDim2.new(1, -16, 0, 18), Theme.text)
    statusLabel.LayoutOrder = 30; statusLabel.Font = Enum.Font.GothamBold

    bpInfoLabel = createLabel("📦 藍圖: (無) | 元件: 0 | 預估: $0", contentFrame, UDim2.new(1, -16, 0, 32), Theme.subtext)
    bpInfoLabel.LayoutOrder = 31; bpInfoLabel.TextWrapped = true

    -- ═══ 藍圖清單子面板 ═══
    blueprintListFrame = new("Frame", {
        Name = "BlueprintList", Size = UDim2.new(0, 215, 0, 280),
        Position = UDim2.new(0, -220, 0, 0), BackgroundColor3 = Theme.panel,
        BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false,
        Parent = mainPanel,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = blueprintListFrame })
    new("UIStroke", { Color = Theme.border, Thickness = 1, Transparency = 0.3, Parent = blueprintListFrame })
    new("TextLabel", {
        Text = "📂 已儲存藍圖", Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = Theme.accent, BackgroundColor3 = Theme.bg, BackgroundTransparency = 0,
        Size = UDim2.new(1, 0, 0, 28), Parent = blueprintListFrame,
    })
    local listScroll = new("ScrollingFrame", {
        Name = "Scroll", Size = UDim2.new(1, -8, 1, -34), Position = UDim2.new(0, 4, 0, 30),
        BackgroundTransparency = 1, ScrollBarThickness = 4,
        ScrollBarImageColor3 = Theme.accent, CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = blueprintListFrame,
    })
    new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), Parent = listScroll })

    -- ═══ 儲存對話框 ═══
    saveDialogFrame = new("Frame", {
        Name = "SaveDialog", Size = UDim2.new(0, 215, 0, 90),
        Position = UDim2.new(0, -220, 0, 0), BackgroundColor3 = Theme.panel,
        BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false,
        Parent = mainPanel,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = saveDialogFrame })
    new("UIStroke", { Color = Theme.border, Thickness = 1, Transparency = 0.3, Parent = saveDialogFrame })
    new("TextLabel", {
        Text = "💾 輸入藍圖名稱", Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = Theme.accent, BackgroundTransparency = 1,
        Size = UDim2.new(1, -8, 0, 22), Position = UDim2.new(0, 4, 0, 4),
        TextXAlignment = Enum.TextXAlignment.Left, Parent = saveDialogFrame,
    })
    local saveNameBox = new("TextBox", {
        Text = "", PlaceholderText = "MyBlueprint", Font = Enum.Font.Gotham,
        TextSize = 13, TextColor3 = Theme.text, PlaceholderColor3 = Theme.subtext,
        BackgroundColor3 = Theme.bg, Size = UDim2.new(1, -16, 0, 26),
        Position = UDim2.new(0, 8, 0, 28), ClearTextOnFocus = false, Parent = saveDialogFrame,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = saveNameBox })
    local saveConfirmBtn = createButton("✅ 確認儲存", saveDialogFrame, Color3.fromRGB(40, 80, 50), 26)
    saveConfirmBtn.Size = UDim2.new(1, -16, 0, 26); saveConfirmBtn.Position = UDim2.new(0, 8, 0, 58)

    -- ═══ 匯入對話框 ═══
    importDialogFrame = new("Frame", {
        Name = "ImportDialog", Size = UDim2.new(0, 300, 0, 140),
        Position = UDim2.new(0, -310, 0, 0), BackgroundColor3 = Theme.panel,
        BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false,
        Parent = mainPanel,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 8), Parent = importDialogFrame })
    new("UIStroke", { Color = Theme.border, Thickness = 1, Transparency = 0.3, Parent = importDialogFrame })
    new("TextLabel", {
        Text = "📥 貼上 JSON 藍圖資料", Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = Theme.accent, BackgroundTransparency = 1,
        Size = UDim2.new(1, -8, 0, 22), Position = UDim2.new(0, 4, 0, 4),
        TextXAlignment = Enum.TextXAlignment.Left, Parent = importDialogFrame,
    })
    local importBox = new("TextBox", {
        Text = "", PlaceholderText = '{"name":"...", "entries":[...]}',
        Font = Enum.Font.Code, TextSize = 11, TextColor3 = Theme.text,
        PlaceholderColor3 = Theme.subtext, BackgroundColor3 = Theme.bg,
        Size = UDim2.new(1, -16, 0, 70), Position = UDim2.new(0, 8, 0, 28),
        ClearTextOnFocus = true, MultiLine = true, TextWrapped = true,
        TextYAlignment = Enum.TextYAlignment.Top, Parent = importDialogFrame,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = importBox })
    local importConfirmBtn = createButton("✅ 匯入", importDialogFrame, Color3.fromRGB(40, 80, 50), 26)
    importConfirmBtn.Size = UDim2.new(1, -16, 0, 26); importConfirmBtn.Position = UDim2.new(0, 8, 0, 106)

    -- ═══ 輔助函式 ═══
    local function updateBlueprintInfo()
        if State.blueprint then
            local bp = State.blueprint
            bpInfoLabel.Text = string.format(
                "📦 %s\n元件: %d | 連線: %d | 預估: $%s",
                bp.name or "?", bp.totalParts or 0, bp.connections and #bp.connections or 0, tostring(bp.estimatedCost or 0)
            )
        else
            bpInfoLabel.Text = "📦 藍圖: (無) | 元件: 0 | 預估: $0"
        end
    end

    local function updateStatus(text) if statusLabel then statusLabel.Text = text end end
    local function updateRotateBtn()
        if rotateBtn then rotateBtn.Text = "🔄  Rotate 90° (" .. State.rotation .. "°)" end
    end
    local function updateGridBtn()
        if gridBtn then
            local label = Config.GridSize == 0 and "OFF" or tostring(Config.GridSize)
            gridBtn.Text = "📐  Grid: " .. label
        end
    end

    local function refreshBlueprintList()
        for _, child in listScroll:GetChildren() do
            if child:IsA("Frame") then child:Destroy() end
        end
        local files = Storage.listFiles()
        if #files == 0 then
            createLabel("  (空)", listScroll, UDim2.new(1, 0, 0, 24))
            return
        end
        for idx, file in files do
            local row = new("Frame", {
                Size = UDim2.new(1, -4, 0, 28), BackgroundColor3 = Theme.btn,
                LayoutOrder = idx, Parent = listScroll,
            })
            new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = row })
            local nameBtn = new("TextButton", {
                Text = "  " .. file.name, Font = Enum.Font.Gotham, TextSize = 12,
                TextColor3 = Theme.text, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, BackgroundTransparency = 1,
                Size = UDim2.new(1, -30, 1, 0), Parent = row,
            })
            local delBtn = new("TextButton", {
                Text = "🗑️", Font = Enum.Font.Gotham, TextSize = 14,
                BackgroundTransparency = 1, Size = UDim2.new(0, 28, 1, 0),
                Position = UDim2.new(1, -28, 0, 0), Parent = row,
            })
            nameBtn.MouseButton1Click:Connect(function()
                local bp = Storage.loadFromFile(file.path)
                if bp then
                    State.blueprint = bp; updateBlueprintInfo()
                    blueprintListFrame.Visible = false
                end
            end)
            delBtn.MouseButton1Click:Connect(function()
                Storage.deleteFile(file.path)
                showToast("🗑️ 已刪除: " .. file.name, Theme.warn, 2)
                refreshBlueprintList()
            end)
        end
    end

    -- ═══ 按鈕事件 ═══
    copyBtn.MouseButton1Click:Connect(function()
        if State.placing then showToast("⚠️ 建造中", Theme.warn) return end
        updateStatus("⏳ 捕獲中...")
        task.spawn(function()
            local bp = Capturer.captureFromNativePreview()
            if bp then
                State.blueprint = bp; updateBlueprintInfo(); updateStatus("✅ 捕獲完成")
            else
                updateStatus("❌ 捕獲失敗")
            end
        end)
    end)

    pasteBtn.MouseButton1Click:Connect(function()
        if not State.blueprint then showToast("❌ 請先載入藍圖", Theme.error) return end
        if State.placing then showToast("⚠️ 建造進行中", Theme.warn) return end
        if State.previewing then
            local pos, rot = State.previewPos, State.rotation
            Previewer.stop(); updateStatus("🏗️ 建造中...")
            task.spawn(function()
                Placer.startBatch(State.blueprint, pos, rot, updateStatus)
                updateStatus("✅ 準備就緒")
            end)
        else
            Previewer.start(State.blueprint); updateStatus("👻 預覽模式")
        end
    end)

    rotateBtn.MouseButton1Click:Connect(function() Previewer.rotate(); updateRotateBtn() end)
    gridBtn.MouseButton1Click:Connect(function() Previewer.cycleGrid(); updateGridBtn() end)
    previewModeBtn.MouseButton1Click:Connect(function()
        Previewer.togglePreviewMode()
        previewModeBtn.Text = Config.PreviewMode == "base" and "👁️  預覽: 底座定位" or "👁️  預覽: 完整外框"
    end)

    cancelBtn.MouseButton1Click:Connect(function()
        Previewer.stop(); State.rotation = 0; updateRotateBtn(); updateStatus("✅ 準備就緒")
        showToast("❌ 預覽已取消", Theme.subtext, 2)
    end)

    stopBtn.MouseButton1Click:Connect(function() Placer.stopBatch() end)

    saveBtn.MouseButton1Click:Connect(function()
        if not State.blueprint then showToast("❌ 無藍圖", Theme.error) return end
        saveNameBox.Text = State.blueprint.name or ""
        saveDialogFrame.Visible = not saveDialogFrame.Visible
        blueprintListFrame.Visible = false; importDialogFrame.Visible = false
    end)
    saveConfirmBtn.MouseButton1Click:Connect(function()
        local name = saveNameBox.Text; if name == "" then name = State.blueprint.name end
        Storage.saveToFile(State.blueprint, name); saveDialogFrame.Visible = false
    end)

    loadBtn.MouseButton1Click:Connect(function()
        refreshBlueprintList()
        blueprintListFrame.Visible = not blueprintListFrame.Visible
        saveDialogFrame.Visible = false; importDialogFrame.Visible = false
    end)

    clipCopyBtn.MouseButton1Click:Connect(function()
        if not State.blueprint then showToast("❌ 無藍圖", Theme.error) return end
        Storage.copyToClipboard(State.blueprint)
    end)

    clipPasteBtn.MouseButton1Click:Connect(function()
        importDialogFrame.Visible = not importDialogFrame.Visible
        saveDialogFrame.Visible = false; blueprintListFrame.Visible = false
    end)
    importConfirmBtn.MouseButton1Click:Connect(function()
        local text = importBox.Text
        if text == "" then showToast("❌ 請貼上 JSON", Theme.error) return end
        local bp = Storage.deserialize(text)
        if bp then
            State.blueprint = bp; updateBlueprintInfo()
            importDialogFrame.Visible = false; importBox.Text = ""
            showToast("✅ 匯入成功", Theme.success)
        else
            showToast("❌ JSON 解析失敗", Theme.error)
        end
    end)

    delaySlowBtn.MouseButton1Click:Connect(function()
        Config.PlacementDelay = math.min(Config.PlacementDelay + 0.05, 1.0)
        delayLabel.Text = string.format("⚙️ 放置間隔: %.2fs", Config.PlacementDelay)
    end)
    delayFastBtn.MouseButton1Click:Connect(function()
        Config.PlacementDelay = math.max(Config.PlacementDelay - 0.05, 0.02)
        delayLabel.Text = string.format("⚙️ 放置間隔: %.2fs", Config.PlacementDelay)
    end)

    updateBlueprintInfo(); updateRotateBtn(); updateGridBtn()
    return screenGui
end

function UI.destroy()
    if screenGui then pcall(function() screenGui:Destroy() end); screenGui = nil end
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  10. 主控制器 — 快捷鍵 & 流程                                  ║
-- ╚═══════════════════════════════════════════════════════════════╝

local Controller = {}

function Controller.handleInput(input, gameProcessed)
    if gameProcessed then return end

    -- 預覽模式專屬
    if State.previewing then
        if input.KeyCode == Enum.KeyCode.R then
            Previewer.rotate()
            if rotateBtn then rotateBtn.Text = "🔄  Rotate 90° (" .. State.rotation .. "°)" end
            return
        end
        if input.KeyCode == Enum.KeyCode.G then
            Previewer.cycleGrid()
            if gridBtn then
                local label = Config.GridSize == 0 and "OFF" or tostring(Config.GridSize)
                gridBtn.Text = "📐  Grid: " .. label
            end
            return
        end
        if input.KeyCode == Enum.KeyCode.Escape then
            Previewer.stop(); State.rotation = 0
            if rotateBtn then rotateBtn.Text = "🔄  Rotate 90° (0°)" end
            if statusLabel then statusLabel.Text = "✅ 準備就緒" end
            showToast("❌ 預覽已取消", Theme.subtext, 2)
            return
        end
        if input.KeyCode == Enum.KeyCode.Return
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            local pos, rot = State.previewPos, State.rotation
            Previewer.stop()
            if statusLabel then statusLabel.Text = "🏗️ 建造中..." end
            task.spawn(function()
                Placer.startBatch(State.blueprint, pos, rot, function(s)
                    if statusLabel then statusLabel.Text = s end
                end)
                if statusLabel then statusLabel.Text = "✅ 準備就緒" end
            end)
            return
        end
    end

    -- 全域快捷鍵
    local ctrl = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)

    if ctrl and input.KeyCode == Enum.KeyCode.C then
        if State.placing then return end
        if statusLabel then statusLabel.Text = "⏳ 捕獲中..." end
        task.spawn(function()
            local bp = Capturer.captureFromNativePreview()
            if bp then
                State.blueprint = bp
                if bpInfoLabel then
                    bpInfoLabel.Text = string.format(
                        "📦 %s\n元件: %d | 連線: %d | 預估: $%s",
                        bp.name, bp.totalParts, bp.connections and #bp.connections or 0, tostring(bp.estimatedCost)
                    )
                end
                if statusLabel then statusLabel.Text = "✅ 捕獲完成" end
            else
                if statusLabel then statusLabel.Text = "❌ 捕獲失敗" end
            end
        end)
        return
    end

    if ctrl and input.KeyCode == Enum.KeyCode.V then
        if not State.blueprint then showToast("❌ 請先複製/載入藍圖", Theme.error) return end
        if State.placing then return end
        if not State.previewing then
            Previewer.start(State.blueprint)
            if statusLabel then statusLabel.Text = "👻 預覽模式" end
        end
        return
    end
end

function Controller.init()
    addConn(UIS.InputBegan:Connect(Controller.handleInput))
end

-- ╔═══════════════════════════════════════════════════════════════╗
-- ║  11. 啟動 & 清理註冊                                          ║
-- ╚═══════════════════════════════════════════════════════════════╝

local function cleanup()
    Previewer.stop()
    Placer.stopBatch()
    UI.destroy()
    for _, conn in Connections do pcall(function() conn:Disconnect() end) end
    table.clear(Connections)
    table.clear(State.ghosts)
    State.blueprint = nil; State.previewing = false; State.placing = false
    local oldGhost = workspace:FindFirstChild("BlueprintGhostPreview")
    if oldGhost then pcall(function() oldGhost:Destroy() end) end
end

getgenv().__IndustrialistBP_Cleanup = cleanup

-- 清理先前殘留
local oldGhost = workspace:FindFirstChild("BlueprintGhostPreview")
if oldGhost then pcall(function() oldGhost:Destroy() end) end

UI.create()
Controller.init()
Storage.ensureFolder()

print("═══════════════════════════════════════════")
print("  🏗️  Industrialist Blueprint System v1.1")
print("  📋 Ctrl+C = Copy from Delete Selection")
print("  📌 Ctrl+V = Paste Preview")
print("  🔄 R = Rotate 90°  |  📐 G = Grid Snap")
print("  ✅ Enter/Click = Build  |  ❌ Esc = Cancel")
print("═══════════════════════════════════════════")

showToast("🏗️ Blueprint System v1.1 已啟動", Color3.fromRGB(70, 140, 230), 4)
