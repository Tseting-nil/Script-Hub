-- Industrialist 防掛機腳本 (Anti-AFK)
-- 功能：
--   1. 監聽 LocalPlayer.Idled，自動透過 VirtualUser 觸發輕量保活，防止 20 分鐘閒置踢出
--   2. 若執行器支援 getconnections，額外停用遊戲內建掛載於 LocalPlayer.Idled 的閒置偵測連線
--   3. 內建低頻保活心跳（預設每 600 秒檢查一次，不移動角色、不干擾畫面與操作）
--   4. 支援防重入與 getgenv().__IndustrialistAntiAFK.Cleanup() 一鍵停用

local Players = game:GetService("Players")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer

local STATE_KEY = "__IndustrialistAntiAFK"
local env = (type(getgenv) == "function" and getgenv()) or _G

-- 清理先前殘留實例
if env[STATE_KEY] and type(env[STATE_KEY].Cleanup) == "function" then
	pcall(env[STATE_KEY].Cleanup)
end

local CONFIG = {
	EnableHeartbeat = true,
	HeartbeatInterval = 600, -- 保活間隔（秒）
	DisableExistingIdledConns = true,
	VerboseLog = true,
}

local State = {
	Running = true,
	TriggerCount = 0,
	LastTriggerTime = 0,
	Connections = {},
	DisabledConns = {},
	HeartbeatThread = nil,
}
env[STATE_KEY] = State

local function log(msg: string)
	if CONFIG.VerboseLog then
		print("[Anti-AFK] " .. msg)
	end
end

local function performAntiIdle(reason: string)
	if not State.Running then
		return
	end
	local ok = pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new(0, 0))
	end)
	if ok then
		State.TriggerCount = State.TriggerCount + 1
		State.LastTriggerTime = os.time()
		log(string.format("已觸發防掛機保活（來源：%s，累計 %d 次）", reason, State.TriggerCount))
	end
end

-- 停用既有的 Idled 連線（若執行器支援 getconnections）
local function disableExistingIdledConnections()
	if not CONFIG.DisableExistingIdledConns or type(getconnections) ~= "function" then
		return 0
	end
	local count = 0
	local ok, conns = pcall(getconnections, LocalPlayer.Idled)
	if ok and type(conns) == "table" then
		for _, conn in ipairs(conns) do
			local disabled = pcall(function()
				if type(conn.Disable) == "function" then
					conn:Disable()
					table.insert(State.DisabledConns, conn)
					count = count + 1
				end
			end)
			if not disabled then
				-- 忽略無法停用的系統內部連線
			end
		end
	end
	return count
end

State.Cleanup = function()
	State.Running = false
	for _, conn in ipairs(State.Connections) do
		if typeof(conn) == "RBXScriptConnection" then
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
	table.clear(State.Connections)

	for _, conn in ipairs(State.DisabledConns) do
		pcall(function()
			if type(conn.Enable) == "function" then
				conn:Enable()
			end
		end)
	end
	table.clear(State.DisabledConns)

	if State.HeartbeatThread then
		pcall(task.cancel, State.HeartbeatThread)
		State.HeartbeatThread = nil
	end
	log("已停用並還原連線")
end

-- 1. 先停用原本掛載的 Idled 偵測連線（避免與新連線混淆）
local disabledCount = disableExistingIdledConnections()

-- 2. 掛載自己的 Idled 事件保活
if LocalPlayer then
	local idledConn = LocalPlayer.Idled:Connect(function()
		performAntiIdle("Idled事件")
	end)
	table.insert(State.Connections, idledConn)
end

-- 3. 啟動低頻保活心跳
if CONFIG.EnableHeartbeat then
	State.HeartbeatThread = task.spawn(function()
		while State.Running do
			task.wait(CONFIG.HeartbeatInterval)
			if not State.Running then
				break
			end
			performAntiIdle("定時心跳")
		end
	end)
end

log(string.format(
	"已啟用（Idled監聽=true，已停用原有Idled連線=%d，定時心跳=%ds，呼叫 getgenv().%s.Cleanup() 可關閉）",
	disabledCount,
	CONFIG.EnableHeartbeat and CONFIG.HeartbeatInterval or 0,
	STATE_KEY
))
