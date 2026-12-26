-- Industrialist 電線距離顯示：游標顯示距離、上限與超距提示
if game.GameId ~= 3448264866 then return end
if not game:IsLoaded() then game.Loaded:Wait() end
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
local KEY = "__IndustrialistWireHint"
if type(env[KEY]) == "table" and type(env[KEY].Cleanup) == "function" then pcall(env[KEY].Cleanup) end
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


local impl = buildWireHintModule()
local state = {}
function state.Cleanup()
	impl.Stop()
	if env[KEY] == state then env[KEY] = nil end
end
env[KEY] = state
local ok, err = pcall(impl.Start)
if not ok then
	pcall(state.Cleanup)
	error(err)
end