-- Industrialist 整合腳本：從 Script-Hub 載入各功能
-- 設定：IndustrialistSuite.json；卸載：getgenv().__IndustrialistSuite.Unload()
if game.GameId ~= 3448264866 then return end
if not game:IsLoaded() then game.Loaded:Wait() end

local HttpService = game:GetService("HttpService")
local LocalPlayer = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local CoreGui = game:GetService("CoreGui")
local function disconnectAll(connections)
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
end
local function mountHiddenGui(gui)
	local ok = pcall(function() gui.Parent = type(gethui) == "function" and gethui() or CoreGui end)
	if not ok or not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
end
local env = (type(getgenv) == "function" and getgenv()) or _G
local SUITE_KEY = "__IndustrialistSuite"
local SETTINGS_PATH = "IndustrialistSuite.json"
local SENKO_URL = "https://raw.githubusercontent.com/Tseting-nil/senko-ui/main/SenkoUI.lua"
local RAW_BASE = "https://raw.githubusercontent.com/Tseting-nil/Script-Hub/main/Industrialist/"
local Window: any = nil
if type(env[SUITE_KEY]) == "table" and type(env[SUITE_KEY].Unload) == "function" then
	pcall(env[SUITE_KEY].Unload)
end
local function log(message: string)
	print("[工業家] " .. message)
end

-- 保留電線狀態，避免重複安裝 __namecall hook。
local function stopStandalone(key: string, method: string)
	local state = env[key]
	if method == "function" then
		if type(state) == "function" then state() end
	elseif type(state) == "table" and type(state[method]) == "function" then
		state[method]()
	end
	if key ~= "__IndustrialistWireUnlimitedState" and env[key] == state then
		env[key] = nil
	end
end

local function buildWireHintModule()
	local COLOR_OK = Color3.fromRGB(110, 225, 160)
	local COLOR_FAR = Color3.fromRGB(240, 95, 95)
	local CURSOR_OFFSET = Vector2.new(22, 14)

	local mouse = LocalPlayer:GetMouse()
	local selectedNode: BasePart? = nil
	local renderConn: RBXScriptConnection? = nil
	local bindConns = {} -- NodeSelected 的監聽，遊戲重建介面時重新綁定
	local guiAddedConn: RBXScriptConnection? = nil
	local gui: any, panel: any, distanceLabel: any, detailLabel: any = nil, nil, nil, nil

	-- 與遊戲 WireUtils.GetWireRange 相同的規則
	local function getWireRange(node: BasePart): number
		local range = node:GetAttribute("WireRange")
		if type(range) == "number" then
			return range
		end
		local difficulty = workspace:GetAttribute("Difficulty")
		return type(difficulty) == "number" and difficulty >= 4 and 60 or 40
	end

	-- 遊戲只比較水平距離，高低差不算
	local function getHorizontalDistance(a: Vector3, b: Vector3): number
		return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
	end

	local function isPowerNode(part: Instance): boolean
		return part:IsA("BasePart") and CollectionService:HasTag(part, "PowerNode")
	end

	-- 游標指到接點就用該接點；指到機身則取同一建物中離游標最近的接點
	local function findHoveredNode(): BasePart?
		local target = mouse.Target
		if not target then
			return nil
		end
		if isPowerNode(target) then
			return target ~= selectedNode and target or nil
		end

		local plots = workspace:FindFirstChild("Plots")
		local model = target:FindFirstAncestorOfClass("Model")
		if not plots or not model or not model:IsDescendantOf(plots) then
			return nil
		end
		local hitPosition = mouse.Hit.Position
		local best, bestDistance = nil, math.huge
		for _, child in ipairs(model:GetDescendants()) do
			if child ~= selectedNode and isPowerNode(child) then
				local distance = (child.Position - hitPosition).Magnitude
				if distance < bestDistance then
					best, bestDistance = child, distance
				end
			end
		end
		return best
	end

	local function updateHint()
		local node = selectedNode
		if not node or not node:IsDescendantOf(workspace) or not mouse.Target then
			panel.Visible = false
			return
		end

		local hovered = findHoveredNode()
		local distance = getHorizontalDistance(node.Position, hovered and hovered.Position or mouse.Hit.Position)
		local range = getWireRange(node)
		local inRange = distance <= range

		distanceLabel.Text = string.format("%.1f / %d", distance, range)
		distanceLabel.TextColor3 = inRange and COLOR_OK or COLOR_FAR

		local detail = ""
		if not inRange then
			detail = string.format("超出 %.1f", distance - range)
			-- 反過來接時，對方成為起點：起點不能是 Input，終點不能是 Output
			if hovered
				and distance <= getWireRange(hovered)
				and not hovered:GetAttribute("Input")
				and not node:GetAttribute("Output")
			then
				detail = string.format("改從這一端開始接（上限 %d）", getWireRange(hovered))
			end
		end
		detailLabel.Text = detail
		detailLabel.Visible = detail ~= ""

		local cursor = UIS:GetMouseLocation() + CURSOR_OFFSET
		panel.Position = UDim2.fromOffset(cursor.X, cursor.Y)
		panel.Visible = true
	end

	local function setSelectedNode(node: Instance?)
		selectedNode = node and node:IsA("BasePart") and node or nil
		if selectedNode then
			if not renderConn then
				renderConn = RunService.RenderStepped:Connect(updateHint)
			end
			return
		end
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		if panel then
			panel.Visible = false
		end
	end

	local function createLabel(order: number, textSize: number): TextLabel
		local label = Instance.new("TextLabel")
		label.LayoutOrder = order
		label.AutomaticSize = Enum.AutomaticSize.XY
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = textSize
		label.TextColor3 = Color3.fromRGB(235, 238, 245)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Text = ""
		label.Parent = panel
		return label
	end

	local function createGui()
		gui = Instance.new("ScreenGui")
		gui.Name = "IndustrialistWireHint"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true -- 與 GetMouseLocation 使用同一座標
		gui.DisplayOrder = 90

		panel = Instance.new("Frame")
		panel.AutomaticSize = Enum.AutomaticSize.XY
		panel.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
		panel.BackgroundTransparency = 0.15
		panel.BorderSizePixel = 0
		panel.Visible = false
		panel.Parent = gui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = panel

		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 5)
		padding.PaddingBottom = UDim.new(0, 5)
		padding.PaddingLeft = UDim.new(0, 9)
		padding.PaddingRight = UDim.new(0, 9)
		padding.Parent = panel

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 2)
		layout.Parent = panel

		distanceLabel = createLabel(1, 16)
		detailLabel = createLabel(2, 13)
		mountHiddenGui(gui)
	end

	-- 遊戲的 Wire 工具把第一個接點寫在 PlayerGui.TutorialRestrictions.NodeSelected
	local function bindNodeSelected(restrictions: Instance): boolean
		local value = restrictions:WaitForChild("NodeSelected", 10)
		if not value or not value:IsA("ObjectValue") or not gui then
			return false
		end
		disconnectAll(bindConns)
		table.insert(bindConns, value:GetPropertyChangedSignal("Value"):Connect(function()
			setSelectedNode(value.Value)
		end))
		setSelectedNode(value.Value)
		return true
	end

	local function start()
		local playerGui = LocalPlayer:WaitForChild("PlayerGui")
		local restrictions = playerGui:WaitForChild("TutorialRestrictions", 10)
		createGui()
		if not restrictions or not bindNodeSelected(restrictions) then
			error("找不到 PlayerGui.TutorialRestrictions.NodeSelected", 0)
		end
		guiAddedConn = playerGui.ChildAdded:Connect(function(child)
			if child.Name == "TutorialRestrictions" then
				bindNodeSelected(child)
			end
		end)
	end

	local function stop()
		if guiAddedConn then
			guiAddedConn:Disconnect()
			guiAddedConn = nil
		end
		disconnectAll(bindConns)
		setSelectedNode(nil)
		if gui then
			gui:Destroy()
		end
		gui, panel, distanceLabel, detailLabel = nil, nil, nil, nil
	end

	return { Start = start, Stop = stop }
end


-- 清除可能已單獨啟動的電線提示或舊無限距離功能。
pcall(stopStandalone, "__IndustrialistWireHint", "Cleanup")
pcall(stopStandalone, "__IndustrialistWireUnlimitedState", "Cleanup")

local definitions = {
	Blueprint = { "藍圖複製貼上", "複製、預覽與貼上藍圖", "Industrialist藍圖複製貼上.lua", "__IndustrialistBP_Cleanup", "function", true },
	Planner = { "產線規劃", "開啟產線規劃獨立介面", "Industrialist產線規劃.lua", "__IndustrialistPlanner", "Unload", false },
	Search = { "中文智慧搜尋", "配方書、背包及研究支援中文搜尋", "Industrialist中文智慧搜尋.lua", "__IndustrialistSmartChineseSearch", "Cleanup", true },
	PipeSort = { "背包管道排序", "依管道類型與長度排序", "Industrialist背包管道排序.lua", "__IndustrialistPipeInventorySort", "Cleanup", true },
	Localization = { "遊戲漢化", "翻譯遊戲介面", "Industrialist遊戲漢化.lua", "__IndustrialistLocalization", "Unload", false },
	AntiAfk = { "防掛機", "避免閒置時被踢出", "IndustrialistAntiAFK.lua", "__IndustrialistAntiAFK", "Cleanup", true },
}
local MODULE_ORDER = { "Blueprint", "WireHint", "Planner", "Search", "PipeSort", "Localization", "AntiAfk" }
type Module = any
local Modules = {}
for _, id in ipairs({ "Blueprint", "Planner", "Search", "PipeSort", "Localization", "AntiAfk" }) do
	local def = definitions[id]
	local ok, err = pcall(stopStandalone, def[4], def[5])
	if not ok then warn("[工業家] 清理 " .. def[1] .. " 失敗：" .. tostring(err)) end
	local function build()
		return {
			Start = function()
				local source = game:HttpGet(RAW_BASE .. HttpService:UrlEncode(def[3]))
				local chunk, compileError = loadstring(source, "@" .. def[3])
				assert(chunk, compileError or "編譯失敗")
				chunk()
				local state = env[def[4]]
				if def[5] == "function" then
					assert(type(state) == "function", "腳本未提供清理介面")
				else
					assert(type(state) == "table" and type(state[def[5]]) == "function", "腳本未提供清理介面")
				end
			end,
			Stop = function() stopStandalone(def[4], def[5]) end,
		}
	end
	Modules[id] = { Id = id, Title = def[1], Description = def[2], Build = build,
		Impl = nil, Desired = def[6], Running = false, Busy = false, Toggle = nil }
end

Modules.WireHint = { Id = "WireHint", Title = "電線距離顯示", Description = "顯示電線距離與上限，超距時提示", Build = buildWireHintModule,
	Impl = nil, Desired = true, Running = false, Busy = false, Toggle = nil }

local Suite = { Closed = false }
env[SUITE_KEY] = Suite

local function loadSettings()
	if type(isfile) ~= "function" or type(readfile) ~= "function" or not isfile(SETTINGS_PATH) then
		return
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(SETTINGS_PATH))
	end)
	if not ok or type(data) ~= "table" then
		warn("[工業家] 設定檔無法讀取，改用預設值")
		return
	end
	for id, module in pairs(Modules) do
		if type(data[id]) == "boolean" then
			module.Desired = data[id]
		end
	end
end

local function saveSettings()
	if type(writefile) ~= "function" then
		return
	end
	local data = {}
	for id, module in pairs(Modules) do
		data[id] = module.Desired
	end
	local ok, err = pcall(function()
		writefile(SETTINGS_PATH, HttpService:JSONEncode(data))
	end)
	if not ok then
		warn("[工業家] 設定檔無法寫入：" .. tostring(err))
	end
end

-- 執行緒 require 遊戲模組後會失去操作隱藏層 UI 的權限，
-- 所以模組的啟停都放在獨立執行緒，呼叫端才能繼續更新介面
local function runIsolated(fn: () -> ()): (boolean, any)
	local done, ok, err = false, false, nil
	task.spawn(function()
		ok, err = pcall(fn)
		done = true
	end)
	while not done do
		task.wait()
	end
	return ok, err
end

local function reportFailure(module: Module, err: any)
	warn(string.format("[工業家] %s 啟動失敗：%s", module.Title, tostring(err)))
	if module.Toggle then
		module.Toggle:Set(false, true)
	end
	if Window then
		Window:Notify({ Title = module.Title .. " 啟動失敗", Content = tostring(err), Duration = 6 })
	end
end

-- 讓模組狀態追上 Desired。啟停途中又被切換時，由同一個迴圈接著處理
local function reconcile(module: Module)
	if module.Busy then
		return
	end
	module.Busy = true
	while module.Desired ~= module.Running do
		if module.Desired then
			local ok, err = runIsolated(function()
				module.Impl = module.Impl or module.Build()
				module.Impl.Start()
			end)
			if ok then
				module.Running = true
			else
				if module.Impl then
					runIsolated(module.Impl.Stop)
				end
				module.Desired = false
				reportFailure(module, err)
			end
		else
			local ok, err = runIsolated(module.Impl.Stop)
			module.Running = false
			if not ok then
				warn(string.format("[工業家] %s 停用時發生錯誤：%s", module.Title, tostring(err)))
			end
		end
	end
	module.Busy = false
end

local destroyWindow: any = nil

function Suite.Unload()
	if Suite.Closed then
		return
	end
	Suite.Closed = true
	for _, id in ipairs(MODULE_ORDER) do
		local module = Modules[id]
		module.Desired = false
		reconcile(module)
		while module.Busy do
			task.wait()
		end
	end
	if Window and destroyWindow then
		pcall(destroyWindow, Window)
	end
	if env[SUITE_KEY] == Suite then
		env[SUITE_KEY] = nil
	end
	log("已卸載")
end

-- ════════════════════════════════════════════════════════════════
-- senko-ui：只放功能開關
-- ════════════════════════════════════════════════════════════════

local function buildWindow(SenkoUI: any)
	-- 角色壁紙插件清單，要在 CreateWindow 之前讀取；讀不到不影響功能
	pcall(function()
		SenkoUI:LoadPlugins()
	end)

	local win = SenkoUI:CreateWindow({
		Title = "工業家",
		Subtitle = "Industrialist v1.1",
		Footer = "Industrialist Suite",
		GuiName = "IndustrialistSuiteUI",
		ToggleKey = Enum.KeyCode.LeftAlt,
		Intro = false,
	})

	-- 視窗的 × 只會關閉介面，改成一併停用功能，避免功能留在背景卻沒有開關
	destroyWindow = win.Destroy
	win.Destroy = function()
		task.spawn(Suite.Unload)
	end

	local function addToggles(section: any, ids: { string })
		for _, id in ipairs(ids) do
			local module = Modules[id]
			module.Toggle = section:AddToggle({
				Title = module.Title,
				Description = module.Description,
				Default = module.Desired,
				Callback = function(on)
					if Suite.Closed then
						return
					end
					module.Desired = on
					saveSettings()
					reconcile(module)
				end,
			})
		end
	end

	local tab = win:AddTab({ Title = "功能", Subtitle = "功能開關", Icon = "toggle-right" })
	addToggles(tab:AddSection({ Title = "Build", Caption = "建造" }), { "Blueprint", "WireHint", "Planner" })
	addToggles(tab:AddSection({ Title = "Inventory", Caption = "背包與配方書" }), { "Search", "PipeSort", "Localization" })

	local system = tab:AddSection({ Title = "System", Caption = "系統" })
	addToggles(system, { "AntiAfk" })
	system:AddButton({
		Title = "停用全部並卸載",
		Callback = Suite.Unload,
	})

	win:AddThemeTab()
	Window = win
end

loadSettings()

local uiOk, uiErr = pcall(function()
	buildWindow(loadstring(game:HttpGet(SENKO_URL))())
end)
if not uiOk then
	warn("[工業家] senko-ui 載入失敗，功能仍會依設定啟動，但沒有開關介面：" .. tostring(uiErr))
end

if Suite.Closed then
	-- 載入介面期間又重新執行了腳本，讓新的接手
	if Window then
		pcall(destroyWindow, Window)
	end
	return
end

for _, id in ipairs(MODULE_ORDER) do
	task.spawn(reconcile, Modules[id])
end
log("整合腳本已啟動")
