--[[
	Industrialist 產線規劃（獨立腳本）

	選一台機器（或一種產物）當基準，算出上下游每一種機器要幾台才會剛好配平，
	包含物料、水、蒸氣、油、燃料與電力，並畫成流程圖。

	- 配方直接讀取遊戲的 Shop 模組，遊戲更新配方時不需要改腳本。
	- 只讀取資料與繪製介面，不送任何遠程。
	- F6 或畫面左側「產線」按鈕開關。
	- 「科技」頁列出這條產線還要解鎖哪些科技、共需多少 RP，以及現在就能研究的項目。
	- F7 開關 HUD：滑鼠指向已放置的機器或管線，依真實連線顯示供需、是否配平與可加的機器。
	  HUD 會避開遊戲提示與其他面板，也可在設定固定到畫面角落。
	  指向研究站時顯示研究點衰減：效率、上限、恢復全速的方法與可解鎖的科技。
	  數值由配方與連線推算；電池與流量計的讀數是遊戲同步的實測值。
]]

local ENV = (type(getgenv) == "function" and getgenv()) or _G
if ENV.__IndustrialistPlanner and ENV.__IndustrialistPlanner.Unload then
	ENV.__IndustrialistPlanner.Unload()
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local LocalizationService = game:GetService("LocalizationService")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local LocalPlayer = Players.LocalPlayer

local CONFIG_FILE = "IndustrialistPlanner.json"
-- 介面字體：把 ttf 放進執行器的 workspace 資料夾，檔名填在這裡；找不到檔案就用遊戲內建字體
local FONT_FILE = "XiaolaiSC-Regular.ttf"
local FONT_FAMILY_FILE = "IndustrialistPlannerFont.json"
local TOGGLE_KEY = Enum.KeyCode.F6
local HUD_KEY = Enum.KeyCode.F7
local POWER = "@power"

-- ═══════════════════════════════════════════════════════════════
--  1. 名稱：遊戲的機器翻譯有不少錯譯（Gear=裝備、Press=按下），在這裡更正
-- ═══════════════════════════════════════════════════════════════

local MACHINE_ZH = {
	LV_Pole = "低壓電線桿", MVPole = "中壓電線桿", MVPole2 = "中壓電線桿 2", HVPole = "高壓電線桿",
	SmallMVPole1 = "小型中壓電線桿 1", SmallMVPole2 = "小型中壓電線桿 2",
	SmallMVPole3 = "小型中壓電線桿 3", SmallMVPole4 = "小型中壓電線桿 4",
	AdvancedMVPole = "進階中壓電線桿", FestiveHVPole = "節慶高壓電線桿", ItemRateMeter = "物品流量計",
	CoalDrill = "煤礦鑽機", FancyCoalDrill = "豪華煤礦鑽機", AdvancedCoalDrill = "進階煤礦鑽機",
	CopperDrill = "銅礦鑽機", AdvancedCopperDrill = "進階銅礦鑽機", IronDrill = "鐵礦鑽機",
	IndustrialDrill = "工業鑽機", OilRig = "鑽油平台", AmericanOilRig = "美式鑽油平台",
	ElectricFurnace = "電爐", AdvancedElectricFurnace = "進階電爐", IndustrialElectricFurnace = "工業電爐",
	Alloyer = "合金爐", BlastFurnace = "高爐", BlastFurnaceMK2 = "高爐 MK2",
	Press = "壓板機", PressMK2 = "壓板機 MK2", Roller = "滾壓機", RollerMK2 = "滾壓機 MK2",
	IndustrialRoller = "工業滾壓機", GrinderMK2 = "研磨機 MK2", CraftAssembler = "組裝機",
	RawMill = "生料磨機", Firebox = "燃燒室", IndustrialFirebox = "工業燃燒室", GasBurner = "氣體燃燒器",
	GasCryogenicPlant = "氣體低溫分離廠", TurboExpander = "渦輪膨脹機", ChemicalReactor = "化學反應器",
	OxidationPlant = "氧化廠", AdvancedOxidationPlant = "進階氧化廠", AdvancedOilSeparator = "進階油品分離器",
	IndustrialOilSeparator = "工業油品分離器", AtmosphericDistillationPlant = "常壓蒸餾廠",
	IndustrialPlasticMolder = "工業塑膠成型機", PlasticMoldingMachine = "塑膠成型機",
	PlasticRefinery = "塑膠精煉廠", LogicAssembler = "邏輯組裝機", Scrubber = "空氣洗滌器",
	Polisher = "凝結水精處理機", SteamCondenser = "蒸汽冷凝器", CompactCoalPowerPlant = "小型燃煤電廠",
	ElectricWaterHeater = "電熱水器", WaterPump2 = "水泵 2", SteamTurbine = "蒸汽渦輪機",
	SmallTurbine = "小型渦輪機", LargeTurbine = "大型渦輪機", SolarPanel = "太陽能板",
	SolarPanel2 = "太陽能板 2", SolarPanel3 = "太陽能板 3", ["4PanelSolar"] = "四面太陽能板",
	SolarFarm1 = "太陽能農場", WindTurbine1 = "風力發電機 1", WindTurbine2 = "風力發電機 2",
	WindTurbine3 = "風力發電機 3", WindTurbine4 = "風力發電機 4", Tree = "樹木農場的樹",
}

local ITEM_ZH = {
	[POWER] = "電力",
	Gear = "齒輪", MEG = "乙二醇 MEG", PTA = "對苯二甲酸 PTA", NGL = "天然氣凝液 NGL", LNG = "液化天然氣 LNG",
	Ethylene = "乙烯", Paraxylene = "對二甲苯", Rawmix = "水泥生料", Aggregate = "骨料",
	Condensate = "冷凝水", Yellowcake = "黃餅", Naphtha = "石腦油", Residue = "殘渣",
	["Raw Gas"] = "原料氣", ["Tail Gas"] = "尾氣", ["Water-Free Gas"] = "無水氣體",
	["Phosphorus Oxychloride"] = "三氯氧磷", ["Hardened Plastic Casing"] = "硬化塑膠外殼",
	["Iron Drill Head"] = "鐵鑽頭", ["Treated Raw Iron"] = "處理過的原鐵", ["Treated Raw Copper"] = "處理過的原銅",
	["Treated Rock"] = "處理過的岩石", ["Dirty Lithium Sulfate"] = "粗硫酸鋰", ["Spent Fuel"] = "用過燃料",
	["8 Karat Gold"] = "8K 金", ["10 Karat Gold"] = "10K 金", ["12 Karat Gold"] = "12K 金",
	["18 Karat Gold"] = "18K 金", ["24 Karat Gold"] = "24K 金", Steam = "蒸氣",
	["High Pressure Steam"] = "高壓蒸氣", ["Low Pressure Steam"] = "低壓蒸氣",
	["Shallow Earth Fragment"] = "淺層地球碎片", ["Medium Earth Fragment"] = "中層地球碎片",
	["Deep Earth Fragment"] = "深層地球碎片", ["Reprocessed Uranium"] = "再處理鈾",
	["Coke Fuel"] = "焦炭", ["Copper Mix"] = "銅混料", ["Molten Purple Gold"] = "熔融紫金",
	["Gold Wire"] = "金線", ["Plastic Pellets"] = "塑膠粒", ["Plastic Bottle"] = "塑膠瓶",
}

-- 遊戲把加熱前後的水都叫 Water；拆成獨立流體後，鍋爐才會帶出燃燒室與燃料的需求
local HEATERS = {
	Firebox = true, IndustrialFirebox = true, GasBurner = true,
	GeothermalWell = true, ElectricWaterHeater = true, LiquidBoiler = true,
}
local HEATABLE = { ["Water"] = true, ["Filtered Water"] = true, ["Distilled Water"] = true, ["Contaminated Water"] = true }
-- 這些機器的第一個原料是熱源側
local HOT_CONSUMERS = { Boiler = true, HeatExchanger = true, VerticalHeatExchanger = true }

-- 遊戲客戶端沒有這些機器的產量（只在伺服器計算），由使用者填入實測值。
-- 蒸氣與回水量取自機器說明；1 L 水 = 30 L 蒸氣且渦輪不損失水。
-- range 是 Wiki 記載的每台發電範圍（MF/s），隨風速、日照變動
local MEASURED = {
	{ machine = "SteamTurbine", inputs = { { "Steam", 3 } }, outputs = { { "Water", 0.1 } }, always = true },
	{ machine = "SmallTurbine", inputs = { { "Steam", 18 } }, outputs = { { "Water", 0.6 } }, always = true },
	{ machine = "LargeTurbine", inputs = { { "Steam", 90 } }, outputs = { { "Water", 3 } }, always = true },
	{ machine = "SolarPanel", range = { 120, 240 } }, { machine = "SolarPanel2", range = { 0, 5000 } },
	{ machine = "SolarPanel3", range = { 0, 29700 } },
	{ machine = "4PanelSolar" }, { machine = "SolarFarm1", range = { 0, 664100 } },
	{ machine = "WindTurbine1", range = { 700, 4970 } }, { machine = "WindTurbine2", range = { 2350, 16240 } },
	{ machine = "WindTurbine3", range = { 10370, 68720 } }, { machine = "WindTurbine4", range = { 31560, 208560 } },
	{ machine = "Tree", item = "Oak Log" },
}

local WEATHER_POWER = {}
for _, spec in ipairs(MEASURED) do
	WEATHER_POWER[spec.machine] = spec.range
end

-- 低階電池與電線桿每個接點每秒最多送出的電量（Wiki）
local WIRE_LIMIT = {
	RustyBattery = 7500, MVBattery = 37500, DoubleMVBattery = 150000,
	LV_Pole = 2400, MVPole = 30000,
	SmallMVPole1 = 24000, SmallMVPole2 = 24000, SmallMVPole3 = 24000, SmallMVPole4 = 24000,
}

-- 研究站的耗電不在接口說明裡（Wiki，每台 MF/s）
local STATION_USE = { ResearchStation1 = 2100, ResearchStation2 = 17000 }

-- 配方書顯示的售價是 Items.Price 的 2.9 倍；實際賣出的倍率會隨污染降低
local PRICE_FACTOR = 2.9

-- ═══════════════════════════════════════════════════════════════
--  2. 工具函式
-- ═══════════════════════════════════════════════════════════════

local U = {}

local function trimZeros(text)
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text
end

function U.num(n)
	local a = math.abs(n)
	if a < 1e-9 then
		return "0"
	elseif a >= 1e9 then
		return trimZeros(string.format("%.2f", n / 1e9)) .. "B"
	elseif a >= 1e6 then
		return trimZeros(string.format("%.2f", n / 1e6)) .. "M"
	elseif a >= 1e4 then
		return trimZeros(string.format("%.1f", n / 1e3)) .. "k"
	elseif a >= 100 then
		return trimZeros(string.format("%.1f", n))
	elseif a >= 1 then
		return trimZeros(string.format("%.2f", n))
	elseif a >= 0.01 then
		return trimZeros(string.format("%.3f", n))
	end
	return trimZeros(string.format("%.6f", n))
end

local POWER_UNITS = { { 1e12, "TMF/s" }, { 1e9, "GMF/s" }, { 1e6, "MMF/s" }, { 1e3, "kMF/s" } }

-- 研究點要看得出差幾點，百萬以下完整列出
function U.comma(n)
	if n >= 1e6 then
		return U.num(n)
	end
	local text = string.format("%d", math.floor(n + 0.5))
	return (string.gsub(string.reverse(string.gsub(string.reverse(text), "(%d%d%d)", "%1,")), "^,", ""))
end

function U.power(n)
	for _, unit in ipairs(POWER_UNITS) do
		if math.abs(n) >= unit[1] then
			return trimZeros(string.format("%.2f", n / unit[1])) .. " " .. unit[2]
		end
	end
	return trimZeros(string.format("%.1f", n)) .. " MF/s"
end

local POWER_PREFIX = { [""] = 1, k = 1e3, M = 1e6, G = 1e9, T = 1e12 }

-- "500kMF/s"、"1 MMF/s"、"~-1.41MMF/s"；"Maxwell"、"Depends on…" 之類回傳 nil
function U.parsePower(text)
	if type(text) == "number" then
		return text
	end
	local clean = string.gsub(tostring(text), "[~%s]", "")
	local value, prefix = string.match(clean, "^(%-?[%d%.]+)(%a?)MF")
	local scale = prefix and POWER_PREFIX[prefix]
	return value and scale and tonumber(value) and tonumber(value) * scale or nil
end

function U.ceilCount(x)
	return math.max(1, math.ceil(x - 1e-6))
end

function U.sortedKeys(map)
	local keys = {}
	for key in pairs(map) do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

local function utf8Chars(text)
	local chars = {}
	for ch in string.gmatch(text, "[\1-\127\194-\244][\128-\191]*") do
		table.insert(chars, ch)
	end
	return chars
end

-- 以字級的倍數估計文字寬度：中文約一個字級，英數約六成
function U.textWidth(text)
	local width = 0
	for _, ch in ipairs(utf8Chars(text)) do
		width = width + (#ch >= 3 and 1 or 0.6)
	end
	return width
end

-- 依序出現即算符合，「電爐」可以找到「電動爐」；分數越小越相關，nil 表示不符合
function U.match(query, text)
	query, text = string.lower(query), string.lower(text)
	local at = string.find(text, query, 1, true)
	if at then
		return (at == 1 and 0 or 10) + #text * 0.01
	end
	-- 只對中文做跳字比對；英文跳字會配到大量不相干的名稱
	local chars = utf8Chars(query)
	if #chars < 2 or not string.find(query, "[\128-\255]") then
		return nil
	end
	local pos, first = 1, nil
	for _, ch in ipairs(chars) do
		local found, stop = string.find(text, ch, pos, true)
		if not found then
			return nil
		end
		first = first or found
		pos = stop + 1
	end
	local spread = (pos - first) - #query
	if spread > 12 then
		return nil
	end
	return 30 + spread + #text * 0.01
end

-- 以連分數找出最接近的分數，用來判斷台數比例能不能整數配平
function U.rational(x, maxDen)
	local h0, h1, k0, k1 = 0, 1, 1, 0
	local v = x
	for _ = 1, 24 do
		local a = math.floor(v + 1e-9)
		local h2, k2 = a * h1 + h0, a * k1 + k0
		if k2 > maxDen then
			return nil
		end
		h0, h1, k0, k1 = h1, h2, k1, k2
		if math.abs(x - h1 / k1) < 1e-7 * math.max(1, x) then
			return h1, k1
		end
		v = 1 / (v - a)
	end
	return nil
end

function U.gcd(a, b)
	while b ~= 0 do
		a, b = b, a % b
	end
	return a
end

-- ═══════════════════════════════════════════════════════════════
--  3. 核心：配方整理、預設供應來源、求解、流程圖排版
-- ═══════════════════════════════════════════════════════════════

local Core = {}

local function hotName(name)
	return "Hot " .. name
end

local function addRate(list, map, item, rate)
	if map[item] then
		map[item] = map[item] + rate
		for _, entry in ipairs(list) do
			if entry[1] == item then
				entry[2] = map[item]
			end
		end
		return
	end
	map[item] = rate
	table.insert(list, { item, rate })
end

local function curveAt(curve, temperature)
	return curve[math.floor(math.max(100, math.min(400, temperature)) + 0.5)]
end

--[[
	raw = {
		items    = { [名稱] = { name, gameZh, liquid, price, icon } },
		machines = { { name, gameZh, category, price, tier, locked, disabled, recipes = {
			{ time, power, inputs = {{名稱,量}}, outputs = {{名稱,量}},
			  curve = { time = {[溫度]=秒}, steam = {[溫度]=量}, inputs = {[i]={[溫度]=量}}, outputs = 同左 } }
		} } },
	}
]]
function Core.compile(raw, settings)
	local db = { items = {}, machines = {}, recipes = {}, byId = {}, sources = {}, uses = {} }
	for name, item in pairs(raw.items) do
		item.zh = ITEM_ZH[name] or item.gameZh
		item.research = item.research or 1
		db.items[name] = item
	end
	db.items[POWER] = { name = POWER, zh = ITEM_ZH[POWER], liquid = false, price = 0, research = 0, power = true }

	local function ensureItem(name)
		if not db.items[name] then
			local cold = string.match(name, "^Hot (.+)$")
			local base = cold and raw.items[cold]
			db.items[name] = {
				name = name,
				zh = base and ("熱" .. base.zh) or name,
				liquid = base ~= nil and base.liquid or false,
				price = 0,
				research = base and base.research or 1,
				icon = base and base.icon,
			}
		end
	end

	local function addRecipe(recipe)
		table.insert(db.recipes, recipe)
		db.byId[recipe.id] = recipe
		for _, entry in ipairs(recipe.inputs) do
			ensureItem(entry[1])
			db.uses[entry[1]] = db.uses[entry[1]] or {}
			table.insert(db.uses[entry[1]], recipe)
		end
		for _, entry in ipairs(recipe.outputs) do
			ensureItem(entry[1])
			db.sources[entry[1]] = db.sources[entry[1]] or {}
			table.insert(db.sources[entry[1]], recipe)
		end
		if recipe.power > 0 then
			recipe.inp[POWER] = recipe.power
		elseif recipe.power < 0 then
			recipe.out[POWER] = -recipe.power
			db.sources[POWER] = db.sources[POWER] or {}
			table.insert(db.sources[POWER], recipe)
		end
	end

	local machines = {}
	for _, machine in ipairs(raw.machines) do
		table.insert(machines, machine)
	end
	table.sort(machines, function(a, b)
		return a.name < b.name
	end)

	for _, machine in ipairs(machines) do
		machine.zh = MACHINE_ZH[machine.name] or machine.gameZh
		db.machines[machine.name] = machine
		for index, tpl in ipairs(machine.disabled and {} or machine.recipes) do
			local recipe = {
				id = machine.name .. "#" .. index,
				machine = machine,
				inputs = {}, outputs = {}, inp = {}, out = {}, notes = {},
			}
			local time = tonumber(tpl.time)
			if tpl.curve then
				time = curveAt(tpl.curve.time, settings.steamTemp)
				table.insert(recipe.notes, "以蒸氣 " .. settings.steamTemp .. "°C 計算")
			elseif not time then
				time = 1
				recipe.ratioOnly = true
				table.insert(recipe.notes, "遊戲只提供比例（" .. tostring(tpl.time) .. "），台數僅供參考")
			elseif time <= 0 then
				time = 1
				recipe.ratioOnly = true
				table.insert(recipe.notes, "遊戲沒有標示生產時間，台數僅供參考")
			elseif machine.name == "IngotMolder" then
				-- 遊戲 Shop 僅標示 4 秒，實測含等待輸入與輸出後等待完整週期為 8 秒（運作 3 秒 + 等待 5 秒）
				local rawTime = time
				time = time + 4
				table.insert(recipe.notes, "含等待輸入與輸出後等待，實測週期 " .. U.num(time) .. " 秒/次（遊戲配方僅標示 " .. U.num(rawTime) .. " 秒）")
			end
			recipe.time = time

			local hotUsed = false
			for i, entry in ipairs(tpl.inputs) do
				local name, amount = entry[1], entry[2]
				if tpl.curve then
					if name == "Steam" and tpl.curve.steam then
						amount = curveAt(tpl.curve.steam, settings.steamTemp)
					elseif tpl.curve.inputs and tpl.curve.inputs[i] then
						amount = curveAt(tpl.curve.inputs[i], settings.steamTemp)
					end
				end
				if HOT_CONSUMERS[machine.name] and not hotUsed then
					name, hotUsed = hotName(name), true
				end
				if tonumber(amount) then
					addRate(recipe.inputs, recipe.inp, name, amount / time)
				end
			end
			for i, entry in ipairs(tpl.outputs) do
				local name, amount = entry[1], entry[2]
				if tpl.curve and tpl.curve.outputs and tpl.curve.outputs[i] then
					amount = curveAt(tpl.curve.outputs[i], settings.steamTemp)
				end
				if HEATERS[machine.name] and HEATABLE[name] then
					name = hotName(name)
				end
				if tonumber(amount) then
					addRate(recipe.outputs, recipe.out, name, amount / time)
				else
					table.insert(recipe.notes, "會產生數量不明的「" .. (raw.items[name] and raw.items[name].zh or name) .. "」")
				end
			end

			local power = U.parsePower(tpl.power)
			if machine.name == "GasCryogenicPlant" then
				power = 700000
				table.insert(recipe.notes, "耗電以內建冷卻器 700 kMF/s 計")
			elseif not power then
				power = 0
				table.insert(recipe.notes, "耗電量未知，未計入")
			end
			recipe.power = power
			if machine.name == "IndustrialFirebox" then
				table.insert(recipe.notes, "需另外供應固體燃料，遊戲沒有標示用量")
			elseif HEATERS[machine.name] then
				table.insert(recipe.notes, "只計算水量，實際蒸氣量會隨水溫變化")
			end

			-- 同物品同數量進出（LiquidBoiler 加熱原油）對物料平衡沒有意義
			local only = #recipe.inputs == 1 and #recipe.outputs == 1 and recipe.inputs[1][1] == recipe.outputs[1][1]
			if not (only and recipe.inputs[1][2] == recipe.outputs[1][2]) then
				addRecipe(recipe)
			end
		end
	end

	for _, spec in ipairs(MEASURED) do
		local machine = db.machines[spec.machine]
		local value = tonumber(settings.measured[spec.machine]) or 0
		if machine and not machine.disabled and (spec.always or value > 0) then
			local recipe = {
				id = spec.machine .. "#M",
				machine = machine,
				time = 1, power = 0,
				inputs = {}, outputs = {}, inp = {}, out = {}, notes = {},
			}
			for _, entry in ipairs(spec.inputs or {}) do
				addRate(recipe.inputs, recipe.inp, entry[1], entry[2])
			end
			for _, entry in ipairs(spec.outputs or {}) do
				addRate(recipe.outputs, recipe.out, entry[1], entry[2])
			end
			if spec.item then
				addRate(recipe.outputs, recipe.out, spec.item, value)
			else
				recipe.power = -value
			end
			table.insert(recipe.notes, value > 0 and "使用你在「設定」填的實測值" or "發電量未知，請到「設定」填實測值")
			addRecipe(recipe)
		end
	end

	Core.rank(db, settings)
	return db
end

local EXTERNAL_COST = 2e5
-- 所有鑽機與泵都要電、發電機又要煤和水，必須先給電力一個偏高的起始成本才能開始收斂
local POWER_SEED_COST = 100
local LOCKED_FACTOR = 200

--[[
	替每種物品選預設供應來源：每秒 1 單位所需的總建置成本最低者（含上游與發電）。
	setup 是整條上游每種機器至少蓋一台的成本；少了它，用量極小的原料會選到
	單價低但要蓋一整座大型工廠的路線。電力不計 setup，否則煤電互相依賴會無法收斂。
]]
function Core.rank(db, settings)
	local cost, best, setup = {}, {}, {}

	local function unitCost(recipe, item)
		if recipe.inp[item] or recipe.ratioOnly then
			return math.huge
		end
		local price = recipe.machine.price + 10
		if settings.preferUnlocked and recipe.machine.locked then
			price = price * LOCKED_FACTOR
		end
		local total, fixed = price, price
		for name, rate in pairs(recipe.inp) do
			total = total + rate * (cost[name] or math.huge)
			if name ~= POWER then
				fixed = fixed + (setup[name] or 0)
			end
		end
		return total / recipe.out[item], fixed
	end

	local score = {}

	local function relax()
		for _ = 1, 200 do
			local changed = false
			for item, recipes in pairs(db.sources) do
				for _, recipe in ipairs(recipes) do
					local value, fixed = unitCost(recipe, item)
					if value + (fixed or 0) < (score[item] or math.huge) * (1 - 1e-6) then
						score[item], cost[item], setup[item] = value + fixed, value, fixed
						best[item] = recipe.id
						changed = true
					end
				end
			end
			if not changed then
				return
			end
		end
	end

	for item in pairs(db.items) do
		if not db.sources[item] then
			cost[item] = EXTERNAL_COST
		end
	end
	cost[POWER] = POWER_SEED_COST
	relax()
	-- 仍無成本的是只能靠自己循環產生的物品，給極高成本，讓下游配方有別的路就不選它
	for item in pairs(db.items) do
		if not cost[item] then
			cost[item] = EXTERNAL_COST * 1000
		end
	end
	relax()

	db.cost, db.best = cost, best
	for item, recipes in pairs(db.sources) do
		table.sort(recipes, function(a, b)
			local va, fa = unitCost(a, item)
			local vb, fb = unitCost(b, item)
			local ca, cb = va + (fa or 0), vb + (fb or 0)
			if ca ~= cb then
				return ca < cb
			end
			return a.id < b.id
		end)
	end
	for _, recipes in pairs(db.uses) do
		table.sort(recipes, function(a, b)
			local la, lb = a.machine.locked and 1 or 0, b.machine.locked and 1 or 0
			if la ~= lb then
				return la < lb
			end
			if a.machine.price ~= b.machine.price then
				return a.machine.price < b.machine.price
			end
			return a.id < b.id
		end)
	end
end

local function net(recipe, item)
	return (recipe.out[item] or 0) - (recipe.inp[item] or 0)
end

-- 高斯消去法；奇異時回傳 nil 與出問題的變數索引
local function gauss(matrix, rhs)
	local n = #rhs
	for row = 1, n do
		local scale = 0
		for col = 1, n do
			scale = math.max(scale, math.abs(matrix[row][col]))
		end
		if scale == 0 then
			return nil, row
		end
		for col = 1, n do
			matrix[row][col] = matrix[row][col] / scale
		end
		rhs[row] = rhs[row] / scale
	end
	for col = 1, n do
		local pivot = col
		for row = col + 1, n do
			if math.abs(matrix[row][col]) > math.abs(matrix[pivot][col]) then
				pivot = row
			end
		end
		if math.abs(matrix[pivot][col]) < 1e-11 then
			return nil, col
		end
		matrix[col], matrix[pivot] = matrix[pivot], matrix[col]
		rhs[col], rhs[pivot] = rhs[pivot], rhs[col]
		for row = col + 1, n do
			local factor = matrix[row][col] / matrix[col][col]
			if factor ~= 0 then
				for k = col, n do
					matrix[row][k] = matrix[row][k] - factor * matrix[col][k]
				end
				rhs[row] = rhs[row] - factor * rhs[col]
			end
		end
	end
	local x = {}
	for row = n, 1, -1 do
		local sum = rhs[row]
		for col = row + 1, n do
			sum = sum - matrix[row][col] * x[col]
		end
		x[row] = sum / matrix[row][row]
	end
	return x
end

function Core.producerOf(db, plan, item)
	local choice = plan.prod[item]
	if choice == "ext" then
		return nil
	end
	return db.byId[choice or db.best[item] or ""]
end

--[[
	plan = {
		base = { kind = "machine", recipe = id, count = 台數 } 或 { kind = "item", item = 名稱, rate = 每秒 },
		prod = { [物品] = 配方 id 或 "ext" },   -- 指定供應來源
		cons = { [物品] = 配方 id },            -- 剩餘產物往下送到哪個配方
	}

	每個啟用的配方是一個未知數（台數），各由一種物品的「供需相等」決定；
	先解方程，再依缺口／剩餘／負台數調整啟用的配方，直到沒有變化。
]]
function Core.solve(db, plan)
	local base = plan.base
	local baseRecipe = base.kind == "machine" and db.byId[base.recipe] or nil
	local fixed = {}
	if baseRecipe then
		for item, rate in pairs(baseRecipe.out) do
			fixed[item] = (fixed[item] or 0) + rate * base.count
		end
		for item, rate in pairs(baseRecipe.inp) do
			fixed[item] = (fixed[item] or 0) - rate * base.count
		end
	else
		fixed[base.item] = -base.rate
	end

	local vars, varOf, driverOf = {}, {}, {}
	local drops, switches, banned, warnings = {}, {}, {}, {}
	local x, balance = {}, {}

	local function detach(index)
		local var = table.remove(vars, index)
		varOf[var.recipe.id] = nil
		driverOf[var.driver] = nil
		return var
	end

	local function ban(var, reason)
		banned[var.recipe.id .. "|" .. var.driver] = true
		warnings[db.items[var.driver].zh] = reason
	end

	local function attach(recipe, item)
		if driverOf[item] or banned[recipe.id .. "|" .. item] then
			return false
		end
		local var = varOf[recipe.id]
		if not var then
			var = { recipe = recipe, driver = item }
			table.insert(vars, var)
			varOf[recipe.id], driverOf[item] = var, var
			return true
		end
		-- 同一配方被兩種物品需要：改由缺口較大的那種決定台數，另一種變成副產剩餘
		switches[recipe.id] = (switches[recipe.id] or 0) + 1
		if switches[recipe.id] > 8 then
			return false
		end
		driverOf[var.driver] = nil
		var.driver, driverOf[item] = item, var
		return true
	end

	local settled = false
	for _ = 1, 400 do
		local matrix, rhs = {}, {}
		for row, var in ipairs(vars) do
			matrix[row] = {}
			for col, other in ipairs(vars) do
				matrix[row][col] = net(other.recipe, var.driver)
			end
			rhs[row] = -(fixed[var.driver] or 0)
		end
		local solution, bad = gauss(matrix, rhs)
		local changed = false
		if not solution then
			ban(detach(bad), "循環無法自給，改為外部供應")
			changed = true
		else
			x = solution
			local worst, worstValue = nil, -1e-9
			for index, value in ipairs(x) do
				if value < worstValue then
					worst, worstValue = index, value
				end
			end
			if worst then
				local var = detach(worst)
				drops[var.recipe.id] = (drops[var.recipe.id] or 0) + 1
				if drops[var.recipe.id] >= 3 then
					ban(var, "產出不足以支撐自身循環，改為外部供應")
				end
				changed = true
			end
		end
		if not changed then
			balance = {}
			local gross = {}
			for item, rate in pairs(fixed) do
				balance[item], gross[item] = rate, math.abs(rate)
			end
			for index, var in ipairs(vars) do
				for _, side in ipairs({ "inp", "out" }) do
					for item, rate in pairs(var.recipe[side]) do
						local flow = rate * x[index]
						balance[item] = (balance[item] or 0) + (side == "out" and flow or -flow)
						gross[item] = (gross[item] or 0) + flow
					end
				end
			end
			for _, item in ipairs(U.sortedKeys(balance)) do
				local eps = gross[item] * 1e-7 + 1e-10
				if math.abs(balance[item]) <= eps then
					balance[item] = 0
				elseif balance[item] < 0 then
					local recipe = Core.producerOf(db, plan, item)
					if recipe and attach(recipe, item) then
						changed = true
					end
				else
					local recipe = db.byId[plan.cons[item] or ""]
					if recipe and attach(recipe, item) then
						changed = true
					end
				end
			end
		end
		if not changed then
			settled = true
			break
		end
	end

	local result = { nodes = {}, external = {}, surplus = {}, warnings = {}, base = base, settled = settled }
	if baseRecipe then
		table.insert(result.nodes, { recipe = baseRecipe, count = base.count, isBase = true })
	end
	for index, var in ipairs(vars) do
		if (x[index] or 0) > 1e-9 then
			table.insert(result.nodes, { recipe = var.recipe, count = x[index], driver = var.driver })
		end
	end
	for item, value in pairs(balance) do
		if value < 0 then
			result.external[item] = -value
		elseif value > 0 then
			result.surplus[item] = value
		end
	end
	for _, name in ipairs(U.sortedKeys(warnings)) do
		table.insert(result.warnings, "「" .. name .. "」" .. warnings[name])
	end
	if not settled then
		table.insert(result.warnings, "計算沒有收斂，請更換其中一種供應來源")
	end

	result.powerUse, result.powerGen, result.cost = 0, 0, 0
	result.flow = {}
	for _, node in ipairs(result.nodes) do
		local power = node.recipe.power * node.count
		if power > 0 then
			result.powerUse = result.powerUse + power
		else
			result.powerGen = result.powerGen - power
		end
		node.whole = U.ceilCount(node.count)
		result.cost = result.cost + node.whole * node.recipe.machine.price
		for _, side in ipairs({ "inp", "out" }) do
			for item, rate in pairs(node.recipe[side]) do
				local flow = result.flow[item] or { made = 0, used = 0 }
				result.flow[item] = flow
				local field = side == "out" and "made" or "used"
				flow[field] = flow[field] + rate * node.count
			end
		end
	end
	return result
end

--[[
	找出讓所有生產機器都是整數台的倍率。發電機不列入：
	電力是連續量，為了讓發電機剛好滿載會把倍率放大到幾百倍，沒有意義。
]]
function Core.zeroWaste(db, plan)
	local prod = {}
	for item, choice in pairs(plan.prod) do
		prod[item] = choice
	end
	prod[POWER] = "ext"
	local result = Core.solve(db, { base = plan.base, prod = prod, cons = plan.cons })

	local unit
	if plan.base.kind == "machine" then
		unit = plan.base.count
	else
		for _, node in ipairs(result.nodes) do
			if node.driver == plan.base.item then
				unit = node.count
			end
		end
	end
	if not unit or unit <= 0 then
		return nil
	end

	local ratios, lcm, largest = {}, 1, 1
	for _, node in ipairs(result.nodes) do
		local ratio = node.count / unit
		table.insert(ratios, ratio)
		largest = math.max(largest, ratio)
		local _, den = U.rational(ratio, 5000)
		lcm = lcm and den and lcm / U.gcd(lcm, den) * den or nil
		if lcm and lcm > 1e6 then
			lcm = nil
		end
	end

	local function utilization(scale)
		local used, built = 0, 0
		for _, ratio in ipairs(ratios) do
			used = used + ratio * scale
			built = built + U.ceilCount(ratio * scale)
		end
		return used / built
	end

	local out = { unit = unit }
	if lcm and lcm * largest <= 2000 then
		out.exact = lcm
	end
	local bestScale, bestUse = 1, utilization(1)
	for scale = 2, 60 do
		local use = utilization(scale)
		if use > bestUse + 0.01 then
			bestScale, bestUse = scale, use
		end
	end
	out.near, out.nearUse = bestScale, bestUse
	return out
end

-- ── 流程圖排版 ─────────────────────────────────────────────────

local NODE_W, HEAD_H, ROW_H, NODE_GAP, DUMMY_H = 268, 46, 22, 26, 12
local LANE_W, GAP_PAD = 11, 34

local FLUID_COLORS = { { 86, 156, 214 }, { 78, 201, 176 }, { 120, 140, 230 }, { 98, 190, 222 }, { 150, 130, 220 } }
local SOLID_COLORS = { { 214, 140, 86 }, { 200, 170, 90 }, { 206, 110, 110 }, { 160, 180, 100 }, { 190, 130, 170 } }
local FIXED_COLORS = {
	[POWER] = { 255, 209, 71 }, ["Water"] = { 74, 144, 226 }, ["Hot Water"] = { 235, 110, 80 },
	["Steam"] = { 190, 200, 210 }, ["Coal"] = { 176, 176, 188 }, ["Crude Oil"] = { 168, 120, 70 },
}

function Core.itemColor(db, name)
	if FIXED_COLORS[name] then
		return FIXED_COLORS[name]
	end
	local hash = 0
	for i = 1, #name do
		hash = (hash * 31 + string.byte(name, i)) % 9973
	end
	local palette = db.items[name] and db.items[name].liquid and FLUID_COLORS or SOLID_COLORS
	return palette[hash % #palette + 1]
end

-- 把求解結果轉成節點與連線；同一物品有多個來源與去處時按比例分配
local function buildGraph(db, result, opts)
	local nodes, producers, consumers = {}, {}, {}

	local function addNode(node)
		node.index = #nodes + 1
		node.inputs = node.inputs or {}
		node.outputs = node.outputs or {}
		table.insert(nodes, node)
		for row, entry in ipairs(node.outputs) do
			producers[entry[1]] = producers[entry[1]] or {}
			table.insert(producers[entry[1]], { node = node, row = row, rate = entry[2] })
		end
		for row, entry in ipairs(node.inputs) do
			consumers[entry[1]] = consumers[entry[1]] or {}
			table.insert(consumers[entry[1]], { node = node, row = row, rate = entry[2] })
		end
		return node
	end

	local function scaled(entries, count)
		local out = {}
		for _, entry in ipairs(entries) do
			table.insert(out, { entry[1], entry[2] * count })
		end
		return out
	end

	for _, item in ipairs(U.sortedKeys(result.external)) do
		if item ~= POWER then
			addNode({ kind = "ext", item = item, outputs = { { item, result.external[item] } } })
		end
	end
	for _, entry in ipairs(result.nodes) do
		local recipe = entry.recipe
		local inputs, outputs = scaled(recipe.inputs, entry.count), scaled(recipe.outputs, entry.count)
		if recipe.power < 0 then
			table.insert(outputs, { POWER, -recipe.power * entry.count })
		elseif recipe.power > 0 and opts.powerLines then
			table.insert(inputs, { POWER, recipe.power * entry.count })
		end
		addNode({ kind = "machine", entry = entry, inputs = inputs, outputs = outputs })
	end

	local base = result.base
	if base.kind == "item" then
		if base.item ~= POWER then
			addNode({ kind = "target", item = base.item, inputs = { { base.item, base.rate } } })
		end
	end
	for _, item in ipairs(U.sortedKeys(result.surplus)) do
		if item ~= POWER then
			addNode({ kind = "sink", item = item, inputs = { { item, result.surplus[item] } } })
		end
	end

	if result.powerUse > 0 or result.powerGen > 0 then
		local supply = result.powerGen + (result.external[POWER] or 0)
		addNode({
			kind = "power", item = POWER,
			inputs = result.powerGen > 0 and { { POWER, result.powerGen } } or {},
			outputs = opts.powerLines and { { POWER, supply } } or {},
			external = result.external[POWER], surplus = result.surplus[POWER],
			use = result.powerUse, supply = supply,
		})
	end

	local edges = {}
	local function connect(item, from, to, flow)
		if from.node ~= to.node and flow > 1e-9 then
			table.insert(edges, { item = item, from = from, to = to, flow = flow })
		end
	end
	for _, item in ipairs(U.sortedKeys(producers)) do
		local function link(sources, targets)
			local total = 0
			for _, target in ipairs(targets) do
				total = total + target.rate
			end
			for _, source in ipairs(sources) do
				for _, target in ipairs(targets) do
					connect(item, source, target, source.rate * target.rate / total)
				end
			end
		end
		if item == POWER then
			-- 電力一律經過電網節點，避免每台發電機都連到每台機器
			local gens, users, busIn, busOut = {}, {}, {}, {}
			for _, source in ipairs(producers[item]) do
				table.insert(source.node.kind == "power" and busOut or gens, source)
			end
			for _, target in ipairs(consumers[item] or {}) do
				table.insert(target.node.kind == "power" and busIn or users, target)
			end
			link(gens, busIn)
			link(busOut, users)
		else
			link(producers[item], consumers[item] or {})
		end
	end
	return nodes, edges
end

local function markBackEdges(nodes, edges)
	local outgoing, incoming = {}, {}
	for _, node in ipairs(nodes) do
		outgoing[node], incoming[node] = {}, 0
	end
	for _, edge in ipairs(edges) do
		table.insert(outgoing[edge.from.node], edge)
		incoming[edge.to.node] = incoming[edge.to.node] + 1
	end
	local state = {}
	local function visit(node)
		state[node] = 1
		for _, edge in ipairs(outgoing[node]) do
			local target = edge.to.node
			if state[target] == 1 then
				edge.back = true
			elseif not state[target] then
				visit(target)
			end
		end
		state[node] = 2
	end
	for pass = 1, 2 do
		for _, node in ipairs(nodes) do
			if not state[node] and (pass == 2 or incoming[node] == 0) then
				visit(node)
			end
		end
	end
end

local function assignLayers(nodes, edges)
	local layer = {}
	for _, node in ipairs(nodes) do
		layer[node] = 1
	end
	local moved = true
	while moved do
		moved = false
		for _, edge in ipairs(edges) do
			if not edge.back and layer[edge.to.node] <= layer[edge.from.node] then
				layer[edge.to.node] = layer[edge.from.node] + 1
				moved = true
			end
		end
	end
	-- 沒有上游的節點往右靠到使用者旁邊，縮短連線
	local hasInput, nearest = {}, {}
	for _, edge in ipairs(edges) do
		if not edge.back then
			hasInput[edge.to.node] = true
			nearest[edge.from.node] = math.min(nearest[edge.from.node] or math.huge, layer[edge.to.node])
		end
	end
	for _, node in ipairs(nodes) do
		if not hasInput[node] and nearest[node] then
			layer[node] = nearest[node] - 1
		end
	end
	return layer
end

local function nodeHeight(node)
	local rows = math.max(#node.inputs, #node.outputs)
	if node.kind == "power" then
		rows = math.max(rows, 1)
	end
	return HEAD_H + rows * ROW_H + 8
end

-- 決定同一區塊內每層的上下順序與高度
local function arrange(layers, count)
	-- 重心法排序，減少交叉
	for _, layer in ipairs(layers) do
		for order, node in ipairs(layer) do
			node.order = order
		end
	end
	for sweep = 1, 12 do
		local first, last, step = 1, count, 1
		if sweep % 2 == 0 then
			first, last, step = count, 1, -1
		end
		for index = first, last, step do
			local layer = layers[index]
			for _, node in ipairs(layer) do
				local sum, n = 0, 0
				for _, other in ipairs(node.near) do
					if other.layer == index - step then
						sum, n = sum + other.order / #layers[other.layer], n + 1
					end
				end
				node.weight = n > 0 and sum / n or node.order / #layer
				node.tie = node.order
			end
			table.sort(layer, function(a, b)
				if a.weight ~= b.weight then
					return a.weight < b.weight
				end
				return a.tie < b.tie
			end)
			for order, node in ipairs(layer) do
				node.order = order
			end
		end
	end

	local function gapAfter(node)
		return node.dummy and 10 or NODE_GAP
	end
	for _, layer in ipairs(layers) do
		local y = 0
		for _, node in ipairs(layer) do
			node.y = y
			y = y + node.h + gapAfter(node)
		end
	end
	-- 往鄰居的平均高度靠攏，同時維持間距
	for sweep = 1, 16 do
		local first, last, step = 1, count, 1
		if sweep % 2 == 0 then
			first, last, step = count, 1, -1
		end
		for index = first, last, step do
			local layer = layers[index]
			local shift, n = 0, 0
			local floor = -math.huge
			for _, node in ipairs(layer) do
				local sum = 0
				for _, other in ipairs(node.near) do
					sum = sum + other.y + other.h / 2
				end
				local wish = #node.near > 0 and sum / #node.near - node.h / 2 or node.y
				node.y = math.max(wish, floor)
				floor = node.y + node.h + gapAfter(node)
				shift, n = shift + (wish - node.y), n + 1
			end
			for _, node in ipairs(layer) do
				node.y = node.y + shift / math.max(1, n)
			end
		end
	end
end

-- 互不相連的產線（例如生產線與發電線）各自排版後上下堆疊，避免互相拉扯出大片空白
local function arrangeGroups(layers, count)
	local groupOf, groups = {}, {}
	local function spread(node, group)
		groupOf[node] = group
		table.insert(group.layers[node.layer], node)
		for _, other in ipairs(node.near) do
			if not groupOf[other] then
				spread(other, group)
			end
		end
	end
	for _, layer in ipairs(layers) do
		for _, node in ipairs(layer) do
			if not groupOf[node] then
				local group = { layers = {} }
				for index = 1, count do
					group.layers[index] = {}
				end
				table.insert(groups, group)
				spread(node, group)
			end
		end
	end

	local bottom = 0
	for index, group in ipairs(groups) do
		arrange(group.layers, count)
		local top = math.huge
		for _, layer in ipairs(group.layers) do
			for _, node in ipairs(layer) do
				top = math.min(top, node.y)
			end
		end
		local offset = index > 1 and bottom + NODE_GAP * 1.5 or 0
		for _, layer in ipairs(group.layers) do
			for _, node in ipairs(layer) do
				node.y = math.floor(node.y - top + offset + 0.5)
				bottom = math.max(bottom, node.y + node.h)
			end
		end
	end
	return bottom
end

function Core.layout(db, result, opts)
	local nodes, edges = buildGraph(db, result, opts)
	markBackEdges(nodes, edges)
	local layerOf = assignLayers(nodes, edges)

	local layers, count = {}, 0
	for _, node in ipairs(nodes) do
		count = math.max(count, layerOf[node])
	end
	for index = 1, count do
		layers[index] = {}
	end
	for _, node in ipairs(nodes) do
		node.layer, node.h, node.near = layerOf[node], nodeHeight(node), {}
		table.insert(layers[node.layer], node)
	end

	-- 跨越多層的連線在中間層放虛擬節點；同一出口的多條線共用，畫起來像匯流排
	local hops, backs = {}, {}
	local dummies = {}
	local function portKey(port, item)
		return port.node.index .. "|" .. item
	end
	for _, edge in ipairs(edges) do
		if edge.back then
			table.insert(backs, edge)
		else
			local source = { node = edge.from.node, row = edge.from.row }
			local key = portKey(edge.from, edge.item)
			for index = edge.from.node.layer + 1, edge.to.node.layer - 1 do
				local dummyKey = key .. "|" .. index
				local dummy = dummies[dummyKey]
				if not dummy then
					dummy = { dummy = true, layer = index, h = DUMMY_H, near = {}, item = edge.item }
					dummies[dummyKey] = dummy
					table.insert(layers[index], dummy)
					table.insert(hops, { from = source, to = { node = dummy }, item = edge.item, key = key .. "|" .. (index - 1), owners = {} })
					dummy.hop = hops[#hops]
				end
				dummy.hop.owners[edge.from.node.index] = true
				dummy.hop.owners[edge.to.node.index] = true
				source = { node = dummy }
			end
			table.insert(hops, {
				from = source, to = { node = edge.to.node, row = edge.to.row }, item = edge.item, arrow = true,
				key = key .. "|" .. (edge.to.node.layer - 1),
				owners = { [edge.from.node.index] = true, [edge.to.node.index] = true },
			})
		end
	end
	for _, hop in ipairs(hops) do
		table.insert(hop.from.node.near, hop.to.node)
		table.insert(hop.to.node.near, hop.from.node)
	end

	local bottom = arrangeGroups(layers, count)

	local function portY(port)
		if port.node.dummy then
			return port.node.y + math.floor(DUMMY_H / 2)
		end
		return port.node.y + HEAD_H + math.floor((port.row - 0.5) * ROW_H + 0.5)
	end

	-- 每個出口在層間通道各佔一條垂直線道
	local gaps = {}
	for index = 0, count do
		gaps[index] = { list = {}, byKey = {} }
	end
	local function lane(gapIndex, key, y, target)
		local gap = gaps[gapIndex]
		local entry = gap.byKey[key]
		if not entry then
			entry = { y = y, sum = 0, n = 0 }
			gap.byKey[key] = entry
			table.insert(gap.list, entry)
		end
		entry.sum, entry.n = entry.sum + target, entry.n + 1
		return entry
	end
	for _, hop in ipairs(hops) do
		local y1, y2 = portY(hop.from), portY(hop.to)
		hop.y1, hop.y2 = y1, y2
		if y1 ~= y2 then
			hop.lane = lane(hop.from.node.layer, hop.key, y1, y2)
		end
	end
	for index, edge in ipairs(backs) do
		edge.y1, edge.y2 = portY(edge.from), portY(edge.to)
		edge.channel = bottom + 18 + index * 12
		edge.laneOut = lane(edge.from.node.layer, "back-out|" .. portKey(edge.from, edge.item), edge.y1, edge.channel)
		edge.laneIn = lane(edge.to.node.layer - 1, "back-in|" .. index, edge.channel, edge.y2)
	end

	local x = 0
	local columnX = {}
	for index = 0, count do
		local gap = gaps[index]
		-- 往上的線由上而下、往下的線由下而上取道，平行線才不會互相交叉
		table.sort(gap.list, function(a, b)
			local upA, upB = a.sum / a.n < a.y, b.sum / b.n < b.y
			if upA ~= upB then
				return upA
			end
			if a.y ~= b.y then
				if upA then
					return a.y < b.y
				end
				return a.y > b.y
			end
			return a.sum / a.n < b.sum / b.n
		end)
		for order, entry in ipairs(gap.list) do
			entry.x = x + GAP_PAD / 2 + order * LANE_W
		end
		local width = GAP_PAD + (#gap.list + 1) * LANE_W
		if index == 0 and #gap.list == 0 then
			width = 0
		end
		x = x + width
		columnX[index + 1] = x
		if index < count then
			x = x + NODE_W
		end
	end

	local segments, arrows = {}, {}
	local function segment(item, owners, x1, y1, x2, y2)
		if x1 ~= x2 or y1 ~= y2 then
			table.insert(segments, {
				item = item, owners = owners,
				x = math.min(x1, x2) - 1, y = math.min(y1, y2) - 1,
				w = math.abs(x2 - x1) + 2, h = math.abs(y2 - y1) + 2,
			})
		end
	end
	for _, hop in ipairs(hops) do
		local x1 = columnX[hop.from.node.layer] + NODE_W
		local x2 = columnX[hop.to.node.layer]
		if hop.from.node.dummy then
			segment(hop.item, hop.owners, x1 - NODE_W, hop.y1, x1, hop.y1)
		end
		if hop.lane then
			segment(hop.item, hop.owners, x1, hop.y1, hop.lane.x, hop.y1)
			segment(hop.item, hop.owners, hop.lane.x, hop.y1, hop.lane.x, hop.y2)
			segment(hop.item, hop.owners, hop.lane.x, hop.y2, x2, hop.y2)
		else
			segment(hop.item, hop.owners, x1, hop.y1, x2, hop.y2)
		end
		if hop.arrow then
			table.insert(arrows, { item = hop.item, owners = hop.owners, x = x2, y = hop.y2 })
		end
	end
	for _, edge in ipairs(backs) do
		local owners = { [edge.from.node.index] = true, [edge.to.node.index] = true }
		local x1, x2 = columnX[edge.from.node.layer] + NODE_W, columnX[edge.to.node.layer]
		segment(edge.item, owners, x1, edge.y1, edge.laneOut.x, edge.y1)
		segment(edge.item, owners, edge.laneOut.x, edge.y1, edge.laneOut.x, edge.channel)
		segment(edge.item, owners, edge.laneIn.x, edge.channel, edge.laneOut.x, edge.channel)
		segment(edge.item, owners, edge.laneIn.x, edge.y2, edge.laneIn.x, edge.channel)
		segment(edge.item, owners, edge.laneIn.x, edge.y2, x2, edge.y2)
		table.insert(arrows, { item = edge.item, owners = owners, x = x2, y = edge.y2 })
	end

	for _, node in ipairs(nodes) do
		node.x, node.w = columnX[node.layer], NODE_W
	end
	return {
		nodes = nodes, edges = edges, segments = segments, arrows = arrows,
		w = x, h = bottom + (#backs > 0 and 30 + #backs * 12 or 0),
	}
end

-- ── 文字與匯出 ─────────────────────────────────────────────────

function Core.rateText(item, rate, perMinute)
	if item == POWER then
		return U.power(rate)
	end
	if perMinute then
		return U.num(rate * 60) .. "/分"
	end
	return U.num(rate) .. "/秒"
end

-- db.sellFactor 是遊戲目前的售價倍率；讀不到時用配方書的倍率
function Core.sellPrice(db, item)
	return db.items[item].price / PRICE_FACTOR * (db.sellFactor or PRICE_FACTOR)
end

-- 賣掉每秒 rate 個能收到多少；不能賣的物品回傳 nil
function Core.sellText(db, item, rate, perMinute)
	local price = Core.sellPrice(db, item)
	if price <= 0 then
		return nil
	end
	return "$" .. U.num(price) .. (db.items[item].liquid and "/L" or "/個") .. "　共 $" .. U.num(price * rate * (perMinute and 60 or 1)) .. (perMinute and "/分" or "/秒")
end

-- 剩餘的產物與目標產物全部賣掉的每秒收入
function Core.income(db, result)
	local sum = 0
	for item, rate in pairs(result.surplus) do
		sum = sum + Core.sellPrice(db, item) * rate
	end
	if result.base.kind == "item" then
		sum = sum + Core.sellPrice(db, result.base.item) * result.base.rate
	end
	return sum
end

function Core.recipeText(db, recipe)
	local function side(entries)
		local names = {}
		for _, entry in ipairs(entries) do
			table.insert(names, db.items[entry[1]].zh)
		end
		return table.concat(names, "＋")
	end
	local input, output = side(recipe.inputs), side(recipe.outputs)
	if recipe.power < 0 then
		output = output == "" and "電力" or ("電力＋" .. output)
	end
	return (input == "" and "（無原料）" or input) .. " → " .. (output == "" and "（無產物）" or output)
end

function Core.nodeTitle(db, node)
	if node.kind == "machine" then
		return node.entry.recipe.machine.zh .. " ×" .. U.num(node.entry.count)
	elseif node.kind == "ext" then
		return "外部供應：" .. db.items[node.item].zh
	elseif node.kind == "sink" then
		return "剩餘：" .. db.items[node.item].zh
	elseif node.kind == "target" then
		return "目標：" .. db.items[node.item].zh
	end
	return "電網"
end

function Core.nodeSubtitle(db, node, perMinute)
	if node.kind == "machine" then
		local entry = node.entry
		local power = entry.recipe.power * entry.count
		local parts = { "蓋 " .. entry.whole .. " 台", "利用率 " .. string.format("%.0f%%", entry.count / entry.whole * 100) }
		if power > 0 then
			table.insert(parts, "耗電 " .. U.power(power))
		elseif power < 0 then
			table.insert(parts, "發電 " .. U.power(-power))
		end
		return table.concat(parts, "　")
	elseif node.kind == "ext" then
		return "沒有選供應機器"
	elseif node.kind == "sink" then
		local sale = Core.sellText(db, node.item, node.inputs[1][2], perMinute)
		return sale and "出售 " .. sale or "不能出售，可往下加工或儲存"
	elseif node.kind == "target" then
		local sale = Core.sellText(db, node.item, node.inputs[1][2], perMinute)
		return sale and "出售 " .. sale or "你要的產量"
	end
	if node.external then
		return "需外部供電 " .. U.power(node.external)
	end
	return "總耗電 " .. U.power(node.use)
end

function Core.mermaid(db, layout, perMinute)
	local lines = { "flowchart LR" }
	for _, node in ipairs(layout.nodes) do
		local text = Core.nodeTitle(db, node) .. "<br/>" .. Core.nodeSubtitle(db, node, perMinute)
		local open, close = "[\"", "\"]"
		if node.kind == "ext" then
			open, close = "([\"", "\"])"
		elseif node.kind ~= "machine" then
			open, close = "{{\"", "\"}}"
		end
		table.insert(lines, "  n" .. node.index .. open .. text .. close)
	end
	for _, edge in ipairs(layout.edges) do
		local label = db.items[edge.item].zh .. " " .. Core.rateText(edge.item, edge.flow, perMinute)
		table.insert(lines, "  n" .. edge.from.node.index .. " -->|\"" .. label .. "\"| n" .. edge.to.node.index)
	end
	return table.concat(lines, "\n")
end

function Core.report(db, result, perMinute)
	local lines = { "【機器】" }
	for _, node in ipairs(result.nodes) do
		table.insert(lines, string.format("%s　需要 %s 台（蓋 %d 台）　%s",
			node.recipe.machine.zh, U.num(node.count), node.whole, Core.recipeText(db, node.recipe)))
	end
	for _, group in ipairs({ { "【外部供應】", result.external }, { "【剩餘】", result.surplus } }) do
		local keys = U.sortedKeys(group[2])
		if #keys > 0 then
			table.insert(lines, group[1])
			for _, item in ipairs(keys) do
				local sale = group[2] == result.surplus and Core.sellText(db, item, group[2][item], perMinute)
				table.insert(lines, db.items[item].zh .. "　" .. Core.rateText(item, group[2][item], perMinute)
					.. (sale and "　出售 " .. sale or ""))
			end
		end
	end
	table.insert(lines, "【電力】耗電 " .. U.power(result.powerUse) .. "　發電 " .. U.power(result.powerGen))
	table.insert(lines, "【造價】$" .. U.num(result.cost))
	table.insert(lines, "【產物全部出售】$" .. U.num(Core.income(db, result) * 60) .. "/分")
	for _, warning in ipairs(result.warnings) do
		table.insert(lines, "注意：" .. warning)
	end
	return table.concat(lines, "\n")
end

local function escapeXml(text)
	text = string.gsub(text, "&", "&amp;")
	text = string.gsub(text, "<", "&lt;")
	text = string.gsub(text, ">", "&gt;")
	return text
end

local NODE_COLORS = {
	machine = { 58, 66, 82 }, base = { 176, 112, 32 }, ext = { 92, 66, 120 },
	sink = { 120, 62, 62 }, target = { 44, 116, 84 }, power = { 128, 104, 24 },
}

function Core.nodeColor(node)
	if node.kind == "machine" and node.entry.isBase then
		return NODE_COLORS.base
	end
	return NODE_COLORS[node.kind]
end

function Core.svg(db, layout, perMinute)
	local out = {}
	local function push(...)
		table.insert(out, string.format(...))
	end
	local function rgb(color)
		return string.format("rgb(%d,%d,%d)", color[1], color[2], color[3])
	end
	push('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-20 -20 %d %d" font-family="Microsoft JhengHei, sans-serif">', layout.w + 40, layout.h + 40)
	push('<rect x="-20" y="-20" width="%d" height="%d" fill="rgb(18,20,26)"/>', layout.w + 40, layout.h + 40)
	for _, seg in ipairs(layout.segments) do
		push('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s"/>', seg.x, seg.y, seg.w, seg.h, rgb(Core.itemColor(db, seg.item)))
	end
	for _, arrow in ipairs(layout.arrows) do
		push('<path d="M%.1f %.1f l-9 -5 v10 z" fill="%s"/>', arrow.x, arrow.y, rgb(Core.itemColor(db, arrow.item)))
	end
	for _, node in ipairs(layout.nodes) do
		push('<rect x="%.1f" y="%.1f" width="%d" height="%d" rx="6" fill="rgb(32,36,46)"/>', node.x, node.y, node.w, node.h)
		push('<rect x="%.1f" y="%.1f" width="%d" height="%d" rx="6" fill="%s"/>', node.x, node.y, node.w, HEAD_H - 4, rgb(Core.nodeColor(node)))
		push('<text x="%.1f" y="%.1f" fill="#fff" font-size="14" font-weight="bold">%s</text>', node.x + 8, node.y + 17, escapeXml(Core.nodeTitle(db, node)))
		push('<text x="%.1f" y="%.1f" fill="#ccd" font-size="11">%s</text>', node.x + 8, node.y + 34, escapeXml(Core.nodeSubtitle(db, node, perMinute)))
		for _, side in ipairs({ { node.inputs, node.x + 10, "start" }, { node.outputs, node.x + node.w - 10, "end" } }) do
			for row, entry in ipairs(side[1]) do
				push('<text x="%.1f" y="%.1f" fill="%s" font-size="12" text-anchor="%s">%s</text>',
					side[2], node.y + HEAD_H + (row - 0.5) * ROW_H + 4, rgb(Core.itemColor(db, entry[1])), side[3],
					escapeXml(db.items[entry[1]].zh .. " " .. Core.rateText(entry[1], entry[2], perMinute)))
			end
		end
	end
	push("</svg>")
	return table.concat(out, "\n")
end
-- ═══════════════════════════════════════════════════════════════
--  4. 科技樹：解鎖一台機器要先研究哪些、總共多少 RP
-- ═══════════════════════════════════════════════════════════════

--[[
	tech = { nodes = { [名稱] = { name, gameZh, price, diff, requires = {名稱}, items = {{物品,數量}}, unlocks = {機器}, unlocked } },
	         byMachine = { [機器] = 科技名稱 } }
	ctx  = { rp = 目前研究點, difficulty = 世界難度, sold = { [物品] = 累計賣出 } }
]]
local Tech = {}

local function missingItems(node, ctx)
	local list = {}
	for _, entry in ipairs(node.items) do
		local have = ctx.sold[entry[1]] or 0
		if have < entry[2] then
			table.insert(list, { item = entry[1], have = have, need = entry[2] })
		end
	end
	return list
end

-- 難度門檻不高於目前難度的科技，遊戲會整個停用
local function isBlocked(node, ctx)
	return node.diff <= ctx.difficulty
end

-- 依研究順序列出還沒解鎖的科技（前置在前），共用的前置只算一次
function Tech.path(tech, goals, ctx)
	local path = { nodes = {}, rp = 0, items = {}, blocked = {} }
	local seen = {}
	local function visit(name)
		local node = tech.nodes[name]
		if not node or seen[name] or node.unlocked then
			return
		end
		seen[name] = true
		for _, need in ipairs(node.requires) do
			visit(need)
		end
		table.insert(path.nodes, node)
		path.rp = path.rp + node.price
		for _, entry in ipairs(missingItems(node, ctx)) do
			table.insert(path.items, entry)
		end
		if isBlocked(node, ctx) then
			table.insert(path.blocked, node)
		end
	end
	for _, name in ipairs(goals) do
		visit(name)
	end
	return path
end

-- 前置都完成、下一步就能研究的科技，由便宜到貴
function Tech.open(tech, ctx)
	local list = {}
	for _, name in ipairs(U.sortedKeys(tech.nodes)) do
		local node = tech.nodes[name]
		local open = not node.unlocked and not isBlocked(node, ctx)
		for _, need in ipairs(node.requires) do
			open = open and tech.nodes[need] ~= nil and tech.nodes[need].unlocked
		end
		if open then
			local lack = missingItems(node, ctx)
			table.insert(list, { node = node, lack = lack, ready = #lack == 0 and ctx.rp >= node.price })
		end
	end
	table.sort(list, function(a, b)
		if a.node.price ~= b.node.price then
			return a.node.price < b.node.price
		end
		return a.node.name < b.node.name
	end)
	return list
end

function Tech.lockNote(tech, machineName, ctx)
	local goal = tech.byMachine[machineName]
	if not goal then
		return "未解鎖，不在科技樹"
	end
	local path = Tech.path(tech, { goal }, ctx)
	if #path.blocked > 0 then
		return "未解鎖，此難度停用"
	end
	return "未解鎖，需 " .. U.comma(path.rp) .. " RP"
end

function Tech.title(db, node)
	local machine = #node.unlocks == 1 and db.machines[node.unlocks[1]]
	return machine and machine.zh or node.gameZh
end

function Tech.lackText(db, lack)
	local parts = {}
	for _, entry in ipairs(lack) do
		local item = db.items[entry.item]
		table.insert(parts, (item and item.zh or entry.item) .. " " .. U.comma(entry.have) .. "/" .. U.comma(entry.need))
	end
	return "還要賣出 " .. table.concat(parts, "、")
end


-- ═══════════════════════════════════════════════════════════════
--  5. 即時產線：用已放置機器的真實連線推算供需
-- ═══════════════════════════════════════════════════════════════

local Live = {}

local IDLE_STATE = { [""] = true, ["0"] = true, ["off"] = true, ["Start"] = true }
local EPS = 1e-6

local function portKey(id, port)
	return id .. "/" .. port
end

local function bump(map, key, amount)
	map[key] = (map[key] or 0) + amount
end

local function baseName(item)
	return string.match(item, "^Hot (.+)$") or item
end

local function isPowerPort(model, port)
	if port.pipe or string.find(port.name, "Logic", 1, true) or string.find(port.name, "Data", 1, true) then
		return false
	end
	-- 邏輯元件只有主接點走電力，其餘是訊號線
	return model.category ~= "Logic" or string.match(port.name, "^MainConnector%d?$") ~= nil
end

local function recipesByMachine(db)
	local map = {}
	for _, recipe in ipairs(db.recipes) do
		map[recipe.machine.name] = map[recipe.machine.name] or {}
		table.insert(map[recipe.machine.name], recipe)
	end
	return map
end

-- 不加工的建物（管線、儲槽、電線桿）內部互通；只有輸入口的（卡車站、傾倒場）是終點
-- 電力線雙向互通；管線依有向箭頭從終端輸入口反向回溯，避免流進死胡同或箭頭相撞的支線被混算進有效供應
local function buildNets(snap, recipes)
	local parent = {}
	local function find(key)
		parent[key] = parent[key] or key
		while parent[key] ~= key do
			parent[key] = parent[parent[key]]
			key = parent[key]
		end
		return key
	end
	local function join(a, b)
		parent[find(a)] = find(b)
	end

	local portInfo = {}
	local revAdj = {}
	local pipeEdges = {}
	local inDeg, outDeg = {}, {}
	local function addRev(fromKey, toKey)
		revAdj[toKey] = revAdj[toKey] or {}
		table.insert(revAdj[toKey], fromKey)
	end

	for _, model in pairs(snap.models) do
		local pipes, powers, outlet = {}, {}, false
		for _, port in ipairs(model.ports) do
			portInfo[portKey(model.id, port.name)] = { model = model, port = port }
			if port.pipe then
				table.insert(pipes, port)
				outlet = outlet or port.output or not port.input
			elseif isPowerPort(model, port) then
				table.insert(powers, port)
			end
		end
		model.transport = not recipes[model.name] and #pipes > 0 and outlet
		if string.find(model.name, "ConveyorIntersection", 1, true) then
			local a1, b1 = portKey(model.id, "MainInputPipe"), portKey(model.id, "OutputPipe1")
			local a2, b2 = portKey(model.id, "MainInputPipe2"), portKey(model.id, "OutputPipe2")
			addRev(a1, b1)
			addRev(a2, b2)
			table.insert(pipeEdges, { a1, b1 })
			table.insert(pipeEdges, { a2, b2 })
		elseif model.transport then
			for index = 2, #pipes do
				local a, b = portKey(model.id, pipes[1].name), portKey(model.id, pipes[index].name)
				addRev(a, b)
				addRev(b, a)
				table.insert(pipeEdges, { a, b })
			end
		end
		for index = 2, #powers do
			join(portKey(model.id, powers[1].name), portKey(model.id, powers[index].name))
		end
	end

	local linked = {}
	for _, link in ipairs(snap.links) do
		-- 拆除建物後箭頭可能還指著舊編號
		if snap.models[link[3]] then
			local a, b = portKey(link[1], link[2]), portKey(link[3], link[4])
			linked[a], linked[b] = true, true
			local infoA, infoB = portInfo[a], portInfo[b]
			if (infoA and infoA.port.pipe) or (infoB and infoB.port.pipe) then
				addRev(a, b)
				outDeg[a] = (outDeg[a] or 0) + 1
				inDeg[b] = (inDeg[b] or 0) + 1
				table.insert(pipeEdges, { a, b })
			else
				join(a, b)
			end
		end
	end

	-- 從所有非管線的輸入終端（加工機器輸入口、賣場／傾倒場等）沿箭頭反向回溯，只合併真正流得到的管線與供應口
	local reachedTerminal = {}
	for key, info in pairs(portInfo) do
		if info.port.pipe and not info.model.transport and info.port.input then
			local visited = { [key] = true }
			local queue = { key }
			reachedTerminal[key] = true
			local head = 1
			while head <= #queue do
				local cur = queue[head]
				head = head + 1
				for _, prev in ipairs(revAdj[cur] or {}) do
					local pInfo = portInfo[prev]
					if pInfo and not visited[prev] then
						visited[prev] = true
						if pInfo.model.transport or pInfo.port.output then
							join(prev, key)
							reachedTerminal[prev] = true
							if pInfo.model.transport then
								table.insert(queue, prev)
							end
						end
					end
				end
			end
		end
	end

	-- 沒有流向任何終端的死路管線：只在死路節點之間互連，不混入有效管網
	for _, edge in ipairs(pipeEdges) do
		local a, b = edge[1], edge[2]
		if not reachedTerminal[a] and not reachedTerminal[b] then
			join(a, b)
		end
	end

	local nets = {}
	local function netOf(id, port)
		local root = find(portKey(id, port))
		if not nets[root] then
			nets[root] = {
				id = root, supply = {}, demand = {}, made = {}, used = {}, makers = {}, eaters = {},
				sinks = {}, tanks = {}, meters = {}, batteries = {}, unknown = {}, waiting = {}, limits = {},
			}
		end
		return nets[root]
	end
	return nets, netOf, linked, { reached = reachedTerminal, inDeg = inDeg, outDeg = outDeg }
end

local function pipePorts(model, isInput, item)
	local same, any = {}, {}
	for _, port in ipairs(model.ports) do
		if port.pipe and (isInput and port.input or not isInput and port.output) then
			table.insert(any, port)
			if port.liquid == item.liquid then
				table.insert(same, port)
			end
		end
	end
	return #same > 0 and same or any
end

-- 多輸出機器的接口說明會列出物品名稱；沒寫到的物品分給沒有被點名的接口
local function outputPorts(db, model, recipe, name)
	local ports = pipePorts(model, false, db.items[name])
	if #ports <= 1 then
		return ports
	end
	local function named(port, item)
		return string.find(string.lower(port.tip), string.lower(baseName(item)), 1, true) ~= nil
	end
	local direct, free = {}, {}
	for _, port in ipairs(ports) do
		local taken = false
		for _, entry in ipairs(recipe.outputs) do
			taken = taken or named(port, entry[1])
		end
		if named(port, name) then
			table.insert(direct, port)
		elseif not taken then
			table.insert(free, port)
		end
	end
	return #direct > 0 and direct or #free > 0 and free or ports
end

local function sameInputs(a, b)
	for item in pairs(a.inp) do
		if item ~= POWER and not b.inp[item] then
			return false
		end
	end
	return true
end

local function hinted(model, recipe)
	local hint = string.lower(model.state or "")
	if IDLE_STATE[model.state or ""] then
		return false
	end
	for _, entries in ipairs({ recipe.inputs, recipe.outputs }) do
		for _, entry in ipairs(entries) do
			if string.lower(baseName(entry[1])) == hint then
				return true
			end
		end
	end
	return false
end

-- 依「實際送到輸入口的物品」決定跑哪些配方；同時送來多種原料時會有多個配方並行
local function chooseRecipes(model, candidates, arrives)
	local fits = {}
	for _, recipe in ipairs(candidates) do
		local ok = true
		for _, entry in ipairs(recipe.inputs) do
			ok = ok and arrives(model, entry[1])
		end
		if ok then
			table.insert(fits, recipe)
		end
	end

	local chosen, ambiguous = {}, false
	for _, recipe in ipairs(fits) do
		local keep = true
		for _, other in ipairs(fits) do
			if other ~= recipe and sameInputs(recipe, other) then
				if not sameInputs(other, recipe) then
					keep = false
				elseif hinted(model, other) ~= hinted(model, recipe) then
					keep = keep and hinted(model, recipe)
					ambiguous = false
				else
					-- 原料完全相同的配方無法從外部分辨，取第一個並註明
					ambiguous = true
					keep = keep and recipe.id < other.id
				end
			end
		end
		if keep then
			table.insert(chosen, recipe)
		end
	end
	if #chosen > 0 then
		return chosen, true, ambiguous
	end

	if #candidates == 1 then
		return candidates, false, false
	end
	local best, bestScore = nil, 0
	for _, recipe in ipairs(candidates) do
		local score = hinted(model, recipe) and 100 or 0
		for _, entry in ipairs(recipe.inputs) do
			score = score + (arrives(model, entry[1]) and 1 or 0)
		end
		if score > bestScore then
			best, bestScore = recipe, score
		end
	end
	return best and { best } or {}, false, false
end

--[[
	snap = {
		models = { [id] = { id, name, category, state, ports = { { name, input, output, pipe, liquid, tip, use } } } },
		links  = { { 來源id, 來源接口, 目標id, 目標接口 } },
	}
]]
function Live.analyze(db, snap)
	local recipes = recipesByMachine(db)
	local nets, netOf, linked, flow = buildNets(snap, recipes)
	local live = { snap = snap, nets = nets, netOf = netOf, linked = linked, flow = flow, runs = {}, byModel = {} }

	local ids = U.sortedKeys(snap.models)
	local arrived = {}
	local function arrives(model, name)
		for _, port in ipairs(pipePorts(model, true, db.items[name])) do
			local items = arrived[netOf(model.id, port.name)]
			if items and items[name] then
				return true
			end
		end
		return false
	end

	-- 原料從源頭一層層往下傳，直到每台機器的配方不再變動
	local picks, signature = {}, nil
	for _ = 1, 40 do
		local nextArrived, parts = {}, {}
		for _, id in ipairs(ids) do
			local model = snap.models[id]
			if recipes[model.name] then
				local chosen, fed, ambiguous = chooseRecipes(model, recipes[model.name], arrives)
				picks[id] = { chosen = chosen, fed = fed, ambiguous = ambiguous }
				for _, recipe in ipairs(chosen) do
					table.insert(parts, id .. recipe.id .. tostring(fed))
					for _, entry in ipairs(fed and recipe.outputs or {}) do
						for _, port in ipairs(outputPorts(db, model, recipe, entry[1])) do
							local net = netOf(id, port.name)
							nextArrived[net] = nextArrived[net] or {}
							nextArrived[net][entry[1]] = true
						end
					end
				end
			end
		end
		arrived = nextArrived
		local current = table.concat(parts, "|")
		if current == signature then
			break
		end
		signature = current
	end

	for _, id in ipairs(ids) do
		local model = snap.models[id]
		local info = { model = model, runs = {}, fed = picks[id] and picks[id].fed, ambiguous = picks[id] and picks[id].ambiguous }
		live.byModel[id] = info
		for _, port in ipairs(model.ports) do
			if isPowerPort(model, port) then
				info.powerNet = info.powerNet or netOf(id, port.name)
				info.generator = info.generator or port.output
			elseif port.pipe then
				local net = netOf(id, port.name)
				if string.find(model.name, "RateMeter", 1, true) then
					net.meters[id] = model
				elseif model.category == "Tanks" then
					net.tanks[id] = model
				elseif not recipes[model.name] and not model.transport then
					net.sinks[id] = model
				elseif picks[id] and #picks[id].chosen == 0 and port.input then
					net.unknown[id] = model
				end
			end
		end

		local power = info.powerNet
		if power then
			if WIRE_LIMIT[model.name] then
				power.limits[model.name] = WIRE_LIMIT[model.name]
			end
			if string.find(model.name, "PowerRate", 1, true) then
				power.meters[id] = model
			elseif string.match(model.state or "", "^%d+:%d+$") and not recipes[model.name] and model.category == "Power" then
				power.batteries[id] = model
			elseif not picks[id] or #picks[id].chosen == 0 then
				info.idleUse = nil
				for _, port in ipairs(model.ports) do
					if isPowerPort(model, port) and port.input ~= port.output then
						info.idleUse = port.input and (STATION_USE[model.name] or U.parsePower(port.use)) or nil
						if port.output then
							power.unknown[id] = model
						elseif not info.idleUse then
							power.waiting[id] = model
						end
					end
				end
			end
		end

		for _, recipe in ipairs(picks[id] and picks[id].chosen or {}) do
			local speed = model.speed or 1
			local run = {
				id = id, model = model, recipe = recipe, share = 1 / #picks[id].chosen,
				speed = speed,
				power = power, inputs = {}, outputs = {}, generator = info.generator,
			}
			for _, entry in ipairs(recipe.outputs) do
				local ports, targets = outputPorts(db, model, recipe, entry[1]), {}
				for _, port in ipairs(ports) do
					if linked[portKey(id, port.name)] then
						table.insert(targets, netOf(id, port.name))
					end
				end
				local open = #targets == 0
				if open and ports[1] then
					targets[1] = netOf(id, ports[1].name)
				end
				table.insert(run.outputs, { item = entry[1], rate = entry[2] * speed, nets = targets, open = open })
			end
			for _, entry in ipairs(recipe.inputs) do
				local ports, seen, targets, open = pipePorts(model, true, db.items[entry[1]]), {}, {}, true
				for _, port in ipairs(ports) do
					local net = netOf(id, port.name)
					if arrived[net] and arrived[net][entry[1]] and not seen[net] then
						seen[net] = true
						table.insert(targets, net)
					end
					open = open and not linked[portKey(id, port.name)]
				end
				table.insert(run.inputs, { item = entry[1], rate = entry[2] * speed, nets = targets, open = open })
			end
			table.insert(live.runs, run)
			table.insert(info.runs, run)
		end
	end

	Live.solve(live)
	return live
end

local function spread(output)
	return output.rate / math.max(1, #output.nets)
end

function Live.solve(live)
	local runs = live.runs

	local function tally(field, factor)
		for _, net in pairs(live.nets) do
			net[field] = {}
		end
		for _, run in ipairs(runs) do
			for _, output in ipairs(run.outputs) do
				for _, net in ipairs(output.nets) do
					bump(net[field], output.item, spread(output) * factor(run))
				end
			end
		end
	end

	-- 同一原料從多個入口進來時，需求依各管網的供應能力分攤
	tally("supply", function(run)
		return run.share
	end)
	for _, run in ipairs(runs) do
		for _, input in ipairs(run.inputs) do
			local total = 0
			for _, net in ipairs(input.nets) do
				total = total + net.supply[input.item]
			end
			input.weights = {}
			for index, net in ipairs(input.nets) do
				input.weights[index] = net.supply[input.item] / total
				bump(net.demand, input.item, input.rate * run.share * input.weights[index])
				net.eaters[input.item] = net.eaters[input.item] or {}
				table.insert(net.eaters[input.item], run)
			end
		end
		for _, output in ipairs(run.outputs) do
			for _, net in ipairs(output.nets) do
				net.makers[output.item] = net.makers[output.item] or {}
				table.insert(net.makers[output.item], run)
			end
		end
	end

	-- 第一輪：只看原料夠不夠，得到每台機器最多能跑多少
	for _, run in ipairs(runs) do
		run.can = run.share
	end
	for _ = 1, 200 do
		tally("supply", function(run)
			return run.can
		end)
		local change = 0
		for _, run in ipairs(runs) do
			local ratio = 1
			for _, input in ipairs(run.inputs) do
				local got = 0
				for index, net in ipairs(input.nets) do
					got = got + input.weights[index] * math.min(1, net.supply[input.item] / net.demand[input.item])
				end
				ratio = math.min(ratio, got)
			end
			local value = run.share * ratio
			change = math.max(change, run.can - value)
			run.can = value
		end
		if change < EPS then
			break
		end
	end

	-- 第二輪：下游吃不完時上游會停下來等
	for _, run in ipairs(runs) do
		run.use = run.can
	end
	for _ = 1, 200 do
		for _, net in pairs(live.nets) do
			net.used = {}
		end
		for _, run in ipairs(runs) do
			for _, input in ipairs(run.inputs) do
				for index, net in ipairs(input.nets) do
					bump(net.used, input.item, input.rate * run.use * input.weights[index])
				end
			end
		end
		local change = 0
		for _, run in ipairs(runs) do
			-- 發電機的主要產物是電，副產物有任何一條出路就不會停
			local back = (run.generator or #run.outputs == 0) and 1 or 0
			for _, output in ipairs(run.outputs) do
				for _, net in ipairs(output.nets) do
					local supply = net.supply[output.item]
					if next(net.sinks) then
						back = 1
					elseif supply > 0 then
						back = math.max(back, math.min(1, (net.used[output.item] or 0) / supply))
					end
				end
			end
			local value = math.min(run.use, run.can * back)
			change = math.max(change, run.use - value)
			run.use = value
		end
		if change < EPS then
			break
		end
	end
	tally("made", function(run)
		return run.use
	end)

	for _, run in ipairs(runs) do
		local power = run.recipe.power * run.use
		if run.power and power ~= 0 then
			bump(power > 0 and run.power.used or run.power.made, POWER, math.abs(power))
			local capacity = math.abs(run.recipe.power) * run.share
			bump(power > 0 and run.power.demand or run.power.supply, POWER, capacity)
		end
		if run.power and run.generator and run.recipe.power == 0 then
			run.power.unknown[run.id] = run.model
		end
	end
	for _, info in pairs(live.byModel) do
		if info.idleUse and info.powerNet then
			bump(info.powerNet.used, POWER, info.idleUse)
			bump(info.powerNet.demand, POWER, info.idleUse)
		end
	end

	-- ── 電力流向與單電桿／單接點最大吞吐量分析 ──
	local pf = {
		poles = {},          -- [modelId] = { model, totalLimit, perNodeLimit, nodeCount, totalActual, totalFull, overloaded, nearLimit, nodes = {...} }
		byNode = {},         -- [portKey] = { id, port, limit, actual, full, overloaded, nearLimit, isRelay, isGen }
		starvedByPole = {},  -- [machineId] = poleInfo (被超載電桿限流導致缺電的下游機器)
		upstreamPoles = {},  -- [machineId] = { [poleId] = true }
	}
	live.powerFlow = pf

	local actualDemand, fullDemand = {}, {}
	for _, run in ipairs(runs) do
		if run.recipe.power > 0 then
			actualDemand[run.id] = (actualDemand[run.id] or 0) + run.recipe.power * run.use
			fullDemand[run.id] = (fullDemand[run.id] or 0) + run.recipe.power * run.share
		end
	end
	for id, info in pairs(live.byModel) do
		if info.idleUse and info.idleUse > 0 then
			actualDemand[id] = (actualDemand[id] or 0) + info.idleUse
			fullDemand[id] = (fullDemand[id] or 0) + info.idleUse
		end
	end

	local portLookup = {}
	local inEdges, outEdges = {}, {}
	local genNodes, batteryNodes = {}, {}
	local nodeMeta = {}

	for id, model in pairs(live.snap.models) do
		for _, port in ipairs(model.ports) do
			if isPowerPort(model, port) then
				local key = portKey(id, port.name)
				portLookup[key] = port
				local isBattery = string.match(model.state or "", "^%d+:%d+$") ~= nil and model.category == "Power"
				local isRelay = (not port.input and not port.output and (port.flow or 0) > 0)
				local isGen = port.output and not port.input
				nodeMeta[key] = {
					key = key, id = id, model = model, port = port.name,
					limit = port.flow or 0, cap = port.cap or 0,
					input = port.input, output = port.output,
					isRelay = isRelay, isGen = isGen, isBattery = isBattery,
				}
				if isGen then
					table.insert(genNodes, key)
				elseif isBattery then
					table.insert(batteryNodes, key)
				end
			end
		end
	end

	for _, link in ipairs(live.snap.links) do
		local aKey = portKey(link[1], link[2])
		local bKey = portKey(link[3], link[4])
		if nodeMeta[aKey] and nodeMeta[bKey] and aKey ~= bKey then
			outEdges[aKey] = outEdges[aKey] or {}
			inEdges[bKey] = inEdges[bKey] or {}
			table.insert(outEdges[aKey], bKey)
			table.insert(inEdges[bKey], aKey)
		end
	end

	-- 從發電機（及無發電機時的電池）沿電力箭頭做 BFS 建立無環跳數層級
	local dist = {}
	local q = {}
	for _, k in ipairs(genNodes) do
		if not dist[k] then
			dist[k] = 0
			table.insert(q, k)
		end
	end
	local head = 1
	while head <= #q do
		local cur = q[head]
		head = head + 1
		local d = dist[cur]
		for _, nxt in ipairs(outEdges[cur] or {}) do
			if not dist[nxt] then
				dist[nxt] = d + 1
				table.insert(q, nxt)
			end
		end
	end
	-- 孤島電網（只有電池沒有發電機）也補做一次 BFS
	for _, k in ipairs(batteryNodes) do
		if not dist[k] then
			dist[k] = 0
			table.insert(q, k)
			while head <= #q do
				local cur = q[head]
				head = head + 1
				local d = dist[cur]
				for _, nxt in ipairs(outEdges[cur] or {}) do
					if not dist[nxt] then
						dist[nxt] = d + 1
						table.insert(q, nxt)
					end
				end
			end
		end
	end

	-- 初始化每個用電機器接點的自身耗電，並依跳數由遠到近回推給上游電線桿
	local nodeActual, nodeFull = {}, {}
	for id, act in pairs(actualDemand) do
		local ful = fullDemand[id] or act
		if act > 0 or ful > 0 then
			local model = live.snap.models[id]
			local targets = {}
			if model then
				for _, port in ipairs(model.ports) do
					if isPowerPort(model, port) and port.input then
						local k = portKey(id, port.name)
						if inEdges[k] and #inEdges[k] > 0 then
							table.insert(targets, k)
						end
					end
				end
			end
			if #targets > 0 then
				local shareAct = act / #targets
				local shareFul = ful / #targets
				for _, k in ipairs(targets) do
					nodeActual[k] = (nodeActual[k] or 0) + shareAct
					nodeFull[k] = (nodeFull[k] or 0) + shareFul
				end
			end
		end
	end

	-- 依跳數由大到小將負載向上游供電來源分攤（同層或更上游皆不回頭，避免環路放大）
	local ordered = {}
	for k in pairs(nodeMeta) do
		table.insert(ordered, k)
	end
	table.sort(ordered, function(a, b)
		local da, dbv = dist[a] or 1e9, dist[b] or 1e9
		if da ~= dbv then
			return da > dbv
		end
		return a < b
	end)

	for _, v in ipairs(ordered) do
		local act = nodeActual[v] or 0
		local ful = nodeFull[v] or 0
		if (act > 0 or ful > 0) and inEdges[v] then
			local dv = dist[v]
			local parents = {}
			for _, u in ipairs(inEdges[v]) do
				local du = dist[u]
				if (dv and du and du < dv) or (not dv and not du and u < v) then
					table.insert(parents, u)
				end
			end
			if #parents > 0 then
				local totalW = 0
				for _, u in ipairs(parents) do
					local lim = nodeMeta[u] and nodeMeta[u].limit or 0
					totalW = totalW + (lim > 0 and lim or 1)
				end
				for _, u in ipairs(parents) do
					local lim = nodeMeta[u] and nodeMeta[u].limit or 0
					local w = (lim > 0 and lim or 1) / totalW
					nodeActual[u] = (nodeActual[u] or 0) + act * w
					nodeFull[u] = (nodeFull[u] or 0) + ful * w
				end
			end
		end
	end

	-- 彙整每個中繼電線桿與單接點吞吐量狀態
	local overloadedNodes = {}
	for k, meta in pairs(nodeMeta) do
		local act = nodeActual[k] or 0
		local ful = nodeFull[k] or 0
		local lim = meta.limit
		local ov = meta.isRelay and lim > 0 and act > lim + 1
		local nr = meta.isRelay and lim > 0 and not ov and ful > lim + 1
		local entry = {
			key = k, id = meta.id, port = meta.port, limit = lim,
			actual = act, full = ful, overloaded = ov, nearLimit = nr,
			isRelay = meta.isRelay, isGen = meta.isGen,
		}
		pf.byNode[k] = entry
		if ov then
			overloadedNodes[k] = true
		end
		if meta.isRelay then
			local p = pf.poles[meta.id]
			if not p then
				p = {
					id = meta.id, model = meta.model, isBattery = meta.isBattery,
					totalLimit = 0, perNodeLimit = lim, nodeCount = 0,
					totalActual = 0, totalFull = 0,
					overloaded = false, nearLimit = false,
					nodes = {},
				}
				pf.poles[meta.id] = p
			end
			p.nodeCount = p.nodeCount + 1
			p.totalLimit = p.totalLimit + lim
			if lim > 0 and (p.perNodeLimit == 0 or lim < p.perNodeLimit) then
				p.perNodeLimit = lim
			end
			p.totalActual = p.totalActual + act
			p.totalFull = p.totalFull + ful
			if ov then p.overloaded = true end
			if nr then p.nearLimit = true end
			table.insert(p.nodes, entry)
		end
	end

	for _, p in pairs(pf.poles) do
		table.sort(p.nodes, function(a, b)
			return a.port < b.port
		end)
		if p.totalLimit > 0 then
			if p.totalActual > p.totalLimit + 1 then
				p.overloaded = true
			elseif not p.overloaded and p.totalFull > p.totalLimit + 1 then
				p.nearLimit = true
			end
		end
	end

	-- 記錄每台用電機器上游經過哪些電線桿，並找出被超載電桿卡住的下游機器
	for id in pairs(live.byModel) do
		local model = live.snap.models[id]
		if model and not pf.poles[id] then
			local seenNode = {}
			local bq = {}
			for _, port in ipairs(model.ports) do
				if isPowerPort(model, port) and port.input then
					local k = portKey(id, port.name)
					seenNode[k] = true
					table.insert(bq, k)
				end
			end
			local bh = 1
			local polesForMachine = nil
			local hitOverloaded = nil
			while bh <= #bq do
				local cur = bq[bh]
				bh = bh + 1
				for _, u in ipairs(inEdges[cur] or {}) do
					if not seenNode[u] then
						seenNode[u] = true
						local um = nodeMeta[u]
						if um and um.isRelay then
							polesForMachine = polesForMachine or {}
							polesForMachine[um.id] = true
							if overloadedNodes[u] or (pf.poles[um.id] and pf.poles[um.id].overloaded) then
								hitOverloaded = hitOverloaded or pf.poles[um.id]
							end
							table.insert(bq, u)
						end
					end
				end
			end
			if polesForMachine then
				pf.upstreamPoles[id] = polesForMachine
			end
			if hitOverloaded and ((actualDemand[id] or 0) > 0 or (fullDemand[id] or 0) > 0) then
				pf.starvedByPole[id] = hitOverloaded
			end
		end
	end
end

-- ── 整理成 HUD 內容 ──

local function countText(db, models)
	local counts, parts = {}, {}
	for _, model in pairs(models) do
		bump(counts, model.name, 1)
	end
	for _, name in ipairs(U.sortedKeys(counts)) do
		local machine = db.machines[name]
		table.insert(parts, (machine and machine.zh or name) .. " ×" .. counts[name])
	end
	return table.concat(parts, "、")
end

local function runModels(runs)
	local models = {}
	for _, run in ipairs(runs or {}) do
		models[run.id] = run.model
	end
	return models
end

local function near(a, b)
	return math.abs(a - b) <= 0.01 * math.max(a, b, EPS)
end

local function addCount(need, rate)
	local count = U.ceilCount(need / rate)
	local usage = need / rate / count
	return count, usage < 0.995 and string.format("（利用率 %.0f%%）", usage * 100) or ""
end

-- 同一管網已有的機器最優先，其次已放置過、已研究、價格低的
local function consumerOptions(db, net, item, owned)
	local running = net.eaters[item]
	if running then
		return { running[1].recipe }
	end
	local list, seen = {}, {}
	for _, recipe in ipairs(db.uses[item] or {}) do
		if not seen[recipe.machine.name] and not recipe.ratioOnly then
			seen[recipe.machine.name] = true
			table.insert(list, recipe)
		end
	end
	local function score(recipe)
		return ((owned[recipe.machine.name] or 0) > 0 and 0 or 1e15) + recipe.machine.price
	end
	-- 有已解鎖的機器可用時，不推薦蓋不了的
	local usable = {}
	for _, recipe in ipairs(list) do
		if not recipe.machine.locked then
			table.insert(usable, recipe)
		end
	end
	list = #usable > 0 and usable or list
	table.sort(list, function(a, b)
		local x, y = score(a), score(b)
		if x ~= y then
			return x < y
		end
		return a.id < b.id
	end)
	return { list[1], list[2], list[3] }
end

local function producerFor(db, net, item)
	local running = net and net.makers[item]
	return running and running[1].recipe or db.byId[db.best[item] or ""]
end

local function machineTag(recipe)
	return recipe.machine.zh .. (recipe.machine.locked and "（" .. recipe.machine.lockNote .. "）" or "")
end

-- 缺料時先看既有的供應機器是不是自己也缺料；是的話多蓋也沒用，要往上找瓶頸
local function shortageTip(db, card, nets, item, gap, rate)
	local idle, starved = 0, nil
	for _, net in ipairs(nets) do
		for _, run in ipairs(net.makers[item] or {}) do
			if run.share - run.can > 0.005 * run.share then
				idle = idle + run.recipe.out[item] * (run.speed or 1) * (run.share - run.can)
				starved = starved or run
			end
		end
	end
	if starved then
		local cause, item2 = starved, nil
		for _ = 1, 20 do
			local upstream
			for _, input in ipairs(cause.inputs) do
				local supply, demand = 0, 0
				for _, net in ipairs(input.nets) do
					supply, demand = supply + (net.supply[input.item] or 0), demand + (net.demand[input.item] or 0)
				end
				if #input.nets == 0 or supply < demand * 0.99 then
					item2 = input.item
					for _, net in ipairs(input.nets) do
						for _, run in ipairs(net.makers[input.item] or {}) do
							upstream = upstream or (run.share - run.can > 0.005 * run.share and run) or nil
						end
					end
					break
				end
			end
			if not upstream or upstream == cause then
				break
			end
			cause = upstream
		end
		card.tip(string.format("瓶頸在上游：%s缺%s，只跑 %.0f%% → 先補%s", cause.recipe.machine.zh,
			item2 and db.items[item2].zh or "料", cause.can / cause.share * 100, item2 and db.items[item2].zh or "料"), "bad")
	end
	local rest = gap - idle
	if rest > 0.01 * gap then
		local recipe = producerFor(db, nets[1], item)
		local count, usage = addCount(rest, recipe.out[item])
		card.tip(db.items[item].zh .. " 缺 " .. rate(item, rest) .. " → 加 " .. count .. " 台" .. machineTag(recipe) .. usage, "bad")
	end
end

local function newCard(title, subtitle)
	local card = { title = title, subtitle = subtitle, verdict = "", tone = "dim", lines = {} }
	function card.head(text)
		table.insert(card.lines, { kind = "head", left = text, tone = "dim" })
	end
	function card.row(left, right, tone, item)
		table.insert(card.lines, { kind = "row", left = left, right = right, tone = tone or "text", item = item })
	end
	function card.tip(text, tone)
		table.insert(card.lines, { kind = "tip", left = text, tone = tone or "good" })
	end
	return card
end

local function totals(nets, item, field)
	local sum = 0
	for _, net in ipairs(nets) do
		sum = sum + (net[field][item] or 0)
	end
	return sum
end

local function rangeText(low, high)
	return low == high and U.power(low) or U.power(low) .. "～" .. U.power(high)
end

-- 接口都沒有連線時，這台自成一個空電網，列出來只會是 0
local function isWired(live, info)
	for _, port in ipairs(info.model.ports) do
		if isPowerPort(info.model, port) and live.linked[portKey(info.model.id, port.name)] then
			return true
		end
	end
	return false
end

-- 發電量讀不到的機器：有 Wiki 範圍的算進上下限，其餘只能列名
local function powerSupply(net)
	local low = net.made[POWER] or 0
	local high, weather, open = low, {}, {}
	for id, model in pairs(net.unknown) do
		local range = WEATHER_POWER[model.name]
		if range then
			low, high = low + range[1], high + range[2]
			weather[id] = model
		else
			open[id] = model
		end
	end
	return low, high, weather, open
end

-- 前段電池滿、後段電池空，代表電夠但中間送不過去
local function describeBatteries(db, card, net, used, watch)
	local full, empty = false, false
	for _, id in ipairs(U.sortedKeys(net.batteries)) do
		local now, size = string.match(net.batteries[id].state or "", "^(%d+):(%d+)$")
		if now then
			now, size = tonumber(now), tonumber(size)
			local trend = watch and watch(id, now)
			local charged = now >= size * 0.995
			local steady = trend and math.abs(trend) < 0.01 * math.max(used, 1)
			local change = charged and "已充飽" or steady and "持平"
				or trend and ((trend >= 0 and "+" or "-") .. U.power(math.abs(trend)) .. "（實測）") or "量測中"
			full = full or charged
			empty = empty or now < size * 0.02 and (steady or trend ~= nil and trend < 0)
			card.row("電池", string.format("%.0f%%　%s", now / size * 100, change), not charged and trend and trend < 0 and not steady and "bad" or "good")
		end
	end
	if full and empty then
		local limits = {}
		for _, name in ipairs(U.sortedKeys(net.limits)) do
			if net.limits[name] < used then
				table.insert(limits, (db.machines[name] and db.machines[name].zh or name) .. " " .. U.power(net.limits[name]))
			end
		end
		card.tip("有電池滿、有電池沒電：電夠但送不過去，多並聯幾條或換高階"
			.. (#limits > 0 and "（每個接點上限：" .. table.concat(limits, "、") .. "）" or ""), "bad")
	end
end

-- detail：指向發電機、電池、電線桿時才列出估算依據，一般機器只留數字與要處理的問題
local function describePower(db, live, info, card, watch, detail)
	local net = info.powerNet
	if not net then
		return
	end
	if not isWired(live, info) then
		card.tip("電力接口還沒接上電線", "bad")
		return
	end
	local used = net.used[POWER] or 0
	local low, high, weather, open = powerSupply(net)
	local made = next(open) and (low > 0 and "至少 " .. U.power(low) or "未知") or rangeText(low, high)
	card.row("電網發電", made, "text", POWER)
	card.row("電網耗電", U.power(used), "text", POWER)

	-- 單電桿／單電池最大吞吐量與各接點負載顯示
	local pf = live.powerFlow
	local pole = pf and pf.poles[info.model.id]
	if pole and pole.totalLimit > 0 then
		local kindLabel = pole.isBattery and "電池" or "電桿"
		local capDesc = pole.nodeCount > 1
			and (U.power(pole.totalLimit) .. "（" .. pole.nodeCount .. " 接點 × " .. U.power(pole.perNodeLimit) .. "）")
			or U.power(pole.totalLimit)
		card.row("單" .. kindLabel .. "上限", capDesc, pole.overloaded and "bad" or (pole.nearLimit and "warn" or "good"), POWER)
		for _, node in ipairs(pole.nodes) do
			if node.actual > 0.1 or node.full > 0.1 or pole.nodeCount <= 4 then
				local loadTone = node.overloaded and "bad" or ((node.nearLimit or (node.limit > 0 and node.actual > node.limit * 0.85)) and "warn" or "good")
				local loadText = U.power(node.actual) .. "／" .. U.power(node.limit)
				if node.overloaded then
					loadText = loadText .. string.format("（超載 %.0f%%）", (node.actual / node.limit) * 100)
				elseif node.nearLimit then
					loadText = loadText .. "（滿載超 " .. U.power(node.full - node.limit) .. "）"
				end
				card.row("　" .. node.port, loadText, loadTone, POWER)
			end
		end
		if pole.overloaded then
			local excess = math.max(0, pole.totalActual - pole.totalLimit)
			for _, node in ipairs(pole.nodes) do
				if node.overloaded then
					excess = math.max(excess, node.actual - node.limit)
				end
			end
			local fixHint = pole.isBattery and "請換高階電池或並聯多顆電池分流" or "請換高階電線桿或並聯分流"
			card.tip("單" .. kindLabel .. "吞吐量超載（超出 " .. U.power(excess) .. "），下游會缺電 → " .. fixHint, "bad")
		elseif pole.nearLimit then
			local fixHint = pole.isBattery and "建議提前換高階電池或並聯分流" or "建議提前換高階電線桿或分流"
			card.tip("下游全速運轉時此" .. kindLabel .. "將超載 → " .. fixHint, "warn")
		end
	elseif pf and pf.starvedByPole[info.model.id] then
		local badPole = pf.starvedByPole[info.model.id]
		local poleZh = db.machines[badPole.model.name] and db.machines[badPole.model.name].zh or badPole.model.name
		local limitLabel = badPole.nodeCount > 1 and "單接點上限 " or "最大吞吐量 "
		card.tip("上游 " .. poleZh .. " 吞吐量超載（" .. limitLabel .. U.power(badPole.perNodeLimit) .. "），可能導致本機缺電", "bad")
	end

	describeBatteries(db, card, net, used, watch)
	if detail and next(weather) then
		card.tip(countText(db, weather) .. " 隨天氣變動，用 Wiki 範圍估算", "dim")
	end
	if detail and next(open) then
		card.tip("發電量讀不到：" .. countText(db, open) .. "（可在「設定」填實測值）", "dim")
	end
	if detail and next(net.waiting) then
		card.tip("未計入耗電：" .. countText(db, net.waiting) .. "（沒有原料或耗電未知）", "dim")
	end
	if next(open) or used <= low or near(used, low) then
		return
	end
	if used <= high then
		card.tip("天氣差時可能不夠用，看電池增減判斷", "warn")
		return
	end
	local recipe = producerFor(db, net, POWER)
	if recipe then
		local count, usage = addCount(used - high, recipe.out[POWER])
		card.tip("電力" .. (next(weather) and "最多也還缺 " or "缺 ") .. U.power(used - high)
			.. (next(net.batteries) and "，電池會慢慢放完" or "") .. " → 加 " .. count .. " 台" .. machineTag(recipe) .. usage, "bad")
	end
end

local function describeMeters(card, item, nets, rate)
	for _, net in ipairs(nets) do
		for _, id in ipairs(U.sortedKeys(net.meters)) do
			local value = tonumber(net.meters[id].state)
			if value then
				card.row("流量計實測", rate(item, value), "good")
			end
		end
	end
end

local function describeMachine(db, live, info, opts, card)
	local rate = function(item, value)
		return Core.rateText(item, value, opts.perMinute)
	end
	local machine = db.machines[info.model.name]
	local short, over, blocked, hungry, stalled = {}, {}, {}, {}, {}
	local use, can, canAdd = 0, 0, math.huge

	for _, run in ipairs(info.runs) do
		use = use + run.use
		can = can + run.can
		local runStalled = run.can - run.use > 0.005 * run.share
		if #info.runs > 1 then
			local cycle = run.recipe.time / (run.speed or 1)
			local cycleText = (not run.recipe.ratioOnly and cycle > 0) and ("、" .. U.num(cycle) .. " 秒/次") or ""
			card.head("配方：" .. Core.recipeText(db, run.recipe) .. string.format("（估 %.0f%% 時間%s）", run.share * 100, cycleText))
		end
		if #run.inputs > 0 then
			card.head("輸入（目前／滿載）")
		end
		for _, input in ipairs(run.inputs) do
			local item, zh = input.item, db.items[input.item].zh
			local supply, demand = totals(input.nets, item, "supply"), totals(input.nets, item, "demand")
			local need = input.rate * run.share
			local lacking = #input.nets == 0 or (supply < demand and not near(supply, demand))
			local rowTone = lacking and (runStalled and #input.nets > 0 and "warn" or "bad") or "good"
			card.row(zh, rate(item, input.rate * run.use) .. "／" .. rate(item, need), rowTone, item)
			if #input.nets == 0 then
				canAdd = 0
				table.insert(short, zh)
				local recipe = db.byId[db.best[item] or ""]
				local text = input.open and "還沒接上" or "管線裡沒有"
				if recipe then
					local count, usage = addCount(need, recipe.out[item])
					text = text .. zh .. " → 需要 " .. count .. " 台" .. machineTag(recipe) .. usage
				else
					text = text .. zh
				end
				card.tip(text, "bad")
			else
				card.row("　管網", "供 " .. rate(item, supply) .. "｜需 " .. rate(item, demand), "dim")
				describeMeters(card, item, input.nets, rate)
				canAdd = math.min(canAdd, math.floor((supply - demand) / input.rate + 1e-4))
				if lacking then
					table.insert(short, zh)
					shortageTip(db, card, input.nets, item, demand - supply, rate)
				end
			end
		end

		if #run.outputs > 0 then
			card.head("輸出（目前／滿載）")
		end
		for _, output in ipairs(run.outputs) do
			local item, zh = output.item, db.items[output.item].zh
			local supply, demand = totals(output.nets, item, "supply"), totals(output.nets, item, "demand")
			local sinks, stored, eats = {}, false, false
			for _, net in ipairs(output.nets) do
				for id, model in pairs(net.sinks) do
					sinks[id] = model
				end
				stored = stored or next(net.tanks) ~= nil
				eats = eats or net.eaters[item] ~= nil
			end
			local gap = supply - demand
			local balanced = near(supply, demand)
			local sold = next(sinks) ~= nil
			card.row(zh, rate(item, output.rate * run.use) .. "／" .. rate(item, output.rate * run.share),
				(balanced or sold) and "good" or "warn", item)
			if not output.open then
				card.row("　管網", "供 " .. rate(item, supply) .. "｜需 " .. rate(item, demand), "dim")
				describeMeters(card, item, output.nets, rate)
			end
			local sale = Core.sellText(db, item, output.rate * run.use, true)
			if sale then
				card.row("　出售價", sale, "dim")
			end

			if sold and gap > 0 and not balanced then
				card.row("　其餘 " .. rate(item, gap), "→ " .. countText(db, sinks), "good")
			elseif gap > 0 and not balanced then
				table.insert(eats and over or blocked, zh)
				local extra = output.open and output.rate * run.share or gap
				for _, recipe in ipairs(consumerOptions(db, output.nets[1] or { eaters = {} }, item, opts.owned)) do
					local count, usage = addCount(extra, recipe.inp[item])
					card.tip(zh .. " 剩 " .. rate(item, extra) .. " → 可加 " .. count .. " 台" .. machineTag(recipe) .. usage, "warn")
				end
				local spare = math.floor(gap / (output.rate * run.share) + 1e-4)
				if eats and spare >= 1 and #run.outputs == 1 and not run.generator then
					card.tip("或少蓋 " .. spare .. " 台" .. machine.zh .. "也夠用", "dim")
				end
				if stored then
					card.tip("多的會先進儲槽，滿了才停", "dim")
				end
			elseif gap < 0 and not balanced and run.can - run.use > 0.005 * run.share then
				-- 需求是下游滿載時的量；本機被迫停下來，代表下游自己卡住了
				table.insert(stalled, zh)
				local eaters = {}
				for _, net in ipairs(output.nets) do
					for id, model in pairs(runModels(net.eaters[item])) do
						eaters[id] = model
					end
				end
				card.tip("下游的" .. countText(db, eaters) .. "停住了，檢查它的電線與產物去處", "warn")
			elseif gap < 0 and not balanced then
				table.insert(hungry, zh)
				-- 本機自己缺料時，多蓋只會分走同一份原料
				local count, usage = addCount(-gap, output.rate)
				if run.share - run.can > 0.005 * run.share then
					card.tip("下游還缺" .. zh .. " " .. rate(item, -gap) .. "，先把本機的原料補足", "warn")
				else
					card.tip("下游還缺" .. zh .. " " .. rate(item, -gap) .. " → 可加 " .. count .. " 台" .. machine.zh .. usage, "warn")
				end
			end
		end
	end

	if canAdd >= 1 and canAdd < math.huge and #over == 0 and #blocked == 0 and #stalled == 0 then
		card.tip("現有原料還夠再加 " .. canAdd .. " 台" .. machine.zh, "good")
	end

	local percent = string.format("%.0f%%", use * 100)
	local outputStalled = can - use > 0.005
	local shortNote = #short > 0 and string.format("（恢復後滿載仍缺%s，上限 %.0f%%）", table.concat(short, "、"), can * 100) or ""
	if #info.runs == 0 then
		card.verdict = "沒有原料，無法判斷配方"
		card.tip("把原料接到輸入口後就會顯示供需", "dim")
	elseif #blocked > 0 and (outputStalled or #short == 0) then
		card.verdict, card.tone = "產物無去處：" .. table.concat(blocked, "、") .. " 堵塞　利用率 " .. percent .. shortNote, "warn"
	elseif #stalled > 0 and (outputStalled or #short == 0) then
		card.verdict, card.tone = "下游停住：" .. table.concat(stalled, "、") .. " 送不出去　利用率 " .. percent .. shortNote, "warn"
	elseif #short > 0 then
		card.verdict, card.tone = "缺料：" .. table.concat(short, "、") .. "　利用率 " .. percent, "bad"
	elseif #over > 0 then
		card.verdict, card.tone = "未配平：" .. table.concat(over, "、") .. " 過剩　利用率 " .. percent, "warn"
	elseif #hungry > 0 then
		card.verdict, card.tone = "滿足不了下游：" .. table.concat(hungry, "、") .. "　利用率 " .. percent, "warn"
	else
		card.verdict, card.tone = "已配平　利用率 " .. percent, "good"
	end
	if outputStalled and #short > 0 and (#blocked > 0 or #stalled > 0) then
		card.tip("目前因下游堵塞停機，前方管線會積滿；待下游恢復後滿載才缺料", "dim")
	end

	local power, needsPower = 0, false
	for _, run in ipairs(info.runs) do
		power = power + run.recipe.power * run.use
		needsPower = needsPower or run.recipe.power > 0
	end
	if needsPower and info.powerNet and not isWired(live, info) then
		card.verdict, card.tone = "沒接電線，機器不會運作", "bad"
	end
	if info.powerNet then
		card.head("電力")
		if power ~= 0 then
			card.row("本機", (power > 0 and "耗電 " or "發電 ") .. U.power(math.abs(power)), power > 0 and "text" or "good", POWER)
		elseif info.generator then
			card.row("本機", "發電量未知，請到「設定」填實測值", "warn", POWER)
		end
		describePower(db, live, info, card, opts.watch)
	end

	if info.ambiguous then
		card.tip("※ 有原料相同的其他配方，這裡取第一個", "dim")
	end
	if info.model.upgraded then
		card.tip("※ 速度升級 ×" .. U.num(info.model.speed or 1) .. "（已計入運作時間）", "dim")
	end
	local noted = {}
	for _, run in ipairs(info.runs) do
		for _, note in ipairs(run.recipe.notes) do
			if not noted[note] and not (info.generator and run.recipe.power == 0) then
				noted[note] = true
				card.tip("※ " .. note, "dim")
			end
		end
	end
end

local function describeNet(db, live, info, opts, card)
	local rate = function(item, value)
		return Core.rateText(item, value, opts.perMinute)
	end
	local seen, value, any, unbalanced = {}, 0, false, false
	for _, port in ipairs(info.model.ports) do
		local net = port.pipe and live.netOf(info.model.id, port.name)
		if net and not seen[net] then
			seen[net] = true
			for _, item in ipairs(U.sortedKeys(net.supply)) do
				any = true
				local zh = db.items[item].zh
				local supply, demand = net.supply[item], net.demand[item] or 0
				local gap, sold = supply - demand, next(net.sinks) ~= nil
				local ok = near(supply, demand) or (sold and gap > 0)
				unbalanced = unbalanced or not ok
				card.row(zh, "供 " .. rate(item, supply) .. "｜需 " .. rate(item, demand), ok and "good" or gap > 0 and "warn" or "bad", item)
				card.row("　來源", countText(db, runModels(net.makers[item])), "dim")
				if net.eaters[item] then
					card.row("　去處", countText(db, runModels(net.eaters[item])), "dim")
				end
				if sold and gap > 0 then
					local extra = (net.made[item] or 0) - (net.used[item] or 0)
					value = value + extra * Core.sellPrice(db, item)
					card.row("　其餘 " .. rate(item, extra), "→ " .. countText(db, net.sinks), "good")
				elseif not ok and gap > 0 then
					for _, recipe in ipairs(consumerOptions(db, net, item, opts.owned)) do
						local count, usage = addCount(gap, recipe.inp[item])
						card.tip(zh .. " 剩 " .. rate(item, gap) .. " → 可加 " .. count .. " 台" .. machineTag(recipe) .. usage, "warn")
					end
				elseif not ok then
					shortageTip(db, card, { net }, item, -gap, rate)
				end
			end
			for _, id in ipairs(U.sortedKeys(net.meters)) do
				local reading = tonumber(net.meters[id].state)
				if reading then
					card.row("流量計實測", U.num(opts.perMinute and reading * 60 or reading) .. (opts.perMinute and "/分" or "/秒"), "good")
				end
			end
		end
	end
	if value > 0 then
		card.row("出售收入", "$" .. U.num(value * 60) .. "/分", "good")
	end
	if info.powerNet then
		local range = WEATHER_POWER[info.model.name]
		if range then
			card.row("本機發電", rangeText(range[1], range[2]), "good", POWER)
		end
		describePower(db, live, info, card, opts.watch, true)
		local pf = live.powerFlow
		local pole = pf and pf.poles[info.model.id]
		local net = info.powerNet
		local used = net.used[POWER] or 0
		local low, high, _, open = powerSupply(net)
		if pole and pole.overloaded then
			card.verdict, card.tone = (pole.isBattery and "電池" or "電桿") .. "吞吐量超載（下游缺電）", "bad"
		elseif not next(open) and used > high and not near(used, high) then
			card.verdict, card.tone = "電網發電不足（缺電）", "bad"
		elseif pole and pole.nearLimit then
			card.verdict, card.tone = (pole.isBattery and "電池" or "電桿") .. "滿載將超載", "warn"
		elseif not next(open) and used > low and not near(used, low) then
			card.verdict, card.tone = "天氣差時可能缺電", "warn"
		else
			card.verdict, card.tone = "電網正常", "good"
		end
	end
	if any then
		card.verdict, card.tone = unbalanced and "未配平" or "已配平", unbalanced and "warn" or "good"
	elseif not info.powerNet then
		card.verdict = "沒有東西流過這裡"
	end
	if info.model.transport and info.model.category ~= "Tanks" and live.flow then
		for _, port in ipairs(info.model.ports) do
			if port.pipe then
				local key = portKey(info.model.id, port.name)
				if (live.flow.inDeg[key] or 0) > 0 and (live.flow.outDeg[key] or 0) == 0 and not live.flow.reached[key] then
					card.verdict, card.tone = "管線死路：箭頭有進無出", "bad"
					card.tip("這根管線只有箭頭指進來、沒有往外流，請檢查箭頭方向是否放反或相撞", "bad")
					break
				end
			end
		end
	end
end


-- ═══════════════════════════════════════════════════════════════
--  6. 研究點衰減
-- ═══════════════════════════════════════════════════════════════

--[[
	衰減公式取自遊戲「研究追蹤面板」；速度與上限只有伺服器有，公式出自 Industrialist Wiki。
	研究站1 已用遊戲內每秒增量核對過（4、5、7、8 台都吻合），2–4 級沒有實測過。
	研究點只要超過上限就會衰減，和站數無關，花掉研究點就會恢復。
]]
local Research = {}

local STATION_TIER = { ResearchStation1 = 1, ResearchStation2 = 2, ResearchStation3 = 3, ResearchStation4 = 0, ResearchTrackingPanel = 0 }
local TIER_NAME = { "ResearchStation1", "ResearchStation2", "ResearchStation3", "ResearchStation4" }
-- 平均售價 600 是遊戲計算 3、4 級上限的基準價
local PRICE_BASE = 600
local SAME_ITEM_FACTOR = 0.7
local PRACTICAL_EFFICIENCY = 0.1

local function log2(x)
	return math.log(x) / math.log(2)
end

local function capFactor(price)
	local ratio = price / PRICE_BASE
	return ratio >= 1 and log2(ratio) / 2 + 1 or log2(ratio + 1)
end

function Research.cap(tier, count, factor)
	if count == 0 then
		return 0
	elseif tier == 1 then
		return 200 * log2(count + 1)
	elseif tier == 2 then
		return 2000 * log2(count + 1)
	elseif tier == 3 then
		return 16500 * (log2(factor + 1) + factor)
	end
	return 150000 * (log2(factor + 1) + factor ^ 0.9)
end

function Research.speed(tier, count, value)
	return tier == 1 and math.sqrt(count) or 2 * value ^ 0.6
end

function Research.efficiency(tier, cap, rp)
	local over = math.max(rp / cap, 1)
	return 10 ^ (1 - (tier == 4 and math.sqrt(over) or over))
end

-- 輸入管網可能混著多種物品，依供應量加權平均
local function inputValue(db, live, model)
	local total, prices, ports, names = 0, 0, 0, {}
	for _, port in ipairs(model.ports) do
		if port.pipe and port.input then
			local sum, value, price = 0, 0, 0
			local mixed = {}
			for item, rate in pairs(live.netOf(model.id, port.name).supply) do
				sum = sum + rate
				value = value + rate * db.items[item].research
				price = price + rate * db.items[item].price
				table.insert(mixed, item)
			end
			table.sort(mixed)
			ports = ports + 1
			table.insert(names, table.concat(mixed, "\n"))
			if sum > 0 then
				total, prices = total + value / sum, prices + price / sum
			end
		end
	end
	if #names == 2 and names[1] == names[2] then
		total = total * SAME_ITEM_FACTOR
	end
	return total, ports > 0 and prices / ports or 0, names
end

-- active(id) 回傳這座研究站最近有沒有在運作
function Research.collect(db, live, active)
	local tiers = {}
	for tier = 1, 4 do
		tiers[tier] = { tier = tier, built = 0, count = 0, value = 0, factor = 0, items = {} }
	end
	for id, model in pairs(live.snap.models) do
		local tier = STATION_TIER[model.name]
		if tier and tier > 0 then
			local group = tiers[tier == 3 and model.paired and 4 or tier]
			group.built = group.built + 1
			if active(id) then
				group.count = group.count + 1
				if tier > 1 then
					local value, price, names = inputValue(db, live, model)
					group.value = group.value + value
					group.factor = group.factor + capFactor(price) * (model.logic and 2 or 1)
					for _, name in ipairs(names) do
						for item in string.gmatch(name, "[^\n]+") do
							group.items[item] = true
						end
					end
				end
			end
		end
	end
	local state = {}
	for tier = 1, 4 do
		local group = tiers[tier]
		group.cap = Research.cap(tier, group.count, group.factor)
		group.speed = group.count > 0 and Research.speed(tier, group.count, group.value) or 0
		if group.built > 0 then
			table.insert(state, group)
		end
	end
	return state
end

function Research.fullSpeed(state)
	local sum = 0
	for _, group in ipairs(state) do
		sum = sum + group.speed
	end
	return sum
end

function Research.speedAt(state, rp)
	local sum = 0
	for _, group in ipairs(state) do
		if group.speed > 0 and group.cap > 0 then
			sum = sum + group.speed * Research.efficiency(group.tier, group.cap, rp)
		end
	end
	return sum
end

-- 和遊戲面板相同：總速度掉到一成的研究點數，再往上幾乎沒有進展
function Research.practicalLimit(state)
	local goal, high = Research.fullSpeed(state) * PRACTICAL_EFFICIENCY, 0
	for _, group in ipairs(state) do
		high = math.max(high, group.cap * 4)
	end
	local low = 0
	for _ = 1, 50 do
		local middle = (low + high) / 2
		if Research.speedAt(state, middle) > goal then
			low = middle
		else
			high = middle
		end
	end
	return low
end

-- 從 from 累積到 to 要幾秒；速度隨研究點遞減，分段累加
function Research.eta(state, from, to, factor)
	local steps, seconds = 200, 0
	local width = (to - from) / steps
	for index = 1, steps do
		local speed = Research.speedAt(state, from + (index - 0.5) * width) * factor
		if speed <= 0 then
			return math.huge
		end
		seconds = seconds + width / speed
	end
	return seconds
end

local function speedText(value)
	return "+" .. (value >= 1 and U.num(value) or value >= 0.0001 and string.format("%.4f", value) or "0") .. " RP/s"
end

local function percentText(value)
	return value >= 0.0995 and string.format("%.0f%%", value * 100) or value >= 0.001 and string.format("%.1f%%", value * 100) or "低於 0.1%"
end

local function durationText(seconds)
	if seconds < 60 then
		return string.format("約 %.0f 秒", math.max(1, seconds))
	elseif seconds < 3600 then
		return string.format("約 %.0f 分", seconds / 60)
	elseif seconds < 360000 then
		return string.format("約 %.1f 小時", seconds / 3600)
	end
	return "100 小時以上"
end

-- 目前產線供應的固體裡，研究值最高的一種
local function bestFeed(db, live)
	local best
	for _, net in pairs(live.nets) do
		for item in pairs(net.supply) do
			local info = db.items[item]
			if not info.liquid and not info.power and info.research > 0
				and (not best or info.research > best.research or info.research == best.research and item < best.name) then
				best = info
			end
		end
	end
	return best
end

local function describeUpgrade(db, live, state, rp, card)
	local top = state[#state]
	for _, group in ipairs(state) do
		top = group.count > 0 and group or top
	end
	local zh = db.machines[TIER_NAME[top.tier]].zh
	if top.tier <= 2 then
		local base = top.tier == 1 and 200 or 2000
		local more = math.ceil(2 ^ (rp / base) - 1 - 1e-6) - top.count
		if more <= top.count + 5 then
			card.tip("再加 " .. more .. " 台" .. zh .. " → 上限提高到 " .. U.comma(Research.cap(top.tier, top.count + more)) .. " RP，恢復全速", "good")
		else
			card.tip("只加" .. zh .. "要再 " .. U.comma(more) .. " 台才夠，不划算", "dim")
		end
	end
	if top.tier == 1 then
		local station = db.machines.ResearchStation2
		if station.locked then
			card.tip("升級：" .. station.zh .. "（" .. station.lockNote .. "）", "warn")
			return
		end
		local count = math.max(1, math.ceil(2 ^ (rp / 2000) - 1 - 1e-6))
		local feed = bestFeed(db, live)
		card.tip("改蓋 " .. count .. " 台" .. station.zh .. " → 上限 " .. U.comma(Research.cap(2, count)) .. " RP，現在就能全速"
			.. (feed and "；餵" .. feed.zh .. "約 " .. speedText(Research.speed(2, count, count * feed.research)) or ""), "good")
	elseif top.tier == 2 or top.tier == 3 then
		local station = db.machines[TIER_NAME[top.tier + 1]]
		card.tip("升級：" .. station.zh .. "上限更高" .. (station.locked and "（" .. station.lockNote .. "）" or "（已解鎖）"), station.locked and "warn" or "good")
		if top.tier == 3 then
			card.tip("換成售價更高的原料也能提高上限（兩種原料平均 $" .. PRICE_BASE .. " 以上更有效）", "dim")
		end
	else
		card.tip("換成售價更高的原料，或接上邏輯解題，都能提高上限", "dim")
	end
end

local function describeTech(db, state, research, factor, card)
	local open = Tech.open(research.tech, research.ctx)
	local ready, waiting = {}, nil
	for _, entry in ipairs(open) do
		if entry.ready then
			table.insert(ready, entry)
		elseif #entry.lack == 0 then
			waiting = waiting or entry
		end
	end
	if #ready == 0 and not waiting then
		return
	end
	card.head("科技" .. (#ready > 0 and "（現在有 " .. #ready .. " 項可解鎖，花掉就能降低衰減）" or ""))
	-- 由貴到便宜：一次花掉越多研究點，效率恢復越快
	for index = #ready, math.max(1, #ready - 2), -1 do
		card.row(Tech.title(db, ready[index].node), U.comma(ready[index].node.price) .. " RP　可解鎖", "good")
	end
	if waiting then
		local seconds = Research.eta(state, research.ctx.rp, waiting.node.price, factor)
		card.row(Tech.title(db, waiting.node), U.comma(waiting.node.price) .. " RP　" .. durationText(seconds), seconds > 36000 and "bad" or "warn")
	end
end

-- research = { tech, ctx, measured = 每秒實測或 nil, active = function(id), duty = function(id) → 0–1 或 nil }
local function describeResearch(db, live, info, opts, card)
	local research = opts.research
	local rp = research.ctx.rp
	local state = Research.collect(db, live, research.active)
	local full, now = Research.fullSpeed(state), Research.speedAt(state, rp)
	local tier = STATION_TIER[info.model.name]
	card.subtitle = "目前 " .. U.comma(rp) .. " RP"

	if full == 0 then
		card.verdict, card.tone = #state == 0 and "沒有研究站" or "研究站都沒有在運作", "bad"
		card.tip(#state == 0 and "蓋一台研究站才會產生研究點" or "檢查供電" .. (tier == 1 and "" or "與原料"), "bad")
	else
		local efficiency = now / full
		local decayed = efficiency < 0.9995
		card.verdict = decayed and "衰減中　效率只剩 " .. percentText(efficiency) or "沒有衰減　效率 100%"
		card.tone = not decayed and "good" or efficiency >= PRACTICAL_EFFICIENCY and "warn" or "bad"

		card.head("研究速度")
		card.row("沒有衰減時", speedText(full), "text")
		card.row("衰減後", speedText(now), card.tone)
		card.row("實測", research.measured and speedText(research.measured) or "量測中", "text")

		card.head("上限（超過就開始衰減）")
		local highest = 0
		for _, group in ipairs(state) do
			highest = math.max(highest, group.cap)
			card.row(db.machines[TIER_NAME[group.tier]].zh .. " ×" .. group.count,
				group.count == 0 and "沒有運作" or U.comma(group.cap) .. " RP　效率 " .. percentText(Research.efficiency(group.tier, group.cap, rp)),
				group.count > 0 and rp <= group.cap and "good" or "bad")
		end
		card.row("剩一成的位置", U.comma(Research.practicalLimit(state)) .. " RP", "text")

		-- 衛星碟加成與供電不穩都反映在實測值，用實測比例修正預估時間
		local factor = research.measured and now > 0 and research.measured > 0 and research.measured / now or 1
		if rp > highest then
			card.tip("花掉 " .. U.comma(math.ceil(rp - highest)) .. " RP 就恢復全速", "warn")
			describeUpgrade(db, live, state, rp, card)
		else
			card.tip("還能全速累積 " .. U.comma(highest - rp) .. " RP，" .. durationText(Research.eta(state, rp, highest, factor)) .. "後開始衰減", "good")
		end
		describeTech(db, state, research, factor, card)
	end

	if tier and tier > 1 then
		local value, price, names = inputValue(db, live, info.model)
		card.head("這座研究站的原料")
		for _, name in ipairs(names) do
			for item in string.gmatch(name == "" and "-" or name, "[^\n]+") do
				local entry = db.items[item]
				card.row(entry and entry.zh or "沒有原料", entry and "研究值 " .. U.num(entry.research) or "－", entry and entry.research > 0 and "text" or "bad", entry and item)
			end
		end
		if tier == 3 and value > 0 then
			card.row("平均售價", "$" .. U.num(price), price >= PRICE_BASE and "good" or "warn")
		end
	end
	for _, group in ipairs(state) do
		if group.tier > 1 then
			card.tip("※ 研究站2 以上的公式出自 Wiki，未實測，以「實測」為準", "dim")
			break
		end
	end

	local duty = tier and tier > 0 and research.duty(info.model.id)
	if duty and duty > 0 and duty < 0.95 then
		local full2 = false
		for _, battery in pairs(info.powerNet and info.powerNet.batteries or {}) do
			local charge, size = string.match(battery.state or "", "^(%d+):(%d+)$")
			full2 = full2 or charge ~= nil and tonumber(charge) >= tonumber(size) * 0.995
		end
		card.tip(string.format("這台只有 %.0f%% 的時間在運作，", duty * 100)
			.. (tier > 1 and "檢查原料與供電" or full2 and "但電池是滿的，可能是電線或電線桿的傳輸量不夠" or "供電可能不足"), "bad")
	end
	if info.powerNet then
		card.head("電力")
		describePower(db, live, info, card, opts.watch)
	end
end

-- opts = { perMinute, owned = {[機器]=台數}, watch = function(電池id, 電量) → 每秒變化 或 nil }
function Live.describe(db, live, id, opts)
	local info = live.byModel[id]
	local machine = info and db.machines[info.model.name]
	if not machine then
		return nil
	end
	local subtitle = ""
	if #info.runs == 1 then
		local run = info.runs[1]
		local cycle = run.recipe.time / (run.speed or 1)
		subtitle = Core.recipeText(db, run.recipe)
		if not run.recipe.ratioOnly and cycle > 0 then
			subtitle = subtitle .. "（運作時間 " .. U.num(cycle) .. " 秒/次）"
		end
	elseif #info.runs > 1 then
		subtitle = "同時送來多種原料，共 " .. #info.runs .. " 種配方"
	end
	local card = newCard(machine.zh, subtitle)
	if STATION_TIER[info.model.name] then
		describeResearch(db, live, info, opts, card)
	elseif info.fed ~= nil then
		if info.model.state then
			card.status = IDLE_STATE[info.model.state] and "此刻：待機" or "此刻：運作中"
		end
		describeMachine(db, live, info, opts, card)
	else
		describeNet(db, live, info, opts, card)
	end
	return card
end

-- 依左側選定的流程圖檢查場上對應的連通產線（支援多份複製產線獨立檢測，無 30 台截斷上限）
function Live.audit(db, live, result, plan)
	local targetMachines, targetRecipes, plannedCounts = {}, {}, {}
	for _, node in ipairs(result and result.nodes or {}) do
		local name = node.recipe and node.recipe.machine and node.recipe.machine.name
		if name then
			targetMachines[name] = true
			plannedCounts[name] = (plannedCounts[name] or 0) + (node.whole or 0)
		end
		if node.recipe and node.recipe.id then
			targetRecipes[node.recipe.id] = true
		end
	end

	local baseMachine = nil
	if plan and plan.base then
		if plan.base.kind == "machine" and db.byId[plan.base.recipe] then
			baseMachine = db.byId[plan.base.recipe].machine.name
		end
	end

	local function idLess(a, b)
		local na, nb = tonumber(a), tonumber(b)
		if na and nb and na ~= nb then
			return na < nb
		end
		return tostring(a) < tostring(b)
	end

	-- 建立無向管線鄰接表，將場上建物分成獨立的連通產線元件
	local adj = {}
	for _, link in ipairs(live.snap.links) do
		local a, b = link[1], link[3]
		local ma, mb = live.snap.models[a], live.snap.models[b]
		if ma and mb then
			local isPipe = false
			for _, port in ipairs(ma.ports) do
				if port.name == link[2] then
					isPipe = port.pipe
					break
				end
			end
			if isPipe then
				adj[a] = adj[a] or {}
				adj[b] = adj[b] or {}
				table.insert(adj[a], b)
				table.insert(adj[b], a)
			end
		end
	end

	local allIds = U.sortedKeys(live.snap.models)
	table.sort(allIds, idLess)

	local visited = {}
	local scope = {}
	local matchedGroupCount = 0

	for _, startId in ipairs(allIds) do
		if not visited[startId] then
			local comp = {}
			local queue = { startId }
			visited[startId] = true
			local head = 1
			while head <= #queue do
				local cur = queue[head]
				head = head + 1
				table.insert(comp, cur)
				for _, nxt in ipairs(adj[cur] or {}) do
					if live.snap.models[nxt] and not visited[nxt] then
						visited[nxt] = true
						table.insert(queue, nxt)
					end
				end
			end

			-- 判斷這個連通元件是否屬於目前選擇的流程圖
			local recipeHits, otherRecipeHits = 0, 0
			local targetMachineCount, totalMachineCount = 0, 0
			local hasBaseMachine = false

			for _, cid in ipairs(comp) do
				local info = live.byModel[cid]
				local model = info and info.model
				if model and not model.transport and db.machines[model.name] then
					totalMachineCount = totalMachineCount + 1
					if targetMachines[model.name] then
						targetMachineCount = targetMachineCount + 1
						if model.name == baseMachine then
							hasBaseMachine = true
						end
					end
					for _, run in ipairs(info.runs) do
						if targetRecipes[run.recipe.id] then
							recipeHits = recipeHits + 1
						else
							otherRecipeHits = otherRecipeHits + 1
						end
					end
				end
			end

			local belongs = false
			if targetMachineCount > 0 then
				if recipeHits > 0 then
					belongs = true
				elseif hasBaseMachine and otherRecipeHits == 0 then
					belongs = true
				elseif otherRecipeHits == 0 and (targetMachineCount * 2 >= totalMachineCount) then
					belongs = true
				end
			end

			if belongs then
				matchedGroupCount = matchedGroupCount + 1
				for _, cid in ipairs(comp) do
					scope[cid] = true
				end
			end
		end
	end

	local scopeIds = U.sortedKeys(scope)
	table.sort(scopeIds, idLess)

	local flow = live.flow or { reached = {}, inDeg = {}, outDeg = {} }
	local pf = live.powerFlow
	local issueMarks, okMarks = {}, {}
	local counts = {
		deadPipe = 0, deadOut = 0, noPower = 0, noInput = 0,
		stalled = 0, short = 0, powerShort = 0, poleOverload = 0, batteryOverload = 0, poleLimit = 0,
	}
	local builtCounts = {}
	local relatedPoles = {}
	local weatherPowerRisk = false

	-- 檢查某個電網是否處於發電不足狀態
	local netPowerState = {}
	local function getNetPowerState(net)
		if not net then return "ok" end
		if netPowerState[net] then return netPowerState[net] end
		local used = net.used[POWER] or 0
		local low, high, _, open = powerSupply(net)
		local st = "ok"
		if not next(open) and used > 0 then
			if used > high and not near(used, high) then
				st = "short"
			elseif used > low and not near(used, low) then
				st = "weather"
			end
		end
		netPowerState[net] = st
		return st
	end

	local function pushMark(list, model, level, priority, reason)
		if model and model.instance then
			table.insert(list, { id = model.id, instance = model.instance, level = level, priority = priority, reason = reason })
		end
	end

	for _, id in ipairs(scopeIds) do
		local info = live.byModel[id]
		local model = info and info.model
		if model and model.instance then
			if model.transport then
				if model.category ~= "Tanks" then
					for _, port in ipairs(model.ports) do
						if port.pipe then
							local key = portKey(id, port.name)
							if (flow.inDeg[key] or 0) > 0 and (flow.outDeg[key] or 0) == 0 and not flow.reached[key] then
								counts.deadPipe = counts.deadPipe + 1
								pushMark(issueMarks, model, "bad", 1, "管線死路／箭頭相撞")
								break
							end
						end
					end
				end
			elseif not model.transport and db.machines[model.name] then
				builtCounts[model.name] = (builtCounts[model.name] or 0) + 1
				if pf and pf.upstreamPoles[id] then
					for poleId in pairs(pf.upstreamPoles[id]) do
						relatedPoles[poleId] = true
					end
				end

				local level, priority, reason = nil, 99, nil
				local function flag(lv, pr, rs)
					if pr < priority then
						level, priority, reason = lv, pr, rs
					end
				end

				if info.fed ~= nil then
					local needsPower, use, can = false, 0, 0
					for _, run in ipairs(info.runs) do
						needsPower = needsPower or run.recipe.power > 0
						use = use + run.use
						can = can + run.can
					end

					if needsPower and info.powerNet and not isWired(live, info) then
						counts.noPower = counts.noPower + 1
						flag("bad", 2, "未接電線")
					else
						if needsPower and info.powerNet then
							local pState = getNetPowerState(info.powerNet)
							if pState == "short" then
								counts.powerShort = counts.powerShort + 1
								flag("bad", 2, "電網發電不足缺電")
							elseif pState == "weather" then
								weatherPowerRisk = true
							end
							if pf and pf.starvedByPole[id] then
								counts.poleLimit = counts.poleLimit + 1
								flag("warn", 3, "上游電桿超載導致缺電")
							end
						end

						if #info.runs == 0 then
							counts.noInput = counts.noInput + 1
							flag("bad", 2, "沒有原料")
						else
							local hasNoInput, hasDeadOut, hasShort, hasStalled = false, false, false, false
							for _, run in ipairs(info.runs) do
								for _, input in ipairs(run.inputs) do
									if #input.nets == 0 then
										hasNoInput = true
									else
										local supply, demand = totals(input.nets, input.item, "supply"), totals(input.nets, input.item, "demand")
										if supply < demand and not near(supply, demand) then
											hasShort = true
										end
									end
								end
								for _, output in ipairs(run.outputs) do
									if not output.open then
										local hasExit = false
										for _, net in ipairs(output.nets) do
											if next(net.sinks) or next(net.tanks) or net.eaters[output.item] then
												hasExit = true
												break
											end
										end
										if not hasExit then
											hasDeadOut = true
										end
									elseif #output.nets > 0 then
										hasStalled = true
									end
								end
							end
							if can - use > 0.005 then
								hasStalled = true
							end
							if hasNoInput then
								counts.noInput = counts.noInput + 1
								flag("bad", 2, "缺少輸入管線")
							elseif hasDeadOut then
								counts.deadOut = counts.deadOut + 1
								flag("bad", 2, "輸出流向死路")
							elseif hasStalled then
								counts.stalled = counts.stalled + 1
								flag("warn", 3, "下游停住或無去處")
							elseif hasShort then
								counts.short = counts.short + 1
								flag("warn", 3, "原料不足未配平")
							end
						end
					end
				else
					-- 無固定配方的目標機器（如太陽能板、風力發電機、樹木等）：檢查接電或接管
					if info.powerNet and not isWired(live, info) then
						counts.noPower = counts.noPower + 1
						flag("bad", 2, "未接電線")
					end
				end

				if level then
					pushMark(issueMarks, model, level, priority, reason)
				else
					pushMark(okMarks, model, "good", 10, "正常")
				end
			end
		end
	end

	-- 檢查替本產線供電的上游電線桿與電池：單接點／單設備最大吞吐量超載直接亮紅光（滿載將超載亮黃光）
	if pf then
		local poleIds = U.sortedKeys(relatedPoles)
		table.sort(poleIds, idLess)
		for _, poleId in ipairs(poleIds) do
			local pole = pf.poles[poleId]
			if pole and pole.model and pole.model.instance then
				local kind = pole.isBattery and "電池" or "電桿"
				if pole.overloaded then
					if pole.isBattery then
						counts.batteryOverload = counts.batteryOverload + 1
					else
						counts.poleOverload = counts.poleOverload + 1
					end
					pushMark(issueMarks, pole.model, "bad", 1, "單" .. kind .. "吞吐量超載")
				elseif pole.nearLimit then
					if pole.isBattery then
						counts.batteryOverload = counts.batteryOverload + 1
					else
						counts.poleOverload = counts.poleOverload + 1
					end
					pushMark(issueMarks, pole.model, "warn", 3, kind .. "滿載將超載")
				end
			end
		end
	end

	-- 檢查規劃產線台數是否少蓋（僅作摘要提醒）
	local missingParts = {}
	for _, name in ipairs(U.sortedKeys(plannedCounts)) do
		local want, have = plannedCounts[name], builtCounts[name] or 0
		if have < want then
			local zh = db.machines[name] and db.machines[name].zh or name
			table.insert(missingParts, zh .. " 少 " .. (want - have) .. " 台")
		end
	end

	-- 確定性排序：異常優先（紅 → 黃），再依機器 ID 升序，最後附加全部正常機器（綠）
	-- 這樣無論場上有幾份複製產線，原本正常的永遠穩亮綠光、不會因另一份異常而亂跳
	table.sort(issueMarks, function(a, b)
		if a.priority ~= b.priority then
			return a.priority < b.priority
		end
		return idLess(a.id, b.id)
	end)
	table.sort(okMarks, function(a, b)
		return idLess(a.id, b.id)
	end)

	local marks = {}
	for _, m in ipairs(issueMarks) do
		table.insert(marks, m)
	end
	for _, m in ipairs(okMarks) do
		table.insert(marks, m)
	end

	local totalIssues = #issueMarks
	local totalOk = #okMarks
	if totalIssues == 0 and totalOk == 0 then
		return {}, "場上找不到符合此流程圖的已放置產線機器", false
	end

	if totalIssues == 0 then
		local summary = string.format("檢測通過（%d 組產線，%d 台全正常）", matchedGroupCount, totalOk)
			.. (weatherPowerRisk and "｜⚠ 天氣差時電網可能缺電" or "")
			.. (#missingParts > 0 and ("；單份差額：" .. table.concat(missingParts, "、")) or "")
		return marks, summary, true
	end

	local details = {}
	if counts.poleOverload > 0 then table.insert(details, "電桿超載 " .. counts.poleOverload) end
	if counts.batteryOverload > 0 then table.insert(details, "電池超載 " .. counts.batteryOverload) end
	if counts.powerShort > 0 then table.insert(details, "電網缺電 " .. counts.powerShort) end
	if counts.poleLimit > 0 then table.insert(details, "輸電限流缺電 " .. counts.poleLimit) end
	if counts.deadPipe > 0 then table.insert(details, "管線死路 " .. counts.deadPipe) end
	if counts.deadOut > 0 then table.insert(details, "輸出進死路 " .. counts.deadOut) end
	if counts.noPower > 0 then table.insert(details, "沒接電 " .. counts.noPower) end
	if counts.noInput > 0 then table.insert(details, "沒接原料 " .. counts.noInput) end
	if counts.stalled > 0 then table.insert(details, "下游停住 " .. counts.stalled) end
	if counts.short > 0 then table.insert(details, "缺料 " .. counts.short) end
	local summary = string.format(
		"發現 %d 處異常（%s），正常 %d 台｜紅=錯 黃=警 綠=正常",
		totalIssues, table.concat(details, "、"), totalOk
	)
	return marks, summary, false
end

-- ═══════════════════════════════════════════════════════════════
--  7. 從遊戲讀取配方、物品、翻譯與已放置的機器
-- ═══════════════════════════════════════════════════════════════

local Game = {}

local function sampleCurve(formula, tpl)
	local curve = { time = {}, inputs = {}, outputs = {} }
	local function sampleSide(entries, target, temperature)
		for index, entry in ipairs(entries) do
			if entry[1] ~= "Steam" then
				target[index] = target[index] or {}
				target[index][temperature] = formula.ProduceFunc(temperature, entry[2])
			end
		end
	end
	for temperature = 100, 400 do
		local time, steam = formula.Func(temperature)
		curve.time[temperature] = time
		if steam then
			curve.steam = curve.steam or {}
			curve.steam[temperature] = steam
		end
		if formula.ProduceFunc then
			sampleSide(tpl.inputs, curve.inputs, temperature)
			sampleSide(tpl.outputs, curve.outputs, temperature)
		end
	end
	return curve
end

local function readEntries(entries)
	local out = {}
	for _, entry in ipairs(entries or {}) do
		local item = entry[1]
		table.insert(out, { type(item) == "table" and item.DisplayName or tostring(item), entry[2] })
	end
	return out
end


-- 科技樹由遊戲的研究介面向伺服器取得後存在模組裡，解鎖時也由它更新；這裡只讀現成的表
local function loadTech(translate)
	local gui = LocalPlayer:FindFirstChild("PlayerGui")
	for _, name in ipairs({ "Research", "Frame", "NewResearch", "ResearchTree" }) do
		gui = gui and gui:FindFirstChild(name)
	end
	if not gui then
		return nil
	end
	local source = require(gui)
	local deadline = os.clock() + 10
	while next(source._Tree) == nil and os.clock() < deadline do
		task.wait(0.2)
	end
	local tech = { nodes = {}, byMachine = {} }
	for name, node in pairs(source._Tree) do
		tech.nodes[name] = {
			name = name, gameZh = translate(name), price = node.price, diff = node.difficultyLock,
			-- dependecies 是遊戲原始碼的拼字
			requires = node.dependecies, items = node.itemRequirements or {}, unlocks = node.unlocks or {},
			unlocked = node.unlocked, source = node,
		}
		for _, machine in ipairs(node.unlocks or {}) do
			tech.byMachine[machine] = name
		end
	end
	return next(tech.nodes) and tech or nil
end

function Game.loadRaw()
	local raw = { items = {}, machines = {} }

	local okTranslator, translator = pcall(function()
		return LocalizationService:GetTranslatorForPlayerAsync(LocalPlayer)
	end)
	local function translate(text)
		if okTranslator and translator then
			local ok, result = pcall(function()
				return translator:Translate(game, text)
			end)
			if ok and type(result) == "string" and result ~= "" then
				return result
			end
		end
		return text
	end

	for _, item in pairs(require(ReplicatedStorage.Modules.Enums.Items)) do
		if type(item) == "table" and type(item.DisplayName) == "string" and item.DisplayName ~= "" and item.DisplayName ~= "None" then
			raw.items[item.DisplayName] = {
				name = item.DisplayName,
				gameZh = translate(item.DisplayName),
				liquid = item.IsLiquid == true,
				price = (tonumber(item.Price) or 0) * PRICE_FACTOR,
				icon = item.Icon,
				-- 配方書的研究值：沒寫是 1，0 以下代表不能研究
				research = math.max(0, tonumber(item.RPMultiplier) or 1),
			}
		end
	end

	for _, category in ipairs(ReplicatedStorage.PlacementSystem.Buildings:GetChildren()) do
		for _, model in ipairs(category:GetChildren()) do
			local shopModule = model:FindFirstChild("Shop")
			if shopModule then
				local shop = require(shopModule)
				local machine = {
					name = model.Name,
					gameZh = translate((string.gsub(model.Name, "(%l)(%u)", "%1 %2"))),
					category = category.Name,
					price = tonumber(shop.price) or 0,
					tier = model:GetAttribute("Tier") or 0,
					model = model,
					disabled = model:GetAttribute("Disabled") == true,
					recipes = {},
				}
				for _, recipe in ipairs(shop.recipes or {}) do
					local tpl = {
						time = recipe.ProductionTime,
						power = recipe.PowerUsage,
						inputs = readEntries(recipe.Ingredients),
						outputs = readEntries(recipe.Production),
					}
					if recipe.Formula then
						tpl.curve = sampleCurve(recipe.Formula, tpl)
					end
					table.insert(machine.recipes, tpl)
				end
				table.insert(raw.machines, machine)
			end
		end
	end
	local okTech, tech = pcall(loadTech, translate)
	raw.tech = okTech and tech or { nodes = {}, byMachine = {} }
	if not okTech or not tech then
		warn("[產線規劃] 讀不到科技樹，只能顯示機器是否解鎖：" .. tostring(tech))
	end
	return raw
end

-- 呼叫遊戲模組的執行緒會失去操作 gethui 介面的權限，所以資料在獨立執行緒讀完再交回來
function Game.loadIsolated()
	local state = {}
	task.spawn(function()
		state.ok, state.value = pcall(Game.loadRaw)
		state.done = true
	end)
	while not state.done do
		task.wait()
	end
	if not state.ok then
		error("讀取遊戲配方失敗：" .. tostring(state.value), 0)
	end
	return state.value
end

function Game.ownedCounts()
	local counts = {}
	local plots = workspace:FindFirstChild("Plots")
	for _, folder in ipairs(plots and plots:GetChildren() or {}) do
		for _, model in ipairs(folder:IsA("Folder") and folder:GetChildren() or {}) do
			local name = model:GetAttribute("Name")
			if name then
				counts[name] = (counts[name] or 0) + 1
			end
		end
	end
	return counts
end

-- 只讀取建物屬性與連線箭頭，不呼叫遊戲模組
function Game.snapshot()
	local snap = { models = {}, links = {} }
	for _, folder in ipairs(Game.plotFolders()) do
		for _, object in ipairs(folder:GetChildren()) do
			local name = object:GetAttribute("Name")
			if name then
				local upgrades = object:FindFirstChild("Upgrades")
				local speed = upgrades and upgrades:FindFirstChild("Speed")
				local speedVal = speed and tonumber(speed.Value) or 1
				if speedVal <= 0 then
					speedVal = 1
				end
				local model = {
					id = object.Name, name = name, category = folder.Name, ports = {},
					instance = object,
					stateValue = object:FindFirstChild("State"),
					speed = speedVal,
					upgraded = speedVal ~= 1,
				}
				if name == "ResearchStation3" then
					model.neighbor = object:FindFirstChild("Neighbor", true)
					model.logicBuff = object:FindFirstChild("LogicBuff", true)
				end
				for _, part in ipairs(object:GetChildren()) do
					local isPipe = part:GetAttribute("IsPipeNode")
					if isPipe ~= nil then
						table.insert(model.ports, {
							name = part.Name, pipe = isPipe,
							input = part:GetAttribute("Input") == true, output = part:GetAttribute("Output") == true,
							liquid = part:GetAttribute("IsLiquid") == true,
							flow = (tonumber(part:GetAttribute("Flowrate")) or 0) * 6,
							cap = tonumber(part:GetAttribute("Capacity")) or 0,
							tip = part:GetAttribute("Tip") or "", use = part:GetAttribute("Support1"),
						})
						-- 遊戲用 ArrowBody<目標編號><目標接口> 標示這個接口流向哪裡
						for _, arrow in ipairs(part:GetChildren()) do
							local target, port = string.match(arrow.Name, "^ArrowBody(%d+)(.+)$")
							if target then
								table.insert(snap.links, { object.Name, part.Name, target, port })
							end
						end
					end
				end
				snap.models[object.Name] = model
			end
		end
	end
	return snap
end

function Game.readStates(snap)
	for _, model in pairs(snap.models) do
		model.state = model.stateValue and tostring(model.stateValue.Value) or nil
		-- 研究站3 旁邊接了研究站4 就改用 4 級的算法；邏輯解題成功期間 LogicBuff 大於 0
		model.paired = model.neighbor ~= nil and model.neighbor.Value ~= nil
		model.logic = model.logicBuff ~= nil and model.logicBuff.Value > 0
	end
end

-- 箭頭裝飾會擋住管線，不列入滑鼠偵測
function Game.plotFolders()
	local folders = {}
	local plots = workspace:FindFirstChild("Plots")
	for _, folder in ipairs(plots and plots:GetChildren() or {}) do
		if folder:IsA("Folder") and folder.Name ~= "PipeConnectionDecoration" then
			table.insert(folders, folder)
		end
	end
	return folders
end

function Game.researchContext()
	local ctx = { rp = 0, difficulty = tonumber(workspace:GetAttribute("Difficulty")) or 0, sold = {} }
	local points = ReplicatedStorage:FindFirstChild("ResearchPoints")
	if points then
		ctx.rp = points.Value
	end
	local statistics = ReplicatedStorage:FindFirstChild("Statistics")
	local sold = statistics and statistics:FindFirstChild("SoldEver")
	for _, value in ipairs(sold and sold:GetChildren() or {}) do
		ctx.sold[value.Name] = value.Value
	end
	return ctx
end

-- 遊戲賣出物品時的倍率：污染越高賣得越便宜，降幅依難度而定
function Game.sellFactor()
	local pollution = ReplicatedStorage:FindFirstChild("Pollution")
	local max = pollution and pollution:GetAttribute("Max")
	if not max then
		return PRICE_FACTOR
	end
	local ratio, difficulty = pollution.Value / max, workspace:GetAttribute("Difficulty")
	if difficulty == 5 then
		return math.max(0.1, math.min(3.1, 2.9 - 2.9 * ratio ^ 2))
	elseif difficulty == 6 then
		return math.max(0.05, math.min(3.1, 2.9 - 1.45 * ratio))
	end
	local slope = difficulty == 3 and 0.77 or difficulty == 4 and 1.1 or 0.5
	return math.max(0.1, math.min(3.1, 2.9 - slope * ratio))
end

-- 累計產出不會因為花掉研究點而減少，適合量速度
function Game.totalResearch()
	local statistics = ReplicatedStorage:FindFirstChild("Statistics")
	local total = statistics and statistics:FindFirstChild("TotalRPMade")
	return total and total.Value
end

-- 研究狀態會隨遊戲進度改變；已經擁有的機器（贈送、活動取得）即使標示未研究也能使用
function Game.updateLocks(raw, owned)
	local inventory = ReplicatedStorage:FindFirstChild("Inventory")
	for _, node in pairs(raw.tech.nodes) do
		node.unlocked = node.source.unlocked
	end
	local ctx = Game.researchContext()
	for _, machine in ipairs(raw.machines) do
		local category = inventory and inventory:FindFirstChild(machine.category)
		local stock = category and category:FindFirstChild(machine.name)
		local usable = (owned[machine.name] or 0) > 0 or (stock ~= nil and stock.Value > 0)
		machine.locked = machine.model:GetAttribute("ResearchLocked") == true and not usable
		machine.lockNote = machine.locked and Tech.lockNote(raw.tech, machine.name, ctx) or nil
	end
end

-- ═══════════════════════════════════════════════════════════════
--  8. 狀態
-- ═══════════════════════════════════════════════════════════════

local App = {
	settings = {
		steamTemp = 200, preferUnlocked = true, powerLines = false, perMinute = false, filter = "placed",
		hud = true, hudMode = "always", hudHoldKey = "LeftAlt", toggleKey = "F6", hudKey = "F7",
		hudScale = 1.4, hudSpot = "mouse", measured = {},
	},
	plan = nil, db = nil, raw = nil, result = nil, layout = nil, owned = {},
	mode = "machine", view = "chart", query = "",
	alive = true, connections = {},
}

local KEY_LABELS = {
	LeftAlt = "左 Alt", RightAlt = "右 Alt", LeftShift = "左 Shift", RightShift = "右 Shift",
	LeftControl = "左 Ctrl", RightControl = "右 Ctrl", Space = "空白鍵", Tab = "Tab",
	Backquote = "`", Return = "Enter", Backspace = "Backspace",
}

local function keyCodeOf(name, fallback)
	if type(name) == "string" and name ~= "" then
		local ok, code = pcall(function()
			return Enum.KeyCode[name]
		end)
		if ok and typeof(code) == "EnumItem" then
			return code
		end
	end
	return fallback
end

local function keyLabel(name)
	return KEY_LABELS[name] or tostring(name or "未設定")
end

local function track(connection)
	table.insert(App.connections, connection)
	return connection
end

function App.save()
	if type(writefile) ~= "function" then
		return
	end
	writefile(CONFIG_FILE, HttpService:JSONEncode({ settings = App.settings, plan = App.plan }))
end

local function validPlan(db, plan)
	if type(plan) ~= "table" or type(plan.base) ~= "table" then
		return false
	end
	local base = plan.base
	if base.kind == "machine" then
		return db.byId[base.recipe] ~= nil and type(base.count) == "number" and base.count > 0
	end
	return base.kind == "item" and db.items[base.item] ~= nil and type(base.rate) == "number" and base.rate > 0
end

function App.load()
	if type(readfile) ~= "function" or type(isfile) ~= "function" or not isfile(CONFIG_FILE) then
		return nil
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(CONFIG_FILE))
	end)
	if not ok or type(data) ~= "table" then
		warn("[產線規劃] 設定檔無法解析，改用預設值")
		return nil
	end
	local saved = type(data.settings) == "table" and data.settings or {}
	if saved.placedOnly == false then
		saved.filter = saved.filter or "all"
	end
	for key, default in pairs(App.settings) do
		if type(saved[key]) == type(default) then
			App.settings[key] = saved[key]
		end
	end
	return data.plan
end

-- ═══════════════════════════════════════════════════════════════
--  9. 介面
-- ═══════════════════════════════════════════════════════════════

local UI = { zoom = 1, panX = 0, panY = 0 }

local function rgb(color)
	return Color3.fromRGB(color[1], color[2], color[3])
end

local THEME = {
	window = Color3.fromRGB(22, 25, 32), bar = Color3.fromRGB(30, 34, 44), panel = Color3.fromRGB(28, 32, 41),
	canvas = Color3.fromRGB(16, 18, 24), row = Color3.fromRGB(38, 43, 55), rowAlt = Color3.fromRGB(33, 37, 48),
	button = Color3.fromRGB(52, 59, 75), accent = Color3.fromRGB(214, 137, 41), text = Color3.fromRGB(236, 239, 244),
	dim = Color3.fromRGB(158, 166, 182), warn = Color3.fromRGB(255, 190, 92), bad = Color3.fromRGB(240, 120, 110),
	good = Color3.fromRGB(122, 208, 140), node = Color3.fromRGB(32, 36, 46),
}

local FONT = {
	medium = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium),
	bold = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold),
}

-- Roblox 只能透過字體家族檔使用自訂字體；素材網址每次啟動可能不同，所以每次都重寫家族檔
local function loadFont()
	if type(getcustomasset) ~= "function" or type(isfile) ~= "function" or not isfile(FONT_FILE) then
		return
	end
	local ok, err = pcall(function()
		local asset = getcustomasset(FONT_FILE)
		writefile(FONT_FAMILY_FILE, HttpService:JSONEncode({
			name = "IndustrialistPlannerFont",
			faces = { { name = "Regular", weight = 400, style = "normal", assetId = asset } },
		}))
		-- 字體檔只有一種粗細，合成的粗體會糊掉，標題改靠字級與顏色區分
		FONT.medium = Font.new(getcustomasset(FONT_FAMILY_FILE), Enum.FontWeight.Regular)
		FONT.bold = FONT.medium
	end)
	if not ok then
		warn("[產線規劃] 字體載入失敗，改用內建字體：" .. tostring(err))
	end
end

local function new(class, props, parent)
	local object = Instance.new(class)
	for key, value in pairs(props) do
		object[key] = value
	end
	if object:IsA("GuiObject") and props.BorderSizePixel == nil then
		object.BorderSizePixel = 0
	end
	object.Parent = parent
	return object
end

local function box(parent, x, y, w, h, color, props)
	props = props or {}
	props.Position, props.Size = UDim2.new(0, x, 0, y), UDim2.new(0, w, 0, h)
	if color then
		props.BackgroundColor3 = color
	else
		props.BackgroundTransparency = 1
	end
	return new("Frame", props, parent)
end

local function round(parent, radius)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

local function label(parent, text, x, y, w, h, props)
	local base = {
		Text = text, Position = UDim2.new(0, x, 0, y), Size = UDim2.new(0, w, 0, h),
		BackgroundTransparency = 1, TextColor3 = THEME.text, TextSize = 13, FontFace = FONT.medium,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in pairs(props or {}) do
		base[key] = value
	end
	return new("TextLabel", base, parent)
end

local function button(parent, text, x, y, w, h, onClick, props)
	local base = {
		Text = text, Position = UDim2.new(0, x, 0, y), Size = UDim2.new(0, w, 0, h),
		BackgroundColor3 = THEME.button, TextColor3 = THEME.text, TextSize = 13, FontFace = FONT.medium,
		AutoButtonColor = true, TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in pairs(props or {}) do
		base[key] = value
	end
	local object = new("TextButton", base, parent)
	round(object, 5)
	object.MouseButton1Click:Connect(onClick)
	return object
end

local function textbox(parent, text, x, y, w, h, onCommit, props)
	local base = {
		Text = text, Position = UDim2.new(0, x, 0, y), Size = UDim2.new(0, w, 0, h),
		BackgroundColor3 = THEME.canvas, TextColor3 = THEME.text, PlaceholderColor3 = THEME.dim,
		TextSize = 13, FontFace = FONT.medium, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
	}
	for key, value in pairs(props or {}) do
		base[key] = value
	end
	local object = new("TextBox", base, parent)
	round(object, 5)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, object)
	if onCommit then
		-- 顯示值經過四捨五入，沒有修改就不能寫回去
		local before = text
		object.Focused:Connect(function()
			before = object.Text
		end)
		object.FocusLost:Connect(function()
			if object.Text ~= before then
				onCommit(object.Text, object)
			end
		end)
	end
	return object
end

local function scroller(parent, x, y, w, h, color)
	return new("ScrollingFrame", {
		Position = UDim2.new(0, x, 0, y), Size = UDim2.new(0, w, 0, h),
		BackgroundColor3 = color or THEME.panel, BackgroundTransparency = color and 0 or 1,
		ScrollBarThickness = 6, ScrollBarImageColor3 = THEME.dim, CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollingDirection = Enum.ScrollingDirection.Y, Active = true,
	}, parent)
end

local function clear(parent)
	for _, child in ipairs(parent:GetChildren()) do
		child:Destroy()
	end
end

function UI.toast(text)
	UI.toastId = (UI.toastId or 0) + 1
	local id = UI.toastId
	UI.toastLabel.Text = text
	UI.toastLabel.Visible = true
	task.delay(4, function()
		if App.alive and UI.toastId == id then
			UI.toastLabel.Visible = false
		end
	end)
end

-- ── 彈出選單 ──

function UI.closeMenu()
	if UI.menuShade then
		UI.menuShade:Destroy()
		UI.menuShade = nil
	end
end

-- options = { { text, sub, picked, run } }
function UI.openMenu(title, hint, options)
	UI.closeMenu()
	local shade = new("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 50,
	}, UI.window)
	shade.MouseButton1Click:Connect(UI.closeMenu)
	UI.menuShade = shade

	local rowH = 44
	local w = 520
	local h = math.min(UI.h - 60, 74 + math.max(1, #options) * rowH + 8)
	local panel = box(shade, math.floor((UI.w - w) / 2), math.floor((UI.h - h) / 2), w, h, THEME.panel, { Active = true })
	round(panel, 8)
	label(panel, title, 14, 10, w - 60, 22, { TextSize = 16, FontFace = FONT.bold })
	label(panel, hint, 14, 34, w - 28, 30, { TextSize = 12, TextColor3 = THEME.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	button(panel, "×", w - 36, 8, 28, 26, UI.closeMenu, { TextSize = 18 })
	local list = scroller(panel, 8, 70, w - 16, h - 78)
	list.CanvasSize = UDim2.new(0, 0, 0, #options * rowH)
	for index, option in ipairs(options) do
		local row = button(list, "", 0, (index - 1) * rowH, w - 26, rowH - 4, function()
			UI.closeMenu()
			option.run()
		end, { BackgroundColor3 = option.picked and THEME.accent or THEME.row })
		label(row, option.text, 10, 3, w - 46, 18, { FontFace = FONT.bold })
		label(row, option.sub or "", 10, 21, w - 46, 16, { TextSize = 12, TextColor3 = option.picked and THEME.text or THEME.dim })
	end
end

local function lockText(recipe)
	local count = App.owned[recipe.machine.name]
	return count and "（已有 " .. count .. " 台）" or recipe.machine.locked and "（" .. recipe.machine.lockNote .. "）" or ""
end

function UI.supplyMenu(item)
	local db, plan = App.db, App.plan
	local current = Core.producerOf(db, plan, item)
	local options = {}
	for _, recipe in ipairs(db.sources[item] or {}) do
		local rate = Core.rateText(item, recipe.out[item], App.settings.perMinute)
		table.insert(options, {
			text = recipe.machine.zh .. lockText(recipe) .. "　每台 " .. rate,
			sub = Core.recipeText(db, recipe) .. "　$" .. U.num(recipe.machine.price),
			picked = current == recipe,
			run = function()
				plan.prod[item] = recipe.id
				App.recompute()
			end,
		})
	end
	table.insert(options, {
		text = "外部供應／不計算上游", sub = "只列出需要的數量，由你自行準備",
		picked = current == nil,
		run = function()
			plan.prod[item] = "ext"
			App.recompute()
		end,
	})
	UI.openMenu("「" .. db.items[item].zh .. "」由誰供應", "依建置成本由低到高排列，未解鎖的機器排在後面。", options)
end

function UI.consumerMenu(item)
	local db, plan = App.db, App.plan
	local current = plan.cons[item]
	local options = { {
		text = "不往下做", sub = "保留剩餘，用來出售或儲存", picked = current == nil,
		run = function()
			plan.cons[item] = nil
			App.recompute()
		end,
	} }
	for _, recipe in ipairs(db.uses[item] or {}) do
		table.insert(options, {
			text = recipe.machine.zh .. lockText(recipe) .. "　每台吃 " .. Core.rateText(item, recipe.inp[item], App.settings.perMinute),
			sub = Core.recipeText(db, recipe) .. "　$" .. U.num(recipe.machine.price),
			picked = current == recipe.id,
			run = function()
				plan.cons[item] = recipe.id
				App.recompute()
			end,
		})
	end
	UI.openMenu("「" .. db.items[item].zh .. "」往下做什麼", "選一台機器把剩餘的產出全部用完，台數會自動配平。", options)
end

-- 整條產線與基準量成正比，所以調整任何一台的台數只要等比縮放基準
function UI.scaleMenu(entry)
	local options = {}
	local owned = App.owned[entry.recipe.machine.name] or 0
	local function add(count, sub)
		table.insert(options, {
			text = "整條產線縮放成 " .. count .. " 台「" .. entry.recipe.machine.zh .. "」滿載",
			sub = sub,
			picked = math.abs(entry.count - count) < 1e-6,
			run = function()
				App.scaleBase(count / entry.count)
			end,
		})
	end
	add(entry.whole, "目前無條件進位的台數")
	if entry.whole > 1 then
		add(entry.whole - 1, "少蓋一台")
	end
	if owned > 0 and owned ~= entry.whole and owned ~= entry.whole - 1 then
		add(owned, "你已放置的台數")
	end
	local notes = #entry.recipe.notes > 0 and table.concat(entry.recipe.notes, "；") or Core.recipeText(App.db, entry.recipe)
	UI.openMenu(entry.recipe.machine.zh .. " ×" .. U.num(entry.count), notes, options)
end

-- ── 流程圖 ──

local function applyView()
	UI.worldScale.Scale = UI.zoom
	UI.world.Position = UDim2.new(0, UI.panX, 0, UI.panY)
end

-- 自動對焦時維持可閱讀的字級，放不下就以基準機器為中心；按「適合畫面」才縮到看得到全圖
local READABLE_ZOOM = 0.8

function UI.fit(overview)
	local layout = App.layout
	local w, h = UI.contentW, UI.contentH
	local zoom = math.min(1.1, (w - 40) / math.max(1, layout.w), (h - 40) / math.max(1, layout.h))
	UI.zoom = math.max(overview and 0.2 or READABLE_ZOOM, zoom)

	local focusX, focusY = layout.w / 2, layout.h / 2
	for _, node in ipairs(layout.nodes) do
		if node.kind == "target" or (node.kind == "machine" and node.entry.isBase) then
			focusX, focusY = node.x + node.w / 2, node.y + node.h / 2
		end
	end
	local function place(view, size, focus)
		size, focus = size * UI.zoom, focus * UI.zoom
		if size + 40 <= view then
			return math.floor((view - size) / 2)
		end
		return math.floor(math.max(view - size - 20, math.min(20, view / 2 - focus)))
	end
	UI.panX, UI.panY = place(w, layout.w, focusX), place(h, layout.h, focusY)
	applyView()
end

function UI.zoomAt(position, direction)
	local before = UI.zoom
	UI.zoom = math.max(0.2, math.min(2, before * (direction > 0 and 1.15 or 1 / 1.15)))
	local origin = UI.canvas.AbsolutePosition
	local px, py = position.X - origin.X, position.Y - origin.Y
	UI.panX = px - (px - UI.panX) * UI.zoom / before
	UI.panY = py - (py - UI.panY) * UI.zoom / before
	applyView()
end

local function highlight(index)
	for _, line in ipairs(UI.lines) do
		local on = index == nil or line.owners[index]
		line.object[line.property] = on and 0 or 0.85
	end
end

local function drawPort(parent, node, entry, row, isInput)
	local db = App.db
	local item, rate = entry[1], entry[2]
	local half = math.floor(node.w / 2)
	local single = #node.inputs == 0 or #node.outputs == 0
	local w = single and node.w - 8 or half - 4
	local x = isInput and 4 or node.w - 4 - w
	local text = db.items[item].zh .. " " .. Core.rateText(item, rate, App.settings.perMinute)
	local port = button(parent, "", x, HEAD_H + (row - 1) * ROW_H + 1, w, ROW_H - 2, function()
		if isInput and node.kind ~= "sink" or node.kind == "ext" then
			UI.supplyMenu(item)
		elseif item ~= POWER then
			UI.consumerMenu(item)
		end
	end, { BackgroundTransparency = 0.6, BackgroundColor3 = THEME.rowAlt })
	local icon = db.items[item].icon
	local pad = icon and 20 or 6
	if icon then
		new("ImageLabel", {
			Image = "rbxassetid://" .. tostring(icon), BackgroundTransparency = 1,
			Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, isInput and 2 or w - 18, 0, 2),
		}, port)
	end
	label(port, text, isInput and pad or 4, 0, w - pad - 4, ROW_H - 2, {
		TextSize = 12, TextColor3 = rgb(Core.itemColor(db, item)),
		TextXAlignment = isInput and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right,
	})
end

local function drawNode(parent, node)
	local db = App.db
	local frame = box(parent, node.x, node.y, node.w, node.h, THEME.node, { ZIndex = 3 })
	round(frame, 7)
	local header = button(frame, "", 0, 0, node.w, HEAD_H - 4, function()
		if node.kind == "machine" then
			UI.scaleMenu(node.entry)
		elseif node.kind == "sink" then
			UI.consumerMenu(node.item)
		else
			UI.supplyMenu(node.item)
		end
	end, { BackgroundColor3 = rgb(Core.nodeColor(node)) })
	label(header, Core.nodeTitle(db, node), 8, 3, node.w - 16, 20, { TextSize = 14, FontFace = FONT.bold })
	local subtitle = Core.nodeSubtitle(db, node, App.settings.perMinute)
	local color = THEME.text
	if node.kind == "machine" then
		if #node.entry.recipe.notes > 0 then
			subtitle = "※ " .. subtitle
		end
		if node.entry.recipe.machine.locked then
			subtitle = subtitle .. "　未解鎖"
			color = THEME.warn
		end
	end
	label(header, subtitle, 8, 22, node.w - 16, 16, { TextSize = 12, TextColor3 = color })
	for row, entry in ipairs(node.inputs) do
		drawPort(frame, node, entry, row, true)
	end
	for row, entry in ipairs(node.outputs) do
		drawPort(frame, node, entry, row, false)
	end
	frame.MouseEnter:Connect(function()
		highlight(node.index)
	end)
	frame.MouseLeave:Connect(function()
		highlight(nil)
	end)
end

function UI.renderChart()
	if UI.graph then
		UI.graph:Destroy()
	end
	local layout, db = App.layout, App.db
	UI.graph = box(UI.world, 0, 0, layout.w, layout.h)
	UI.lines = {}
	for _, seg in ipairs(layout.segments) do
		local line = box(UI.graph, seg.x, seg.y, seg.w, seg.h, rgb(Core.itemColor(db, seg.item)), { ZIndex = 1 })
		table.insert(UI.lines, { object = line, property = "BackgroundTransparency", owners = seg.owners })
	end
	for _, arrow in ipairs(layout.arrows) do
		local head = label(UI.graph, "▶", arrow.x - 11, arrow.y - 7, 12, 14, {
			TextSize = 12, TextColor3 = rgb(Core.itemColor(db, arrow.item)), ZIndex = 2,
			TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None,
		})
		table.insert(UI.lines, { object = head, property = "TextTransparency", owners = arrow.owners })
	end
	for _, node in ipairs(layout.nodes) do
		drawNode(UI.graph, node)
	end
end

-- ── 明細表 ──

local function tableRow(parent, y, columns, values, props)
	local width = 0
	for _, column in ipairs(columns) do
		width = width + column[2]
	end
	local row = box(parent, 0, y, width, 24, props.color)
	local x = 8
	for index, column in ipairs(columns) do
		local value = values[index]
		local color = props.textColor or THEME.text
		if type(value) == "table" then
			value, color = value[1], value[2]
		end
		label(row, tostring(value), x, 0, column[2] - 8, 24, {
			TextSize = 12, TextColor3 = color, FontFace = props.font or FONT.medium,
		})
		x = x + column[2]
	end
	return y + 24
end

function UI.renderTable()
	local page, db, result = UI.tablePage, App.db, App.result
	clear(page)
	local total = UI.contentW - 12
	local perMinute = App.settings.perMinute
	local flexible = math.max(180, total - 560)
	local columns = {
		{ "機器", 150 }, { "配方", flexible }, { "需要", 60 }, { "要蓋", 46 }, { "利用率", 56 },
		{ "已有", 46 }, { "還缺", 46 }, { "電力", 92 }, { "造價", 64 },
	}
	local function header(y, cols, title)
		label(page, title, 8, y, 600, 26, { TextSize = 15, FontFace = FONT.bold })
		local names = {}
		for _, column in ipairs(cols) do
			table.insert(names, column[1])
		end
		return tableRow(page, y + 28, cols, names, { color = THEME.button, font = FONT.bold })
	end

	local y = header(4, columns, "機器清單")
	local remaining = {}
	for name, count in pairs(App.owned) do
		remaining[name] = count
	end
	for index, node in ipairs(result.nodes) do
		local machine = node.recipe.machine
		-- 同一種機器跑多個配方時，已放置的台數依序分配，不重複計算
		local have = math.min(remaining[machine.name] or 0, node.whole)
		remaining[machine.name] = (remaining[machine.name] or 0) - have
		local missing = node.whole - have
		local power = node.recipe.power * node.count
		y = tableRow(page, y, columns, {
			{ machine.zh, machine.locked and THEME.warn or THEME.text },
			Core.recipeText(db, node.recipe),
			U.num(node.count), node.whole,
			string.format("%.0f%%", node.count / node.whole * 100),
			have, { missing, missing > 0 and THEME.bad or THEME.good },
			power == 0 and "－" or { (power < 0 and "+" or "-") .. U.power(math.abs(power)), power < 0 and THEME.good or THEME.text },
			"$" .. U.num(node.whole * machine.price),
		}, { color = index % 2 == 0 and THEME.row or THEME.rowAlt })
	end

	local itemColumns = {
		{ "物料", 160 }, { "產生", 100 }, { "消耗", 100 }, { "差額", 130 }, { "出售單價", 100 }, { "剩餘出售收入", math.max(130, total - 590) },
	}
	y = header(y + 14, itemColumns, string.format("物料總表　出售價以目前污染計算（基礎價 ×%.2f，未扣銷售稅）", db.sellFactor))
	for index, item in ipairs(U.sortedKeys(result.flow)) do
		local flow = result.flow[item]
		local short, extra = result.external[item], result.surplus[item]
		local balance = { "平衡", THEME.good }
		if short then
			balance = { "缺 " .. Core.rateText(item, short, perMinute), THEME.bad }
		elseif extra then
			balance = { "剩 " .. Core.rateText(item, extra, perMinute), THEME.warn }
		elseif result.base.kind == "item" and result.base.item == item then
			balance = { "目標 " .. Core.rateText(item, result.base.rate, perMinute), THEME.good }
		end
		local price = Core.sellPrice(db, item)
		local value = extra and price * extra or 0
		y = tableRow(page, y, itemColumns, {
			db.items[item].zh, Core.rateText(item, flow.made, perMinute), Core.rateText(item, flow.used, perMinute),
			balance, price > 0 and "$" .. U.num(price) or "－", value > 0 and ("$" .. U.num(perMinute and value * 60 or value) .. (perMinute and "/分" or "/秒")) or "－",
		}, { color = index % 2 == 0 and THEME.row or THEME.rowAlt })
	end

	local notes, seen = {}, {}
	for _, node in ipairs(result.nodes) do
		for _, note in ipairs(node.recipe.notes) do
			local line = node.recipe.machine.zh .. "：" .. note
			if not seen[line] then
				seen[line] = true
				table.insert(notes, line)
			end
		end
	end
	if #notes > 0 then
		label(page, "※ 註記", 8, y + 14, 400, 24, { TextSize = 15, FontFace = FONT.bold })
		y = y + 40
		for _, note in ipairs(notes) do
			label(page, note, 8, y, total - 16, 20, { TextSize = 12, TextColor3 = THEME.warn })
			y = y + 20
		end
	end
	page.CanvasSize = UDim2.new(0, 0, 0, y + 20)
end

-- ── 科技 ──

local function unlockText(node)
	local names = {}
	for index = 1, math.min(3, #node.unlocks) do
		local machine = App.db.machines[node.unlocks[index]]
		table.insert(names, machine and machine.zh or node.unlocks[index])
	end
	if #node.unlocks == 0 then
		return "理論研究（只當前置）"
	end
	return table.concat(names, "、") .. (#node.unlocks > 3 and " 等 " .. #node.unlocks .. " 種" or "")
end

function UI.renderTech()
	local page, db, tech = UI.techPage, App.db, App.raw.tech
	clear(page)
	local ctx = Game.researchContext()
	local total, done = 0, 0
	for _, node in pairs(tech.nodes) do
		total = total + 1
		done = done + (node.unlocked and 1 or 0)
	end
	if total == 0 then
		label(page, "讀不到遊戲的科技樹，請等遊戲載入完成後重新執行腳本", 12, 10, 700, 24, { TextColor3 = THEME.warn })
		page.CanvasSize = UDim2.new(0, 0, 0, 40)
		return
	end

	local width = UI.contentW - 12
	local flexible = math.max(150, width - 650)
	local columns = { { "科技", 180 }, { "遊戲內名稱", 190 }, { "解鎖", flexible }, { "需要 RP", 80 }, { "累計", 80 }, { "狀態", 120 } }
	local y = 6
	local function title(text, color)
		label(page, text, 8, y, width - 16, 26, { TextSize = 15, FontFace = FONT.bold, TextColor3 = color or THEME.text })
		y = y + 28
	end
	local function header(cumulative)
		local names = {}
		for _, column in ipairs(columns) do
			table.insert(names, column[1] == "累計" and cumulative or column[1])
		end
		y = tableRow(page, y, columns, names, { color = THEME.button, font = FONT.bold })
	end
	local function note(text, color)
		label(page, text, 12, y + 2, width - 24, 20, { TextSize = 12, TextColor3 = color or THEME.dim })
		y = y + 22
	end

	label(page, "目前 " .. U.comma(ctx.rp) .. " RP　｜　已解鎖 " .. done .. "／" .. total .. " 項科技", 8, y, width - 16, 24, { TextColor3 = THEME.warn })
	y = y + 30

	local path, outside = App.lockedPath()
	local short = math.max(0, path.rp - ctx.rp)
	if #path.nodes == 0 and #outside == 0 then
		title("這條產線用到的機器都已解鎖", THEME.good)
	elseif #path.nodes > 0 then
		title("這條產線還要解鎖 " .. #path.nodes .. " 項，共 " .. U.comma(path.rp) .. " RP" .. (short > 0 and "（還差 " .. U.comma(short) .. "）" or "（研究點已足夠）"))
		header("累計")
		local sum = 0
		local open = {}
		for _, entry in ipairs(Tech.open(tech, ctx)) do
			open[entry.node.name] = entry
		end
		for index, node in ipairs(path.nodes) do
			sum = sum + node.price
			local entry = open[node.name]
			local status = { "先研究前置", THEME.dim }
			if node.diff <= ctx.difficulty then
				status = { "此難度停用", THEME.bad }
			elseif entry and entry.ready then
				status = { "可以解鎖", THEME.good }
			elseif entry and #entry.lack > 0 then
				status = { "賣出數量不足", THEME.warn }
			elseif entry then
				status = { "差 " .. U.comma(node.price - ctx.rp) .. " RP", THEME.warn }
			end
			y = tableRow(page, y, columns, {
				Tech.title(db, node), { node.name, THEME.dim }, unlockText(node), U.comma(node.price),
				{ U.comma(sum), sum <= ctx.rp and THEME.good or THEME.text }, status,
			}, { color = index % 2 == 0 and THEME.row or THEME.rowAlt })
		end
		if #path.items > 0 then
			note(Tech.lackText(db, path.items), THEME.warn)
		end
	end
	if #outside > 0 then
		note("不在科技樹（活動、贈送或通行證）：" .. table.concat(outside, "、"), THEME.warn)
	end

	y = y + 14
	title("前置已完成，下一步可以研究")
	header("研究後剩")
	for index, entry in ipairs(Tech.open(tech, ctx)) do
		local node = entry.node
		local status = entry.ready and { "可以解鎖", THEME.good }
			or #entry.lack > 0 and { "賣出數量不足", THEME.warn }
			or { "差 " .. U.comma(node.price - ctx.rp) .. " RP", THEME.warn }
		y = tableRow(page, y, columns, {
			Tech.title(db, node), { node.name, THEME.dim }, unlockText(node), U.comma(node.price),
			entry.ready and U.comma(ctx.rp - node.price) or "－", status,
		}, { color = index % 2 == 0 and THEME.row or THEME.rowAlt })
	end
	page.CanvasSize = UDim2.new(0, 0, 0, y + 20)
end

-- ── 設定 ──

local HUD_SPOTS = {
	{ "mouse", "跟隨滑鼠" }, { "topleft", "左上角" }, { "topright", "右上角" }, { "bottomleft", "左下角" }, { "bottomright", "右下角" },
}

function UI.renderSettings()
	local page, settings = UI.settingsPage, App.settings
	clear(page)
	local y = 8
	local function row(title, hint)
		label(page, title, 12, y, 330, 20)
		label(page, hint, 12, y + 19, 520, 16, { TextSize = 12, TextColor3 = THEME.dim })
	end
	local function toggle(title, hint, key, rebuild)
		row(title, hint)
		button(page, settings[key] and "開" or "關", 560, y + 4, 90, 28, function()
			settings[key] = not settings[key]
			App.recompute(rebuild)
			UI.renderSettings()
		end, { BackgroundColor3 = settings[key] and THEME.accent or THEME.button })
		y = y + 44
	end

	local function keyBindRow(title, hint, field)
		row(title, hint)
		local capturing = UI.capturingKey == field
		button(page, capturing and "請按任意鍵..." or keyLabel(settings[field]), 540, y + 4, 110, 28, function()
			UI.capturingKey = capturing and nil or field
			UI.renderSettings()
			if UI.capturingKey then
				UI.toast("請按下要綁定的按鍵（按 Esc 取消）")
			end
		end, { BackgroundColor3 = capturing and THEME.warn or THEME.button })
		y = y + 44
	end

	row("滑鼠指向機器顯示 HUD（" .. keyLabel(settings.hudKey) .. "）", "移到機器、管線、儲槽或電線桿上，顯示輸入、輸出、是否配平與可加的機器")
	button(page, settings.hud and "開" or "關", 560, y + 4, 90, 28, function()
		UI.setHud(not settings.hud)
	end, { BackgroundColor3 = settings.hud and THEME.accent or THEME.button })
	y = y + 44
	local isHold = settings.hudMode == "hold"
	row("HUD 顯示方式", isHold and ("按住「" .. keyLabel(settings.hudHoldKey) .. "」＋滑鼠移到機器上才顯示 HUD") or "滑鼠移到機器上就一直顯示 HUD")
	button(page, isHold and "按鍵＋指向" or "一直顯示", 540, y + 4, 110, 28, function()
		settings.hudMode = isHold and "always" or "hold"
		App.save()
		UI.renderSettings()
	end, { BackgroundColor3 = isHold and THEME.accent or THEME.button })
	y = y + 44
	keyBindRow("按住顯示 HUD 的按鍵", "當顯示方式為「按鍵＋指向」時，按住此鍵並移動滑鼠到元件上才會顯示", "hudHoldKey")
	keyBindRow("開關 HUD 快捷鍵", "按下可直接切換 HUD 開／關（預設 F7）", "hudKey")
	keyBindRow("開關主視窗快捷鍵", "按下可直接開啟／隱藏產線規劃主視窗（預設 F6）", "toggleKey")
	row("HUD 大小", "80%–250%，內容太長時會自動縮到放得進畫面")
	local function resize(step)
		local percent = math.floor(settings.hudScale * 100 + 0.5) + step
		settings.hudScale = math.max(80, math.min(250, percent)) / 100
		App.save()
		UI.renderSettings()
	end
	button(page, "－", 560, y + 4, 26, 28, function()
		resize(-10)
	end)
	label(page, string.format("%.0f%%", settings.hudScale * 100), 586, y + 4, 38, 28, { TextXAlignment = Enum.TextXAlignment.Center })
	button(page, "＋", 624, y + 4, 26, 28, function()
		resize(10)
	end)
	y = y + 44
	row("HUD 位置", "跟隨滑鼠時會自動避開遊戲提示與其他面板；也可以固定在畫面角落")
	local spot = 1
	for index, choice in ipairs(HUD_SPOTS) do
		if choice[1] == settings.hudSpot then
			spot = index
		end
	end
	button(page, HUD_SPOTS[spot][2], 560, y + 4, 90, 28, function()
		settings.hudSpot = HUD_SPOTS[spot % #HUD_SPOTS + 1][1]
		App.save()
		UI.renderSettings()
	end)
	y = y + 44
	toggle("優先使用已解鎖的機器", "關閉後，預設路線只看建置成本，會選到還沒解鎖的機器", "preferUnlocked", true)
	toggle("流程圖畫出每台機器的電力線", "關閉時電力只在電網節點加總，畫面較乾淨", "powerLines", false)
	toggle("以每分鐘顯示", "關閉時以每秒顯示", "perMinute", false)

	row("蒸氣溫度（°C）", "影響工業鑽機、水處理廠、合金爐、蒸氣裂解廠、煤炭液化廠的速度，範圍 100–400")
	textbox(page, tostring(settings.steamTemp), 560, y + 4, 90, 28, function(text, object)
		local value = tonumber(text)
		if value then
			settings.steamTemp = math.floor(math.max(100, math.min(400, value)) + 0.5)
			App.recompute(true)
		end
		object.Text = tostring(settings.steamTemp)
	end, { BackgroundColor3 = THEME.row })
	y = y + 56

	label(page, "實測值", 12, y, 400, 24, { TextSize = 15, FontFace = FONT.bold })
	label(page, "這些機器的產量只在伺服器計算，客戶端讀不到。用遊戲的功率計量到後填進來（可寫 7k、1.2M），填了才會列為可選來源；填 0 取消。",
		12, y + 24, 640, 32, { TextSize = 12, TextColor3 = THEME.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	y = y + 62
	for _, spec in ipairs(MEASURED) do
		local machine = App.db.machines[spec.machine]
		if machine and not machine.disabled then
			row(machine.zh, spec.item and "每棵樹每秒產出的「" .. App.db.items[spec.item].zh .. "」" or "每台平均發電量（MF/s）")
			textbox(page, U.num(settings.measured[spec.machine] or 0), 560, y + 4, 90, 28, function(text, object)
				local value = U.parsePower(text .. "MF")
				if value and value >= 0 then
					settings.measured[spec.machine] = value > 0 and value or nil
					App.recompute(true)
				else
					UI.toast("請輸入數字，例如 850、7k、1.2M")
				end
				object.Text = U.num(settings.measured[spec.machine] or 0)
			end, { BackgroundColor3 = THEME.row })
			y = y + 42
		end
	end
	page.CanvasSize = UDim2.new(0, 0, 0, y + 20)
end

-- ── 左側選單 ──

local RESULT_LIMIT = 80

local FILTERS = {
	placed = { text = "已放置", next = "unlocked", empty = "已放置的機器裡沒有，點「已放置」看已解鎖的" },
	unlocked = { text = "已解鎖", next = "all", empty = "已解鎖的機器裡沒有，點「已解鎖」看全部" },
	all = { text = "全部", next = "placed", empty = "找不到符合的項目" },
}

local function passesFilter(machine)
	local filter = App.settings.filter
	return filter == "all" or App.owned[machine.name] ~= nil or filter == "unlocked" and not machine.locked
end

local function recipeCandidates()
	local db, query, out = App.db, App.query, {}
	for _, recipe in ipairs(db.recipes) do
		local machine = recipe.machine
		local score
		if not passesFilter(machine) then
			score = nil
		elseif query == "" then
			score = (App.owned[machine.name] and 0 or 1000) + (machine.locked and 500 or 0) + machine.price * 1e-9
		else
			for _, name in ipairs({ machine.zh, machine.gameZh, machine.name }) do
				local value = U.match(query, name)
				score = value and math.min(score or math.huge, value) or score
			end
			for _, entries in ipairs({ recipe.outputs, recipe.inputs }) do
				for _, entry in ipairs(entries) do
					local item = db.items[entry[1]]
					local value = U.match(query, item.zh) or U.match(query, item.name)
					if value then
						score = math.min(score or math.huge, value + (entries == recipe.outputs and 100 or 200))
					end
				end
			end
		end
		if score then
			table.insert(out, {
				score = score, id = recipe.id, title = machine.zh .. lockText(recipe), sub = Core.recipeText(db, recipe),
				picked = App.plan.base.recipe == recipe.id,
				run = function()
					App.setBase({ kind = "machine", recipe = recipe.id, count = math.max(1, App.owned[machine.name] or 1) })
				end,
			})
		end
	end
	return out
end

local function madeByFiltered(item)
	for _, recipe in ipairs(App.db.sources[item]) do
		if passesFilter(recipe.machine) then
			return true
		end
	end
	return false
end

local function itemCandidates()
	local db, query, out = App.db, App.query, {}
	for name, item in pairs(db.items) do
		if db.sources[name] and madeByFiltered(name) then
			local score = 0
			if query ~= "" then
				score = U.match(query, item.zh) or U.match(query, name)
			end
			if score then
				local source = db.byId[db.best[name] or ""]
				table.insert(out, {
					score = score, id = name, title = item.zh,
					sub = (name == POWER and "Power" or name) .. (source and "　預設：" .. source.machine.zh or ""),
					picked = App.plan.base.item == name,
					run = function()
						App.setBase({ kind = "item", item = name, rate = name == POWER and 10000 or 1 })
					end,
				})
			end
		end
	end
	return out
end

function UI.renderList()
	clear(UI.list)
	local filter = FILTERS[App.settings.filter]
	UI.filterButton.Text = filter.text
	UI.filterButton.BackgroundColor3 = App.settings.filter ~= "all" and THEME.accent or THEME.button
	local candidates = App.mode == "machine" and recipeCandidates() or itemCandidates()
	table.sort(candidates, function(a, b)
		if a.score ~= b.score then
			return a.score < b.score
		end
		return a.id < b.id
	end)
	local shown = math.min(#candidates, RESULT_LIMIT)
	local w = UI.leftW - 24
	for index = 1, shown do
		local candidate = candidates[index]
		local row = button(UI.list, "", 0, (index - 1) * 42, w, 38, candidate.run, {
			BackgroundColor3 = candidate.picked and THEME.accent or THEME.row,
		})
		label(row, candidate.title, 8, 2, w - 14, 18, { FontFace = FONT.bold })
		label(row, candidate.sub, 8, 19, w - 14, 16, { TextSize = 12, TextColor3 = candidate.picked and THEME.text or THEME.dim })
	end
	local height = shown * 42
	if #candidates > shown or shown == 0 then
		label(UI.list, shown == 0 and filter.empty or "還有 " .. (#candidates - shown) .. " 筆，請輸入更精確的名稱",
			8, height + 4, w - 14, 20, { TextSize = 12, TextColor3 = THEME.dim })
		height = height + 28
	end
	UI.list.CanvasSize = UDim2.new(0, 0, 0, height)
end

function UI.renderAmount()
	local base = App.plan.base
	if base.kind == "machine" then
		UI.amountLabel.Text = "台數"
		UI.amountBox.Text = U.num(base.count)
	elseif base.item == POWER then
		UI.amountLabel.Text = "MF/s"
		UI.amountBox.Text = U.num(base.rate)
	else
		UI.amountLabel.Text = App.settings.perMinute and "每分鐘" or "每秒"
		UI.amountBox.Text = U.num(App.settings.perMinute and base.rate * 60 or base.rate)
	end
	for mode, object in pairs(UI.modeButtons) do
		object.BackgroundColor3 = App.mode == mode and THEME.accent or THEME.button
	end
	UI.baseLabel.Text = base.kind == "machine"
		and (App.db.byId[base.recipe].machine.zh .. "：" .. Core.recipeText(App.db, App.db.byId[base.recipe]))
		or ("目標：" .. App.db.items[base.item].zh)
end

function UI.renderSummary()
	local db, result = App.db, App.result
	local total = 0
	for _, node in ipairs(result.nodes) do
		total = total + node.whole
	end
	local parts = {
		total .. " 台機器", "造價 $" .. U.num(result.cost),
		"耗電 " .. U.power(result.powerUse), "發電 " .. U.power(result.powerGen),
	}
	local income = Core.income(db, result)
	if income > 0 then
		table.insert(parts, "產物出售 $" .. U.num(income * 60) .. "/分")
	end
	for _, item in ipairs({ "Coal", "Water", "Steam", "Crude Oil" }) do
		local flow = result.flow[item]
		if flow and flow.used > 0 then
			table.insert(parts, db.items[item].zh .. " " .. Core.rateText(item, flow.used, App.settings.perMinute))
		end
	end
	UI.summaryLabel.Text = table.concat(parts, "　｜　")

	local notes = {}
	for _, item in ipairs(U.sortedKeys(result.external)) do
		table.insert(notes, "缺 " .. db.items[item].zh .. " " .. Core.rateText(item, result.external[item], App.settings.perMinute))
	end
	for _, warning in ipairs(result.warnings) do
		table.insert(notes, warning)
	end
	local path, outside = App.lockedPath()
	if #path.nodes + #outside > 0 then
		table.insert(notes, "有機器未解鎖" .. (path.rp > 0 and "，還需 " .. U.comma(path.rp) .. " RP" or "") .. "（看「科技」）")
	end
	UI.noticeLabel.Text = #notes > 0 and table.concat(notes, "；")
		or "點機器標題可縮放產線；點左側原料換供應來源；點右側產物或「剩餘」往下做"
	UI.noticeLabel.TextColor3 = #notes > 0 and THEME.warn or THEME.dim
end

function UI.showView(view)
	App.view = view
	UI.canvas.Visible = view == "chart"
	UI.tablePage.Visible = view == "table"
	UI.techPage.Visible = view == "tech"
	UI.settingsPage.Visible = view == "settings"
	for name, object in pairs(UI.viewButtons) do
		object.BackgroundColor3 = name == view and THEME.accent or THEME.button
	end
	if view == "table" then
		UI.renderTable()
	elseif view == "tech" then
		UI.renderTech()
	elseif view == "settings" then
		UI.renderSettings()
	end
end

function UI.exportMenu()
	local db, layout, perMinute = App.db, App.layout, App.settings.perMinute
	local function copy(text, name)
		if type(setclipboard) ~= "function" then
			UI.toast("這個執行器不支援複製到剪貼簿")
			return
		end
		setclipboard(text)
		UI.toast(name .. "已複製到剪貼簿")
	end
	UI.openMenu("匯出", "SVG 會存到執行器的 workspace 資料夾，用瀏覽器就能開啟。", {
		{ text = "複製文字清單", sub = "機器台數、缺口、剩餘、電力、造價與要解鎖的科技", run = function()
			copy(Core.report(db, App.result, perMinute) .. App.techReport(), "文字清單")
		end },
		{ text = "複製 Mermaid 流程圖", sub = "可貼到 Notion、GitHub、mermaid.live", run = function()
			copy(Core.mermaid(db, layout, perMinute), "Mermaid 流程圖")
		end },
		{ text = "儲存 SVG 流程圖", sub = "IndustrialistPlan.svg", run = function()
			if type(writefile) ~= "function" then
				UI.toast("這個執行器不支援寫入檔案")
				return
			end
			writefile("IndustrialistPlan.svg", Core.svg(db, layout, perMinute))
			UI.toast("已儲存 IndustrialistPlan.svg")
		end },
	})
end

function UI.zeroWasteMenu()
	local plan = Core.zeroWaste(App.db, App.plan)
	if not plan then
		UI.toast("目前的產線沒有可以配平的生產機器")
		return
	end
	local options = {}
	local function describe(count)
		return "基準機器 " .. count .. " 台"
	end
	if plan.exact then
		table.insert(options, {
			text = "完全零浪費：" .. describe(plan.exact), sub = "所有生產機器都是整數台且 100% 滿載",
			run = function()
				App.scaleBase(plan.exact / plan.unit)
			end,
		})
	end
	if plan.near ~= plan.exact then
		table.insert(options, {
			text = "小規模近似：" .. describe(plan.near), sub = string.format("整體利用率 %.1f%%", plan.nearUse * 100),
			run = function()
				App.scaleBase(plan.near / plan.unit)
			end,
		})
	end
	UI.openMenu("零浪費倍率", plan.exact and "發電機只要供電足夠即可，不列入整數配平。"
		or "這條產線的比例沒有合理的整數解（需要上千台），以下是 60 台以內最省的選擇。", options)
end

-- ── 滑鼠指向機器的 HUD ──

local HUD_W = 380
local TONES = { text = THEME.text, dim = THEME.dim, good = THEME.good, warn = THEME.warn, bad = THEME.bad }
-- 位置每一幀跟著滑鼠；供需計算較重，最多每 0.5 秒一次，期間切換機器共用同一份結果
local HUD_REFRESH = 0.5
-- 滑鼠掃過機器之間的縫隙時先保留畫面，避免閃爍
local HUD_LINGER = 0.15

local Hud = { dirty = true, batteries = {}, points = {}, duty = {}, sampledAt = -math.huge }

function UI.setHud(enabled)
	App.settings.hud = enabled
	App.save()
	UI.hudButton.Text = enabled and "HUD：開" or "HUD：關"
	UI.hudButton.BackgroundColor3 = enabled and THEME.accent or THEME.button
	if not enabled then
		UI.hud.Visible = false
	end
	if App.view == "settings" and UI.views and UI.views.settings then
		UI.renderSettings()
	end
end

-- 電池電量每次只讀到總量，連續記錄幾秒才能換算成每秒變化
local function watchBattery(id, charge)
	local now = os.clock()
	local log = Hud.batteries[id]
	if not log or now - log[#log].at > 3 then
		log = {}
		Hud.batteries[id] = log
	end
	if #log == 0 or now - log[#log].at >= 0.4 then
		table.insert(log, { at = now, charge = charge })
	end
	while now - log[1].at > 10 do
		table.remove(log, 1)
	end
	local span = now - log[1].at
	return span >= 2 and (charge - log[1].charge) / span or nil
end

local DUTY_STEP, DUTY_SAMPLES = 0.1, 100
local POINT_WINDOW = 15

-- 供電不穩時研究站每秒都在開關，要連續取樣才看得出真正的運作時間
local function sampleResearch(now)
	if now - Hud.sampledAt < DUTY_STEP then
		return
	end
	Hud.sampledAt = now

	-- 花掉研究點後效率馬上改變，之前量到的速度不能再用
	local balance = ReplicatedStorage:FindFirstChild("ResearchPoints")
	if balance then
		if Hud.balance and balance.Value < Hud.balance then
			Hud.points, Hud.startedAt = {}, now
		end
		Hud.balance = balance.Value
	end
	local total, points = Game.totalResearch(), Hud.points
	-- 伺服器每秒加一次研究點，只在數值改變時記錄，換算才不會被取樣時機影響
	if total and (#points == 0 or total ~= points[#points].total) then
		table.insert(points, { at = now, total = total })
	end
	while #points > 0 and now - points[1].at > POINT_WINDOW do
		table.remove(points, 1)
	end

	if not Hud.snap then
		return
	end
	local on = {}
	for id, model in pairs(Hud.snap.models) do
		if STATION_TIER[model.name] and model.stateValue then
			on[id] = not IDLE_STATE[tostring(model.stateValue.Value)]
		end
	end
	table.insert(Hud.duty, on)
	if #Hud.duty > DUTY_SAMPLES then
		table.remove(Hud.duty, 1)
	end
end

local function measuredResearch(now)
	local points = Hud.points
	if #points < 2 then
		return now - Hud.startedAt > POINT_WINDOW and 0 or nil
	end
	local span = points[#points].at - points[1].at
	return span >= 3 and (points[#points].total - points[1].total) / span or nil
end

local function dutyOf(id)
	local on, count = 0, 0
	for _, sample in ipairs(Hud.duty) do
		if sample[id] ~= nil then
			count = count + 1
			on = on + (sample[id] and 1 or 0)
		end
	end
	return count > 0 and on / count or nil, count
end

local function researchOptions(now)
	return {
		tech = App.raw.tech, ctx = Game.researchContext(), measured = measuredResearch(now),
		active = function(id)
			local model = Hud.snap.models[id]
			return (dutyOf(id) or 0) > 0 or model.state ~= nil and not IDLE_STATE[model.state]
		end,
		duty = function(id)
			local duty, count = dutyOf(id)
			return count >= DUTY_SAMPLES / 2 and duty or nil
		end,
	}
end

-- AbsolutePosition 不含頂部列高度，滑鼠座標含，統一換成滑鼠座標
local function rectOf(object)
	local origin, size = object.AbsolutePosition, object.AbsoluteSize
	return { x = origin.X, y = origin.Y + GuiService:GetGuiInset().Y, w = size.X, h = size.Y }
end

local function overlap(a, b)
	local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	return w > 0 and h > 0 and w * h or 0
end

local function contains(rect, point)
	return point.X >= rect.x and point.Y >= rect.y and point.X <= rect.x + rect.w and point.Y <= rect.y + rect.h
end

-- 其他腳本的面板（藍圖、功能開關等）；外層常是透明的全螢幕容器，要往內找到有底色的框
function UI.otherPanels()
	local panels, seen = {}, {}
	local viewport = workspace.CurrentCamera.ViewportSize
	local function visit(object, depth)
		if not object:IsA("GuiObject") or not object.Visible then
			return
		end
		local size = object.AbsoluteSize
		if object.BackgroundTransparency < 0.9 and size.X >= 60 and size.Y >= 24 and size.X * size.Y < viewport.X * viewport.Y * 0.5 then
			table.insert(panels, object)
		elseif depth < 3 then
			for _, child in ipairs(object:GetChildren()) do
				visit(child, depth + 1)
			end
		end
	end
	for _, root in ipairs({ UI.gui.Parent, CoreGui }) do
		for _, gui in ipairs(root:GetChildren()) do
			if gui ~= UI.gui and not seen[gui] and gui:IsA("ScreenGui") and gui.Enabled then
				seen[gui] = true
				for _, child in ipairs(gui:GetChildren()) do
					visit(child, 1)
				end
			end
		end
	end
	return panels
end

-- 遊戲指向接口時的說明文字；外框是固定大小，只取有顯示的文字範圍
local function gameTips()
	local rects = {}
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	local info = playerGui and playerGui:FindFirstChild("Info")
	if info and info.Enabled then
		for _, child in ipairs(info.Frame:GetChildren()) do
			if child:IsA("TextLabel") and child.Visible and child.Text ~= "" then
				table.insert(rects, rectOf(child))
			end
		end
	end
	return rects
end

local function onOtherWindow(mouse)
	if UI.window.Visible and contains(rectOf(UI.window), mouse) then
		return true
	end
	for _, panel in ipairs(Hud.panels or {}) do
		if panel.Visible and contains(rectOf(panel), mouse) then
			return true
		end
	end
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	for _, object in ipairs(playerGui and playerGui:GetGuiObjectsAtPosition(mouse.X, mouse.Y - GuiService:GetGuiInset().Y) or {}) do
		if object.BackgroundTransparency < 0.5 then
			return true
		end
	end
	return false
end

local function targetUnderMouse()
	local mouse = UserInputService:GetMouseLocation()
	if onOtherWindow(mouse) then
		return nil
	end
	local ray = workspace.CurrentCamera:ViewportPointToRay(mouse.X, mouse.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, Hud.params)
	local object = hit and hit.Instance
	while object and object ~= workspace do
		if object:GetAttribute("Name") and object:GetAttribute("ID") then
			return object.Name
		end
		object = object.Parent
	end
	return nil
end

-- 左右各兩個方向，依序為右下、左下、右上、左上
local HUD_SIDES = { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }
local HUD_CORNERS = { topleft = { 0, 0 }, topright = { 1, 0 }, bottomleft = { 0, 1 }, bottomright = { 1, 1 } }

function UI.placeHud()
	-- 內容太長時縮到放得進畫面
	local viewport, inset = workspace.CurrentCamera.ViewportSize, GuiService:GetGuiInset().Y
	local scale = math.min(App.settings.hudScale, (viewport.Y - 16) / UI.hud.Size.Y.Offset)
	UI.hudScale.Scale = scale
	local w, h = HUD_W * scale, UI.hud.Size.Y.Offset * scale
	local right, bottom = viewport.X - w - 8, viewport.Y - h - 8

	local corner = HUD_CORNERS[App.settings.hudSpot]
	if corner then
		local top = math.min(inset + 8, bottom)
		UI.hud.Position = UDim2.new(0, corner[1] == 0 and 8 or right, 0, corner[2] == 0 and top or bottom)
		return
	end

	local mouse = UserInputService:GetMouseLocation()
	local blocks = gameTips()
	for _, panel in ipairs(Hud.panels) do
		if panel.Visible then
			table.insert(blocks, rectOf(panel))
		end
	end
	local cursor = { x = mouse.X - 12, y = mouse.Y - 12, w = 24, h = 24 }
	local function try(side)
		local wanted = side[1] > 0 and mouse.X + 22 or mouse.X - 22 - w
		local rect = {
			x = math.max(8, math.min(wanted, right)),
			y = math.max(8, math.min(side[2] > 0 and mouse.Y + 14 or mouse.Y - 14 - h, bottom)), w = w, h = h,
		}
		-- 被畫面邊緣推回來的那一側也算不合適
		local cost = overlap(rect, cursor) * 1000 + math.abs(rect.x - wanted)
		for _, block in ipairs(blocks) do
			cost = cost + overlap(rect, block)
		end
		return cost, rect
	end
	-- 目前的方向沒有擋到東西就不換，避免左右跳動
	local best, bestRect = math.huge, nil
	if Hud.side then
		best, bestRect = try(Hud.side)
	end
	if best > 0 then
		for _, side in ipairs(HUD_SIDES) do
			local cost, rect = try(side)
			if cost < best then
				best, bestRect, Hud.side = cost, rect, side
			end
		end
	end
	UI.hud.Position = UDim2.new(0, bestRect.x, 0, bestRect.y)
end

function UI.drawHud(card)
	local parts = { card.title, card.subtitle, card.verdict, card.status or "" }
	for _, line in ipairs(card.lines) do
		table.insert(parts, line.left .. "\t" .. (line.right or "") .. "\t" .. line.tone)
	end
	local content = table.concat(parts, "\n")
	if content == Hud.content then
		return
	end
	Hud.content = content
	clear(UI.hudBody)

	local body, inner = UI.hudBody, HUD_W - 24
	label(body, card.title, 12, 8, inner - 110, 20, { TextSize = 16, FontFace = FONT.bold })
	label(body, card.status or "", HUD_W - 122, 8, 110, 20, {
		TextSize = 12, TextColor3 = THEME.dim, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local y = 29
	if card.subtitle ~= "" then
		label(body, card.subtitle, 12, y, inner, 16, { TextSize = 12, TextColor3 = THEME.dim })
		y = y + 18
	end
	local chip = box(body, 12, y + 2, inner, 24, THEME.row)
	round(chip, 5)
	box(chip, 0, 0, 4, 24, TONES[card.tone])
	label(chip, card.verdict, 12, 0, inner - 18, 24, { TextColor3 = TONES[card.tone], FontFace = FONT.bold })
	y = y + 32

	for _, line in ipairs(card.lines) do
		if line.kind == "head" then
			label(body, line.left, 12, y + 3, inner, 16, { TextSize = 12, TextColor3 = THEME.dim, FontFace = FONT.bold })
			y = y + 20
		elseif line.kind == "row" then
			local name = line.item and rgb(Core.itemColor(App.db, line.item)) or THEME.dim
			label(body, line.left, 18, y, 130, 17, { TextSize = 12, TextColor3 = name })
			label(body, line.right, 130, y, HUD_W - 142, 17, {
				TextSize = 12, TextColor3 = TONES[line.tone], TextXAlignment = Enum.TextXAlignment.Right,
			})
			y = y + 18
		else
			local marker = line.tone == "dim" and "" or "● "
			local rows = math.ceil(U.textWidth(marker .. line.left) * 12 / (inner - 4))
			label(body, marker .. line.left, 12, y + 1, inner, rows * 16, {
				TextSize = 12, TextColor3 = TONES[line.tone], TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
			})
			y = y + rows * 16 + 3
		end
	end
	UI.hud.Size = UDim2.new(0, HUD_W, 0, y + 8)
	UI.hudBody.Size = UI.hud.Size
end

local function refreshAnalysis(id, now)
	if Hud.dirty or not Hud.snap.models[id] then
		Hud.snap, Hud.dirty = Game.snapshot(), false
		App.owned = Game.ownedCounts()
	end
	Game.readStates(Hud.snap)
	App.db.sellFactor = Game.sellFactor()
	Hud.live, Hud.db, Hud.at = Live.analyze(App.db, Hud.snap), App.db, now
	Hud.panels = UI.otherPanels()
end

function UI.updateHud()
	local now = os.clock()
	if UI.pinned and UI.pinDirty and now - (UI.pinAt or 0) >= 0.8 then
		UI.pinDirty, UI.pinAt = false, now
		App.owned = Game.ownedCounts()
		UI.renderPin()
	end
	if UI.auditActive then
		-- 場上連續變更（如複製貼上藍圖）時使用尾端防抖 1.0 秒，避免建到一半檢測亂跳；平時每 2.5 秒定期更新
		if UI.auditDirty then
			if now - (UI.auditDirtyAt or 0) >= 1.0 then
				UI.auditDirty, UI.auditAt = false, now
				UI.refreshAudit(true)
			end
		elseif now - (UI.auditAt or 0) >= 2.5 then
			UI.auditAt = now
			UI.refreshAudit(true)
		end
	end
	if App.settings.hud then
		sampleResearch(now)
	end
	local hudAllowed = App.settings.hud
		and (App.settings.hudMode ~= "hold" or UserInputService:IsKeyDown(keyCodeOf(App.settings.hudHoldKey, Enum.KeyCode.LeftAlt)))
	local id = hudAllowed and targetUnderMouse()
	if id then
		Hud.seen = now
	elseif hudAllowed and Hud.id and now - Hud.seen < HUD_LINGER then
		id = Hud.id
	else
		UI.hud.Visible = false
		Hud.id = nil
		return
	end

	-- 改設定會換掉 App.db，舊的計算結果不能沿用
	local stale = not Hud.live or Hud.db ~= App.db or now - Hud.at >= HUD_REFRESH
	if stale then
		refreshAnalysis(id, now)
	end
	if stale or id ~= Hud.id then
		if id ~= Hud.id then
			Hud.id, Hud.side = id, nil
		end
		local card = Live.describe(App.db, Hud.live, id, {
			perMinute = App.settings.perMinute, owned = App.owned, watch = watchBattery, research = researchOptions(now),
		})
		Hud.shown = card ~= nil
		if card then
			UI.drawHud(card)
		end
	end
	if Hud.shown then
		UI.placeHud()
	end
	UI.hud.Visible = Hud.shown
end

function UI.startHud()
	Hud.startedAt = os.clock()
	Hud.params = RaycastParams.new()
	Hud.params.FilterType = Enum.RaycastFilterType.Include
	Hud.params.FilterDescendantsInstances = Game.plotFolders()

	local function changed(object)
		if object:IsA("ObjectValue") or object:IsA("Model") then
			Hud.dirty = true
			if UI.pinned then
				UI.pinDirty = true
			end
			if UI.auditActive then
				UI.auditDirty = true
				UI.auditDirtyAt = os.clock()
			end
		end
	end
	local plots = workspace:FindFirstChild("Plots")
	if plots then
		track(plots.DescendantAdded:Connect(changed))
		track(plots.DescendantRemoving:Connect(changed))
	end
	track(RunService.RenderStepped:Connect(UI.updateHud))

	-- 只接收遊戲的解鎖通知；機器屬性與科技樹要等遊戲自己處理完才會更新
	local folder = ReplicatedStorage:FindFirstChild("Research")
	local unlock = folder and folder:FindFirstChild("Unlock")
	if unlock then
		track(unlock.OnClientEvent:Connect(function()
			task.wait(1)
			if App.alive then
				App.recompute(true)
				UI.renderList()
			end
		end))
	end
end

function UI.build()
	local viewport = workspace.CurrentCamera.ViewportSize
	UI.w = math.floor(math.max(820, math.min(1560, viewport.X - 60)))
	UI.h = math.floor(math.max(480, math.min(860, viewport.Y - 110)))
	UI.leftW = 270
	UI.contentW, UI.contentH = UI.w - UI.leftW - 24, UI.h - 36 - 92 - 8

	local gui = new("ScreenGui", {
		Name = "IndustrialistPlanner", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 900,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	UI.gui = gui

	UI.launcher = button(gui, "產線", 13, math.floor(viewport.Y * 0.7), 64, 34, function()
		if not UI.launcherMoved then
			UI.setVisible(not UI.window.Visible)
		end
	end, { BackgroundColor3 = THEME.accent, FontFace = FONT.bold })

	local window = box(gui, math.floor((viewport.X - UI.w) / 2), math.floor((viewport.Y - UI.h) / 2), UI.w, UI.h, THEME.window, {
		Active = true, ClipsDescendants = true,
	})
	round(window, 9)
	UI.window = window

	local bar = box(window, 0, 0, UI.w, 36, THEME.bar, { Active = true })
	UI.bar = bar
	label(bar, "Industrialist 產線規劃", 14, 0, 240, 36, { TextSize = 15, FontFace = FONT.bold })
	UI.pinButton = button(bar, "📌 釘選", UI.w - 554, 5, 68, 26, function()
		UI.setPinned(not UI.pinned, true)
	end)
	UI.checkButton = button(bar, "產線檢測", UI.w - 480, 5, 88, 26, function()
		UI.toggleAudit()
	end)
	UI.hudButton = button(bar, "", UI.w - 386, 5, 88, 26, function()
		UI.setHud(not App.settings.hud)
	end)
	button(bar, "重設路線", UI.w - 292, 5, 84, 26, function()
		App.plan.prod, App.plan.cons = {}, {}
		App.recompute()
		UI.toast("已恢復預設供應來源")
	end)
	button(bar, "匯出", UI.w - 202, 5, 60, 26, UI.exportMenu)
	button(bar, "重新整理", UI.w - 136, 5, 84, 26, function()
		App.recompute(true)
		UI.renderList()
		UI.toast("已重新計算並更新已放置的機器")
	end)
	button(bar, "×", UI.w - 44, 5, 34, 26, function()
		UI.setVisible(false)
	end, { TextSize = 18 })

	local left = box(window, 8, 44, UI.leftW, UI.h - 52, THEME.panel)
	round(left, 7)
	UI.modeButtons = {
		machine = button(left, "以機器台數", 8, 8, 124, 28, function()
			App.mode = "machine"
			UI.renderAmount()
			UI.renderList()
		end),
		item = button(left, "以目標產量", 138, 8, 124, 28, function()
			App.mode = "item"
			UI.renderAmount()
			UI.renderList()
		end),
	}
	UI.baseLabel = label(left, "", 10, 42, UI.leftW - 20, 18, { TextSize = 12, TextColor3 = THEME.warn })
	UI.amountLabel = label(left, "台數", 10, 64, 50, 28)
	button(left, "－", 62, 64, 30, 28, function()
		App.stepAmount(-1)
	end)
	UI.amountBox = textbox(left, "1", 96, 64, 130, 28, function(text)
		App.setAmount(text)
	end)
	button(left, "＋", 230, 64, 32, 28, function()
		App.stepAmount(1)
	end)
	UI.search = textbox(left, "", 8, 100, UI.leftW - 94, 30, nil, { PlaceholderText = "搜尋機器或物品" })
	UI.filterButton = button(left, "", UI.leftW - 80, 100, 72, 30, function()
		App.settings.filter = FILTERS[App.settings.filter].next
		App.save()
		UI.renderList()
	end)
	UI.search:GetPropertyChangedSignal("Text"):Connect(function()
		App.query = string.match(UI.search.Text, "^%s*(.-)%s*$")
		UI.renderList()
	end)
	UI.list = scroller(left, 8, 138, UI.leftW - 14, UI.h - 52 - 146)

	local rx = UI.leftW + 16
	UI.viewButtons = {
		chart = button(window, "流程圖", rx, 44, 80, 28, function()
			UI.showView("chart")
		end),
		table = button(window, "明細表", rx + 86, 44, 80, 28, function()
			UI.showView("table")
		end),
		tech = button(window, "科技", rx + 172, 44, 70, 28, function()
			UI.showView("tech")
		end),
		settings = button(window, "設定", rx + 248, 44, 70, 28, function()
			UI.showView("settings")
		end),
	}
	button(window, "零浪費倍率", rx + UI.contentW - 196, 44, 104, 28, UI.zeroWasteMenu)
	button(window, "適合畫面", rx + UI.contentW - 86, 44, 86, 28, function()
		UI.showView("chart")
		UI.fit(true)
	end)
	UI.summaryLabel = label(window, "", rx, 78, UI.contentW, 20, { FontFace = FONT.bold })
	UI.noticeLabel = label(window, "", rx, 99, UI.contentW, 18, { TextSize = 12, TextColor3 = THEME.dim })

	local top = 36 + 92 - 4
	UI.canvas = box(window, rx, top, UI.contentW, UI.contentH, THEME.canvas, { Active = true, ClipsDescendants = true })
	round(UI.canvas, 6)
	UI.world = box(UI.canvas, 0, 0, 1, 1)
	UI.worldScale = new("UIScale", { Scale = 1 }, UI.world)
	UI.tablePage = scroller(window, rx, top, UI.contentW, UI.contentH, THEME.canvas)
	UI.techPage = scroller(window, rx, top, UI.contentW, UI.contentH, THEME.canvas)
	UI.settingsPage = scroller(window, rx, top, UI.contentW, UI.contentH, THEME.canvas)

	UI.hud = box(gui, 0, 0, HUD_W, 60, THEME.window, { Visible = false, ZIndex = 5, BackgroundTransparency = 0.06 })
	round(UI.hud, 8)
	UI.hudScale = new("UIScale", { Scale = App.settings.hudScale }, UI.hud)
	UI.hudBody = box(UI.hud, 0, 0, HUD_W, 60)

	local pinW = 292
	UI.pinCard = box(gui, math.max(12, viewport.X - pinW - 14), 86, pinW, 180, THEME.window, {
		Visible = false, Active = true, ClipsDescendants = true, ZIndex = 12, BackgroundTransparency = 0.08,
	})
	round(UI.pinCard, 8)
	UI.pinBar = box(UI.pinCard, 0, 0, pinW, 30, THEME.bar, { Active = true, ZIndex = 13 })
	UI.pinTitle = label(UI.pinBar, "📌 已釘選產線", 8, 0, pinW - 108, 30, { TextSize = 13, FontFace = FONT.bold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 14 })
	UI.pinCheckButton = button(UI.pinBar, "檢測", pinW - 96, 4, 38, 22, function()
		UI.toggleAudit()
	end, { TextSize = 12, ZIndex = 14 })
	button(UI.pinBar, "展開", pinW - 54, 4, 28, 22, function()
		UI.setVisible(true)
	end, { TextSize = 11, ZIndex = 14 })
	button(UI.pinBar, "×", pinW - 24, 4, 20, 22, function()
		UI.setPinned(false)
	end, { TextSize = 14, ZIndex = 14 })
	UI.pinList = scroller(UI.pinCard, 6, 34, pinW - 12, 114, THEME.canvas)
	UI.pinList.ZIndex = 13
	UI.pinStatus = label(UI.pinCard, "拖曳標題列移動｜場上變更自動更新", 8, 152, pinW - 16, 22, {
		TextSize = 11, TextColor3 = THEME.dim, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 13,
	})

	UI.toastLabel = label(window, "", rx + 20, UI.h - 48, UI.contentW - 40, 30, {
		BackgroundTransparency = 0, BackgroundColor3 = THEME.accent, TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false, ZIndex = 40, FontFace = FONT.bold,
	})
	round(UI.toastLabel, 6)
end

function UI.setVisible(visible)
	UI.window.Visible = visible
	if visible and App.db then
		App.owned = Game.ownedCounts()
		UI.renderList()
	end
end

local AUDIT_COLORS = {
	bad = { fill = Color3.fromRGB(255, 65, 65), outline = Color3.fromRGB(255, 130, 130) },
	warn = { fill = Color3.fromRGB(255, 185, 45), outline = Color3.fromRGB(255, 225, 120) },
	good = { fill = Color3.fromRGB(70, 220, 120), outline = Color3.fromRGB(150, 255, 185) },
}

function UI.renderPin()
	if not UI.pinCard or not App.result or not App.db then
		return
	end
	local base = App.plan and App.plan.base
	local title = "📌 產線"
	if base then
		if base.kind == "machine" and App.db.byId[base.recipe] then
			title = "📌 " .. App.db.byId[base.recipe].machine.zh .. " ×" .. U.num(base.count)
		elseif base.kind == "item" and App.db.items[base.item] then
			title = "📌 " .. App.db.items[base.item].zh .. " " .. Core.rateText(base.item, base.rate, App.settings.perMinute)
		end
	end
	UI.pinTitle.Text = title

	clear(UI.pinList)
	local y = 4
	local needByMachine, order = {}, {}
	for _, node in ipairs(App.result.nodes) do
		local m = node.recipe.machine
		if not needByMachine[m.name] then
			needByMachine[m.name] = { zh = m.zh, whole = 0 }
			table.insert(order, m.name)
		end
		needByMachine[m.name].whole = needByMachine[m.name].whole + (node.whole or 0)
	end

	local listW = UI.pinList.AbsoluteSize.X > 0 and UI.pinList.AbsoluteSize.X or 280
	for index, name in ipairs(order) do
		local entry = needByMachine[name]
		local have = App.owned[name] or 0
		local done = have >= entry.whole
		local rowBg = box(UI.pinList, 2, y, listW - 10, 24, index % 2 == 1 and THEME.row or THEME.rowAlt, { ZIndex = 14 })
		round(rowBg, 4)
		label(rowBg, entry.zh, 6, 0, listW - 106, 24, { TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 15 })
		label(rowBg, string.format("%d / %d 台%s", have, entry.whole, done and " ✔" or ""), listW - 98, 0, 84, 24, {
			TextSize = 12, FontFace = FONT.bold, TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = done and THEME.good or THEME.warn, ZIndex = 15,
		})
		y = y + 27
	end
	if App.result.powerUse > 0 or App.result.powerGen > 0 then
		local pText = (App.result.powerUse > 0 and ("耗電 " .. U.power(App.result.powerUse)) or "")
			.. (App.result.powerUse > 0 and App.result.powerGen > 0 and "｜" or "")
			.. (App.result.powerGen > 0 and ("發電 " .. U.power(App.result.powerGen)) or "")
		label(UI.pinList, pText, 6, y, listW - 14, 20, { TextSize = 11, TextColor3 = THEME.dim, ZIndex = 14 })
		y = y + 22
	end
	UI.pinList.CanvasSize = UDim2.new(0, 0, 0, y + 4)

	local bodyH = math.max(58, math.min(260, y + 6))
	local totalH = 34 + bodyH + 28
	UI.pinCard.Size = UDim2.new(0, UI.pinCard.Size.X.Offset, 0, totalH)
	UI.pinList.Size = UDim2.new(0, UI.pinList.Size.X.Offset, 0, bodyH)
	UI.pinStatus.Position = UDim2.new(0, 8, 0, 34 + bodyH + 3)
end

function UI.setPinned(pinned, collapse)
	if pinned and (not App.result or #App.result.nodes == 0) then
		UI.toast("請先選好產線與分支再釘選")
		return
	end
	UI.pinned = pinned
	if UI.pinButton then
		UI.pinButton.Text = pinned and "📌 已釘" or "📌 釘選"
		UI.pinButton.BackgroundColor3 = pinned and THEME.accent or THEME.button
	end
	if UI.pinCard then
		UI.pinCard.Visible = pinned
	end
	if pinned then
		App.owned = Game.ownedCounts()
		UI.renderPin()
		if collapse then
			UI.setVisible(false)
		end
	end
end

function UI.clearAudit()
	UI.auditActive = false
	UI.auditDirty = false
	UI.auditDirtyAt = 0
	UI.auditAllGood = nil
	UI.auditAt = 0
	if UI.auditFolder then
		UI.auditFolder:Destroy()
		UI.auditFolder = nil
	end
	if UI.auditBoxFolder then
		UI.auditBoxFolder:Destroy()
		UI.auditBoxFolder = nil
	end
	if UI.checkButton then
		UI.checkButton.Text = "產線檢測"
		UI.checkButton.BackgroundColor3 = THEME.button
	end
	if UI.pinCheckButton then
		UI.pinCheckButton.Text = "檢測"
		UI.pinCheckButton.BackgroundColor3 = THEME.button
	end
	if UI.pinStatus then
		UI.pinStatus.Text = "拖曳標題列移動｜場上變更自動更新"
		UI.pinStatus.TextColor3 = THEME.dim
	end
end

local AUDIT_MAX_HIGHLIGHTS = 28

local function ensureAuditBoxFolder()
	if UI.auditBoxFolder and UI.auditBoxFolder.Parent then
		return UI.auditBoxFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "IndustrialistAuditBoxes"
	local ok = pcall(function()
		folder.Parent = CoreGui
	end)
	if not ok or not folder.Parent then
		folder.Parent = workspace
	end
	UI.auditBoxFolder = folder
	return folder
end

function UI.refreshAudit(silent)
	if not App.db or not UI.gui then
		return
	end
	local snap = Game.snapshot()
	Game.readStates(snap)
	local live = Live.analyze(App.db, snap)
	local marks, rawSummary, allGood = Live.audit(App.db, live, App.result, App.plan)
	local flowTitle = App.flowTitle and App.flowTitle() or ""
	local summary = (flowTitle ~= "" and ("【" .. flowTitle .. "】") or "") .. rawSummary
	local prevAllGood = UI.auditAllGood
	UI.auditAllGood = allGood
	UI.auditAt = os.clock()

	if #marks == 0 then
		if UI.auditFolder then
			UI.auditFolder:Destroy()
			UI.auditFolder = nil
		end
		if UI.auditBoxFolder then
			UI.auditBoxFolder:Destroy()
			UI.auditBoxFolder = nil
		end
		if not silent then
			UI.clearAudit()
			UI.toast(summary)
		else
			if UI.pinStatus then
				UI.pinStatus.Text = summary
				UI.pinStatus.TextColor3 = THEME.dim
			end
		end
		return
	end

	local folder = UI.auditFolder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "AuditHighlights"
		folder.Parent = UI.gui
		UI.auditFolder = folder
	end
	local boxFolder = (#marks > AUDIT_MAX_HIGHLIGHTS) and ensureAuditBoxFolder() or UI.auditBoxFolder

	-- 差異更新標記：
	-- 前 28 個使用 Highlight（掛於 UI.gui）；
	-- 第 29 個起改用同色 SelectionBox，且必須直接掛在 CoreGui / workspace（ScreenGui 內不會渲染 3D SelectionBox）
	local existing = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Highlight") then
			existing[child.Name] = child
		end
	end
	if boxFolder and boxFolder.Parent then
		for _, child in ipairs(boxFolder:GetChildren()) do
			if child:IsA("SelectionBox") then
				existing[child.Name] = child
			end
		end
	end

	local keep = {}
	for index, mark in ipairs(marks) do
		local useHighlight = index <= AUDIT_MAX_HIGHLIGHTS
		local wantClass = useHighlight and "Highlight" or "SelectionBox"
		local targetParent = useHighlight and folder or boxFolder
		local name = "Audit_" .. mark.id
		keep[name] = true
		local palette = AUDIT_COLORS[mark.level] or AUDIT_COLORS.warn
		local obj = existing[name]
		if obj and (obj.ClassName ~= wantClass or obj.Parent ~= targetParent) then
			obj:Destroy()
			obj = nil
		end
		if not obj then
			obj = Instance.new(wantClass)
			obj.Name = name
			if useHighlight then
				obj.FillTransparency = 0.48
				obj.OutlineTransparency = 0
				obj.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			else
				obj.LineThickness = 0.12
				obj.SurfaceTransparency = 0.55
			end
			obj.Parent = targetParent
		end
		if obj.Adornee ~= mark.instance then
			obj.Adornee = mark.instance
		end
		if useHighlight then
			if obj.FillColor ~= palette.fill then
				obj.FillColor = palette.fill
			end
			if obj.OutlineColor ~= palette.outline then
				obj.OutlineColor = palette.outline
			end
		else
			if obj.Color3 ~= palette.outline then
				obj.Color3 = palette.outline
			end
			if obj.SurfaceColor3 ~= palette.fill then
				obj.SurfaceColor3 = palette.fill
			end
		end
	end

	for name, obj in pairs(existing) do
		if not keep[name] then
			obj:Destroy()
		end
	end

	UI.auditActive = true
	if UI.checkButton then
		UI.checkButton.Text = "清除標記"
		UI.checkButton.BackgroundColor3 = allGood and THEME.good or THEME.bad
	end
	if UI.pinCheckButton then
		UI.pinCheckButton.Text = "清除"
		UI.pinCheckButton.BackgroundColor3 = allGood and THEME.good or THEME.bad
	end
	if UI.pinStatus then
		UI.pinStatus.Text = summary
		UI.pinStatus.TextColor3 = allGood and THEME.good or THEME.warn
	end

	if not silent then
		UI.toast(summary)
	elseif allGood and prevAllGood == false then
		UI.toast(summary)
	end
end

function UI.toggleAudit()
	if UI.auditActive then
		UI.clearAudit()
		UI.toast("已清除產線發光標記")
		return
	end
	if not App.db then
		return
	end
	if not App.flowPicked then
		if UI.window and not UI.window.Visible then
			UI.setVisible(true)
		end
		UI.toast("請先在左側清單選擇對應的流程圖，再按下「產線檢測」")
		return
	end
	UI.refreshAudit(false)
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function UI.bindInput()
	local drag
	local function dragger(object, start, move)
		object.InputBegan:Connect(function(input)
			if isPress(input) then
				local originX, originY = start()
				drag = { x = input.Position.X, y = input.Position.Y, ox = originX, oy = originY, move = move }
			end
		end)
	end
	dragger(UI.bar, function()
		return UI.window.Position.X.Offset, UI.window.Position.Y.Offset
	end, function(x, y)
		UI.window.Position = UDim2.new(0, x, 0, y)
	end)
	dragger(UI.pinBar, function()
		return UI.pinCard.Position.X.Offset, UI.pinCard.Position.Y.Offset
	end, function(x, y)
		UI.pinCard.Position = UDim2.new(0, x, 0, y)
	end)
	dragger(UI.launcher, function()
		UI.launcherMoved = false
		return UI.launcher.Position.X.Offset, UI.launcher.Position.Y.Offset
	end, function(x, y, dx, dy)
		-- 小於 5 像素視為點擊，避免手抖就變成拖曳
		if UI.launcherMoved or math.abs(dx) + math.abs(dy) > 5 then
			UI.launcherMoved = true
			UI.launcher.Position = UDim2.new(0, x, 0, y)
		end
	end)
	dragger(UI.canvas, function()
		return UI.panX, UI.panY
	end, function(x, y)
		UI.panX, UI.panY = x, y
		applyView()
	end)
	UI.canvas.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not UI.menuShade then
			UI.zoomAt(input.Position, input.Position.Z)
		end
	end)

	track(UserInputService.InputChanged:Connect(function(input)
		if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local dx, dy = input.Position.X - drag.x, input.Position.Y - drag.y
			drag.move(drag.ox + dx, drag.oy + dy, dx, dy)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			drag = nil
		end
	end))
	track(UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if UI.capturingKey then
			local field = UI.capturingKey
			UI.capturingKey = nil
			if input.KeyCode == Enum.KeyCode.Escape then
				UI.renderSettings()
				UI.toast("已取消按鍵綁定")
			elseif input.KeyCode ~= Enum.KeyCode.Unknown then
				App.settings[field] = input.KeyCode.Name
				App.save()
				UI.renderSettings()
				UI.toast("已綁定按鍵為：" .. keyLabel(input.KeyCode.Name))
			end
			return
		end
		if UserInputService:GetFocusedTextBox() then
			return
		elseif input.KeyCode == keyCodeOf(App.settings.toggleKey, TOGGLE_KEY) then
			UI.setVisible(not UI.window.Visible)
		elseif input.KeyCode == keyCodeOf(App.settings.hudKey, HUD_KEY) then
			UI.setHud(not App.settings.hud)
		end
	end))

	-- 滾輪在視窗上時不要連帶縮放遊戲鏡頭
	ContextActionService:BindActionAtPriority("IndustrialistPlannerWheel", function(_, _, input)
		local origin, size = UI.window.AbsolutePosition, UI.window.AbsoluteSize
		local px, py = input.Position.X - origin.X, input.Position.Y - origin.Y
		if UI.window.Visible and px >= 0 and py >= 0 and px <= size.X and py <= size.Y then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, 5000, Enum.UserInputType.MouseWheel)
end

-- ═══════════════════════════════════════════════════════════════
--  10. 操作與啟動
-- ═══════════════════════════════════════════════════════════════

function App.recompute(rebuild)
	App.owned = Game.ownedCounts()
	if rebuild then
		Game.updateLocks(App.raw, App.owned)
		App.db = Core.compile(App.raw, App.settings)
		if not validPlan(App.db, App.plan) then
			App.plan = App.defaultPlan()
		end
	end
	App.db.sellFactor = Game.sellFactor()
	App.result = Core.solve(App.db, App.plan)
	App.layout = Core.layout(App.db, App.result, { powerLines = App.settings.powerLines })
	UI.renderAmount()
	UI.renderSummary()
	UI.renderChart()
	if App.view == "table" then
		UI.renderTable()
	elseif App.view == "tech" then
		UI.renderTech()
	end
	if UI.pinned then
		UI.renderPin()
	end
	if UI.auditActive then
		UI.auditDirty = true
		UI.auditDirtyAt = os.clock()
	end
	App.save()
end

-- 這條產線還要研究的科技；outside 是科技樹沒有的機器（活動、贈送、通行證）
function App.lockedPath()
	local tech, goals, outside, seen = App.raw.tech, {}, {}, {}
	for _, node in ipairs(App.result.nodes) do
		local machine = node.recipe.machine
		if machine.locked and not seen[machine.name] then
			seen[machine.name] = true
			local goal = tech.byMachine[machine.name]
			if goal then
				table.insert(goals, goal)
			else
				table.insert(outside, machine.zh)
			end
		end
	end
	return Tech.path(tech, goals, Game.researchContext()), outside
end

function App.techReport()
	local path, outside = App.lockedPath()
	if #path.nodes + #outside == 0 then
		return ""
	end
	local lines = { "", "【要解鎖的科技】共 " .. U.comma(path.rp) .. " RP" }
	for index, node in ipairs(path.nodes) do
		table.insert(lines, index .. ". " .. Tech.title(App.db, node) .. "（" .. node.name .. "）　" .. U.comma(node.price) .. " RP")
	end
	if #outside > 0 then
		table.insert(lines, "不在科技樹：" .. table.concat(outside, "、"))
	end
	return table.concat(lines, "\n")
end

function App.defaultPlan()
	local id = "ElectricFurnace#2"
	local recipe = App.db.byId[id] or App.db.recipes[1]
	return {
		base = { kind = "machine", recipe = recipe.id, count = math.max(1, App.owned[recipe.machine.name] or 1) },
		prod = {}, cons = {},
	}
end

function App.flowTitle()
	local base = App.plan and App.plan.base
	if not base or not App.db then
		return ""
	end
	if base.kind == "machine" and App.db.byId[base.recipe] then
		return App.db.byId[base.recipe].machine.zh .. " ×" .. U.num(base.count)
	elseif base.kind == "item" and App.db.items[base.item] then
		return App.db.items[base.item].zh
	end
	return ""
end

function App.setBase(base)
	App.flowPicked = true
	App.plan.base = base
	-- 下游選擇是針對前一條產線的剩餘物，換基準後會變成不相干的機器
	App.plan.cons = {}
	App.recompute()
	UI.renderList()
	UI.fit()
end

function App.scaleBase(factor)
	local base = App.plan.base
	local field = base.kind == "machine" and "count" or "rate"
	local value = base[field] * factor
	local nearest = math.floor(value + 0.5)
	if nearest > 0 and math.abs(value - nearest) < 1e-6 then
		value = nearest
	end
	base[field] = value
	App.recompute()
	UI.fit()
end

function App.setAmount(text)
	local value = U.parsePower(string.gsub(text, "%s", "") .. "MF")
	local base = App.plan.base
	if not value or value <= 0 then
		UI.toast("請輸入大於 0 的數字")
		UI.renderAmount()
		return
	end
	if base.kind == "machine" then
		base.count = value
	else
		base.rate = (App.settings.perMinute and base.item ~= POWER) and value / 60 or value
	end
	App.recompute()
	UI.fit()
end

function App.stepAmount(direction)
	local base = App.plan.base
	if base.kind == "machine" then
		base.count = direction > 0 and math.floor(base.count + 1 + 1e-6) or math.max(1, math.ceil(base.count - 1 - 1e-6))
	else
		base.rate = direction > 0 and base.rate * 2 or base.rate / 2
	end
	App.recompute()
	UI.fit()
end

function App.Unload()
	App.alive = false
	UI.clearAudit()
	for _, connection in ipairs(App.connections) do
		connection:Disconnect()
	end
	ContextActionService:UnbindAction("IndustrialistPlannerWheel")
	if UI.gui then
		UI.gui:Destroy()
	end
	if ENV.__IndustrialistPlanner == App then
		ENV.__IndustrialistPlanner = nil
	end
end

local function mountHiddenGui(gui)
	if type(gethui) == "function" then
		local ok = pcall(function()
			gui.Parent = gethui()
		end)
		if ok and gui.Parent then
			return
		end
	end
	local ok = pcall(function()
		gui.Parent = CoreGui
	end)
	if not ok or not gui.Parent then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
end

ENV.__IndustrialistPlanner = App

local savedPlan = App.load()
App.raw = Game.loadIsolated()
-- 讀取期間腳本可能被重新執行，舊的這一份就不要再建介面
if App.alive then
	App.owned = Game.ownedCounts()
	Game.updateLocks(App.raw, App.owned)
	App.db = Core.compile(App.raw, App.settings)
	if validPlan(App.db, savedPlan) then
		App.plan = { base = savedPlan.base, prod = {}, cons = {} }
		for item, choice in pairs(savedPlan.prod or {}) do
			if choice == "ext" or App.db.byId[choice] then
				App.plan.prod[item] = choice
			end
		end
		for item, choice in pairs(savedPlan.cons or {}) do
			if App.db.byId[choice] then
				App.plan.cons[item] = choice
			end
		end
	else
		App.plan = App.defaultPlan()
	end
	App.mode = App.plan.base.kind

	loadFont()
	UI.build()
	UI.bindInput()
	mountHiddenGui(UI.gui)
	App.recompute()
	UI.renderList()
	UI.showView("chart")
	UI.fit()
	UI.setHud(App.settings.hud)
	UI.startHud()
end
