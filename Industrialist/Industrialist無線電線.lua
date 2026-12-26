-- Industrialist 無線電線距離限制修改 (v1.1 適配版)
-- 依照遊戲版本 1.1 反編譯結構：
--   Wire 工具（PlayerGui.HUD.Tools.ToolHandler.Inventory.Wire.Wire）
--   已全面改用共用模組 ReplicatedStorage.Modules.WireUtils：
--     - WireUtils.GetWireRange(node)   -> 計算電線最大距離（屬性 WireRange 或預設 40 / 60）
--     - WireUtils:IsOutOfRange(a, b, r) -> 判斷兩節點距離是否超過 r
--     - WireUtils:CheckPair(other)     -> 內部呼叫 IsOutOfRange 與 GetWireRange
--
-- 核心機制：
--   1. 直接覆寫共用模組 WireUtils.GetWireRange 與 WireUtils.IsOutOfRange，
--      零 getsenv 依賴、零硬編碼 upvalue 索引，視覺預覽線與 CheckPair 同步生效。
--   2. 若執行器支援 hookmetamethod，額外掛載 __namecall 攔截 GetAttribute("WireRange")
--      作為雙重保障，並支援 Cleanup() 完整還原。

local INDUSTRIALIST_GAME_ID = 3448264866
if game.GameId ~= INDUSTRIALIST_GAME_ID then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STATE_KEY = "__IndustrialistWireUnlimitedState"

local env = (type(getgenv) == "function" and getgenv()) or _G
local State = env[STATE_KEY]
if not State then
	State = {
		Enabled = false,
		WireUtils = nil,
		OriginalGetWireRange = nil,
		OriginalIsOutOfRange = nil,
		NamecallHooked = false,
		OldNamecall = nil,
	}
	env[STATE_KEY] = State
end

local CONFIG = {
	TargetRange = math.huge,
	AttributeName = "WireRange",
}

local function isWireConnector(instanceObject)
	local plots = workspace:FindFirstChild("Plots")
	if not plots or typeof(instanceObject) ~= "Instance" then
		return false
	end

	local ok, result = pcall(function()
		return instanceObject:IsDescendantOf(plots) and instanceObject:IsA("BasePart")
	end)
	return ok and result
end

local function installModulePatch()
	local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
	local wireUtilsModule = modulesFolder and modulesFolder:FindFirstChild("WireUtils")
	if not wireUtilsModule or not wireUtilsModule:IsA("ModuleScript") then
		return false, "找不到 ReplicatedStorage.Modules.WireUtils"
	end

	local ok, wireUtils = pcall(require, wireUtilsModule)
	if not ok or type(wireUtils) ~= "table" then
		return false, "無法 require WireUtils：" .. tostring(wireUtils)
	end

	-- 僅首次保存原始函式，確保重複執行不遺失原版實作
	if State.WireUtils ~= wireUtils then
		State.WireUtils = wireUtils
		State.OriginalGetWireRange = wireUtils.GetWireRange
		State.OriginalIsOutOfRange = wireUtils.IsOutOfRange
	end

	wireUtils.GetWireRange = function()
		return CONFIG.TargetRange
	end

	wireUtils.IsOutOfRange = function()
		return false
	end

	return true, nil
end

local function installNamecallHook()
	if State.NamecallHooked then
		return true
	end

	if type(hookmetamethod) ~= "function"
		or type(newcclosure) ~= "function"
		or type(getnamecallmethod) ~= "function"
	then
		return false
	end

	local ok = pcall(function()
		State.OldNamecall = hookmetamethod(
			game,
			"__namecall",
			newcclosure(function(self, ...)
				if State.Enabled and getnamecallmethod() == "GetAttribute" then
					local attrName = select(1, ...)
					if attrName == CONFIG.AttributeName and isWireConnector(self) then
						return CONFIG.TargetRange
					end
				end
				return State.OldNamecall(self, ...)
			end)
		)
	end)

	if ok then
		State.NamecallHooked = true
	end
	return ok
end

State.Cleanup = function()
	State.Enabled = false
	if type(State.WireUtils) == "table" then
		if type(State.OriginalGetWireRange) == "function" then
			State.WireUtils.GetWireRange = State.OriginalGetWireRange
		end
		if type(State.OriginalIsOutOfRange) == "function" then
			State.WireUtils.IsOutOfRange = State.OriginalIsOutOfRange
		end
	end
	print("[Wire Mod v1.1] 已還原 WireUtils 距離限制")
end

local function run()
	local moduleOk, errMsg = installModulePatch()
	if not moduleOk then
		warn("[Wire Mod v1.1] 啟動失敗：" .. tostring(errMsg))
		return
	end

	State.Enabled = true
	local hooked = installNamecallHook()

	print(string.format(
		"[Wire Mod v1.1] 已啟用：WireUtils=true，__namecall=%s（呼叫 getgenv().%s.Cleanup() 可還原）",
		tostring(hooked),
		STATE_KEY
	))
end

run()
