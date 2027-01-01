--[[
	Industrialist 整合全功能（單檔三大表格統一架構）

	採用三大頂層表格架構，徹底避免 Luau 主區塊 200 個 local 區域變數上限：
	  - Gametable    ：遊戲服務、玩家、遠程物件與遊戲常數／名詞字典
	  - Scripttable  ：設定檔、介面主題、各功能狀態、藍圖自動複製列表與本地藍圖庫
	  - Mainfunction ：所有子系統模組建置函式與統一啟動／卸載流程

	整合模組（全數內建於單檔，無需額外獨立腳本）：
	  1. 產線規劃（流程圖／明細表／科技／設定／HUD／釘選卡片／產線與電力單桿電池吞吐量檢測／高效配方提示）
	  2. 藍圖複製貼上（整合於「工具」分頁：自動複製列表 上次複製|物件數|價錢|儲存 → 2級彈窗命名存本地、底座定位預覽＋金色中心點、本地藍圖庫、JSON 匯入匯出）
	  3. 電線距離顯示（游標即時距離、上限與超距反向接線提示，工具頁一鍵開關）
	  4. 防掛機 Anti-AFK（Idled 攔截 + 低頻保活心跳，工具頁一鍵開關與保活計數）
	  5. 背包管道排序（依管道類型與形狀／長度階層自動排序背包 Pipes，工具頁一鍵開關）
	  6. 中文擴充自動載入（讀取 workspace\Tsetingnil_script\keysystem.json，語言為中文時自動載入「中文智慧搜尋」與「遊戲漢化」，工具頁提供獨立開關）
	  7. 關閉汙染介面（隱藏汙染霧氣、色調濾鏡與畫面雜訊）與汙染資訊 HUD（螢幕最上方顯示汙染百分比、每小時變化率與售價倍率），工具頁兩個獨立開關
	  8. 管線與電線自動化（自動尋路接管、流向檢測反轉、等級替換、批量全連接接電、薄底板選取與多節點篩選，獨立簡易操作面板與可自訂快捷鍵）
	  9. 停止風機轉動（五種風力發電機的葉片改為靜止，降低低階手機／電腦負擔，只影響本機畫面，工具頁一鍵開關）

	快捷鍵：F6 開關主介面｜F7 開關 HUD｜F8 開關管線／電線簡易操作面板（皆可於設定或面板自訂）｜Ctrl+C 複製藍圖｜Ctrl+V 預覽貼上｜R 旋轉｜G 網格｜Esc 取消
	卸載還原：getgenv().__IndustrialistAllInOne.Unload()
]]

if game.GameId ~= 3448264866 then
	return
end

-- 頂層僅宣告三大統一表格（主區塊頂層 local = 3，永不觸及 200 限制）
local Gametable = {}
local Scripttable = {}
local Mainfunction = {}

-- ═══════════════════════════════════════════════════════════════
--  1. Gametable 初始化（遊戲服務、遠程與常數表）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.InitGameTable()
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local UserInputService = game:GetService("UserInputService")
	local ContextActionService = game:GetService("ContextActionService")
	local LocalizationService = game:GetService("LocalizationService")
	local CoreGui = game:GetService("CoreGui")
	local GuiService = game:GetService("GuiService")
	local CollectionService = game:GetService("CollectionService")
	local VirtualUser = game:GetService("VirtualUser")
	local Lighting = game:GetService("Lighting")

	local LocalPlayer = Players.LocalPlayer
	local PlayerGui = LocalPlayer and LocalPlayer:WaitForChild("PlayerGui")
	local POWER = "@power"
	local SCRUB = "@scrub"
	local SCRUB_RATES = {
		Scrubber = {
			["Water"] = 3.24,
			["Filtered Water"] = 3.57,
			["Distilled Water"] = 6.29,
		},
		TreeScrubber = {
			["Water"] = 3.88,
		},
	}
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
		TreeScrubber = "樹木洗滌器", FiltrationPlant = "過濾廠", WaterTreatmentPlant = "水處理廠",
		PressurizedWaterFilter = "加壓濾水器", BottlingPlant = "裝瓶廠",
		UndergroundWasteFacility = "地下廢棄物儲存設施", LiquidDump = "液體傾倒場", ItemDump = "物品傾倒場",
		Polisher = "凝結水精處理機", SteamCondenser = "蒸汽冷凝器", CompactCoalPowerPlant = "小型燃煤電廠",
		ElectricWaterHeater = "電熱水器", WaterPump = "水泵", WaterPump2 = "水泵 2", SteamTurbine = "蒸汽渦輪機",
		SmallTurbine = "小型渦輪機", LargeTurbine = "大型渦輪機", SolarPanel = "太陽能板",
		SolarPanel2 = "太陽能板 2", SolarPanel3 = "太陽能板 3", ["4PanelSolar"] = "四面太陽能板",
		SolarFarm1 = "太陽能農場", WindTurbine1 = "風力發電機 1", WindTurbine2 = "風力發電機 2",
		WindTurbine3 = "風力發電機 3", WindTurbine4 = "風力發電機 4",
		["3TurbineWind"] = "三葉輪風力發電機", RTG = "放射性同位素熱電機 RTG", HandCrank = "手搖發電機", HandCrankMK2 = "手搖發電機 MK2",
		EnergyWheel = "能量轉輪", CoalPowerPlant = "燃煤電廠", NuclearPowerPlant = "核電廠", GeothermalWell = "地熱井",
		TurbineGenerator = "模組化渦輪發電機", GasTurbineGenerator = "燃氣渦輪發電機", DieselEngineController = "柴油引擎控制器",
		Tree = "樹木農場的樹",
	}

	local ITEM_ZH = {
		[POWER] = "電力",
		[SCRUB] = "除汙染",
		Water = "水", ["Filtered Water"] = "過濾水", ["Distilled Water"] = "蒸餾水", ["Contaminated Water"] = "汙染水",
		["Concentrated Salt Solution"] = "濃鹽水", ["Water Bottle"] = "瓶裝水", ["Cheap Water Bottle"] = "廉價瓶裝水",
		["Residue Bottle"] = "殘渣瓶",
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
	-- curve 是 Wiki 記載的「蒸氣溫度 → 發電量」表，兩點之間線性內插；沒填實測值時規劃器以此估算
	local LARGE_TURBINE_CURVE = { { 0, 0 }, { 100, 132030 }, { 110, 132100 }, { 150, 264010 }, { 155, 264100 }, { 300, 495040 }, { 400, 514860 } }
	local MEASURED = {
		{ machine = "SteamTurbine", inputs = { { "Steam", 3 } }, outputs = { { "Water", 0.1 } }, always = true,
			curve = { { 0, 0 }, { 100, 2400 }, { 110, 2401 }, { 150, 4800 }, { 155, 4801 }, { 400, 9361 } } },
		{ machine = "SmallTurbine", inputs = { { "Steam", 18 } }, outputs = { { "Water", 0.6 } }, always = true,
			curve = LARGE_TURBINE_CURVE, curveScale = 128.71 / 516.06 },
		{ machine = "LargeTurbine", inputs = { { "Steam", 90 } }, outputs = { { "Water", 3 } }, always = true, curve = LARGE_TURBINE_CURVE },
		{ machine = "TreeScrubber", inputs = { { "Water", 18 } }, outputs = { { "Residue", 6 } }, scrub = 3.88, always = true,
			note = "免電力，僅吃一般水；0% 汙染時除汙 -3.88%/h（負汙染漸降，-1500% 停止）；殘渣勿排液體傾倒場" },
		{ machine = "SolarPanel", range = { 120, 240 } }, { machine = "SolarPanel2", range = { 0, 5000 } },
		{ machine = "SolarPanel3", range = { 0, 29700 } },
		-- 每個 16 分鐘的日夜循環只有約 20 秒發出 3.3 MMF/s
		{ machine = "4PanelSolar", average = 3300000 * 20 / 960 }, { machine = "SolarFarm1", range = { 0, 664100 } },
		{ machine = "WindTurbine1", range = { 700, 4970 } }, { machine = "WindTurbine2", range = { 2350, 16240 } },
		{ machine = "WindTurbine3", range = { 10370, 68720 } }, { machine = "WindTurbine4", range = { 31560, 208560 } },
		{ machine = "3TurbineWind", range = { 9280, 98400 } },
		{ machine = "Tree", item = "Oak Log" },
	}

	local WEATHER_POWER = {}
	for _, spec in ipairs(MEASURED) do
		WEATHER_POWER[spec.machine] = spec.range
	end

	-- 遊戲 Shop 沒有配方的發電設備與熱源，數值取自 Industrialist Wiki（2026-12 查閱，對應遊戲 v1.1）。
	-- 只給產線規劃使用，不參與實況分析，也不會被自動選為預設路線。
	-- power 正值＝每台發電量；use＝每台耗電；parts＝整組零件，用來計算造價
	local function gasTurbine(blades, chambers, compressors, intakes)
		return {
			GasTurbineGenerator = 1, GasTurbineExhaust = 1, GasTurbineLargeCompressor = 1, GasTurbineAirIntake1 = 1,
			GasTurbineBlades = blades, GasTurbineCombustionChamber1 = chambers,
			GasTurbineMediumCompressor = compressors, GasTurbineAirIntake2 = intakes,
		}
	end
	local GAS_TURBINE_NOTE = "輸出為高壓電（HV），接一般機器需經高壓變壓器；啟動時需外部高壓電"
	local PLANTS = {
		{ id = "MDE6", machine = "DieselEngineController", zh = "模組化柴油引擎（6 汽缸）", power = 1340000,
			inputs = { { "Refined Diesel", 0.086 } },
			parts = { DieselEngineController = 1, DieselEngineCrankshaft = 8, DieselEngineCylinder = 6, DieselEngineGenerator = 1,
				DieselEngineAirInput = 1, DieselEngineFuelInput = 1, DieselEngineExhaust = 1 },
			note = "空燃比 16、油門 100%；其他柴油也能用，但耗量較高且 Wiki 沒有數據" },
		{ id = "MDE32", machine = "DieselEngineController", zh = "模組化柴油引擎（32 汽缸）", power = 3000000,
			inputs = { { "Refined Diesel", 0.092 } },
			parts = { DieselEngineController = 1, DieselEngineCrankshaft = 19, DieselEngineCrankshaftSideways = 1, DieselEngineCylinder = 32,
				DieselEngineGenerator = 2, DieselEngineAirInput = 1, DieselEngineFuelInput = 1, DieselEngineExhaust = 1 },
			note = "空燃比 14、油門 59%；其他柴油也能用，但耗量較高且 Wiki 沒有數據" },
		{ id = "GT240", machine = "GasTurbineGenerator", zh = "燃氣渦輪（4:2:4:9＋機油）", power = 52500000,
			inputs = { { "Methane", 240 }, { "Machine Oil", 0.75 } }, parts = gasTurbine(4, 2, 4, 9),
			note = "葉片:燃燒室:中壓縮機:進氣口2；" .. GAS_TURBINE_NOTE },
		{ id = "GT360", machine = "GasTurbineGenerator", zh = "燃氣渦輪（3:3:3:7 免機油）", power = 55200000,
			inputs = { { "Methane", 360 } }, parts = gasTurbine(3, 3, 3, 7),
			note = "葉片:燃燒室:中壓縮機:進氣口2；" .. GAS_TURBINE_NOTE },
		{ id = "GT360Oil", machine = "GasTurbineGenerator", zh = "燃氣渦輪（4:3:4:9＋機油）", power = 87300000,
			inputs = { { "Methane", 360 }, { "Machine Oil", 1.247 } }, parts = gasTurbine(4, 3, 4, 9),
			note = "葉片:燃燒室:中壓縮機:進氣口2；" .. GAS_TURBINE_NOTE },
		-- stages = { 溫度上限, 高壓渦輪數, 低壓渦輪數, 下限溫度發電量, 上限溫度發電量 }
		{ id = "MT12", machine = "TurbineGenerator", zh = "模組化蒸汽渦輪（12 kL/s）", steam = 12000,
			stages = { { 281, 1, 3, 52910000, 101280000 }, { 412, 2, 3, 101280000, 240990000 } } },
		{ id = "MT24", machine = "TurbineGenerator", zh = "模組化蒸汽渦輪（24 kL/s）", steam = 24000,
			stages = { { 281, 2, 5, 114160000, 203420000 }, { 292, 3, 5, 206260000, 227550000 }, { 336, 3, 6, 227560000, 323200000 }, { 410, 4, 6, 323470000, 485590000 } } },
		{ id = "RTG", machine = "RTG", power = 1, note = "存滿會爆炸，務必接上負載" },
		{ id = "Hand", machine = "HandCrank", power = 1500, note = "需玩家手動操作才會發電" },
		{ id = "Hand", machine = "HandCrankMK2", power = 135810, note = "需玩家手動推動，這是 1 人的發電量，最多 4 人" },
		{ id = "Hand", machine = "EnergyWheel", power = 30000, note = "需玩家手動轉動才會發電" },
		-- 熱源：大型電廠只輸出熱水，要接熱交換器與模組化渦輪才有電
		{ id = "CPP", machine = "CoalPowerPlant", use = 10950000,
			inputs = { { "Coal", 44 }, { "Distilled Water", 400 } }, outputs = { { "Hot Distilled Water", 400 } },
			note = "給煤 44/s、水泵 100%、水溫約 319°C；廢氣量未知，需另接排氣煙囪" },
		{ id = "NPP", machine = "NuclearPowerPlant",
			inputs = { { "Standard Fuel Rod", 316 / (35 * 3600) }, { "Contaminated Water", 3200 } },
			outputs = { { "Hot Contaminated Water", 3200 }, { "Spent Fuel", 316 / (35 * 3600) } },
			note = "4 座水泵全開、爐心以 316 格全放標準燃料棒、壽命 35 小時估算（燃料用量上限，控制棒會占格）；電廠自身耗電未知，未計入" },
		{ id = "Coke", machine = "IndustrialFirebox", zh = "工業燃燒室（焦炭）",
			inputs = { { "Coke Fuel", 0.5 }, { "Water", 12 } }, outputs = { { "Hot Water", 12 } },
			note = "加熱 12 L/s 每秒需 300k 能量，焦炭每個 600k；水溫 300°C" },
		-- 每座井吃 9.09 出 6.05；三段串聯換算成「平均每座」，台數就是實際要蓋的總座數
		{ id = "Series3", machine = "GeothermalWell", zh = "地熱井（三段串聯）", use = 3000, series = { 9.09, 6.05, 3 },
			note = "三段串聯才到 220°C，台數為三段合計；水會損失，需持續補水" },
	}

	-- 完整發電流程：main 是發電機配方；prod 指定上游由誰供應（配方 id，或 { 機器, 原料 }）；
	-- temp 是該熱源的蒸氣溫度，套用時會一併改「設定」的蒸氣溫度
	local function steamRoute(main, zh, heater, temp, count)
		return { main = main, zh = zh, temp = temp, count = count, prod = { Steam = "Boiler#1", ["Hot Water"] = heater } }
	end
	local function condenseRoute(main, zh, temp, count, heatItem, heater)
		return { main = main, zh = zh, temp = temp, count = count, prod = {
			["High Pressure Steam"] = { "HeatExchanger", heatItem }, [heatItem] = heater,
			["Low Pressure Steam"] = main, Condensate = { "SteamCondenser", "Low Pressure Steam" },
			["Distilled Water"] = { "Polisher", "Condensate" },
		} }
	end
	local POWER_ROUTES = {
		{ main = "CoalGenerator#1", zh = "燃煤發電機＋蒸汽渦輪機", temp = 150, cons = { Steam = "SteamTurbine#M" } },
		steamRoute("LargeTurbine#M", "大型渦輪＋燃燒室（煤）", { "Firebox", "Water" }, 215),
		steamRoute("LargeTurbine#M", "大型渦輪＋地熱井", "GeothermalWell#Series3", 220),
		steamRoute("LargeTurbine#M", "大型渦輪＋工業燃燒室（焦炭）", "IndustrialFirebox#Coke", 300),
		steamRoute("LargeTurbine#M", "大型渦輪＋氣體燃燒器（甲烷）", { "GasBurner", "Methane" }, 400),
		steamRoute("LargeTurbine#M", "大型渦輪＋氣體燃燒器（尾氣）", { "GasBurner", "Tail Gas" }, 400),
		steamRoute("LargeTurbine#M", "大型渦輪＋氣體燃燒器（氫氣，電解會虧電）", { "GasBurner", "Hydrogen" }, 400),
		steamRoute("SmallTurbine#M", "小型渦輪 ×5＋燃燒室（煤）", { "Firebox", "Water" }, 215, 5),
		steamRoute("SmallTurbine#M", "小型渦輪 ×5＋氣體燃燒器（甲烷）", { "GasBurner", "Methane" }, 400, 5),
		condenseRoute("TurbineGenerator#MT12", "燃煤電廠 ×1＋模組化渦輪", 319, 1, "Hot Distilled Water", "CoalPowerPlant#CPP"),
		condenseRoute("TurbineGenerator#MT24", "燃煤電廠 ×2＋模組化渦輪", 319, 1, "Hot Distilled Water", "CoalPowerPlant#CPP"),
		condenseRoute("TurbineGenerator#MT24", "核電廠＋模組化渦輪 ×4", 338, 4, "Hot Contaminated Water", "NuclearPowerPlant#NPP"),
	}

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
	Gametable.GameId = 3448264866
	Gametable.LocalPlayer = LocalPlayer
	Gametable.PlayerGui = PlayerGui
	Gametable.Services = {
		Players = Players,
		ReplicatedStorage = ReplicatedStorage,
		RunService = RunService,
		HttpService = HttpService,
		UserInputService = UserInputService,
		ContextActionService = ContextActionService,
		LocalizationService = LocalizationService,
		CoreGui = CoreGui,
		GuiService = GuiService,
		CollectionService = CollectionService,
		VirtualUser = VirtualUser,
		Lighting = Lighting,
	}
	Gametable.Const = {
		POWER = POWER,
		SCRUB = SCRUB,
		SCRUB_RATES = SCRUB_RATES,
		GROUND_Y = 2.075,
		MACHINE_ZH = MACHINE_ZH,
		ITEM_ZH = ITEM_ZH,
		HEATERS = HEATERS,
		HEATABLE = HEATABLE,
		HOT_CONSUMERS = HOT_CONSUMERS,
		MEASURED = MEASURED,
		PLANTS = PLANTS,
		POWER_ROUTES = POWER_ROUTES,
		WEATHER_POWER = WEATHER_POWER,
		WIRE_LIMIT = WIRE_LIMIT,
		STATION_USE = STATION_USE,
		PRICE_FACTOR = PRICE_FACTOR,
	}
end

-- ═══════════════════════════════════════════════════════════════
--  2. Scripttable 初始化（環境清理、路徑設定與共享狀態表）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.InitScriptTable()
	local env = (type(getgenv) == "function" and getgenv()) or _G
	Scripttable.Env = env
	Scripttable.Files = {
		Config = "IndustrialistPlanner.json",
		Font = "XiaolaiSC-Regular.ttf",
		FontFamily = "IndustrialistPlannerFont.json",
		BlueprintFolder = "Industrialist_Blueprints",
		KeySystem = "Tsetingnil_script/keysystem.json",
	}
	Scripttable.RemoteUrls = {
		SmartSearch = "https://raw.githubusercontent.com/Tseting-nil/Script-Hub/refs/heads/main/Industrialist/Industrialist%E4%B8%AD%E6%96%87%E6%99%BA%E6%85%A7%E6%90%9C%E5%B0%8B.lua",
		Localization = "https://raw.githubusercontent.com/Tseting-nil/Script-Hub/refs/heads/main/Industrialist/Industrialist%E9%81%8A%E6%88%B2%E6%BC%A2%E5%8C%96.lua",
	}
	Scripttable.Keys = {
		Toggle = Enum.KeyCode.F6,
		Hud = Enum.KeyCode.F7,
		PipeWire = Enum.KeyCode.F8,
	}
	Scripttable.LayoutConst = {}

	-- 清理先前舊版整合或獨立腳本實例
	if type(env.__IndustrialistAllInOne) == "table" and type(env.__IndustrialistAllInOne.Unload) == "function" then
		pcall(env.__IndustrialistAllInOne.Unload)
	end
	if type(env.__IndustrialistPlanner) == "table" and type(env.__IndustrialistPlanner.Unload) == "function" then
		pcall(env.__IndustrialistPlanner.Unload)
	end
	if type(env.__IndustrialistPipeWireAuto) == "table" and type(env.__IndustrialistPipeWireAuto.Unload) == "function" then
		pcall(env.__IndustrialistPipeWireAuto.Unload)
		env.__IndustrialistPipeWireAuto = nil
	end
	if type(env.__IndustrialistBP_Cleanup) == "function" then
		pcall(env.__IndustrialistBP_Cleanup)
		env.__IndustrialistBP_Cleanup = nil
	end
	if type(env.__IndustrialistWireHint) == "table" and type(env.__IndustrialistWireHint.Cleanup) == "function" then
		pcall(env.__IndustrialistWireHint.Cleanup)
		env.__IndustrialistWireHint = nil
	end
	if type(env.__IndustrialistAntiAFK) == "table" and type(env.__IndustrialistAntiAFK.Cleanup) == "function" then
		pcall(env.__IndustrialistAntiAFK.Cleanup)
		env.__IndustrialistAntiAFK = nil
	end
	if type(env.__IndustrialistPipeInventorySort) == "table" and type(env.__IndustrialistPipeInventorySort.Cleanup) == "function" then
		pcall(env.__IndustrialistPipeInventorySort.Cleanup)
		env.__IndustrialistPipeInventorySort = nil
	end
end

-- ═══════════════════════════════════════════════════════════════
--  3. 工具函式模組（Mainfunction.U）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupUtils()	local U = {}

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

	local COMPACT_POWER_UNITS = { { 1e12, "T" }, { 1e9, "G" }, { 1e6, "M" }, { 1e3, "k" } }

	local function fmtCompactNum(val)
		if math.abs(val) >= 10 then
			return trimZeros(string.format("%.1f", val))
		end
		return trimZeros(string.format("%.2f", val))
	end

	-- 精簡電力格式（省略 MF/s，供窄欄接點明細使用，例如 270k、1.08M、37.5k、0）
	function U.powerCompact(n)
		if math.abs(n) < 1e-9 then
			return "0"
		end
		for _, unit in ipairs(COMPACT_POWER_UNITS) do
			if math.abs(n) >= unit[1] then
				return fmtCompactNum(n / unit[1]) .. unit[2]
			end
		end
		return trimZeros(string.format("%.0f", n))
	end

	-- 精簡範圍格式：上下限同單位時共用單位，避免重複寫兩次 kMF/s（例如 112.8～779.5 kMF/s）
	function U.powerRange(low, high, compact)
		if math.abs(low - high) < 1e-6 then
			return compact and U.powerCompact(low) or U.power(low)
		end
		local units = compact and COMPACT_POWER_UNITS or POWER_UNITS
		local uLow, uHigh = nil, nil
		for _, unit in ipairs(units) do
			if not uLow and math.abs(low) >= unit[1] then
				uLow = unit
			end
			if not uHigh and math.abs(high) >= unit[1] then
				uHigh = unit
			end
		end
		if uLow and uHigh and uLow == uHigh then
			local sep = compact and "" or " "
			return fmtCompactNum(low / uLow[1]) .. "～" .. fmtCompactNum(high / uHigh[1]) .. sep .. uHigh[2]
		elseif not uLow and not uHigh then
			local suffix = compact and "" or " MF/s"
			return trimZeros(string.format("%.1f", low)) .. "～" .. trimZeros(string.format("%.1f", high)) .. suffix
		end
		if compact then
			return U.powerCompact(low) .. "～" .. U.powerCompact(high)
		end
		return U.powerCompact(low) .. "～" .. U.power(high)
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

	-- 依序出現即算符合，「電爐」可以找到「電動爐」；同時相容 污/汙 異體字；分數越小越相關，nil 表示不符合
	function U.match(query, text)
		query = string.gsub(string.lower(query), "污", "汙")
		text = string.gsub(string.lower(text), "污", "汙")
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

	Mainfunction.U = U
end

-- ═══════════════════════════════════════════════════════════════
--  4. 產線規劃核心模組（Mainfunction.Core）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupCore()
	local U = Mainfunction.U
	local C = Gametable.Const
	local POWER = C.POWER
	local SCRUB = C.SCRUB
	local SCRUB_RATES = C.SCRUB_RATES
	local MACHINE_ZH = C.MACHINE_ZH
	local ITEM_ZH = C.ITEM_ZH
	local HEATERS = C.HEATERS
	local HEATABLE = C.HEATABLE
	local HOT_CONSUMERS = C.HOT_CONSUMERS
	local MEASURED = C.MEASURED
	local PLANTS = C.PLANTS
	local PRICE_FACTOR = C.PRICE_FACTOR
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

	local function interpolate(points, x)
		for index = 2, #points do
			local low, high = points[index - 1], points[index]
			if x <= high[1] then
				return low[2] + (high[2] - low[2]) * math.max(0, x - low[1]) / (high[1] - low[1])
			end
		end
		return points[#points][2]
	end

	-- 沒有實測值時的每台發電量（Wiki）與說明；沒有資料回傳 nil
	function Core.estimatePower(spec, settings)
		if spec.curve then
			return interpolate(spec.curve, settings.steamTemp) * (spec.curveScale or 1),
				"發電量依 Wiki 溫度表，以蒸氣 " .. settings.steamTemp .. "°C 估算，可在「設定」填實測值"
		elseif spec.range then
			return (spec.range[1] + spec.range[2]) / 2,
				"發電量取 Wiki 範圍 " .. U.powerRange(spec.range[1], spec.range[2]) .. " 的中間值粗估，會隨天氣變動，可在「設定」填實測值"
		elseif spec.average then
			return spec.average, "發電量依 Wiki 換算成整日平均，可在「設定」填實測值"
		end
		return nil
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
		db.items[SCRUB] = { name = SCRUB, zh = ITEM_ZH[SCRUB], liquid = false, price = 0, research = 0, scrub = true }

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
			if (recipe.scrub or 0) > 0 then
				recipe.out[SCRUB] = recipe.scrub
				db.sources[SCRUB] = db.sources[SCRUB] or {}
				table.insert(db.sources[SCRUB], recipe)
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

				-- 空氣洗滌器依不同水種計算除汙速率（%/h），不放入物理管線輸出以避免影響實況管網求解
				local scrubMap = SCRUB_RATES[machine.name]
				if scrubMap and recipe.inputs[1] then
					local waterItem = recipe.inputs[1][1]
					local scrubRate = scrubMap[waterItem]
					if scrubRate then
						recipe.scrub = scrubRate
						if waterItem == "Filtered Water" then
							table.insert(recipe.notes, "過濾水多除 10% 汙染（-3.57%/h）；1 台過濾廠供 3 台洗滌器；殘渣勿排液體傾倒場")
						elseif waterItem == "Distilled Water" then
							table.insert(recipe.notes, "蒸餾水多除 90% 汙染（-6.29%/h）；1 台常壓蒸餾廠供 34 台洗滌器；殘渣勿排液體傾倒場")
						else
							table.insert(recipe.notes, "一般水除汙 -3.24%/h（改過濾水 +10%、蒸餾水 +90%）；1 台水泵 2 供 12 台；殘渣勿排液體傾倒場")
						end
					end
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
			local estimate, estimateNote = nil, nil
			if value <= 0 then
				estimate, estimateNote = Core.estimatePower(spec, settings)
			end
			if machine and not machine.disabled and (spec.always or value > 0 or estimate) then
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
				if spec.scrub then
					recipe.scrub = spec.scrub
				elseif spec.item then
					addRate(recipe.outputs, recipe.out, spec.item, value)
				else
					recipe.power = -(estimate or value)
				end
				if estimateNote then
					recipe.manualPick = true
					table.insert(recipe.notes, estimateNote)
				elseif spec.note then
					table.insert(recipe.notes, spec.note)
				else
					table.insert(recipe.notes, value > 0 and "使用你在「設定」填的實測值" or "發電量未知，請到「設定」填實測值")
				end
				addRecipe(recipe)
				if estimate and spec.always then
					-- 實況分析不能把估算值當成實際發電量
					local live = table.clone(recipe)
					live.power, live.out = 0, table.clone(recipe.out)
					live.out[POWER] = nil
					live.notes = { "發電量未知，請到「設定」填實測值" }
					recipe.live = live
				elseif estimate then
					recipe.planOnly = true
				end
			end
		end

		for _, spec in ipairs(PLANTS) do
			local machine = db.machines[spec.machine]
			if machine and not machine.disabled then
				local recipe = {
					id = spec.machine .. "#" .. spec.id,
					time = 1, power = spec.use or -(spec.power or 0),
					inputs = {}, outputs = {}, inp = {}, out = {}, notes = {},
					planOnly = true, manualPick = true,
				}
				local parts = spec.parts
				if spec.stages then
					-- 低於 225°C 沒有數據，以 225°C 計
					local temperature, low = math.max(225, settings.steamTemp), 225
					for index, stage in ipairs(spec.stages) do
						local high = stage[1]
						if temperature <= high or index == #spec.stages then
							recipe.power = -interpolate({ { low, stage[4] }, { high, stage[5] } }, temperature)
							parts = { TurbineInput = 1, HighPressureTurbine = stage[2], IntermediatePressureTurbine = 1,
								LowPressureTurbine = stage[3], TurbineGenerator = 1, TurbineOutput = 1 }
							table.insert(recipe.notes, "以高壓蒸氣 " .. temperature .. "°C 計，高壓:低壓渦輪最佳比 " .. stage[2] .. ":" .. stage[3]
								.. "；輸出為高壓電（HV），需控制室同步")
							break
						end
						low = high
					end
					addRate(recipe.inputs, recipe.inp, "High Pressure Steam", spec.steam)
					addRate(recipe.outputs, recipe.out, "Low Pressure Steam", spec.steam)
				elseif spec.series then
					local input, output, count = spec.series[1], spec.series[2], spec.series[3]
					local wells, need = 0, output
					for _ = 1, count do
						wells = wells + need / output
						need = need / output * input
					end
					addRate(recipe.inputs, recipe.inp, "Water", need / wells)
					addRate(recipe.outputs, recipe.out, "Hot Water", output / wells)
				end
				for _, entry in ipairs(spec.inputs or {}) do
					addRate(recipe.inputs, recipe.inp, entry[1], entry[2])
				end
				for _, entry in ipairs(spec.outputs or {}) do
					addRate(recipe.outputs, recipe.out, entry[1], entry[2])
				end
				local price, complete = 0, parts ~= nil
				for name, count in pairs(parts or {}) do
					local part = db.machines[name]
					complete = complete and part ~= nil
					price = price + (part and part.price or 0) * count
				end
				-- 同一台機器的不同組法各有名稱與造價，解鎖狀態仍讀原機器
				recipe.machine = setmetatable({
					zh = spec.zh or machine.zh, price = complete and price or machine.price,
				}, { __index = machine })
				table.insert(recipe.notes, spec.note)
				table.insert(recipe.notes, "數值取自 Wiki，未在遊戲內實測")
				addRecipe(recipe)
			end
		end

		Core.rank(db, settings)
		return db
	end

	--[[
		所有發電流程：先列指定好上游的完整流程，再列其餘能發電的配方。
		回傳 { { zh, recipe, prod = { [物品] = 配方 id }, cons, temp, count, locked } }
	]]
	function Core.powerRoutes(db)
		local function resolve(item, ref)
			if type(ref) == "string" then
				return db.byId[ref]
			end
			for _, recipe in ipairs(db.sources[item] or {}) do
				if recipe.machine.name == ref[1] and recipe.inp[ref[2]] and not recipe.planOnly then
					return recipe
				end
			end
			return nil
		end

		local routes, covered = {}, {}
		for _, def in ipairs(C.POWER_ROUTES) do
			local recipe = db.byId[def.main]
			local usable, locked = recipe ~= nil, recipe ~= nil and recipe.machine.locked
			local prod, cons = {}, {}
			for item, ref in pairs(def.prod or {}) do
				local source = resolve(item, ref)
				usable = usable and source ~= nil
				if source then
					prod[item], locked = source.id, locked or source.machine.locked
				end
			end
			for item, id in pairs(def.cons or {}) do
				local user = db.byId[id]
				usable = usable and user ~= nil
				if user then
					cons[item], locked = id, locked or user.machine.locked
				end
			end
			if usable then
				-- 只產熱的流程才算涵蓋；有副產蒸氣的發電機仍要保留單獨使用的選項
				covered[recipe.id] = covered[recipe.id] or next(prod) ~= nil
				table.insert(routes, { zh = def.zh, recipe = recipe, prod = prod, cons = cons, temp = def.temp, count = def.count or 1, locked = locked, preset = true })
			end
		end
		local sameName = {}
		for _, recipe in ipairs(db.sources[POWER] or {}) do
			sameName[recipe.machine.zh] = (sameName[recipe.machine.zh] or 0) + 1
		end
		for _, recipe in ipairs(db.sources[POWER] or {}) do
			if not covered[recipe.id] then
				local zh = recipe.machine.zh
				if sameName[zh] > 1 and recipe.inputs[1] then
					zh = zh .. "（" .. db.items[recipe.inputs[1][1]].zh .. "）"
				end
				table.insert(routes, { zh = zh, recipe = recipe, prod = {}, cons = {}, count = 1, locked = recipe.machine.locked })
			end
		end
		return routes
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
						if not recipe.manualPick and value + (fixed or 0) < (score[item] or math.huge) * (1 - 1e-6) then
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

		local function hasAutoSource(item)
			for _, recipe in ipairs(db.sources[item] or {}) do
				if not recipe.manualPick then
					return true
				end
			end
			return false
		end
		for item in pairs(db.items) do
			if not hasAutoSource(item) then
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

		-- 補齊所有來源皆為 ratioOnly 的產物（如 Methane、LNG、NGL、Tail Gas、2x Microchip），
		-- 避免 db.best[item] 為 nil 導致流程圖直接斷鏈變成外部供應
		for item, recipes in pairs(db.sources) do
			if not best[item] and #recipes > 0 then
				local picked, pickedScore = nil, math.huge
				for _, recipe in ipairs(recipes) do
					if not recipe.inp[item] and not recipe.manualPick then
						local lockPen = (settings.preferUnlocked and recipe.machine.locked) and LOCKED_FACTOR or 1
						local outRate = math.max(1e-6, recipe.out[item] or 0)
						local inTotal = 0
						for name, rate in pairs(recipe.inp) do
							if name ~= POWER then
								inTotal = inTotal + rate
							end
						end
						-- 優先未解鎖懲罰低、單位產出所需原料少（高產率）者
						local s = lockPen * ((inTotal > 0 and (inTotal / outRate) or 1) + (recipe.machine.price + 10) * 1e-6)
						if s < pickedScore then
							picked, pickedScore = recipe, s
						end
					end
				end
				if picked then
					best[item] = picked.id
				end
			end
		end

		db.cost, db.best = cost, best
		for item, recipes in pairs(db.sources) do
			table.sort(recipes, function(a, b)
				local va, fa = unitCost(a, item)
				local vb, fb = unitCost(b, item)
				local ca, cb = va + (fa or 0), vb + (fb or 0)
				if ca ~= cb then
					return ca < cb
				end
				local la, lb = (settings.preferUnlocked and a.machine.locked) and 1 or 0, (settings.preferUnlocked and b.machine.locked) and 1 or 0
				if la ~= lb then
					return la < lb
				end
				local oa, ob = a.out[item] or 0, b.out[item] or 0
				if oa ~= ob then
					return oa > ob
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
	local function solveContinuous(db, plan, extraPower)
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
		if (extraPower or 0) > 1e-6 then
			fixed[POWER] = (fixed[POWER] or 0) - extraPower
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

		result.powerUse, result.powerGen, result.cost, result.scrubTotal = 0, 0, 0, 0
		result.flow = {}
		for _, node in ipairs(result.nodes) do
			local power = node.recipe.power * node.count
			if power > 0 then
				result.powerUse = result.powerUse + power
			else
				result.powerGen = result.powerGen - power
			end
			if (node.recipe.scrub or 0) > 0 then
				result.scrubTotal = result.scrubTotal + node.recipe.scrub * node.count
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

	function Core.solve(db, plan, opts)
		local integerMode = opts and opts.integerMode == true
		local result = solveContinuous(db, plan, 0)
		result.integerMode = integerMode
		if not integerMode then
			return result
		end

		-- 整數實蓋模式：生產原料維持按需求最小整數（上游不滾雪球），但電力一律按實際整數滿載反推發電機台數，避免同時啟動跳電
		local extraPower = 0
		for _ = 1, 5 do
			local fullUse, avgUse = 0, 0
			for _, node in ipairs(result.nodes) do
				if node.recipe.power > 0 then
					fullUse = fullUse + node.recipe.power * node.whole
					avgUse = avgUse + node.recipe.power * node.count
				end
			end
			local needed = math.max(0, fullUse - avgUse)
			if needed <= extraPower + 1e-3 then
				break
			end
			extraPower = needed
			result = solveContinuous(db, plan, extraPower)
			result.integerMode = true
		end

		local fullUse, fullGen, avgUse, avgGen, fullScrub = 0, 0, 0, 0, 0
		if plan.base.kind == "item" and plan.base.item == POWER then
			fullUse = fullUse + plan.base.rate
			avgUse = avgUse + plan.base.rate
		end
		for _, node in ipairs(result.nodes) do
			if node.recipe.power > 0 then
				fullUse = fullUse + node.recipe.power * node.whole
				avgUse = avgUse + node.recipe.power * node.count
			elseif node.recipe.power < 0 then
				fullGen = fullGen + (-node.recipe.power) * node.whole
				avgGen = avgGen + (-node.recipe.power) * node.count
			end
			if (node.recipe.scrub or 0) > 0 then
				fullScrub = fullScrub + node.recipe.scrub * node.whole
			end
		end
		result.powerUseAvg = avgUse
		result.powerGenAvg = avgGen
		result.powerUse = fullUse
		result.powerGen = fullGen
		result.scrubFull = fullScrub
		if fullGen > 0 then
			if fullGen >= fullUse - 1e-6 then
				result.external[POWER] = nil
				result.surplus[POWER] = (fullGen - fullUse > 1e-6) and (fullGen - fullUse) or nil
			else
				result.external[POWER] = fullUse - fullGen
				result.surplus[POWER] = nil
			end
		else
			result.external[POWER] = fullUse > 1e-6 and fullUse or nil
			result.surplus[POWER] = nil
		end
		if result.flow[POWER] then
			result.flow[POWER].made = fullGen
			result.flow[POWER].used = fullUse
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

	local NODE_W, HEAD_H, ROW_H, NODE_GAP, DUMMY_H = 288, 46, 22, 26, 12
	local LANE_W, GAP_PAD = 11, 34

	local FLUID_COLORS = { { 86, 156, 214 }, { 78, 201, 176 }, { 120, 140, 230 }, { 98, 190, 222 }, { 150, 130, 220 } }
	local SOLID_COLORS = { { 214, 140, 86 }, { 200, 170, 90 }, { 206, 110, 110 }, { 160, 180, 100 }, { 190, 130, 170 } }
	local FIXED_COLORS = {
		[POWER] = { 255, 209, 71 }, [SCRUB] = { 72, 212, 168 },
		["Water"] = { 74, 144, 226 }, ["Filtered Water"] = { 76, 198, 224 },
		["Distilled Water"] = { 146, 224, 255 }, ["Contaminated Water"] = { 142, 152, 92 },
		["Hot Water"] = { 235, 110, 80 }, ["Hot Filtered Water"] = { 235, 138, 92 },
		["Hot Distilled Water"] = { 244, 168, 108 }, ["Residue"] = { 156, 118, 84 },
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

		local function scaled(entries, count, whole)
			local out = {}
			for _, entry in ipairs(entries) do
				table.insert(out, { entry[1], entry[2] * count, whole and (entry[2] * whole) or nil })
			end
			return out
		end

		local integerMode = result.integerMode == true
		for _, item in ipairs(U.sortedKeys(result.external)) do
			if item ~= POWER then
				addNode({ kind = "ext", item = item, outputs = { { item, result.external[item] } }, integerMode = integerMode })
			end
		end
		for _, entry in ipairs(result.nodes) do
			local recipe = entry.recipe
			local inputs = scaled(recipe.inputs, entry.count, integerMode and entry.whole or nil)
			local outputs = scaled(recipe.outputs, entry.count, integerMode and entry.whole or nil)
			if (recipe.scrub or 0) > 0 then
				table.insert(outputs, 1, { SCRUB, recipe.scrub * entry.count, integerMode and (recipe.scrub * entry.whole) or nil })
			end
			local pCount = integerMode and entry.whole or entry.count
			if recipe.power < 0 then
				table.insert(outputs, { POWER, -recipe.power * pCount })
			elseif recipe.power > 0 and opts.powerLines then
				table.insert(inputs, { POWER, recipe.power * pCount })
			end
			addNode({ kind = "machine", entry = entry, inputs = inputs, outputs = outputs, integerMode = integerMode })
		end

		local base = result.base
		if base.kind == "item" then
			if base.item ~= POWER then
				addNode({ kind = "target", item = base.item, inputs = { { base.item, base.rate } }, integerMode = integerMode })
			end
		end
		for _, item in ipairs(U.sortedKeys(result.surplus)) do
			if item == SCRUB then
				addNode({ kind = "scrub", item = SCRUB, inputs = { { SCRUB, result.surplus[SCRUB] } }, integerMode = integerMode })
			elseif item ~= POWER then
				addNode({ kind = "sink", item = item, inputs = { { item, result.surplus[item] } }, integerMode = integerMode })
			end
		end

		if result.powerUse > 0 or result.powerGen > 0 then
			local supply = result.powerGen + (result.external[POWER] or 0)
			addNode({
				kind = "power", item = POWER,
				inputs = result.powerGen > 0 and { { POWER, result.powerGen } } or {},
				outputs = opts.powerLines and { { POWER, supply } } or {},
				external = result.external[POWER], surplus = result.surplus[POWER],
				use = result.powerUse, useAvg = result.powerUseAvg, supply = supply, integerMode = integerMode,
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
		elseif item == SCRUB then
			return U.num(rate) .. "%/h"
		end
		if perMinute then
			return U.num(rate * 60) .. "/分"
		end
		return U.num(rate) .. "/秒"
	end

	-- 整數實蓋模式下未滿載節點以「實際/滿載」顯示，滿載（100%）則精簡為單一數值
	function Core.portRateText(item, actual, full, perMinute, integerMode)
		if integerMode and item ~= POWER and full and full > actual * 1.005 then
			if item == SCRUB then
				return U.num(actual) .. "/" .. U.num(full) .. "%/h"
			elseif perMinute then
				return U.num(actual * 60) .. "/" .. U.num(full * 60) .. "/分"
			end
			return U.num(actual) .. "/" .. U.num(full) .. "/秒"
		end
		return Core.rateText(item, actual, perMinute)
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
		if (recipe.scrub or 0) > 0 then
			local tag = "除汙 " .. U.num(recipe.scrub) .. "%/h"
			output = output == "" and tag or (tag .. "＋" .. output)
		end
		if recipe.power < 0 then
			output = output == "" and "電力" or ("電力＋" .. output)
		end
		return (input == "" and "（無原料）" or input) .. " → " .. (output == "" and "（無產物）" or output)
	end

	function Core.nodeTitle(db, node)
		if node.kind == "machine" then
			local countStr = node.integerMode and tostring(node.entry.whole) or U.num(node.entry.count)
			return node.entry.recipe.machine.zh .. " ×" .. countStr
		elseif node.kind == "ext" then
			return "外部供應：" .. db.items[node.item].zh
		elseif node.kind == "sink" then
			return "剩餘：" .. db.items[node.item].zh
		elseif node.kind == "scrub" then
			return "除汙總量"
		elseif node.kind == "target" then
			return "目標：" .. db.items[node.item].zh
		end
		return "電網"
	end

	function Core.nodeSubtitle(db, node, perMinute)
		if node.kind == "machine" then
			local entry = node.entry
			local intMode = node.integerMode == true
			local power = entry.recipe.power * (intMode and entry.whole or entry.count)
			local parts = intMode
				and { "利用率 " .. string.format("%.0f%%", entry.count / entry.whole * 100) }
				or { "蓋 " .. entry.whole .. " 台", "利用率 " .. string.format("%.0f%%", entry.count / entry.whole * 100) }
			if (entry.recipe.scrub or 0) > 0 then
				local curS = entry.recipe.scrub * entry.count
				local fullS = entry.recipe.scrub * entry.whole
				if intMode and fullS > curS * 1.005 then
					table.insert(parts, "除汙 -" .. U.num(curS) .. "/" .. U.num(fullS) .. "%/h")
				else
					table.insert(parts, "除汙 -" .. U.num(curS) .. "%/h")
				end
			end
			if power > 0 then
				table.insert(parts, (intMode and "滿電 " or "耗電 ") .. U.power(power))
			elseif power < 0 then
				table.insert(parts, (intMode and "滿發 " or "發電 ") .. U.power(-power))
			end
			return table.concat(parts, "　")
		elseif node.kind == "ext" then
			return "沒有選供應機器"
		elseif node.kind == "sink" then
			local sale = Core.sellText(db, node.item, node.inputs[1][2], perMinute)
			if node.item == "Residue" then
				return "勿排液體傾倒場！可接儲槽／裝瓶廠／地下廢棄物"
			end
			return sale and "出售 " .. sale or "不能出售，可往下加工或儲存"
		elseif node.kind == "scrub" then
			return "淨化大氣汙染（對照頂部汙染變化率）"
		elseif node.kind == "target" then
			local sale = Core.sellText(db, node.item, node.inputs[1][2], perMinute)
			return sale and "出售 " .. sale or (node.item == SCRUB and "目標除汙速率（點 ⇄ 可換水種）" or "你要的產量")
		end
		if node.external then
			return (node.integerMode and "需滿載外電 " or "需外部供電 ") .. U.power(node.external)
		end
		if node.integerMode and node.useAvg and node.use > node.useAvg * 1.01 then
			return "滿載 " .. U.power(node.use) .. "（均 " .. U.power(node.useAvg) .. "）"
		end
		return (node.integerMode and "滿載耗電 " or "總耗電 ") .. U.power(node.use)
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
			local keys = {}
			for _, item in ipairs(U.sortedKeys(group[2])) do
				if item ~= SCRUB then
					table.insert(keys, item)
				end
			end
			if #keys > 0 then
				table.insert(lines, group[1])
				for _, item in ipairs(keys) do
					local sale = group[2] == result.surplus and Core.sellText(db, item, group[2][item], perMinute)
					table.insert(lines, db.items[item].zh .. "　" .. Core.rateText(item, group[2][item], perMinute)
						.. (sale and "　出售 " .. sale or ""))
				end
			end
		end
		if (result.scrubTotal or 0) > 0 then
			table.insert(lines, "【除汙】淨化汙染 -" .. U.num(result.scrubTotal) .. "%/h")
		end
		table.insert(lines, (result.integerMode and "【電力（整數滿載）】耗電 " or "【電力】耗電 ")
			.. U.power(result.powerUse) .. "　發電 " .. U.power(result.powerGen))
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
		scrub = { 36, 128, 102 },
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

	Scripttable.LayoutConst.HEAD_H = HEAD_H
	Scripttable.LayoutConst.ROW_H = ROW_H
	Mainfunction.Core = Core
end

-- ═══════════════════════════════════════════════════════════════
--  5. 科技樹模組（Mainfunction.Tech）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupTech()
	local U = Mainfunction.U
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


	Mainfunction.Tech = Tech
end

-- ═══════════════════════════════════════════════════════════════
--  6. 實時場內分析、電力吞吐量與產線檢測模組（Mainfunction.Live & Research）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupLive()
	local U = Mainfunction.U
	local Core = Mainfunction.Core
	local Tech = Mainfunction.Tech
	local ReplicatedStorage = Gametable.Services.ReplicatedStorage
	local C = Gametable.Const
	local POWER = C.POWER
	local SCRUB = C.SCRUB
	local HEATERS = C.HEATERS
	local HEATABLE = C.HEATABLE
	local HOT_CONSUMERS = C.HOT_CONSUMERS
	local WEATHER_POWER = C.WEATHER_POWER
	local WIRE_LIMIT = C.WIRE_LIMIT
	local STATION_USE = C.STATION_USE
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
		if port.pipe then
			return false
		end
		local pt = port.portType or ""
		if pt == "Logic" or pt == "Data" then
			return false
		end
		if string.find(port.name, "Logic", 1, true) or string.find(port.name, "Data", 1, true) then
			return false
		end
		-- 邏輯元件只有主接點走電力，其餘是訊號線
		return model.category ~= "Logic" or string.match(port.name, "^MainConnector%d?$") ~= nil
	end

	-- 依遊戲建築屬性與接點特徵通用分類電力設備角色與內部連通規則（不針對特定場景寫死）
	local function classifyPowerModel(model, powerPorts, recipes)
		local inPorts, outPorts, bidirPorts = {}, {}, {}
		local inByIdx, outByIdx, ovByIdx = {}, {}, {}
		for _, port in ipairs(powerPorts) do
			if port.input and not port.output then
				table.insert(inPorts, port)
				local idx = string.match(port.name, "^In(%d+)MainConnector$")
				if idx then
					inByIdx[idx] = port
				end
			elseif port.output and not port.input then
				table.insert(outPorts, port)
				local oIdx = string.match(port.name, "^Out(%d+)MainConnector$")
				local vIdx = string.match(port.name, "^Overflow(%d+)MainConnector$")
				if oIdx then
					outByIdx[oIdx] = port
				elseif vIdx then
					ovByIdx[vIdx] = port
				end
			else
				table.insert(bidirPorts, port)
			end
		end

		local hasGenRecipe = false
		for _, r in ipairs(recipes[model.name] or {}) do
			if r.power < 0 then
				hasGenRecipe = true
				break
			end
		end
		local isWeatherGen = WEATHER_POWER[model.name] ~= nil

		local internalEdges = {}
		local passInPorts, passOutPorts = {}, {}
		local isIndexedPass, isSinglePass, isConverter = false, false, false

		-- 1) 編號多通道電力控制／配電開關（BreakerBox / PowerControl / HVPowerControl 等）：各通道獨立 In<k> → Out<k>/Overflow<k>
		for idx, inP in pairs(inByIdx) do
			local outP, ovP = outByIdx[idx], ovByIdx[idx]
			if outP or ovP then
				isIndexedPass = true
				passInPorts[inP.name] = true
				if outP then
					passOutPorts[outP.name] = true
					table.insert(internalEdges, { from = inP.name, to = outP.name, bidir = false })
				end
				if ovP then
					passOutPorts[ovP.name] = true
					table.insert(internalEdges, { from = inP.name, to = ovP.name, bidir = false })
				end
			end
		end

		-- 2) 雙向變壓器（HVTransformer 等：兩個雙向接點且電壓 Type 不同，內部雙向互通）
		if not isIndexedPass and not isWeatherGen and not model.isPole and model.category == "Power"
			and #bidirPorts == 2 and #inPorts == 0 and #outPorts == 0
			and (bidirPorts[1].portType or "") ~= (bidirPorts[2].portType or "") then
			isConverter = true
			table.insert(internalEdges, { from = bidirPorts[1].name, to = bidirPorts[2].name, bidir = true })
		end

		-- 3) 單通道串聯開關／轉換器／限流計（Breaker / LogicBreaker / MVToLVConverter / PowerRateCalculator3 等）
		if not isIndexedPass and not isConverter and not isWeatherGen and not recipes[model.name]
			and (model.category == "Power" or model.name == "LogicBreaker")
			and #inPorts == 1 and #outPorts == 1 and #bidirPorts == 0 then
			isSinglePass = true
			passInPorts[inPorts[1].name] = true
			passOutPorts[outPorts[1].name] = true
			table.insert(internalEdges, { from = inPorts[1].name, to = outPorts[1].name, bidir = false })
		end

		local isPassThrough = isIndexedPass or isSinglePass or isConverter
		local isGenerator = isWeatherGen or hasGenRecipe
			or (not isPassThrough and (model.category == "Power" or model.category == "Modular")
				and #outPorts > 0 and #inPorts == 0)
		local isBattery = (model.category == "Power") and not isGenerator and not isPassThrough and not recipes[model.name]
			and (string.match(model.state or "", "^%d+:%d+$") ~= nil or string.find(model.name, "Battery", 1, true) ~= nil)

		return {
			isGenerator = isGenerator,
			isBattery = isBattery,
			isConverter = isConverter,
			isPassThrough = isPassThrough,
			passInPorts = passInPorts,
			passOutPorts = passOutPorts,
			internalEdges = internalEdges,
		}
	end

	local function recipesByMachine(db)
		local map = {}
		for _, recipe in ipairs(db.recipes) do
			if not recipe.planOnly then
				map[recipe.machine.name] = map[recipe.machine.name] or {}
				table.insert(map[recipe.machine.name], recipe.live or recipe)
			end
		end
		return map
	end

	-- 交叉管／穿過管（PipeIntersection、FluidPipeIntersection、FluidPipeAndItemIntersection、LargeFluidPipe*Passthrough 等）：
	-- 每個無方向管線接點都是獨立通道，絕不可內部互通（唯獨 LargeFluidPipeConversion 是大小管轉換器需互通）
	local function isIsolatedPipeCrossing(model, pipes)
		if #pipes < 2 then
			return false
		end
		if string.find(model.name, "Intersection", 1, true) or string.find(model.name, "Passthrough", 1, true) then
			return not string.find(model.name, "ConveyorIntersection", 1, true)
		end
		if string.find(model.name, "Conversion", 1, true) then
			return false
		end
		for _, p in ipairs(pipes) do
			if p.input or p.output then
				return false
			end
		end
		return true
	end

	-- 不加工的建物（管線、儲槽）內部互通；交叉管／穿過管與電線桿多接點在遊戲內彼此獨立隔離、絕不內部短路
	-- 電線與管線皆遵循遊戲 ArrowBody 單向箭頭；電力僅沿「實際有上游電源」的有效有向邊切分獨立電網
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

		-- 電力有向圖結構（完全嚴格依 ArrowBody 方向與真實內部連通規則）
		local pGraph = {
			meta = {},
			modelRole = {},
			outAdj = {},
			inAdj = {},
			extOut = {},
			extIn = {},
			genPorts = {},
			batteryPorts = {},
			genReach = {},
			batReach = {},
			powered = {},
			srcDist = {},
		}
		local pEdgeSeen = {}
		local function addPowerEdge(u, v, internal, bidir)
			if u == v then
				return
			end
			local ek = u .. "->" .. v
			if pEdgeSeen[ek] then
				return
			end
			pEdgeSeen[ek] = true
			pGraph.outAdj[u] = pGraph.outAdj[u] or {}
			pGraph.inAdj[v] = pGraph.inAdj[v] or {}
			table.insert(pGraph.outAdj[u], { to = v, internal = internal, bidir = bidir })
			table.insert(pGraph.inAdj[v], { from = u, internal = internal, bidir = bidir })
		end

		local genModelPortGroups = {}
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
			elseif model.transport and #pipes >= 2 then
				if not isIsolatedPipeCrossing(model, pipes) then
					local pIns, pOuts = {}, {}
					for _, p in ipairs(pipes) do
						if p.input and not p.output then
							table.insert(pIns, p)
						elseif p.output and not p.input then
							table.insert(pOuts, p)
						end
					end
					if #pIns > 0 and #pOuts > 0 then
						-- 閥門／溢流閥／分流器：嚴格由輸入口流向輸出口，避免反向倒通
						for _, ip in ipairs(pIns) do
							for _, op in ipairs(pOuts) do
								local a, b = portKey(model.id, ip.name), portKey(model.id, op.name)
								addRev(a, b)
								table.insert(pipeEdges, { a, b })
							end
						end
					else
						-- 雙向轉換器（如 LargeFluidPipeConversion）內部互通
						for index = 2, #pipes do
							local a, b = portKey(model.id, pipes[1].name), portKey(model.id, pipes[index].name)
							addRev(a, b)
							addRev(b, a)
							table.insert(pipeEdges, { a, b })
						end
					end
				end
			end

			if #powers > 0 then
				local role = classifyPowerModel(model, powers, recipes)
				pGraph.modelRole[model.id] = role
				local genGroup = {}
				for _, port in ipairs(powers) do
					local k = portKey(model.id, port.name)
					local isPassIn = role.passInPorts[port.name] == true
					local isPassOut = role.passOutPorts[port.name] == true
					local isGen = false
					if WEATHER_POWER[model.name] then
						isGen = true
					elseif port.output and not port.input and not isPassOut then
						isGen = role.isGenerator or model.name == "NuclearPowerPlant"
					end
					local isConsumer = port.input and not port.output and not isPassIn
					local isRelay = (not isGen and not isConsumer) and ((port.flow or 0) > 0 or isPassOut or role.isConverter)
					pGraph.meta[k] = {
						key = k, id = model.id, model = model, port = port.name, portObj = port,
						limit = port.flow or 0, cap = port.cap or 0,
						input = port.input, output = port.output,
						isGen = isGen, isConsumer = isConsumer, isRelay = isRelay,
						isBattery = role.isBattery, isConverter = role.isConverter,
						isPassIn = isPassIn, isPassOut = isPassOut,
					}
					if isGen then
						table.insert(pGraph.genPorts, k)
						table.insert(genGroup, k)
					elseif role.isBattery then
						table.insert(pGraph.batteryPorts, k)
					end
				end
				if #genGroup > 1 then
					table.insert(genModelPortGroups, genGroup)
				end
				-- 僅加入真實內部通道（變壓器、開關、限流器），多接點電線桿絕不內部合併
				for _, ie in ipairs(role.internalEdges) do
					local a = portKey(model.id, ie.from)
					local b = portKey(model.id, ie.to)
					addPowerEdge(a, b, true, ie.bidir)
					if ie.bidir then
						addPowerEdge(b, a, true, true)
					end
				end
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
				elseif pGraph.meta[a] and pGraph.meta[b] and a ~= b then
					-- 遊戲內電線嚴格單向（ArrowBody 方向即實際電流方向）
					addPowerEdge(a, b, false, false)
					pGraph.extOut[a] = pGraph.extOut[a] or {}
					pGraph.extIn[b] = pGraph.extIn[b] or {}
					table.insert(pGraph.extOut[a], { key = b, id = link[3], port = link[4] })
					table.insert(pGraph.extIn[b], { key = a, id = link[1], port = link[2] })
				end
			end
		end

		-- 從發電機與電池沿嚴格有向邊 BFS，判定哪些接點實際有上游供電
		local function runSourceBfs(seeds, reachMap)
			local q = {}
			for _, k in ipairs(seeds) do
				if not reachMap[k] then
					reachMap[k] = true
					if not pGraph.srcDist[k] then
						pGraph.srcDist[k] = 0
					end
					table.insert(q, k)
				end
			end
			local head = 1
			while head <= #q do
				local cur = q[head]
				head = head + 1
				local d = pGraph.srcDist[cur] or 0
				for _, edge in ipairs(pGraph.outAdj[cur] or {}) do
					local nxt = edge.to
					if not reachMap[nxt] then
						reachMap[nxt] = true
						if not pGraph.srcDist[nxt] or d + 1 < pGraph.srcDist[nxt] then
							pGraph.srcDist[nxt] = d + 1
						end
						table.insert(q, nxt)
					end
				end
			end
		end
		runSourceBfs(pGraph.genPorts, pGraph.genReach)
		runSourceBfs(pGraph.batteryPorts, pGraph.batReach)
		for k in pairs(pGraph.meta) do
			pGraph.powered[k] = (pGraph.genReach[k] == true) or (pGraph.batReach[k] == true)
		end

		-- 僅沿「有效通電方向」合併獨立電網；無上游來電的逆向線（如 1066→1067）絕不併入活電網
		for _, grp in ipairs(genModelPortGroups) do
			for i = 2, #grp do
				join(grp[1], grp[i])
			end
		end
		for u, edges in pairs(pGraph.outAdj) do
			for _, edge in ipairs(edges) do
				local v = edge.to
				if pGraph.powered[u] then
					join(u, v)
				elseif not pGraph.powered[v] then
					join(u, v)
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
					powered = false, gridIndex = nil,
				}
			end
			return nets[root]
		end

		-- 為每個「實際有接線」的獨立通電電網分配穩定編號（電網 #1、電網 #2…），未接線的孤立發電機不佔編號
		local netHasWire = {}
		for k in pairs(pGraph.meta) do
			if (pGraph.extIn[k] and #pGraph.extIn[k] > 0) or (pGraph.extOut[k] and #pGraph.extOut[k] > 0) then
				netHasWire[find(k)] = true
			end
		end
		local poweredRoots = {}
		for k, meta in pairs(pGraph.meta) do
			if pGraph.powered[k] and netHasWire[find(k)] then
				local net = netOf(meta.id, meta.port)
				net.powered = true
				local idNum = tonumber(meta.id) or 1e12
				if not poweredRoots[net.id] or idNum < poweredRoots[net.id].minId then
					poweredRoots[net.id] = { net = net, minId = idNum, root = net.id }
				end
			end
		end
		local gridList = {}
		for _, entry in pairs(poweredRoots) do
			table.insert(gridList, entry)
		end
		table.sort(gridList, function(a, b)
			if a.minId ~= b.minId then
				return a.minId < b.minId
			end
			return a.root < b.root
		end)
		for idx, entry in ipairs(gridList) do
			entry.net.gridIndex = idx
		end

		return nets, netOf, linked, { reached = reachedTerminal, inDeg = inDeg, outDeg = outDeg }, pGraph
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
		local nets, netOf, linked, flow, pGraph = buildNets(snap, recipes)
		local live = {
			snap = snap, nets = nets, netOf = netOf, linked = linked, flow = flow,
			pGraph = pGraph, runs = {}, byModel = {},
		}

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
			local role = pGraph.modelRole[id]
			local info = {
				model = model, runs = {},
				fed = picks[id] and picks[id].fed,
				ambiguous = picks[id] and picks[id].ambiguous,
				portNets = {}, powerNets = {},
				generator = role and role.isGenerator or false,
				powered = false, wired = false,
			}
			live.byModel[id] = info

			local seenPoweredNets, seenWiredNets = {}, {}
			local poweredNetList, wiredNetList, firstPowerNet = {}, {}, nil
			for _, port in ipairs(model.ports) do
				if isPowerPort(model, port) then
					local k = portKey(id, port.name)
					local net = netOf(id, port.name)
					info.portNets[port.name] = net
					firstPowerNet = firstPowerNet or net
					local isPortWired = (pGraph.extIn[k] ~= nil and #pGraph.extIn[k] > 0)
						or (pGraph.extOut[k] ~= nil and #pGraph.extOut[k] > 0)
					if isPortWired then
						info.wired = true
						if not seenWiredNets[net] then
							seenWiredNets[net] = true
							table.insert(wiredNetList, net)
						end
					end
					if pGraph.powered[k] then
						info.powered = true
						if not seenPoweredNets[net] then
							seenPoweredNets[net] = true
							table.insert(poweredNetList, net)
						end
					end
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

			table.sort(poweredNetList, function(a, b)
				return (a.gridIndex or 1e9) < (b.gridIndex or 1e9)
			end)
			info.powerNets = #poweredNetList > 0 and poweredNetList or wiredNetList
			info.powerNet = info.powerNets[1] or firstPowerNet

			-- 僅將電力設備註冊到實際連通且有作用力的電網（避免未接線或未通電接點汙染其他電網）
			if info.powerNet then
				if WIRE_LIMIT[model.name] then
					for _, net in ipairs(poweredNetList) do
						net.limits[model.name] = WIRE_LIMIT[model.name]
					end
				end
				if string.find(model.name, "PowerRate", 1, true) then
					for _, net in ipairs(info.powerNets) do
						net.meters[id] = model
					end
				elseif role and role.isBattery then
					info.powerNet.batteries[id] = model
				elseif not picks[id] or #picks[id].chosen == 0 then
					info.idleUse = nil
					info.knownFullPower = nil
					local hasGenPort = false
					-- 若無管線輸入但所有配方耗電完全一致（例如鋸木機固定 3k、鑄錠機固定 150），仍可精確計入滿載需求
					local uniformPower = nil
					local recs = recipes[model.name]
					if recs and #recs > 0 then
						local allSame = true
						for _, r in ipairs(recs) do
							if r.power <= 0 then
								allSame = false
								break
							end
							if uniformPower == nil then
								uniformPower = r.power
							elseif math.abs(r.power - uniformPower) > 1e-6 then
								allSame = false
								break
							end
						end
						if not allSame then
							uniformPower = nil
						end
					end
					for _, port in ipairs(model.ports) do
						local k = portKey(id, port.name)
						local pm = pGraph.meta[k]
						if pm then
							if pm.isGen then
								hasGenPort = true
								local net = info.portNets[port.name]
								if net then
									net.unknown[id] = model
								end
							elseif pm.isConsumer then
								local useVal = STATION_USE[model.name] or U.parsePower(port.use)
								if useVal then
									info.idleUse = useVal
								elseif uniformPower then
									info.knownFullPower = uniformPower
								elseif pGraph.powered[k] then
									local net = info.portNets[port.name]
									if net then
										net.waiting[id] = model
									end
								end
							end
						end
					end
					if hasGenPort then
						info.idleUse = nil
						info.knownFullPower = nil
					end
				end
			end

			for _, recipe in ipairs(picks[id] and picks[id].chosen or {}) do
				local speed = model.speed or 1
				local run = {
					id = id, model = model, recipe = recipe, share = 1 / #picks[id].chosen,
					speed = speed,
					power = info.powerNet, inputs = {}, outputs = {}, generator = info.generator,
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

		-- 統計全場所有空氣洗滌器／樹木洗滌器的即時與滿載除汙能力（%/h）
		local scrub = { count = 0, active = 0, fullRate = 0, curRate = 0 }
		for _, info in pairs(live.byModel) do
			local mName = info.model.name
			if mName == "Scrubber" or mName == "TreeScrubber" then
				scrub.count = scrub.count + 1
				local pNet = info.powerNet
				local powerOk = (not pNet) or (info.wired == true and info.powered == true)
				for _, run in ipairs(info.runs) do
					if (run.recipe.scrub or 0) > 0 then
						local spd = run.speed or 1
						local full = run.recipe.scrub * run.share * spd
						local cur = powerOk and (run.recipe.scrub * run.use * spd) or 0
						scrub.fullRate = scrub.fullRate + full
						scrub.curRate = scrub.curRate + cur
						if cur > 1e-4 then
							scrub.active = scrub.active + 1
						end
					end
				end
			end
		end
		live.scrub = scrub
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

		local function isModelRunningLive(model)
			return model and model.state ~= nil and not IDLE_STATE[model.state]
		end

		for _, run in ipairs(runs) do
			local recPower = run.recipe.power
			if run.power and recPower ~= 0 then
				local liveRunning = isModelRunningLive(run.model)
				if recPower > 0 then
					-- 僅把實際通電的用電機器計入所屬活電網；即使管線終端尚未接賣場，仍分別計入「實時運作耗電」與「滿載耗電」
					local info = live.byModel[run.id]
					if info and info.powered then
						local fullP = recPower * run.share
						local actP = (run.use > 0) and (recPower * run.use) or (liveRunning and fullP or 0)
						bump(run.power.demand, POWER, fullP)
						if actP > 0 then
							bump(run.power.used, POWER, actP)
						end
					end
				else
					local fullP = math.abs(recPower) * run.share
					local actP = (run.use > 0) and (math.abs(recPower) * run.use) or (liveRunning and fullP or 0)
					bump(run.power.supply, POWER, fullP)
					if actP > 0 then
						bump(run.power.made, POWER, actP)
					end
				end
			end
			if run.power and run.generator and recPower == 0 then
				run.power.unknown[run.id] = run.model
			end
		end
		for _, info in pairs(live.byModel) do
			if info.powerNet and info.powered then
				if info.idleUse and info.idleUse > 0 then
					bump(info.powerNet.used, POWER, info.idleUse)
					bump(info.powerNet.demand, POWER, info.idleUse)
				elseif info.knownFullPower and info.knownFullPower > 0 then
					bump(info.powerNet.demand, POWER, info.knownFullPower)
					if isModelRunningLive(info.model) then
						bump(info.powerNet.used, POWER, info.knownFullPower)
					end
				end
			end
		end

		-- ── 通用單向電流流向、瓶頸限流與單電桿／單接點吞吐量分析 ──
		local function solvePowerFlow()
			local pGraph = live.pGraph
			local pf = {
				poles = {},             -- [modelId] = 電桿／電池／變壓器／開關彙整資訊
				byNode = {},            -- [portKey] = 單接點流向與負載狀態
				starvedByPole = {},     -- [machineId] = poleInfo（被上游超載電桿／電池卡住的機器）
				upstreamPoles = {},     -- [machineId] = { [poleId] = true }
				unpoweredMachines = {}, -- [machineId] = true（有接線但無上游來電／箭頭接反）
			}
			if not pGraph then
				return pf
			end

			local actualDemand, fullDemand = {}, {}
			for _, run in ipairs(runs) do
				if run.recipe.power > 0 then
					local fullP = run.recipe.power * run.share
					local actP = (run.use > 0) and (run.recipe.power * run.use)
						or (isModelRunningLive(run.model) and fullP or 0)
					actualDemand[run.id] = (actualDemand[run.id] or 0) + actP
					fullDemand[run.id] = (fullDemand[run.id] or 0) + fullP
				end
			end
			for id, info in pairs(live.byModel) do
				if info.idleUse and info.idleUse > 0 then
					actualDemand[id] = (actualDemand[id] or 0) + info.idleUse
					fullDemand[id] = (fullDemand[id] or 0) + info.idleUse
				elseif info.knownFullPower and info.knownFullPower > 0 then
					fullDemand[id] = (fullDemand[id] or 0) + info.knownFullPower
					if isModelRunningLive(info.model) then
						actualDemand[id] = (actualDemand[id] or 0) + info.knownFullPower
					end
				end
			end

			local nodeMeta = pGraph.meta
			local powered = pGraph.powered
			local srcDist = pGraph.srcDist

			-- 1) 建立「僅含實際通電節點」的嚴格有向圖，再用 Kahn 拓樸排序（遇人工環路才於最小跳數斷環）
			local actOut, actIn, inDeg = {}, {}, {}
			local poweredKeys = {}
			for k in pairs(nodeMeta) do
				if powered[k] then
					table.insert(poweredKeys, k)
					inDeg[k] = 0
				end
			end
			table.sort(poweredKeys)

			for _, u in ipairs(poweredKeys) do
				for _, edge in ipairs(pGraph.outAdj[u] or {}) do
					local v = edge.to
					if powered[v] then
						local allow = true
						if edge.bidir then
							-- 雙向變壓器依電源距離決定實際流向，避免 2-cycle
							local du, dv = srcDist[u] or 1e9, srcDist[v] or 1e9
							allow = (du < dv) or (du == dv and u < v)
						end
						if allow then
							actOut[u] = actOut[u] or {}
							actIn[v] = actIn[v] or {}
							table.insert(actOut[u], v)
							table.insert(actIn[v], u)
							inDeg[v] = (inDeg[v] or 0) + 1
						end
					end
				end
			end

			local topoOrder, topoRank = {}, {}
			local queue = {}
			for _, k in ipairs(poweredKeys) do
				if (inDeg[k] or 0) == 0 then
					table.insert(queue, k)
				end
			end
			local qHead = 1
			local remaining = #poweredKeys
			while remaining > 0 do
				while qHead <= #queue do
					local u = queue[qHead]
					qHead = qHead + 1
					if not topoRank[u] then
						topoRank[u] = #topoOrder + 1
						table.insert(topoOrder, u)
						remaining = remaining - 1
						for _, v in ipairs(actOut[u] or {}) do
							inDeg[v] = (inDeg[v] or 1) - 1
							if inDeg[v] == 0 and not topoRank[v] then
								table.insert(queue, v)
							end
						end
					end
				end
				if remaining > 0 then
					-- 有環路時取最靠近電源的未排序節點切開，絕不卡死
					local pick, pickDist = nil, math.huge
					for _, k in ipairs(poweredKeys) do
						if not topoRank[k] then
							local d = srcDist[k] or 1e9
							if d < pickDist or (d == pickDist and (not pick or k < pick)) then
								pick, pickDist = k, d
							end
						end
					end
					if not pick then
						break
					end
					table.insert(queue, pick)
				end
			end

			local dagOut, dagIn = {}, {}
			for _, u in ipairs(topoOrder) do
				local ru = topoRank[u]
				for _, v in ipairs(actOut[u] or {}) do
					local rv = topoRank[v]
					if rv and ru < rv then
						dagOut[u] = dagOut[u] or {}
						dagIn[v] = dagIn[v] or {}
						table.insert(dagOut[u], v)
						table.insert(dagIn[v], u)
					end
				end
			end

			-- 2) 反向拓樸（下游機器 → 上游電源）：嚴格依實際箭頭回推目前耗電與滿載耗電（滿足基爾霍夫電流守恆）
			local nodeActual, nodeFull = {}, {}
			for id, act in pairs(actualDemand) do
				local ful = fullDemand[id] or act
				if act > 0 or ful > 0 then
					local model = live.snap.models[id]
					local poweredTargets, wiredAny = {}, false
					if model then
						for _, port in ipairs(model.ports) do
							local k = portKey(id, port.name)
							local meta = nodeMeta[k]
							if meta and meta.isConsumer then
								if pGraph.extIn[k] and #pGraph.extIn[k] > 0 then
									wiredAny = true
								end
								if powered[k] and dagIn[k] and #dagIn[k] > 0 then
									table.insert(poweredTargets, k)
								end
							end
						end
					end
					if #poweredTargets > 0 then
						local shareAct = act / #poweredTargets
						local shareFul = ful / #poweredTargets
						for _, k in ipairs(poweredTargets) do
							nodeActual[k] = (nodeActual[k] or 0) + shareAct
							nodeFull[k] = (nodeFull[k] or 0) + shareFul
						end
					elseif wiredAny then
						pf.unpoweredMachines[id] = true
					end
				end
			end

			local edgeLoad = {}
			for i = #topoOrder, 1, -1 do
				local v = topoOrder[i]
				local act = nodeActual[v] or 0
				local ful = nodeFull[v] or 0
				local parents = dagIn[v]
				if (act > 0 or ful > 0) and parents and #parents > 0 then
					local totalW = 0
					for _, u in ipairs(parents) do
						local lim = nodeMeta[u] and nodeMeta[u].limit or 0
						totalW = totalW + (lim > 0 and lim or 1)
					end
					local loadV = math.max(act, ful)
					for _, u in ipairs(parents) do
						local lim = nodeMeta[u] and nodeMeta[u].limit or 0
						local w = (lim > 0 and lim or 1) / totalW
						nodeActual[u] = (nodeActual[u] or 0) + act * w
						nodeFull[u] = (nodeFull[u] or 0) + ful * w
						edgeLoad[u] = edgeLoad[u] or {}
						edgeLoad[u][v] = (edgeLoad[u][v] or 0) + loadV * w
					end
				end
			end

			-- 3) 正向拓樸（發電機／電池 → 下游）：計算實際可送達電力（含串聯電池／電桿上限截流）與閒置支路餘裕
			local genSupplyLow, genSupplyHigh = {}, {}
			for _, run in ipairs(runs) do
				if run.recipe.power < 0 then
					local rate = -run.recipe.power
					genSupplyLow[run.id] = (genSupplyLow[run.id] or 0) + rate * (run.use or run.share or 1)
					genSupplyHigh[run.id] = (genSupplyHigh[run.id] or 0) + rate * (run.share or 1)
				end
			end
			for id, model in pairs(live.snap.models) do
				if not genSupplyHigh[id] then
					local range = WEATHER_POWER[model.name]
					if range then
						genSupplyLow[id] = range[1]
						genSupplyHigh[id] = range[2]
					end
				end
			end

			local rawInLow, rawInHigh = {}, {}
			local capInLow, capInHigh = {}, {}
			local spareInLow, spareInHigh = {}, {}
			local bottleneckByNode = {}

			for id, high in pairs(genSupplyHigh) do
				local low = genSupplyLow[id] or high
				if high > 0 then
					local model = live.snap.models[id]
					local activeSources, allSources = {}, {}
					if model then
						for _, port in ipairs(model.ports) do
							local k = portKey(id, port.name)
							local meta = nodeMeta[k]
							if meta and meta.isGen then
								table.insert(allSources, k)
								if dagOut[k] and #dagOut[k] > 0 then
									table.insert(activeSources, k)
								end
							end
						end
					end
					local sources = #activeSources > 0 and activeSources or allSources
					if #sources > 0 then
						local sLow, sHigh = low / #sources, high / #sources
						for _, k in ipairs(sources) do
							rawInLow[k] = (rawInLow[k] or 0) + sLow
							rawInHigh[k] = (rawInHigh[k] or 0) + sHigh
							capInLow[k] = (capInLow[k] or 0) + sLow
							capInHigh[k] = (capInHigh[k] or 0) + sHigh
						end
					end
				end
			end

			for _, u in ipairs(topoOrder) do
				local meta = nodeMeta[u]
				local rLow, rHigh = rawInLow[u] or 0, rawInHigh[u] or 0
				local cLow, cHigh = capInLow[u] or 0, capInHigh[u] or 0
				local spLow, spHigh = spareInLow[u] or 0, spareInHigh[u] or 0
				local outRLow, outRHigh = rLow, rHigh
				local outCLow, outCHigh = cLow, cHigh
				local outSpLow, outSpHigh = spLow, spHigh
				local bn = bottleneckByNode[u]

				if meta.isBattery and not pGraph.genReach[u] then
					-- 孤島電池（無上游發電機）：若有餘電，輸出上限即本身 Flowrate
					local now = tonumber(string.match(meta.model.state or "", "^(%d+):%d+$")) or 0
					if now > 0 and meta.limit > 0 then
						outCLow, outCHigh = meta.limit, meta.limit
						outRLow, outRHigh = meta.limit, meta.limit
					end
				elseif not meta.isGen and meta.limit > 0 then
					if cHigh > meta.limit + 1 then
						bn = meta.model
					end
					outCLow = math.min(cLow, meta.limit)
					outCHigh = math.min(cHigh, meta.limit)
					if outSpHigh > meta.limit then
						outSpHigh = meta.limit
					end
					if outSpLow > meta.limit then
						outSpLow = meta.limit
					end
				end

				local children = dagOut[u]
				if children and #children > 0 then
					local loadedChildren, idleChildren = {}, {}
					local uEdgeLoad = edgeLoad[u]
					for _, v in ipairs(children) do
						local el = uEdgeLoad and uEdgeLoad[v] or 0
						if el > 0.1 then
							table.insert(loadedChildren, v)
						else
							table.insert(idleChildren, v)
						end
					end

					if #loadedChildren > 0 then
						-- 依每條邊實際回推的負載佔比分配供電（精確滿足基爾霍夫分流，不會被多對一機器放大）
						local totalLoad = 0
						for _, v in ipairs(loadedChildren) do
							totalLoad = totalLoad + (uEdgeLoad and uEdgeLoad[v] or 0)
						end
						for _, v in ipairs(loadedChildren) do
							local w = (uEdgeLoad and uEdgeLoad[v] or 0) / totalLoad
							rawInLow[v] = (rawInLow[v] or 0) + outRLow * w
							rawInHigh[v] = (rawInHigh[v] or 0) + outRHigh * w
							capInLow[v] = (capInLow[v] or 0) + outCLow * w
							capInHigh[v] = (capInHigh[v] or 0) + outCHigh * w
							if bn and not bottleneckByNode[v] then
								bottleneckByNode[v] = bn
							end
						end
						if #idleChildren > 0 then
							-- 閒置／末端支路僅記下上游扣除目前實耗後的「可分得餘裕」
							local remLow = math.max(0, outCLow - (nodeActual[u] or 0))
							local remHigh = math.max(0, outCHigh - (nodeActual[u] or 0))
							local totalIdleW = 0
							for _, v in ipairs(idleChildren) do
								local lim = nodeMeta[v] and nodeMeta[v].limit or 0
								totalIdleW = totalIdleW + (lim > 0 and lim or 1)
							end
							for _, v in ipairs(idleChildren) do
								local lim = nodeMeta[v] and nodeMeta[v].limit or 0
								local w = (lim > 0 and lim or 1) / totalIdleW
								spareInLow[v] = (spareInLow[v] or 0) + remLow * w
								spareInHigh[v] = (spareInHigh[v] or 0) + remHigh * w
								if bn and not bottleneckByNode[v] then
									bottleneckByNode[v] = bn
								end
							end
						end
					else
						-- 全部支路目前皆待機（無負載）：依接點上限均分可送達供電
						local totalW = 0
						for _, v in ipairs(children) do
							local lim = nodeMeta[v] and nodeMeta[v].limit or 0
							totalW = totalW + (lim > 0 and lim or 1)
						end
						for _, v in ipairs(children) do
							local lim = nodeMeta[v] and nodeMeta[v].limit or 0
							local w = (lim > 0 and lim or 1) / totalW
							rawInLow[v] = (rawInLow[v] or 0) + outRLow * w
							rawInHigh[v] = (rawInHigh[v] or 0) + outRHigh * w
							capInLow[v] = (capInLow[v] or 0) + outCLow * w
							capInHigh[v] = (capInHigh[v] or 0) + outCHigh * w
							if outSpHigh > 0 then
								spareInLow[v] = (spareInLow[v] or 0) + outSpLow * w
								spareInHigh[v] = (spareInHigh[v] or 0) + outSpHigh * w
							end
							if bn and not bottleneckByNode[v] then
								bottleneckByNode[v] = bn
							end
						end
					end
				end
			end

			-- 4) 彙整每座電線桿／電池／變壓器／配電開關的接點、電網歸屬與實際流向
			local overloadedNodes = {}
			for k, meta in pairs(nodeMeta) do
				local act = nodeActual[k] or 0
				local ful = nodeFull[k] or 0
				local rLow, rHigh = rawInLow[k] or 0, rawInHigh[k] or 0
				local cLow, cHigh = capInLow[k] or 0, capInHigh[k] or 0
				local spLow, spHigh = spareInLow[k] or 0, spareInHigh[k] or 0
				local lim = meta.limit
				local isPow = powered[k] == true
				local extInList = pGraph.extIn[k]
				local extOutList = pGraph.extOut[k]
				local extInCount = extInList and #extInList or 0
				local extOutCount = extOutList and #extOutList or 0
				local isWiredPort = (extInCount > 0) or (extOutCount > 0)
				if not isWiredPort and (meta.isPassOut or meta.isConverter) then
					-- 內部串聯出口若入口有接線亦視為已連線
					for _, ie in ipairs(pGraph.inAdj[k] or {}) do
						if ie.internal and pGraph.extIn[ie.from] and #pGraph.extIn[ie.from] > 0 then
							isWiredPort = true
							break
						end
					end
				end

				local outModels = {}
				local outModelCount = 0
				for _, e in ipairs(extOutList or {}) do
					if not outModels[e.id] then
						outModels[e.id] = true
						outModelCount = outModelCount + 1
					end
				end

				local ov = meta.isRelay and lim > 0 and act > lim + 1
				local nr = meta.isRelay and lim > 0 and not ov and ful > lim + 1
				-- 僅在實際輸入已經高於本身上限時判定發電匯入超限（經上游限流後的電桿不會誤報）
				local genOv = meta.isRelay and lim > 0 and cLow > lim + 1
				local genPk = meta.isRelay and lim > 0 and not genOv and cHigh > lim + 1
				local net = live.netOf(meta.id, meta.port)
				local gIdx = isPow and net and net.gridIndex or nil
				local isDeadEnd = isPow and extOutCount == 0 and (not dagOut[k] or #dagOut[k] == 0)

				local entry = {
					key = k, id = meta.id, port = meta.port, limit = lim,
					colorName = meta.portObj and meta.portObj.colorName or nil,
					actual = act, full = ful, overloaded = ov, nearLimit = nr,
					genLow = cLow, genHigh = cHigh, rawLow = rLow, rawHigh = rHigh,
					spareLow = spLow, spareHigh = spHigh,
					genOverloaded = genOv, genPeakOver = genPk,
					isRelay = meta.isRelay, isGen = meta.isGen,
					powered = isPow, wired = isWiredPort,
					extInCount = extInCount, extOutCount = extOutCount,
					outModelCount = outModelCount, isDeadEnd = isDeadEnd,
					gridIndex = gIdx, net = net,
					bottleneck = bottleneckByNode[k],
				}
				pf.byNode[k] = entry
				if ov then
					overloadedNodes[k] = true
				end
				if meta.isRelay then
					local p = pf.poles[meta.id]
					if not p then
						p = {
							id = meta.id, model = meta.model,
							isBattery = meta.isBattery, isConverter = meta.isConverter,
							totalLimit = 0, perNodeLimit = lim, nodeCount = 0,
							totalActual = 0, totalFull = 0,
							totalGenLow = 0, totalGenHigh = 0,
							totalRawLow = 0, totalRawHigh = 0,
							totalSpareLow = 0, totalSpareHigh = 0,
							wiredCount = 0, poweredCount = 0, unpoweredWiredCount = 0,
							overloaded = false, nearLimit = false,
							genOverloaded = false, genPeakOver = false,
							gridIndices = {}, gridNets = {},
							inSources = {}, outTargets = {},
							inEdgeCount = 0, outEdgeCount = 0,
							bottleneck = nil, isAllDeadEnd = false,
							nodes = {},
						}
						pf.poles[meta.id] = p
					end
					p.nodeCount = p.nodeCount + 1
					if meta.isConverter then
						p.totalLimit = math.max(p.totalLimit, lim)
						p.totalActual = math.max(p.totalActual, act)
						p.totalFull = math.max(p.totalFull, ful)
						p.totalGenLow = math.max(p.totalGenLow, cLow)
						p.totalGenHigh = math.max(p.totalGenHigh, cHigh)
						p.totalRawLow = math.max(p.totalRawLow, rLow)
						p.totalRawHigh = math.max(p.totalRawHigh, rHigh)
						p.totalSpareLow = math.max(p.totalSpareLow, spLow)
						p.totalSpareHigh = math.max(p.totalSpareHigh, spHigh)
					else
						p.totalLimit = p.totalLimit + lim
						p.totalActual = p.totalActual + act
						p.totalFull = p.totalFull + ful
						p.totalGenLow = p.totalGenLow + cLow
						p.totalGenHigh = p.totalGenHigh + cHigh
						p.totalRawLow = p.totalRawLow + rLow
						p.totalRawHigh = p.totalRawHigh + rHigh
						p.totalSpareLow = p.totalSpareLow + spLow
						p.totalSpareHigh = p.totalSpareHigh + spHigh
					end
					if lim > 0 and (p.perNodeLimit == 0 or lim < p.perNodeLimit) then
						p.perNodeLimit = lim
					end
					if isWiredPort then
						p.wiredCount = p.wiredCount + 1
						if not isPow then
							p.unpoweredWiredCount = p.unpoweredWiredCount + 1
						end
					end
					if isPow then
						p.poweredCount = p.poweredCount + 1
						if gIdx and not p.gridNets[gIdx] then
							p.gridNets[gIdx] = net
							table.insert(p.gridIndices, gIdx)
						end
					end
					if entry.bottleneck and entry.bottleneck.id ~= meta.id and not p.bottleneck then
						p.bottleneck = entry.bottleneck
					end
					if ov then p.overloaded = true end
					if nr then p.nearLimit = true end
					if genOv then p.genOverloaded = true end
					if genPk then p.genPeakOver = true end
					table.insert(p.nodes, entry)
				end
			end

			for _, p in pairs(pf.poles) do
				table.sort(p.nodes, function(a, b)
					return a.port < b.port
				end)
				table.sort(p.gridIndices)
				-- 收集本設備全部電力接點的實際外部來向與去向（含開關／限流器的輸入接點）
				for _, port in ipairs(p.model.ports) do
					if isPowerPort(p.model, port) then
						local pk = portKey(p.id, port.name)
						for _, e in ipairs(pGraph.extIn[pk] or {}) do
							p.inEdgeCount = p.inEdgeCount + 1
							if live.snap.models[e.id] then
								p.inSources[e.id] = live.snap.models[e.id]
							end
						end
						for _, e in ipairs(pGraph.extOut[pk] or {}) do
							p.outEdgeCount = p.outEdgeCount + 1
							if live.snap.models[e.id] then
								p.outTargets[e.id] = live.snap.models[e.id]
							end
						end
					end
				end
				if p.poweredCount > 0 then
					if p.isConverter then
						p.isAllDeadEnd = (p.outEdgeCount == 0)
					else
						local allDead = true
						for _, node in ipairs(p.nodes) do
							if node.powered and not node.isDeadEnd then
								allDead = false
								break
							end
						end
						p.isAllDeadEnd = allDead
					end
				end
				if p.totalLimit > 0 then
					if p.totalActual > p.totalLimit + 1 then
						p.overloaded = true
					elseif not p.overloaded and p.totalFull > p.totalLimit + 1 then
						p.nearLimit = true
					end
					if p.totalGenLow > p.totalLimit + 1 then
						p.genOverloaded = true
					elseif not p.genOverloaded and p.totalGenHigh > p.totalLimit + 1 then
						p.genPeakOver = true
					end
				end
			end

			-- 5) 沿嚴格有向邊回溯每台用電機器真正的上游電線桿／電池，找出被限流卡住的機器
			for id in pairs(live.byModel) do
				local model = live.snap.models[id]
				if model and not pf.poles[id] then
					local seenNode = {}
					local bq = {}
					for _, port in ipairs(model.ports) do
						local k = portKey(id, port.name)
						local meta = nodeMeta[k]
						if meta and meta.isConsumer and powered[k] then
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
						for _, u in ipairs(dagIn[cur] or {}) do
							if not seenNode[u] then
								seenNode[u] = true
								local um = nodeMeta[u]
								if um then
									if um.isRelay then
										polesForMachine = polesForMachine or {}
										polesForMachine[um.id] = true
										if overloadedNodes[u] or (pf.poles[um.id] and pf.poles[um.id].overloaded) then
											hitOverloaded = hitOverloaded or pf.poles[um.id]
										end
									end
									if um.isRelay or um.isPassIn then
										table.insert(bq, u)
									end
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
			return pf
		end

		live.powerFlow = solvePowerFlow()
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
			if not seen[recipe.machine.name] and not recipe.ratioOnly and not recipe.planOnly then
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
		return U.powerRange(low, high, false)
	end

	-- 接口都沒有連線時，這台自成一個空電網，列出來只會是 0
	local function isWired(live, info)
		if info.wired ~= nil then
			return info.wired
		end
		for _, port in ipairs(info.model.ports) do
			if isPowerPort(info.model, port) and live.linked[portKey(info.model.id, port.name)] then
				return true
			end
		end
		return false
	end

	-- 實際是否有上游電源沿單向電線箭頭供電至此建物
	local function isPowered(live, info)
		if info.powered ~= nil then
			return info.powered
		end
		return isWired(live, info)
	end

	local DEFAULT_CONNECTOR_COLOR = {
		A = "藍", B = "紅", C = "綠", D = "黃",
		E = "藍", F = "紅", G = "黃", H = "綠",
	}

	-- 接點名稱精簡化並附上顏色標示（例如 A(藍)、B(紅)、C(綠)、D(黃)）
	local function shortPortLabel(portName, colorName)
		local letter = string.match(portName, "^Connector([A-H])$")
		if letter then
			local col = (colorName and colorName ~= "") and colorName or DEFAULT_CONNECTOR_COLOR[letter]
			return col and (letter .. "(" .. col .. ")") or letter
		end
		local idxIn = string.match(portName, "^In(%d+)MainConnector$")
		if idxIn then
			return "入" .. idxIn
		end
		local idxOut = string.match(portName, "^Out(%d+)MainConnector$")
		if idxOut then
			return "出" .. idxOut
		end
		local idxOv = string.match(portName, "^Overflow(%d+)MainConnector$")
		if idxOv then
			return "溢" .. idxOv
		end
		if portName == "HVMainConnector" or portName == "HVConnector" then
			return "高壓"
		elseif portName == "NVMainConnector" then
			return "中壓"
		elseif portName == "InMainConnector" then
			return "輸入"
		elseif portName == "OutMainConnector" then
			return "輸出"
		end
		local num = string.match(portName, "^MainConnector(%d+)$")
		if num then
			return "接點" .. num
		end
		if portName == "MainConnector" or portName == "Connector" then
			return "主接點"
		end
		return portName
	end

	-- 流向摘要用的簡短建物名
	local function shortMachineLabel(db, name)
		local zh = db.machines[name] and db.machines[name].zh or name
		zh = string.gsub(zh, "電線桿", "桿")
		zh = string.gsub(zh, "風力發電機%s*", "風力")
		return zh
	end

	-- 把來源或去向模型集彙整成單行精簡標籤（例如「中壓電池 ×2」「12 台機器 + 1 桿」）
	local function summarizeModelsBrief(db, modelMap, emptyText)
		if not modelMap or not next(modelMap) then
			return emptyText
		end
		local powerCounts, machineCounts = {}, {}
		local powerTypes, machineTypes, totalMachines = 0, 0, 0
		for _, m in pairs(modelMap) do
			if m.category == "Power" then
				if not powerCounts[m.name] then
					powerTypes = powerTypes + 1
				end
				powerCounts[m.name] = (powerCounts[m.name] or 0) + 1
			else
				if not machineCounts[m.name] then
					machineTypes = machineTypes + 1
				end
				machineCounts[m.name] = (machineCounts[m.name] or 0) + 1
				totalMachines = totalMachines + 1
			end
		end
		local parts = {}
		if totalMachines > 0 then
			if machineTypes == 1 then
				for name, cnt in pairs(machineCounts) do
					table.insert(parts, shortMachineLabel(db, name) .. (cnt > 1 and (" ×" .. cnt) or ""))
				end
			else
				table.insert(parts, totalMachines .. " 台機器")
			end
		end
		if powerTypes > 0 then
			local pNames = U.sortedKeys(powerCounts)
			if totalMachines > 0 then
				local pTotal = 0
				for _, cnt in pairs(powerCounts) do
					pTotal = pTotal + cnt
				end
				if powerTypes == 1 and pTotal == 1 then
					table.insert(parts, shortMachineLabel(db, pNames[1]))
				else
					table.insert(parts, pTotal .. " 電力設備")
				end
			elseif powerTypes == 1 then
				local n = pNames[1]
				local cnt = powerCounts[n]
				table.insert(parts, shortMachineLabel(db, n) .. (cnt > 1 and (" ×" .. cnt) or ""))
			else
				for i = 1, math.min(2, #pNames) do
					local n = pNames[i]
					local cnt = powerCounts[n]
					table.insert(parts, shortMachineLabel(db, n) .. (cnt > 1 and (" ×" .. cnt) or ""))
				end
				if #pNames > 2 then
					table.insert(parts, "其他 ×" .. (#pNames - 2))
				end
			end
		end
		return table.concat(parts, " + ")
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

	-- 前段電池滿、後段電池空，代表電夠但中間送不過去；多顆電池自動彙整避免洗版過長
	local function describeBatteries(db, card, net, used, watch, labelPrefix)
		local full, empty = false, false
		local total, fullCount, emptyCount = 0, 0, 0
		local sumNow, sumSize, sumTrend, trendCount = 0, 0, 0, 0
		local singleText, singleTone = nil, "good"
		for _, id in ipairs(U.sortedKeys(net.batteries)) do
			local now, size = string.match(net.batteries[id].state or "", "^(%d+):(%d+)$")
			if now then
				now, size = tonumber(now), tonumber(size)
				total = total + 1
				sumNow = sumNow + now
				sumSize = sumSize + size
				local trend = watch and watch(id, now)
				local charged = now >= size * 0.995
				local steady = trend and math.abs(trend) < 0.01 * math.max(used, 1)
				if charged then
					fullCount = fullCount + 1
				end
				local isEmpty = now < size * 0.02 and (steady or trend ~= nil and trend < 0)
				if isEmpty then
					emptyCount = emptyCount + 1
				end
				if trend then
					sumTrend = sumTrend + trend
					trendCount = trendCount + 1
				end
				full = full or charged
				empty = empty or isEmpty
				if total == 1 then
					local change = charged and "已充飽" or steady and "持平"
						or trend and ((trend >= 0 and "+" or "-") .. U.powerCompact(math.abs(trend)) .. "/s") or "量測中"
					singleText = string.format("%.0f%%　%s", size > 0 and (now / size * 100) or 0, change)
					singleTone = not charged and trend and trend < 0 and not steady and "bad" or "good"
				end
			end
		end
		local prefix = labelPrefix or ""
		if total == 1 then
			card.row(prefix .. "電池", singleText, singleTone)
		elseif total > 1 then
			local avgPct = sumSize > 0 and (sumNow / sumSize * 100) or 0
			local summary, tone = nil, "good"
			if fullCount == total then
				summary = "全滿 100%"
			else
				local steady = trendCount > 0 and math.abs(sumTrend) < 0.01 * math.max(used, 1)
				local ratePart = trendCount == 0 and "量測中"
					or steady and "持平"
					or ((sumTrend >= 0 and "+" or "-") .. U.powerCompact(math.abs(sumTrend)) .. "/s")
				local detailPart = (fullCount > 0 or emptyCount > 0)
					and string.format("（%d滿/%d空）", fullCount, emptyCount) or ""
				summary = string.format("均 %.0f%%　%s%s", avgPct, ratePart, detailPart)
				if (trendCount > 0 and sumTrend < 0 and not steady) or emptyCount > 0 then
					tone = "bad"
				elseif fullCount < total then
					tone = "warn"
				end
			end
			card.row(prefix .. "電池 ×" .. total, summary, tone)
		end
		if full and empty then
			local limits = {}
			for _, name in ipairs(U.sortedKeys(net.limits)) do
				if net.limits[name] < used then
					table.insert(limits, shortMachineLabel(db, name) .. " " .. U.powerCompact(net.limits[name]))
				end
			end
			card.tip("有電池滿、有電池沒電：電夠但送不過去，多並聯幾條或換高階"
				.. (#limits > 0 and "（接點上限：" .. table.concat(limits, "、") .. "）" or ""), "bad")
		end
	end

	-- 單一電網的精簡供需與提示輸出
	local function describeSingleGridSummary(db, card, net, watch, detail, prefix)
		local used = net.used[POWER] or 0
		local demand = net.demand[POWER] or used
		local low, high, weather, open = powerSupply(net)
		local made = next(open) and (low > 0 and "至少 " .. U.power(low) or "未知") or rangeText(low, high)
		local usedText = (demand > used + 1)
			and (U.powerCompact(used) .. "／滿 " .. U.powerCompact(demand))
			or U.power(used)
		local pfx = prefix or ""
		card.row(pfx .. "電網發電", made, "text", POWER)
		card.row(pfx .. "電網耗電", usedText, "text", POWER)
		describeBatteries(db, card, net, used, watch, pfx)
		if detail and next(weather) then
			card.tip(countText(db, weather) .. "（Wiki 範圍估算）", "dim")
		end
		if detail and next(open) then
			card.tip("發電量未知：" .. countText(db, open) .. "（可在「設定」填實測值）", "dim")
		end
		if detail and next(net.waiting) then
			card.tip("待機未計入：" .. countText(db, net.waiting), "dim")
		end
		if next(open) then
			return
		end
		if used <= low or near(used, low) then
			if demand > high and not near(demand, high) then
				card.tip("滿載耗電 " .. U.power(demand) .. " 將超過電網發電上限", "warn")
			end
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

	-- detail：指向發電機、電池、電線桿時顯示流向、吞吐量與精簡接點分組；一般機器只留供需與問題
	local function describePower(db, live, info, card, watch, detail)
		local pf = live.powerFlow
		local pole = pf and pf.poles[info.model.id]
		if not isWired(live, info) then
			if detail and pole and pole.totalLimit > 0 then
				local kindLabel = pole.isBattery and "電池" or (pole.isConverter and "變壓" or "電桿")
				local capText = (pole.nodeCount > 1 and not pole.isConverter)
					and (U.power(pole.totalLimit) .. "（" .. pole.nodeCount .. "×" .. U.powerCompact(pole.perNodeLimit) .. "）")
					or U.power(pole.totalLimit)
				card.row("單" .. kindLabel .. "上限", capText, "dim", POWER)
			end
			card.tip("電力接口還沒接上電線", "bad")
			return
		end

		-- 電線桿／電池／變壓器／配電開關：聚焦實際電流走向、單桿瓶頸與獨立電網歸屬
		if detail and pole and pole.totalLimit > 0 then
			local kindLabel = pole.isBattery and "電池" or (pole.isConverter and "變壓" or "電桿")
			if #pole.gridIndices >= 2 then
				card.status = "跨 " .. #pole.gridIndices .. " 個電網"
			elseif #pole.gridIndices == 1 then
				card.status = "電網 #" .. pole.gridIndices[1]
			else
				card.status = "未通電"
			end

			-- 1) 實際電流走向（進 ← 來源 → 去向）
			local srcText = summarizeModelsBrief(db, pole.inSources, "無來電")
			local dstText = summarizeModelsBrief(db, pole.outTargets, "末端")
			local dirTone = (pole.poweredCount == 0) and "bad" or (pole.isAllDeadEnd and "dim" or "good")
			card.row("電流走向", srcText .. " → " .. dstText, dirTone)

			-- 2) 本桿／本機通過電流與上限（精簡單行）
			if pole.poweredCount == 0 then
				local capText = (pole.nodeCount > 1 and not pole.isConverter)
					and (U.power(pole.totalLimit) .. "（" .. pole.nodeCount .. "×" .. U.powerCompact(pole.perNodeLimit) .. "）")
					or U.power(pole.totalLimit)
				card.row("單" .. kindLabel .. "上限", capText, "dim", POWER)
			else
				local flowStr
				if pole.totalActual > 0.1 then
					flowStr = U.powerCompact(pole.totalActual) .. "／" .. U.powerCompact(pole.totalLimit)
					if pole.totalFull > pole.totalActual + 1 then
						flowStr = flowStr .. "（滿 " .. U.powerCompact(pole.totalFull) .. "）"
					end
				elseif pole.totalFull > 0.1 then
					flowStr = "待機｜滿 " .. U.powerCompact(pole.totalFull) .. "／" .. U.powerCompact(pole.totalLimit)
				else
					flowStr = "0／" .. U.powerCompact(pole.totalLimit) .. (pole.isAllDeadEnd and "（末端）" or "（待機）")
				end
				local flowTone = pole.overloaded and "bad" or (pole.nearLimit and "warn" or "good")
				card.row("通過電流", flowStr, flowTone, POWER)

				if pole.isBattery and (pole.genOverloaded or pole.genPeakOver) then
					card.row("發電匯入", U.powerRange(pole.totalRawLow, pole.totalRawHigh) .. "（超上限）",
						pole.genOverloaded and "bad" or "warn", POWER)
				elseif pole.bottleneck then
					local bnZh = shortMachineLabel(db, pole.bottleneck.name)
					local avail = pole.totalGenHigh > 0.1 and pole.totalGenHigh or pole.totalSpareHigh
					if avail > 0.1 and avail < pole.totalLimit - 1 then
						local bnTone = (pole.totalActual > avail + 1) and "bad" or "warn"
						card.row("本路可達", U.power(avail) .. "（受" .. bnZh .. "限流）", bnTone, POWER)
					end
				elseif pole.isAllDeadEnd and pole.totalSpareHigh > 0.1 then
					card.row("本路餘裕", U.power(pole.totalSpareHigh) .. "（末端可接）", "dim", POWER)
				end
			end

			-- 3) 各接點（A～D／A～H 等）獨立逐條顯示，以精簡格式避免過長截斷
			if pole.nodeCount > 1 then
				local multiGrid = #pole.gridIndices >= 2
				for _, node in ipairs(pole.nodes) do
					if pole.nodeCount <= 8 or node.wired or node.powered or node.actual > 0.1 or node.full > 0.1 then
						local label = shortPortLabel(node.port, node.colorName)
						local text, tone
						if not node.wired and not node.powered then
							text, tone = "未接線", "dim"
						elseif not node.powered then
							text = node.outModelCount > 0 and ("無來電 → " .. node.outModelCount .. " 處") or "無來電"
							tone = "bad"
						elseif node.actual > 0.1 then
							tone = node.overloaded and "bad"
								or ((node.nearLimit or (node.limit > 0 and node.actual > node.limit * 0.85)) and "warn" or "good")
							text = U.powerCompact(node.actual) .. "／" .. U.powerCompact(node.limit)
							if node.overloaded then
								text = text .. string.format(" 超載%.0f%%", node.actual / node.limit * 100)
							elseif node.nearLimit then
								text = text .. " 滿載超限"
							elseif node.full > node.actual + 1 then
								text = text .. "（滿 " .. U.powerCompact(node.full) .. "）"
							end
						elseif node.full > 0.1 then
							tone = node.nearLimit and "warn" or "good"
							text = "待機｜滿 " .. U.powerCompact(node.full) .. "／" .. U.powerCompact(node.limit)
							if node.nearLimit then
								text = text .. " 超限"
							end
						elseif node.isDeadEnd then
							tone = "dim"
							text = "末端｜0／" .. U.powerCompact(node.limit)
						else
							tone = "good"
							text = "待機｜0／" .. U.powerCompact(node.limit)
						end
						if multiGrid and node.gridIndex then
							text = "網#" .. node.gridIndex .. "｜" .. text
						end
						card.row("　" .. label, text, tone, POWER)
					end
				end
			end

			-- 4) 未通電／超載／限流診斷提示
			if pole.poweredCount == 0 then
				if pole.inEdgeCount == 0 and pole.outEdgeCount > 0 then
					card.tip("只有輸出箭頭、沒有上游來電；電線為單向，無法從下游倒流供電", "bad")
				else
					card.tip("上游未接通發電機或電池，請檢查電線箭頭方向", "bad")
				end
				return
			elseif pole.unpoweredWiredCount > 0 then
				card.tip("有 " .. pole.unpoweredWiredCount .. " 個接點已接線但無上游來電，請檢查箭頭方向", "warn")
			end

			if pole.overloaded then
				local excess = math.max(0, pole.totalActual - pole.totalLimit)
				for _, node in ipairs(pole.nodes) do
					if node.overloaded then
						excess = math.max(excess, node.actual - node.limit)
					end
				end
				local fixHint = pole.isBattery and "換高階電池或並聯分流" or "換高階電桿或並聯分流"
				card.tip("單" .. kindLabel .. "超載（超 " .. U.powerCompact(excess) .. "），下游缺電 → " .. fixHint, "bad")
			elseif pole.nearLimit then
				local fixHint = pole.isBattery and "建議換高階電池或並聯" or "建議換高階電桿或並聯"
				card.tip("下游滿載時此" .. kindLabel .. "將超載 → " .. fixHint, "warn")
			elseif pole.isBattery and pole.genOverloaded then
				card.tip("發電匯入超過電池上限（" .. U.powerCompact(pole.totalLimit) .. "），實際輸出被限制 → 多並聯電池或換高階", "warn")
			elseif pole.isBattery and pole.genPeakOver then
				card.tip("高峰發電會超過此電池上限（" .. U.powerCompact(pole.totalLimit) .. "），建議並聯電池或換高階", "warn")
			end

			-- 5) 所屬獨立電網摘要（單網詳列，多網各一行精簡並列）
			if #pole.gridIndices >= 2 then
				for _, gIdx in ipairs(pole.gridIndices) do
					local gNet = pole.gridNets[gIdx]
					local used = gNet.used[POWER] or 0
					local demand = gNet.demand[POWER] or used
					local low, high, _, open = powerSupply(gNet)
					local made = next(open) and (low > 0 and "≥" .. U.powerCompact(low) or "未知") or U.powerRange(low, high, true)
					local usedPart = (demand > used + 1)
						and (U.powerCompact(used) .. "（滿" .. U.powerCompact(demand) .. "）")
						or U.powerCompact(used)
					local gTone = (not next(open) and used > high and not near(used, high)) and "bad"
						or ((not next(open) and (used > low or demand > high) and not near(used, low)) and "warn" or "text")
					card.row("網#" .. gIdx .. " 供／耗", made .. " ／ " .. usedPart, gTone, POWER)
				end
			elseif #pole.gridIndices == 1 then
				describeSingleGridSummary(db, card, pole.gridNets[pole.gridIndices[1]], watch, detail)
			end
			return
		end

		-- 一般機器或發電機（非中繼電桿）
		local net = info.powerNet
		if not net then
			return
		end
		if not isPowered(live, info) then
			card.tip("已接電線但未通電：上游無電源或電線箭頭接反", "bad")
			return
		end
		if detail and net.gridIndex then
			card.status = "電網 #" .. net.gridIndex
		end
		describeSingleGridSummary(db, card, net, watch, detail)
		if pf and pf.starvedByPole[info.model.id] then
			local badPole = pf.starvedByPole[info.model.id]
			local poleZh = db.machines[badPole.model.name] and db.machines[badPole.model.name].zh or badPole.model.name
			local limitLabel = badPole.nodeCount > 1 and "單接點上限 " or "最大吞吐量 "
			card.tip("上游 " .. poleZh .. " 超載（" .. limitLabel .. U.power(badPole.perNodeLimit) .. "），可能導致本機缺電", "bad")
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

	local WATER_SCRUB_PER_UNIT = {
		["Water"] = { rate = 3.24, tag = "一般水（100% 基準）" },
		["Filtered Water"] = { rate = 3.57, tag = "過濾水（+10% 除汙）" },
		["Distilled Water"] = { rate = 6.29, tag = "蒸餾水（+90% 最高效）" },
	}

	local function readWorldPollutionPct()
		local pol = ReplicatedStorage:FindFirstChild("Pollution")
		if not pol then
			return nil
		end
		local maxVal = tonumber(pol:GetAttribute("Max"))
		if maxVal and maxVal > 0 then
			return (pol.Value / maxVal) * 100
		end
		local fac = tonumber(pol:GetAttribute("DisplayedFactor"))
		return fac and (fac * 100) or nil
	end

	-- 計算兩台機器間最精簡的整數配平比例（例如 1 台水泵 2 → 12 台空氣洗滌器）
	local function ratioPairText(aRate, bRate, aName, bName)
		if not aRate or not bRate or aRate <= 0 or bRate <= 0 then
			return nil
		end
		local n, d = U.rational(aRate / bRate, 40)
		if n and d and n > 0 and d > 0 then
			return string.format("%d 台%s → %d 台%s", d, aName, n, bName)
		end
		if aRate >= bRate then
			return string.format("1 台%s ≈ %s 台%s", aName, U.num(aRate / bRate), bName)
		end
		return string.format("%s 台%s ≈ 1 台%s", U.num(bRate / aRate), aName, bName)
	end

	local function describeWaterCapacityRow(card, item, rateVal)
		if not rateVal or rateVal <= 0 then
			return
		end
		if item == "Water" then
			local scrubN = rateVal / 0.5
			local filtN = rateVal / 2
			card.row("　水配平", string.format("可供 %s 台洗滌器（-%s%%/h）｜或 %s 台過濾廠",
				U.num(scrubN), U.num(scrubN * 3.24), U.num(filtN)), "dim")
		elseif item == "Filtered Water" then
			local scrubN = rateVal / 0.5
			card.row("　過濾水配平", string.format("可供 %s 台洗滌器（-%s%%/h，+10%%）",
				U.num(scrubN), U.num(scrubN * 3.57)), "dim")
		elseif item == "Distilled Water" then
			local scrubN = rateVal / 0.5
			card.row("　蒸餾水配平", string.format("可供 %s 台洗滌器（-%s%%/h，+90%%）",
				U.num(scrubN), U.num(scrubN * 6.29)), "dim")
		end
	end

	local function describeBalanceAndPollution(db, live, info, card)
		local machine = db.machines[info.model.name]
		local mName = info.model.name
		local isScrubber = (mName == "Scrubber" or mName == "TreeScrubber")
		local polPct = readWorldPollutionPct()
		local polTone = polPct and (polPct <= 0 and "good" or polPct < 66 and "good" or polPct < 100 and "warn" or "bad") or "dim"

		-- 1) 通用配平說明（上游／下游整數配平比例 + 多種水除汙配平）
		local ratioLines, seenRatio = {}, {}
		local function pushRatio(labelTxt, valTxt, tone)
			local key = labelTxt .. "|" .. valTxt
			if not seenRatio[key] and #ratioLines < 4 then
				seenRatio[key] = true
				table.insert(ratioLines, { labelTxt, valTxt, tone or "dim" })
			end
		end

		if #info.runs > 0 then
			for _, run in ipairs(info.runs) do
				for _, input in ipairs(run.inputs) do
					local makerRecipe, makerSpd, makerModels, eaterModels = nil, 1, {}, {}
					for _, net in ipairs(input.nets) do
						for _, mr in ipairs(net.makers[input.item] or {}) do
							makerModels[mr.id] = true
							if not makerRecipe then
								makerRecipe = mr.recipe
								makerSpd = mr.speed or 1
							end
						end
						for _, er in ipairs(net.eaters[input.item] or {}) do
							eaterModels[er.id] = true
						end
					end
					if not makerRecipe then
						makerRecipe = db.byId[db.best[input.item] or ""]
					end
					if makerRecipe and makerRecipe.out[input.item] then
						local rTxt = ratioPairText(makerRecipe.out[input.item] * makerSpd, input.rate, makerRecipe.machine.zh, machine.zh)
						if rTxt then
							local mCnt, eCnt = 0, 0
							for _ in pairs(makerModels) do mCnt = mCnt + 1 end
							for _ in pairs(eaterModels) do eCnt = eCnt + 1 end
							local curTag = (mCnt > 0 and eCnt > 0) and string.format("（場上 %d:%d）", mCnt, eCnt) or ""
							pushRatio("上游配平", rTxt .. curTag, "text")
						end
					end
				end
				for _, output in ipairs(run.outputs) do
					local eaterRecipe, eaterSpd, makerModels, eaterModels = nil, 1, {}, {}
					for _, net in ipairs(output.nets) do
						for _, er in ipairs(net.eaters[output.item] or {}) do
							eaterModels[er.id] = true
							if not eaterRecipe then
								eaterRecipe = er.recipe
								eaterSpd = er.speed or 1
							end
						end
						for _, mr in ipairs(net.makers[output.item] or {}) do
							makerModels[mr.id] = true
						end
					end
					if eaterRecipe and eaterRecipe.inp[output.item] then
						local rTxt = ratioPairText(output.rate, eaterRecipe.inp[output.item] * eaterSpd, machine.zh, eaterRecipe.machine.zh)
						if rTxt then
							local mCnt, eCnt = 0, 0
							for _ in pairs(makerModels) do mCnt = mCnt + 1 end
							for _ in pairs(eaterModels) do eCnt = eCnt + 1 end
							local curTag = (mCnt > 0 and eCnt > 0) and string.format("（場上 %d:%d）", mCnt, eCnt) or ""
							pushRatio("下游配平", rTxt .. curTag, "text")
						end
					end
				end
			end
		end

		local hasWaterOut = false
		for _, run in ipairs(info.runs) do
			for _, output in ipairs(run.outputs) do
				if WATER_SCRUB_PER_UNIT[output.item] then
					hasWaterOut = true
				end
			end
		end

		if #ratioLines > 0 or hasWaterOut then
			card.head("配平說明")
			for _, rl in ipairs(ratioLines) do
				card.row(rl[1], rl[2], rl[3])
			end
			for _, run in ipairs(info.runs) do
				for _, output in ipairs(run.outputs) do
					if WATER_SCRUB_PER_UNIT[output.item] then
						describeWaterCapacityRow(card, output.item, output.rate * run.share)
					end
				end
			end
		elseif #info.runs == 0 then
			if mName == "Scrubber" then
				card.head("配平說明（三種水除汙比較）")
				card.row("一般水 0.5/秒", "除汙 -3.24%/h｜1 水泵2 → 12 台", "text", "Water")
				card.row("過濾水 0.5/秒", "除汙 -3.57%/h (+10%)｜1 過濾廠 → 3 台", "good", "Filtered Water")
				card.row("蒸餾水 0.5/秒", "除汙 -6.29%/h (+90%)｜1 常壓蒸餾 → 34 台", "good", "Distilled Water")
				card.row("耗電／殘渣", "15 kMF/s｜輸出殘渣 1/秒（勿排傾倒場）", "dim")
			elseif mName == "TreeScrubber" then
				card.head("配平說明（樹木洗滌器）")
				card.row("一般水 18/秒", "除汙 -3.88%/h｜3 水泵2 → 1 台", "good", "Water")
				card.row("耗電／殘渣", "免電｜殘渣 6/秒（負汙染漸降）", "dim")
			elseif mName == "FiltrationPlant" then
				card.head("配平說明（過濾廠）")
				card.row("水 → 過濾水", "水 2/秒 → 過濾水 1.5/秒", "text", "Filtered Water")
				card.row("建議配比", "1 水泵2 → 3 過濾廠 → 9 空氣洗滌器", "good")
			elseif mName == "WaterTreatmentPlant" then
				card.head("配平說明（水處理廠）")
				card.row("多種水 → 蒸餾水", "水／冷凝水／汙染水 + 蒸氣 → 蒸餾水", "text", "Distilled Water")
				card.row("除汙用途", "蒸餾水接洗滌器可 +90% 除汙（-6.29%/h）", "good")
			elseif mName == "Polisher" then
				card.head("配平說明（凝結水精處理機）")
				card.row("冷凝水 → 蒸餾水", "400/秒 + 鹽酸 1 + 氫氧化鈉 1 → 蒸餾水 400", "text", "Distilled Water")
			end
		end

		-- 2) 汙染與除汙資訊
		if isScrubber then
			card.head("汙染淨化")
			local powerOk = (not info.powerNet) or (isWired(live, info) and isPowered(live, info))
			local curScrub, fullScrub, waterKind = 0, 0, nil
			local dumpingResidue = false
			for _, run in ipairs(info.runs) do
				if (run.recipe.scrub or 0) > 0 then
					local spd = run.speed or 1
					fullScrub = fullScrub + run.recipe.scrub * run.share * spd
					curScrub = curScrub + (powerOk and (run.recipe.scrub * run.use * spd) or 0)
					waterKind = waterKind or (run.inputs[1] and run.inputs[1].item)
				end
				for _, output in ipairs(run.outputs) do
					if output.item == "Residue" then
						for _, net in ipairs(output.nets) do
							for _, sm in pairs(net.sinks) do
								if sm.name == "LiquidDump" then
									dumpingResidue = true
								end
							end
						end
					end
				end
			end
			if fullScrub > 0 then
				card.row("本機除汙", string.format("-%s%%/h／-%s%%/h", U.num(curScrub), U.num(fullScrub)),
					curScrub > 1e-4 and "good" or "warn", SCRUB)
				local wInfo = waterKind and WATER_SCRUB_PER_UNIT[waterKind]
				if wInfo then
					card.row("水種效率", mName == "TreeScrubber" and "一般水（0%汙染基準，負汙染漸降）" or wInfo.tag,
						waterKind == "Distilled Water" and "good" or "text", waterKind)
				end
				if mName == "Scrubber" and waterKind == "Water" then
					card.tip("改接過濾水多除 10%（-3.57%/h），改接蒸餾水多除 90%（-6.29%/h）", "dim")
				elseif mName == "Scrubber" and waterKind == "Filtered Water" then
					card.tip("改接蒸餾水可將單台除汙提升至 -6.29%/h（+90%）", "dim")
				end
			end
			if live.scrub and live.scrub.count > 0 then
				card.row("全場洗滌器", string.format("%d 台（運作 %d）｜-%s%%/h",
					live.scrub.count, live.scrub.active, U.num(live.scrub.curRate)), "good", SCRUB)
			end
			if polPct then
				card.row("目前世界汙染", string.format("%.2f%%", polPct), polTone)
			end
			if dumpingResidue then
				card.tip("⚠️ 殘渣正排入液體傾倒場，會大幅增加汙染！請改接儲槽／裝瓶廠／地下廢棄物", "bad")
			end
		elseif machine and machine.pollutes then
			local scrubSummary = (live.scrub and live.scrub.curRate > 0)
				and ("｜全場除汙 -" .. U.num(live.scrub.curRate) .. "%/h") or ""
			local polStr = polPct and string.format("世界 %.1f%%", polPct) or "會產生汙染"
			card.row("汙染影響", "產汙機器｜" .. polStr .. scrubSummary, polTone)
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

		describeBalanceAndPollution(db, live, info, card)

		local power, needsPower = 0, false
		for _, run in ipairs(info.runs) do
			power = power + run.recipe.power * run.use
			needsPower = needsPower or run.recipe.power > 0
		end
		if needsPower and info.powerNet and not isWired(live, info) then
			card.verdict, card.tone = "沒接電線，機器不會運作", "bad"
		elseif needsPower and info.powerNet and not isPowered(live, info) then
			card.verdict, card.tone = "沒電：上游無電源或箭頭接反", "bad"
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
					if WATER_SCRUB_PER_UNIT[item] and supply > 0 then
						describeWaterCapacityRow(card, item, supply)
					end
					if item ~= "Water" and item ~= "Filtered Water" and item ~= "Distilled Water" and db.items[item] and db.items[item].liquid then
						local hasLiquidDump = info.model.name == "LiquidDump"
						for _, sm in pairs(net.sinks) do
							if sm.name == "LiquidDump" then
								hasLiquidDump = true
								break
							end
						end
						if hasLiquidDump then
							card.tip("⚠️ 液體傾倒場傾倒「" .. zh .. "」會大幅增加汙染！請改接儲槽／裝瓶廠／地下廢棄物", "bad")
						end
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
			if not isWired(live, info) then
				card.verdict, card.tone = "未接上電線", "bad"
			elseif pole and pole.poweredCount == 0 then
				card.verdict = (pole.inEdgeCount == 0 and pole.outEdgeCount > 0) and "未通電：無上游來電" or "未通電：上游斷電或箭頭接反"
				card.tone = "bad"
			elseif not isPowered(live, info) then
				card.verdict, card.tone = "未通電：上游無電源或箭頭接反", "bad"
			elseif pole then
				local kindLabel = pole.isBattery and "電池" or (pole.isConverter and "變壓" or "電桿")
				if pole.overloaded then
					card.verdict, card.tone = kindLabel .. "吞吐量超載（下游缺電）", "bad"
				elseif #pole.gridIndices >= 2 then
					local anyShort = false
					for _, gIdx in ipairs(pole.gridIndices) do
						local gNet = pole.gridNets[gIdx]
						local u = gNet.used[POWER] or 0
						local _, hi, _, op = powerSupply(gNet)
						if not next(op) and u > hi and not near(u, hi) then
							anyShort = true
						end
					end
					if anyShort then
						card.verdict, card.tone = "跨 " .. #pole.gridIndices .. " 個電網（含缺電網）", "bad"
					elseif pole.nearLimit then
						card.verdict, card.tone = "跨 " .. #pole.gridIndices .. " 個電網（滿載將超載）", "warn"
					else
						card.verdict, card.tone = "跨 " .. #pole.gridIndices .. " 個獨立電網", "good"
					end
				else
					local net = pole.gridNets[pole.gridIndices[1]] or info.powerNet
					local used = net.used[POWER] or 0
					local demand = net.demand[POWER] or used
					local low, high, _, open = powerSupply(net)
					if not next(open) and used > high and not near(used, high) then
						card.verdict, card.tone = "電網發電不足（缺電）", "bad"
					elseif pole.nearLimit then
						card.verdict, card.tone = kindLabel .. "滿載將超載", "warn"
					elseif pole.isBattery and pole.genOverloaded then
						card.verdict, card.tone = "匯入超電池上限（限 " .. U.powerCompact(pole.totalLimit) .. "）", "warn"
					elseif not next(open) and used > low and not near(used, low) then
						card.verdict, card.tone = "天氣差時可能缺電", "warn"
					elseif not next(open) and demand > high and not near(demand, high) then
						card.verdict, card.tone = "滿載時電網將缺電", "warn"
					elseif pole.unpoweredWiredCount > 0 then
						card.verdict, card.tone = "部分接點未通電", "warn"
					elseif pole.isAllDeadEnd then
						card.verdict, card.tone = "末端待機（無下游負載）", "good"
					elseif pole.totalActual <= 0.1 then
						card.verdict = pole.totalFull > 0.1 and ("待機中（滿載 " .. U.powerCompact(pole.totalFull) .. "）") or "待機正常（無負載）"
						card.tone = "good"
					else
						card.verdict, card.tone = "供電正常", "good"
					end
				end
			else
				local net = info.powerNet
				local used = net.used[POWER] or 0
				local demand = net.demand[POWER] or used
				local low, high, _, open = powerSupply(net)
				if not next(open) and used > high and not near(used, high) then
					card.verdict, card.tone = "電網發電不足（缺電）", "bad"
				elseif not next(open) and used > low and not near(used, low) then
					card.verdict, card.tone = "天氣差時可能缺電", "warn"
				elseif not next(open) and demand > high and not near(demand, high) then
					card.verdict, card.tone = "滿載時電網將缺電", "warn"
				else
					card.verdict, card.tone = "電網正常", "good"
				end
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

		-- 以「接點層級」建立管線無向鄰接表，避免兩條無關產線在交叉管（PipeIntersection 等）交會時被錯誤併成同一組
		local adj, keyModel, allKeys = {}, {}, {}
		local function addAdj(u, v)
			adj[u] = adj[u] or {}
			adj[v] = adj[v] or {}
			table.insert(adj[u], v)
			table.insert(adj[v], u)
		end

		local allIds = U.sortedKeys(live.snap.models)
		table.sort(allIds, idLess)

		for _, id in ipairs(allIds) do
			local model = live.snap.models[id]
			local pipes = {}
			for _, port in ipairs(model.ports) do
				if port.pipe then
					local k = portKey(id, port.name)
					keyModel[k] = id
					table.insert(allKeys, k)
					table.insert(pipes, port)
				end
			end
			if #pipes == 0 then
				-- 無管線接口的機器以自身 ID 作為孤立節點
				keyModel[id] = id
				table.insert(allKeys, id)
			elseif string.find(model.name, "ConveyorIntersection", 1, true) then
				addAdj(portKey(id, "MainInputPipe"), portKey(id, "OutputPipe1"))
				addAdj(portKey(id, "MainInputPipe2"), portKey(id, "OutputPipe2"))
			elseif not isIsolatedPipeCrossing(model, pipes) then
				for i = 2, #pipes do
					addAdj(portKey(id, pipes[1].name), portKey(id, pipes[i].name))
				end
			end
		end

		for _, link in ipairs(live.snap.links) do
			local aId, aPort, bId, bPort = link[1], link[2], link[3], link[4]
			local ma, mb = live.snap.models[aId], live.snap.models[bId]
			if ma and mb then
				local ka, kb = portKey(aId, aPort), portKey(bId, bPort)
				if keyModel[ka] and keyModel[kb] then
					addAdj(ka, kb)
				end
			end
		end

		local visited = {}
		local scope = {}
		local matchedGroupCount = 0

		for _, startKey in ipairs(allKeys) do
			if not visited[startKey] then
				local compSet, comp = {}, {}
				local queue = { startKey }
				visited[startKey] = true
				local head = 1
				while head <= #queue do
					local cur = queue[head]
					head = head + 1
					local mid = keyModel[cur]
					if mid and not compSet[mid] then
						compSet[mid] = true
						table.insert(comp, mid)
					end
					for _, nxt in ipairs(adj[cur] or {}) do
						if not visited[nxt] then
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
						elseif needsPower and info.powerNet and not isPowered(live, info) then
							counts.noPower = counts.noPower + 1
							flag("bad", 2, "未通電（上游無電源或箭頭接反）")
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

	Gametable.Const.IDLE_STATE = IDLE_STATE
	Gametable.Const.STATION_TIER = STATION_TIER
	Mainfunction.Live = Live
	Mainfunction.Research = Research
end

-- ═══════════════════════════════════════════════════════════════
--  7. 遊戲資料讀取模組（Mainfunction.Game）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupGame()
	local ReplicatedStorage = Gametable.Services.ReplicatedStorage
	local LocalizationService = Gametable.Services.LocalizationService
	local LocalPlayer = Gametable.LocalPlayer
	local U = Mainfunction.U
	local Tech = Mainfunction.Tech
	local Research = Mainfunction.Research
	local PRICE_FACTOR = Gametable.Const.PRICE_FACTOR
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
					local labels = type(shop.labels) == "table" and shop.labels or {}
					local machine = {
						name = model.Name,
						gameZh = translate((string.gsub(model.Name, "(%l)(%u)", "%1 %2"))),
						category = category.Name,
						price = tonumber(shop.price) or 0,
						tier = model:GetAttribute("Tier") or 0,
						model = model,
						disabled = model:GetAttribute("Disabled") == true,
						pollutes = labels.Pollution == true and model.Name ~= "Scrubber",
						scrubsPollution = labels.ScrubsPollution == true or model.Name == "Scrubber",
						green = labels.Green == true,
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

	local function colorToZh(col)
		if not col then
			return nil
		end
		local h, s, v = col:ToHSV()
		if s < 0.18 then
			if v < 0.25 then
				return "黑"
			elseif v > 0.8 then
				return "白"
			end
			return "灰"
		end
		if h < 0.04 or h >= 0.92 then
			return "紅"
		elseif h < 0.11 then
			return "橘"
		elseif h < 0.21 then
			return "黃"
		elseif h < 0.45 then
			return "綠"
		elseif h < 0.56 then
			return "青"
		elseif h < 0.74 then
			return "藍"
		elseif h < 0.85 then
			return "紫"
		end
		return "粉"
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
						isPole = object:GetAttribute("IsPole") == true,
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
							local colorName = (not isPipe and part:IsA("BasePart")) and colorToZh(part.Color) or nil
							table.insert(model.ports, {
								name = part.Name, pipe = isPipe,
								portType = tostring(part:GetAttribute("Type") or ""),
								colorName = colorName,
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

	Mainfunction.Game = Game
end

-- ═══════════════════════════════════════════════════════════════
--  8. 主介面、HUD、產線檢測與應用程式控制（Mainfunction.App & UI）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupPlannerUI()
	local ENV = Scripttable.Env
	local S = Gametable.Services
	local Players = S.Players
	local ReplicatedStorage = S.ReplicatedStorage
	local RunService = S.RunService
	local HttpService = S.HttpService
	local UserInputService = S.UserInputService
	local ContextActionService = S.ContextActionService
	local CoreGui = S.CoreGui
	local GuiService = S.GuiService
	local LocalPlayer = Gametable.LocalPlayer

	local CONFIG_FILE = Scripttable.Files.Config
	local FONT_FILE = Scripttable.Files.Font
	local FONT_FAMILY_FILE = Scripttable.Files.FontFamily
	local TOGGLE_KEY = Scripttable.Keys.Toggle
	local HUD_KEY = Scripttable.Keys.Hud
	local PIPEWIRE_KEY = Scripttable.Keys.PipeWire

	local POWER = Gametable.Const.POWER
	local SCRUB = Gametable.Const.SCRUB
	local MEASURED = Gametable.Const.MEASURED
	local IDLE_STATE = Gametable.Const.IDLE_STATE
	local STATION_TIER = Gametable.Const.STATION_TIER
	local HEAD_H = Scripttable.LayoutConst.HEAD_H
	local ROW_H = Scripttable.LayoutConst.ROW_H

	local U = Mainfunction.U
	local Core = Mainfunction.Core
	local Tech = Mainfunction.Tech
	local Live = Mainfunction.Live
	local Research = Mainfunction.Research
	local Game = Mainfunction.Game
	local App = {
		settings = {
			steamTemp = 200, preferUnlocked = true, powerLines = false, perMinute = false, integerMode = true, filter = "placed",
			hud = true, hudMode = "always", hudHoldKey = "LeftAlt", toggleKey = "F6", hudKey = "F7", pipeWireKey = "F8",
			hudScale = 1.4, hudSpot = "mouse", measured = {},
			wireHint = true, antiAfk = true, pipeSort = true,
			hidePollutionUi = true, pollutionHud = true, stopWind = true,
			winW = 0, winH = 0, -- 0 代表依螢幕自動決定主視窗大小
			pipeWireTier = 1, pipeWireShared = true,
			smartSearch = true, gameLocalization = true,
			bpPreviewMode = "base", bpGridSize = 2, bpDelay = 0.1,
			bpRestoreConnections = true, bpRestorePipes = true,
			bpDisableAutoConnect = true, bpHotkeys = true,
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
		-- 舊版汙染介面與頂部資訊共用一個開關，沿用當時的選擇
		if saved.pollutionHud == nil then
			saved.pollutionHud = saved.hidePollutionUi
		end
		for key, default in pairs(App.settings) do
			if type(saved[key]) == type(default) then
				App.settings[key] = saved[key]
			end
		end
		-- 藍圖預覽統一強制採用薄底板，避免舊設定檔殘留 "full" 導致風力發電機等動態物件外框混亂
		App.settings.bpPreviewMode = "base"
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
		local winOpen = UI.window and UI.window.Visible
		if winOpen and UI.toastLabel then
			UI.toastLabel.Text = text
			UI.toastLabel.Visible = true
			if UI.globalToast then
				UI.globalToast.Visible = false
			end
		elseif UI.globalToast then
			UI.globalToast.Text = text
			UI.globalToast.Visible = true
			if UI.toastLabel then
				UI.toastLabel.Visible = false
			end
		elseif UI.toastLabel then
			UI.toastLabel.Text = text
			UI.toastLabel.Visible = true
		end
		task.delay(4, function()
			if App.alive and UI.toastId == id then
				if UI.toastLabel then
					UI.toastLabel.Visible = false
				end
				if UI.globalToast then
					UI.globalToast.Visible = false
				end
			end
		end)
	end

	-- ── 彈出選單 ──

	function UI.closeMenu()
		if UI.menuShade then
			UI.menuShade:Destroy()
			UI.menuShade = nil
		end
		if UI.closeToolModal then
			UI.closeToolModal()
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

	-- 分析某產物所有可選配方的效率指標（省料產出倍率 & 單機最高產速），供選單與流程圖標示高效替代路線
	function Core.recipeStats(db, item)
		local sources = db.sources[item]
		if not sources or #sources <= 1 then
			return nil
		end
		local maxRate = 0
		local maxYieldByIn, minYieldByIn = {}, {}
		local infoById = {}

		for _, recipe in ipairs(sources) do
			local outRate = recipe.out[item] or 0
			if not recipe.ratioOnly and outRate > maxRate then
				maxRate = outRate
			end
			local mainIn, yield = nil, nil
			if #recipe.inputs >= 1 and recipe.inputs[1][2] > 0 then
				mainIn = recipe.inputs[1][1]
				yield = outRate / recipe.inputs[1][2]
				maxYieldByIn[mainIn] = math.max(maxYieldByIn[mainIn] or 0, yield)
				minYieldByIn[mainIn] = math.min(minYieldByIn[mainIn] or math.huge, yield)
			end
			infoById[recipe.id] = {
				recipe = recipe,
				outRate = outRate,
				mainIn = mainIn,
				yield = yield,
			}
		end

		for _, st in pairs(infoById) do
			local tags = {}
			if st.mainIn and st.yield then
				local minY = minYieldByIn[st.mainIn] or st.yield
				local maxY = maxYieldByIn[st.mainIn] or st.yield
				if maxY > minY * 1.05 and st.yield >= maxY * 0.99 then
					st.bestYield = true
					st.yieldGain = st.yield / math.max(1e-9, minY)
					table.insert(tags, string.format("💎省料%.1f×", st.yieldGain))
				end
			end
			if maxRate > 0 and not st.recipe.ratioOnly and st.outRate >= maxRate * 0.99 then
				local hasSlower = false
				for _, other in pairs(infoById) do
					if other ~= st and not other.recipe.ratioOnly and other.outRate > 0 and st.outRate > other.outRate * 1.25 then
						hasSlower = true
						break
					end
				end
				if hasSlower then
					st.fastest = true
					table.insert(tags, "⚡最快")
				end
			end
			st.tagText = #tags > 0 and (" [" .. table.concat(tags, " ") .. "]") or ""
		end

		return {
			maxRate = maxRate,
			maxYieldByIn = maxYieldByIn,
			byId = infoById,
		}
	end

	-- 檢查目前選用的配方是否有「更省原料」或「更高速（≥1.5×）」的替代配方
	function Core.betterAlternativeHint(db, item, currentRecipe)
		local stats = Core.recipeStats(db, item)
		if not stats or not currentRecipe then
			return nil, false
		end
		local cur = stats.byId[currentRecipe.id]
		if not cur then
			return nil, false
		end
		local hasBetterYield, hasUnlockedYield = false, false
		local hasFaster, hasUnlockedFaster = false, false
		for _, st in pairs(stats.byId) do
			if st.recipe ~= currentRecipe then
				if cur.mainIn and st.mainIn == cur.mainIn and cur.yield and st.yield and st.yield > cur.yield * 1.05 then
					hasBetterYield = true
					if not st.recipe.machine.locked then
						hasUnlockedYield = true
					end
				elseif not cur.recipe.ratioOnly and not st.recipe.ratioOnly and cur.outRate > 0 and st.outRate > cur.outRate * 1.5 then
					hasFaster = true
					if not st.recipe.machine.locked then
						hasUnlockedFaster = true
					end
				end
			end
		end
		if hasBetterYield then
			return "★有省料配方", hasUnlockedYield
		elseif hasFaster then
			return "★有更快配方", hasUnlockedFaster
		end
		return nil, false
	end

	-- 把流程指定的上游寫進目前產線；熱源決定蒸氣溫度，溫度改變時配方要重新計算
	function UI.applyRoute(route)
		local plan = App.plan
		plan.prod[POWER] = route.recipe.id
		for name, id in pairs(route.prod) do
			plan.prod[name] = id
		end
		for name, id in pairs(route.cons) do
			plan.cons[name] = id
		end
		if route.temp and App.settings.steamTemp ~= route.temp then
			App.settings.steamTemp = route.temp
			App.recompute(true)
			UI.toast("蒸氣溫度已改為 " .. route.temp .. "°C（可在「設定」調整）")
		end
	end

	function UI.supplyMenu(item)
		local db, plan = App.db, App.plan
		local current = Core.producerOf(db, plan, item)
		local stats = Core.recipeStats(db, item)
		local options = {}
		for _, recipe in ipairs(db.sources[item] or {}) do
			local rate = Core.rateText(item, recipe.out[item], App.settings.perMinute)
			local tag = stats and stats.byId[recipe.id] and stats.byId[recipe.id].tagText or ""
			local variant = (item == SCRUB and recipe.inputs[1]) and ("（" .. db.items[recipe.inputs[1][1]].zh .. "）") or ""
			table.insert(options, {
				text = recipe.machine.zh .. variant .. lockText(recipe) .. "　每台 " .. rate .. tag,
				sub = Core.recipeText(db, recipe) .. "　$" .. U.num(recipe.machine.price),
				picked = current == recipe or (item == SCRUB and plan.base.kind == "machine" and plan.base.recipe == recipe.id),
				run = function()
					local base = plan.base
					local baseRec = base and base.kind == "machine" and db.byId[base.recipe]
					if item == SCRUB and baseRec and (baseRec.scrub or 0) > 0 then
						local totalScrub = baseRec.scrub * base.count
						local newCount = (recipe.scrub and recipe.scrub > 0) and (totalScrub / recipe.scrub) or base.count
						plan.base = { kind = "machine", recipe = recipe.id, count = newCount }
						App.recompute()
						UI.renderList()
					else
						plan.prod[item] = recipe.id
						App.recompute()
					end
				end,
			})
		end
		if item == POWER then
			for _, route in ipairs(Core.powerRoutes(db)) do
				if route.preset then
					table.insert(options, {
						text = "🔗 " .. route.zh .. (route.locked and "（未解鎖）" or ""),
						sub = "整套流程：自動指定上游，蒸氣溫度設為 " .. route.temp .. "°C",
						picked = false,
						run = function()
							UI.applyRoute(route)
							App.recompute()
						end,
					})
				end
			end
		end
		table.insert(options, {
			text = "外部供應／不計算上游", sub = "只列出需要的數量，由你自行準備",
			picked = current == nil,
			run = function()
				plan.prod[item] = "ext"
				App.recompute()
			end,
		})
		UI.openMenu("「" .. db.items[item].zh .. "」由誰供應", "依建置成本由低到高排列；💎=同原料更省料、⚡=單機最快，未解鎖機器排在後面。", options)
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

	local function primaryOutput(recipe)
		if (recipe.scrub or 0) > 0 then
			return SCRUB
		end
		if recipe.power < 0 and #recipe.outputs == 0 then
			return POWER
		end
		return recipe.outputs[1] and recipe.outputs[1][1] or nil
	end

	-- 整條產線與基準量成正比，所以調整任何一台的台數只要等比縮放基準；同時列出同產物的更高效／替代配方方便一鍵切換
	function UI.scaleMenu(entry)
		local db, plan = App.db, App.plan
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

		-- 列出此機器主產物的其他替代／更高效配方，點節點標題就能直接切換（如壓板機 ↔ 鋸木廠、空氣洗滌器各水種切換）
		local mainOut = primaryOutput(entry.recipe)
		if mainOut and db.sources[mainOut] and #db.sources[mainOut] > 1 then
			local stats = Core.recipeStats(db, mainOut)
			local targetOutRate = (entry.recipe.out[mainOut] or 0) * entry.count
			for _, alt in ipairs(db.sources[mainOut]) do
				if alt ~= entry.recipe then
					local rate = Core.rateText(mainOut, alt.out[mainOut], App.settings.perMinute)
					local tag = stats and stats.byId[alt.id] and stats.byId[alt.id].tagText or ""
					local variant = (mainOut == SCRUB and alt.inputs[1]) and ("（" .. db.items[alt.inputs[1][1]].zh .. "）") or ""
					local verb = mainOut == SCRUB and "" or "生產"
					table.insert(options, {
						text = "⇄ 改用「" .. alt.machine.zh .. variant .. "」" .. verb .. db.items[mainOut].zh .. lockText(alt) .. tag,
						sub = Core.recipeText(db, alt) .. "（每台 " .. rate .. "｜$" .. U.num(alt.machine.price) .. "）",
						picked = false,
						run = function()
							if entry.isBase and plan.base.kind == "machine" then
								local altOut = alt.out[mainOut] or 0
								local newCount = (altOut > 0 and targetOutRate > 0) and U.ceilCount(targetOutRate / altOut) or 1
								plan.base = { kind = "machine", recipe = alt.id, count = newCount }
								App.recompute()
								UI.renderList()
							else
								plan.prod[mainOut] = alt.id
								App.recompute()
							end
						end,
					})
				end
			end
		end

		local notes = #entry.recipe.notes > 0 and table.concat(entry.recipe.notes, "；") or Core.recipeText(db, entry.recipe)
		UI.openMenu(entry.recipe.machine.zh .. " ×" .. tostring(entry.whole), notes, options)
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

	local function nodeSubtitleInfo(db, node)
		local subtitle = Core.nodeSubtitle(db, node, App.settings.perMinute)
		local color = THEME.text
		if node.kind == "machine" then
			if #node.entry.recipe.notes > 0 then
				subtitle = "※ " .. subtitle
			end
			if node.entry.recipe.machine.locked then
				subtitle = subtitle .. "　未解鎖"
				color = THEME.warn
			else
				local mainOut = primaryOutput(node.entry.recipe)
				if mainOut then
					local hint, unlockedAlt = Core.betterAlternativeHint(db, mainOut, node.entry.recipe)
					if hint then
						subtitle = subtitle .. "　" .. hint
						if unlockedAlt then
							color = THEME.warn
						end
					end
				end
			end
		end
		return subtitle, color
	end

	local function portTextOf(db, node, item, actualRate, fullRate, isInput)
		local hasAlts = (item == SCRUB or isInput and node.kind ~= "sink" or node.kind == "ext")
			and item ~= POWER and db.sources[item] and #db.sources[item] > 1
		local rateStr = Core.portRateText(item, actualRate, fullRate, App.settings.perMinute, App.settings.integerMode)
		return db.items[item].zh .. " " .. rateStr .. (hasAlts and " ⇄" or "")
	end

	local function drawPort(parent, node, entry, row, isInput)
		local db = App.db
		local item, rate, fullRate = entry[1], entry[2], entry[3]
		local half = math.floor(node.w / 2)
		local single = #node.inputs == 0 or #node.outputs == 0
		local w = single and node.w - 8 or half - 4
		local x = isInput and 4 or node.w - 4 - w
		local text = portTextOf(db, node, item, rate, fullRate, isInput)
		local port = button(parent, "", x, HEAD_H + (row - 1) * ROW_H + 1, w, ROW_H - 2, function()
			if item == SCRUB then
				UI.supplyMenu(SCRUB)
			elseif isInput and node.kind ~= "sink" or node.kind == "ext" then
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
		return label(port, text, isInput and pad or 4, 0, w - pad - 4, ROW_H - 2, {
			TextSize = 12, TextColor3 = rgb(Core.itemColor(db, item)),
			TextXAlignment = isInput and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right,
		})
	end

	local function parsePositiveInt(text)
		local digits = string.match(tostring(text or ""), "^%s*(%d+)%s*$")
		local n = digits and tonumber(digits) or nil
		return (n and n >= 1) and math.floor(n) or nil
	end

	local function parsePositiveNum(text)
		local clean = string.gsub(tostring(text or ""), "%s", "")
		if clean == "" then
			return nil
		end
		local direct = tonumber(clean)
		if direct then
			return direct > 0 and direct or nil
		end
		local parsed = U.parsePower(clean .. "MF")
		return (parsed and parsed > 0) and parsed or nil
	end

	local function nodeCountText(entry)
		return App.settings.integerMode and tostring(entry.whole) or U.num(entry.count)
	end

	-- 原地刷新所有節點的台數、副標與端口速率，避免輸入過程中重建畫面導致失焦或鏡頭跳動
	function UI.updateChartValues(skipBox)
		local layout, db = App.layout, App.db
		local recs = UI.chartNodes
		if not layout or not recs or #recs ~= #layout.nodes then
			return false
		end
		for index, node in ipairs(layout.nodes) do
			local rec = recs[index]
			if not rec or rec.kind ~= node.kind or (node.kind == "machine" and rec.recipeId ~= node.entry.recipe.id) then
				return false
			end
		end
		UI.syncingNodeBox = true
		for index, node in ipairs(layout.nodes) do
			local rec = recs[index]
			if node.kind == "machine" then
				rec.entry = node.entry
				if rec.countBox and rec.countBox ~= skipBox then
					rec.countBox.Text = nodeCountText(node.entry)
				end
			else
				if rec.titleLabel then
					rec.titleLabel.Text = Core.nodeTitle(db, node)
				end
			end
			local subtitle, color = nodeSubtitleInfo(db, node)
			rec.subtitleLabel.Text = subtitle
			rec.subtitleLabel.TextColor3 = color
			for row, entry in ipairs(node.inputs) do
				if rec.inLabels[row] then
					rec.inLabels[row].Text = portTextOf(db, node, entry[1], entry[2], entry[3], true)
				end
			end
			for row, entry in ipairs(node.outputs) do
				if rec.outLabels[row] then
					rec.outLabels[row].Text = portTextOf(db, node, entry[1], entry[2], entry[3], false)
				end
			end
		end
		UI.syncingNodeBox = false
		return true
	end

	local function drawNode(parent, node)
		local db = App.db
		local frame = box(parent, node.x, node.y, node.w, node.h, THEME.node, { ZIndex = 3 })
		round(frame, 7)
		local rec = {
			kind = node.kind,
			recipeId = node.kind == "machine" and node.entry.recipe.id or nil,
			entry = node.entry,
			inLabels = {},
			outLabels = {},
		}
		local header = button(frame, "", 0, 0, node.w, HEAD_H - 4, function()
			if node.kind == "machine" then
				UI.scaleMenu(rec.entry)
			elseif node.kind == "sink" then
				UI.consumerMenu(node.item)
			else
				UI.supplyMenu(node.item)
			end
		end, { BackgroundColor3 = rgb(Core.nodeColor(node)) })

		if node.kind == "machine" then
			rec.titleLabel = label(header, node.entry.recipe.machine.zh, 8, 3, node.w - 90, 20, {
				TextSize = 14, FontFace = FONT.bold,
			})
			label(header, "×", node.w - 82, 3, 18, 20, {
				TextSize = 13, FontFace = FONT.bold, TextXAlignment = Enum.TextXAlignment.Right,
				TextTruncate = Enum.TextTruncate.None,
			})
			local countBox = new("TextBox", {
				Text = nodeCountText(node.entry),
				PlaceholderText = "台數",
				Position = UDim2.new(0, node.w - 62, 0, 2),
				Size = UDim2.new(0, 56, 0, 20),
				BackgroundColor3 = THEME.canvas,
				BackgroundTransparency = 0.16,
				TextColor3 = THEME.text,
				PlaceholderColor3 = THEME.dim,
				TextSize = 13,
				FontFace = FONT.bold,
				TextXAlignment = Enum.TextXAlignment.Center,
				ClearTextOnFocus = false,
				Active = true,
				ZIndex = 6,
			}, frame)
			round(countBox, 4)
			local boxStroke = new("UIStroke", {
				Color = Color3.fromRGB(130, 146, 174),
				Thickness = 1,
				Transparency = 0.45,
			}, countBox)
			rec.countBox = countBox

			local edited = false
			countBox.Focused:Connect(function()
				edited = false
				boxStroke.Color = THEME.accent
				boxStroke.Thickness = 1.6
				boxStroke.Transparency = 0
				countBox.BackgroundTransparency = 0.02
			end)
			countBox:GetPropertyChangedSignal("Text"):Connect(function()
				if UI.syncingNodeBox then
					return
				end
				if App.settings.integerMode then
					local cleaned = string.gsub(countBox.Text or "", "%D", "")
					if cleaned ~= countBox.Text then
						UI.syncingNodeBox = true
						countBox.Text = cleaned
						UI.syncingNodeBox = false
					end
					edited = true
					local value = parsePositiveInt(cleaned)
					if value then
						App.scaleNodeTo(rec.recipeId, value, countBox, false)
					end
				else
					edited = true
					local value = parsePositiveNum(countBox.Text)
					if value then
						App.scaleNodeTo(rec.recipeId, value, countBox, false)
					end
				end
			end)
			countBox.FocusLost:Connect(function(enterPressed)
				boxStroke.Color = Color3.fromRGB(130, 146, 174)
				boxStroke.Thickness = 1
				boxStroke.Transparency = 0.45
				countBox.BackgroundTransparency = 0.16
				if not edited and not enterPressed then
					return
				end
				local value = App.settings.integerMode and parsePositiveInt(countBox.Text) or parsePositiveNum(countBox.Text)
				if value then
					App.scaleNodeTo(rec.recipeId, value, countBox, true)
				else
					UI.syncingNodeBox = true
					countBox.Text = nodeCountText(rec.entry)
					UI.syncingNodeBox = false
				end
			end)
		else
			rec.titleLabel = label(header, Core.nodeTitle(db, node), 8, 3, node.w - 16, 20, {
				TextSize = 14, FontFace = FONT.bold,
			})
		end

		local subtitle, color = nodeSubtitleInfo(db, node)
		rec.subtitleLabel = label(header, subtitle, 8, 22, node.w - 16, 16, { TextSize = 12, TextColor3 = color })
		for row, entry in ipairs(node.inputs) do
			rec.inLabels[row] = drawPort(frame, node, entry, row, true)
		end
		for row, entry in ipairs(node.outputs) do
			rec.outLabels[row] = drawPort(frame, node, entry, row, false)
		end
		frame.MouseEnter:Connect(function()
			highlight(node.index)
		end)
		frame.MouseLeave:Connect(function()
			highlight(nil)
		end)
		return rec
	end

	function UI.renderChart()
		if UI.graph then
			UI.graph:Destroy()
		end
		local layout, db = App.layout, App.db
		UI.graph = box(UI.world, 0, 0, layout.w, layout.h)
		UI.lines = {}
		UI.chartNodes = {}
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
		for index, node in ipairs(layout.nodes) do
			UI.chartNodes[index] = drawNode(UI.graph, node)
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

		local intMode = result.integerMode == true
		local y = header(4, columns, intMode and "機器清單（整數實蓋模式：電力依實際整數台滿載計）" or "機器清單（理論配平模式）")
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
			local power = node.recipe.power * (intMode and node.whole or node.count)
			y = tableRow(page, y, columns, {
				{ machine.zh, machine.locked and THEME.warn or THEME.text },
				Core.recipeText(db, node.recipe),
				U.num(node.count), { node.whole, intMode and THEME.warn or THEME.text },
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
			elseif item == SCRUB then
				balance = { "除汙 -" .. Core.rateText(item, flow.made, false), THEME.good }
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
				UI.startKeyCapture(field)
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
		keyBindRow("開關管線／電線自動化快捷鍵", "按下可直接開啟／隱藏管線與電線自動化簡易操作面板（預設 F8）", "pipeWireKey")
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
		toggle("整數實蓋計算", "開啟時以整數台計算滿載電力、端口顯示「實際/滿載」；關閉時切回小數理論配平", "integerMode", false)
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
		label(page, "這些機器的產量只在伺服器計算，客戶端讀不到。用遊戲的功率計量到後填進來（可寫 7k、1.2M），填 0 取消；沒填的發電設備會以 Wiki 數值估算，只供手動選用。",
			12, y + 24, 640, 32, { TextSize = 12, TextColor3 = THEME.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
		y = y + 62
		for _, spec in ipairs(MEASURED) do
			local machine = App.db.machines[spec.machine]
			if machine and not machine.disabled and not spec.scrub then
				local estimate = Core.estimatePower(spec, settings)
				row(machine.zh, spec.item and "每棵樹每秒產出的「" .. App.db.items[spec.item].zh .. "」" or "每台平均發電量（MF/s）"
					.. (estimate and "；未填時規劃以 Wiki 估算 " .. U.power(estimate) or ""))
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

	local RESULT_LIMIT = 200

	local ALWAYS_SHOW_UNLOCKED_ITEMS = {
		[SCRUB] = true, ["Water"] = true, ["Filtered Water"] = true, ["Distilled Water"] = true,
	}
	local ALWAYS_SHOW_UNLOCKED_MACHINES = {
		Scrubber = true, TreeScrubber = true, FiltrationPlant = true,
		WaterTreatmentPlant = true, Polisher = true,
	}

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
			local allowed = passesFilter(machine)
				or (App.settings.filter == "unlocked" and (ALWAYS_SHOW_UNLOCKED_MACHINES[machine.name] or (machine.name == "AtmosphericDistillationPlant" and recipe.out["Distilled Water"])))
			local score
			if not allowed then
				score = nil
			elseif query == "" then
				score = (App.owned[machine.name] and 0 or 1000) + (machine.locked and 500 or 0) + machine.price * 1e-9
			else
				for _, name in ipairs({ machine.zh, machine.gameZh, machine.name }) do
					local value = U.match(query, name)
					score = value and math.min(score or math.huge, value) or score
				end
				if (recipe.scrub or 0) > 0 then
					for _, kw in ipairs({ "除汙染", "汙染", "淨化", "Pollution", "Scrubber" }) do
						local value = U.match(query, kw)
						score = value and math.min(score or math.huge, value + 50) or score
					end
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

	local function routePicked(route)
		local plan = App.plan
		if plan.base.kind ~= "machine" or plan.base.recipe ~= route.recipe.id then
			return false
		end
		if route.temp and App.settings.steamTemp ~= route.temp then
			return false
		end
		for name, id in pairs(route.prod) do
			if plan.prod[name] ~= id then
				return false
			end
		end
		for name, id in pairs(route.cons) do
			if plan.cons[name] ~= id then
				return false
			end
		end
		return true
	end

	-- 選了電力才展開，避免幾十條發電流程把其他物品擠下去
	local function addPowerRoutes(out, score)
		for index, route in ipairs(Core.powerRoutes(App.db)) do
			local recipe = route.recipe
			table.insert(out, {
				score = score, id = string.format("%s/%02d", POWER, index),
				title = "　└ " .. route.zh .. (route.locked and "（未解鎖）" or ""),
				sub = "　　 " .. U.power(-recipe.power * route.count) .. "　" .. Core.recipeText(App.db, recipe),
				picked = routePicked(route),
				run = function()
					UI.applyRoute(route)
					App.setBase({ kind = "machine", recipe = recipe.id, count = route.count })
					if next(route.cons) then
						-- setBase 會清掉下游選擇
						for name, id in pairs(route.cons) do
							App.plan.cons[name] = id
						end
						App.recompute()
						UI.renderList()
						UI.fit()
					end
				end,
			})
		end
	end

	local function itemCandidates()
		local db, query, out = App.db, App.query, {}
		local baseRecipe = App.plan.base.kind == "machine" and db.byId[App.plan.base.recipe]
		local powerOpen = App.plan.base.item == POWER or (baseRecipe and baseRecipe.power < 0)
		for name, item in pairs(db.items) do
			local hasUnlocked = db.sources[name] and madeByFiltered(name)
			local forceWaterPol = db.sources[name] and App.settings.filter == "unlocked" and ALWAYS_SHOW_UNLOCKED_ITEMS[name]
			if hasUnlocked or forceWaterPol then
				local score = 0
				if query ~= "" then
					score = U.match(query, item.zh) or U.match(query, name)
					if name == SCRUB then
						for _, kw in ipairs({ "汙染", "除汙染", "淨化", "洗滌", "空氣洗滌器", "水", "Pollution", "Scrubber" }) do
							local v = U.match(query, kw)
							if v then
								score = math.min(score or math.huge, v)
							end
						end
					end
				end
				if score then
					local source = db.byId[db.best[name] or ""]
					local srcCount = name == POWER and #Core.powerRoutes(db) or #(db.sources[name] or {})
					if name == POWER and powerOpen then
						addPowerRoutes(out, score)
					end
					local multiNote = srcCount > 1 and ("（" .. srcCount .. "種路線）") or ""
					local lockTag = (not hasUnlocked and forceWaterPol) and "（未解鎖）" or ""
					local enName = name == POWER and "Power" or (name == SCRUB and "Pollution Removal" or name)
					table.insert(out, {
						score = score, id = name, title = item.zh .. lockTag,
						sub = enName .. (source and ("　預設：" .. source.machine.zh .. multiNote) or ""),
						picked = App.plan.base.item == name,
						run = function()
							local defaultRate = name == POWER and 10000 or (name == SCRUB and 10 or 1)
							App.setBase({ kind = "item", item = name, rate = defaultRate })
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
			if shown == 0 and App.settings.filter ~= "all" then
				button(UI.list, "點此切換「全部」查看未解鎖項目", 4, height, w - 8, 28, function()
					App.settings.filter = "all"
					App.save()
					UI.renderList()
				end, { BackgroundColor3 = THEME.accent, TextSize = 12, FontFace = FONT.bold })
				height = height + 34
			end
		end
		UI.list.CanvasSize = UDim2.new(0, 0, 0, height)
	end

	function UI.renderAmount()
		local base = App.plan.base
		if base.kind == "machine" then
			UI.amountLabel.Text = "台數"
			UI.amountBox.Text = App.settings.integerMode and tostring(U.ceilCount(base.count)) or U.num(base.count)
		elseif base.item == POWER then
			UI.amountLabel.Text = "MF/s"
			UI.amountBox.Text = U.num(base.rate)
		elseif base.item == SCRUB then
			UI.amountLabel.Text = "%/h"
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
		local intMode = result.integerMode == true
		local parts = {
			total .. " 台機器", "造價 $" .. U.num(result.cost),
			(intMode and "滿載耗電 " or "耗電 ") .. U.power(result.powerUse),
			(intMode and "滿載發電 " or "發電 ") .. U.power(result.powerGen),
		}
		if (result.scrubTotal or 0) > 0 then
			if intMode and (result.scrubFull or 0) > result.scrubTotal * 1.005 then
				table.insert(parts, "除汙 -" .. U.num(result.scrubTotal) .. "/" .. U.num(result.scrubFull) .. "%/h")
			else
				table.insert(parts, "除汙 -" .. U.num(result.scrubTotal) .. "%/h")
			end
		end
		local income = Core.income(db, result)
		if income > 0 then
			table.insert(parts, "產物出售 $" .. U.num(income * 60) .. "/分")
		end
		for _, item in ipairs({ "Coal", "Water", "Filtered Water", "Distilled Water", "Steam", "Crude Oil" }) do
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
			or "點節點右上「×數量」可即時輸入台數自動配平；點標題換配方；點左側原料換來源；點右側產物往下做"
		UI.noticeLabel.TextColor3 = #notes > 0 and THEME.warn or THEME.dim
	end

	function UI.showView(view)
		App.view = view
		if UI.closeToolModal then
			UI.closeToolModal()
		end
		UI.canvas.Visible = view == "chart"
		UI.tablePage.Visible = view == "table"
		UI.techPage.Visible = view == "tech"
		UI.settingsPage.Visible = view == "settings"
		if UI.toolsPage then
			UI.toolsPage.Visible = view == "tools"
		end
		for name, object in pairs(UI.viewButtons) do
			object.BackgroundColor3 = name == view and THEME.accent or THEME.button
		end
		if view == "table" then
			UI.renderTable()
		elseif view == "tech" then
			UI.renderTech()
		elseif view == "settings" then
			UI.renderSettings()
		elseif view == "tools" and UI.renderTools then
			UI.renderTools()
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

	local HUD_W = 396
	local HUD_MAX_W = 470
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
		local baseW = math.max(HUD_W, UI.hud.Size.X.Offset)
		local scale = math.min(App.settings.hudScale, (viewport.Y - 16) / math.max(1, UI.hud.Size.Y.Offset), (viewport.X - 16) / baseW)
		UI.hudScale.Scale = scale
		local w, h = baseW * scale, UI.hud.Size.Y.Offset * scale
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

		-- 依本張卡片最寬的一列動態撐寬（396～470 px），避免右側數值被截斷成「…」
		local cardW = HUD_W
		for _, line in ipairs(card.lines) do
			if line.kind == "row" then
				local lw = math.ceil(U.textWidth(line.left) * 12) + 8
				local rw = math.ceil(U.textWidth(line.right or "") * 12) + 8
				local need = 18 + lw + 10 + rw + 12
				if need > cardW then
					cardW = need
				end
			end
		end
		cardW = math.min(HUD_MAX_W, cardW)

		local body, inner = UI.hudBody, cardW - 24
		local statusW = math.max(96, math.min(130, math.ceil(U.textWidth(card.status or "") * 12) + 8))
		label(body, card.title, 12, 8, inner - statusW - 4, 20, { TextSize = 16, FontFace = FONT.bold })
		label(body, card.status or "", cardW - 12 - statusW, 8, statusW, 20, {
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
				local leftW = math.max(54, math.min(165, math.ceil(U.textWidth(line.left) * 12) + 8))
				local rightX = 18 + leftW + 6
				local rightW = math.max(80, cardW - 12 - rightX)
				label(body, line.left, 18, y, leftW, 17, { TextSize = 12, TextColor3 = name })
				label(body, line.right, rightX, y, rightW, 17, {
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
		UI.hud.Size = UDim2.new(0, cardW, 0, y + 8)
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

	-- 工具列按鈕與工具頁在更窄時會互相重疊
	local MIN_W, MIN_H = 820, 400

	local function setWindowSize(w, h)
		UI.w, UI.h = w, h
		UI.contentW, UI.contentH = w - UI.leftW - 24, h - 36 - 92 - 8
	end

	-- 主視窗內的元件以固定座標建立，這裡改成相對右側／底部，拉伸時才會跟著移動與伸縮
	local function anchorWindowParts(window, bar, left, rx)
		local w, h = UI.w, UI.h
		local function toRight(object)
			local position = object.Position
			object.Position = UDim2.new(1, position.X.Offset - w, 0, position.Y.Offset)
		end
		local function stretch(object, vertical)
			local size = object.Size
			object.Size = UDim2.new(1, size.X.Offset - w, vertical and 1 or 0, size.Y.Offset - (vertical and h or 0))
		end

		for _, child in ipairs(bar:GetChildren()) do
			if child:IsA("TextButton") then
				toRight(child)
			end
		end
		for _, child in ipairs(window:GetChildren()) do
			if child:IsA("TextButton") and child.Position.X.Offset >= rx + UI.contentW - 292 then
				toRight(child)
			end
		end
		stretch(bar)
		stretch(UI.summaryLabel)
		stretch(UI.noticeLabel)
		stretch(UI.toastLabel)
		UI.toastLabel.Position = UDim2.new(0, rx + 20, 1, -48)
		for _, page in ipairs({ UI.canvas, UI.tablePage, UI.techPage, UI.settingsPage, UI.toolsPage }) do
			stretch(page, true)
		end
		left.Size = UDim2.new(0, UI.leftW, 1, -52)
		UI.list.Size = UDim2.new(0, UI.leftW - 14, 1, -146)
	end

	function UI.resize(w, h)
		local viewport, origin = workspace.CurrentCamera.ViewportSize, UI.window.Position
		w = math.floor(math.max(MIN_W, math.min(w, viewport.X - origin.X.Offset)))
		h = math.floor(math.max(MIN_H, math.min(h, viewport.Y - origin.Y.Offset)))
		setWindowSize(w, h)
		UI.window.Size = UDim2.new(0, w, 0, h)
	end

	-- 明細表等頁面依寬度排版，放開滑鼠才重畫，避免拖曳途中反覆重建
	function UI.finishResize()
		App.settings.winW, App.settings.winH = UI.w, UI.h
		App.save()
		UI.showView(App.view)
	end

	function UI.build()
		local viewport = workspace.CurrentCamera.ViewportSize
		UI.leftW = 270
		local savedW, savedH = App.settings.winW, App.settings.winH
		setWindowSize(
			math.floor(math.max(MIN_W, savedW > 0 and math.min(savedW, viewport.X) or math.min(1560, viewport.X - 60))),
			math.floor(savedH > 0 and math.max(MIN_H, math.min(savedH, viewport.Y)) or math.max(480, math.min(860, viewport.Y - 110)))
		)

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
		label(bar, "Industrialist 整合全功能", 14, 0, 240, 36, { TextSize = 15, FontFace = FONT.bold })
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
			chart = button(window, "流程圖", rx, 44, 50, 28, function()
				UI.showView("chart")
			end, { TextSize = 12 }),
			table = button(window, "明細表", rx + 53, 44, 50, 28, function()
				UI.showView("table")
			end, { TextSize = 12 }),
			tech = button(window, "科技", rx + 106, 44, 38, 28, function()
				UI.showView("tech")
			end, { TextSize = 12 }),
			settings = button(window, "設定", rx + 147, 44, 38, 28, function()
				UI.showView("settings")
			end, { TextSize = 12 }),
			tools = button(window, "工具", rx + 188, 44, 38, 28, function()
				UI.showView("tools")
			end, { TextSize = 12 }),
		}
		UI.resetBaseButton = button(window, "還原自訂", rx + UI.contentW - 292, 44, 68, 28, function()
			App.resetCurrentRecipe()
		end, { TextSize = 12 })
		UI.intModeButton = button(window, "", rx + UI.contentW - 220, 44, 68, 28, function()
			App.settings.integerMode = not App.settings.integerMode
			App.recompute()
			if App.view == "settings" then
				UI.renderSettings()
			end
			UI.toast(App.settings.integerMode and "已切換：整數實蓋（電力滿載＋實際/滿載流量）" or "已切換：理論配平（連續小數精確比例）")
		end, { FontFace = FONT.bold, TextSize = 12 })
		button(window, "零浪費倍率", rx + UI.contentW - 148, 44, 78, 28, UI.zeroWasteMenu, { TextSize = 12 })
		button(window, "適合畫面", rx + UI.contentW - 66, 44, 66, 28, function()
			UI.showView("chart")
			UI.fit(true)
		end, { TextSize = 12 })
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
		UI.toolsPage = scroller(window, rx, top, UI.contentW, UI.contentH, THEME.canvas)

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
		anchorWindowParts(window, bar, left, rx)

		-- 拉伸把手：右邊、下邊與右下角（ZIndex 低於彈窗，彈窗開啟時不會誤觸）
		UI.resizeGrips = {
			right = box(window, 0, 0, 8, 0, nil, { Active = true, ZIndex = 44 }),
			bottom = box(window, 0, 0, 0, 8, nil, { Active = true, ZIndex = 44 }),
			corner = box(window, 0, 0, 26, 26, THEME.button, { Active = true, ZIndex = 45 }),
		}
		UI.resizeGrips.right.Position, UI.resizeGrips.right.Size = UDim2.new(1, -8, 0, 36), UDim2.new(0, 8, 1, -36)
		UI.resizeGrips.bottom.Position, UI.resizeGrips.bottom.Size = UDim2.new(0, 0, 1, -8), UDim2.new(1, 0, 0, 8)
		UI.resizeGrips.corner.Position = UDim2.new(1, -26, 1, -26)
		round(UI.resizeGrips.corner, 7)
		label(UI.resizeGrips.corner, "◢", 0, 0, 26, 26, {
			TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 46,
		})
		for _, grip in pairs(UI.resizeGrips) do
			grip.MouseEnter:Connect(function()
				UI.resizeGrips.corner.BackgroundColor3 = THEME.accent
			end)
			grip.MouseLeave:Connect(function()
				UI.resizeGrips.corner.BackgroundColor3 = THEME.button
			end)
		end

		-- 螢幕頂端全域浮動通知（主視窗關閉時仍可顯示複製、預覽、建造等提示）
		UI.globalToast = new("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 56),
			Size = UDim2.fromOffset(0, 34),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 0.08,
			BackgroundColor3 = THEME.panel,
			BorderSizePixel = 0,
			Text = "",
			TextColor3 = THEME.text,
			TextSize = 14,
			FontFace = FONT.bold,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			ZIndex = 90,
		}, gui)
		round(UI.globalToast, 8)
		new("UIPadding", {
			PaddingLeft = UDim.new(0, 18),
			PaddingRight = UDim.new(0, 18),
		}, UI.globalToast)
		new("UIStroke", {
			Color = THEME.accent,
			Thickness = 1.5,
		}, UI.globalToast)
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
				title = "📌 " .. App.db.byId[base.recipe].machine.zh .. " ×" .. tostring(U.ceilCount(base.count))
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

	local AUDIT_PREVIEW_FOLDER = "IndustrialistAuditPreview"

	local function destroyAuditFolders()
		if UI.auditFolder then
			pcall(function() UI.auditFolder:Destroy() end)
			UI.auditFolder = nil
		end
		if UI.auditBoxFolder then
			pcall(function() UI.auditBoxFolder:Destroy() end)
			UI.auditBoxFolder = nil
		end
		local leftover = workspace:FindFirstChild(AUDIT_PREVIEW_FOLDER)
		if leftover then
			pcall(function() leftover:Destroy() end)
		end
	end

	function UI.clearAudit()
		UI.auditActive = false
		UI.auditDirty = false
		UI.auditDirtyAt = 0
		UI.auditAllGood = nil
		UI.auditAt = 0
		destroyAuditFolders()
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

	-- 取得建物底座預覽的尺寸與座標（比照藍圖複製貼上的底板預覽，絕不包到電線或風機葉片）
	local function getAuditPlateGeometry(model, height)
		local inset = 0.08
		local base = model:FindFirstChild("Base")
		if base and base:IsA("BasePart") then
			local sx = math.max(0.5, base.Size.X - inset)
			local sz = math.max(0.5, base.Size.Z - inset)
			local cf = base.CFrame * CFrame.new(0, base.Size.Y / 2 + height / 2 + 0.02, 0)
			return Vector3.new(sx, height, sz), cf
		end
		local pivot = model:GetPivot()
		return Vector3.new(4 - inset, height, 4 - inset), pivot * CFrame.new(0, height / 2 + 0.52, 0)
	end

	local function ensureAuditPreviewFolder()
		if UI.auditFolder and UI.auditFolder.Parent then
			return UI.auditFolder
		end
		local leftover = workspace:FindFirstChild(AUDIT_PREVIEW_FOLDER)
		if leftover then
			pcall(function() leftover:Destroy() end)
		end
		local folder = Instance.new("Folder")
		folder.Name = AUDIT_PREVIEW_FOLDER
		folder.Parent = workspace
		UI.auditFolder = folder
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
			destroyAuditFolders()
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

		-- 全部統一改用藍圖同款「薄底板預覽」（半透明底板 Part + 細 SelectionBox 邊框）
		-- 不受 Roblox Highlight 31 個上限限制，也不會連電線或風機葉片一起框進來
		local folder = ensureAuditPreviewFolder()
		local existing = {}
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("BasePart") then
				existing[child.Name] = child
			end
		end

		local keep = {}
		for _, mark in ipairs(marks) do
			local name = "Audit_" .. mark.id
			keep[name] = true
			local palette = AUDIT_COLORS[mark.level] or AUDIT_COLORS.warn
			local plateH = (mark.level == "good") and 0.38 or 0.55
			local size, cf = getAuditPlateGeometry(mark.instance, plateH)

			local part = existing[name]
			local outline = part and part:FindFirstChild("Outline")
			if not part or not outline or not outline:IsA("SelectionBox") then
				if part then
					part:Destroy()
				end
				part = Instance.new("Part")
				part.Name = name
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Material = Enum.Material.SmoothPlastic
				part.Transparency = 0.56
				part.Size = size
				part.CFrame = cf
				part.Color = palette.fill
				part.Parent = folder

				outline = Instance.new("SelectionBox")
				outline.Name = "Outline"
				outline.Adornee = part
				outline.LineThickness = 0.055
				outline.Transparency = 0.12
				outline.Color3 = palette.outline
				outline.SurfaceColor3 = palette.fill
				outline.SurfaceTransparency = 0.82
				outline.Parent = part
			else
				if part.Size ~= size then
					part.Size = size
				end
				if part.CFrame ~= cf then
					part.CFrame = cf
				end
				if part.Color ~= palette.fill then
					part.Color = palette.fill
				end
				if outline.Color3 ~= palette.outline then
					outline.Color3 = palette.outline
				end
				if outline.SurfaceColor3 ~= palette.fill then
					outline.SurfaceColor3 = palette.fill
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
		local function dragger(object, start, move, finish)
			object.InputBegan:Connect(function(input)
				if isPress(input) then
					local originX, originY = start()
					drag = { x = input.Position.X, y = input.Position.Y, ox = originX, oy = originY, move = move, finish = finish }
				end
			end)
		end
		dragger(UI.bar, function()
			return UI.window.Position.X.Offset, UI.window.Position.Y.Offset
		end, function(x, y)
			UI.window.Position = UDim2.new(0, x, 0, y)
		end)
		local function windowSize()
			return UI.w, UI.h
		end
		dragger(UI.resizeGrips.corner, windowSize, UI.resize, UI.finishResize)
		dragger(UI.resizeGrips.right, windowSize, function(w)
			UI.resize(w, UI.h)
		end, UI.finishResize)
		dragger(UI.resizeGrips.bottom, windowSize, function(_, h)
			UI.resize(UI.w, h)
		end, UI.finishResize)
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
			if input.UserInputType == Enum.UserInputType.MouseWheel and not UI.menuShade and not UI.toolModalShade then
				UI.zoomAt(input.Position, input.Position.Z)
			end
		end)

		track(UserInputService.InputChanged:Connect(function(input)
			if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				if UserInputService:GetFocusedTextBox() then
					drag = nil
					return
				end
				local dx, dy = input.Position.X - drag.x, input.Position.Y - drag.y
				drag.move(drag.ox + dx, drag.oy + dy, dx, dy)
			end
		end))
		track(UserInputService.InputEnded:Connect(function(input)
			if isPress(input) then
				local finish = drag and drag.finish
				drag = nil
				if finish then
					finish()
				end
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
					if App.view == "settings" then UI.renderSettings() end
					if App.view == "tools" and UI.renderTools then UI.renderTools() end
					if Mainfunction.PipeWireAuto and Mainfunction.PipeWireAuto.RefreshKeyLabel then
						Mainfunction.PipeWireAuto.RefreshKeyLabel()
					end
					UI.toast("已取消按鍵綁定")
				elseif input.KeyCode ~= Enum.KeyCode.Unknown then
					App.settings[field] = input.KeyCode.Name
					App.save()
					if App.view == "settings" then UI.renderSettings() end
					if App.view == "tools" and UI.renderTools then UI.renderTools() end
					if Mainfunction.PipeWireAuto and Mainfunction.PipeWireAuto.RefreshKeyLabel then
						Mainfunction.PipeWireAuto.RefreshKeyLabel()
					end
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
			elseif input.KeyCode == keyCodeOf(App.settings.pipeWireKey, PIPEWIRE_KEY) then
				if Mainfunction.PipeWireAuto and Mainfunction.PipeWireAuto.Toggle then
					Mainfunction.PipeWireAuto.Toggle()
				end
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

	local function cloneBase(base)
		if not base then
			return nil
		end
		return { kind = base.kind, recipe = base.recipe, count = base.count, item = base.item, rate = base.rate }
	end

	function App.defaultBaseOf(base)
		if not base then
			return nil
		end
		if base.kind == "machine" then
			local recipe = App.db and App.db.byId[base.recipe]
			local name = recipe and recipe.machine.name
			return { kind = "machine", recipe = base.recipe, count = math.max(1, (name and App.owned[name]) or 1) }
		end
		local rate = base.item == POWER and 10000 or (base.item == SCRUB and 10 or 1)
		return { kind = "item", item = base.item, rate = rate }
	end

	local function getEffectiveDefaultBase()
		local base = App.plan and App.plan.base
		if not base then
			return nil
		end
		local saved = App.baseDefault
		if saved and saved.kind == base.kind
			and ((base.kind == "machine" and saved.recipe == base.recipe)
				or (base.kind == "item" and saved.item == base.item)) then
			return saved
		end
		return App.defaultBaseOf(base)
	end

	local function isCurrentBaseCustomized()
		local base = App.plan and App.plan.base
		local def = getEffectiveDefaultBase()
		if not base or not def then
			return false
		end
		local curVal = base.kind == "machine" and (base.count or 0) or (base.rate or 0)
		local defVal = def.kind == "machine" and (def.count or 0) or (def.rate or 0)
		return math.abs(curVal - defVal) > 1e-6 or next(App.plan.cons or {}) ~= nil
	end

	function UI.updateResetBaseButton()
		if not UI.resetBaseButton then
			return
		end
		local customized = isCurrentBaseCustomized()
		UI.resetBaseButton.BackgroundColor3 = customized and Color3.fromRGB(64, 96, 146) or THEME.row
		UI.resetBaseButton.TextColor3 = customized and THEME.text or THEME.dim
	end

	function UI.updateIntModeButton()
		if not UI.intModeButton then
			return
		end
		local on = App.settings.integerMode == true
		UI.intModeButton.Text = on and "整數實蓋" or "理論配平"
		UI.intModeButton.BackgroundColor3 = on and THEME.accent or THEME.button
	end

	function App.recompute(rebuild)
		App.owned = Game.ownedCounts()
		if rebuild then
			Game.updateLocks(App.raw, App.owned)
			App.db = Core.compile(App.raw, App.settings)
			if not validPlan(App.db, App.plan) then
				App.plan = App.defaultPlan()
				App.baseDefault = cloneBase(App.plan.base)
			end
		end
		App.db.sellFactor = Game.sellFactor()
		App.result = Core.solve(App.db, App.plan, { integerMode = App.settings.integerMode })
		App.layout = Core.layout(App.db, App.result, { powerLines = App.settings.powerLines })
		UI.updateIntModeButton()
		UI.updateResetBaseButton()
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
			return App.db.byId[base.recipe].machine.zh .. " ×" .. tostring(U.ceilCount(base.count))
		elseif base.kind == "item" and App.db.items[base.item] then
			return App.db.items[base.item].zh
		end
		return ""
	end

	function App.setBase(base)
		App.flowPicked = true
		App.plan.base = base
		App.baseDefault = cloneBase(base)
		-- 下游選擇是針對前一條產線的剩餘物，換基準後會變成不相干的機器
		App.plan.cons = {}
		App.recompute()
		UI.renderList()
		UI.fit()
	end

	-- 只還原目前這條配方的預設台數／目標產量與本配方下游延伸，不動其他配方的供應路線設定
	function App.resetCurrentRecipe()
		if not App.db or not App.plan or not App.plan.base then
			return
		end
		local def = getEffectiveDefaultBase()
		if not def then
			return
		end
		if not isCurrentBaseCustomized() then
			UI.toast("目前配方已是預設配比")
			return
		end
		App.plan.base = cloneBase(def)
		App.baseDefault = cloneBase(def)
		App.plan.cons = {}
		App.recompute()
		UI.renderList()
		UI.fit()
		local labelStr
		if def.kind == "machine" and App.db.byId[def.recipe] then
			labelStr = App.db.byId[def.recipe].machine.zh .. "（" .. tostring(U.ceilCount(def.count)) .. " 台）"
		elseif def.kind == "item" and App.db.items[def.item] then
			labelStr = App.db.items[def.item].zh .. "（" .. Core.rateText(def.item, def.rate, App.settings.perMinute) .. "）"
		else
			labelStr = "目前配方"
		end
		UI.toast("已還原「" .. labelStr .. "」預設配比")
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

	-- 依流程圖內某個機器節點輸入的目標台數，即時等比配平全場其餘機器並原地更新數字
	function App.scaleNodeTo(recipeId, targetCount, skipBox, commit)
		if not App.result or not App.db or not targetCount or targetCount <= 0 then
			return
		end
		if App.settings.integerMode then
			targetCount = math.max(1, math.floor(targetCount + 0.5))
		end
		local currentEntry
		for _, node in ipairs(App.result.nodes) do
			if node.recipe.id == recipeId then
				currentEntry = node
				break
			end
		end
		if not currentEntry or currentEntry.count <= 0 then
			return
		end
		local factor = targetCount / currentEntry.count
		if math.abs(factor - 1) > 1e-9 then
			local base = App.plan.base
			local field = base.kind == "machine" and "count" or "rate"
			local value = base[field] * factor
			local nearest = math.floor(value + 0.5)
			if nearest > 0 and math.abs(value - nearest) < 1e-6 then
				value = nearest
			end
			base[field] = value
			App.result = Core.solve(App.db, App.plan, { integerMode = App.settings.integerMode })
			App.layout = Core.layout(App.db, App.result, { powerLines = App.settings.powerLines })
			UI.renderAmount()
			UI.renderSummary()
			UI.updateResetBaseButton()
			if not UI.updateChartValues(skipBox) then
				UI.renderChart()
			end
			if UI.pinned then
				UI.renderPin()
			end
		end
		if commit then
			if skipBox and skipBox.Parent then
				local updatedNode
				for _, node in ipairs(App.result.nodes) do
					if node.recipe.id == recipeId then
						updatedNode = node
						break
					end
				end
				UI.syncingNodeBox = true
				if updatedNode then
					skipBox.Text = App.settings.integerMode and tostring(updatedNode.whole) or U.num(updatedNode.count)
				else
					skipBox.Text = App.settings.integerMode and tostring(targetCount) or U.num(targetCount)
				end
				UI.syncingNodeBox = false
			end
			if App.view == "table" then
				UI.renderTable()
			end
			if UI.auditActive then
				UI.auditDirty = true
				UI.auditDirtyAt = os.clock()
			end
			App.save()
		end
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
			base.count = App.settings.integerMode and math.max(1, math.floor(value + 0.5)) or value
		else
			base.rate = (App.settings.perMinute and base.item ~= POWER and base.item ~= SCRUB) and value / 60 or value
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
		if Mainfunction.Blueprint and Mainfunction.Blueprint.Cleanup then
			pcall(Mainfunction.Blueprint.Cleanup)
		end
		if Mainfunction.WireHint and Mainfunction.WireHint.Cleanup then
			pcall(Mainfunction.WireHint.Cleanup)
		end
		if Mainfunction.AntiAFK and Mainfunction.AntiAFK.Cleanup then
			pcall(Mainfunction.AntiAFK.Cleanup)
		end
		if Mainfunction.PipeSort and Mainfunction.PipeSort.Cleanup then
			pcall(Mainfunction.PipeSort.Cleanup)
		end
		if Mainfunction.PollutionClean and Mainfunction.PollutionClean.Cleanup then
			pcall(Mainfunction.PollutionClean.Cleanup)
		end
		if Mainfunction.WindStop and Mainfunction.WindStop.Cleanup then
			pcall(Mainfunction.WindStop.Cleanup)
		end
		if Mainfunction.PipeWireAuto and Mainfunction.PipeWireAuto.Cleanup then
			pcall(Mainfunction.PipeWireAuto.Cleanup)
		end
		if Mainfunction.ChineseAddons and Mainfunction.ChineseAddons.Cleanup then
			pcall(Mainfunction.ChineseAddons.Cleanup)
		end
		for _, connection in ipairs(App.connections) do
			pcall(function() connection:Disconnect() end)
		end
		table.clear(App.connections)
		pcall(function() ContextActionService:UnbindAction("IndustrialistPlannerWheel") end)
		if UI.gui then
			pcall(function() UI.gui:Destroy() end)
		end
		if ENV.__IndustrialistPlanner == App then
			ENV.__IndustrialistPlanner = nil
		end
		if ENV.__IndustrialistAllInOne and ENV.__IndustrialistAllInOne.Unload == App.Unload then
			ENV.__IndustrialistAllInOne = nil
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

	UI.keyLabel = keyLabel
	function UI.startKeyCapture(field)
		local capturing = UI.capturingKey == field
		UI.capturingKey = capturing and nil or field
		if App.view == "settings" then
			UI.renderSettings()
		elseif App.view == "tools" and UI.renderTools then
			UI.renderTools()
		end
		if Mainfunction.PipeWireAuto and Mainfunction.PipeWireAuto.RefreshKeyLabel then
			Mainfunction.PipeWireAuto.RefreshKeyLabel()
		end
		if UI.capturingKey then
			UI.toast("請按下要綁定的按鍵（按 Esc 取消）")
		else
			UI.toast("已取消按鍵綁定")
		end
	end

	Scripttable.Settings = App.settings
	Scripttable.Planner = App
	Scripttable.Theme = THEME
	Scripttable.Font = FONT
	Scripttable.UI = UI
	Scripttable.Hud = Hud
	Scripttable.UIHelpers = {
		new = new, box = box, round = round, label = label,
		button = button, textbox = textbox, scroller = scroller, clear = clear,
	}
	Mainfunction.App = App
	Mainfunction.UI = UI
	Mainfunction.mountHiddenGui = mountHiddenGui
	Mainfunction.loadFont = loadFont
	Mainfunction.validPlan = validPlan
end

-- ═══════════════════════════════════════════════════════════════
--  三大表格擴充模組：電線距離顯示 / 防掛機 / 藍圖複製貼上 / 工具頁獨立介面
--  全數封裝於 Mainfunction.Setup*() 函式內，不佔用主區塊任何頂層 local 區域變數
-- ═══════════════════════════════════════════════════════════════

-- ═══════════════════════════════════════════════════════════════
--  A. 電線距離顯示模組（整合自 Industrialist電線距離顯示.lua）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupWireHint()
	local LocalPlayer = Gametable.LocalPlayer
	local RunService = Gametable.Services.RunService
	local UIS = Gametable.Services.UserInputService
	local CollectionService = Gametable.Services.CollectionService
	local CoreGui = Gametable.Services.CoreGui

	local COLOR_OK = Color3.fromRGB(110, 225, 160)
	local COLOR_FAR = Color3.fromRGB(240, 95, 95)
	local COLOR_INF = Color3.fromRGB(110, 200, 255)
	local CURSOR_OFFSET = Vector2.new(22, 14)

	local st = {
		Enabled = false,
		SelectedNode = nil,
		RenderConn = nil,
		BindConns = {},
		GuiAddedConn = nil,
		Gui = nil,
		Panel = nil,
		DistanceLabel = nil,
		DetailLabel = nil,
	}
	Scripttable.WireHint = st

	local mouse = LocalPlayer and LocalPlayer:GetMouse()

	local function disconnectList(list)
		for _, c in ipairs(list) do
			pcall(function() c:Disconnect() end)
		end
		table.clear(list)
	end

	local function getRawWireRange(node)
		local range = node:GetAttribute("WireRange")
		if type(range) == "number" and range < 1e9 then
			return range
		end
		local difficulty = workspace:GetAttribute("Difficulty")
		return type(difficulty) == "number" and difficulty >= 4 and 60 or 40
	end

	local function getHorizontalDistance(a, b)
		return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
	end

	local function isPowerNode(part)
		return part:IsA("BasePart") and CollectionService:HasTag(part, "PowerNode")
	end

	local function findHoveredNode()
		if not mouse then
			return nil
		end
		local target = mouse.Target
		if not target then
			return nil
		end
		if isPowerNode(target) then
			return target ~= st.SelectedNode and target or nil
		end
		local plots = workspace:FindFirstChild("Plots")
		local model = target:FindFirstAncestorOfClass("Model")
		if not plots or not model or not model:IsDescendantOf(plots) then
			return nil
		end
		local hitPos = mouse.Hit.Position
		local best, bestDist = nil, math.huge
		for _, child in ipairs(model:GetDescendants()) do
			if child ~= st.SelectedNode and isPowerNode(child) then
				local d = (child.Position - hitPos).Magnitude
				if d < bestDist then
					best, bestDist = child, d
				end
			end
		end
		return best
	end

	local function updateHint()
		local node = st.SelectedNode
		if not st.Enabled or not st.Panel or not node or not node:IsDescendantOf(workspace) or not mouse or not mouse.Target then
			if st.Panel then
				st.Panel.Visible = false
			end
			return
		end

		local hovered = findHoveredNode()
		local distance = getHorizontalDistance(node.Position, hovered and hovered.Position or mouse.Hit.Position)
		local range = getRawWireRange(node)
		local inRange = distance <= range

		st.DistanceLabel.Text = string.format("%.1f / %d", distance, range)
		st.DistanceLabel.TextColor3 = inRange and COLOR_OK or COLOR_FAR

		local detail = ""
		if not inRange then
			detail = string.format("超出 %.1f", distance - range)
			if hovered
				and distance <= getRawWireRange(hovered)
				and not hovered:GetAttribute("Input")
				and not node:GetAttribute("Output")
			then
				detail = string.format("改從這一端開始接（上限 %d）", getRawWireRange(hovered))
			end
		end

		st.DetailLabel.Text = detail
		st.DetailLabel.Visible = detail ~= ""

		local cursor = UIS:GetMouseLocation() + CURSOR_OFFSET
		st.Panel.Position = UDim2.fromOffset(cursor.X, cursor.Y)
		st.Panel.Visible = true
	end

	local function setSelectedNode(node)
		st.SelectedNode = (node and node:IsA("BasePart")) and node or nil
		if st.SelectedNode and st.Enabled then
			if not st.RenderConn then
				st.RenderConn = RunService.RenderStepped:Connect(updateHint)
			end
			return
		end
		if st.RenderConn then
			st.RenderConn:Disconnect()
			st.RenderConn = nil
		end
		if st.Panel then
			st.Panel.Visible = false
		end
	end

	local function createGui()
		if st.Gui and st.Gui.Parent then
			return
		end
		local gui = Instance.new("ScreenGui")
		gui.Name = "IndustrialistWireHint"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 92

		local panel = Instance.new("Frame")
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

		local function mkLbl(order, size)
			local lbl = Instance.new("TextLabel")
			lbl.LayoutOrder = order
			lbl.AutomaticSize = Enum.AutomaticSize.XY
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = size
			lbl.TextColor3 = Color3.fromRGB(235, 238, 245)
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = ""
			lbl.Parent = panel
			return lbl
		end

		st.DistanceLabel = mkLbl(1, 16)
		st.DetailLabel = mkLbl(2, 13)
		st.Panel = panel
		st.Gui = gui

		local ok = pcall(function()
			gui.Parent = type(gethui) == "function" and gethui() or CoreGui
		end)
		if not ok or not gui.Parent then
			gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
		end
	end

	local function bindRestrictions(restrictions)
		local value = restrictions:FindFirstChild("NodeSelected") or restrictions:WaitForChild("NodeSelected", 5)
		if not value or not value:IsA("ObjectValue") or not st.Enabled then
			return
		end
		disconnectList(st.BindConns)
		table.insert(st.BindConns, value:GetPropertyChangedSignal("Value"):Connect(function()
			setSelectedNode(value.Value)
		end))
		setSelectedNode(value.Value)
	end

	local mod = {}

	function mod.SetEnabled(enabled)
		enabled = enabled == true
		if st.Enabled == enabled then
			return true
		end
		if enabled then
			st.Enabled = true
			createGui()
			local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
			if pg then
				local restrictions = pg:FindFirstChild("TutorialRestrictions")
				if restrictions then
					task.spawn(bindRestrictions, restrictions)
				end
				st.GuiAddedConn = pg.ChildAdded:Connect(function(child)
					if child.Name == "TutorialRestrictions" and st.Enabled then
						task.spawn(bindRestrictions, child)
					end
				end)
			end
			return true
		else
			mod.Cleanup()
			return true
		end
	end

	function mod.IsEnabled()
		return st.Enabled == true
	end

	function mod.Cleanup()
		st.Enabled = false
		if st.GuiAddedConn then
			pcall(function() st.GuiAddedConn:Disconnect() end)
			st.GuiAddedConn = nil
		end
		disconnectList(st.BindConns)
		setSelectedNode(nil)
		if st.Gui then
			pcall(function() st.Gui:Destroy() end)
		end
		st.Gui, st.Panel, st.DistanceLabel, st.DetailLabel = nil, nil, nil, nil
	end

	Mainfunction.WireHint = mod
end

-- ═══════════════════════════════════════════════════════════════
--  C. 防掛機模組（整合自 IndustrialistAntiAFK.lua）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupAntiAFK()
	local LocalPlayer = Gametable.LocalPlayer
	local VirtualUser = Gametable.Services.VirtualUser

	local st = {
		Enabled = false,
		TriggerCount = 0,
		LastTriggerTime = 0,
		HeartbeatInterval = 600,
		Connections = {},
		DisabledConns = {},
		HeartbeatThread = nil,
	}
	Scripttable.AntiAFK = st

	local function performAntiIdle(reason)
		if not st.Enabled then
			return
		end
		local ok = pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new(0, 0))
		end)
		if ok then
			st.TriggerCount = st.TriggerCount + 1
			st.LastTriggerTime = os.time()
			if Scripttable.Planner and Scripttable.Planner.view == "tools" and Mainfunction.UI and Mainfunction.UI.renderTools then
				pcall(Mainfunction.UI.renderTools)
			end
		end
	end

	local function disableExistingIdled()
		if type(getconnections) ~= "function" or not LocalPlayer then
			return
		end
		local ok, conns = pcall(getconnections, LocalPlayer.Idled)
		if ok and type(conns) == "table" then
			for _, conn in ipairs(conns) do
				pcall(function()
					if type(conn.Disable) == "function" then
						conn:Disable()
						table.insert(st.DisabledConns, conn)
					end
				end)
			end
		end
	end

	local mod = {}

	function mod.SetEnabled(enabled)
		enabled = enabled == true
		if st.Enabled == enabled then
			return true
		end
		if enabled then
			st.Enabled = true
			disableExistingIdled()
			if LocalPlayer then
				local conn = LocalPlayer.Idled:Connect(function()
					performAntiIdle("Idled事件")
				end)
				table.insert(st.Connections, conn)
			end
			st.HeartbeatThread = task.spawn(function()
				while st.Enabled do
					task.wait(st.HeartbeatInterval)
					if not st.Enabled then
						break
					end
					performAntiIdle("定時心跳")
				end
			end)
			return true
		else
			mod.Cleanup()
			return true
		end
	end

	function mod.IsEnabled()
		return st.Enabled == true
	end

	function mod.Cleanup()
		st.Enabled = false
		for _, conn in ipairs(st.Connections) do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(st.Connections)
		for _, conn in ipairs(st.DisabledConns) do
			pcall(function()
				if type(conn.Enable) == "function" then
					conn:Enable()
				end
			end)
		end
		table.clear(st.DisabledConns)
		if st.HeartbeatThread then
			pcall(task.cancel, st.HeartbeatThread)
			st.HeartbeatThread = nil
		end
	end

	Mainfunction.AntiAFK = mod
end

-- ═══════════════════════════════════════════════════════════════
--  C. 背包管道排序模組（整合自 Industrialist背包管道排序.lua）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupPipeSort()
	local ReplicatedStorage = Gametable.Services.ReplicatedStorage
	local LocalPlayer = Gametable.LocalPlayer

	local CONFIG = {
		PipeCategoryNames = { "Pipes", "Pipe" },
		SortDebounce = 0.1,
		ShapeWeights = {
			{ pattern = "short", weight = 10 },
			{ pattern = "long", weight = 30 },
			{ pattern = "section", weight = 40 },
			{ pattern = "turn", weight = 50 },
			{ pattern = "junction", weight = 60 },
			{ pattern = "intersection", weight = 70 },
			{ pattern = "passthrough", weight = 75 },
			{ pattern = "valve", weight = 80 },
			{ pattern = "gate", weight = 85 },
			{ pattern = "control", weight = 88 },
			{ pattern = "bypass", weight = 90 },
			{ pattern = "conversion", weight = 95 },
		},
		DefaultStandardWeight = 20,
	}

	local st = {
		Enabled = false,
		SortQueued = false,
		Connections = {},
		GuiConn = nil,
		PipeItemSet = {},
		OrigOrders = setmetatable({}, { __mode = "k" }),
	}
	Scripttable.PipeSort = st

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

	local function getItemSortScore(rawName)
		local name = string.lower(rawName)
		local typeScore = 100
		if string.find(name, "large") then
			typeScore = 300
		elseif string.find(name, "fluid") then
			typeScore = 200
		elseif string.find(name, "valve")
			or string.find(name, "gate")
			or string.find(name, "control")
			or string.find(name, "bypass")
		then
			typeScore = 400
		end

		local shapeScore = nil
		for _, shape in ipairs(CONFIG.ShapeWeights) do
			if string.find(name, shape.pattern) then
				shapeScore = shape.weight
				break
			end
		end
		if not shapeScore then
			shapeScore = CONFIG.DefaultStandardWeight
		end

		local penaltyScore = string.find(name, "rusty") and 2 or 0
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

	local function getButtonLabel(btn)
		local nameLabel = btn:FindFirstChild("ItemName", true)
		if nameLabel and nameLabel:IsA("TextLabel") and nameLabel.Text ~= "" then
			return nameLabel.Text
		end
		if (btn:IsA("TextButton") or btn:IsA("TextLabel")) and btn.Text ~= "" then
			return btn.Text
		end
		return btn.Name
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
		for _, btn in ipairs(buttons) do
			if st.OrigOrders[btn] == nil then
				st.OrigOrders[btn] = btn.LayoutOrder
			end
		end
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
		for index, btn in ipairs(buttons) do
			btn.LayoutOrder = index
		end
	end

	local function sortPipeFrames()
		local container = getInventoryContainer()
		local inventory = getInventoryGui()
		local root = container or inventory
		if not root then
			return false
		end

		if next(st.PipeItemSet) == nil then
			st.PipeItemSet = buildPipeItemSet()
		end

		local sortedAny = false

		-- v1.1 結構：Container.Items.<Tier>.MainFrame
		local itemsScroll = container and container:FindFirstChild("Items")
		if itemsScroll then
			for _, tierFrame in ipairs(itemsScroll:GetChildren()) do
				local mainFrame = tierFrame:FindFirstChild("MainFrame")
				if mainFrame and mainFrame:IsA("GuiObject") then
					local pipeButtons = {}
					for _, child in ipairs(mainFrame:GetChildren()) do
						if isSortableItemObject(child) and st.PipeItemSet[child.Name] then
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

		-- 向下相容舊版結構（獨立 Pipes / Pipe Frame）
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
		if not st.Enabled or st.SortQueued then
			return
		end
		st.SortQueued = true
		task.delay(CONFIG.SortDebounce, function()
			st.SortQueued = false
			if st.Enabled and isInventoryOpen() then
				pcall(sortPipeFrames)
			end
		end)
	end

	local function disconnectInvConns()
		for _, conn in ipairs(st.Connections) do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(st.Connections)
	end

	local function addConn(conn)
		table.insert(st.Connections, conn)
		return conn
	end

	local function bindInventory()
		disconnectInvConns()
		if not st.Enabled then
			return
		end

		local inventory = getInventoryGui()
		if not inventory then
			return
		end

		local frame = inventory:FindFirstChild("Frame")
		if frame then
			addConn(frame:GetPropertyChangedSignal("Visible"):Connect(scheduleSort))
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

		pcall(sortPipeFrames)
		if isInventoryOpen() then
			scheduleSort()
		end
	end

	local function restoreOriginalOrders()
		for btn, orig in pairs(st.OrigOrders) do
			pcall(function()
				if btn and btn.Parent then
					btn.LayoutOrder = orig
				end
			end)
		end
	end

	local mod = {}

	function mod.SortNow()
		return pcall(sortPipeFrames)
	end

	function mod.SetEnabled(enabled)
		enabled = enabled == true
		if st.Enabled == enabled then
			return true
		end
		st.Enabled = enabled
		if enabled then
			st.PipeItemSet = buildPipeItemSet()
			local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
			if playerGui and not st.GuiConn then
				st.GuiConn = playerGui.ChildAdded:Connect(function(child)
					if st.Enabled and child.Name == "Inventory" then
						task.wait(0.2)
						bindInventory()
					end
				end)
			end
			bindInventory()
		else
			mod.Cleanup()
			restoreOriginalOrders()
		end
		return true
	end

	function mod.IsEnabled()
		return st.Enabled == true
	end

	function mod.Cleanup()
		st.Enabled = false
		st.SortQueued = false
		disconnectInvConns()
		if st.GuiConn then
			pcall(function() st.GuiConn:Disconnect() end)
			st.GuiConn = nil
		end
	end

	Mainfunction.PipeSort = mod
end

-- ═══════════════════════════════════════════════════════════════
--  D. 中文擴充自動載入模組（讀取 keysystem.json 語言並提供智慧搜尋／遊戲漢化開關）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupChineseAddons()
	local HttpService = Gametable.Services.HttpService
	local env = Scripttable.Env

	local SEARCH_KEY = "__IndustrialistSmartChineseSearch"
	local LOC_KEY = "__IndustrialistLocalization"

	local st = {
		IsChinese = false,
		LanguageRaw = "未偵測",
		SearchLoading = false,
		SearchError = nil,
		LocLoading = false,
		LocError = nil,
	}
	Scripttable.ChineseAddons = st

	local function refreshToolsIfOpen()
		if Scripttable.Planner and Scripttable.Planner.view == "tools" and Mainfunction.UI and Mainfunction.UI.renderTools then
			pcall(Mainfunction.UI.renderTools)
		end
	end

	local function isChineseLangValue(val)
		if type(val) ~= "string" then
			return false
		end
		local low = string.lower(val)
		return string.find(low, "chinese", 1, true) ~= nil
			or string.find(low, "zh", 1, true) == 1
			or string.find(val, "中文", 1, true) ~= nil
			or string.find(val, "繁體", 1, true) ~= nil
			or string.find(val, "简体", 1, true) ~= nil
			or string.find(val, "簡體", 1, true) ~= nil
	end

	local function readKeySystemText()
		if type(readfile) ~= "function" then
			return nil
		end
		local candidates = {
			Scripttable.Files.KeySystem,
			"Tsetingnil_script\\keysystem.json",
		}
		for _, path in ipairs(candidates) do
			if type(isfile) ~= "function" or (pcall(isfile, path) and isfile(path)) then
				local ok, content = pcall(readfile, path)
				if ok and type(content) == "string" and content ~= "" then
					return content
				end
			end
		end
		return nil
	end

	local function fetchRemoteCode(url)
		local ok, body = pcall(function()
			return game:HttpGet(url)
		end)
		if ok and type(body) == "string" and #body > 0 then
			return body, nil
		end
		local reqFn = (type(request) == "function" and request)
			or (type(http_request) == "function" and http_request)
			or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
		if reqFn then
			local rok, res = pcall(reqFn, { Url = url, Method = "GET" })
			if rok and type(res) == "table" and type(res.Body) == "string" and #res.Body > 0 then
				return res.Body, nil
			end
		end
		return nil, tostring(body or "無法下載遠端腳本")
	end

	local function runRemoteScript(url)
		if type(loadstring) ~= "function" then
			return false, "執行器不支援 loadstring"
		end
		local code, fetchErr = fetchRemoteCode(url)
		if not code then
			return false, fetchErr
		end
		local fn, compileErr = loadstring(code)
		if not fn then
			return false, "腳本編譯失敗：" .. tostring(compileErr)
		end
		local runOk, runErr = pcall(fn)
		if not runOk then
			return false, "腳本執行失敗：" .. tostring(runErr)
		end
		return true, nil
	end

	local mod = {}

	function mod.DetectKeySystemLanguage()
		local rawText = readKeySystemText()
		if not rawText then
			st.IsChinese = false
			st.LanguageRaw = "未找到 keysystem.json"
			return false
		end
		local ok, data = pcall(function()
			return HttpService:JSONDecode(rawText)
		end)
		if not ok or type(data) ~= "table" then
			st.IsChinese = false
			st.LanguageRaw = "JSON 解析失敗"
			return false
		end
		local scriptLang = data.script_language
		local uiLang = data.language
		local chosen = (type(scriptLang) == "string" and scriptLang ~= "") and scriptLang or uiLang
		st.LanguageRaw = type(chosen) == "string" and chosen or "未知"
		st.IsChinese = isChineseLangValue(scriptLang) or (scriptLang == nil and isChineseLangValue(uiLang))
		return st.IsChinese
	end

	function mod.IsSearchActive()
		return type(env[SEARCH_KEY]) == "table" and env[SEARCH_KEY].Running ~= false
	end

	function mod.IsLocalizationActive()
		local api = env[LOC_KEY]
		if type(api) ~= "table" then
			return false
		end
		if type(api.IsEnabled) == "function" then
			local ok, res = pcall(api.IsEnabled)
			if ok then
				return res == true
			end
		end
		return api.Enabled ~= false
	end

	function mod.SetSmartSearch(enabled, silent)
		enabled = enabled == true
		if enabled then
			if mod.IsSearchActive() or st.SearchLoading then
				return true
			end
			st.SearchLoading = true
			st.SearchError = nil
			refreshToolsIfOpen()
			task.spawn(function()
				local ok, err = runRemoteScript(Scripttable.RemoteUrls.SmartSearch)
				st.SearchLoading = false
				if not ok then
					st.SearchError = err
					if not silent and Mainfunction.UI and Mainfunction.UI.toast then
						Mainfunction.UI.toast("❌ 中文智慧搜尋載入失敗：" .. tostring(err))
					end
				elseif not silent and Mainfunction.UI and Mainfunction.UI.toast then
					Mainfunction.UI.toast("🔍 已載入中文智慧搜尋")
				end
				refreshToolsIfOpen()
			end)
			return true
		else
			st.SearchLoading = false
			if type(env[SEARCH_KEY]) == "table" and type(env[SEARCH_KEY].Cleanup) == "function" then
				pcall(env[SEARCH_KEY].Cleanup)
			end
			env[SEARCH_KEY] = nil
			refreshToolsIfOpen()
			return true
		end
	end

	function mod.SetLocalization(enabled, silent)
		enabled = enabled == true
		if enabled then
			if type(env[LOC_KEY]) == "table" and type(env[LOC_KEY].SetEnabled) == "function" then
				pcall(env[LOC_KEY].SetEnabled, true)
				refreshToolsIfOpen()
				return true
			end
			if st.LocLoading then
				return true
			end
			st.LocLoading = true
			st.LocError = nil
			refreshToolsIfOpen()
			task.spawn(function()
				local ok, err = runRemoteScript(Scripttable.RemoteUrls.Localization)
				st.LocLoading = false
				if not ok then
					st.LocError = err
					if not silent and Mainfunction.UI and Mainfunction.UI.toast then
						Mainfunction.UI.toast("❌ 遊戲漢化載入失敗：" .. tostring(err))
					end
				elseif not silent and Mainfunction.UI and Mainfunction.UI.toast then
					Mainfunction.UI.toast("🈶 已載入遊戲全面漢化")
				end
				refreshToolsIfOpen()
			end)
			return true
		else
			st.LocLoading = false
			if type(env[LOC_KEY]) == "table" then
				if type(env[LOC_KEY].Unload) == "function" then
					pcall(env[LOC_KEY].Unload)
				elseif type(env[LOC_KEY].SetEnabled) == "function" then
					pcall(env[LOC_KEY].SetEnabled, false)
				end
			end
			env[LOC_KEY] = nil
			refreshToolsIfOpen()
			return true
		end
	end

	function mod.AutoLoadIfChinese()
		local isZh = mod.DetectKeySystemLanguage()
		if not isZh then
			return false
		end
		local settings = Scripttable.Settings
		if settings.smartSearch ~= false then
			mod.SetSmartSearch(true, true)
		end
		if settings.gameLocalization ~= false then
			mod.SetLocalization(true, true)
		end
		return true
	end

	function mod.Cleanup()
		mod.SetSmartSearch(false, true)
		mod.SetLocalization(false, true)
	end

	Mainfunction.ChineseAddons = mod
end

-- ═══════════════════════════════════════════════════════════════
--  C3. 關閉汙染介面 + 螢幕最上方即時汙染值 UI（工具頁一鍵開關）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupPollutionClean()
	local ReplicatedStorage = Gametable.Services.ReplicatedStorage
	local Lighting = Gametable.Services.Lighting
	local CoreGui = Gametable.Services.CoreGui
	local LocalPlayer = Gametable.LocalPlayer
	local PRICE_FACTOR = Gametable.Const.PRICE_FACTOR

	local GUI_NAME = "IndustrialistPollutionBar"
	local SAMPLE_WINDOW = 30
	local MIN_RATE_DT = 2

	local st = {
		Enabled = false, -- 隱藏遊戲汙染特效
		HudEnabled = false, -- 頂部汙染資訊 HUD，與上面互相獨立
		Suppressing = false,
		Gui = nil,
		Bar = nil,
		Dot = nil,
		Stroke = nil,
		ValueLabel = nil,
		RateLabel = nil,
		SellLabel = nil,
		Connections = {},
		HudConnections = {},
		TrackedLighting = {},
		TrackedVisual = {},
		Samples = {},
		LastSampleAt = 0,
		TickThread = nil,
	}
	Scripttable.PollutionClean = st

	local function disconnectList(list)
		for _, conn in ipairs(list) do
			pcall(function() conn:Disconnect() end)
		end
		table.clear(list)
	end

	local function isPollutionLightingObj(inst)
		if not inst then
			return nil
		end
		if not string.find(string.lower(inst.Name), "pollut", 1, true) then
			return nil
		end
		if inst:IsA("Atmosphere") then
			return "atmo"
		elseif inst:IsA("PostEffect") then
			return "post"
		end
		return nil
	end

	local function suppressLightingObj(inst)
		if not st.Enabled or st.TrackedLighting[inst] then
			return
		end
		local kind = isPollutionLightingObj(inst)
		if not kind then
			return
		end
		local rec = { kind = kind, orig = {}, conns = {} }
		st.TrackedLighting[inst] = rec

		if kind == "atmo" then
			rec.orig.Density = inst.Density
			rec.orig.Haze = inst.Haze
			rec.orig.Glare = inst.Glare
			st.Suppressing = true
			pcall(function()
				inst.Density = 0
				inst.Haze = 0
				inst.Glare = 0
			end)
			st.Suppressing = false
			for _, prop in ipairs({ "Density", "Haze", "Glare" }) do
				table.insert(rec.conns, inst:GetPropertyChangedSignal(prop):Connect(function()
					if not st.Enabled or st.Suppressing then
						return
					end
					local cur = inst[prop]
					if cur ~= 0 then
						rec.orig[prop] = cur
						st.Suppressing = true
						pcall(function() inst[prop] = 0 end)
						st.Suppressing = false
					end
				end))
			end
		elseif kind == "post" then
			rec.orig.Enabled = inst.Enabled
			st.Suppressing = true
			pcall(function() inst.Enabled = false end)
			st.Suppressing = false
			table.insert(rec.conns, inst:GetPropertyChangedSignal("Enabled"):Connect(function()
				if not st.Enabled or st.Suppressing then
					return
				end
				if inst.Enabled then
					rec.orig.Enabled = true
					st.Suppressing = true
					pcall(function() inst.Enabled = false end)
					st.Suppressing = false
				end
			end))
		end

		table.insert(rec.conns, inst.AncestryChanged:Connect(function(_, parent)
			if not parent and st.TrackedLighting[inst] then
				disconnectList(rec.conns)
				st.TrackedLighting[inst] = nil
			end
		end))
	end

	local function suppressPollutionFrame(frame)
		if not st.Enabled or not frame or not frame:IsA("GuiObject") or st.TrackedVisual[frame] then
			return
		end
		local rec = { origVisible = frame.Visible, conns = {} }
		st.TrackedVisual[frame] = rec

		st.Suppressing = true
		pcall(function() frame.Visible = false end)
		st.Suppressing = false

		table.insert(rec.conns, frame:GetPropertyChangedSignal("Visible"):Connect(function()
			if not st.Enabled or st.Suppressing then
				return
			end
			if frame.Visible then
				rec.origVisible = true
				st.Suppressing = true
				pcall(function() frame.Visible = false end)
				st.Suppressing = false
			end
		end))
		table.insert(rec.conns, frame.AncestryChanged:Connect(function(_, parent)
			if not parent and st.TrackedVisual[frame] then
				disconnectList(rec.conns)
				st.TrackedVisual[frame] = nil
			end
		end))
	end

	local function watchVisualEffects(ve)
		if not ve or not st.Enabled then
			return
		end
		local polFrame = ve:FindFirstChild("Pollution")
		if polFrame then
			suppressPollutionFrame(polFrame)
		end
		table.insert(st.Connections, ve.ChildAdded:Connect(function(child)
			if st.Enabled and child.Name == "Pollution" then
				suppressPollutionFrame(child)
			end
		end))
	end

	local function restoreAllVisuals()
		st.Suppressing = true
		for inst, rec in pairs(st.TrackedLighting) do
			disconnectList(rec.conns)
			if inst and inst.Parent then
				if rec.kind == "atmo" then
					pcall(function()
						inst.Density = rec.orig.Density
						inst.Haze = rec.orig.Haze
						inst.Glare = rec.orig.Glare
					end)
				elseif rec.kind == "post" then
					pcall(function()
						inst.Enabled = rec.orig.Enabled
					end)
				end
			end
		end
		table.clear(st.TrackedLighting)

		for frame, rec in pairs(st.TrackedVisual) do
			disconnectList(rec.conns)
			if frame and frame.Parent then
				pcall(function()
					frame.Visible = rec.origVisible
				end)
			end
		end
		table.clear(st.TrackedVisual)
		st.Suppressing = false
	end

	local function readPollutionMetrics()
		local pol = ReplicatedStorage:FindFirstChild("Pollution")
		if not pol then
			return nil, nil
		end
		local maxVal = tonumber(pol:GetAttribute("Max"))
		local pct
		if maxVal and maxVal > 0 then
			pct = (pol.Value / maxVal) * 100
		else
			pct = (tonumber(pol:GetAttribute("DisplayedFactor")) or 0) * 100
		end
		local sellFactor = PRICE_FACTOR
		if Mainfunction.Game and Mainfunction.Game.sellFactor then
			local ok, val = pcall(Mainfunction.Game.sellFactor)
			if ok and type(val) == "number" then
				sellFactor = val
			end
		end
		local sellPct = (sellFactor / PRICE_FACTOR) * 100
		return pct, sellPct
	end

	local function pollutionColor(pct)
		local THEME = Scripttable.Theme
		if pct <= 0 then
			return Color3.fromRGB(96, 224, 176)
		elseif pct < 66 then
			return THEME and THEME.good or Color3.fromRGB(122, 208, 140)
		elseif pct < 100 then
			return THEME and THEME.warn or Color3.fromRGB(255, 190, 92)
		elseif pct < 250 then
			return THEME and THEME.bad or Color3.fromRGB(240, 120, 110)
		end
		return Color3.fromRGB(255, 78, 92)
	end

	local function updateTopBar(forceSample)
		if not st.HudEnabled or not st.ValueLabel then
			return
		end
		local THEME = Scripttable.Theme or {
			text = Color3.fromRGB(236, 239, 244),
			dim = Color3.fromRGB(158, 166, 182),
			good = Color3.fromRGB(122, 208, 140),
			warn = Color3.fromRGB(255, 190, 92),
			bad = Color3.fromRGB(240, 120, 110),
		}
		local pct, sellPct = readPollutionMetrics()
		if pct == nil then
			st.ValueLabel.Text = "汙染值 --"
			st.ValueLabel.TextColor3 = THEME.dim
			st.RateLabel.Text = "--%/h"
			st.RateLabel.TextColor3 = THEME.dim
			st.SellLabel.Text = "售價 --"
			st.SellLabel.TextColor3 = THEME.dim
			return
		end

		local now = os.clock()
		if #st.Samples == 0 or forceSample or (now - st.LastSampleAt >= 0.5) then
			table.insert(st.Samples, { t = now, pct = pct })
			st.LastSampleAt = now
			while #st.Samples > 2 and (now - st.Samples[1].t) > SAMPLE_WINDOW do
				table.remove(st.Samples, 1)
			end
		end

		local ratePerHour = nil
		if #st.Samples >= 2 then
			local first, last = st.Samples[1], st.Samples[#st.Samples]
			local dt = last.t - first.t
			if dt >= MIN_RATE_DT then
				ratePerHour = (last.pct - first.pct) / dt * 3600
			end
		end

		local col = pollutionColor(pct)
		st.Dot.BackgroundColor3 = col
		st.Stroke.Color = col
		st.ValueLabel.Text = string.format("汙染值 %.2f%%", pct)
		st.ValueLabel.TextColor3 = col

		if ratePerHour == nil then
			st.RateLabel.Text = "變化 計算中"
			st.RateLabel.TextColor3 = THEME.dim
		elseif ratePerHour > 0.05 then
			st.RateLabel.Text = string.format("+%.1f%%/h", ratePerHour)
			st.RateLabel.TextColor3 = THEME.bad
		elseif ratePerHour < -0.05 then
			st.RateLabel.Text = string.format("%.1f%%/h", ratePerHour)
			st.RateLabel.TextColor3 = THEME.good
		else
			st.RateLabel.Text = "0.0%/h"
			st.RateLabel.TextColor3 = THEME.dim
		end

		local sellRound = math.floor((sellPct or 100) + 0.5)
		st.SellLabel.Text = string.format("售價 %d%%", sellRound)
		if sellRound >= 100 then
			st.SellLabel.TextColor3 = THEME.good
		elseif sellRound >= 80 then
			st.SellLabel.TextColor3 = THEME.text
		elseif sellRound >= 50 then
			st.SellLabel.TextColor3 = THEME.warn
		else
			st.SellLabel.TextColor3 = THEME.bad
		end
	end

	local function destroyLeftoverGuis()
		local roots = {}
		if type(gethui) == "function" then
			local ok, h = pcall(gethui)
			if ok and h then
				table.insert(roots, h)
			end
		end
		table.insert(roots, CoreGui)
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			table.insert(roots, pg)
		end
		for _, root in ipairs(roots) do
			local old = root:FindFirstChild(GUI_NAME)
			if old then
				pcall(function() old:Destroy() end)
			end
		end
	end

	local function createGui()
		if st.Gui and st.Gui.Parent then
			return
		end
		destroyLeftoverGuis()

		local THEME = Scripttable.Theme or {
			window = Color3.fromRGB(22, 25, 32),
			text = Color3.fromRGB(236, 239, 244),
			dim = Color3.fromRGB(158, 166, 182),
			good = Color3.fromRGB(122, 208, 140),
		}
		local FONT = Scripttable.Font

		local gui = Instance.new("ScreenGui")
		gui.Name = GUI_NAME
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 950
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

		local bar = Instance.new("Frame")
		bar.Name = "PollutionBar"
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.new(0.5, 0, 0, 8)
		bar.Size = UDim2.fromOffset(0, 28)
		bar.AutomaticSize = Enum.AutomaticSize.X
		bar.BackgroundColor3 = THEME.window
		bar.BackgroundTransparency = 0.14
		bar.BorderSizePixel = 0
		bar.Parent = gui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = bar

		local stroke = Instance.new("UIStroke")
		stroke.Color = THEME.good
		stroke.Thickness = 1.2
		stroke.Transparency = 0.35
		stroke.Parent = bar

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = bar

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.Parent = bar

		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.LayoutOrder = 1
		dot.Size = UDim2.fromOffset(8, 8)
		dot.BackgroundColor3 = THEME.good
		dot.BorderSizePixel = 0
		dot.Parent = bar
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = dot

		local function mkLabel(order, size, bold, color)
			local lbl = Instance.new("TextLabel")
			lbl.LayoutOrder = order
			lbl.AutomaticSize = Enum.AutomaticSize.X
			lbl.Size = UDim2.fromOffset(0, 28)
			lbl.BackgroundTransparency = 1
			lbl.BorderSizePixel = 0
			lbl.TextSize = size
			lbl.TextColor3 = color or THEME.text
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextYAlignment = Enum.TextYAlignment.Center
			lbl.Text = ""
			if FONT then
				lbl.FontFace = bold and FONT.bold or FONT.medium
			else
				lbl.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
			end
			lbl.Parent = bar
			return lbl
		end

		local valueLbl = mkLabel(2, 13, true, THEME.good)
		local sep1 = mkLabel(3, 12, false, Color3.fromRGB(78, 86, 102))
		sep1.Text = "|"
		local rateLbl = mkLabel(4, 12, false, THEME.dim)
		local sep2 = mkLabel(5, 12, false, Color3.fromRGB(78, 86, 102))
		sep2.Text = "|"
		local sellLbl = mkLabel(6, 12, false, THEME.text)

		st.Gui = gui
		st.Bar = bar
		st.Dot = dot
		st.Stroke = stroke
		st.ValueLabel = valueLbl
		st.RateLabel = rateLbl
		st.SellLabel = sellLbl

		if Mainfunction.mountHiddenGui then
			Mainfunction.mountHiddenGui(gui)
		else
			local ok = pcall(function()
				gui.Parent = type(gethui) == "function" and gethui() or CoreGui
			end)
			if not ok or not gui.Parent then
				gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
			end
		end
	end

	local function bindPollutionValue(pol)
		if not pol or not st.HudEnabled then
			return
		end
		table.insert(st.HudConnections, pol:GetPropertyChangedSignal("Value"):Connect(function()
			updateTopBar(false)
		end))
		table.insert(st.HudConnections, pol:GetAttributeChangedSignal("DisplayedFactor"):Connect(function()
			updateTopBar(false)
		end))
		table.insert(st.HudConnections, pol:GetAttributeChangedSignal("Max"):Connect(function()
			updateTopBar(false)
		end))
		updateTopBar(true)
	end

	local mod = {}

	function mod.SetEnabled(enabled)
		enabled = enabled == true
		if st.Enabled == enabled then
			return
		end
		st.Enabled = enabled
		if not enabled then
			disconnectList(st.Connections)
			restoreAllVisuals()
			return
		end

		-- 1) 隱藏 Lighting 內的汙染大氣霧氣與汙染色調濾鏡
		for _, child in ipairs(Lighting:GetChildren()) do
			suppressLightingObj(child)
		end
		table.insert(st.Connections, Lighting.ChildAdded:Connect(suppressLightingObj))

		-- 2) 隱藏 PlayerGui.VisualEffects.Pollution（Noise / Dither / Bar / Vignette）
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			watchVisualEffects(pg:FindFirstChild("VisualEffects"))
			table.insert(st.Connections, pg.ChildAdded:Connect(function(child)
				if child.Name == "VisualEffects" then
					watchVisualEffects(child)
				end
			end))
		end
	end

	local function destroyHud()
		if st.TickThread then
			pcall(task.cancel, st.TickThread)
			st.TickThread = nil
		end
		disconnectList(st.HudConnections)
		table.clear(st.Samples)
		st.LastSampleAt = 0
		if st.Gui then
			pcall(function() st.Gui:Destroy() end)
		end
		st.Gui, st.Bar, st.Dot, st.Stroke = nil, nil, nil, nil
		st.ValueLabel, st.RateLabel, st.SellLabel = nil, nil, nil
	end

	-- 螢幕最上方的即時汙染值／每小時變化率／售價倍率
	function mod.SetHud(enabled)
		enabled = enabled == true
		if st.HudEnabled == enabled then
			return
		end
		st.HudEnabled = enabled
		if not enabled then
			destroyHud()
			return
		end

		createGui()
		local pol = ReplicatedStorage:FindFirstChild("Pollution")
		if pol then
			bindPollutionValue(pol)
		else
			updateTopBar(false)
			table.insert(st.HudConnections, ReplicatedStorage.ChildAdded:Connect(function(child)
				if child.Name == "Pollution" then
					bindPollutionValue(child)
				end
			end))
		end

		-- 低頻定時補採樣，確保汙染停滯時變化率也能即時歸零
		st.TickThread = task.spawn(function()
			while true do
				task.wait(1)
				updateTopBar(true)
			end
		end)
	end

	function mod.Cleanup()
		mod.SetEnabled(false)
		mod.SetHud(false)
	end

	Mainfunction.PollutionClean = mod
end

-- ═══════════════════════════════════════════════════════════════
--  C3.5 停止風機轉動（工具頁一鍵開關，降低低階手機／電腦負擔）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupWindStop()
	-- 建物屬性 Name → 遊戲迴圈每次 PivotTo 的轉動部位
	local SPINNER = {
		WindTurbine1 = "Blade",
		WindTurbine2 = "Rotator",
		["3TurbineWind"] = "Rotator",
		WindTurbine3 = "Rotor",
		WindTurbine4 = "Rotor",
	}
	local SWAPS_PER_FRAME = 8

	local st = {
		Enabled = false,
		Count = 0,
		Records = {},
		Connections = {},
		Queue = {},
		Worker = nil,
	}
	Scripttable.WindStop = st

	local function disconnectList(list)
		for _, conn in ipairs(list) do
			conn:Disconnect()
		end
		table.clear(list)
	end

	-- 原葉片移出場景後，遊戲迴圈仍轉動它，但不再觸發渲染與空間更新；原位放一份靜止複本
	local function swap(model, rec)
		if st.Records[model] ~= rec or rec.still or rec.spinner.Parent ~= model then
			return
		end
		local still = rec.spinner:Clone()
		if not still then
			return
		end
		disconnectList(rec.conns)
		rec.still = still
		rec.spinner.Parent = nil
		still.Parent = model
		st.Count = st.Count + 1
	end

	local function enqueue(model, rec)
		if rec.queued then
			return
		end
		rec.queued = true
		table.insert(st.Queue, { model = model, rec = rec })
		if st.Worker then
			return
		end
		-- 分批處理，避免數百台風機同一幀複製造成卡頓；延後執行可避開 PivotTo 進行到一半的狀態
		st.Worker = task.defer(function()
			while #st.Queue > 0 do
				for _ = 1, math.min(SWAPS_PER_FRAME, #st.Queue) do
					local job = table.remove(st.Queue)
					swap(job.model, job.rec)
				end
				task.wait()
			end
			st.Worker = nil
		end)
	end

	local function track(model)
		local spinnerName = SPINNER[model:GetAttribute("Name")]
		if not spinnerName or st.Records[model] then
			return
		end
		local spinner = model:WaitForChild(spinnerName, 15)
		if not spinner or not st.Enabled or st.Records[model] or not model.Parent then
			return
		end
		local rec = { spinner = spinner, still = nil, queued = false, conns = {} }
		st.Records[model] = rec

		-- 必須等葉片真的轉動才替換：動畫模組載入時才抓取葉片，太早替換會讓它抓到複本
		local function watch(inst)
			if inst:IsA("BasePart") then
				table.insert(rec.conns, inst:GetPropertyChangedSignal("CFrame"):Connect(function()
					enqueue(model, rec)
				end))
			end
		end
		watch(spinner)
		for _, inst in ipairs(spinner:GetDescendants()) do
			watch(inst)
		end
		table.insert(rec.conns, spinner.DescendantAdded:Connect(watch))
	end

	local function forget(model)
		local rec = st.Records[model]
		if not rec then
			return
		end
		disconnectList(rec.conns)
		st.Records[model] = nil
		if rec.still then
			st.Count = st.Count - 1
		end
	end

	local mod = {}

	function mod.SetEnabled(enabled)
		enabled = enabled == true
		if st.Enabled == enabled then
			return
		end
		if not enabled then
			mod.Cleanup()
			return
		end
		local plots = workspace:FindFirstChild("Plots")
		local power = plots and plots:FindFirstChild("Power")
		if not power then
			warn("[停止風機轉動] 找不到 workspace.Plots.Power，無法啟用")
			return
		end
		st.Enabled = true
		table.insert(st.Connections, power.ChildAdded:Connect(track))
		table.insert(st.Connections, power.ChildRemoved:Connect(forget))
		for _, model in ipairs(power:GetChildren()) do
			task.spawn(track, model)
		end
	end

	function mod.Cleanup()
		st.Enabled = false
		disconnectList(st.Connections)
		if st.Worker then
			task.cancel(st.Worker)
			st.Worker = nil
		end
		table.clear(st.Queue)
		for model, rec in pairs(st.Records) do
			disconnectList(rec.conns)
			if rec.still then
				rec.still:Destroy()
				if model.Parent then
					rec.spinner.Parent = model
				end
			end
		end
		table.clear(st.Records)
		st.Count = 0
	end

	Mainfunction.WindStop = mod
end

-- ═══════════════════════════════════════════════════════════════
--  C4. 管線與電線自動化核心模組（幾何 / 世界掃描 / 配方復用）
--  整合自 Industrialist管線電線自動化.lua，採三大表格統一架構
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupPipeWireCore()
	local ReplicatedStorage = Gametable.Services.ReplicatedStorage
	local PlacementSystem = ReplicatedStorage:WaitForChild("PlacementSystem")
	local Buildings = PlacementSystem:WaitForChild("Buildings")

	local Const = {
		GROUND_Y = Gametable.Const.GROUND_Y,
		ACTION_DELAY = 0.12,
		SEARCH_MARGIN = 60,
		TURN_COST = 1,
		AVOID_COST = 6,
		CROSS_COST = 3, -- 換成交叉管的代價（以節數計），繞更遠才划算時才會交叉
		TAP_COST = 2, -- 從既有管中段分接，要拆一節重放
		OUTPUT_RAY_RANGE = 8,
		LARGE_TYPE = "Large Pipe",
		CROSSINGS = { PipeIntersection = true, FluidPipeIntersection = true, FluidPipeAndItemIntersection = true },
		FAMILIES = {
			item = {
				{ "ShortPipe", "PipeTurn", "PipeJunction", "PipeSection" },
				{ "ShortPipe2", "PipeTurn2", "PipeJunction2", "PipeSection2" },
			},
			fluid = {
				{ "ShortFluidPipe", "FluidPipeTurn", "FluidPipeJunction", "FluidPipeSection" },
				{ "ShortFluidPipe2", "FluidPipeTurn2", "FluidPipeJunction2", "FluidPipeSection2" },
			},
			long = {
				item = { "Pipe2", "LongPipe2" },
				fluid = { "FluidPipe2", "LongFluidPipe2" },
			},
			large = { "LargeFluidPipe", "ShortLargeFluidPipe", "LargeFluidPipeTurn", "LargeFluidPipeJunction", "LargeFluidPipeSection" },
		},
	}

	local DX = { [0] = 1, [1] = 0, [2] = -1, [3] = 0 }
	local DZ = { [0] = 0, [1] = 1, [2] = 0, [3] = -1 }

	local Geo = { DX = DX, DZ = DZ }

	function Geo.opposite(dir)
		return (dir + 2) % 4
	end

	function Geo.cellKey(x, z)
		return (x + 4096) * 8192 + (z + 4096)
	end

	function Geo.faceKey(x, z, dir)
		return Geo.cellKey(x, z) * 4 + dir
	end

	function Geo.flatDistance(a, b)
		return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
	end

	function Geo.rectOf(cf, size)
		local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		return {
			x = cf.X, z = cf.Z,
			hx = (math.abs(r00) * size.X + math.abs(r01) * size.Y + math.abs(r02) * size.Z) / 2,
			hy = (math.abs(r10) * size.X + math.abs(r11) * size.Y + math.abs(r12) * size.Z) / 2,
			hz = (math.abs(r20) * size.X + math.abs(r21) * size.Y + math.abs(r22) * size.Z) / 2,
		}
	end

	function Geo.facesOf(ray, base)
		local faces = {}
		local function add(dir, crosses, lateral)
			if crosses and lateral then
				local x = dir % 2 == 0 and math.round(base.x + DX[dir] * base.hx) or math.round(ray.x)
				local z = dir % 2 == 1 and math.round(base.z + DZ[dir] * base.hz) or math.round(ray.z)
				table.insert(faces, { x = x, z = z, dir = dir })
			end
		end
		local alongZ, alongX = math.abs(ray.z - base.z) < base.hz, math.abs(ray.x - base.x) < base.hx
		add(0, ray.x + ray.hx > base.x + base.hx - 0.06, alongZ)
		add(1, ray.z + ray.hz > base.z + base.hz - 0.06, alongX)
		add(2, ray.x - ray.hx < base.x - base.hx + 0.06, alongZ)
		add(3, ray.z - ray.hz < base.z - base.hz + 0.06, alongX)
		return faces
	end

	function Geo.eachCell(x, z, hx, hz, visit)
		for cx = math.floor((x - hx + 0.1) / 2) * 2 + 1, x + hx - 0.1, 2 do
			for cz = math.floor((z - hz + 0.1) / 2) * 2 + 1, z + hz - 0.1, 2 do
				visit(cx, cz)
			end
		end
	end

	function Geo.readGeometry(model, transform)
		local bases, rays, nodes = {}, {}, {}
		local main
		for _, part in ipairs(model:GetChildren()) do
			if part:IsA("BasePart") then
				if part.Name == "Base" or part.Name == "Raycast" then
					local rect = Geo.rectOf(transform(part.CFrame), part.Size)
					if part.Name == "Raycast" then
						table.insert(rays, rect)
					else
						table.insert(bases, rect)
						if not main or rect.hx * rect.hz > main.hx * main.hz then
							main = rect
						end
					end
				elseif part:GetAttribute("IsPipeNode") ~= nil then
					local position = transform(part.CFrame).Position
					table.insert(nodes, {
						part = part, name = part.Name, position = position,
						pipe = part:GetAttribute("IsPipeNode") == true,
						input = part:GetAttribute("Input") == true,
						output = part:GetAttribute("Output") == true,
						liquid = part:GetAttribute("IsLiquid") == true,
						type = part:GetAttribute("Type"),
						large = part:GetAttribute("Type") == Const.LARGE_TYPE,
						tip = part:GetAttribute("Tip") or "",
						faces = {},
					})
				end
			end
		end

		if main then
			local function flat(ray, node)
				return math.sqrt((ray.x - node.position.X) ^ 2 + (ray.z - node.position.Z) ^ 2)
			end
			local function attach(node, ray)
				if node.output and flat(ray, node) > Const.OUTPUT_RAY_RANGE then
					return
				end
				for _, face in ipairs(Geo.facesOf(ray, main)) do
					table.insert(node.faces, face)
				end
			end
			for _, ray in ipairs(rays) do
				local best, bestDistance
				for _, node in ipairs(nodes) do
					if node.pipe and node.large == (ray.hy > 1) then
						local distance = flat(ray, node)
						if not best or distance < bestDistance then
							best, bestDistance = node, distance
						end
					end
				end
				if best then
					attach(best, ray)
				end
			end
			for _, node in ipairs(nodes) do
				if node.pipe and #node.faces == 0 then
					local best, bestDistance
					for _, ray in ipairs(rays) do
						local distance = flat(ray, node)
						if node.large == (ray.hy > 1) and (not best or distance < bestDistance) then
							best, bestDistance = ray, distance
						end
					end
					if best then
						attach(node, best)
					end
				end
			end
		end
		-- 大型儲槽的接點是大管，Raycast 卻是小管尺寸：改用底座四邊上寬度放得下大管的位置
		for _, node in ipairs(main and nodes or {}) do
			if node.large and not node.input and not node.output and #node.faces == 0 and #rays > 2 then
				for dir = 0, 3 do
					local span = (dir % 2 == 0 and main.hz or main.hx) - 2
					for offset = -span, span, 2 do
						local x = dir % 2 == 0 and main.x + DX[dir] * main.hx or main.x + offset
						local z = dir % 2 == 1 and main.z + DZ[dir] * main.hz or main.z + offset
						table.insert(node.faces, { x = math.round(x), z = math.round(z), dir = dir })
					end
				end
			end
		end
		return { bases = bases, main = main, nodes = nodes }
	end

	local World = {}
	local function identity(cf)
		return cf
	end

	function World.folders()
		local list = {}
		local plots = workspace:FindFirstChild("Plots")
		for _, folder in ipairs(plots and plots:GetChildren() or {}) do
			if folder:IsA("Folder") and folder.Name ~= "PipeConnectionDecoration" then
				table.insert(list, folder)
			end
		end
		return list
	end

	function World.modelOf(part)
		local plots = workspace:FindFirstChild("Plots")
		local current = part
		while current and current.Parent and current.Parent.Parent ~= plots do
			current = current.Parent
		end
		if plots and current and current.Parent and current:IsA("Model") and current:GetAttribute("Name") then
			return current
		end
		return nil
	end

	-- 交叉管的兩個通道各走一軸，哪個走哪軸由實際連線決定；沒接過就隨意分配
	function World.orientCrossing(model)
		local main = model.main
		local x, z = math.round(main.x), math.round(main.z)
		local function axisOf(node)
			for _, list in ipairs({ node.incoming, node.outgoing }) do
				for _, other in ipairs(list) do
					local rect = other.model.main
					if rect then
						return math.abs(rect.z - z) < rect.hz and 0 or 1
					end
				end
			end
			return nil
		end
		local first, second = model.nodes[1], model.nodes[2]
		local other = axisOf(second)
		local axis = axisOf(first) or other and 1 - other or 0
		for node, along in pairs({ [first] = axis, [second] = 1 - axis }) do
			node.faces = {}
			for _, dir in ipairs({ along, along + 2 }) do
				table.insert(node.faces, { x = x + DX[dir], z = z + DZ[dir], dir = dir })
			end
		end
	end

	function World.scan()
		local scan = { models = {}, byInstance = {}, blocked = {} }
		for _, folder in ipairs(World.folders()) do
			for _, object in ipairs(folder:GetChildren()) do
				local name = object:GetAttribute("Name")
				if name and object:IsA("Model") then
					local geometry = Geo.readGeometry(object, identity)
					local model = {
						id = object.Name, name = name, instance = object, isPipe = folder.Name == "Pipes",
						nodes = geometry.nodes, main = geometry.main, ports = {},
					}
					for _, node in ipairs(model.nodes) do
						node.model, node.outgoing, node.incoming = model, {}, {}
						model.ports[node.name] = node
					end
					for _, base in ipairs(geometry.bases) do
						Geo.eachCell(base.x, base.z, base.hx, base.hz, function(x, z)
							scan.blocked[Geo.cellKey(x, z)] = true
						end)
					end
					scan.models[model.id] = model
					scan.byInstance[object] = model
				end
			end
		end
		for _, model in pairs(scan.models) do
			for _, node in ipairs(model.nodes) do
				for _, arrow in ipairs(node.part:GetChildren()) do
					local id, port = string.match(arrow.Name, "^ArrowBody(%d+)(.+)$")
					local target = id and scan.models[id] and scan.models[id].ports[port]
					if target then
						table.insert(node.outgoing, target)
						table.insert(target.incoming, node)
					end
				end
			end
		end
		for _, model in pairs(scan.models) do
			if Const.CROSSINGS[model.name] and #model.nodes == 2 and model.main then
				World.orientCrossing(model)
			end
		end
		return scan
	end

	local Recipes = { byMachine = {} }

	-- 直接復用主程式 Game.loadIsolated() 載入的 raw 資料，避免重複 require 全建物 Shop 模組
	function Recipes.loadFromRaw(raw)
		if type(raw) ~= "table" or type(raw.machines) ~= "table" then
			return false
		end
		local items = raw.items or {}
		local result = {}
		for _, machine in ipairs(raw.machines) do
			if type(machine.recipes) == "table" and #machine.recipes > 0 then
				local entry = { input = {}, output = {} }
				local function collect(list, target)
					for _, pair in ipairs(list or {}) do
						local name = tostring(pair[1])
						local info = items[name]
						target[name] = (info and info.liquid == true) and "fluid" or "item"
					end
				end
				for _, recipe in ipairs(machine.recipes) do
					collect(recipe.inputs, entry.input)
					collect(recipe.outputs, entry.output)
				end
				result[machine.name] = entry
			end
		end
		Recipes.byMachine = result
		return true
	end

	function Recipes.loadIsolated()
		local done, ok, value = false, false, nil
		task.spawn(function()
			ok, value = pcall(function()
				local liquidByName = {}
				for _, item in pairs(require(ReplicatedStorage.Modules.Enums.Items)) do
					if type(item) == "table" and type(item.DisplayName) == "string" then
						liquidByName[item.DisplayName] = item.IsLiquid == true
					end
				end
				local result = {}
				for _, category in ipairs(Buildings:GetChildren()) do
					for _, template in ipairs(category:GetChildren()) do
						local shopModule = template:FindFirstChild("Shop")
						local sok, shop = false, nil
						if shopModule then
							sok, shop = pcall(require, shopModule)
						end
						if sok and type(shop) == "table" and type(shop.recipes) == "table" and #shop.recipes > 0 then
							local entry = { input = {}, output = {} }
							local function collect(list, target)
								for _, pair in ipairs(list or {}) do
									local name = type(pair[1]) == "table" and pair[1].DisplayName or tostring(pair[1])
									target[name] = liquidByName[name] == true and "fluid" or "item"
								end
							end
							for _, recipe in ipairs(shop.recipes) do
								collect(recipe.Ingredients, entry.input)
								collect(recipe.Production, entry.output)
							end
							result[template.Name] = entry
						end
					end
				end
				return result
			end)
			done = true
		end)
		while not done do
			task.wait()
		end
		if ok and type(value) == "table" then
			Recipes.byMachine = value
		end
	end

	function Recipes.itemsOf(node)
		local entry = Recipes.byMachine[node.model.name]
		local side = entry and (node.output and entry.output or entry.input)
		if not side then
			return nil
		end
		local kind = node.liquid and "fluid" or "item"
		local siblings = 0
		for _, other in ipairs(node.model.nodes) do
			if other.pipe and other.output == node.output and other.liquid == node.liquid then
				siblings += 1
			end
		end
		local all, named, free = {}, {}, {}
		for name, itemKind in pairs(side) do
			if itemKind == kind then
				all[name] = true
				local base = string.lower((string.gsub(name, "%s*%b()", "")))
				local takenByOther = false
				for _, other in ipairs(node.model.nodes) do
					if other.pipe and other.output == node.output and string.find(string.lower(other.tip), base, 1, true) then
						if other == node then
							named[name] = true
						else
							takenByOther = true
						end
					end
				end
				if not takenByOther then
					free[name] = true
				end
			end
		end
		if siblings > 1 and next(named) then
			return named
		elseif siblings > 1 and next(free) then
			return free
		end
		return next(all) and all or nil
	end

	Scripttable.PipeWireAuto = {
		Const = Const,
		PlacementSystem = PlacementSystem,
		Buildings = Buildings,
		Geo = Geo,
		World = World,
		Recipes = Recipes,
		State = {
			alive = true,
			busy = false,
			cancel = false,
			tier = 1,
			retier = false,
			shared = true,
			placed = {},
			restores = {},
			connections = {},
			page = "pipe",
			undoArmed = false,
		},
	}
end

-- ═══════════════════════════════════════════════════════════════
--  C5. 管線與電線自動化引擎（流向修正 / 尋路接管 / 等級替換 / 全連接接電 / 執行器）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupPipeWireEngine()
	local PW = Scripttable.PipeWireAuto
	local Const = PW.Const
	local PlacementSystem = PW.PlacementSystem
	local Buildings = PW.Buildings
	local Geo = PW.Geo
	local World = PW.World
	local Recipes = PW.Recipes
	local State = PW.State

	local DX, DZ = Geo.DX, Geo.DZ
	local opposite, cellKey, faceKey = Geo.opposite, Geo.cellKey, Geo.faceKey
	local flatDistance, eachCell, readGeometry = Geo.flatDistance, Geo.eachCell, Geo.readGeometry

	local Flow = {}
	local Planner = {}
	local Wiring = {}
	local Executor = {}

	-- ── 1) 流向檢測與反轉（Flow） ──
	do
		function Flow.graph(scan, routes)
			local graph = { edges = {}, vertices = {}, order = {} }
			local function vertex(ref)
				local entry = graph.vertices[ref]
				if not entry then
					entry = { ref = ref, edges = {}, sources = {}, sinks = {} }
					graph.vertices[ref] = entry
					table.insert(graph.order, entry)
				end
				return entry
			end
			local function join(from, to, link)
				local fromPipe, toPipe = not from.model or from.model.isPipe, not to.model or to.model.isPipe
				if fromPipe and toPipe then
					local edge = { from = vertex(from), to = vertex(to), link = link }
					table.insert(graph.edges, edge)
					table.insert(edge.from.edges, edge)
					table.insert(edge.to.edges, edge)
				elseif toPipe then
					table.insert(vertex(to).sources, from)
				elseif fromPipe then
					table.insert(vertex(from).sinks, to)
				end
			end
			for _, model in pairs(scan.models) do
				for _, node in ipairs(model.nodes) do
					if node.pipe then
						for _, target in ipairs(node.outgoing) do
							join(node, target, nil)
						end
					end
				end
			end
			for _, route in ipairs(routes) do
				for _, link in ipairs(route.links) do
					join(link.from.node or link.from, link.to.node or link.to, link)
				end
			end
			return graph
		end

		local function reach(start, mode, skip)
			local seen, queue, head = { [start] = true }, { start }, 1
			while head <= #queue do
				local current = queue[head]
				head += 1
				for _, edge in ipairs(current.edges) do
					if edge ~= skip then
						local other
						if edge.from == current and mode ~= "backward" then
							other = edge.to
						elseif edge.to == current and mode ~= "forward" then
							other = edge.from
						end
						if other and not seen[other] then
							seen[other] = true
							table.insert(queue, other)
						end
					end
				end
			end
			return seen, queue
		end

		local function flip(edge)
			edge.from, edge.to = edge.to, edge.from
			edge.flipped = not edge.flipped
		end

		local function countEnds(queue)
			local sources, sinks = 0, 0
			for _, entry in ipairs(queue) do
				sources += #entry.sources
				sinks += #entry.sinks
			end
			return sources, sinks
		end

		function Flow.orient(graph)
			for _, edge in ipairs(graph.edges) do
				local seen, queue = reach(edge.from, "any", edge)
				if not seen[edge.to] then
					local _, far = reach(edge.to, "any", edge)
					local nearSources, nearSinks = countEnds(queue)
					local farSources, farSinks = countEnds(far)
					local forward = (nearSources > 0 and nearSinks == 0 and farSinks > 0) or (farSinks > 0 and farSources == 0 and nearSources > 0)
					local backward = (farSources > 0 and farSinks == 0 and nearSinks > 0) or (nearSinks > 0 and nearSources == 0 and farSources > 0)
					edge.fixed = forward or backward
					if backward and not forward then
						flip(edge)
					end
				end
			end
			local changed, rounds = true, 0
			while changed and rounds < 20 do
				changed, rounds = false, rounds + 1
				for _, entry in ipairs(graph.order) do
					local incoming, outgoing, free = 0, 0, nil
					for _, edge in ipairs(entry.edges) do
						if edge.to == entry then
							incoming += 1
						else
							outgoing += 1
						end
						if not edge.fixed and not edge.tried then
							free = free or edge
						end
					end
					local blocked = incoming > 1 and outgoing == 0 and #entry.sinks == 0
					local dry = outgoing > 1 and incoming == 0 and #entry.sources == 0
					if free and (blocked or dry) then
						free.tried = true
						flip(free)
						changed = true
					end
				end
			end
		end

		function Flow.freeFaces(node)
			local used = {}
			for _, list in ipairs({ node.incoming, node.outgoing }) do
				for _, other in ipairs(list) do
					for _, face in ipairs(other.faces) do
						used[faceKey(face.x, face.z, opposite(face.dir))] = true
					end
				end
			end
			local faces = {}
			for _, face in ipairs(node.faces) do
				if not used[faceKey(face.x, face.z, face.dir)] then
					table.insert(faces, face)
				end
			end
			return faces
		end

		local function without(list, value)
			local index = table.find(list, value)
			if index then
				table.remove(list, index)
			end
		end

		function Flow.apply(graph, reversals)
			for _, edge in ipairs(graph.edges) do
				if edge.flipped then
					local from, to = edge.from.ref, edge.to.ref
					if edge.link then
						local link = edge.link
						link.from, link.to = link.to, link.from
						if link.from.sx then
							link.from.out = opposite(link.from.out)
						end
					else
						without(to.outgoing, from)
						without(from.incoming, to)
						table.insert(from.outgoing, to)
						table.insert(to.incoming, from)
						local cancelled = false
						for index, reversal in ipairs(reversals) do
							if reversal.from == to and reversal.to == from then
								table.remove(reversals, index)
								cancelled = true
								break
							end
						end
						if not cancelled then
							table.insert(reversals, { from = from, to = to })
						end
					end
					edge.flipped = false
				end
			end
		end

		local function sharesItem(source, sink)
			local a, b = Recipes.itemsOf(source), Recipes.itemsOf(sink)
			if not a or not b then
				return true
			end
			for name in pairs(a) do
				if b[name] then
					return true
				end
			end
			return false
		end

		function Flow.inspect(graph)
			local result = { loops = {}, dead = {}, dry = {} }
			for _, entry in ipairs(graph.order) do
				if #entry.sources > 0 then
					local _, downstream = reach(entry, "forward")
					for _, source in ipairs(entry.sources) do
						local usable, own = false, false
						for _, reached in ipairs(downstream) do
							for _, sink in ipairs(reached.sinks) do
								if sink.model ~= source.model then
									usable = true
								elseif #source.outgoing > 1 or not sharesItem(source, sink) then
									own = true
								else
									usable = true
								end
							end
						end
						if own and not usable and #source.outgoing > 1 then
							table.insert(result.loops, { from = source, to = entry.ref })
						elseif not usable then
							table.insert(result.dead, source)
						end
					end
				end
				if #entry.sinks > 0 then
					local _, upstream = reach(entry, "backward")
					if countEnds(upstream) == 0 then
						for _, sink in ipairs(entry.sinks) do
							table.insert(result.dry, sink)
						end
					end
				end
			end
			return result
		end

		function Flow.scope(graph, selected)
			if not selected then
				return graph
			end
			local keep = {}
			local function chosen(node)
				return node.model ~= nil and selected[node.model.instance] == true
			end
			for _, entry in ipairs(graph.order) do
				if keep[entry] == nil then
					local _, queue = reach(entry, "any")
					local hit = false
					for _, member in ipairs(queue) do
						hit = hit or chosen(member.ref)
						for _, list in ipairs({ member.sources, member.sinks }) do
							for _, node in ipairs(list) do
								hit = hit or chosen(node)
							end
						end
					end
					for _, member in ipairs(queue) do
						keep[member] = hit
					end
				end
			end
			local scoped = { edges = {}, vertices = graph.vertices, order = {} }
			for _, entry in ipairs(graph.order) do
				if keep[entry] then
					table.insert(scoped.order, entry)
				end
			end
			for _, edge in ipairs(graph.edges) do
				if keep[edge.from] then
					table.insert(scoped.edges, edge)
				end
			end
			return scoped
		end

		function Flow.fix(scan, routes, selected, reversals)
			local graph = Flow.scope(Flow.graph(scan, routes), selected)
			Flow.orient(graph)
			Flow.apply(graph, reversals)
			return graph
		end
	end

	-- ── 2) 配對、管件模板與尋路（Planner） ──
	do
		local MAX_GAP = 32
		local MAX_GAP_WORKING = 20
		local MAX_SHARE_LENGTH = 48
		local MAX_OUTSIDE = 80 -- 選取範圍外的既有管線，最遠找到這個距離
		local MAX_STUB = 4 -- 支管最多幾格
		local MAX_TRUNK_SPACING = 14 -- 主幹平均每個接口最多攤幾格
		local freeFaces = Flow.freeFaces

		-- 可以拆開重放的小管：名稱 → 等級
		local smallTier = {}
		for _, kind in ipairs({ "item", "fluid" }) do
			for tier, names in ipairs(Const.FAMILIES[kind]) do
				for _, name in ipairs(names) do
					smallTier[name] = tier
				end
			end
			for _, name in ipairs(Const.FAMILIES.long[kind]) do
				smallTier[name] = 2
			end
		end

		-- 本次規劃的狀態：格子上的新管、格子上的既有小管、被拆開的既有管
		local draft

		local function isLocked(name)
			local template = Buildings.Pipes:FindFirstChild(name)
			return template ~= nil and template:GetAttribute("ResearchLocked") == true
		end

		local function crossingName(a, b)
			return a ~= b and "FluidPipeAndItemIntersection" or a and "FluidPipeIntersection" or "PipeIntersection"
		end

		-- 長時間規劃時讓出畫面
		local function breathe()
			if os.clock() - draft.slice > 0.012 then
				task.wait()
				draft.slice = os.clock()
			end
		end

		local function isSmallPipe(model)
			return model.isPipe and #model.nodes == 1 and smallTier[model.name] ~= nil and model.main ~= nil
		end

		local function isStorage(node)
			return node.pipe and not node.input and not node.output and not node.model.isPipe and #node.faces > 2
		end

		local function faceOfPiece(piece, dir)
			return { x = piece.x + DX[dir] * piece.sx / 2, z = piece.z + DZ[dir] * piece.sz / 2, dir = dir }
		end

		local function hasTwin(node, isFed)
			for _, other in ipairs(node.model.nodes) do
				if other ~= node and other.pipe and other.input and other.liquid == node.liquid
					and node.tip ~= "" and other.tip == node.tip and isFed(other) then
					return true
				end
			end
			return false
		end

		local function rootOf(group)
			while group.parent do
				group = group.parent
			end
			return group
		end

		local function mergeItems(a, b)
			if a == false then
				return b
			elseif b == false then
				return a
			elseif a == nil or b == nil then
				return nil
			end
			local all = table.clone(a)
			for name in pairs(b) do
				all[name] = true
			end
			return all
		end

		function Planner.groups(scan, selected)
			local list, groupOf, channels = {}, {}, {}
			local function newGroup(node)
				local group = {
					id = tonumber(node.model.id) or 0, members = {}, faces = {}, supply = false, demand = false,
					items = false, needs = false, machines = {}, liquid = node.liquid, type = node.type, large = node.large,
					picked = selected == nil, version = 0, pieces = {}, links = {}, joined = {}, sources = {},
					surplus = 0, makers = {}, feeds = {},
				}
				table.insert(list, group)
				return group
			end
			local function addPort(group, node, asOutput)
				groupOf[node] = group
				group.machines[node.model] = true
				group.picked = group.picked or (selected ~= nil and selected[node.model.instance] == true)
				if asOutput then
					group.supply, group.items = true, mergeItems(group.items, Recipes.itemsOf(node))
					group.surplus += 1
					group.makers[node.model] = true
				else
					group.demand, group.needs = true, mergeItems(group.needs, Recipes.itemsOf(node))
					group.surplus -= 1
					group.feeds[node.model] = true
				end
			end
			-- 既有小管沒有開口的側面也能接：接上時把那一節拆成三通／四通
			local function addTaps(group, node)
				local model = node.model
				if not isSmallPipe(model) then
					return
				end
				local taken = {}
				for _, face in ipairs(node.faces) do
					taken[faceKey(face.x, face.z, face.dir)] = true
				end
				local main = model.main
				eachCell(main.x, main.z, main.hx, main.hz, function(x, z)
					for dir = 0, 3 do
						local inner = (dir % 2 == 0 and main.hx or main.hz) > 1.5
						local face = { x = x + DX[dir], z = z + DZ[dir], dir = dir }
						if not inner and not taken[faceKey(face.x, face.z, dir)] then
							table.insert(group.faces, { face = face, node = node, machine = false, tap = true })
						end
					end
				end)
			end
			local function addFaces(group, node, faces)
				for _, face in ipairs(faces) do
					table.insert(group.faces, { face = face, node = node, machine = not node.model.isPipe })
				end
			end

			-- 儲槽只有一個接點、四周都能接，拆成「進」與「出」兩邊：產出接進儲槽，需求從儲槽接出
			-- 兩邊都不主動找對象，由產出或需求來接；沒選取時，空儲槽只收不送
			local function addStorage(node, idle)
				local contents = false
				for _, other in ipairs(node.incoming) do
					local feeder = groupOf[other]
					contents = mergeItems(contents, feeder and (feeder.items or nil) or Recipes.itemsOf(other))
				end
				contents = contents or nil
				local storage = { node = node, idle = idle, contents = contents, givers = {}, takers = {}, picked = selected ~= nil and selected[node.model.instance] == true }
				-- 已經由儲槽供料、或送料進儲槽的機器
				for _, link in ipairs({ { node.incoming, storage.givers, "makers" }, { node.outgoing, storage.takers, "feeds" } }) do
					for _, other in ipairs(link[1]) do
						if other.model.isPipe then
							for machine in pairs(groupOf[other] and groupOf[other][link[3]] or {}) do
								link[2][machine] = true
							end
						else
							link[2][other.model] = true
						end
					end
				end
				local function side(asOutput)
					local group = newGroup(node)
					group.passive, group.storage = true, storage
					group.picked = group.picked or storage.picked
					group.supply, group.demand = asOutput, not asOutput
					if asOutput then
						group.items, group.drawn, group.makers[node.model] = contents, true, true
					else
						group.needs, group.filled, group.feeds[node.model] = contents, true, true
					end
					group.unknown = not contents and not idle
					table.insert(group.members, node)
					addFaces(group, node, freeFaces(node))
					return group
				end
				storage.inlet = side(false)
				if not idle or selected then
					storage.outlet = side(true)
					storage.inlet.mate, storage.outlet.mate = storage.outlet, storage.inlet
				end
				table.insert(draft.storages, storage)
			end

			local ordered = {}
			for _, model in pairs(scan.models) do
				table.insert(ordered, model)
				channels[model] = { [true] = 0, [false] = 0 }
				for _, node in ipairs(model.nodes) do
					if node.pipe then
						channels[model][node.large] += 1
					end
				end
			end
			table.sort(ordered, function(a, b)
				return (tonumber(a.id) or 0) < (tonumber(b.id) or 0)
			end)

			for _, model in ipairs(ordered) do
				for _, start in ipairs(model.isPipe and model.nodes or {}) do
					if start.pipe and not groupOf[start] then
						local group, queue, head = newGroup(start), { start }, 1
						groupOf[start] = group
						while head <= #queue do
							local node = queue[head]
							head += 1
							table.insert(group.members, node)
							group.picked = group.picked or (selected ~= nil and selected[node.model.instance] == true)
							if channels[node.model][node.large] == 1 or Const.CROSSINGS[node.model.name] then
								addFaces(group, node, freeFaces(node))
								addTaps(group, node)
							end
							for _, side in ipairs({ { node.incoming, true }, { node.outgoing, false } }) do
								for _, other in ipairs(side[1]) do
									if not other.model.isPipe then
										if groupOf[other] ~= group then
											addPort(group, other, side[2])
											if side[2] then
												addFaces(group, other, freeFaces(other))
											end
										end
									elseif not groupOf[other] then
										groupOf[other] = group
										table.insert(queue, other)
									end
								end
							end
						end
					end
				end
			end

			for _, model in ipairs(ordered) do
				for _, node in ipairs(model.isPipe and {} or model.nodes) do
					local idle = node.pipe and #node.incoming == 0 and #node.outgoing == 0 and #node.faces > 0
					local wanted = node.output or (node.input and not hasTwin(node, function(other)
						return #other.incoming > 0
					end)) or (not node.input and selected ~= nil)
					if isStorage(node) then
						addStorage(node, idle)
					elseif idle and wanted then
						local group = newGroup(node)
						table.insert(group.members, node)
						addPort(group, node, node.output)
						addFaces(group, node, node.faces)
					end
				end
			end
			return list, groupOf
		end

		local function sharedItem(items, needs, anyItem)
			if items and needs then
				for name in pairs(items) do
					if needs[name] then
						return true
					end
				end
				return false
			end
			return anyItem or items ~= nil or needs ~= nil
		end

		-- 機器的產物接回供應自己的那條線
		local function feedsItself(a, b)
			for machine in pairs(a.makers) do
				if b.feeds[machine] then
					return true
				end
			end
			return false
		end

		local function compatible(a, b, anyItem)
			if a.liquid ~= b.liquid or a.type ~= b.type then
				return false
			end
			-- 兩邊都已知在送什麼、又完全不同時不可併管，以免混料
			if a.items and b.items and not sharedItem(a.items, b.items, false) then
				return false
			end
			-- 沒選取時，不知道裝什麼的儲槽不自動接
			if not anyItem and (a.unknown or b.unknown) then
				return false
			end
			return (not (a.supply and b.demand) or sharedItem(a.items, b.needs, anyItem))
				and (not (b.supply and a.demand) or sharedItem(b.items, a.needs, anyItem))
		end

		local function isBroken(group)
			return group.supply ~= group.demand and not group.passive
		end

		local function gapBetween(a, b)
			local best = math.huge
			for _, fa in ipairs(a) do
				for _, fb in ipairs(b) do
					best = math.min(best, math.abs(fa.face.x - fb.face.x) + math.abs(fa.face.z - fb.face.z))
				end
			end
			return best
		end

		local function facingGap(a, b, width)
			local dx, dz = b.x - a.x, b.z - a.z
			local forward = dx * DX[a.dir] + dz * DZ[a.dir]
			local sideways = math.abs(dx * DZ[a.dir]) + math.abs(dz * DX[a.dir])
			if b.dir == opposite(a.dir) then
				return sideways == 0 and forward >= 0 and forward or nil
			end
			local half = width / 2
			local sameCell = a.x + DX[a.dir] * half == b.x + DX[b.dir] * half and a.z + DZ[a.dir] * half == b.z + DZ[b.dir] * half
			return sameCell and a.dir ~= b.dir and width or nil
		end

		function Planner.catalog(names)
			local catalog = { width = 0, lengths = {}, entries = {} }
			for _, name in ipairs(names) do
				local template = Buildings.Pipes:FindFirstChild(name)
				if not template then
					error("找不到管件模板：" .. name, 0)
				end
				local pivot = template:GetPivot()
				local entry = {
					template = template, name = name,
					directional = template:GetAttribute("FORWARDPIPE") == true,
					price = tonumber(template:GetAttribute("Price")) or 0,
					turns = {},
				}
				for turn = 0, 3 do
					local rotation = CFrame.Angles(0, turn * math.pi / 2, 0)
					local geometry = readGeometry(template, function(cf)
						return rotation * pivot:ToObjectSpace(cf)
					end)
					local main, mask = geometry.main, 0
					for _, node in ipairs(geometry.nodes) do
						for _, face in ipairs(node.faces) do
							mask = bit32.bor(mask, bit32.lshift(1, face.dir))
						end
					end
					local front = rotation.LookVector
					local out = math.abs(front.X) > 0.5 and (front.X > 0 and 0 or 2) or (front.Z > 0 and 1 or 3)
					entry.turns[turn] = { out = out, mask = mask, x = main.x, z = main.z, sx = math.round(main.hx * 2), sz = math.round(main.hz * 2) }
				end
				local first = entry.turns[0]
				catalog.width = math.max(catalog.width, first.sx, first.sz)
				table.insert(catalog.entries, entry)
			end
			for _, entry in ipairs(catalog.entries) do
				for _, shape in pairs(entry.turns) do
					if shape.mask == 5 then
						catalog.lengths[shape.sx] = true
					end
				end
			end
			return catalog
		end

		local function pickTemplate(catalog, piece)
			local mask = 0
			for dir in pairs(piece.faces) do
				mask = bit32.bor(mask, bit32.lshift(1, dir))
			end
			local best, bestTurn, bestShape
			for _, entry in ipairs(catalog.entries) do
				for turn = 0, 3 do
					local shape = entry.turns[turn]
					if shape.mask == mask and shape.sx == piece.sx and shape.sz == piece.sz then
						if not entry.directional or shape.out == piece.out then
							return entry, turn, shape
						end
						best, bestTurn, bestShape = best or entry, bestTurn or turn, bestShape or shape
					end
				end
			end
			return best, bestTurn, bestShape
		end

		local function heapPush(heap, cost, value)
			local index = #heap + 1
			heap[index] = { cost, value }
			while index > 1 do
				local parent = index // 2
				if heap[parent][1] <= heap[index][1] then
					break
				end
				heap[parent], heap[index] = heap[index], heap[parent]
				index = parent
			end
		end

		local function heapPop(heap)
			local top, last = heap[1], table.remove(heap)
			if #heap > 0 then
				heap[1] = last
				local index = 1
				while true do
					local child = index * 2
					if child > #heap then
						break
					end
					if child < #heap and heap[child + 1][1] < heap[child][1] then
						child += 1
					end
					if heap[index][1] <= heap[child][1] then
						break
					end
					heap[index], heap[child] = heap[child], heap[index]
					index = child
				end
			end
			return top[2]
		end

		-- 這一格若是方向垂直的直管，傳回可改成交叉管的對象
		local function crossTarget(x, z, dir, liquid)
			local key = cellKey(x, z)
			local piece, node = draft.pieceAt[key], draft.nodeAt[key]
			local other
			if piece then
				local straight = piece.faces[(dir + 1) % 4] and piece.faces[(dir + 3) % 4] and not piece.faces[dir] and not piece.faces[opposite(dir)]
				if not straight or piece.cross or piece.crossOf then
					return nil
				end
				other = piece.liquid
			elseif node then
				local a, b = node.faces[1], node.faces[2]
				if #node.faces ~= 2 or a.dir ~= opposite(b.dir) or a.dir % 2 == dir % 2 then
					return nil
				end
				other = node.liquid
			else
				-- 既有交叉管還空著的通道可以直接穿過
				local idle = draft.idleAt[key] and draft.idleAt[key][dir % 2]
				return idle and idle.liquid == liquid and { idle = idle } or nil
			end
			local name = crossingName(other, liquid)
			if draft.crossing[name] == nil then
				draft.crossing[name] = Buildings.Pipes:FindFirstChild(name) ~= nil and not isLocked(name)
			end
			return draft.crossing[name] and { piece = piece, node = node } or nil
		end

		local function findPath(starts, goals, catalog, blocked, avoid, limit, crossLiquid)
			local goalMap = {}
			local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
			local gx1, gx2, gz1, gz2 = math.huge, -math.huge, math.huge, -math.huge
			for _, goal in ipairs(goals) do
				local face = goal.face
				local key = faceKey(face.x, face.z, opposite(face.dir))
				if not goalMap[key] or goalMap[key].tap then
					goalMap[key] = goal
				end
				gx1, gx2 = math.min(gx1, face.x), math.max(gx2, face.x)
				gz1, gz2 = math.min(gz1, face.z), math.max(gz2, face.z)
			end
			minX, maxX, minZ, maxZ = gx1, gx2, gz1, gz2
			for _, start in ipairs(starts) do
				minX, maxX = math.min(minX, start.face.x), math.max(maxX, start.face.x)
				minZ, maxZ = math.min(minZ, start.face.z), math.max(maxZ, start.face.z)
			end
			minX, maxX = minX - Const.SEARCH_MARGIN, maxX + Const.SEARCH_MARGIN
			minZ, maxZ = minZ - Const.SEARCH_MARGIN, maxZ + Const.SEARCH_MARGIN

			local width, longest = catalog.width, 0
			for length in pairs(catalog.lengths) do
				longest = math.max(longest, length)
			end
			local function estimate(x, z)
				return (math.max(gx1 - x, 0, x - gx2) + math.max(gz1 - z, 0, z - gz2)) / math.max(longest, width)
			end

			local function areaCost(x, z, hx, hz)
				local extra, free = 0, x - hx >= minX and x + hx <= maxX and z - hz >= minZ and z + hz <= maxZ
				if free then
					eachCell(x, z, hx, hz, function(cx, cz)
						local key = cellKey(cx, cz)
						if blocked[key] then
							free = false
						elseif avoid[key] then
							extra = Const.AVOID_COST
						end
					end)
				end
				return free and extra or nil
			end

			local heap, best, closed = {}, {}, {}
			for _, start in ipairs(starts) do
				local face = start.face
				local key = faceKey(face.x, face.z, face.dir)
				local cost = start.tap and Const.TAP_COST or 0
				if not best[key] or cost < best[key] then
					best[key] = cost
					heapPush(heap, cost + estimate(face.x, face.z), { key = key, x = face.x, z = face.z, dir = face.dir, cost = cost, length = 0, start = start })
				end
			end

			while #heap > 0 do
				local state = heapPop(heap)
				breathe()
				if not closed[state.key] then
					closed[state.key] = true
					local goal = goalMap[state.key]
					if goal then
						local pieces, cursor = {}, state
						while cursor.piece do
							table.insert(pieces, 1, cursor.piece)
							cursor = cursor.from
						end
						return pieces, cursor.start, goal
					end
					local dir = state.dir
					local function step(length, outDir)
						local walked = state.length + length
						if walked + math.max(gx1 - state.x, 0, state.x - gx2) + math.max(gz1 - state.z, 0, state.z - gz2) - length > limit then
							return
						end
						local cx, cz = state.x + DX[dir] * length / 2, state.z + DZ[dir] * length / 2
						local alongX = dir % 2 == 0
						local sx, sz = alongX and length or width, alongX and width or length
						local extra = areaCost(cx, cz, sx / 2, sz / 2)
						local over
						if not extra and crossLiquid ~= nil and outDir == dir and length == 2 and width == 2 then
							over = crossTarget(cx, cz, dir, crossLiquid)
							extra = over and (over.idle and 0 or Const.CROSS_COST)
						end
						if not extra then
							return
						end
						local x, z = cx + DX[outDir] * length / 2, cz + DZ[outDir] * length / 2
						local key = faceKey(x, z, outDir)
						local cost = state.cost + 1 + extra + (outDir ~= dir and Const.TURN_COST or 0)
							+ (goalMap[key] and goalMap[key].tap and Const.TAP_COST or 0)
						if not closed[key] and (not best[key] or cost < best[key]) then
							best[key] = cost
							heapPush(heap, cost + estimate(x, z), {
								key = key, x = x, z = z, dir = outDir, cost = cost, length = walked, from = state,
								piece = { x = cx, z = cz, sx = sx, sz = sz, out = outDir, over = over, faces = { [opposite(dir)] = true, [outDir] = true } },
							})
						end
					end
					for length in pairs(catalog.lengths) do
						step(length, dir)
					end
					step(width, (dir + 1) % 4)
					step(width, (dir + 3) % 4)
				end
			end
			return nil
		end

		local function openFaces(piece)
			local list = {}
			if piece.sx == piece.sz and not piece.cross and not piece.crossOf then
				for dir = 0, 3 do
					if not piece.faces[dir] then
						table.insert(list, { face = faceOfPiece(piece, dir), piece = piece })
					end
				end
			end
			return list
		end

		local function pathLength(path)
			local total = 0
			for _, piece in ipairs(path) do
				total += math.max(piece.sx, piece.sz)
			end
			return total
		end

		-- 把一節既有管拆成一格一格的新管，原本的連線改記成規劃連線
		local function splitNode(node)
			if node.split then
				return
			end
			local model = node.model
			local main, group = model.main, rootOf(draft.groupOf[node])
			local record = {
				node = node, template = Buildings.Pipes:FindFirstChild(model.name), cframe = model.instance:GetPivot(),
				incoming = table.clone(node.incoming), outgoing = table.clone(node.outgoing),
			}
			local names = Const.FAMILIES[node.liquid and "fluid" or "item"][smallTier[model.name]]
			local pieces = {}
			eachCell(main.x, main.z, main.hx, main.hz, function(x, z)
				local piece = { x = x, z = z, sx = 2, sz = 2, out = 0, faces = {}, origins = { record }, liquid = node.liquid, catalog = draft.catalog(names) }
				if main.hx > 1.5 then
					piece.faces[0], piece.faces[2] = true, true
				elseif main.hz > 1.5 then
					piece.faces[1], piece.faces[3] = true, true
				else
					for _, face in ipairs(node.faces) do
						piece.faces[face.dir] = true
					end
				end
				table.insert(pieces, piece)
				table.insert(group.pieces, piece)
				draft.pieceAt[cellKey(x, z)], draft.nodeAt[cellKey(x, z)] = piece, nil
			end)
			node.split = pieces

			local forward = 0
			local function attach(other, incoming)
				local touching = {}
				for _, sibling in ipairs(other.model.nodes) do
					for _, face in ipairs(sibling.faces) do
						touching[faceKey(face.x, face.z, opposite(face.dir))] = face
					end
				end
				local best, bestFace, bestDistance
				for _, piece in ipairs(pieces) do
					for dir in pairs(piece.faces) do
						local face = faceOfPiece(piece, dir)
						local match = touching[faceKey(face.x, face.z, dir)]
						local distance = match and -1 or math.sqrt((face.x - other.position.X) ^ 2 + (face.z - other.position.Z) ^ 2)
						if not best or distance < bestDistance then
							best, bestFace, bestDistance = piece, match or { x = face.x, z = face.z, dir = opposite(dir) }, distance
						end
					end
				end
				local ref = { node = other, model = other.model, face = bestFace }
				table.insert(group.links, incoming and { from = ref, to = best } or { from = best, to = ref })
				local list = incoming and other.outgoing or other.incoming
				local index = table.find(list, node)
				if index then
					table.remove(list, index)
				end
				if #pieces > 1 then
					forward += (best == pieces[1]) == incoming and 1 or -1
				end
			end
			for _, other in ipairs(record.incoming) do
				attach(other, true)
			end
			for _, other in ipairs(record.outgoing) do
				attach(other, false)
			end
			for index = 2, #pieces do
				local first, second = pieces[index - 1], pieces[index]
				table.insert(group.links, forward >= 0 and { from = first, to = second } or { from = second, to = first })
			end
			table.clear(node.incoming)
			table.clear(node.outgoing)
			draft.scan.models[model.id], draft.scan.byInstance[model.instance] = nil, nil
			table.insert(draft.removed, record)
		end

		-- 連線端點若指向已拆開的管，改指向實際相接的那一格
		local function resolveRef(ref)
			if not ref.node or not ref.node.split then
				return ref
			end
			local best, bestDistance
			for _, piece in ipairs(ref.node.split) do
				for dir in pairs(piece.faces) do
					local face = faceOfPiece(piece, dir)
					local distance = math.abs(face.x - ref.face.x) + math.abs(face.z - ref.face.z) + (dir == ref.face.dir and 0 or 0.5)
					if not best or distance < bestDistance then
						best, bestDistance = piece, distance
					end
				end
			end
			return best
		end

		-- 規劃途中被拆開、接走或改成交叉的開口要先更新
		local function liveFaces(list)
			local live = {}
			for _, entry in ipairs(list) do
				if entry.tap and entry.node.split then
					entry.tap, entry.piece = nil, draft.pieceAt[cellKey(entry.face.x - DX[entry.face.dir], entry.face.z - DZ[entry.face.dir])]
				end
				local piece = entry.piece
				if not piece or not (piece.cross or piece.crossOf or piece.faces[entry.face.dir]) then
					table.insert(live, entry)
				end
			end
			return live
		end

		local function mergeGroups(a, b, path, start, goal, blocked, catalog)
			for _, piece in ipairs(path) do
				if piece.over and not piece.over.idle then
					if piece.over.node then
						splitNode(piece.over.node)
					end
					local host = draft.pieceAt[cellKey(piece.x, piece.z)]
					host.cross, piece.crossOf = piece, host
					draft.crossings += 1
				end
			end
			for _, entry in ipairs({ start, goal }) do
				if entry.tap then
					splitNode(entry.node)
					entry.tap, entry.piece = nil, draft.pieceAt[cellKey(entry.face.x - DX[entry.face.dir], entry.face.z - DZ[entry.face.dir])]
				end
			end
			local function refOf(entry)
				return entry.piece or { node = entry.node, model = entry.node.model, face = entry.face }
			end
			local first, last = refOf(start), refOf(goal)
			for _, list in ipairs({ "members", "pieces", "links", "sources" }) do
				for _, value in ipairs(b[list]) do
					table.insert(a[list], value)
				end
			end
			for _, map in ipairs({ "joined", "machines", "makers", "feeds" }) do
				for key, value in pairs(b[map]) do
					a[map][key] = value
				end
			end
			for _, ref in ipairs({ first, last }) do
				if ref.node then
					a.joined[ref] = true
				end
			end
			if first.node then
				table.insert(a.sources, first)
			end

			local function link(from, to)
				local reversed = (to.node and to.node.output) or (from.node and from.node.input)
				table.insert(a.links, reversed and { from = to, to = from } or { from = from, to = to })
			end
			local previous = first
			for _, piece in ipairs(path) do
				local idle = piece.over and piece.over.idle
				if idle then
					local entry, exit = faceOfPiece(piece, opposite(piece.out)), faceOfPiece(piece, piece.out)
					link(previous, { node = idle, model = idle.model, face = entry })
					previous = { node = idle, model = idle.model, face = exit }
					draft.idleAt[cellKey(piece.x, piece.z)][piece.out % 2] = nil
					table.insert(a.members, idle)
					draft.groupOf[idle].parent = a
					continue
				end
				piece.liquid, piece.catalog = a.liquid, catalog
				if not piece.crossOf then
					eachCell(piece.x, piece.z, piece.sx / 2, piece.sz / 2, function(x, z)
						blocked[cellKey(x, z)] = true
					end)
					if piece.sx == 2 and piece.sz == 2 then
						draft.pieceAt[cellKey(piece.x, piece.z)] = piece
					end
				end
				table.insert(a.pieces, piece)
				link(previous, piece)
				previous = piece
			end
			link(previous, last)
			for _, entry in ipairs({ start, goal }) do
				if entry.piece then
					entry.piece.faces[entry.face.dir] = true
				end
			end

			local faces = {}
			for _, list in ipairs({ a.faces, b.faces }) do
				for _, entry in ipairs(list) do
					local used = entry == start or entry == goal
					for _, ref in ipairs({ start, goal }) do
						used = used or (entry.machine and entry.node == ref.node and entry.node.input)
					end
					if not used and not entry.piece and not (entry.tap and entry.node.split) then
						table.insert(faces, entry)
					end
				end
			end
			for _, piece in ipairs(a.pieces) do
				for _, entry in ipairs(openFaces(piece)) do
					table.insert(faces, entry)
				end
			end
			a.faces = faces
			if b.supply then
				a.items, a.supply = mergeItems(a.items, b.items), true
			end
			if b.demand then
				a.needs, a.demand = mergeItems(a.needs, b.needs), true
			end
			a.surplus += b.surplus
			a.picked = a.picked or b.picked
			a.passive = nil
			a.drawn, a.filled = a.drawn or b.drawn, a.filled or b.filled
			-- 儲槽一邊接上後，另一邊就知道裡面裝什麼
			for _, side in ipairs({ a, b }) do
				local mate = side.mate
				if mate then
					side.mate = nil
					if mate.supply and mate.items == nil then
						mate.items = a.items or nil
					elseif mate.demand and mate.needs == nil then
						mate.needs = a.needs or nil
					end
					mate.version += 1
				end
			end
			a.fresh = true
			a.version += 1
			b.parent = a
		end

		local function pipeFaces(group, withTaps, withStorage)
			local list = {}
			for _, entry in ipairs(group.faces) do
				if withStorage and entry.machine and isStorage(entry.node) or not entry.machine and (withTaps or not entry.tap) then
					table.insert(list, entry)
				end
			end
			return list
		end

		function Planner.closeGaps(groups, catalogOf, blocked, anyItem)
			local gaps, partners = {}, {}
			for i, a in ipairs(groups) do
				for j = i + 1, #groups do
					local b = groups[j]
					if a.picked and b.picked and compatible(a, b, anyItem) then
						local best
						for _, fa in ipairs(pipeFaces(a)) do
							for _, fb in ipairs(pipeFaces(b)) do
								local gap = facingGap(fa.face, fb.face, catalogOf(a).width)
								local working = a.supply and a.demand and b.supply and b.demand
								-- 兩邊各自都通時，沒有選取就只補一節的缺口，避免把平行的獨立產線併在一起
								local reach = not working and MAX_GAP or anyItem and MAX_GAP_WORKING or 2
								local fits = gap and gap <= reach and (gap > 0 or not working)
								if fits and (not best or gap < best.gap) then
									local path = findPath({ fa }, { fb }, catalogOf(a), blocked, {}, gap)
									if path and pathLength(path) <= gap then
										best = { a = a, b = b, fa = fa, fb = fb, gap = gap }
									end
								end
							end
						end
						if best then
							table.insert(gaps, best)
							partners[a], partners[b] = (partners[a] or 0) + 1, (partners[b] or 0) + 1
						end
					end
				end
			end
			table.sort(gaps, function(x, y)
				return x.gap < y.gap
			end)
			local function leans(entry)
				local incoming, outgoing = #entry.node.incoming, #entry.node.outgoing
				return (incoming > 0 and outgoing == 0) and 1 or (outgoing > 0 and incoming == 0) and -1 or 0
			end
			for _, gap in ipairs(gaps) do
				local a, b = rootOf(gap.a), rootOf(gap.b)
				local useful = (gap.a.supply or gap.a.demand or partners[gap.a] > 1) and (gap.b.supply or gap.b.demand or partners[gap.b] > 1)
				-- 已經通的線不必去接沒用到的殘管
				local function idleWith(x, y)
					return not x.supply and not x.demand and y.supply and y.demand
				end
				if not anyItem and (idleWith(gap.a, gap.b) or idleWith(gap.b, gap.a)) then
					useful = false
				end
				if a ~= b and useful and compatible(a, b, anyItem) then
					local fa, fb = gap.fa, gap.fb
					local lean = (gap.a.supply and 1 or 0) - (gap.a.demand and 1 or 0) - (gap.b.supply and 1 or 0) + (gap.b.demand and 1 or 0)
					if lean == 0 then
						lean = leans(fa) - leans(fb)
					end
					if lean < 0 then
						a, b, fa, fb = b, a, fb, fa
					end
					local goals = { fb }
					local starts = { fa }
					for _, entry in ipairs(a.faces) do
						if entry.piece then
							table.insert(starts, entry)
						end
					end
					for _, entry in ipairs(b.faces) do
						if entry.piece then
							table.insert(goals, entry)
						end
					end
					local path, start, goal = findPath(starts, goals, catalogOf(a), blocked, {}, gap.gap)
					if path and start and goal then
						mergeGroups(a, b, path, start, goal, blocked, catalogOf(a))
					end
				end
			end
		end

		function Planner.connectBroken(groups, catalogOf, blocked, anyItem)
			local cache, hopeless, lonely = {}, {}, {}
			local outside, direct = false, false
			-- 從儲槽取料的機器，產物不送回同一個儲槽（含已通往儲槽的管線），以免混料
			local function recirculates(from, to)
				for _, storage in ipairs(draft.storages) do
					local model = storage.node.model
					local inlet, outlet = rootOf(storage.inlet), storage.outlet and rootOf(storage.outlet)
					if to.feeds[model] then
						for machine in pairs(from.makers) do
							if storage.takers[machine] or outlet and outlet.feeds[machine] then
								return true
							end
						end
					end
					if from.makers[model] then
						for machine in pairs(to.feeds) do
							if storage.givers[machine] or inlet.makers[machine] then
								return true
							end
						end
					end
				end
				return false
			end
			-- 已在使用的儲槽只收同種機器的產物，或確定完全同料的產物：多配方機器的產物清單重疊不代表實際同料
			local function contaminates(from, to)
				for _, storage in ipairs(draft.storages) do
					if not storage.idle and from.items and to.feeds[storage.node.model] and not from.makers[storage.node.model] then
						local sameKind = false
						for machine in pairs(from.makers) do
							for giver in pairs(storage.givers) do
								sameKind = sameKind or giver.name == machine.name
							end
						end
						local certain = storage.contents ~= nil
						for name in pairs(storage.contents or {}) do
							certain = certain and from.items[name] == true
						end
						if not sameKind and not certain then
							return true
						end
					end
				end
				return false
			end
			-- 選取範圍內有合用的儲槽時，產出與需求不直接相連，改經過儲槽
			local function viaStorage(from, to)
				if direct or not anyItem or from.drawn or to.filled then
					return false
				end
				for _, storage in ipairs(draft.storages) do
					local node, outlet = storage.node, storage.outlet
					if storage.picked and outlet and node.liquid == from.liquid and node.type == from.type
						and (storage.idle or from.items and outlet.items)
						and not recirculates(from, rootOf(storage.inlet)) and not contaminates(from, rootOf(storage.inlet)) and not recirculates(rootOf(outlet), to)
						and sharedItem(from.items or nil, outlet.items, true) and sharedItem(outlet.items or from.items or nil, to.needs or nil, true) then
						return true
					end
				end
				return false
			end
			-- 已無人來接的儲槽改為主動找對象：沒接過的先接上供應，多個儲槽再一起併入需求端
			local function wakeStorages(roots)
				local woke = false
				for _, storage in ipairs(draft.storages) do
					local inlet, outlet = storage.inlet, storage.outlet
					if storage.picked and storage.idle and inlet.passive and not inlet.parent and not (outlet and (outlet.parent or outlet.fresh)) then
						inlet.passive, woke = nil, true
					elseif storage.picked and storage.idle and outlet and outlet.passive and not outlet.parent and (inlet.parent or inlet.fresh) then
						for _, other in ipairs(roots) do
							if other.drawn and other.demand and other ~= outlet and compatible(outlet, other, anyItem) then
								outlet.passive, woke = nil, true
								break
							end
						end
					end
				end
				return woke
			end
			-- 選取範圍外只接已知送什麼、而且相同的既有管線
			local function reachable(a, b)
				if a.picked and b.picked then
					return compatible(a, b, anyItem)
				end
				return (b.items ~= nil or b.needs ~= nil) and compatible(a, b, false) and gapBetween(a.faces, b.faces) <= MAX_OUTSIDE
			end
			local function bestFor(roots)
				local pairsList = {}
				for _, a in ipairs(roots) do
					if a.picked and isBroken(a) then
						local any = false
						for _, b in ipairs(roots) do
							local complement = a.supply and b.demand or a.demand and b.supply
							if complement and a ~= b then
								local from, to = a.supply and a or b, a.supply and b or a
								complement = not viaStorage(from, to) and not recirculates(from, to) and not contaminates(from, to)
							end
							local sameMachine = false
							for machine in pairs(isBroken(b) and a.machines or {}) do
								sameMachine = sameMachine or b.machines[machine] == true
							end
							sameMachine = sameMachine or feedsItself(a, b) or feedsItself(b, a)
							if a ~= b and complement and not sameMachine and not (a.demand and isBroken(b)) and reachable(a, b) then
								any = true
								local from, to = a.supply and a or b, a.supply and b or a
								local starts, goals = from.faces, (to.passive or isBroken(a) and isBroken(b)) and to.faces or a.supply and pipeFaces(to, true, true) or to.faces
								local known = cache[from] and cache[from][to]
								if known and known.from == from.version and known.to == to.version then
									if known.length then
										table.insert(pairsList, { from, to, starts, goals, known.gap, known.length })
									end
								elseif #starts > 0 and #goals > 0 then
									local gap = gapBetween(starts, goals)
									table.insert(pairsList, { from, to, starts, goals, gap, gap })
								end
							elseif a ~= b and complement and a.demand and isBroken(b) and not sameMachine and reachable(a, b) then
								any = true
							end
						end
						lonely[a] = not any
					end
				end
				for _, pair in ipairs(pairsList) do
					local direct = (pair[1].passive or isBroken(pair[1])) and (pair[2].passive or isBroken(pair[2]))
					pair[7] = direct and 0 or 1
					pair[8] = direct and pair[6] or pair[6] * 2 + 6
				end
				table.sort(pairsList, function(x, y)
					if x[8] ~= y[8] then
						return x[8] < y[8]
					end
					return x[1].id < y[1].id
				end)
				local best
				for _, pair in ipairs(pairsList) do
					if best and pair[8] >= best.cost then
						break
					end
					local from, to = pair[1], pair[2]
					local avoid = {}
					for _, other in ipairs(roots) do
						if other ~= from and other ~= to and isBroken(other) then
							for _, entry in ipairs(other.faces) do
								if entry.machine then
									avoid[cellKey(entry.face.x + DX[entry.face.dir], entry.face.z + DZ[entry.face.dir])] = true
								end
							end
						end
					end
					local limit = pair[5] * 1.6 + 32
					local path, start, goal = findPath(liveFaces(pair[3]), liveFaces(pair[4]), catalogOf(from), blocked, avoid, limit, from.liquid)
					local length = path and pathLength(path) or nil
					cache[from] = cache[from] or {}
					cache[from][to] = { from = from.version, to = to.version, length = length, gap = pair[5] }
					if path and length then
						local cost = pair[7] == 0 and length or length * 2 + 6
						if not best or cost < best.cost then
							best = { from = from, to = to, path = path, start = start, goal = goal, cost = cost }
						end
					end
				end
				return best
			end
			while true do
				local roots = {}
				for _, group in ipairs(groups) do
					if not group.parent and (group.picked or outside and not isBroken(group)) then
						table.insert(roots, group)
					end
				end
				local best = bestFor(roots)
				if not best and anyItem and not direct then
					direct = true
					continue
				end
				if not best and wakeStorages(roots) then
					continue
				end
				if not best and anyItem and not outside then
					-- 選取範圍內都配完了，剩下的再找附近既有的同料管線
					outside = true
					continue
				end
				if not best then
					for _, group in ipairs(roots) do
						local storage = group.storage
						local settled = storage and (rootOf(storage.inlet).fresh or storage.outlet and rootOf(storage.outlet).fresh)
						if group.picked and isBroken(group) and not settled and #group.faces > 0 then
							table.insert(lonely[group] and hopeless or cache, group)
						end
					end
					break
				end
				mergeGroups(best.from, best.to, best.path, best.start, best.goal, blocked, catalogOf(best.from))
			end
			local failed = {}
			for _, group in ipairs(cache) do
				table.insert(failed, group)
			end
			return failed, hopeless
		end

		-- 把同料的機器接口分組；兩邊配方都已知又相容的產出與需求算同一組
		local function portClusters(groups)
			local classes, order = {}, {}
			local hasStorage = false
			for _, storage in ipairs(draft.storages) do
				hasStorage = hasStorage or storage.picked
			end
			for _, group in ipairs(groups) do
				local node = group.members[1]
				if group.picked and not group.parent and not group.passive and not group.large and node and not node.model.isPipe then
					local key = node.model.name .. "|" .. node.name
					if not classes[key] then
						classes[key] = { machine = node.model.name, sample = group, list = {} }
						table.insert(order, classes[key])
					end
					table.insert(classes[key].list, group)
				end
			end
			for i, a in ipairs(order) do
				for j = i + 1, #order do
					local b = order[j]
					local from, to = a.sample, b.sample
					if from.demand then
						from, to = to, from
					end
					if a.machine ~= b.machine and from.supply and to.demand and from.items and to.needs and compatible(from, to, false) and not hasStorage then
						local first, second = rootOf(a), rootOf(b)
						if first ~= second then
							second.parent = first
							for _, group in ipairs(second.list) do
								table.insert(first.list, group)
							end
						end
					end
				end
			end
			local clusters = {}
			for _, class in ipairs(order) do
				if not class.parent and #class.list >= 3 then
					table.insert(clusters, class.list)
				end
			end
			return clusters
		end

		-- 找一條直線主幹，讓最多接口能用短支管直接接上
		local function bestTrunk(cluster, blocked, liquid)
			local lines = {}
			local function passable(x, z, dir)
				return not blocked[cellKey(x, z)] or crossTarget(x, z, dir, liquid) ~= nil
			end
			for _, group in ipairs(cluster) do
				for _, entry in ipairs(group.parent and {} or group.faces) do
					local face = entry.face
					local x, z = face.x + DX[face.dir], face.z + DZ[face.dir]
					for length = 0, MAX_STUB - 1 do
						local cx, cz = x + DX[face.dir] * 2 * length, z + DZ[face.dir] * 2 * length
						if not blocked[cellKey(cx, cz)] then
							local alongX = face.dir % 2 == 1
							local id = (alongX and "x" or "z") .. (alongX and cz or cx)
							lines[id] = lines[id] or { alongX = alongX, at = alongX and cz or cx, ports = {} }
							local ports = lines[id].ports
							if not ports[group] or ports[group].length > length then
								ports[group] = { group = group, entry = entry, length = length, at = alongX and cx or cz }
							end
						elseif not passable(cx, cz, face.dir) then
							break
						end
					end
				end
			end
			local best
			local function consider(line, run, cost)
				if #run < 3 or cost / #run > MAX_TRUNK_SPACING then
					return
				end
				if not best or #run > #best.run or #run == #best.run and cost < best.cost then
					best = { line = line, run = run, cost = cost }
				end
			end
			for _, line in pairs(lines) do
				breathe()
				local ports = {}
				for _, port in pairs(line.ports) do
					table.insert(ports, port)
				end
				table.sort(ports, function(a, b)
					if a.at ~= b.at then
						return a.at < b.at
					end
					return a.group.id < b.group.id
				end)
				local run, cost = {}, 0
				for _, port in ipairs(ports) do
					local previous = run[#run]
					if previous then
						local open = port.at - previous.at <= MAX_TRUNK_SPACING * 4
							and not (port.at == previous.at and port.entry.face.dir == previous.entry.face.dir)
						for at = previous.at + 2, port.at - 2, 2 do
							if not open then
								break
							end
							open = passable(line.alongX and at or line.at, line.alongX and line.at or at, line.alongX and 0 or 1)
						end
						if open then
							cost += (port.at - previous.at) / 2
						else
							consider(line, run, cost)
							run, cost = {}, 0
						end
					end
					table.insert(run, port)
					cost += port.length
				end
				consider(line, run, cost)
			end
			return best
		end

		-- 沿指定格子鋪一段管
		local function layCells(cells, startDir, goalFace, liquid, blocked)
			local path, dir = {}, startDir
			for index, cell in ipairs(cells) do
				local following = cells[index + 1]
				local out = opposite(goalFace.dir)
				if following then
					local dx, dz = following[1] - cell[1], following[2] - cell[2]
					out = dx > 0 and 0 or dx < 0 and 2 or dz > 0 and 1 or 3
				end
				local over
				if blocked[cellKey(cell[1], cell[2])] then
					over = out == dir and crossTarget(cell[1], cell[2], dir, liquid) or nil
					if not over then
						return nil
					end
				end
				table.insert(path, { x = cell[1], z = cell[2], sx = 2, sz = 2, out = out, over = over, faces = { [opposite(dir)] = true, [out] = true } })
				dir = out
			end
			return path
		end

		function Planner.trunks(groups, catalogOf, blocked)
			for _, cluster in ipairs(portClusters(groups)) do
				local liquid = cluster[1].liquid
				while true do
					local trunk = bestTrunk(cluster, blocked, liquid)
					if not trunk then
						break
					end
					local line = trunk.line
					local function cellAt(at)
						return line.alongX and { at, line.at } or { line.at, at }
					end
					-- 從主幹往接口走的支管格子（不含主幹那一格）
					local function stub(port)
						local cells, face = {}, port.entry.face
						for length = port.length - 1, 0, -1 do
							table.insert(cells, { face.x + DX[face.dir] * (1 + 2 * length), face.z + DZ[face.dir] * (1 + 2 * length) })
						end
						return cells
					end
					local laid = false
					local previous = trunk.run[1]
					for index = 2, #trunk.run do
						local port = trunk.run[index]
						local from, to = rootOf(previous.group), rootOf(port.group)
						local cells, start = {}, nil
						if index == 2 then
							start = previous.entry
							local back = stub(previous)
							for i = #back, 1, -1 do
								table.insert(cells, back[i])
							end
							table.insert(cells, cellAt(previous.at))
						else
							local corner = cellAt(previous.at)
							local piece = draft.pieceAt[cellKey(corner[1], corner[2])]
							local dir = port.at > previous.at and (line.alongX and 0 or 1) or opposite(port.entry.face.dir)
							start = { face = faceOfPiece(piece, dir), piece = piece }
						end
						for at = previous.at + 2, port.at, 2 do
							table.insert(cells, cellAt(at))
						end
						for _, cell in ipairs(stub(port)) do
							table.insert(cells, cell)
						end
						local path = layCells(cells, start.face.dir, port.entry.face, liquid, blocked)
						if not path or from == to then
							break
						end
						mergeGroups(from, to, path, start, port.entry, blocked, catalogOf(from))
						laid, previous = true, port
					end
					if not laid then
						break
					end
				end
			end
		end

		-- 同料的新管網併成一條共用管，產量才能互相支援；由近到遠逐一相連
		function Planner.share(groups, catalogOf, blocked)
			local function overlap(a, b)
				return a and b and sharedItem(a, b, false) or (a == nil and b == nil)
			end
			local rejected = {}
			while true do
				local options = {}
				for i, a in ipairs(groups) do
					for j = i + 1, #groups do
						local b = groups[j]
						if a.fresh and b.fresh and not a.parent and not b.parent and a.supply and a.demand and b.supply and b.demand
							and not feedsItself(a, b) and not feedsItself(b, a) and compatible(a, b, false) and overlap(a.items, b.items) and overlap(a.needs, b.needs) then
							local from, to = a, b
							if b.surplus > a.surplus then
								from, to = b, a
							end
							local starts, goals = liveFaces(from.faces), liveFaces(pipeFaces(to, true))
							if #goals == 0 then
								from, to = to, from
								starts, goals = liveFaces(from.faces), liveFaces(pipeFaces(to, true))
							end
							local id = string.format("%d:%d:%d:%d", i, a.version, j, b.version)
							if #starts > 0 and #goals > 0 and not rejected[id] then
								table.insert(options, { from = from, to = to, starts = starts, goals = goals, gap = gapBetween(starts, goals), id = id })
							end
						end
					end
				end
				table.sort(options, function(x, y)
					return x.gap < y.gap
				end)
				local joined = false
				for _, option in ipairs(options) do
					if option.gap > MAX_SHARE_LENGTH then
						break
					end
					local catalog = catalogOf(option.from)
					local path, start, goal = findPath(option.starts, option.goals, catalog, blocked, {}, MAX_SHARE_LENGTH, option.from.liquid)
					if path and start and goal then
						mergeGroups(option.from, option.to, path, start, goal, blocked, catalog)
						joined = true
						break
					end
					rejected[option.id] = true
				end
				if not joined then
					return
				end
			end
		end

		local function directionOf(link)
			local from, to = link.from, link.to
			if from.node and from.face then
				return from.face.dir
			elseif to.node and to.face then
				return opposite(to.face.dir)
			end
			local a, b = from.node and { x = from.node.position.X, z = from.node.position.Z } or from, to.node and { x = to.node.position.X, z = to.node.position.Z } or to
			local dx, dz = b.x - a.x, b.z - a.z
			if math.abs(dx) >= math.abs(dz) then
				return dx >= 0 and 0 or 2
			end
			return dz >= 0 and 1 or 3
		end

		-- 直管正面對準最後決定的流向
		local function faceFlow(route)
			local aimed = {}
			for _, link in ipairs(route.links) do
				local dir = directionOf(link)
				if not link.from.node then
					link.from.out, aimed[link.from] = dir, true
				end
				if not link.to.node and not aimed[link.to] then
					link.to.out = dir
				end
			end
		end

		-- 同向相連的短直管併成長管，少放幾次、少接幾條
		local function joinStraights(route, longCatalog)
			if not longCatalog then
				return
			end
			local incoming, outgoing = {}, {}
			for _, link in ipairs(route.links) do
				incoming[link.to], outgoing[link.from] = incoming[link.to] or {}, outgoing[link.from] or {}
				table.insert(incoming[link.to], link)
				table.insert(outgoing[link.from], link)
			end
			local function plain(piece)
				if piece.node or piece.cross or piece.crossOf or piece.sx ~= 2 or piece.sz ~= 2 or piece.catalog.tier ~= 2 then
					return false
				end
				local count = 0
				for _ in pairs(piece.faces) do
					count += 1
				end
				return count == 2 and piece.faces[piece.out] and piece.faces[opposite(piece.out)]
					and incoming[piece] ~= nil and #incoming[piece] == 1 and outgoing[piece] ~= nil and #outgoing[piece] == 1
			end
			local function follows(a, b)
				return plain(a) and plain(b) and a.out == b.out
			end
			local replaced, dropped, merged = {}, {}, {}
			for _, first in ipairs(route.pieces) do
				if plain(first) and not follows(incoming[first][1].from, first) then
					local run = { first }
					while follows(run[#run], outgoing[run[#run]][1].to) do
						table.insert(run, outgoing[run[#run]][1].to)
					end
					local index = 1
					while index < #run do
						local left = #run - index + 1
						local cells = left >= 4 and longCatalog.lengths[8] and 4 or left >= 2 and longCatalog.lengths[4] and 2 or 1
						if cells > 1 then
							local head, tail = run[index], run[index + cells - 1]
							local alongX = first.out % 2 == 0
							local long = {
								x = (head.x + tail.x) / 2, z = (head.z + tail.z) / 2, out = first.out, origins = {},
								sx = alongX and cells * 2 or 2, sz = alongX and 2 or cells * 2,
								faces = { [first.out] = true, [opposite(first.out)] = true }, liquid = first.liquid, catalog = longCatalog,
							}
							for offset = 0, cells - 1 do
								local piece = run[index + offset]
								replaced[piece] = long
								for _, origin in ipairs(piece.origins or {}) do
									if not table.find(long.origins, origin) then
										table.insert(long.origins, origin)
									end
								end
								if offset < cells - 1 then
									dropped[outgoing[piece][1]] = true
								end
							end
							table.insert(merged, long)
						end
						index += cells
					end
				end
			end
			for _, piece in ipairs(route.pieces) do
				if not replaced[piece] then
					table.insert(merged, piece)
				end
			end
			local links = {}
			for _, link in ipairs(route.links) do
				if not dropped[link] then
					link.from, link.to = replaced[link.from] or link.from, replaced[link.to] or link.to
					table.insert(links, link)
				end
			end
			route.pieces, route.links = merged, links
		end

		local function wrongFacing(graph)
			local list = {}
			for _, entry in ipairs(graph.order) do
				local node = entry.ref
				local model = node.model
				if model and #model.nodes == 1 and not node.large and model.instance:GetAttribute("FORWARDPIPE") == true then
					local from, to = node.incoming[1] or node, node.outgoing[1] or node
					local flow = Vector3.new(to.position.X - from.position.X, 0, to.position.Z - from.position.Z)
					local pivot = model.instance:GetPivot()
					if flow.Magnitude > 0.1 and pivot.LookVector:Dot(flow.Unit) < -0.5 then
						local center = CFrame.new(model.main.x, pivot.Y, model.main.z)
						table.insert(list, {
							node = node, flow = flow.Unit, template = Buildings.Pipes:FindFirstChild(model.name),
							cframe = center * CFrame.Angles(0, math.pi, 0) * center:Inverse() * pivot,
						})
					end
				end
			end
			return list
		end

		function Planner.retier(plan, scan, selected, tier)
			local byNode = {}
			for _, item in ipairs(plan.replacements) do
				byNode[item.node] = item
			end
			for instance in pairs(selected) do
				local model = scan.byInstance[instance]
				local node = model and model.isPipe and #model.nodes == 1 and model.nodes[1]
				if node and not node.large then
					local family = Const.FAMILIES[node.liquid and "fluid" or "item"]
					local index = table.find(family[3 - tier], model.name)
					local template = index and Buildings.Pipes:FindFirstChild(family[tier][index])
					if template and isLocked(template.Name) then
						plan.lockedTier += 1
					elseif template then
						local item = byNode[node]
						if not item then
							item = { node = node, cframe = instance:GetPivot() }
							table.insert(plan.replacements, item)
						end
						item.fallback, item.template, item.retier = Buildings.Pipes:FindFirstChild(model.name), template, true
						plan.retiered += 1
					elseif not table.find(family[tier], model.name) then
						plan.unusual += 1
					end
				end
			end
			table.sort(plan.replacements, function(a, b)
				local p, q = a.node.position, b.node.position
				if math.round(p.X) ~= math.round(q.X) then
					return p.X < q.X
				end
				return p.Z < q.Z
			end)
		end

		local function attempt(selected, tier, retier, shared, trunkFirst)
			local scan = World.scan()
			local limits = workspace:FindFirstChild("Limits")
			if limits and limits:IsA("BasePart") then
				local cf, half = limits.CFrame, limits.Size / 2
				scan.blocked = setmetatable(scan.blocked, {
					__index = function(_, key)
						local x, z = key // 8192 - 4096, key % 8192 - 4096
						return math.abs(x - cf.X) > half.X or math.abs(z - cf.Z) > half.Z or nil
					end,
				})
			end

			local plan = {
				routes = {}, unmatched = {}, failed = {}, reversals = {},
				pieceCount = 0, linkCount = 0, price = 0, locked = {},
				retiered = 0, lockedTier = 0, unusual = 0, crossings = 0, removed = {},
			}
			local anyItem = selected ~= nil
			draft = { storages = {}, slice = os.clock() }
			local groups, groupOf = Planner.groups(scan, selected)
			local catalogs = {}
			local function catalogFor(names)
				if not catalogs[names] then
					catalogs[names] = Planner.catalog(names)
					catalogs[names].tier = smallTier[names[1]]
				end
				return catalogs[names]
			end
			draft = {
				scan = scan, groupOf = groupOf, pieceAt = {}, nodeAt = {}, idleAt = {}, crossing = {}, removed = plan.removed,
				crossings = 0, catalog = catalogFor, slice = draft.slice, storages = draft.storages,
			}
			for _, model in pairs(scan.models) do
				if isSmallPipe(model) then
					local main = model.main
					eachCell(main.x, main.z, main.hx, main.hz, function(x, z)
						draft.nodeAt[cellKey(x, z)] = model.nodes[1]
					end)
				elseif Const.CROSSINGS[model.name] and #model.nodes == 2 then
					local idle = {}
					for _, node in ipairs(model.nodes) do
						if #node.incoming + #node.outgoing == 0 then
							idle[node.faces[1].dir % 2] = node
						end
					end
					draft.idleAt[cellKey(math.round(model.main.x), math.round(model.main.z))] = idle
				end
			end
			local function catalogOf(group)
				local kind = group.liquid and "fluid" or "item"
				local names = group.large and Const.FAMILIES.large or Const.FAMILIES[kind][tier]
				if not group.large and tier > 1 and isLocked(names[1]) then
					names = Const.FAMILIES[kind][1]
					plan.downgraded = group.liquid and "流體" or "物品"
				end
				return catalogFor(names)
			end
			Planner.closeGaps(groups, catalogOf, scan.blocked, anyItem)
			if trunkFirst then
				Planner.trunks(groups, catalogOf, scan.blocked)
			end
			local failed, hopeless = Planner.connectBroken(groups, catalogOf, scan.blocked, anyItem)
			if shared and selected then
				Planner.share(groups, catalogOf, scan.blocked)
			end
			plan.crossings = draft.crossings

			for _, side in ipairs({ { failed, plan.failed }, { hopeless, plan.unmatched } }) do
				for _, group in ipairs(side[1]) do
					local node = group.members[1]
					for _, entry in ipairs(group.faces) do
						if entry.node and #entry.node.incoming + #entry.node.outgoing <= 1 then
							node = entry.node
							break
						end
					end
					local spare = node.input and hasTwin(node, function(other)
						return groupOf[other] ~= nil and rootOf(groupOf[other]).supply
					end)
					if not spare then
						table.insert(side[2], { node = node, model = node.model })
					end
				end
			end

			local routes = {}
			for _, group in ipairs(groups) do
				if not group.parent and (#group.links > 0 or #group.pieces > 0) then
					for _, link in ipairs(group.links) do
						link.from, link.to = resolveRef(link.from), resolveRef(link.to)
					end
					table.insert(routes, {
						net = { sources = group.sources }, liquid = group.liquid, pieces = group.pieces, links = group.links,
						joined = group.joined, catalog = catalogOf(group),
					})
				end
			end

			local graph = Flow.fix(scan, routes, selected, plan.reversals)
			plan.flow = Flow.inspect(graph)
			plan.replacements = {}
			for _, replacement in ipairs(wrongFacing(graph)) do
				if replacement.template and not isLocked(replacement.template.Name) then
					table.insert(plan.replacements, replacement)
				end
			end
			if retier and selected then
				Planner.retier(plan, scan, selected, tier)
			end
			for _, item in ipairs(plan.replacements) do
				plan.price += tonumber(item.template:GetAttribute("Price")) or 0
			end
			for _, route in ipairs(routes) do
				faceFlow(route)
				local longNames = {}
				for _, name in ipairs(route.catalog.width == 2 and Const.FAMILIES.long[route.liquid and "fluid" or "item"] or {}) do
					if Buildings.Pipes:FindFirstChild(name) and not isLocked(name) then
						table.insert(longNames, name)
					end
				end
				joinStraights(route, #longNames > 0 and Planner.catalog(longNames) or nil)
				for _, piece in ipairs(route.pieces) do
					if piece.cross then
						local name = crossingName(piece.liquid, piece.cross.liquid)
						piece.template = Buildings.Pipes:FindFirstChild(name)
						piece.cframe = CFrame.new(piece.x, Const.GROUND_Y, piece.z)
						plan.price += tonumber(piece.template:GetAttribute("Price")) or 0
						plan.pieceCount += 1
					elseif not piece.crossOf then
						local entry, turn, shape = pickTemplate(piece.catalog, piece)
						if not entry then
							error("沒有符合這個形狀的管件", 0)
						end
						piece.template = entry.template
						piece.cframe = CFrame.new(piece.x - shape.x, Const.GROUND_Y, piece.z - shape.z) * CFrame.Angles(0, turn * math.pi / 2, 0)
						plan.price += entry.price
						plan.pieceCount += 1
						if isLocked(entry.name) then
							plan.locked[entry.name] = true
						end
					end
				end
				plan.linkCount += #route.links
				table.insert(plan.routes, route)
			end
			return plan
		end

		-- 共用管時比較「就近逐一接」與「先鋪主幹」，取問題最少、用料最省的
		function Planner.build(selected, tier, retier, shared)
			local function score(plan)
				local length = plan.crossings * Const.CROSS_COST + #plan.removed * Const.TAP_COST
				for _, route in ipairs(plan.routes) do
					for _, piece in ipairs(route.pieces) do
						length += piece.crossOf and 0 or math.max(piece.sx, piece.sz) / 2
					end
				end
				return #plan.failed + #plan.unmatched + #plan.flow.dead + #plan.flow.dry, length
			end
			local best = attempt(selected, tier, retier, shared, false)
			if shared and selected then
				local other = attempt(selected, tier, retier, shared, true)
				local open, length = score(best)
				local otherOpen, otherLength = score(other)
				if otherOpen < open or otherOpen == open and otherLength < length then
					best = other
				end
			end
			draft = nil
			return best
		end
	end

	-- ── 3) 接電規劃（Wiring：每個選取來源單向接入每個目標，無連接上限） ──
	do
		local function wireRange(part)
			local range = part:GetAttribute("WireRange")
			if range then
				return range
			end
			return (workspace:GetAttribute("Difficulty") or 0) >= 4 and 60 or 40
		end

		local function isNameMatch(aName, bName)
			if aName == bName then
				return true
			end
			if aName == "Connector" or aName == "HVConnector" or string.find(aName, "MainConnector", 1, true) ~= nil then
				return true
			end
			if bName == "Connector" or bName == "HVConnector" or string.find(bName, "MainConnector", 1, true) ~= nil then
				return true
			end
			return false
		end

		local function canWire(from, to)
			if from == to or from.input or to.output or from.type ~= to.type or not isNameMatch(from.name, to.name) then
				return false, false
			end
			return true, flatDistance(from.position, to.position) <= wireRange(from.part)
		end

		local function hasDirectLink(from, to)
			return table.find(from.outgoing, to) ~= nil
		end

		local function wireGroups(model, names)
			local groups, bundles, count = {}, {}, 0
			for _, node in ipairs(model.nodes) do
				count += node.pipe and 0 or 1
			end
			local sortedNodes = {}
			for _, node in ipairs(model.nodes) do
				if not node.pipe and (not names or count < 2 or names[node.name]) then
					table.insert(sortedNodes, node)
				end
			end
			table.sort(sortedNodes, function(a, b)
				return a.name < b.name
			end)
			for _, node in ipairs(sortedNodes) do
				if node.input or node.output then
					table.insert(groups, { node })
				else
					local key = node.type or ""
					if not bundles[key] then
						bundles[key] = {}
						table.insert(groups, bundles[key])
					end
					table.insert(bundles[key], node)
				end
			end
			return groups
		end

		local function pairGroups(srcGroup, dstGroup)
			local same, matched = {}, {}
			for _, a in ipairs(srcGroup) do
				for _, b in ipairs(dstGroup) do
					if isNameMatch(a.name, b.name) then
						table.insert(matched, { a, b })
						if a.name == b.name then
							table.insert(same, { a, b })
						end
					end
				end
			end
			if #same > 0 then
				return same
			end
			return matched
		end

		function Wiring.plan(hubSet, targetSet, nodeNames)
			local scan = World.scan()
			local plan = { wires = {}, connected = 0, already = 0, farWires = 0, tooFar = {}, noPort = {} }

			local function sortModels(set, excludeSet)
				local list = {}
				for instance in pairs(set) do
					local model = scan.byInstance[instance]
					if model and (not excludeSet or not excludeSet[instance]) then
						table.insert(list, model)
					end
				end
				table.sort(list, function(a, b)
					local na, nb = tonumber(a.id), tonumber(b.id)
					if na and nb and na ~= nb then
						return na < nb
					end
					return a.id < b.id
				end)
				return list
			end

			local sources = sortModels(hubSet, nil)
			local targets = sortModels(targetSet, hubSet)
			local plannedPair = {}

			local srcGroupsByModel, dstGroupsByModel = {}, {}
			for _, src in ipairs(sources) do
				srcGroupsByModel[src] = wireGroups(src, nodeNames and nodeNames.source or nil)
			end
			for _, dst in ipairs(targets) do
				dstGroupsByModel[dst] = wireGroups(dst, nodeNames and nodeNames.target or nil)
			end

			for _, dst in ipairs(targets) do
				local dstGroups = dstGroupsByModel[dst]
				local sawPort, sawFar, linkedAny = false, false, false
				for _, src in ipairs(sources) do
					if src ~= dst then
						local srcGroups = srcGroupsByModel[src]
						for _, sGroup in ipairs(srcGroups) do
							for _, dGroup in ipairs(dstGroups) do
								for _, pair in ipairs(pairGroups(sGroup, dGroup)) do
									local a, b = pair[1], pair[2]
									local fits, inRange = canWire(a, b)
									if fits then
										sawPort = true
										if hasDirectLink(a, b) then
											plan.already += 1
											linkedAny = true
										elseif not inRange then
											sawFar = true
											plan.farWires += 1
										else
											plannedPair[a.part] = plannedPair[a.part] or {}
											if not plannedPair[a.part][b.part] then
												plannedPair[a.part][b.part] = true
												table.insert(plan.wires, { from = a.part, to = b.part })
												linkedAny = true
											end
										end
									end
								end
							end
						end
					end
				end
				if linkedAny then
					plan.connected += 1
				end
				if sawFar and not linkedAny then
					table.insert(plan.tooFar, dst.instance)
				elseif not sawPort and not linkedAny then
					table.insert(plan.noPort, dst.instance)
				end
			end
			return plan
		end
	end

	-- ── 4) 遠程執行器（Executor） ──
	do
		local function hasArrow(from, to)
			return from:FindFirstChild("ArrowBody" .. to.Parent.Name .. to.Name) ~= nil
		end

		local function waitFor(seconds, check)
			local deadline = os.clock() + seconds
			local value = check()
			while not value and os.clock() < deadline do
				task.wait(0.03)
				value = check()
			end
			return value
		end
		Executor.waitFor = waitFor

		local function toggleLink(remote, from, to, linkedAfter)
			local ok, result = pcall(remote.InvokeServer, remote, from, to)
			if not ok or result == false then
				return false, linkedAfter and "伺服器拒絕連線" or "伺服器拒絕拆線"
			end
			if not waitFor(2, function() return hasArrow(from, to) == linkedAfter end) then
				return false, linkedAfter and "送出後沒有出現連線" or "送出後連線還在"
			end
			return true
		end

		function Executor.disconnect(remote, from, to)
			if not hasArrow(from, to) then
				return true
			end
			return toggleLink(remote, from, to, false)
		end

		local function connect(remote, from, to)
			if hasArrow(from, to) then
				return true
			end
			if hasArrow(to, from) then
				local removed, reason = toggleLink(remote, to, from, false)
				if not removed then
					return false, "反轉失敗：" .. reason
				end
				task.wait(Const.ACTION_DELAY)
				if hasArrow(from, to) then
					return true
				end
			end
			return toggleLink(remote, from, to, true)
		end
		Executor.connect = connect

		-- 放一個管件並傳回它的管線接點；交叉管有兩個接點
		local function placeNodes(template, cframe, count)
			local folder = workspace.Plots:FindFirstChild("Pipes")
			local before = {}
			for _, model in ipairs(folder and folder:GetChildren() or {}) do
				before[model] = true
			end
			local ok, result = pcall(function()
				return PlacementSystem.PlaceBind:InvokeServer(template, cframe, nil, true, true, false)
			end)
			if not ok or result == false then
				return nil
			end
			return waitFor(3, function()
				folder = folder or workspace.Plots:FindFirstChild("Pipes")
				for _, model in ipairs(folder and folder:GetChildren() or {}) do
					if not before[model] and model:GetAttribute("Name") == template.Name
						and flatDistance(model:GetPivot().Position, cframe.Position) < 0.5 then
						local nodes = {}
						for _, part in ipairs(model:GetChildren()) do
							if part:GetAttribute("IsPipeNode") == true then
								table.insert(nodes, part)
							end
						end
						if #nodes >= count then
							return nodes
						end
					end
				end
				return nil
			end)
		end

		local function placePiece(piece)
			local nodes = placeNodes(piece.template, piece.cframe, 1)
			return nodes and nodes[1]
		end

		local function removeModel(model)
			if not model:IsDescendantOf(workspace) then
				return true
			end
			PlacementSystem.Delete:FireServer(model)
			return waitFor(3, function() return not model:IsDescendantOf(workspace) end) == true
		end

		-- 把為了分接或交叉而拆掉的原有管放回去，並接回原本的連線
		function Executor.restore(records)
			local problems = {}
			for _, record in ipairs(records) do
				local part = placePiece(record)
				if part then
					record.node.part, record.node.model.instance = part, part.Parent
				else
					table.insert(problems, string.format("(%d, %d) 原有的管放不回去", record.cframe.X, record.cframe.Z))
				end
				task.wait(Const.ACTION_DELAY)
			end
			for _, record in ipairs(records) do
				for _, side in ipairs({ { record.incoming, true }, { record.outgoing, false } }) do
					for _, other in ipairs(side[1]) do
						local from, to = side[2] and other.part or record.node.part, side[2] and record.node.part or other.part
						if from:IsDescendantOf(workspace) and to:IsDescendantOf(workspace) then
							local ok, reason = connect(PlacementSystem.PipeBind, from, to)
							if not ok then
								table.insert(problems, string.format("%s → %s %s", from.Parent.Name, to.Parent.Name, reason))
							end
							task.wait(Const.ACTION_DELAY)
						end
					end
				end
			end
			return problems
		end

		local function dropStrayLinks(planned, placed, problems)
			local scan = World.scan()
			for _, model in ipairs(placed) do
				local entry = scan.byInstance[model]
				for _, node in ipairs(entry and entry.nodes or {}) do
					local pairsList = {}
					for _, other in ipairs(node.outgoing) do
						table.insert(pairsList, { node.part, other.part })
					end
					for _, other in ipairs(node.incoming) do
						table.insert(pairsList, { other.part, node.part })
					end
					for _, pair in ipairs(pairsList) do
						local from, to = pair[1], pair[2]
						local wanted = (planned[from] and planned[from][to]) or (planned[to] and planned[to][from])
						if not State.cancel and not wanted and hasArrow(from, to) then
							local ok, reason = toggleLink(PlacementSystem.PipeBind, from, to, false)
							if not ok then
								table.insert(problems, string.format("%s → %s 多餘的連線拆不掉：%s", from.Parent.Name, to.Parent.Name, reason))
							end
							task.wait(Const.ACTION_DELAY)
						end
					end
				end
			end
		end

		function Executor.replace(plan, report)
			local done, problems = 0, {}
			local function swap(node, part)
				local old, new = node.model.instance, part.Parent
				node.part, node.model.instance = part, new
				local index = table.find(State.placed, old)
				if index then
					State.placed[index] = new
				end
				return old, new
			end
			local swapped, planned, fresh = {}, {}, {}
			for _, item in ipairs(plan.replacements) do
				if State.cancel then
					break
				end
				local node = item.node
				local old = node.model.instance
				PlacementSystem.Delete:FireServer(old)
				if not waitFor(3, function() return not old:IsDescendantOf(workspace) end) then
					table.insert(problems, old.Name .. " 刪不掉")
					break
				end
				task.wait(Const.ACTION_DELAY)
				local part = placePiece(item)
				if not part then
					task.wait(0.5)
					part = placePiece(item)
				end
				if not part and item.fallback then
					part = placePiece({ template = item.fallback, cframe = item.cframe })
					if part then
						table.insert(problems, string.format("(%d, %d) 換不成新等級，已放回原本的管；請確認錢夠不夠", node.model.main.x, node.model.main.z))
					end
				end
				if not part then
					table.insert(problems, string.format("(%d, %d) 刪除後放不回去", node.model.main.x, node.model.main.z))
					break
				end
				local _, new = swap(node, part)
				swapped[old] = new
				table.insert(fresh, new)
				for _, link in ipairs({ { node.incoming, true }, { node.outgoing, false } }) do
					for _, other in ipairs(link[1]) do
						task.wait(Const.ACTION_DELAY)
						local from, to = link[2] and other.part or part, link[2] and part or other.part
						planned[from] = planned[from] or {}
						planned[from][to] = true
						local ok, reason = connect(PlacementSystem.PipeBind, from, to)
						if not ok then
							table.insert(problems, string.format("%s → %s %s", from.Parent.Name, to.Parent.Name, reason))
						end
					end
				end
				if #problems > 0 then
					break
				end
				done += 1
				report(string.format("更換管件：%d / %d", done, #plan.replacements), done, #plan.replacements)
				task.wait(Const.ACTION_DELAY)
			end
			if #fresh > 0 then
				dropStrayLinks(planned, fresh, problems)
			end
			return done, problems, swapped
		end

		function Executor.reverse(plan, report)
			local done, problems = 0, {}
			for _, reversal in ipairs(plan.reversals) do
				if State.cancel then
					break
				end
				local from, to = reversal.from.part, reversal.to.part
				local ok, reason = connect(PlacementSystem.PipeBind, from, to)
				if not ok then
					table.insert(problems, string.format("%s → %s %s", from.Parent.Name, to.Parent.Name, reason))
					break
				end
				done += 1
				report(string.format("修正流向：%d / %d", done, #plan.reversals), done, #plan.reversals)
				task.wait(Const.ACTION_DELAY)
			end
			return done, problems
		end

		function Executor.pipes(plan, report)
			local linkedCount, placedCount, problems = 0, 0, {}
			local planned = {}
			if #plan.routes > 0 then
				table.clear(State.placed)
				table.clear(State.restores)
			end
			local parts = {}
			local function placeHost(host)
				parts[host] = false
				if host.cross then
					parts[host.cross] = false
				end
				local removed = {}
				for _, record in ipairs(host.origins or {}) do
					if not record.removed then
						if not removeModel(record.node.model.instance) then
							table.insert(problems, string.format("(%d, %d) 原有的管拆不掉", host.x, host.z))
							return
						end
						record.removed = true
						table.insert(removed, record)
						table.insert(State.restores, record)
						task.wait(Const.ACTION_DELAY)
					end
				end
				local count = host.cross and 2 or 1
				local nodes = placeNodes(host.template, host.cframe, count)
				if not nodes then
					task.wait(0.5)
					nodes = placeNodes(host.template, host.cframe, count)
				end
				if not nodes then
					table.insert(problems, string.format("(%d, %d) 放不下管件", host.x, host.z))
					for _, problem in ipairs(Executor.restore(removed)) do
						table.insert(problems, problem)
					end
					for _, record in ipairs(removed) do
						table.remove(State.restores, table.find(State.restores, record))
					end
					return
				end
				table.sort(nodes, function(a, b)
					return a.Name < b.Name
				end)
				parts[host] = nodes[1]
				if host.cross then
					local first, second = nodes[1], nodes[2]
					if (first:GetAttribute("IsLiquid") == true) ~= host.liquid and host.liquid ~= host.cross.liquid then
						first, second = second, first
					end
					parts[host], parts[host.cross] = first, second
				end
				placedCount += 1
				table.insert(State.placed, nodes[1].Parent)
				task.wait(Const.ACTION_DELAY)
			end
			for _, route in ipairs(plan.routes) do
				local function partOf(ref)
					if ref.node then
						return ref.node.part
					end
					local host = ref.crossOf or ref
					if parts[host] == nil then
						placeHost(host)
					end
					return parts[ref]
				end
				for _, link in ipairs(route.links) do
					if State.cancel then
						return linkedCount, placedCount, problems
					end
					local from, to = partOf(link.from), partOf(link.to)
					if from and to then
						planned[from] = planned[from] or {}
						planned[from][to] = true
						local ok, reason = connect(PlacementSystem.PipeBind, from, to)
						if ok then
							linkedCount += 1
						else
							table.insert(problems, string.format("%s → %s %s", from.Parent.Name, to.Parent.Name, reason))
						end
					end
					-- 放不下就停手，不要繼續拆後面的原有管
					if parts[link.from] == false or parts[link.to] == false then
						dropStrayLinks(planned, State.placed, problems)
						return linkedCount, placedCount, problems
					end
					report(string.format("接管中：%d / %d", linkedCount, plan.linkCount), linkedCount, plan.linkCount)
					task.wait(Const.ACTION_DELAY)
				end
			end
			if #plan.routes > 0 then
				dropStrayLinks(planned, State.placed, problems)
			end
			return linkedCount, placedCount, problems
		end

		function Executor.wires(plan, report)
			local done, problems = 0, {}
			for _, wire in ipairs(plan.wires) do
				if State.cancel then
					break
				end
				local ok, reason = connect(PlacementSystem.WireBind, wire.from, wire.to)
				if ok then
					done += 1
				else
					table.insert(problems, string.format("%s → %s %s", wire.from.Parent.Name, wire.to.Parent.Name, reason))
				end
				report(string.format("接電中：%d / %d", done, #plan.wires), done, #plan.wires)
				task.wait(Const.ACTION_DELAY)
			end
			return done, problems
		end
	end

	PW.Flow = Flow
	PW.Planner = Planner
	PW.Wiring = Wiring
	PW.Executor = Executor
end

-- ═══════════════════════════════════════════════════════════════
--  C6. 管線與電線自動化簡易操作介面、薄底板選取與預覽（Mainfunction.PipeWireAuto）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupPipeWireUI()
	local PW = Scripttable.PipeWireAuto
	local PlacementSystem = PW.PlacementSystem
	local World = PW.World
	local Recipes = PW.Recipes
	local Planner = PW.Planner
	local Wiring = PW.Wiring
	local Executor = PW.Executor
	local State = PW.State
	local waitFor = Executor.waitFor

	local LocalPlayer = Gametable.LocalPlayer
	local UserInputService = Gametable.Services.UserInputService
	local CoreGui = Gametable.Services.CoreGui

	local GUI_NAME = "IndustrialistPipeWireAuto"
	local PREVIEW_FOLDER = "PipeWireAutoPreview"
	local SELECTION_PLATE_FOLDER = "PipeWireAutoSelection"
	local WIDTH, PAD, GAP, ROW_HEIGHT = 316, 10, 7, 32
	local MAX_NODE_LABELS = 60

	-- 3D 預覽與選取底板專用高辨識色；介面主色統一使用 Scripttable.Theme
	local WORLD_COLORS = {
		pipe = Color3.fromRGB(90, 200, 255),
		source = Color3.fromRGB(255, 205, 70),
		target = Color3.fromRGB(110, 225, 145),
		fluid = Color3.fromRGB(70, 170, 255),
		item = Color3.fromRGB(255, 165, 70),
		problem = Color3.fromRGB(255, 70, 70),
		reverse = Color3.fromRGB(190, 90, 255),
		stop = Color3.fromRGB(178, 46, 46),
		onGo = Color3.fromRGB(16, 20, 26),
	}

	local ui = {
		gui = nil, container = nil, panel = nil, body = nil,
		statusLabel = nil, statusBar = nil, progress = nil,
		ghosts = nil, tabs = {}, pages = {}, widgets = {},
	}

	local Selection = {
		sets = { pipe = {}, source = {}, target = {} },
		boxes = {},
		plateFolder = nil,
		nodes = { source = nil, target = nil },
		kind = nil,
		starting = false,
		connections = {},
	}

	local mod = {}

	local function theme()
		return Scripttable.Theme or {
			window = Color3.fromRGB(22, 25, 32), bar = Color3.fromRGB(30, 34, 44),
			panel = Color3.fromRGB(28, 32, 41), canvas = Color3.fromRGB(16, 18, 24),
			row = Color3.fromRGB(38, 43, 55), rowAlt = Color3.fromRGB(33, 37, 48),
			button = Color3.fromRGB(52, 59, 75), accent = Color3.fromRGB(214, 137, 41),
			text = Color3.fromRGB(236, 239, 244), dim = Color3.fromRGB(158, 166, 182),
			warn = Color3.fromRGB(255, 190, 92), bad = Color3.fromRGB(240, 120, 110),
			good = Color3.fromRGB(122, 208, 140),
		}
	end

	local function refreshToolsIfOpen()
		if Scripttable.Planner and Scripttable.Planner.view == "tools" and Mainfunction.UI and Mainfunction.UI.renderTools then
			pcall(Mainfunction.UI.renderTools)
		end
	end

	local function currentKeyText()
		local settings = Scripttable.Settings
		local raw = settings and settings.pipeWireKey or "F8"
		if Mainfunction.UI and Mainfunction.UI.keyLabel then
			return Mainfunction.UI.keyLabel(raw)
		end
		return tostring(raw)
	end

	local function setStatus(text, color)
		local T = theme()
		if ui.statusLabel then
			ui.statusLabel.Text = text
			ui.statusLabel.TextColor3 = color or T.dim
			ui.statusBar.BackgroundColor3 = color or T.button
		end
	end

	local function setProgress(done, total)
		if ui.progress then
			ui.progress.Parent.Visible = total > 0
			ui.progress.Size = UDim2.fromScale(total > 0 and done / total or 0, 1)
		end
	end

	local function report(text, done, total)
		setStatus(text, theme().text)
		setProgress(done, total)
	end

	local function setCount(set)
		local count = 0
		for instance in pairs(set) do
			if instance.Parent then
				count += 1
			else
				set[instance] = nil
			end
		end
		return count
	end

	-- ── 3D 預覽（管線虛影、流向反轉箭頭、問題紅柱、電線預覽） ──
	local function clearGhosts()
		if ui.ghosts then
			pcall(function() ui.ghosts:Destroy() end)
			ui.ghosts = nil
		end
		local leftover = workspace:FindFirstChild(PREVIEW_FOLDER)
		if leftover then
			pcall(function() leftover:Destroy() end)
		end
	end

	local function newGhosts()
		clearGhosts()
		local folder = Instance.new("Folder")
		folder.Name = PREVIEW_FOLDER
		folder.Parent = workspace
		ui.ghosts = folder
	end

	local function ghostBlock(cframe, size, color)
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.Neon
		part.Color, part.Transparency = color, 0.4
		part.Size, part.CFrame = size, cframe
		part.Parent = ui.ghosts
		return part
	end

	local function markProblem(terminal, text)
		local T = theme()
		local part = ghostBlock(CFrame.new(terminal.node.position + Vector3.new(0, 3, 0)), Vector3.new(1.6, 4, 1.6), WORLD_COLORS.problem)
		local board = Instance.new("BillboardGui")
		board.Size, board.StudsOffset, board.AlwaysOnTop = UDim2.fromOffset(120, 24), Vector3.new(0, 3.5, 0), true
		local lbl = Instance.new("TextLabel")
		lbl.Size, lbl.Text, lbl.TextSize, lbl.Font = UDim2.fromScale(1, 1), text, 13, Enum.Font.GothamBold
		lbl.TextColor3, lbl.BackgroundColor3, lbl.BackgroundTransparency = T.text, WORLD_COLORS.stop, 0.1
		lbl.Parent = board
		board.Parent = part
	end

	local function showProblems(plan)
		for _, terminal in ipairs(plan.failed) do
			markProblem(terminal, "沒有合理的路")
		end
		for _, terminal in ipairs(plan.unmatched) do
			markProblem(terminal, "找不到對象")
		end
		for _, node in ipairs(plan.flow.dead) do
			markProblem({ node = node }, "流不到入口")
		end
		for _, node in ipairs(plan.flow.dry) do
			markProblem({ node = node }, "上游沒有來源")
		end
	end

	local function flowArrow(a, b)
		local direction = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		if direction.Magnitude < 0.1 then
			return
		end
		local tip = Vector3.new((a.X + b.X) / 2, 4.2, (a.Z + b.Z) / 2) + direction.Unit * 0.5
		local facing = CFrame.lookAt(tip, tip + direction)
		for _, side in ipairs({ -1, 1 }) do
			ghostBlock(facing * CFrame.Angles(0, side * math.rad(40), 0) * CFrame.new(0, 0, 0.7), Vector3.new(0.3, 0.3, 1.4), WORLD_COLORS.reverse)
		end
	end

	local function showPipeGhosts(plan)
		newGhosts()
		for _, route in ipairs(plan.routes) do
			local color = route.liquid and WORLD_COLORS.fluid or WORLD_COLORS.item
			for _, piece in ipairs(route.pieces) do
				-- 交叉管畫成上下兩層，看得出哪一條從上面跨過
				ghostBlock(CFrame.new(piece.x, piece.crossOf and 4 or 3, piece.z), Vector3.new(piece.sx - 0.6, 0.8, piece.sz - 0.6), color)
				if piece.cross then
					ghostBlock(CFrame.new(piece.x, 5, piece.z), Vector3.new(0.8, 1, 0.8), WORLD_COLORS.source)
				end
			end
			for terminal in pairs(route.joined) do
				local isSource = table.find(route.net.sources, terminal) ~= nil or terminal.node.output
				ghostBlock(CFrame.new(terminal.node.position + Vector3.new(0, 1.5, 0)), Vector3.one, isSource and WORLD_COLORS.source or WORLD_COLORS.target)
			end
		end
		for _, record in ipairs(plan.removed) do
			local main = record.node.model.main
			ghostBlock(CFrame.new(main.x, 2.5, main.z), Vector3.new(main.hx * 2, 0.2, main.hz * 2), WORLD_COLORS.pipe)
		end
		for _, reversal in ipairs(plan.reversals) do
			flowArrow(reversal.from.position, reversal.to.position)
		end
		for _, item in ipairs(plan.replacements) do
			local main = item.node.model.main
			ghostBlock(CFrame.new(main.x, 3.6, main.z), Vector3.new(main.hx * 2 - 0.4, 0.3, main.hz * 2 - 0.4), item.retier and WORLD_COLORS.pipe or WORLD_COLORS.reverse)
			if item.flow then
				flowArrow(item.node.position - item.flow, item.node.position + item.flow)
			end
		end
		showProblems(plan)
	end

	local function showWireGhosts(plan)
		newGhosts()
		for _, wire in ipairs(plan.wires) do
			local a, b = wire.from.Position, wire.to.Position
			local length = (b - a).Magnitude
			if length > 0.1 then
				ghostBlock(CFrame.lookAt((a + b) / 2, b), Vector3.new(0.25, 0.25, length), WORLD_COLORS.source)
			end
		end
	end

	-- ── 薄底板選取預覽與多節點篩選（借用遊戲刪除工具點選與框選，不刪除物件） ──
	local function powerNodes(model)
		local list = {}
		for _, part in ipairs(model:GetChildren()) do
			if part:IsA("BasePart") and part:GetAttribute("IsPipeNode") == false then
				table.insert(list, part)
			end
		end
		return list
	end

	local function shortName(name)
		local short = string.gsub(string.gsub(name, "MainConnector$", ""), "^Connector", "")
		return short ~= "" and short or name
	end

	function Selection.nodeNames(kind)
		local seen, names = {}, {}
		for instance in pairs(Selection.sets[kind]) do
			local parts = instance.Parent and powerNodes(instance) or {}
			for _, part in ipairs(#parts > 1 and parts or {}) do
				if not seen[part.Name] then
					seen[part.Name] = true
					table.insert(names, part.Name)
				end
			end
		end
		table.sort(names)
		return names, seen
	end

	local function clearSelectionPlates()
		if Selection.plateFolder then
			pcall(function() Selection.plateFolder:Destroy() end)
			Selection.plateFolder = nil
		end
		local leftover = workspace:FindFirstChild(SELECTION_PLATE_FOLDER)
		if leftover then
			pcall(function() leftover:Destroy() end)
		end
	end

	local function createSelectionPlate(folder, instance, color)
		local h, inset = 0.45, 0.08
		local base = instance:FindFirstChild("Base")
		local size, cf
		if base and base:IsA("BasePart") then
			size = Vector3.new(math.max(0.5, base.Size.X - inset), h, math.max(0.5, base.Size.Z - inset))
			cf = base.CFrame * CFrame.new(0, base.Size.Y / 2 + h / 2 + 0.02, 0)
		else
			size = Vector3.new(4 - inset, h, 4 - inset)
			cf = instance:GetPivot() * CFrame.new(0, h / 2 + 0.52, 0)
		end
		local part = Instance.new("Part")
		part.Name = "Sel_" .. instance.Name
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = 0.56
		part.Color = color
		part.Size = size
		part.CFrame = cf
		part.Parent = folder

		local sb = Instance.new("SelectionBox")
		sb.Adornee = part
		sb.LineThickness = 0.055
		sb.Color3 = color
		sb.Transparency = 0.12
		sb.SurfaceColor3 = color
		sb.SurfaceTransparency = 0.82
		sb.Parent = part
	end

	local function labelNode(part, color, chosen)
		local T = theme()
		local board = Instance.new("BillboardGui")
		board.Adornee, board.AlwaysOnTop, board.Size = part, true, UDim2.fromOffset(#shortName(part.Name) > 2 and 72 or 22, 18)
		local lbl = Instance.new("TextLabel")
		lbl.Size, lbl.Text, lbl.TextSize, lbl.Font = UDim2.fromScale(1, 1), shortName(part.Name), 12, Enum.Font.GothamBold
		lbl.BackgroundColor3, lbl.TextColor3 = chosen and color or T.button, chosen and WORLD_COLORS.onGo or T.text
		lbl.BackgroundTransparency, lbl.TextTruncate = chosen and 0 or 0.35, Enum.TextTruncate.AtEnd
		lbl.Parent = board
		board.Parent = ui.container
		table.insert(Selection.boxes, board)
	end

	local function nodeUnderMouse(model)
		local parts = powerNodes(model)
		if #parts < 2 then
			return nil
		end
		local target = LocalPlayer:GetMouse().Target
		if target and table.find(parts, target) then
			return target.Name
		end
		local mouse, camera = UserInputService:GetMouseLocation(), workspace.CurrentCamera
		local best, bestGap, secondGap = nil, math.huge, math.huge
		for _, part in ipairs(parts) do
			local point, visible = camera:WorldToViewportPoint(part.Position)
			local gap = visible and (Vector2.new(point.X, point.Y) - mouse).Magnitude or math.huge
			if gap < bestGap then
				best, bestGap, secondGap = part.Name, gap, bestGap
			else
				secondGap = math.min(secondGap, gap)
			end
		end
		return bestGap <= 16 and secondGap - bestGap >= 12 and best or nil
	end

	function Selection.refresh()
		for _, box in ipairs(Selection.boxes) do
			pcall(function() box:Destroy() end)
		end
		table.clear(Selection.boxes)
		clearSelectionPlates()

		local plateFolder = nil
		for kind, set in pairs(Selection.sets) do
			for instance in pairs(set) do
				if instance.Parent then
					if not plateFolder then
						plateFolder = Instance.new("Folder")
						plateFolder.Name = SELECTION_PLATE_FOLDER
						plateFolder.Parent = workspace
						Selection.plateFolder = plateFolder
					end
					createSelectionPlate(plateFolder, instance, WORLD_COLORS[kind])
				end
			end
		end
		local labels = 0
		for _, kind in ipairs({ "source", "target" }) do
			local _, available = Selection.nodeNames(kind)
			local chosen = Selection.nodes[kind]
			for name in pairs(chosen or {}) do
				if not available[name] then
					chosen[name] = nil
				end
			end
			if chosen and not next(chosen) then
				Selection.nodes[kind], chosen = nil, nil
			end
			for instance in pairs(Selection.sets[kind]) do
				local parts = instance.Parent and powerNodes(instance) or {}
				if #parts > 1 and labels + #parts <= MAX_NODE_LABELS then
					labels += #parts
					for _, part in ipairs(parts) do
						labelNode(part, WORLD_COLORS[kind], not chosen or chosen[part.Name] == true)
					end
				end
			end
		end
		mod.Refresh()
	end

	function Selection.toggleNode(kind, name)
		local chosen = Selection.nodes[kind]
		if not name then
			chosen = nil
		else
			chosen = chosen and table.clone(chosen) or {}
			chosen[name] = not chosen[name] or nil
			if not next(chosen) then
				chosen = nil
			end
		end
		Selection.nodes[kind] = chosen
		clearGhosts()
		Selection.refresh()
	end

	function Selection.clear(...)
		for _, kind in ipairs({ ... }) do
			table.clear(Selection.sets[kind])
		end
		clearGhosts()
		Selection.refresh()
	end

	local function hasPort(model, pipe)
		for _, part in ipairs(model:GetChildren()) do
			if part:GetAttribute("IsPipeNode") == pipe then
				return true
			end
		end
		return false
	end

	function Selection.apply(models, toggle)
		local T = theme()
		local kind = Selection.kind
		local set, other = Selection.sets[kind], nil
		if kind ~= "pipe" then
			other = Selection.sets[kind == "source" and "target" or "source"]
		end
		local added, removed, ignored = 0, 0, 0
		for _, model in ipairs(models) do
			if not hasPort(model, kind == "pipe") then
				ignored += 1
			elseif toggle and set[model] then
				set[model] = nil
				removed += 1
			else
				set[model] = true
				if other then
					other[model] = nil
				end
				added += 1
			end
		end
		clearGhosts()
		Selection.refresh()
		local text = removed > 0 and "已取消選取 1 個" or string.format("已加入 %d 個", added)
		if ignored > 0 then
			text ..= string.format("，略過 %d 個沒有%s接口的物件", ignored, kind == "pipe" and "管線" or "電力")
		end
		setStatus(text .. "\n可繼續點選或框選，完成後按「完成選取」", added + removed > 0 and T.good or T.warn)
	end

	function Selection.pickNode(kind, model, name)
		local T = theme()
		if not Selection.sets[kind][model] then
			Selection.apply({ model }, false)
			if Selection.nodes[kind] and Selection.nodes[kind][name] then
				return
			end
		end
		Selection.toggleNode(kind, name)
		local chosen = {}
		for picked in pairs(Selection.nodes[kind] or {}) do
			table.insert(chosen, shortName(picked))
		end
		table.sort(chosen)
		setStatus(#chosen > 0 and "使用節點：" .. table.concat(chosen, "、") or "使用全部節點", T.good)
	end

	-- ── 借用遊戲原生刪除工具（確認框一律自動取消） ──
	local Native = {}
	do
		local function childAt(root, ...)
			for _, name in ipairs({ ... }) do
				root = root and root:FindFirstChild(name)
			end
			return root
		end

		function Native.find()
			local playerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
			local tools = childAt(playerGui, "HUD", "Tools")
			local found = {
				button = childAt(tools, "Delete"),
				event = childAt(tools, "ToolHandler", "Inventory", "Delete", "ToolEvent"),
				equipped = childAt(playerGui, "TutorialRestrictions", "ToolEquipped"),
				confirm = childAt(playerGui, "DeleteConfirmation"),
			}
			found.cancel = childAt(found.confirm, "Frame", "MainFrame", "CancelHolder", "No")
			found.label = childAt(found.confirm, "Frame", "MainFrame", "TextLabel")
			if found.button and found.event and found.equipped and found.cancel and found.label then
				return found
			end
			return nil
		end

		function Native.click(object)
			if type(firesignal) ~= "function" then
				return
			end
			task.spawn(function()
				pcall(firesignal, object.MouseButton1Click)
			end)
		end

		function Native.closeConfirm(native)
			task.spawn(function()
				for _ = 1, 4 do
					task.wait(0.35)
					if not native.confirm.Enabled then
						return
					end
					Native.click(native.cancel)
				end
			end)
		end

		function Native.dragged(confirmText)
			if type(getnilinstances) ~= "function" then
				return {}
			end
			local plots = workspace:FindFirstChild("Plots")
			local expected = tonumber(string.match(confirmText, "%d+")) or 0
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { plots }
			local best, bestGap = {}, math.huge
			for _, part in ipairs(getnilinstances()) do
				if part.Name == "DragSelectionPart" and part:IsA("BasePart") then
					local seen, list = {}, {}
					for _, hit in ipairs(workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.new(0, 4, 0), params)) do
						local model = World.modelOf(hit)
						if model and not seen[model] then
							seen[model] = true
							table.insert(list, model)
						end
					end
					local gap = math.abs(#list - expected)
					if #list > 0 and gap < bestGap then
						best, bestGap = list, gap
					end
				end
			end
			return best
		end
	end

	function Selection.stop()
		if not Selection.kind then
			return
		end
		Selection.kind = nil
		for _, connection in ipairs(Selection.connections) do
			pcall(function() connection:Disconnect() end)
		end
		table.clear(Selection.connections)
		local native = Native.find()
		if native and native.equipped.Value == "Delete" then
			task.spawn(function()
				waitFor(2, function() return not native.confirm.Enabled end)
				if not Selection.kind and native.equipped.Value == "Delete" then
					Native.click(native.button)
				end
			end)
		end
		mod.Refresh()
	end

	function Selection.start(kind)
		local T = theme()
		local native = Native.find()
		if not native then
			setStatus("找不到遊戲的刪除工具，無法選取", T.warn)
			return
		end
		if native.confirm.Enabled then
			setStatus("請先關閉遊戲的刪除確認框", T.warn)
			return
		end
		if Selection.kind then
			Selection.kind = kind
			mod.Refresh()
			setStatus("左鍵點物件，或從空地拖曳框選", T.text)
			return
		end
		if Selection.starting then
			return
		end
		if native.equipped.Value ~= "Delete" then
			Selection.starting = true
			Native.click(native.button)
			local ready = waitFor(1, function() return native.equipped.Value == "Delete" end)
			Selection.starting = false
			if not State.alive then
				return
			end
			if not ready then
				setStatus("遊戲目前不允許切換工具，請稍後再試", T.warn)
				return
			end
		end
		Selection.kind = kind

		table.insert(Selection.connections, workspace.Plots.DescendantAdded:Connect(function(object)
			if object:IsA("Highlight") and object.FillColor == Color3.new(1, 0, 0) then
				local model = World.modelOf(object)
				local curKind = Selection.kind
				local nodeName = model and curKind and curKind ~= "pipe" and nodeUnderMouse(model) or nil
				task.defer(function()
					native.event:Fire("unequip")
					if Selection.kind then
						native.event:Fire("equip")
						if model and nodeName and Selection.kind == curKind then
							Selection.pickNode(curKind, model, nodeName)
						elseif model then
							Selection.apply({ model }, true)
						end
					end
				end)
			end
		end))
		table.insert(Selection.connections, native.confirm:GetPropertyChangedSignal("Enabled"):Connect(function()
			if native.confirm.Enabled then
				local models = Native.dragged(native.label.Text)
				Native.closeConfirm(native)
				Selection.apply(models, false)
			end
		end))
		table.insert(Selection.connections, native.equipped.Changed:Connect(function(value)
			if value ~= "Delete" then
				Selection.stop()
				setStatus("已結束選取")
			end
		end))
		mod.Refresh()
		setStatus("左鍵點物件，或從空地拖曳框選\n選完按「完成選取」；再點一次可取消", T.text)
	end

	-- ── 任務執行與預覽邏輯 ──
	local function runJob(job)
		if State.busy then
			return
		end
		Selection.stop()
		State.busy, State.cancel, State.undoArmed = true, false, false
		mod.Refresh()
		task.spawn(function()
			local ok, err = pcall(job)
			State.busy = false
			if not State.alive then
				return
			end
			setProgress(0, 0)
			if not ok then
				setStatus("發生錯誤：" .. tostring(err), theme().warn)
				warn("[管線電線自動化] " .. tostring(err))
			end
			mod.Refresh()
		end)
	end

	local function logProblems(problems)
		for _, problem in ipairs(problems) do
			warn("[管線電線自動化] " .. problem)
		end
		if #problems == 0 then
			return ""
		end
		return "\n" .. problems[1] .. (#problems > 1 and string.format("（共 %d 個問題，詳見主控台）", #problems) or "")
	end

	local function openCount(plan)
		return #plan.failed + #plan.unmatched + #plan.flow.dead + #plan.flow.dry
	end

	local function hasWork(plan)
		return #plan.routes > 0 or #plan.reversals > 0 or #plan.replacements > 0
	end

	local function describePlan(plan)
		local lines = {}
		if #plan.reversals > 0 then
			table.insert(lines, string.format("流向錯誤 %d 條，會反轉成紫色箭頭方向", #plan.reversals))
		end
		if plan.retiered > 0 then
			table.insert(lines, string.format("換成 %d 級 %d 節（藍色），逐節刪除重放", State.tier, plan.retiered))
		end
		if #plan.replacements > plan.retiered then
			table.insert(lines, string.format("管身朝錯方向 %d 節，會刪除後重放", #plan.replacements - plan.retiered))
		end
		if plan.lockedTier > 0 then
			table.insert(lines, string.format("%d 級還沒解鎖，%d 節不更換", State.tier, plan.lockedTier))
		end
		if plan.unusual > 0 then
			table.insert(lines, string.format("%d 節加長或特殊管沒有對應等級，保留不動", plan.unusual))
		end
		if #plan.routes > 0 then
			table.insert(lines, string.format("新放 %d 節管、接 %d 條", plan.pieceCount, plan.linkCount)
				.. (plan.crossings > 0 and string.format("、交叉 %d 處", plan.crossings) or "")
				.. (#plan.removed > 0 and string.format("；為分接或交叉拆換原有管 %d 節", #plan.removed) or ""))
		end
		if plan.price > 0 then
			table.insert(lines, string.format("費用約 $%d", plan.price))
		end
		if plan.downgraded then
			table.insert(lines, plan.downgraded .. " 2 級管還沒解鎖，改用 1 級")
		end
		if next(plan.locked) then
			table.insert(lines, "含未解鎖的大型管，請先研究")
		end
		if openCount(plan) > 0 then
			table.insert(lines, string.format("還有 %d 處有問題，已用紅色標出", openCount(plan)))
		else
			table.insert(lines, hasWork(plan) and "修正後所有接口都接通" or "檢查完成：沒有斷點，流向正確")
		end
		for _, loop in ipairs(plan.flow.loops) do
			table.insert(lines, string.format("提醒：%s（%s）的產物有一條流回自己", loop.from.model.name, loop.from.model.id))
		end
		return table.concat(lines, "\n")
	end

	local function makePlan()
		local set = Selection.sets.pipe
		return Planner.build(setCount(set) > 0 and set or nil, State.tier, State.retier, State.shared)
	end

	-- 回傳還差多少錢；讀不到餘額時不擋
	local function shortage(plan)
		local money = Gametable.Services.ReplicatedStorage:FindFirstChild("Money")
		local have = money and money:IsA("ValueBase") and tonumber(money.Value)
		return have and have < plan.price and plan.price - have or 0
	end

	local function planColor(plan)
		local T = theme()
		return openCount(plan) == 0 and not next(plan.locked) and T.good or T.warn
	end

	local function previewPipes()
		runJob(function()
			local plan = makePlan()
			showPipeGhosts(plan)
			setStatus(describePlan(plan), planColor(plan))
		end)
	end

	local function startPipes()
		runJob(function()
			local T = theme()
			local plan = makePlan()
			showPipeGhosts(plan)
			if not hasWork(plan) or next(plan.locked) then
				setStatus(describePlan(plan), planColor(plan))
				return
			end
			if shortage(plan) > 0 then
				setStatus(string.format("錢不夠，還差約 $%d，沒有動工\n", math.ceil(shortage(plan))) .. describePlan(plan), T.warn)
				return
			end
			local replaced, problems, swapped = Executor.replace(plan, report)
			local chosen = Selection.sets.pipe
			for old, new in pairs(swapped) do
				if chosen[old] then
					chosen[old], chosen[new] = nil, true
				end
			end
			local reversed, linkedCount, placedCount = 0, 0, 0
			if #problems == 0 and not State.cancel then
				reversed, problems = Executor.reverse(plan, report)
			end
			if #problems == 0 and not State.cancel then
				linkedCount, placedCount, problems = Executor.pipes(plan, report)
			end
			local text = string.format("%s：更換 %d 節，反轉 %d 條，新放 %d 節，接上 %d / %d 條",
				State.cancel and "已停止" or #problems > 0 and "中途有問題" or "完成", replaced, reversed, placedCount, linkedCount, plan.linkCount)
			Selection.refresh()
			clearGhosts()
			local after = makePlan()
			local open = after.linkCount + #after.reversals + #after.replacements + openCount(after)
			if open > 0 then
				showPipeGhosts(after)
				text ..= string.format("\n複查：還有 %d 處沒接好，已標在場上", open)
			else
				text ..= "\n複查：沒有斷點，流向正確"
				if #problems == 0 and not State.cancel then
					Selection.clear("pipe")
				end
			end
			setStatus(text .. logProblems(problems), (#problems > 0 or open > 0) and T.warn or T.good)
		end)
	end

	local function undoPipes()
		local T = theme()
		local alive = {}
		for _, model in ipairs(State.placed) do
			if model.Parent then
				table.insert(alive, model)
			end
		end
		State.placed = alive
		if #alive == 0 then
			State.undoArmed = false
			setStatus("沒有可以拆除的管線")
		elseif not State.undoArmed then
			State.undoArmed = true
			setStatus(string.format("會拆除上次鋪的 %d 節管，再按一次確認", #alive), T.warn)
		else
			runJob(function()
				setStatus(string.format("拆除 %d 節管…", #alive), T.warn)
				PlacementSystem.Delete:FireServer(alive)
				local gone = Executor.waitFor(5, function()
					for _, model in ipairs(alive) do
						if model:IsDescendantOf(workspace) then
							return false
						end
					end
					return true
				end)
				if not gone then
					setStatus("還有管沒拆掉，請再按一次", T.warn)
					return
				end
				local records = State.restores
				State.placed, State.restores = {}, {}
				local problems = Executor.restore(records)
				setStatus(string.format("已拆除 %d 節管", #alive)
					.. (#records > 0 and string.format("，原有管放回 %d 節", #records) or "") .. logProblems(problems), #problems > 0 and T.warn or T.good)
			end)
			return
		end
		mod.Refresh()
	end

	local function describeWires(plan)
		local text = ""
		if plan.already > 0 then
			text ..= string.format("\n已有相同連線略過 %d 條", plan.already)
		end
		if plan.farWires > 0 then
			text ..= string.format("\n超出電線距離 %d 條", plan.farWires)
		end
		if #plan.noPort > 0 then
			text ..= string.format("\n接口不相容 %d 個", #plan.noPort)
		end
		return text
	end

	local function wiresColor(plan)
		local T = theme()
		return (#plan.wires > 0 or plan.already > 0) and plan.farWires == 0 and #plan.noPort == 0 and T.good or T.warn
	end

	local function previewWires()
		runJob(function()
			local plan = Wiring.plan(Selection.sets.source, Selection.sets.target, Selection.nodes)
			showWireGhosts(plan)
			setStatus(string.format("會接 %d 條電線（每個來源接入每個目標）", #plan.wires) .. describeWires(plan), wiresColor(plan))
		end)
	end

	local function startWires()
		runJob(function()
			local T = theme()
			local plan = Wiring.plan(Selection.sets.source, Selection.sets.target, Selection.nodes)
			showWireGhosts(plan)
			local done, problems = Executor.wires(plan, report)
			clearGhosts()
			local text = string.format("%s：接上 %d / %d 條電線", State.cancel and "已停止" or "完成", done, #plan.wires)
			if #problems == 0 and not State.cancel then
				for _, kind in ipairs({ "source", "target" }) do
					for instance in pairs(Selection.sets[kind]) do
						if not table.find(plan.tooFar, instance) then
							Selection.sets[kind][instance] = nil
						end
					end
				end
				Selection.refresh()
				if #plan.tooFar > 0 then
					text ..= "\n太遠的物件仍保持選取"
				end
			end
			setStatus(text .. describeWires(plan) .. logProblems(problems), #problems > 0 and T.warn or wiresColor(plan))
		end)
	end

	-- ── 簡易操作面板建置（風格與字體完全統一於主介面） ──
	local function setBtnEnabled(object, enabled)
		object.Active, object.AutoButtonColor = enabled, enabled
		object.Interactable = enabled
		object.BackgroundTransparency = enabled and 0 or 0.55
		object.TextTransparency = enabled and 0 or 0.45
	end

	local function destroyLeftoverGuis()
		local roots = {}
		if type(gethui) == "function" then
			local ok, h = pcall(gethui)
			if ok and h then
				table.insert(roots, h)
			end
		end
		table.insert(roots, CoreGui)
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			table.insert(roots, pg)
		end
		for _, root in ipairs(roots) do
			local old = root:FindFirstChild(GUI_NAME)
			if old then
				pcall(function() old:Destroy() end)
			end
		end
	end

	local function buildUI()
		if ui.gui and ui.gui.Parent then
			return
		end
		destroyLeftoverGuis()

		local T = theme()
		local F = Scripttable.Font

		local function make(class, props, parent)
			local object = Instance.new(class)
			for key, value in pairs(props) do
				object[key] = value
			end
			object.Parent = parent
			return object
		end

		local function list(parent, direction, gap)
			return make("UIListLayout", {
				FillDirection = direction, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
			}, parent)
		end

		local function order(parent)
			return #parent:GetChildren()
		end

		local function mkBtn(parent, text, width, color, onClick, isBold)
			local props = {
				Text = text, Size = UDim2.new(width, width < 1 and -GAP / 2 or 0, 1, 0),
				BackgroundColor3 = color,
				TextColor3 = color == T.good and WORLD_COLORS.onGo or T.text,
				TextSize = 13, BorderSizePixel = 0, AutoButtonColor = true,
				LayoutOrder = order(parent), TextTruncate = Enum.TextTruncate.AtEnd,
			}
			if F then
				props.FontFace = isBold and F.bold or F.medium
			else
				props.Font = isBold and Enum.Font.GothamBold or Enum.Font.GothamMedium
			end
			local object = make("TextButton", props, parent)
			make("UICorner", { CornerRadius = UDim.new(0, 6) }, object)
			table.insert(State.connections, object.Activated:Connect(onClick))
			return object
		end

		local function mkRow(parent)
			local object = make("Frame", { Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, LayoutOrder = order(parent) }, parent)
			list(object, Enum.FillDirection.Horizontal, GAP)
			return object
		end

		local function mkCaption(parent, text)
			local props = {
				Text = text, Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1,
				TextColor3 = T.dim, LayoutOrder = order(parent), TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
			}
			if F then
				props.FontFace = F.medium
			else
				props.Font = Enum.Font.GothamMedium
			end
			return make("TextLabel", props, parent)
		end

		local gui = make("ScreenGui", {
			Name = GUI_NAME, ResetOnSpawn = false, DisplayOrder = 910,
			IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		})
		ui.gui = gui
		ui.container = make("Folder", { Name = "Selection" }, gui)

		local panel = make("Frame", {
			Position = UDim2.new(1, -WIDTH - 20, 0, 86), Size = UDim2.fromOffset(WIDTH, 0),
			AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = T.window,
			BorderSizePixel = 0, Active = true, Visible = false,
		}, gui)
		make("UICorner", { CornerRadius = UDim.new(0, 9) }, panel)
		make("UIStroke", { Color = T.button, Thickness = 1.2 }, panel)
		local scale = make("UIScale", {}, panel)
		ui.panel = panel

		-- 頂部標題列（可拖曳移動，含快速改鍵鈕與隱藏鈕）
		local header = make("Frame", {
			Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = T.bar, BorderSizePixel = 0, Active = true,
		}, panel)
		make("UICorner", { CornerRadius = UDim.new(0, 9) }, header)
		make("Frame", {
			Position = UDim2.new(0, 0, 1, -8), Size = UDim2.new(1, 0, 0, 8),
			BackgroundColor3 = T.bar, BorderSizePixel = 0,
		}, header)

		local titleProps = {
			Text = "🔌 管線／電線自動化", Position = UDim2.fromOffset(PAD, 0),
			Size = UDim2.new(1, -PAD * 2 - 114, 1, 0), BackgroundTransparency = 1,
			TextColor3 = T.text, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd, Active = true,
		}
		if F then
			titleProps.FontFace = F.bold
		else
			titleProps.Font = Enum.Font.GothamBold
		end
		local bar = make("TextLabel", titleProps, header)

		local keyBtnHolder = make("Frame", {
			Position = UDim2.new(1, -PAD - 108, 0, 7), Size = UDim2.fromOffset(74, 24), BackgroundTransparency = 1,
		}, header)
		ui.widgets.keyBtn = mkBtn(keyBtnHolder, "⌨ " .. currentKeyText(), 1, T.button, function()
			if Mainfunction.UI and Mainfunction.UI.startKeyCapture then
				Mainfunction.UI.startKeyCapture("pipeWireKey")
			end
		end, false)
		ui.widgets.keyBtn.TextSize = 11

		local closeHolder = make("Frame", {
			Position = UDim2.new(1, -PAD - 28, 0, 7), Size = UDim2.fromOffset(28, 24), BackgroundTransparency = 1,
		}, header)
		local closeBtn = mkBtn(closeHolder, "×", 1, T.row, function()
			mod.SetVisible(false)
		end, true)
		closeBtn.TextSize = 16

		local body = make("Frame", {
			Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		}, panel)
		make("UIPadding", {
			PaddingLeft = UDim.new(0, PAD), PaddingRight = UDim.new(0, PAD), PaddingBottom = UDim.new(0, PAD),
		}, body)
		list(body, Enum.FillDirection.Vertical, GAP)
		ui.body = body

		local tabRow = mkRow(body)
		for _, tab in ipairs({ { "pipe", "🔧 自動接管" }, { "wire", "⚡ 批量接電" } }) do
			ui.tabs[tab[1]] = mkBtn(tabRow, tab[2], 0.5, T.row, function()
				if State.page ~= tab[1] then
					State.page = tab[1]
					Selection.stop()
					mod.Refresh()
				end
			end, true)
		end

		local function buildPage(name)
			local page = make("Frame", {
				Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1, LayoutOrder = order(body),
			}, body)
			list(page, Enum.FillDirection.Vertical, GAP)
			ui.pages[name] = page
			return page
		end

		local function pickRow(parent, kind)
			local line = mkRow(parent)
			ui.widgets[kind] = mkBtn(line, "", 0.72, T.row, function()
				if Selection.kind == kind then
					Selection.stop()
					setStatus("已結束選取")
				else
					Selection.start(kind)
				end
			end, false)
			ui.widgets[kind .. "Clear"] = mkBtn(line, "清除", 0.28, T.button, function()
				Selection.clear(kind)
			end, false)
		end

		local function nodeRow(parent, kind)
			local frame = make("ScrollingFrame", {
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, BorderSizePixel = 0,
				LayoutOrder = order(parent), ScrollBarThickness = 3,
				ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X,
				CanvasSize = UDim2.new(), Visible = false,
			}, parent)
			list(frame, Enum.FillDirection.Horizontal, 6)
			local chips = { frame = frame, list = {}, names = {} }
			for index = 1, 17 do
				local chip = mkBtn(frame, "", 1, T.row, function()
					Selection.toggleNode(kind, chips.names[index])
				end, false)
				chip.Size, chip.AutomaticSize = UDim2.new(0, 34, 1, -4), Enum.AutomaticSize.X
				chip.TextTruncate = Enum.TextTruncate.None
				chip.TextSize = 12
				make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, chip)
				chips.list[index] = chip
			end
			ui.widgets[kind .. "Nodes"] = chips
		end

		-- 接管頁
		local pipePage = buildPage("pipe")
		mkCaption(pipePage, "1. 管線等級")
		local tierRow = mkRow(pipePage)
		ui.widgets.tiers = {}
		for tier, text in ipairs({ "1 級（流量 1）", "2 級（流量 20）" }) do
			ui.widgets.tiers[tier] = mkBtn(tierRow, text, 0.5, T.row, function()
				State.tier = tier
				if Scripttable.Settings then
					Scripttable.Settings.pipeWireTier = tier
				end
				if Mainfunction.App and Mainfunction.App.save then
					Mainfunction.App.save()
				end
				clearGhosts()
				mod.Refresh()
			end, false)
		end
		ui.widgets.retier = mkBtn(mkRow(pipePage), "", 1, T.row, function()
			State.retier = not State.retier
			clearGhosts()
			mod.Refresh()
		end, false)
		ui.widgets.shared = mkBtn(mkRow(pipePage), "", 1, T.row, function()
			State.shared = not State.shared
			if Scripttable.Settings then
				Scripttable.Settings.pipeWireShared = State.shared
			end
			if Mainfunction.App and Mainfunction.App.save then
				Mainfunction.App.save()
			end
			clearGhosts()
			mod.Refresh()
		end, false)
		ui.widgets.pipeCaption = mkCaption(pipePage, "")
		pickRow(pipePage, "pipe")
		mkCaption(pipePage, "3. 檢查後開始")
		local pipeActs = mkRow(pipePage)
		ui.widgets.pipePreview = mkBtn(pipeActs, "檢查並預覽", 0.5, T.button, previewPipes, false)
		ui.widgets.pipeStart = mkBtn(pipeActs, "開始接管", 0.5, T.good, startPipes, true)
		ui.widgets.undo = mkBtn(mkRow(pipePage), "", 1, T.row, undoPipes, false)

		-- 接電頁
		local wirePage = buildPage("wire")
		mkCaption(wirePage, "1. 來源：要送出電力的物件")
		pickRow(wirePage, "source")
		nodeRow(wirePage, "source")
		mkCaption(wirePage, "2. 目標：要接入的每個物件（不限次數）")
		pickRow(wirePage, "target")
		nodeRow(wirePage, "target")
		mkCaption(wirePage, "3. 檢查後開始")
		local wireActs = mkRow(wirePage)
		ui.widgets.wirePreview = mkBtn(wireActs, "檢查並預覽", 0.5, T.button, previewWires, false)
		ui.widgets.wireStart = mkBtn(wireActs, "開始接線", 0.5, T.good, startWires, true)

		-- 狀態與進度條卡片
		local card = make("Frame", {
			Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = T.panel,
			BorderSizePixel = 0, LayoutOrder = 100, ClipsDescendants = true,
		}, body)
		make("UICorner", { CornerRadius = UDim.new(0, 6) }, card)
		ui.statusBar = make("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = T.button, BorderSizePixel = 0 }, card)
		local statusProps = {
			Position = UDim2.fromOffset(10, 7), Size = UDim2.new(1, -16, 1, -18), BackgroundTransparency = 1,
			Text = "", TextColor3 = T.dim, TextSize = 12, TextWrapped = true, LineHeight = 1.15,
			TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		}
		if F then
			statusProps.FontFace = F.medium
		else
			statusProps.Font = Enum.Font.Gotham
		end
		ui.statusLabel = make("TextLabel", statusProps, card)
		local track = make("Frame", {
			Position = UDim2.new(0, 10, 1, -8), Size = UDim2.new(1, -20, 0, 4),
			BackgroundColor3 = T.row, BorderSizePixel = 0, Visible = false,
		}, card)
		ui.progress = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.good, BorderSizePixel = 0 }, track)

		ui.widgets.stop = mkBtn(make("Frame", {
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, LayoutOrder = 101,
		}, body), "停止執行", 1, WORLD_COLORS.stop, function()
			State.cancel = true
			setStatus("停止中，等這一步完成…", T.warn)
		end, true)

		-- 視窗縮放與標題列拖曳
		local function fit(position)
			local screen = workspace.CurrentCamera.ViewportSize
			scale.Scale = math.clamp((screen.Y - 100) / 560, 0.72, 1)
			if position then
				panel.Position = UDim2.fromOffset(
					math.clamp(position.X, 0, math.max(0, screen.X - WIDTH * scale.Scale)),
					math.clamp(position.Y, 0, math.max(0, screen.Y - 38))
				)
			end
		end
		fit()
		table.insert(State.connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			fit(panel.AbsolutePosition - gui.AbsolutePosition)
		end))

		local grab
		local function beginDrag(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				grab = UserInputService:GetMouseLocation() - (panel.AbsolutePosition - gui.AbsolutePosition)
			end
		end
		table.insert(State.connections, header.InputBegan:Connect(beginDrag))
		table.insert(State.connections, bar.InputBegan:Connect(beginDrag))
		table.insert(State.connections, UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				grab = nil
			end
		end))
		table.insert(State.connections, UserInputService.InputChanged:Connect(function(input)
			if grab and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				fit(UserInputService:GetMouseLocation() - grab)
			end
		end))

		if Mainfunction.mountHiddenGui then
			Mainfunction.mountHiddenGui(gui)
		else
			local ok = pcall(function()
				gui.Parent = type(gethui) == "function" and gethui() or CoreGui
			end)
			if not ok or not gui.Parent then
				gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
			end
		end
	end

	function mod.RefreshKeyLabel()
		local T = theme()
		local btn = ui.widgets.keyBtn
		if not btn then
			return
		end
		local capturing = Mainfunction.UI and Mainfunction.UI.capturingKey == "pipeWireKey"
		btn.Text = capturing and "請按鍵..." or ("⌨ " .. currentKeyText())
		btn.BackgroundColor3 = capturing and T.warn or T.button
		btn.TextColor3 = capturing and WORLD_COLORS.onGo or T.text
	end

	function mod.Refresh()
		if not ui.gui then
			return
		end
		local T = theme()
		for name, page in pairs(ui.pages) do
			page.Visible = name == State.page
			ui.tabs[name].BackgroundColor3 = name == State.page and T.accent or T.row
		end
		local counts = {}
		for kind, set in pairs(Selection.sets) do
			counts[kind] = setCount(set)
			local pick = ui.widgets[kind]
			local picking = Selection.kind == kind
			pick.Text = picking and string.format("完成選取（%d）", counts[kind])
				or string.format("%s（%d）", kind == "pipe" and "選取範圍" or kind == "source" and "選取來源" or "選取目標", counts[kind])
			pick.BackgroundColor3 = picking and T.accent or T.row
			setBtnEnabled(pick, not State.busy)
			setBtnEnabled(ui.widgets[kind .. "Clear"], not State.busy and counts[kind] > 0)
		end
		for _, kind in ipairs({ "source", "target" }) do
			local names, chosen = Selection.nodeNames(kind), Selection.nodes[kind]
			local chips = ui.widgets[kind .. "Nodes"]
			chips.frame.Visible = #names > 0
			for index, chip in ipairs(chips.list) do
				local name = names[index - 1]
				local on = index == 1 and not chosen or (chosen ~= nil and name ~= nil and chosen[name] == true)
				chips.names[index] = name
				chip.Visible = index == 1 or name ~= nil
				chip.Text = index == 1 and "全部節點" or name and shortName(name) or ""
				chip.BackgroundColor3 = on and T.accent or T.row
				setBtnEnabled(chip, not State.busy)
			end
		end
		ui.widgets.pipeCaption.Text = counts.pipe == 0 and "2. 範圍：整個廠區（可不選）" or "2. 範圍：選取的物件（附近同料管線會自動接上）"
		for tier, object in ipairs(ui.widgets.tiers) do
			object.BackgroundColor3 = State.tier == tier and T.accent or T.row
			setBtnEnabled(object, not State.busy)
		end
		ui.widgets.retier.Text = not State.retier and "既有管線：保留原等級"
			or counts.pipe == 0 and "既有管線：換等級（請先選取範圍）"
			or string.format("既有管線：選取的換成 %d 級", State.tier)
		ui.widgets.retier.BackgroundColor3 = State.retier and T.accent or T.row
		setBtnEnabled(ui.widgets.retier, not State.busy)
		ui.widgets.shared.Text = State.shared and "選取的同料機器：併成一條共用管" or "選取的同料機器：各自就近接"
		ui.widgets.shared.BackgroundColor3 = State.shared and T.accent or T.row
		setBtnEnabled(ui.widgets.shared, not State.busy)
		setBtnEnabled(ui.widgets.pipePreview, not State.busy)
		setBtnEnabled(ui.widgets.pipeStart, not State.busy)
		ui.widgets.undo.Text = State.undoArmed and string.format("再按一次，拆除 %d 節", #State.placed) or "拆除上次鋪的管"
		ui.widgets.undo.BackgroundColor3 = State.undoArmed and WORLD_COLORS.stop or T.row
		setBtnEnabled(ui.widgets.undo, not State.busy and #State.placed > 0)

		local wiresReady = not State.busy and counts.source > 0 and counts.target > 0
		setBtnEnabled(ui.widgets.wirePreview, wiresReady)
		setBtnEnabled(ui.widgets.wireStart, wiresReady)
		ui.widgets.stop.Visible = State.busy
		mod.RefreshKeyLabel()
	end

	function mod.IsVisible()
		return ui.panel ~= nil and ui.panel.Visible == true
	end

	function mod.SetVisible(visible)
		if not ui.panel then
			return
		end
		ui.panel.Visible = visible == true
		if not ui.panel.Visible then
			Selection.stop()
		else
			mod.Refresh()
		end
		refreshToolsIfOpen()
	end

	function mod.Toggle()
		mod.SetVisible(not mod.IsVisible())
	end

	function mod.OpenPage(pageName)
		if pageName == "pipe" or pageName == "wire" then
			if State.page ~= pageName then
				State.page = pageName
				Selection.stop()
			end
		end
		mod.SetVisible(true)
	end

	function mod.Init(raw)
		State.alive = true
		State.tier = (Scripttable.Settings and Scripttable.Settings.pipeWireTier == 2) and 2 or 1
		State.shared = not (Scripttable.Settings and Scripttable.Settings.pipeWireShared == false)
		if not Recipes.loadFromRaw(raw) then
			Recipes.loadIsolated()
		end
		if not State.alive then
			return
		end
		buildUI()
		mod.Refresh()
		setStatus("選好等級後按「檢查並預覽」，場上會標出管線與流向；按「" .. currentKeyText() .. "」可快速開關面板")
	end

	function mod.Cleanup()
		if not State.alive and not ui.gui then
			return
		end
		State.alive, State.cancel = false, true
		Selection.stop()
		for _, connection in ipairs(State.connections) do
			pcall(function() connection:Disconnect() end)
		end
		table.clear(State.connections)
		clearGhosts()
		clearSelectionPlates()
		if ui.gui then
			pcall(function() ui.gui:Destroy() end)
			ui.gui = nil
		end
		ui.panel, ui.body, ui.statusLabel, ui.statusBar, ui.progress = nil, nil, nil, nil, nil
		if Scripttable.Env and Scripttable.Env.__IndustrialistPipeWireAuto == mod then
			Scripttable.Env.__IndustrialistPipeWireAuto = nil
		end
	end

	mod.Unload = mod.Cleanup
	Mainfunction.PipeWireAuto = mod
end

-- ═══════════════════════════════════════════════════════════════
--  D. 藍圖複製貼上模組（整合自 Industrialist藍圖複製貼上.lua + 自動複製列表 + 2 級本地儲存）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupBlueprint()
	local RS = Gametable.Services.ReplicatedStorage
	local RunService = Gametable.Services.RunService
	local UIS = Gametable.Services.UserInputService
	local HttpService = Gametable.Services.HttpService
	local LocalPlayer = Gametable.LocalPlayer
	local PlayerGui = Gametable.PlayerGui

	local PlacementSys = RS:WaitForChild("PlacementSystem")
	local PlaceBind = PlacementSys:WaitForChild("PlaceBind")
	local BuildingsRoot = PlacementSys:WaitForChild("Buildings")
	local GROUND_Y = Gametable.Const.GROUND_Y
	local MATCH_ROUNDS = 3 -- 貼上後最多核對幾輪
	local MATCH_DELAY = 0.08

	local bpState = {
		Current = nil,
		History = {},         -- 自動複製物件歷史列表：{ { bp, capturedAt, savedName } }（索引 1 永遠是「上次複製」）
		SavedFiles = {},      -- 本地已儲存藍圖快取：{ { name, path, totalParts, connections, estimatedCost } }
		Rotation = 0,
		Previewing = false,
		Placing = false,
		CaptureCancelled = false,
		PreviewPos = Vector3.zero,
		GhostFolder = nil,
		Ghosts = {},
		AnchorParts = {},
		RenderConn = nil,
		InputConn = nil,
		StatusText = "準備就緒",
	}
	Scripttable.Blueprint = bpState

	local function notify(msg)
		if Mainfunction.UI and Mainfunction.UI.toast then
			Mainfunction.UI.toast(msg)
		else
			print("[藍圖]", msg)
		end
	end

	local function refreshToolsIfOpen()
		if Scripttable.Planner and Scripttable.Planner.view == "tools" and Mainfunction.UI and Mainfunction.UI.renderTools then
			pcall(Mainfunction.UI.renderTools)
		end
	end

	local function setStatus(text)
		bpState.StatusText = text
		if Scripttable.UI and Scripttable.UI.bpStatusLabel and Scripttable.UI.bpStatusLabel.Parent then
			Scripttable.UI.bpStatusLabel.Text = text
		end
	end

	local function roundN(v, d)
		local m = 10 ^ d
		return math.round(v * m) / m
	end

	local function serializeCF(cf)
		local t = { cf:GetComponents() }
		for i = 1, 12 do
			t[i] = roundN(t[i], 4)
		end
		return t
	end

	local function deserializeCF(arr)
		return CFrame.new(table.unpack(arr))
	end

	local function positiveModulo(value, divisor)
		return ((value % divisor) + divisor) % divisor
	end

	local function snapToGrid(v3, gridSize, origin)
		if gridSize <= 0 then
			return v3
		end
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

	local function findTemplate(category, name)
		local catFolder = BuildingsRoot:FindFirstChild(category)
		if catFolder then
			local t = catFolder:FindFirstChild(name)
			if t then return t end
		end
		for _, folder in ipairs(BuildingsRoot:GetChildren()) do
			if folder:IsA("Folder") or folder:IsA("Model") then
				local t = folder:FindFirstChild(name)
				if t then return t end
			end
		end
		return nil
	end

	local function parseWorldPosition(text)
		if type(text) ~= "string" then return nil end
		local x, y, z = text:match("^%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*,%s*([%-%d%.]+)%s*$")
		if not x then return nil end
		return Vector3.new(tonumber(x), tonumber(y), tonumber(z))
	end

	local function parseArrowBodyTarget(text)
		if type(text) ~= "string" then return nil, nil end
		local targetModelName, targetPortName = text:match("^ArrowBody(%d+)(.+)$")
		if targetModelName and targetPortName and targetPortName ~= "" then
			return targetModelName, targetPortName
		end
		return nil, nil
	end

	local function getConnectionKind(decoration)
		if not decoration then return nil end
		local dName = string.lower(decoration.Name)
		if dName == "pipe" then
			return "Pipe"
		elseif dName == "power" or dName == "wire" then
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

	local function getTemplateBaseSize(template)
		if not template then return Vector3.new(4, 0.15, 4) end
		local base = template:FindFirstChild("Base")
		if base and base:IsA("BasePart") then return base.Size end
		local ok, _, size = pcall(function() return template:GetBoundingBox() end)
		if ok and size then return size end
		return Vector3.new(4, 0.15, 4)
	end

	-- 安全檔名清理：保留繁體中文與英數，只濾除 Windows 禁用字元
	local function sanitizeFilename(name)
		local cleaned = tostring(name or ""):gsub("[<>:\"/\\|%?%*]", "_"):gsub("^%s+", ""):gsub("%s+$", "")
		if cleaned == "" then
			cleaned = "Blueprint_" .. os.date("%Y%m%d_%H%M%S")
		end
		return cleaned
	end

	-- 為自動複製藍圖產生友善的預設名稱（依出現最多的非管線機器命名）
	local function suggestBlueprintName(bp)
		local counts = {}
		local bestName, bestCount = nil, 0
		for _, e in ipairs(bp.entries or {}) do
			if e.category ~= "Pipes" then
				counts[e.name] = (counts[e.name] or 0) + 1
				if counts[e.name] > bestCount then
					bestName, bestCount = e.name, counts[e.name]
				end
			end
		end
		if bestName then
			local db = Scripttable.Planner and Scripttable.Planner.db
			local zh = (db and db.machines[bestName] and db.machines[bestName].zh)
				or Gametable.Const.MACHINE_ZH[bestName]
				or bestName
			return string.format("%s_%d物件", zh, bp.totalParts or #(bp.entries or {}))
		end
		return "藍圖_" .. os.date("%m%d_%H%M%S")
	end

	-- ── 1) Capturer ──
	local Capturer = {}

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
			for _, object in ipairs(objects) do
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
		if gui and gui.Enabled and type(getnilinstances) == "function" then
			local expected = tonumber(string.match(gui.Frame.MainFrame.TextLabel.Text, "%d+"))
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { plots }
			for _, part in ipairs(getnilinstances()) do
				if part.Name == "DragSelectionPart" and part:IsA("BasePart") then
					local parts = workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.new(0, 4, 0), params)
					local dragged = collect(parts, function() return true end)
					if #dragged == expected then return dragged end
				end
			end
			return {}
		end

		return collect(inPlots, function(object)
			return object:IsA("Highlight") and object.FillColor == Color3.new(1, 0, 0)
		end)
	end

	function Capturer.extractModelData(model)
		local attrs = model:GetAttributes()
		local pivot = model:GetPivot()
		local base = model:FindFirstChild("Base")
		local boundsCF, boundsSize
		local hasBaseBounds = false
		if base and base:IsA("BasePart") then
			-- 優先記錄底座 Base 幾何，避免風力發電機葉片旋轉或外接電線撐大外框
			boundsCF = pivot:ToObjectSpace(base.CFrame)
			boundsSize = base.Size
			hasBaseBounds = true
		else
			local bbCF, bbSize = model:GetBoundingBox()
			boundsCF = pivot:ToObjectSpace(bbCF)
			boundsSize = bbSize
		end
		return {
			id = attrs.ID or "0",
			name = attrs.Name or model.Name,
			category = attrs.Category or "Unknown",
			tier = attrs.Tier or 1,
			price = attrs.Price or 0,
			betterAngle = attrs.BetterAngle or false,
			pivot = pivot,
			boundsCF = boundsCF,
			boundsSize = boundsSize,
			hasBaseBounds = hasBaseBounds,
		}
	end

	function Capturer.captureConnections(selectedModels)
		local modelByName, ports, portSeen = {}, {}, {}
		local rawArrowConnections, rawPosConnections = {}, {}

		for index, model in ipairs(selectedModels) do
			modelByName[model.Name] = { index = index, model = model }
			for _, child in ipairs(model:GetChildren()) do
				if child:IsA("BasePart") then
					local lowerName = string.lower(child.Name)
					if lowerName:find("pipe", 1, true) or lowerName:find("connector", 1, true) then
						local key = tostring(index) .. ":" .. child.Name
						if not portSeen[key] then
							portSeen[key] = true
							table.insert(ports, { index = index, part = child, partName = child.Name, position = child.Position })
						end
					end
				end
			end

			for _, valueObject in ipairs(model:GetDescendants()) do
				if valueObject:IsA("ObjectValue") then
					local kind = getConnectionKind(valueObject.Value)
					local portPart = getOwningPortPart(valueObject, model)
					if kind and portPart then
						local targetModelName, targetPortName = parseArrowBodyTarget(valueObject.Name)
						if targetModelName and targetPortName then
							table.insert(rawArrowConnections, {
								fromIndex = index, fromPart = portPart.Name,
								targetModelName = targetModelName, targetPortName = targetPortName, kind = kind,
							})
						else
							local endpoint = parseWorldPosition(valueObject.Name)
							if endpoint then
								local key = tostring(index) .. ":" .. portPart.Name
								if not portSeen[key] then
									portSeen[key] = true
									table.insert(ports, { index = index, part = portPart, partName = portPart.Name, position = portPart.Position })
								end
								table.insert(rawPosConnections, {
									fromIndex = index, fromPart = portPart, targetPosition = endpoint, kind = kind,
								})
							end
						end
					end
				end
			end
		end

		local connections, seen = {}, {}
		local function addConnection(kind, aIndex, aPart, bIndex, bPart)
			if aIndex == bIndex then return end
			local left = tostring(aIndex) .. ":" .. aPart
			local right = tostring(bIndex) .. ":" .. bPart
			local key = kind .. ":" .. (left < right and (left .. "|" .. right) or (right .. "|" .. left))
			if not seen[key] then
				seen[key] = true
				table.insert(connections, { kind = kind, fromIndex = aIndex, fromPart = aPart, toIndex = bIndex, toPart = bPart })
			end
		end

		for _, raw in ipairs(rawArrowConnections) do
			local targetEntry = modelByName[raw.targetModelName]
			if targetEntry and targetEntry.index ~= raw.fromIndex then
				local tm = targetEntry.model
				local tp = tm:FindFirstChild(raw.targetPortName) or tm:FindFirstChild(raw.targetPortName, true)
				if tp and tp:IsA("BasePart") then
					addConnection(raw.kind, raw.fromIndex, raw.fromPart, targetEntry.index, tp.Name)
				end
			end
		end

		for _, raw in ipairs(rawPosConnections) do
			local best, bestDist
			for _, cand in ipairs(ports) do
				if cand.index ~= raw.fromIndex then
					local d = (cand.position - raw.targetPosition).Magnitude
					local limit = raw.kind == "Pipe" and 2.0 or 0.8
					if d <= limit and (not bestDist or d < bestDist) then
						best, bestDist = cand, d
					end
				end
			end
			if best then
				addConnection(raw.kind, raw.fromIndex, raw.fromPart.Name, best.index, best.partName)
			end
		end

		return connections
	end

	function Capturer.captureFromNativePreview()
		if bpState.Placing then
			notify("⚠️ 建造進行中，無法複製")
			return nil
		end
		bpState.CaptureCancelled = false
		setStatus("⏳ 正在讀取刪除工具選取的建物...")

		local selectedModels = Capturer.findSelectedModels()
		if #selectedModels == 0 then
			task.wait(0.4)
			if bpState.CaptureCancelled then return nil end
			selectedModels = Capturer.findSelectedModels()
		end
		if #selectedModels == 0 then
			setStatus("❌ 未偵測到選取建物")
			notify("❌ 請先用遊戲「刪除工具」點選或框選建物後再按複製")
			return nil
		end

		local entries, totalPrice, categoryStats = {}, 0, {}
		local connections = Capturer.captureConnections(selectedModels)
		for _, model in ipairs(selectedModels) do
			local data = Capturer.extractModelData(model)
			table.insert(entries, data)
			totalPrice = totalPrice + (tonumber(data.price) or 0)
			categoryStats[data.category] = (categoryStats[data.category] or 0) + 1
		end

		local sx, sz = 0, 0
		for _, e in ipairs(entries) do
			sx = sx + e.pivot.X
			sz = sz + e.pivot.Z
		end
		local centerCF = CFrame.new(sx / #entries, GROUND_Y, sz / #entries)
		local anchorCF = CFrame.new(entries[1].pivot.X, GROUND_Y, entries[1].pivot.Z)
		local anchorToCenter = anchorCF:ToObjectSpace(centerCF).Position
		local gridOrigins = {
			["2"] = getGridOriginFromPivot(anchorCF, 2),
			["4"] = getGridOriginFromPivot(anchorCF, 4),
		}

		local bpEntries = {}
		for _, entry in ipairs(entries) do
			table.insert(bpEntries, {
				id = entry.id,
				name = entry.name,
				category = entry.category,
				tier = entry.tier,
				price = entry.price,
				betterAngle = entry.betterAngle,
				cf = serializeCF(anchorCF:ToObjectSpace(entry.pivot)),
				boundsCF = serializeCF(entry.boundsCF),
				boundsSize = {
					roundN(entry.boundsSize.X, 4),
					roundN(entry.boundsSize.Y, 4),
					roundN(entry.boundsSize.Z, 4),
				},
				hasBaseBounds = entry.hasBaseBounds or nil,
			})
		end

		local bp = {
			name = "Blueprint_" .. os.date("%Y%m%d_%H%M%S"),
			created = os.time(),
			version = 1,
			totalParts = #bpEntries,
			estimatedCost = totalPrice,
			categoryStats = categoryStats,
			center = { roundN(centerCF.X, 2), roundN(centerCF.Y, 4), roundN(centerCF.Z, 2) },
			anchorToCenter = { roundN(anchorToCenter.X, 4), roundN(anchorToCenter.Y, 4), roundN(anchorToCenter.Z, 4) },
			gridOrigins = gridOrigins,
			connections = connections,
			entries = bpEntries,
		}
		bp.suggestedName = suggestBlueprintName(bp)

		bpState.Current = bp
		-- 自動推入「複製物件自動列表」最頂端（索引 1 即「上次複製」）
		table.insert(bpState.History, 1, {
			bp = bp,
			capturedAt = os.date("%H:%M:%S"),
			savedName = nil,
		})
		while #bpState.History > 20 do
			table.remove(bpState.History)
		end

		local costText = Mainfunction.U and Mainfunction.U.comma(totalPrice) or tostring(totalPrice)
		setStatus(string.format("✅ 已複製 %d 物件｜%d 連線｜預估 $%s", #bpEntries, #connections, costText))
		notify(string.format("✅ 已複製 %d 個物件、%d 條連線（預估 $%s）", #bpEntries, #connections, costText))
		refreshToolsIfOpen()
		return bp
	end

	-- ── 2) Storage ──
	local Storage = {}

	function Storage.folder()
		return Scripttable.Files.BlueprintFolder
	end

	function Storage.ensureFolder()
		if type(isfolder) == "function" and type(makefolder) == "function" then
			if not isfolder(Storage.folder()) then
				pcall(makefolder, Storage.folder())
			end
		end
	end

	function Storage.serialize(bp)
		local ok, json = pcall(function()
			return HttpService:JSONEncode(bp)
		end)
		return ok and json or nil
	end

	function Storage.deserialize(jsonStr)
		local ok, data = pcall(function()
			return HttpService:JSONDecode(jsonStr)
		end)
		if ok and type(data) == "table" and type(data.entries) == "table" then
			data.totalParts = data.totalParts or #data.entries
			if not data.estimatedCost then
				local sum = 0
				for _, e in ipairs(data.entries) do
					sum = sum + (tonumber(e.price) or 0)
				end
				data.estimatedCost = sum
			end
			return data
		end
		return nil
	end

	function Storage.saveToFile(bp, rawName)
		Storage.ensureFolder()
		local cleanName = sanitizeFilename(rawName or bp.suggestedName or bp.name)
		bp.name = cleanName
		local path = Storage.folder() .. "/" .. cleanName .. ".json"
		local json = Storage.serialize(bp)
		if not json or type(writefile) ~= "function" then
			notify("❌ 儲存失敗：執行器不支援 writefile 或序列化錯誤")
			return false
		end
		local ok, err = pcall(writefile, path, json)
		if ok then
			for _, rec in ipairs(bpState.History) do
				if rec.bp == bp then
					rec.savedName = cleanName
				end
			end
			Storage.refreshList()
			notify("💾 已儲存本地藍圖：" .. cleanName)
			refreshToolsIfOpen()
			return true
		end
		notify("❌ 儲存失敗：" .. tostring(err))
		return false
	end

	function Storage.loadFromFile(path, silent)
		if type(readfile) ~= "function" then
			notify("❌ 執行器不支援 readfile")
			return nil
		end
		local ok, content = pcall(readfile, path)
		if not ok then
			notify("❌ 讀取失敗：" .. tostring(content))
			return nil
		end
		local bp = Storage.deserialize(content)
		if bp and not silent then
			bpState.Current = bp
			setStatus(string.format("📂 已載入：%s（%d 物件）", bp.name or "?", bp.totalParts or 0))
			notify(string.format("📂 已載入藍圖：%s（%d 物件）", bp.name or "?", bp.totalParts or 0))
			refreshToolsIfOpen()
		end
		return bp
	end

	function Storage.deleteFile(path)
		if type(delfile) ~= "function" then
			return false
		end
		local ok = pcall(delfile, path)
		if ok then
			Storage.refreshList()
			refreshToolsIfOpen()
		end
		return ok
	end

	function Storage.renameFile(oldPath, newRawName)
		local bp = Storage.loadFromFile(oldPath, true)
		if not bp then
			return false
		end
		local newName = sanitizeFilename(newRawName)
		local newPath = Storage.folder() .. "/" .. newName .. ".json"
		if newPath == oldPath then
			return true
		end
		if Storage.saveToFile(bp, newName) then
			pcall(function()
				if type(delfile) == "function" then
					delfile(oldPath)
				end
			end)
			Storage.refreshList()
			refreshToolsIfOpen()
			return true
		end
		return false
	end

	function Storage.refreshList()
		Storage.ensureFolder()
		local files = {}
		if type(listfiles) == "function" then
			local ok, list = pcall(listfiles, Storage.folder())
			if ok and type(list) == "table" then
				for _, fpath in ipairs(list) do
					if type(fpath) == "string" and fpath:match("%.json$") then
						local name = fpath:match("([^/\\]+)%.json$") or fpath
						local parts, conns, cost = 0, 0, 0
						if type(readfile) == "function" then
							local okR, raw = pcall(readfile, fpath)
							if okR and type(raw) == "string" then
								local meta = Storage.deserialize(raw)
								if meta then
									parts = meta.totalParts or #meta.entries
									conns = meta.connections and #meta.connections or 0
									cost = meta.estimatedCost or 0
								end
							end
						end
						table.insert(files, {
							name = name, path = fpath,
							totalParts = parts, connections = conns, estimatedCost = cost,
						})
					end
				end
			end
		end
		table.sort(files, function(a, b) return a.name < b.name end)
		bpState.SavedFiles = files
		return files
	end

	function Storage.copyToClipboard(bp)
		local json = Storage.serialize(bp)
		if json and type(setclipboard) == "function" then
			pcall(setclipboard, json)
			notify("📎 藍圖 JSON 已複製到剪貼簿")
			return true
		end
		notify("❌ 執行器不支援 setclipboard")
		return false
	end

	-- ── 3) Previewer（統一薄底板預覽＋金色中心十字定位標記，完全過濾葉片與電線） ──
	local Previewer = {}

	local function flatYawOf(cf)
		local lv = cf.LookVector
		local flat = Vector3.new(lv.X, 0, lv.Z)
		if flat.Magnitude > 1e-4 then
			return math.atan2(-flat.X, -flat.Z)
		end
		local _, ry, _ = cf:ToOrientation()
		return ry
	end

	local function getBaseFootprint(template, entry)
		local h = 0.50
		local inset = 0.08
		-- 優先使用模板的 Base 底座（相容舊版已存藍圖，絕不包到風機葉片或電線）
		if template then
			local base = template:FindFirstChild("Base")
			if base and base:IsA("BasePart") then
				local relCF = template:GetPivot():ToObjectSpace(base.CFrame)
				local sx = math.max(0.5, base.Size.X - inset)
				local sz = math.max(0.5, base.Size.Z - inset)
				local ry = flatYawOf(relCF)
				local flatCF = CFrame.new(relCF.Position.X, h / 2, relCF.Position.Z) * CFrame.Angles(0, ry, 0)
				return Vector3.new(sx, h, sz), flatCF
			end
		end
		-- 若找不到模板，則使用複製時記錄的 Base 底座資訊
		if entry and entry.hasBaseBounds and entry.boundsSize and entry.boundsCF then
			local bSize = Vector3.new(table.unpack(entry.boundsSize))
			local bCF = deserializeCF(entry.boundsCF)
			local ry = flatYawOf(bCF)
			local flatCF = CFrame.new(bCF.Position.X, h / 2, bCF.Position.Z) * CFrame.Angles(0, ry, 0)
			return Vector3.new(math.max(0.5, bSize.X - inset), h, math.max(0.5, bSize.Z - inset)), flatCF
		end
		local baseSize = getTemplateBaseSize(template)
		local boundsCF = entry and entry.boundsCF and deserializeCF(entry.boundsCF) or CFrame.new(0, h / 2, 0)
		local ry = flatYawOf(boundsCF)
		local flatCF = CFrame.new(boundsCF.Position.X, h / 2, boundsCF.Position.Z) * CFrame.Angles(0, ry, 0)
		return Vector3.new(math.max(0.5, baseSize.X - inset), h, math.max(0.5, baseSize.Z - inset)), flatCF
	end

	function Previewer.createGhosts(bp)
		if bpState.GhostFolder then
			pcall(function() bpState.GhostFolder:Destroy() end)
		end
		local folder = Instance.new("Folder")
		folder.Name = "BlueprintGhostPreview"
		folder.Parent = workspace
		bpState.GhostFolder = folder
		bpState.Ghosts = {}
		bpState.AnchorParts = {}

		-- 統一比照產線檢測／管線選取使用「薄底板預覽」（半透明底座 Part + 細 SelectionBox 邊框）
		for i, entry in ipairs(bp.entries) do
			local template = findTemplate(entry.category, entry.name)
			local ghostSize, ghostRelCF = getBaseFootprint(template, entry)

			local isPipe = (entry.category == "Pipes")
			local fillColor = isPipe and Color3.fromRGB(70, 185, 245) or Color3.fromRGB(65, 215, 130)
			local lineColor = isPipe and Color3.fromRGB(130, 230, 255) or Color3.fromRGB(115, 255, 175)

			local part = Instance.new("Part")
			part.Name = "Ghost_" .. i
			part.Size = ghostSize
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Material = Enum.Material.SmoothPlastic
			part.Transparency = 0.56
			part.Color = fillColor
			part.CastShadow = false
			part.Parent = folder

			local sb = Instance.new("SelectionBox")
			sb.Adornee = part
			sb.LineThickness = 0.055
			sb.Color3 = lineColor
			sb.Transparency = 0.12
			sb.SurfaceColor3 = fillColor
			sb.SurfaceTransparency = 0.82
			sb.Parent = part

			table.insert(bpState.Ghosts, {
				part = part,
				relativeCF = deserializeCF(entry.cf),
				boundsCF = ghostRelCF,
				entry = entry,
			})
		end

		-- 金色中心定位十字準星 + 垂直標記柱
		local anchorColor = Color3.fromRGB(255, 215, 65)
		local function mkMarker(name, size, offset)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Material = Enum.Material.Neon
			p.Transparency = 0.2
			p.Color = anchorColor
			p.CastShadow = false
			p.Parent = folder
			table.insert(bpState.AnchorParts, { part = p, offset = offset })
		end
		mkMarker("AnchorCrossX", Vector3.new(4.5, 0.18, 0.28), Vector3.new(0, 0.8, 0))
		mkMarker("AnchorCrossZ", Vector3.new(0.28, 0.18, 4.5), Vector3.new(0, 0.8, 0))
		mkMarker("AnchorPin", Vector3.new(0.25, 5.0, 0.25), Vector3.new(0, 3.3, 0))
	end

	local function getMouseWorldPos()
		local camera = workspace.CurrentCamera
		local mousePos = UIS:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { bpState.GhostFolder, LocalPlayer.Character }
		local res = workspace:Raycast(ray.Origin, ray.Direction * 5000, params)
		if res then
			return Vector3.new(res.Position.X, GROUND_Y, res.Position.Z)
		end
		if math.abs(ray.Direction.Y) > 0.001 then
			local t = (GROUND_Y - ray.Origin.Y) / ray.Direction.Y
			if t > 0 then
				local p = ray.Origin + ray.Direction * t
				return Vector3.new(p.X, GROUND_Y, p.Z)
			end
		end
		return Vector3.new(0, GROUND_Y, 0)
	end

	function Previewer.updatePositions()
		if not bpState.Previewing or #bpState.Ghosts == 0 then return end
		local bp = bpState.Current
		local gridSize = Scripttable.Settings.bpGridSize == nil and 2 or Scripttable.Settings.bpGridSize
		local cursorPos = getMouseWorldPos()
		local anchorToCenterData = bp and bp.anchorToCenter
		local hasAnchor = anchorToCenterData and #anchorToCenterData >= 3
		local anchorToCenter = hasAnchor and Vector3.new(table.unpack(anchorToCenterData)) or Vector3.zero
		local rotCF = CFrame.Angles(0, math.rad(bpState.Rotation), 0)
		local rotatedOffset = rotCF:VectorToWorldSpace(anchorToCenter)

		local originData = bp and bp.gridOrigins and bp.gridOrigins[tostring(gridSize)]
		if not originData and bp and bp.center and gridSize > 0 then
			originData = {
				roundN(positiveModulo(bp.center[1], gridSize), 4),
				roundN(positiveModulo(bp.center[3], gridSize), 4),
			}
		end
		local gridOrigin = originData and Vector3.new(originData[1], 0, originData[2]) or Vector3.zero
		local anchorPos = hasAnchor and (cursorPos - rotatedOffset) or cursorPos
		anchorPos = snapToGrid(anchorPos, gridSize, gridOrigin)
		bpState.PreviewPos = anchorPos

		local baseCF = CFrame.new(anchorPos)
		for _, ghost in ipairs(bpState.Ghosts) do
			ghost.part.CFrame = (baseCF * rotCF * ghost.relativeCF) * ghost.boundsCF
		end
		local centerWorld = anchorPos + rotatedOffset
		for _, mk in ipairs(bpState.AnchorParts) do
			mk.part.CFrame = CFrame.new(centerWorld + mk.offset)
		end
	end

	function Previewer.start(bp, collapseWindow)
		if bp then
			bpState.Current = bp
		end
		if not bpState.Current or not bpState.Current.entries or #bpState.Current.entries == 0 then
			notify("❌ 無有效藍圖可預覽")
			return
		end
		Previewer.stop()
		bpState.Previewing = true
		Previewer.createGhosts(bpState.Current)
		bpState.RenderConn = RunService.RenderStepped:Connect(Previewer.updatePositions)
		setStatus(string.format("👻 預覽中（%d 物件｜R 旋轉｜G 網格｜點擊／Enter 建造｜Esc 取消）", #bpState.Current.entries))
		notify(string.format("👻 預覽模式｜%d 物件｜R=旋轉 G=網格 左鍵/Enter=確認 Esc=取消", #bpState.Current.entries))
		if collapseWindow and Mainfunction.UI and Mainfunction.UI.setVisible then
			Mainfunction.UI.setVisible(false)
		end
		refreshToolsIfOpen()
	end

	function Previewer.stop()
		bpState.Previewing = false
		if bpState.RenderConn then
			pcall(function() bpState.RenderConn:Disconnect() end)
			bpState.RenderConn = nil
		end
		table.clear(bpState.Ghosts)
		table.clear(bpState.AnchorParts)
		if bpState.GhostFolder then
			pcall(function() bpState.GhostFolder:Destroy() end)
			bpState.GhostFolder = nil
		end
	end

	function Previewer.rotate()
		bpState.Rotation = (bpState.Rotation + 90) % 360
		notify("🔄 藍圖旋轉：" .. bpState.Rotation .. "°")
		refreshToolsIfOpen()
	end

	function Previewer.cycleGrid()
		local g = Scripttable.Settings.bpGridSize == nil and 2 or Scripttable.Settings.bpGridSize
		Scripttable.Settings.bpGridSize = (g == 0 and 2) or (g == 2 and 4) or 0
		if Mainfunction.App and Mainfunction.App.save then
			Mainfunction.App.save()
		end
		notify("📐 藍圖網格：" .. (Scripttable.Settings.bpGridSize == 0 and "關閉" or tostring(Scripttable.Settings.bpGridSize)))
		refreshToolsIfOpen()
	end

	function Previewer.toggleMode()
		Scripttable.Settings.bpPreviewMode = "base"
		if Mainfunction.App and Mainfunction.App.save then
			Mainfunction.App.save()
		end
		if bpState.Previewing and bpState.Current then
			Previewer.createGhosts(bpState.Current)
			Previewer.updatePositions()
		end
		notify("👁️ 藍圖預覽統一使用薄底板（自動過濾葉片與電線）")
		refreshToolsIfOpen()
	end

	-- ── 4) Placer ──
	local Placer = {}

	local function getPlotModels()
		local plots = workspace:FindFirstChild("Plots")
		local result = {}
		if not plots then return result end
		for _, folder in ipairs(plots:GetChildren()) do
			if folder:IsA("Folder") then
				for _, model in ipairs(folder:GetChildren()) do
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
		local catFolder = plots and plots:FindFirstChild(entry.category)
		if not catFolder then return nil end
		local best, bestDist
		for _, model in ipairs(catFolder:GetChildren()) do
			if model:IsA("Model") and not beforeModels[model] and not usedModels[model] then
				local nameAttr = model:GetAttribute("Name")
				local sameName = nameAttr == entry.name or model.Name == entry.name
					or (entry.id ~= nil and tostring(entry.id) ~= "0" and tostring(model:GetAttribute("ID")) == tostring(entry.id))
				if sameName then
					local d = (model:GetPivot().Position - expectedPos).Magnitude
					if d <= 1.0 and (not bestDist or d < bestDist) then
						best, bestDist = model, d
					end
				end
			end
		end
		return best
	end

	-- 場上實際連線與藍圖的差異。links 以「出口零件 → 入口零件」為準，方向相反也算不同
	function Placer.compareConnections(bp, instanceMap)
		local settings = Scripttable.Settings
		local PW = Scripttable.PipeWireAuto
		local diff = { missing = {}, reversed = {}, extra = {}, same = 0, lost = 0 }
		local function covers(kind)
			return kind == "Wire" or settings.bpRestorePipes
		end
		local wanted = {}
		for _, conn in ipairs(bp.connections or {}) do
			if covers(conn.kind) then
				local a, b = instanceMap[conn.fromIndex], instanceMap[conn.toIndex]
				local from = a and (a:FindFirstChild(conn.fromPart) or a:FindFirstChild(conn.fromPart, true))
				local to = b and (b:FindFirstChild(conn.toPart) or b:FindFirstChild(conn.toPart, true))
				if from and to then
					wanted[from] = wanted[from] or {}
					wanted[from][to] = conn.kind
				else
					diff.lost += 1
				end
			end
		end

		local pasted = {}
		for _, model in pairs(instanceMap) do
			pasted[model] = true
		end
		local found = {}
		for _, model in pairs(PW.World.scan().models) do
			for _, node in ipairs(model.nodes) do
				for _, target in ipairs(node.outgoing) do
					local inside = pasted[model.instance] and pasted[target.model.instance]
					local touching = pasted[model.instance] or pasted[target.model.instance]
					local kind = node.pipe and "Pipe" or "Wire"
					local from, to = node.part, target.part
					if touching and covers(kind) then
						if wanted[from] and wanted[from][to] then
							diff.same += 1
							found[from] = found[from] or {}
							found[from][to] = true
						elseif wanted[to] and wanted[to][from] then
							table.insert(diff.reversed, { kind = kind, from = to, to = from })
							found[to] = found[to] or {}
							found[to][from] = true
						elseif inside or settings.bpDisableAutoConnect ~= false then
							-- 允許自動吸附時，保留和旁邊既有建物接上的線
							table.insert(diff.extra, { kind = kind, from = from, to = to })
						end
					end
				end
			end
		end
		for from, list in pairs(wanted) do
			for to, kind in pairs(list) do
				if not (found[from] and found[from][to]) then
					table.insert(diff.missing, { kind = kind, from = from, to = to })
				end
			end
		end
		return diff
	end

	-- 貼上後逐輪比對並修正，直到和複製時相同；多餘的先拆，才不會佔住接口
	function Placer.matchConnections(bp, instanceMap)
		local Executor = Scripttable.PipeWireAuto.Executor
		local binds = { Pipe = PlacementSys:FindFirstChild("PipeBind"), Wire = PlacementSys:FindFirstChild("WireBind") }
		local result = { removed = 0, turned = 0, added = 0, problems = {} }
		local diff
		for _ = 1, MATCH_ROUNDS do
			diff = Placer.compareConnections(bp, instanceMap)
			local total, done = #diff.extra + #diff.reversed + #diff.missing, 0
			if total == 0 then
				break
			end
			table.clear(result.problems)
			for _, step in ipairs({ { diff.extra, "removed", "拆除多餘" }, { diff.reversed, "turned", "修正反向" }, { diff.missing, "added", "補接" } }) do
				for _, link in ipairs(step[1]) do
					if not bpState.Placing then
						return result, Placer.compareConnections(bp, instanceMap)
					end
					local ok, reason
					if step[2] == "removed" then
						ok, reason = Executor.disconnect(binds[link.kind], link.from, link.to)
					else
						ok, reason = Executor.connect(binds[link.kind], link.from, link.to)
					end
					done += 1
					if ok then
						result[step[2]] += 1
					else
						table.insert(result.problems, string.format("%s.%s → %s.%s %s", link.from.Parent.Name, link.from.Name, link.to.Parent.Name, link.to.Name, reason or ""))
					end
					setStatus(string.format("🔗 核對連線：%s %d/%d", step[3], done, total))
					task.wait(MATCH_DELAY)
				end
			end
			-- 等伺服器把這一輪的結果同步回來再比對
			task.wait(0.3)
		end
		return result, Placer.compareConnections(bp, instanceMap)
	end

	function Placer.startBatch(bp, basePos, rotDeg)
		if bpState.Placing then
			notify("⚠️ 已有建造任務進行中")
			return
		end
		bpState.Placing = true
		local baseCF = CFrame.new(basePos)
		local rotCF = CFrame.Angles(0, math.rad(rotDeg), 0)
		local total = #bp.entries
		local okCnt, failCnt = 0, 0
		local beforeModels = getPlotModels()
		local usedModels = {}
		local aborted = false
		local autoConnect = not (Scripttable.Settings.bpDisableAutoConnect ~= false)
		local delaySec = Scripttable.Settings.bpDelay or 0.1

		notify(string.format("🏗️ 開始建造 %d 個元件...", total))
		for i, entry in ipairs(bp.entries) do
			if not bpState.Placing then
				aborted = true
				notify("⛔ 建造已中止")
				break
			end
			local tmpl = findTemplate(entry.category, entry.name)
			local targetCF = baseCF * rotCF * deserializeCF(entry.cf)
			local ok, res = false, "模板不存在"
			if tmpl then
				ok, res = pcall(function()
					return PlaceBind:InvokeServer(tmpl, targetCF, nil, true, true, autoConnect)
				end)
			end
			if ok and res ~= false then
				okCnt = okCnt + 1
			else
				failCnt = failCnt + 1
			end
			setStatus(string.format("🏗️ 建造中 %d/%d（成功 %d｜失敗 %d）", i, total, okCnt, failCnt))
			if i < total then
				task.wait(delaySec)
			end
		end

		local linkText = ""
		if not aborted and Scripttable.Settings.bpRestoreConnections and bp.connections then
			setStatus("🔗 正在讀取貼上後的連線...")
			local instanceMap, mapped = {}, 0
			local deadline = os.clock() + 2
			repeat
				task.wait(0.2)
				for idx, entry in ipairs(bp.entries) do
					if not instanceMap[idx] then
						local expCF = baseCF * rotCF * deserializeCF(entry.cf)
						local model = findNewPlacedModel(entry, expCF.Position, beforeModels, usedModels)
						if model then
							instanceMap[idx], usedModels[model] = model, true
							mapped += 1
						end
					end
				end
			until mapped >= okCnt or os.clock() > deadline

			local ok, result, diff = pcall(Placer.matchConnections, bp, instanceMap)
			if ok then
				for _, problem in ipairs(result.problems) do
					warn("[藍圖連線核對] " .. problem)
				end
				local wrong = #diff.missing + #diff.reversed + #diff.extra + diff.lost
				linkText = string.format("｜連線%s（補接 %d、改向 %d、拆多餘 %d）",
					wrong == 0 and string.format(" %d 條與複製時相同", diff.same) or string.format("仍有 %d 條不同，詳見主控台", wrong),
					result.added, result.turned, result.removed)
				if diff.lost > 0 then
					warn(string.format("[藍圖連線核對] %d 條連線的物件沒有放成功，無法接上", diff.lost))
				end
			else
				linkText = "｜連線核對發生錯誤，詳見主控台"
				warn("[藍圖連線核對] " .. tostring(result))
			end
		end
		bpState.Placing = false

		local doneMsg = string.format("🏗️ 建造%s：%d 成功｜%d 失敗（共 %d）%s", aborted and "已中止" or "完成", okCnt, failCnt, total, linkText)
		setStatus(doneMsg)
		notify(doneMsg)
		refreshToolsIfOpen()
	end

	function Placer.stopBatch()
		bpState.Placing = false
		setStatus("⛔ 已要求中止建造")
	end

	-- ── 5) 快捷鍵與外部介面 ──
	local mod = {
		Capturer = Capturer,
		Storage = Storage,
		Previewer = Previewer,
		Placer = Placer,
	}

	function mod.BindInput()
		if bpState.InputConn then
			pcall(function() bpState.InputConn:Disconnect() end)
		end
		bpState.InputConn = UIS.InputBegan:Connect(function(input, gameProcessed)
			if not Scripttable.Planner or not Scripttable.Planner.alive then return end
			if UIS:GetFocusedTextBox() then return end

			if bpState.Previewing then
				if input.KeyCode == Enum.KeyCode.R then
					Previewer.rotate()
					return
				elseif input.KeyCode == Enum.KeyCode.G then
					Previewer.cycleGrid()
					return
				elseif input.KeyCode == Enum.KeyCode.Escape then
					Previewer.stop()
					bpState.Rotation = 0
					setStatus("準備就緒")
					notify("❌ 已取消藍圖預覽")
					refreshToolsIfOpen()
					return
				elseif (not gameProcessed) and (input.KeyCode == Enum.KeyCode.Return or input.UserInputType == Enum.UserInputType.MouseButton1) then
					-- 若點擊在主視窗範圍內，避免誤觸貼上
					local win = Scripttable.UI and Scripttable.UI.window
					if win and win.Visible and input.UserInputType == Enum.UserInputType.MouseButton1 then
						local p = input.Position
						local o, s = win.AbsolutePosition, win.AbsoluteSize
						if p.X >= o.X and p.X <= o.X + s.X and p.Y >= o.Y and p.Y <= o.Y + s.Y then
							return
						end
					end
					local pos, rot, bp = bpState.PreviewPos, bpState.Rotation, bpState.Current
					Previewer.stop()
					task.spawn(function()
						Placer.startBatch(bp, pos, rot)
					end)
					return
				end
			end

			if not Scripttable.Settings.bpHotkeys or UIS:GetFocusedTextBox() then return end
			local ctrl = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
			if ctrl and input.KeyCode == Enum.KeyCode.C then
				task.spawn(function()
					Capturer.captureFromNativePreview()
				end)
			elseif ctrl and input.KeyCode == Enum.KeyCode.V then
				if not bpState.Current then
					notify("❌ 尚未複製或載入藍圖")
					return
				end
				if not bpState.Placing and not bpState.Previewing then
					Previewer.start(bpState.Current, true)
				end
			end
		end)
	end

	function mod.Cleanup()
		bpState.CaptureCancelled = true
		Placer.stopBatch()
		Previewer.stop()
		if bpState.InputConn then
			pcall(function() bpState.InputConn:Disconnect() end)
			bpState.InputConn = nil
		end
		local leftover = workspace:FindFirstChild("BlueprintGhostPreview")
		if leftover then
			pcall(function() leftover:Destroy() end)
		end
	end

	Storage.refreshList()
	Mainfunction.Blueprint = mod
end

-- ═══════════════════════════════════════════════════════════════
--  E. 工具分頁獨立介面 + 2 級儲存／改名／匯入彈窗（掛載於 Mainfunction.UI）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.SetupToolsUI()
	local UI = Mainfunction.UI
	local U = Mainfunction.U
	local THEME = Scripttable.Theme
	local FONT = Scripttable.Font
	local helpers = Scripttable.UIHelpers
	local new, box, round, label, button, textbox, scroller, clear =
		helpers.new, helpers.box, helpers.round, helpers.label, helpers.button, helpers.textbox, helpers.scroller, helpers.clear

	-- ── 2 級彈窗工具（覆蓋於主視窗上方，支援填寫名稱儲存本地／改名／貼上 JSON） ──
	function UI.closeToolModal()
		if UI.toolModalShade then
			UI.toolModalShade:Destroy()
			UI.toolModalShade = nil
		end
	end

	function UI.openSaveBlueprintModal(bp)
		if not bp then
			UI.toast("沒有可儲存的藍圖")
			return
		end
		UI.closeToolModal()
		local shade = new("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 60,
		}, UI.window)
		shade.MouseButton1Click:Connect(UI.closeToolModal)
		UI.toolModalShade = shade

		local w, h = 440, 224
		local panel = box(shade, math.floor((UI.w - w) / 2), math.floor((UI.h - h) / 2), w, h, THEME.panel, { Active = true, ZIndex = 61 })
		round(panel, 8)
		label(panel, "💾 儲存藍圖到本地", 14, 12, w - 56, 22, { TextSize = 16, FontFace = FONT.bold, ZIndex = 62 })
		button(panel, "×", w - 38, 10, 28, 26, UI.closeToolModal, { TextSize = 18, ZIndex = 62 })

		local conns = bp.connections and #bp.connections or 0
		local costStr = U.comma(bp.estimatedCost or 0)
		label(panel, string.format("包含 %d 個物件 ｜ %d 條連線 ｜ 預估造價 $%s", bp.totalParts or #(bp.entries or {}), conns, costStr),
			14, 42, w - 28, 20, { TextSize = 12, TextColor3 = THEME.good, ZIndex = 62 })
		label(panel, "請填寫藍圖名稱（支援中文與英數）：", 14, 70, w - 28, 18, { TextSize = 12, TextColor3 = THEME.dim, ZIndex = 62 })

		local defaultName = bp.suggestedName or bp.name or ("藍圖_" .. os.date("%m%d_%H%M%S"))
		local nameBox = textbox(panel, defaultName, 14, 92, w - 28, 32, nil, { PlaceholderText = "輸入藍圖名稱...", ZIndex = 62 })
		local previewPath = label(panel, "儲存路徑：Industrialist_Blueprints/" .. defaultName .. ".json",
			14, 130, w - 28, 18, { TextSize = 11, TextColor3 = THEME.dim, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 62 })
		nameBox:GetPropertyChangedSignal("Text"):Connect(function()
			local t = (nameBox.Text or ""):gsub("[<>:\"/\\|%?%*]", "_"):gsub("^%s+", ""):gsub("%s+$", "")
			previewPath.Text = "儲存路徑：Industrialist_Blueprints/" .. (t ~= "" and t or defaultName) .. ".json"
		end)

		local function doSave()
			local targetName = (nameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if targetName == "" then
				targetName = defaultName
			end
			UI.closeToolModal()
			Mainfunction.Blueprint.Storage.saveToFile(bp, targetName)
		end

		nameBox.FocusLost:Connect(function(enterPressed)
			if enterPressed then
				doSave()
			end
		end)

		button(panel, "確認儲存本地", w - 216, h - 44, 120, 30, doSave, { BackgroundColor3 = THEME.accent, FontFace = FONT.bold, ZIndex = 62 })
		button(panel, "取消", w - 88, h - 44, 74, 30, UI.closeToolModal, { ZIndex = 62 })
		nameBox:CaptureFocus()
	end

	function UI.openRenameBlueprintModal(fileEntry)
		UI.closeToolModal()
		local shade = new("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 60,
		}, UI.window)
		shade.MouseButton1Click:Connect(UI.closeToolModal)
		UI.toolModalShade = shade

		local w, h = 420, 178
		local panel = box(shade, math.floor((UI.w - w) / 2), math.floor((UI.h - h) / 2), w, h, THEME.panel, { Active = true, ZIndex = 61 })
		round(panel, 8)
		label(panel, "✏️ 重新命名本地藍圖", 14, 12, w - 56, 22, { TextSize = 16, FontFace = FONT.bold, ZIndex = 62 })
		button(panel, "×", w - 38, 10, 28, 26, UI.closeToolModal, { TextSize = 18, ZIndex = 62 })
		label(panel, "原名稱：" .. fileEntry.name, 14, 42, w - 28, 18, { TextSize = 12, TextColor3 = THEME.dim, ZIndex = 62 })
		local nameBox = textbox(panel, fileEntry.name, 14, 68, w - 28, 32, nil, { PlaceholderText = "輸入新名稱...", ZIndex = 62 })

		local function doRename()
			local t = (nameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if t == "" then
				UI.toast("請輸入有效名稱")
				return
			end
			UI.closeToolModal()
			if Mainfunction.Blueprint.Storage.renameFile(fileEntry.path, t) then
				UI.toast("已重新命名為：" .. t)
			end
		end

		nameBox.FocusLost:Connect(function(enterPressed)
			if enterPressed then doRename() end
		end)

		button(panel, "確認改名", w - 196, h - 44, 100, 30, doRename, { BackgroundColor3 = THEME.accent, FontFace = FONT.bold, ZIndex = 62 })
		button(panel, "取消", w - 88, h - 44, 74, 30, UI.closeToolModal, { ZIndex = 62 })
		nameBox:CaptureFocus()
	end

	function UI.openImportBlueprintModal()
		UI.closeToolModal()
		local shade = new("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 60,
		}, UI.window)
		shade.MouseButton1Click:Connect(UI.closeToolModal)
		UI.toolModalShade = shade

		local w, h = 480, 250
		local panel = box(shade, math.floor((UI.w - w) / 2), math.floor((UI.h - h) / 2), w, h, THEME.panel, { Active = true, ZIndex = 61 })
		round(panel, 8)
		label(panel, "📥 匯入藍圖 JSON", 14, 12, w - 56, 22, { TextSize = 16, FontFace = FONT.bold, ZIndex = 62 })
		button(panel, "×", w - 38, 10, 28, 26, UI.closeToolModal, { TextSize = 18, ZIndex = 62 })
		label(panel, "貼上藍圖 JSON 內容（匯入後將自動加入複製列表，亦可直接存檔）：", 14, 40, w - 28, 18, { TextSize = 12, TextColor3 = THEME.dim, ZIndex = 62 })

		local jsonBox = textbox(panel, "", 14, 64, w - 28, 118, nil, {
			PlaceholderText = "在此貼上藍圖 JSON...",
			MultiLine = true, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ClearTextOnFocus = false, ZIndex = 62,
		})

		local function doImport(andSave)
			local bp = Mainfunction.Blueprint.Storage.deserialize(jsonBox.Text or "")
			if not bp then
				UI.toast("❌ JSON 解析失敗，請確認格式正確")
				return
			end
			UI.closeToolModal()
			Scripttable.Blueprint.Current = bp
			table.insert(Scripttable.Blueprint.History, 1, {
				bp = bp,
				capturedAt = os.date("%H:%M:%S") .. " 匯入",
				savedName = nil,
			})
			UI.toast(string.format("✅ 已匯入藍圖（%d 物件）", bp.totalParts or #bp.entries))
			if andSave then
				UI.openSaveBlueprintModal(bp)
			else
				UI.renderTools()
			end
		end

		button(panel, "匯入並儲存本地", w - 310, h - 44, 122, 30, function() doImport(true) end, { BackgroundColor3 = THEME.accent, FontFace = FONT.bold, ZIndex = 62 })
		button(panel, "僅匯入使用", w - 180, h - 44, 92, 30, function() doImport(false) end, { ZIndex = 62 })
		button(panel, "取消", w - 80, h - 44, 66, 30, UI.closeToolModal, { ZIndex = 62 })
	end

	-- ── 渲染「工具」獨立頁面 ──
	function UI.renderTools()
		local page = UI.toolsPage
		if not page then return end
		clear(page)

		local settings = Scripttable.Settings
		local bpState = Scripttable.Blueprint
		local BP = Mainfunction.Blueprint
		local W = math.max(500, UI.contentW - 22)
		local y = 8

		-- ══════════════════════════════════════════════
		--  區塊 1：輔助工具（電線距離 / 防掛機 / 背包管道排序 / 中文擴充 / 汙染資訊 HUD）
		-- ══════════════════════════════════════════════
		label(page, "輔助工具（設定自動存檔）", 8, y, W, 22, { TextSize = 15, FontFace = FONT.bold })
		y = y + 26

		local cardGap = 8
		local cardW = math.floor((W - cardGap * 2) / 3)
		local cardH = 68

		local function drawSwitchCard(col, title, desc, isOn, onToggle, btnText)
			local cx = 8 + (col - 1) * (cardW + cardGap)
			local card = box(page, cx, y, cardW, cardH, THEME.row)
			round(card, 6)
			local btnW = (btnText and #btnText > 3) and 58 or 48
			label(card, title, 10, 8, cardW - btnW - 22, 20, { TextSize = 13, FontFace = FONT.bold, TextTruncate = Enum.TextTruncate.AtEnd })
			label(card, desc, 10, 30, cardW - 18, 32, { TextSize = 11, TextColor3 = THEME.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
			button(card, btnText or (isOn and "開" or "關"), cardW - btnW - 10, 7, btnW, 24, onToggle, {
				BackgroundColor3 = isOn and THEME.good or THEME.button,
				TextColor3 = isOn and Color3.fromRGB(16, 20, 26) or THEME.text,
				FontFace = FONT.bold, TextSize = 12,
			})
		end

		drawSwitchCard(1, "📏 電線距離顯示", "拉電線時於游標顯示距離、上限與超距提示", settings.wireHint, function()
			settings.wireHint = not settings.wireHint
			Mainfunction.WireHint.SetEnabled(settings.wireHint)
			UI.toast(settings.wireHint and "📏 已開啟電線距離顯示" or "已關閉電線距離顯示")
			Mainfunction.App.save()
			UI.renderTools()
		end)

		local afkDesc = string.format("防止 20 分鐘閒置踢出｜已保活 %d 次", Scripttable.AntiAFK and Scripttable.AntiAFK.TriggerCount or 0)
		drawSwitchCard(2, "🛡️ 防掛機", afkDesc, settings.antiAfk, function()
			settings.antiAfk = not settings.antiAfk
			Mainfunction.AntiAFK.SetEnabled(settings.antiAfk)
			UI.toast(settings.antiAfk and "🛡️ 已開啟防掛機（Anti-AFK）" or "已關閉防掛機")
			Mainfunction.App.save()
			UI.renderTools()
		end)

		drawSwitchCard(3, "🔧 背包管道排序", "依管道類型與形狀／長度自動排序背包 Pipes", settings.pipeSort, function()
			settings.pipeSort = not settings.pipeSort
			Mainfunction.PipeSort.SetEnabled(settings.pipeSort)
			UI.toast(settings.pipeSort and "🔧 已開啟背包管道自動排序" or "已關閉背包管道排序並還原順序")
			Mainfunction.App.save()
			UI.renderTools()
		end)
		y = y + cardH + 8

		-- 第二排：中文擴充遠端模組與汙染資訊 HUD
		local zhState = Scripttable.ChineseAddons or {}
		local zhMod = Mainfunction.ChineseAddons
		local langTag = string.format("keysystem：%s%s", tostring(zhState.LanguageRaw or "未偵測"), zhState.IsChinese and "（自動）" or "（手動）")

		local searchOn = settings.smartSearch ~= false and (zhMod and zhMod.IsSearchActive() or zhState.SearchLoading)
		local searchBtn = zhState.SearchLoading and "載入中" or (searchOn and "開" or "關")
		drawSwitchCard(1, "🔍 中文智慧搜尋", "背包／研究中文搜尋｜" .. langTag, searchOn, function()
			local nextOn = not searchOn
			settings.smartSearch = nextOn
			if zhMod then
				zhMod.SetSmartSearch(nextOn, false)
			end
			if not nextOn then
				UI.toast("已關閉並卸載中文智慧搜尋")
			end
			Mainfunction.App.save()
			UI.renderTools()
		end, searchBtn)

		local locOn = settings.gameLocalization ~= false and (zhMod and zhMod.IsLocalizationActive() or zhState.LocLoading)
		local locBtn = zhState.LocLoading and "載入中" or (locOn and "開" or "關")
		drawSwitchCard(2, "🈶 遊戲全面漢化", "介面／商店／研究說明漢化｜" .. langTag, locOn, function()
			local nextOn = not locOn
			settings.gameLocalization = nextOn
			if zhMod then
				zhMod.SetLocalization(nextOn, false)
			end
			if not nextOn then
				UI.toast("已關閉並還原遊戲漢化")
			end
			Mainfunction.App.save()
			UI.renderTools()
		end, locBtn)

		drawSwitchCard(3, "📊 汙染資訊 HUD", "於螢幕最上方顯示汙染值、每小時變化與售價倍率", settings.pollutionHud, function()
			settings.pollutionHud = not settings.pollutionHud
			Mainfunction.PollutionClean.SetHud(settings.pollutionHud)
			UI.toast(settings.pollutionHud and "📊 已開啟汙染資訊 HUD" or "已關閉汙染資訊 HUD")
			Mainfunction.App.save()
			UI.renderTools()
		end)
		y = y + cardH + 14

		-- ══════════════════════════════════════════════
		--  區塊 1.2：效能工具（關閉汙染介面 / 停止風機轉動）
		-- ══════════════════════════════════════════════
		label(page, "效能工具", 8, y, W, 22, { TextSize = 15, FontFace = FONT.bold })
		y = y + 26

		drawSwitchCard(1, "🌫️ 關閉汙染介面", "隱藏遊戲的汙染霧氣／色調濾鏡／畫面雜訊", settings.hidePollutionUi, function()
			settings.hidePollutionUi = not settings.hidePollutionUi
			Mainfunction.PollutionClean.SetEnabled(settings.hidePollutionUi)
			UI.toast(settings.hidePollutionUi and "🌫️ 已關閉汙染介面" or "已還原遊戲汙染介面")
			Mainfunction.App.save()
			UI.renderTools()
		end)

		local windDesc = string.format("葉片靜止不轉，降低低階裝置負擔｜已停止 %d 台", Scripttable.WindStop and Scripttable.WindStop.Count or 0)
		drawSwitchCard(2, "🌀 停止風機轉動", windDesc, settings.stopWind, function()
			settings.stopWind = not settings.stopWind
			Mainfunction.WindStop.SetEnabled(settings.stopWind)
			UI.toast(settings.stopWind and "🌀 已停止風機轉動" or "已恢復風機轉動")
			Mainfunction.App.save()
			UI.renderTools()
		end)
		y = y + cardH + 14

		-- ══════════════════════════════════════════════
		--  區塊 1.5：管線與電線自動化（獨立浮動簡易操作面板 + 可自訂快捷鍵）
		-- ══════════════════════════════════════════════
		local pwMod = Mainfunction.PipeWireAuto
		local pwVisible = pwMod and pwMod.IsVisible and pwMod.IsVisible() or false
		local pwKeyText = UI.keyLabel and UI.keyLabel(settings.pipeWireKey or "F8") or tostring(settings.pipeWireKey or "F8")
		local pwCapturing = UI.capturingKey == "pipeWireKey"

		label(page, "🔌 管線與電線自動化（獨立簡易操作面板｜快捷鍵 " .. pwKeyText .. "）", 8, y, W, 22, { TextSize = 14, FontFace = FONT.bold })
		y = y + 26

		local pwBox = box(page, 8, y, W, 62, THEME.row)
		round(pwBox, 6)
		label(pwBox, "自動尋路接管／流向反轉／等級替換，以及來源→目標全連接批量接電（薄底板預覽，主視窗關閉時亦可獨立操作）",
			10, 6, W - 20, 18, { TextSize = 11, TextColor3 = THEME.dim, TextTruncate = Enum.TextTruncate.AtEnd })

		local pwx = 10
		local function pwBtn(text, w, bg, textCol, fn)
			button(pwBox, text, pwx, 28, w, 26, fn, {
				BackgroundColor3 = bg or THEME.button,
				TextColor3 = textCol or THEME.text,
				FontFace = FONT.bold, TextSize = 12,
			})
			pwx = pwx + w + 6
		end

		pwBtn(pwVisible and "👁️ 隱藏簡易面板" or "🚀 開啟簡易面板", 124,
			pwVisible and THEME.good or THEME.accent,
			pwVisible and Color3.fromRGB(16, 20, 26) or THEME.text,
			function()
				if pwMod then pwMod.Toggle() end
			end)
		pwBtn("🔧 自動接管", 94, Color3.fromRGB(52, 92, 138), THEME.text, function()
			if pwMod then pwMod.OpenPage("pipe") end
		end)
		pwBtn("⚡ 批量接電", 94, Color3.fromRGB(58, 126, 86), THEME.text, function()
			if pwMod then pwMod.OpenPage("wire") end
		end)
		pwBtn(pwCapturing and "⌨ 請按任意鍵..." or ("⌨ 快捷鍵：" .. pwKeyText), 118,
			pwCapturing and THEME.warn or THEME.rowAlt,
			pwCapturing and Color3.fromRGB(16, 20, 26) or THEME.text,
			function()
				if UI.startKeyCapture then
					UI.startKeyCapture("pipeWireKey")
				end
			end)

		y = y + 74

		-- ══════════════════════════════════════════════
		--  區塊 2：藍圖複製貼上控制台
		-- ══════════════════════════════════════════════
		label(page, "藍圖複製貼上控制台（Ctrl+C 複製｜Ctrl+V 預覽｜R 旋轉｜G 網格｜Esc 取消）", 8, y, W, 22, { TextSize = 14, FontFace = FONT.bold })
		y = y + 26

		local ctrlBox = box(page, 8, y, W, 114, THEME.row)
		round(ctrlBox, 6)

		local curText = "目前載入：（尚無藍圖）"
		if bpState.Current then
			local cur = bpState.Current
			curText = string.format("目前載入：%s ｜ %d 物件 ｜ %d 連線 ｜ 預估 $%s",
				cur.name or cur.suggestedName or "未命名",
				cur.totalParts or #(cur.entries or {}),
				cur.connections and #cur.connections or 0,
				U.comma(cur.estimatedCost or 0))
		end
		label(ctrlBox, curText, 10, 8, W - 20, 18, { TextSize = 12, FontFace = FONT.bold, TextColor3 = THEME.warn, TextTruncate = Enum.TextTruncate.AtEnd })
		UI.bpStatusLabel = label(ctrlBox, "狀態：" .. (bpState.StatusText or "準備就緒"), 10, 27, W - 20, 16, { TextSize = 11, TextColor3 = THEME.dim })

		-- 主操作鈕列
		local bx = 10
		local function ctrlBtn(text, w, bg, fn)
			button(ctrlBox, text, bx, 48, w, 28, fn, { BackgroundColor3 = bg or THEME.button, TextSize = 12 })
			bx = bx + w + 6
		end

		ctrlBtn("📋 複製選取", 92, THEME.accent, function()
			task.spawn(function()
				BP.Capturer.captureFromNativePreview()
			end)
		end)
		ctrlBtn(bpState.Previewing and "✅ 確認建造" or "📌 預覽貼上", 92, Color3.fromRGB(58, 126, 86), function()
			if not bpState.Current then
				UI.toast("請先複製或載入藍圖")
				return
			end
			if bpState.Placing then
				UI.toast("建造進行中")
				return
			end
			if bpState.Previewing then
				local pos, rot, bp = bpState.PreviewPos, bpState.Rotation, bpState.Current
				BP.Previewer.stop()
				task.spawn(function()
					BP.Placer.startBatch(bp, pos, rot)
				end)
			else
				BP.Previewer.start(bpState.Current, true)
			end
		end)
		ctrlBtn("🔄 旋轉(" .. bpState.Rotation .. "°)", 86, nil, function() BP.Previewer.rotate() end)
		local curGrid = settings.bpGridSize == nil and 2 or settings.bpGridSize
		ctrlBtn("📐 網格:" .. (curGrid == 0 and "關" or tostring(curGrid)), 74, nil, function() BP.Previewer.cycleGrid() end)
		if bpState.Previewing then
			ctrlBtn("❌ 取消預覽", 82, Color3.fromRGB(115, 58, 58), function()
				BP.Previewer.stop()
				bpState.Rotation = 0
				UI.renderTools()
			end)
		end
		if bpState.Placing then
			ctrlBtn("⛔ 停止建造", 82, Color3.fromRGB(155, 52, 52), function() BP.Placer.stopBatch() end)
		end

		-- 進階微調列
		local sx = 10
		local function smallBtn(text, w, active, fn)
			button(ctrlBox, text, sx, 82, w, 24, fn, {
				BackgroundColor3 = active and Color3.fromRGB(52, 92, 138) or THEME.rowAlt,
				TextSize = 11,
			})
			sx = sx + w + 6
		end

		smallBtn("－慢", 42, false, function()
			settings.bpDelay = math.min(1.0, math.floor((settings.bpDelay or 0.1) * 100 + 5.5) / 100)
			Mainfunction.App.save()
			UI.renderTools()
		end)
		label(ctrlBox, string.format("間隔 %.2fs", settings.bpDelay or 0.1), sx, 82, 66, 24, { TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = THEME.dim })
		sx = sx + 68
		smallBtn("＋快", 42, false, function()
			settings.bpDelay = math.max(0.02, math.floor((settings.bpDelay or 0.1) * 100 - 4.5) / 100)
			Mainfunction.App.save()
			UI.renderTools()
		end)
		smallBtn("還原連線:" .. (settings.bpRestoreConnections and "開" or "關"), 86, settings.bpRestoreConnections, function()
			settings.bpRestoreConnections = not settings.bpRestoreConnections
			Mainfunction.App.save()
			UI.renderTools()
		end)
		smallBtn("還原管線:" .. (settings.bpRestorePipes and "開" or "關"), 86, settings.bpRestorePipes, function()
			settings.bpRestorePipes = not settings.bpRestorePipes
			Mainfunction.App.save()
			UI.renderTools()
		end)
		smallBtn("禁自動吸附:" .. (settings.bpDisableAutoConnect and "開" or "關"), 96, settings.bpDisableAutoConnect, function()
			settings.bpDisableAutoConnect = not settings.bpDisableAutoConnect
			Mainfunction.App.save()
			UI.renderTools()
		end)
		smallBtn("快捷鍵:" .. (settings.bpHotkeys and "開" or "關"), 74, settings.bpHotkeys, function()
			settings.bpHotkeys = not settings.bpHotkeys
			Mainfunction.App.save()
			UI.renderTools()
		end)

		y = y + 128

		-- ══════════════════════════════════════════════
		--  區塊 3：複製物件自動列表（上次複製 ｜ 物件數 ｜ 價錢 ｜ 儲存 → 2 級介面）
		-- ══════════════════════════════════════════════
		label(page, string.format("📋 複製物件自動列表（共 %d 筆）", #bpState.History), 8, y, W - 96, 22, { TextSize = 15, FontFace = FONT.bold })
		if #bpState.History > 0 then
			button(page, "清空列表", 8 + W - 82, y - 1, 82, 24, function()
				table.clear(bpState.History)
				UI.renderTools()
			end, { TextSize = 11 })
		end
		y = y + 26

		-- 表頭
		local hBar = box(page, 8, y, W, 24, THEME.button)
		local colOpsW = 204
		local colPriceW = 96
		local colCntW = 124
		local colNameW = math.max(110, W - colOpsW - colPriceW - colCntW - 16)
		label(hBar, "複製紀錄", 8, 0, colNameW, 24, { TextSize = 12, FontFace = FONT.bold })
		label(hBar, "多少物件", 8 + colNameW, 0, colCntW, 24, { TextSize = 12, FontFace = FONT.bold })
		label(hBar, "價錢", 8 + colNameW + colCntW, 0, colPriceW, 24, { TextSize = 12, FontFace = FONT.bold })
		label(hBar, "操作", 8 + colNameW + colCntW + colPriceW, 0, colOpsW, 24, { TextSize = 12, FontFace = FONT.bold })
		y = y + 26

		if #bpState.History == 0 then
			local emptyBox = box(page, 8, y, W, 36, THEME.rowAlt)
			label(emptyBox, "尚無複製紀錄。使用遊戲刪除工具點選或框選建物後，按 Ctrl+C 或上方「📋 複製選取」即可自動列入。",
				10, 0, W - 20, 36, { TextSize = 12, TextColor3 = THEME.dim, TextWrapped = true })
			y = y + 42
		else
			for idx, rec in ipairs(bpState.History) do
				local bp = rec.bp
				local row = box(page, 8, y, W, 32, idx % 2 == 1 and THEME.row or THEME.rowAlt)
				local titlePrefix = (idx == 1) and "★ 上次複製" or ("#" .. idx .. " " .. (rec.capturedAt or ""))
				local titleText = rec.savedName and (titlePrefix .. "（已存：" .. rec.savedName .. "）") or (titlePrefix .. "｜" .. (bp.suggestedName or bp.name or ""))
				label(row, titleText, 8, 0, colNameW - 6, 32, {
					TextSize = 12,
					FontFace = idx == 1 and FONT.bold or FONT.medium,
					TextColor3 = idx == 1 and THEME.warn or THEME.text,
					TextTruncate = Enum.TextTruncate.AtEnd,
				})
				local cntStr = string.format("%d 物件（%d 線）", bp.totalParts or #(bp.entries or {}), bp.connections and #bp.connections or 0)
				label(row, cntStr, 8 + colNameW, 0, colCntW - 4, 32, { TextSize = 12, TextColor3 = THEME.text })
				label(row, "$" .. U.comma(bp.estimatedCost or 0), 8 + colNameW + colCntW, 0, colPriceW - 4, 32, { TextSize = 12, TextColor3 = THEME.good })

				local ox = 8 + colNameW + colCntW + colPriceW
				button(row, "貼上", ox, 4, 46, 24, function()
					BP.Previewer.start(bp, true)
				end, { BackgroundColor3 = Color3.fromRGB(58, 126, 86), TextSize = 11 })
				button(row, "儲存", ox + 50, 4, 48, 24, function()
					UI.openSaveBlueprintModal(bp)
				end, { BackgroundColor3 = THEME.accent, FontFace = FONT.bold, TextSize = 11 })
				button(row, "JSON", ox + 102, 4, 48, 24, function()
					BP.Storage.copyToClipboard(bp)
				end, { TextSize = 11 })
				button(row, "刪除", ox + 154, 4, 44, 24, function()
					table.remove(bpState.History, idx)
					UI.renderTools()
				end, { BackgroundColor3 = Color3.fromRGB(105, 48, 48), TextSize = 11 })

				y = y + 34
			end
		end

		y = y + 12

		-- ══════════════════════════════════════════════
		--  區塊 4：本地已儲存藍圖庫（Industrialist_Blueprints/*.json）
		-- ══════════════════════════════════════════════
		local files = bpState.SavedFiles or {}
		label(page, string.format("💾 本地已儲存藍圖（共 %d 份）", #files), 8, y, W - 200, 22, { TextSize = 15, FontFace = FONT.bold })
		button(page, "📥 匯入 JSON", 8 + W - 186, y - 1, 96, 24, UI.openImportBlueprintModal, { BackgroundColor3 = Color3.fromRGB(56, 92, 138), TextSize = 11 })
		button(page, "🔄 重新整理", 8 + W - 84, y - 1, 84, 24, function()
			BP.Storage.refreshList()
			UI.renderTools()
			UI.toast("已重新整理本地藍圖清單")
		end, { TextSize = 11 })
		y = y + 26

		local shBar = box(page, 8, y, W, 24, THEME.button)
		local sOpsW = 246
		local sPriceW = 92
		local sCntW = 108
		local sNameW = math.max(100, W - sOpsW - sPriceW - sCntW - 16)
		label(shBar, "藍圖名稱", 8, 0, sNameW, 24, { TextSize = 12, FontFace = FONT.bold })
		label(shBar, "多少物件", 8 + sNameW, 0, sCntW, 24, { TextSize = 12, FontFace = FONT.bold })
		label(shBar, "價錢", 8 + sNameW + sCntW, 0, sPriceW, 24, { TextSize = 12, FontFace = FONT.bold })
		label(shBar, "操作", 8 + sNameW + sCntW + sPriceW, 0, sOpsW, 24, { TextSize = 12, FontFace = FONT.bold })
		y = y + 26

		if #files == 0 then
			local emptyLocal = box(page, 8, y, W, 34, THEME.rowAlt)
			label(emptyLocal, "本地資料夾（Industrialist_Blueprints）目前沒有藍圖，點擊上方複製列表的「儲存」即可保存。",
				10, 0, W - 20, 34, { TextSize = 12, TextColor3 = THEME.dim, TextWrapped = true })
			y = y + 40
		else
			for idx, f in ipairs(files) do
				local row = box(page, 8, y, W, 32, idx % 2 == 1 and THEME.row or THEME.rowAlt)
				label(row, f.name, 8, 0, sNameW - 6, 32, { TextSize = 12, FontFace = FONT.bold, TextTruncate = Enum.TextTruncate.AtEnd })
				label(row, string.format("%d 物件（%d 線）", f.totalParts or 0, f.connections or 0), 8 + sNameW, 0, sCntW - 4, 32, { TextSize = 12 })
				label(row, "$" .. U.comma(f.estimatedCost or 0), 8 + sNameW + sCntW, 0, sPriceW - 4, 32, { TextSize = 12, TextColor3 = THEME.good })

				local ox = 8 + sNameW + sCntW + sPriceW
				button(row, "貼上", ox, 4, 44, 24, function()
					local loaded = BP.Storage.loadFromFile(f.path, true)
					if loaded then
						BP.Previewer.start(loaded, true)
					end
				end, { BackgroundColor3 = Color3.fromRGB(58, 126, 86), TextSize = 11 })
				button(row, "載入", ox + 48, 4, 44, 24, function()
					BP.Storage.loadFromFile(f.path, false)
				end, { TextSize = 11 })
				button(row, "JSON", ox + 96, 4, 46, 24, function()
					local loaded = BP.Storage.loadFromFile(f.path, true)
					if loaded then
						BP.Storage.copyToClipboard(loaded)
					end
				end, { TextSize = 11 })
				button(row, "改名", ox + 146, 4, 44, 24, function()
					UI.openRenameBlueprintModal(f)
				end, { TextSize = 11 })
				button(row, "刪除", ox + 194, 4, 44, 24, function()
					if BP.Storage.deleteFile(f.path) then
						UI.toast("🗑️ 已刪除本地藍圖：" .. f.name)
					end
				end, { BackgroundColor3 = Color3.fromRGB(105, 48, 48), TextSize = 11 })

				y = y + 34
			end
		end

		page.CanvasSize = UDim2.new(0, 0, 0, y + 16)
	end
end


-- ═══════════════════════════════════════════════════════════════
--  9. 統一啟動入口（Mainfunction.Boot）
-- ═══════════════════════════════════════════════════════════════

function Mainfunction.Boot()
	Mainfunction.InitGameTable()
	Mainfunction.InitScriptTable()
	Mainfunction.SetupUtils()
	Mainfunction.SetupCore()
	Mainfunction.SetupTech()
	Mainfunction.SetupLive()
	Mainfunction.SetupGame()
	Mainfunction.SetupPlannerUI()
	Mainfunction.SetupWireHint()
	Mainfunction.SetupAntiAFK()
	Mainfunction.SetupPipeSort()
	Mainfunction.SetupChineseAddons()
	Mainfunction.SetupPollutionClean()
	Mainfunction.SetupWindStop()
	Mainfunction.SetupPipeWireCore()
	Mainfunction.SetupPipeWireEngine()
	Mainfunction.SetupPipeWireUI()
	Mainfunction.SetupBlueprint()
	Mainfunction.SetupToolsUI()

	local ENV = Scripttable.Env
	local App = Mainfunction.App
	local UI = Mainfunction.UI
	local Core = Mainfunction.Core
	local Game = Mainfunction.Game
	local settings = Scripttable.Settings

	ENV.__IndustrialistPlanner = App
	ENV.__IndustrialistPipeWireAuto = Mainfunction.PipeWireAuto
	ENV.__IndustrialistAllInOne = {
		Gametable = Gametable,
		Scripttable = Scripttable,
		Mainfunction = Mainfunction,
		Unload = App.Unload,
	}

	local savedPlan = App.load()
	App.raw = Game.loadIsolated()
	if not App.alive then
		return
	end

	App.owned = Game.ownedCounts()
	Game.updateLocks(App.raw, App.owned)
	App.db = Core.compile(App.raw, App.settings)
	if Mainfunction.validPlan(App.db, savedPlan) then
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
	App.baseDefault = App.defaultBaseOf(App.plan.base)
	App.mode = App.plan.base.kind

	Mainfunction.loadFont()
	UI.build()
	UI.bindInput()
	Mainfunction.mountHiddenGui(UI.gui)
	App.recompute()
	UI.renderList()
	UI.showView("chart")
	UI.fit()
	UI.setHud(App.settings.hud)
	UI.startHud()

	-- 啟動整合工具模組（依設定檔恢復開關狀態）
	pcall(Mainfunction.PipeWireAuto.Init, App.raw)
	Mainfunction.Blueprint.BindInput()
	if settings.wireHint then
		pcall(Mainfunction.WireHint.SetEnabled, true)
	end
	if settings.antiAfk then
		pcall(Mainfunction.AntiAFK.SetEnabled, true)
	end
	if settings.pipeSort then
		pcall(Mainfunction.PipeSort.SetEnabled, true)
	end
	if settings.hidePollutionUi then
		pcall(Mainfunction.PollutionClean.SetEnabled, true)
	end
	if settings.pollutionHud then
		pcall(Mainfunction.PollutionClean.SetHud, true)
	end
	if settings.stopWind then
		pcall(Mainfunction.WindStop.SetEnabled, true)
	end
	pcall(Mainfunction.ChineseAddons.AutoLoadIfChinese)

	print("[Industrialist 整合全功能] 已啟用（F6 主介面｜F7 HUD｜F8 管線電線自動化｜工具分頁含藍圖／電線距離／防掛機／背包管道排序／中文擴充／汙染資訊 HUD／關閉汙染介面／停止風機轉動）")
end

Mainfunction.Boot()