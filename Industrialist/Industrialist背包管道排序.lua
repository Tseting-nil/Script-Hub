-- Industrialist 背包管道排序 (v1.1 適配版)
-- 依「管道類型」與「形狀 / 長度階層」排序背包內的 Pipes 管道物品
-- 適配遊戲版本 1.1：改用 GameId 判斷，並支援 Inventory.Frame.Frame.Container.Items.<Tier>.MainFrame 結構

local INDUSTRIALIST_GAME_ID = 3448264866
if game.GameId ~= INDUSTRIALIST_GAME_ID then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local STATE_KEY = "__IndustrialistPipeInventorySort"

-- 若先前已存在舊的連線，先進行清理
if getgenv()[STATE_KEY] and type(getgenv()[STATE_KEY].Cleanup) == "function" then
	pcall(getgenv()[STATE_KEY].Cleanup)
end

local State = {
	Running = true,
	SortQueued = false,
	Connections = {},
}
getgenv()[STATE_KEY] = State

local CONFIG = {
	PipeCategoryNames = { "Pipes", "Pipe" },
	SortDebounce = 0.1,

	-- 形狀 / 長度階層權重（數字越小越前面）
	ShapeWeights = {
		{ pattern = "short", weight = 10 }, -- 短管 (Short)
		{ pattern = "long", weight = 30 }, -- 長管 (Long)
		{ pattern = "section", weight = 40 }, -- 管段 (Section)
		{ pattern = "turn", weight = 50 }, -- 彎管 (Turn)
		{ pattern = "junction", weight = 60 }, -- 三向接頭 (Junction / T型)
		{ pattern = "intersection", weight = 70 }, -- 四向/十字交叉 (Intersection)
		{ pattern = "passthrough", weight = 75 }, -- 穿透/穿越 (Passthrough)
		{ pattern = "valve", weight = 80 }, -- 閥門 (Valve)
		{ pattern = "gate", weight = 85 }, -- 閘門 (Gate)
		{ pattern = "control", weight = 88 }, -- 控制器 (Control)
		{ pattern = "bypass", weight = 90 }, -- 旁路/分流 (Bypass)
		{ pattern = "conversion", weight = 95 }, -- 轉換管 (Conversion)
	},
	DefaultStandardWeight = 20, -- 一般/標準直管 (如 Pipe, Fluid Pipe, Large Fluid Pipe)
}

-- 建立 Pipes 分類物品名稱查找表（來自 ReplicatedStorage.PlacementSystem.Buildings.Pipes）
local function buildPipeItemSet()
	local set = {}
	local placementSys = ReplicatedStorage:FindFirstChild("PlacementSystem")
	local buildings = placementSys and placementSys:FindFirstChild("Buildings")
	local pipesFolder = buildings and buildings:FindFirstChild("Pipes")
	if pipesFolder then
		for _, item in ipairs(pipesFolder:GetChildren()) do
			set[item.Name] = true
		end
	end
	return set
end

local PipeItemSet = buildPipeItemSet()

-- 計算物品的排序分數 (分數越低排越前面)
local function getItemSortScore(rawName)
	local name = string.lower(rawName)

	-- 1. 大分類類型權重 (Type Score)
	local typeScore = 100 -- 預設一般物品管道 (Item Pipe)
	if string.find(name, "large") then
		typeScore = 300 -- 大型流體管道 (Large Fluid Pipe)
	elseif string.find(name, "fluid") then
		typeScore = 200 -- 一般流體管道 (Fluid Pipe)
	elseif
		string.find(name, "valve")
		or string.find(name, "gate")
		or string.find(name, "control")
		or string.find(name, "bypass")
	then
		typeScore = 400 -- 獨立控制/閥門元件
	end

	-- 2. 形狀 / 長度階層權重 (Shape Score)
	local shapeScore = nil
	for _, shape in ipairs(CONFIG.ShapeWeights) do
		if string.find(name, shape.pattern) then
			shapeScore = shape.weight
			break
		end
	end
	if not shapeScore then
		shapeScore = CONFIG.DefaultStandardWeight -- 標準直管
	end

	-- 3. 特殊屬性微調 (如生鏽 Rusty 稍後於同類新品)
	local penaltyScore = 0
	if string.find(name, "rusty") then
		penaltyScore = penaltyScore + 2
	end

	return (typeScore * 1000) + (shapeScore * 10) + penaltyScore
end

local function getInventoryGui()
	local currentPlayerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	return currentPlayerGui and currentPlayerGui:FindFirstChild("Inventory")
end

local function getInventoryContainer()
	local inventory = getInventoryGui()
	local frame = inventory and inventory:FindFirstChild("Frame")
	local innerFrame = frame and frame:FindFirstChild("Frame")
	return innerFrame and innerFrame:FindFirstChild("Container")
end

local function isInventoryOpen()
	local inventory = getInventoryGui()
	if not inventory or not inventory.Enabled then
		return false
	end
	local frame = inventory:FindFirstChild("Frame")
	if not frame or not frame.Visible then
		return false
	end
	local openValue = inventory:FindFirstChild("Open")
	if openValue and openValue:IsA("BoolValue") and not openValue.Value then
		return false
	end
	return true
end

local function isPipeCategory(instance)
	local name = string.lower(instance.Name)
	for _, categoryName in ipairs(CONFIG.PipeCategoryNames) do
		if name == string.lower(categoryName) then
			return true
		end
	end
	return false
end

local function getButtonLabel(button)
	local nameLabel = button:FindFirstChild("ItemName", true)
	if nameLabel and nameLabel:IsA("TextLabel") and nameLabel.Text ~= "" then
		return nameLabel.Text
	end
	if (button:IsA("TextButton") or button:IsA("TextLabel")) and button.Text ~= "" then
		return button.Text
	end
	return button.Name
end

local function isSortableItemObject(child)
	return child:IsA("GuiButton")
		or (
			child:IsA("GuiObject")
			and not child:IsA("UIComponent")
			and not child:IsA("UIGridLayout")
			and not child:IsA("UIListLayout")
			and not child:IsA("UIPadding")
			and not child:IsA("UIGradient")
		)
end

local function sortButtonList(buttons)
	table.sort(buttons, function(left, right)
		local leftName = getButtonLabel(left)
		local rightName = getButtonLabel(right)
		local leftScore = getItemSortScore(leftName)
		local rightScore = getItemSortScore(rightName)

		if leftScore == rightScore then
			return string.lower(leftName) < string.lower(rightName)
		end
		return leftScore < rightScore
	end)

	for index, button in ipairs(buttons) do
		button.LayoutOrder = index
	end
end

local function sortPipeFrames()
	local container = getInventoryContainer()
	local inventory = getInventoryGui()
	local root = container or inventory
	if not root then
		return false
	end

	-- 確保查找表已建立（若遊戲載入較慢可補建）
	if next(PipeItemSet) == nil then
		PipeItemSet = buildPipeItemSet()
	end

	local sortedAny = false

	-- v1.1 結構：Container.Items.<Tier>.MainFrame（所有分類按鈕共用 Tier MainFrame，以 Visible 切換）
	local itemsScroll = container and container:FindFirstChild("Items")
	if itemsScroll then
		for _, tierFrame in ipairs(itemsScroll:GetChildren()) do
			local mainFrame = tierFrame:FindFirstChild("MainFrame")
			if mainFrame and mainFrame:IsA("GuiObject") then
				local pipeButtons = {}
				for _, child in ipairs(mainFrame:GetChildren()) do
					if isSortableItemObject(child) and PipeItemSet[child.Name] then
						table.insert(pipeButtons, child)
					end
				end
				if #pipeButtons > 0 then
					sortButtonList(pipeButtons)
					sortedAny = true
				end
			end
		end
	end

	-- 向下相容舊版結構（若存在獨立 Pipes / Pipe Frame）
	for _, descendant in ipairs(root:GetDescendants()) do
		if descendant:IsA("Frame") and isPipeCategory(descendant) then
			local mainFrame = descendant:FindFirstChild("MainFrame") or descendant:FindFirstChild("MainFrame", true)
			if mainFrame and mainFrame:IsA("GuiObject") then
				local buttons = {}
				for _, child in ipairs(mainFrame:GetChildren()) do
					if isSortableItemObject(child) then
						table.insert(buttons, child)
					end
				end
				if #buttons > 0 then
					sortButtonList(buttons)
					sortedAny = true
				end
			end
		end
	end

	return sortedAny
end

local function scheduleSort()
	if not State.Running or State.SortQueued then
		return
	end
	State.SortQueued = true
	task.delay(CONFIG.SortDebounce, function()
		State.SortQueued = false
		if State.Running and isInventoryOpen() then
			pcall(sortPipeFrames)
		end
	end)
end

local function addConn(conn)
	table.insert(State.Connections, conn)
	return conn
end

local function bindInventory()
	-- 清理之前的連線
	for _, conn in ipairs(State.Connections) do
		if typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	table.clear(State.Connections)

	local inventory = getInventoryGui()
	if not inventory then
		return
	end

	local frame = inventory:FindFirstChild("Frame")
	if frame then
		addConn(frame:GetPropertyChangedSignal("Visible"):Connect(scheduleSort))

		-- 監聽分類按鈕點擊（v1.1：Inventory.Frame.Catagories.ButtonsFrame.Pipes）
		local categories = frame:FindFirstChild("Catagories") or frame:FindFirstChild("Categories")
		local buttonsFrame = categories and categories:FindFirstChild("ButtonsFrame")
		if buttonsFrame then
			for _, btn in ipairs(buttonsFrame:GetChildren()) do
				if btn:IsA("GuiButton") then
					addConn(btn.MouseButton1Click:Connect(scheduleSort))
				end
			end
		end
	end

	local openVal = inventory:FindFirstChild("Open")
	if openVal and openVal:IsA("BoolValue") then
		addConn(openVal:GetPropertyChangedSignal("Value"):Connect(scheduleSort))
	end

	addConn(inventory:GetPropertyChangedSignal("Enabled"):Connect(scheduleSort))
	addConn(inventory.DescendantAdded:Connect(scheduleSort))

	-- 監聽 Container 及其 Items 分頁切換（Visible 變化）
	local container = getInventoryContainer()
	if container then
		local itemsScroll = container:FindFirstChild("Items")
		if itemsScroll then
			for _, tierFrame in ipairs(itemsScroll:GetChildren()) do
				if tierFrame:IsA("GuiObject") then
					addConn(tierFrame:GetPropertyChangedSignal("Visible"):Connect(scheduleSort))
				end
			end
			addConn(itemsScroll.ChildAdded:Connect(function(child)
				if child:IsA("GuiObject") then
					addConn(child:GetPropertyChangedSignal("Visible"):Connect(scheduleSort))
				end
				scheduleSort()
			end))
		end

		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("GuiObject") then
				addConn(child:GetPropertyChangedSignal("Visible"):Connect(scheduleSort))
			end
		end
		addConn(container.ChildAdded:Connect(function(child)
			if child:IsA("GuiObject") then
				addConn(child:GetPropertyChangedSignal("Visible"):Connect(scheduleSort))
			end
			scheduleSort()
		end))
	end

	-- 立即嘗試排序一次（即使背包未開啟也先排好 LayoutOrder）
	pcall(sortPipeFrames)
	if isInventoryOpen() then
		scheduleSort()
	end
end

State.Cleanup = function()
	State.Running = false
	for _, conn in ipairs(State.Connections) do
		if typeof(conn) == "RBXScriptConnection" then
			conn:Disconnect()
		end
	end
	table.clear(State.Connections)
end

local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
if playerGui then
	addConn(playerGui.ChildAdded:Connect(function(child)
		if child.Name == "Inventory" then
			task.wait(0.2)
			bindInventory()
		end
	end))
end

bindInventory()
