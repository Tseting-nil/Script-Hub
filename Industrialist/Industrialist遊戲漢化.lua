--[[
	Industrialist 遊戲漢化（獨立腳本）

	功能說明：
	- 統一遊戲內翻譯名詞，與《Industrialist 產線規劃》《中文智慧搜尋》等自製腳本保持一致
	  （修正 Roblox 機翻錯譯，如 Gear=裝備→齒輪、Press=按下→壓板機、Roller=滾輪→滾壓機、
	  Firebox=爐膛→燃燒室、MF=多重火力/毫伏→MF、Toast=吐司→通知 等）。
	- 補齊 Roblox 官方未翻譯的內容：
	  1. 背包分類標籤（Catagory / Extractors / Factories / Power / Pipes / Tanks / Logic / Modular / Decorations / Misc）
	  2. 55 個未翻譯的機器／建築名稱與 8 個未翻譯的物品名稱
	  3. 世界統計面板（WorldStats）全頁動態數值與標籤
	  4. 商店面板（Store）標題、按鈕、通行證介紹與贈禮提示
	  5. 160+ 條未翻譯的機器說明（Shop.description）與 23 條進階技術指南（Shop.detailedDescription）
	  6. 場內機器螢幕（SurfaceGui / BillboardGui，如卡車貨站 Truck Depot）與互動提示（ProximityPrompt）
	- 雙層混合引擎：命中自訂字典或動態樣板時關閉該元件 AutoLocalize 並套用統一繁體中文；
	  未命中且原本已有 Roblox 翻譯的元件則保留 AutoLocalize，不破壞原有譯文。
	- 僅修改 UI 顯示文字，不改動任何 Instance.Name 或 ReplicatedStorage 模組資料，
	  與《中文智慧搜尋》《產線規劃》《整合腳本》完全相容。
	- 重複執行會自動卸載舊版並還原狀態，支援 getgenv().__IndustrialistLocalization 介面控制：
	  .SetEnabled(bool) / .Refresh() / .Unload() / .DumpUntranslated()
]]

local INDUSTRIALIST_GAME_ID = 3448264866
if game.GameId ~= INDUSTRIALIST_GAME_ID then
	return
end

local ENV = (type(getgenv) == "function" and getgenv()) or _G
local STATE_KEY = "__IndustrialistLocalization"

if ENV[STATE_KEY] and type(ENV[STATE_KEY].Unload) == "function" then
	pcall(ENV[STATE_KEY].Unload)
end

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- ═══════════════════════════════════════════════════════════════
--  1. 基礎設定與輔助函式
-- ═══════════════════════════════════════════════════════════════

local IGNORED_GUI_NAMES = {
	IndustrialistPlanner = true,
	IndustrialistHub = true,
	IndustrialistBlueprint = true,
	IndustrialistSmartSearch = true,
}

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- 標準化文字作為查表鍵：統一換行、壓縮每行首尾空白，避免因多餘空白失配
local function normalizeLookupKey(text)
	if type(text) ~= "string" then
		return ""
	end
	local s = text:gsub("\r\n", "\n"):gsub("\r", "\n")
	s = trim(s)
	s = s:gsub("[ \t]+\n", "\n"):gsub("\n[ \t]+", "\n")
	s = s:gsub("[ \t]+", " ")
	return s
end

-- ═══════════════════════════════════════════════════════════════
--  2. 統一繁體中文名詞表（與產線規劃 MACHINE_ZH / ITEM_ZH 完全同步）
-- ═══════════════════════════════════════════════════════════════

-- 2.1 機器／建築名稱（涵蓋產線規劃 MACHINE_ZH 修正 + 遊戲漏翻 55 項 + 科技樹對應）
local MACHINE_ZH = {
	-- 產線規劃權威修正表（修正 Roblox 錯譯或不一致）
	LV_Pole = "低壓電線桿",
	MVPole = "中壓電線桿",
	MVPole2 = "中壓電線桿 2",
	HVPole = "高壓電線桿",
	SmallMVPole1 = "小型中壓電線桿 1",
	SmallMVPole2 = "小型中壓電線桿 2",
	SmallMVPole3 = "小型中壓電線桿 3",
	SmallMVPole4 = "小型中壓電線桿 4",
	AdvancedMVPole = "進階中壓電線桿",
	FestiveHVPole = "節慶高壓電線桿",
	ItemRateMeter = "物品流量計",
	CoalDrill = "煤礦鑽機",
	FancyCoalDrill = "豪華煤礦鑽機",
	AdvancedCoalDrill = "進階煤礦鑽機",
	CopperDrill = "銅礦鑽機",
	AdvancedCopperDrill = "進階銅礦鑽機",
	IronDrill = "鐵礦鑽機",
	IndustrialDrill = "工業鑽機",
	OilRig = "鑽油平台",
	AmericanOilRig = "美式鑽油平台",
	ElectricFurnace = "電爐",
	AdvancedElectricFurnace = "進階電爐",
	IndustrialElectricFurnace = "工業電爐",
	Alloyer = "合金爐",
	BlastFurnace = "高爐",
	BlastFurnaceMK2 = "高爐 MK2",
	Press = "壓板機",
	PressMK2 = "壓板機 MK2",
	IndustrialPress = "工業壓板機",
	Roller = "滾壓機",
	RollerMK2 = "滾壓機 MK2",
	IndustrialRoller = "工業滾壓機",
	GrinderMK2 = "研磨機 MK2",
	CraftAssembler = "組裝機",
	RawMill = "生料磨機",
	Firebox = "燃燒室",
	IndustrialFirebox = "工業燃燒室",
	GasBurner = "氣體燃燒器",
	GasCryogenicPlant = "氣體低溫分離廠",
	TurboExpander = "渦輪膨脹機",
	ChemicalReactor = "化學反應器",
	OxidationPlant = "氧化廠",
	AdvancedOxidationPlant = "進階氧化廠",
	AdvancedOilSeparator = "進階油品分離器",
	IndustrialOilSeparator = "工業油品分離器",
	AtmosphericDistillationPlant = "常壓蒸餾廠",
	IndustrialPlasticMolder = "工業塑膠成型機",
	PlasticMoldingMachine = "塑膠成型機",
	PlasticRefinery = "塑膠精煉廠",
	LogicAssembler = "邏輯組裝機",
	Scrubber = "空氣洗滌器",
	Polisher = "凝結水精處理機",
	SteamCondenser = "蒸汽冷凝器",
	CompactCoalPowerPlant = "小型燃煤電廠",
	ElectricWaterHeater = "電熱水器",
	WaterPump2 = "水泵 2",
	SteamTurbine = "蒸汽渦輪機",
	SmallTurbine = "小型渦輪機",
	LargeTurbine = "大型渦輪機",
	SolarPanel = "太陽能板",
	SolarPanel2 = "太陽能板 2",
	SolarPanel3 = "太陽能板 3",
	["4PanelSolar"] = "四面太陽能板",
	SolarFarm1 = "太陽能農場",
	WindTurbine1 = "風力發電機 1",
	WindTurbine2 = "風力發電機 2",
	WindTurbine3 = "風力發電機 3",
	WindTurbine4 = "風力發電機 4",
	Tree = "樹木農場的樹",

	-- Roblox 完全未翻譯的建築／機器名稱補齊
	["3TurbineWind"] = "三渦輪風力發電機",
	["Battery (Unused)"] = "電池（未使用）",
	Beacon = "信標",
	BigLiquidBurner = "大型廢液燃燒器",
	Bridge = "橋樑",
	CoalTractor = "燃煤拖拉機",
	ConveyorIntersectionLeft = "左向交叉輸送帶",
	ConveyorIntersectionRight = "右向交叉輸送帶",
	ConveyorNoWalls = "無護欄輸送帶",
	DieselEngineCoolantInput = "柴油機冷卻液入口",
	DieselEngineStarter = "柴油機啟動器",
	DieselEngineThrottleController = "柴油機節流閥控制器",
	DoubleMVBattery = "雙聯中壓電池",
	FestiveCoolingTower = "節慶冷卻塔",
	FestiveHVPowerControl = "節慶高壓電力控制器",
	GoKart = "卡丁車",
	GoldBattery = "黃金電池",
	HMV = "高壓中壓發電機（HMV）",
	HMVT = "高壓中壓變壓器（HMVT）",
	HPSWell = "高壓蒸氣井",
	HVAdvancedPowerRateCalculator = "高壓進階電力流量計",
	HVBatteryMK2 = "高壓電池 MK2",
	HVPowerControl = "高壓電力控制器",
	HVPowerDump = "高壓電力洩放器",
	HandCrankMK2 = "手搖發電機 MK2",
	IndustrialHVBattery = "工業高壓電池",
	LaunchPad = "彈射台",
	LogicAnalogDecoder = "邏輯類比解碼器",
	LogicAnalogEncoder = "邏輯類比編碼器",
	MVToLVConverter = "中壓轉低壓轉換器",
	ModularResearchController = "模組化研究控制器",
	ModularResearchDronePort = "模組化研究無人機坪",
	ModularResearchLab = "模組化研究實驗室",
	OGOilRig = "初代鑽油平台",
	OGResearchStation = "初代研究站",
	OGSolarPanel = "初代太陽能板",
	OPPowerRateMeter = "超強電力流量計",
	PresentsPackingMachine = "禮物包裝機",
	ProximityTest = "接近感應測試器",
	Scaffolding = "鷹架",
	Scaffolding2x2 = "鷹架 2x2",
	ShortConveyor = "短輸送帶",
	SmartConveyor = "智慧輸送帶",
	SodiumHydroxideWell = "氫氧化鈉井",
	Splitatron = "分流器",
	UndergroundFluidPipe = "地下流體管線",

	-- 其他常見錯譯修正
	Light = "燈具",
	Light2 = "燈具 2",
	TallLight = "高桿燈",
	Spotlight = "聚光燈",
	SpotlightTower = "聚光燈塔",
	FluidRateMeter = "流體流量計",
	LargeFluidRateMeter = "大型流體流量計",
	AdvancedPowerRateMeter = "進階電力流量計",
	AdvancedPollutionMeter = "進階污染測量儀",
	PollutionMeter = "污染測量儀",
	ResearchTrackingPanel = "研究追蹤面板",
	SatelliteDish = "衛星天線",
	SatelliteDishController = "衛星天線控制器",
	ModularTurbineControlRoom = "模組化渦輪機控制室",
}

-- 2.2 物品名稱（涵蓋產線規劃 ITEM_ZH + 遊戲漏翻 8 項）
local ITEM_ZH = {
	Gear = "齒輪",
	MEG = "乙二醇 MEG",
	PTA = "對苯二甲酸 PTA",
	NGL = "天然氣凝液 NGL",
	LNG = "液化天然氣 LNG",
	Ethylene = "乙烯",
	Paraxylene = "對二甲苯",
	Rawmix = "水泥生料",
	Aggregate = "骨料",
	Condensate = "冷凝水",
	Yellowcake = "黃餅",
	Naphtha = "石腦油",
	Residue = "殘渣",
	["Raw Gas"] = "原料氣",
	["Tail Gas"] = "尾氣",
	["Water-Free Gas"] = "無水氣體",
	["Phosphorus Oxychloride"] = "三氯氧磷",
	["Hardened Plastic Casing"] = "硬化塑膠外殼",
	["Iron Drill Head"] = "鐵鑽頭",
	["Treated Raw Iron"] = "處理過的原鐵",
	["Treated Raw Copper"] = "處理過的原銅",
	["Treated Rock"] = "處理過的岩石",
	["Dirty Lithium Sulfate"] = "粗硫酸鋰",
	["Spent Fuel"] = "用過燃料",
	["8 Karat Gold"] = "8K 金",
	["10 Karat Gold"] = "10K 金",
	["12 Karat Gold"] = "12K 金",
	["18 Karat Gold"] = "18K 金",
	["24 Karat Gold"] = "24K 金",
	Steam = "蒸氣",
	["High Pressure Steam"] = "高壓蒸氣",
	["Low Pressure Steam"] = "低壓蒸氣",
	["Shallow Earth Fragment"] = "淺層地球碎片",
	["Medium Earth Fragment"] = "中層地球碎片",
	["Deep Earth Fragment"] = "深層地球碎片",
	["Reprocessed Uranium"] = "再處理鈾",
	["Coke Fuel"] = "焦炭",
	["Copper Mix"] = "銅混料",
	["Molten Purple Gold"] = "熔融紫金",
	["Gold Wire"] = "金線",
	["Plastic Pellets"] = "塑膠粒",
	["Plastic Bottle"] = "塑膠瓶",
	-- Roblox 完全未翻譯物品補齊
	["Dev Dynamite"] = "開發者炸藥",
	["Packed Present"] = "包裝好的禮物",
	["Tungsten Ingot"] = "鎢錠",
	Uranium = "鈾",
}

-- 2.3 UI 介面、分類、商店、統計、設定、權限與場內互動文字
local UI_EXACT_ZH = {
	-- 背包分類（原本完全沒翻譯或錯譯）
	["Catagory"] = "分類",
	["Category"] = "分類",
	["Decorations"] = "裝飾",
	["Extractors"] = "開採機",
	["Factories"] = "工廠",
	["Logic"] = "邏輯",
	["Misc"] = "雜項",
	["Modular"] = "模組化",
	["Pipes"] = "管線",
	["Power"] = "電力",
	["Tanks"] = "儲槽",
	["NA"] = "無",

	-- 世界統計（WorldStats）
	["World Statistics"] = "世界統計數據",
	["Currency:"] = "貨幣：",
	["World:"] = "世界：",
	["Power grid:"] = "電力網：",
	["Items:"] = "物品：",
	["Base"] = "基本",
	["Extra"] = "進階",
	["Time Since Last Gain: Never"] = "距上次獲得：從未",
	["Start Collecting Data"] = "開始收集數據",
	["Stop Collecting Data"] = "停止收集數據",

	-- 商店（Store）
	["Store"] = "商店",
	["Donate"] = "贊助",
	["Gift Gamepass"] = "贈送通行證",
	["Advanced Measurement Devices"] = "進階測量裝置",
	["Gamepass purchases require rejoining the game"] = "購買通行證後需重新進入遊戲才會生效",

	-- 商店通行證完整介紹
	["Buy this game pass to gain exclusive access to:\n• Sandbox Mode: Available immediately without earning the Heavy Duty badge.\n• Developer Items: Unlock exclusive sandbox machines like the Dev Solar Panel for unlimited power, the Hot Water Pump for instant 400°C water, and item spawners that allow spawning any items inside pipes.\n• All Machine Variants: Access all previously locked machine variants in sandbox mode."] =
		"購買此通行證即可解鎖以下專屬內容：\n• 沙盒模式：無需取得「重型工業」徽章即可立即使用。\n• 開發者道具：解鎖專屬沙盒機器，包含無限電力的開發者太陽能板、瞬間輸出 400°C 熱水的熱水泵，以及可在管線內生成任意物品的物品生成器。\n• 全機器外觀變體：在沙盒模式中使用所有先前鎖定的機器變體。",

	["Buy this game pass to gain exclusive access to the Advanced Pollution Meter. This machine offers several unique features to enhance your gameplay:\n• Precise Pollution Measurement: Evaluate pollution levels accurately to three decimal places.\n• Detailed Pollution Chart: Examine an in-depth chart of your pollution data for better analysis and control.\n• Convenient Monitoring: Use the provided chair to observe the pollution in your world comfortably!"] =
		"購買此通行證即可專屬解鎖「進階污染測量儀」，提供以下進階功能：\n• 精準污染測量：將污染數值精確顯示至小數點後三位。\n• 詳細污染圖表：查看完整的污染趨勢圖表，方便分析與管控。\n• 舒適監控：附帶座椅，讓你輕鬆監測世界污染狀況！",

	["Buy this game pass to gain exclusive access to the Advanced World Statistics Menu:\n• Start tracking your world statistics\n• See a global power consumption and production value\n• See global item consumption and production values\nTo find the Advanced World Statistics, navigate to World Statistics (found in Settings>World>World Statistics), then click Extra on the tab and Start Collecting Data!"] =
		"購買此通行證即可專屬解鎖「進階世界統計選單」：\n• 開始即時追蹤世界統計數據\n• 查看全廠總發電量與總耗電量\n• 查看全廠物品總產量與總消耗量\n開啟方式：前往「設定 > 世界 > 世界統計數據」，切換至「進階」分頁並點擊「開始收集數據」！",

	["Buy this game pass to gain exclusive access to:\n• Advanced Power Rate Meter: Track and analyze power flow with detailed charts and accurate numbers.\n• Fluid Rate Meter & Item Rate Meter: Easily monitor flow throughout your pipes."] =
		"購買此通行證即可專屬解鎖：\n• 進階電力流量計：以詳細圖表與精確數值追蹤並分析電力流向。\n• 流體流量計與物品流量計：輕鬆監測管線中的流體與物品流量。",

	-- 設定與權限修正
	["Researching"] = "研究權限",
	["Cranker"] = "手搖工",
	["HUD Size - Default | 75%"] = "抬頭顯示器大小 - 預設 | 75%",
	["GUI Size - Default | 100%"] = "介面大小 - 預設 | 100%",

	-- 場內機器螢幕（SurfaceGui / BillboardGui）
	["Truck Depot Info"] = "卡車貨站資訊",
	["Drive"] = "駕駛",
	["Auto Sell ON"] = "自動出售：開啟",
	["Auto Sell OFF"] = "自動出售：關閉",
	["Research"] = "研究",
}

-- 2.4 未翻譯的機器說明（Shop.description，已標準化換行空白）
local SHOP_DESC_ZH = {
	["KABOOM.\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"轟隆！\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Performs AND operations."] = "執行 AND（且）邏輯運算。",
	["Performs OR operations."] = "執行 OR（或）邏輯運算。",
	["Performs XOR operations."] = "執行 XOR（互斥或）邏輯運算。",
	["Performs NAND operations.\n\nMake sure to power the supply line!"] = "執行 NAND（反及）邏輯運算。\n\n請確保已接通供電線路！",
	["Performs NOR operations.\n\nMake sure to power the supply line!"] = "執行 NOR（反或）邏輯運算。\n\n請確保已接通供電線路！",
	["Performs NOT operations.\n\nMake sure to power the supply line!"] = "執行 NOT（非）邏輯運算。\n\n請確保已接通供電線路！",
	["Refines Crude Diesel, Poor Quality Diesel & Diesel into their better counterparts.\n\nRequires Machine Oil to operate properly."] =
		"將粗柴油、劣質柴油與柴油精煉為更高品質的柴油。\n\n需供應機油才能正常運作。",
	["Melts ores down into liquids. Faster than the original furnace at the cost of increased power consumption and pollution\n\nOnly one input required."] =
		"將礦石熔煉為液態金屬。比一般電爐更快，但耗電量與污染更高。\n\n只需單一輸入接口。",
	["A large scale oxidation plant specialized in nuclear fuel processing."] = "專用於核燃料處理的大型氧化廠。",
	["Measures pollution more accurately than the default pollution meter and graphs the results."] = "比一般污染測量儀更精準地測量污染，並以圖表呈現變化趨勢。",
	["Measures power in fancy ways and displayed in a graph."] = "以進階方式測量電力並顯示圖表。",
	["Measures power in fancy ways and displays a chart."] = "以進階方式測量電力並顯示圖表。",
	["Measures power in fancy ways and displayed in a graph.\n\nCan only be used with HV, while the normal one cannot be used with HV."] =
		"以進階方式測量電力並顯示圖表。\n\n僅適用於高壓（HV）線路；一般電力流量計無法用於高壓線路。",
	["You can only have 1 copy of this machine in your world. It combines Present Box and any other item to a present. Presents get sent to the north pole and sold for snowflakes (snowflake amount is based on item's price). Snowflakes can be used in the Christmas store to buy limited items. Packages 0.25/s items without machine oil and 0.5/s with machine oil."] =
		"每個世界限放 1 台。將禮物盒與任意物品組合成禮物，送往北極換取雪花（雪花數量取決於物品售價），可在聖誕商店兌換限定道具。未加機油時每秒打包 0.25 件，加入機油後為 0.5 件/秒。",
	["\"Work smarter not harder\"\n\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"「聰明工作，而非蠻幹」\n\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["the killer of machines"] = "機器殺手",
	["Scrapped content, left for 0.12 or 1.0 release."] = "廢案內容，保留至 0.12 或 1.0 版本。",
	["Very big alarm!!!!"] = "超大型警報器！！！！",
	["Throws any liquids into the air.\n\n<font color='rgb(255, 0, 0)'><b>(Burning anything other than water (particularly RESIDUE) causes serious pollution).</b></font> This variant is functionally identical to the Liquid Burner but looks cooler."] =
		"將任意液體燃燒排放至空氣中。\n\n<font color='rgb(255, 0, 0)'><b>（燃燒水以外的任何液體——尤其是殘渣——會造成嚴重污染！）</b></font> 功能與一般廢液燃燒器相同，但外觀更帥氣。",
	["Throws any liquids into the air.\n\n<font color='rgb(255, 0, 0)'><b>(Burning anything other than water (particularly RESIDUE) causes serious pollution).</b></font>"] =
		"將任意液體燃燒排放至空氣中。\n\n<font color='rgb(255, 0, 0)'><b>（燃燒水以外的任何液體——尤其是殘渣——會造成嚴重污染！）</b></font>",
	["Dumps any liquid into the ground.\n\n<font color='rgb(255, 0, 0)'><b>(Dumping anything other than water (particularly RESIDUE) causes serious pollution).</b></font>"] =
		"將任意液體傾倒至地面。\n\n<font color='rgb(255, 0, 0)'><b>（傾倒水以外的任何液體——尤其是殘渣——會造成嚴重污染！）</b></font>",
	["Dumps any item into the ground.\n\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"將任意物品丟棄到地面。\n\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["A giant image frame!"] = "超大型圖片展示框！",
	["Converts water into steam for turbines.\n\"so you are telling me its 100% safe?\"\n\"we'll see\" - Chaos_12346"] =
		"將水加熱轉換為蒸氣以驅動渦輪機。\n「所以你說這 100% 安全？」\n「走著瞧吧」 - Chaos_12346",
	["Advanced breaker technology."] = "進階斷路器技術。",
	["Just a bridge."] = "就是一座橋。",
	["for normal players: useless, for developers: s t o n k s"] = "對一般玩家：毫無用處；對開發者：財源滾滾",
	["Candy Cane!! Woohooo!! Grows faster than normal trees."] = "拐杖糖！！耶！！生長速度比普通樹木更快。",
	["we forgor the barrel\nwas there a limit to cold? i hope not\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"我們忘記裝砲管了\n冷卻有下限嗎？希望沒有\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["we found the barrel, however we still cant find the screws nor a welder\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"我們找到砲管了，但還是找不到螺絲和焊槍\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Can handle more advanced recipes than the regular chemical reactor. Input order does not matter. Environment does not matter either.\nHas a monitor that can control its speed and efficiency at the cost of power."] =
		"可處理比一般化學反應器更進階的配方。不限輸入順序，也不受環境影響。\n內建控制螢幕，可消耗額外電力調整速度與效率。",
	["Wow, Christmas tree!\n\nI for sure don't regret spending all of my hard earned snowflakes on this!"] =
		"哇，是聖誕樹！\n\n我絕對不後悔把辛苦賺來的雪花全花在這上面！",
	["To grow trees, a sprinkler is required to be within range.\n\nHarvesting must take place within the range of a FarmHarvester.\n\n<font color='rgb(255,255,0)'>(Trees develop more slowly in places with heavy pollution, and in areas starting with -50% pollution).</font>"] =
		"樹木生長需在灑水器覆蓋範圍內。\n\n採收必須在樹木採收機範圍內進行。\n\n<font color='rgb(255,255,0)'>（在嚴重污染區域，或污染低於 -50% 的區域，樹木生長會變慢。）</font>",
	["<b><font color=\"rgb(35, 226, 255)\">Item unlocked as a group reward.</font></b>\nBored of moving around on your own two legs? Do you dislike the environment? Introducing the CEO of Pollution! Just your casual Coal Tractor. WARNING: it actually pollutes the environment!"] =
		"<b><font color=\"rgb(35, 226, 255)\">群組獎勵解鎖道具。</font></b>\n厭倦了用雙腳走路？討厭環保？隆重介紹污染界執行長——燃煤拖拉機！警告：它真的會污染環境！",
	["Outputs fluids to the bypass if its below the set temperature."] = "當流體低於設定溫度時，將其分流輸出至旁路。",
	["A pipe"] = "一條管線。",
	["a pipe"] = "一條管線。",
	["ha you cant afford this, broke guy. we also welded on a high-voltage node too!\n\nHey who added this logic node?"] =
		"哈，窮光蛋你買不起的。我們還順手焊了一個高壓接點上去！\n\n欸，誰加了這個邏輯接點？",
	["Provides air for combustion in the engine.\n\nAttaches to the sides of Crankshafts.\n\n(Larger engines may require multiple Air Inputs)."] =
		"為引擎燃燒提供空氣。\n\n安裝於曲軸兩側。\n\n（大型引擎可能需要多個進氣口。）",
	["The brain of a modular engine.\n\nAttach Crankshafts in front of it to start building an engine.\n\nOne modular diesel engine needs only <b><font color='rgb(255,0,0)'>ONE</font></b> controller! Any more will break the engine."] =
		"模組化柴油引擎的核心大腦。\n\n在前方連接曲軸即可開始組裝引擎。\n\n每台模組化柴油引擎只需要 <b><font color='rgb(255,0,0)'>1 個</font></b> 控制器！裝超過一個會導致引擎故障。",
	["Provides coolant for the engine.\n\nAttaches to the sides of Crankshafts.\n\n(Larger engines may require multiple Coolant Inputs)."] =
		"為引擎提供冷卻液。\n\n安裝於曲軸兩側。\n\n（大型引擎可能需要多個冷卻液入口。）",
	["Allows expantion of an engine by increasing the amount of connection points."] = "增加連接點以擴展柴油引擎規模。",
	["Crankshaft that allows you to go sideways.\n\nAttaches to the sides of Crankshafts."] = "可向側邊延伸的曲軸。\n\n安裝於曲軸兩側。",
	["Increases torque by consuming air and fuel.\n\nAttaches to the sides of Crankshafts.\n\n(Multiple Cyclinders can be used in the same engine)"] =
		"消耗空氣與燃料以提升扭力。\n\n安裝於曲軸兩側。\n\n（同一台引擎可安裝多個汽缸。）",
	["Perfect to cover up all the ugly spots! (Can be used on any side)\n\n<i>Yeah that's it.</i>"] =
		"完美遮蓋引擎醜醜的地方！（可安裝於任意側面）\n\n<i>對，就這樣。</i>",
	["Allows exhaust build-up to exit the engine.\n\nAttaches to the sides of Crankshafts.\n\n(Larger engines may require multiple exhaust pipes)."] =
		"將引擎內累積的廢氣排出。\n\n安裝於曲軸兩側。\n\n（大型引擎可能需要多組排氣管。）",
	["Stores energy and makes the engine slightly more efficient.\n\nAs a side effect, the engine will start up and shutdown slower. Looks very cool though!"] =
		"儲存動能並略微提升引擎效率。\n\n副作用是引擎啟動與停機都會變慢，但看起來很帥！",
	["Provides a way to input fuel into an engine.\n\n<b>Better quality diesel will run for longer!</b>\n\nAttaches to the sides of Crankshafts.\n\n(Larger engines may require multiple Fuel Inputs)."] =
		"為引擎輸入燃料。\n\n<b>品質越好的柴油可運轉越久！</b>\n\n安裝於曲軸兩側。\n\n（大型引擎可能需要多個燃料入口。）",
	["Converts torque into usable power.\n\nAttaches to the end of a crankshaft chain, at the front of an engine.\n\n(Larger engines may require multiple generators to achieve peak efficiency)."] =
		"將扭力轉換為可用電力。\n\n安裝於引擎前方曲軸鏈的末端。\n\n（大型引擎可能需要多台發電機以達最高效率。）",
	["Allows you to see information about an engine's operation status.\n\nAttaches to the sides of Crankshafts."] =
		"檢視引擎的即時運轉狀態資訊。\n\n安裝於曲軸兩側。",
	["Helps start up heavier engines."] = "協助啟動較重型的大型柴油引擎。",
	["Allows to meet demand by changing throttle.\n\nAttaches to the sides of Crankshafts."] =
		"透過調整節流閥以配合負載需求。\n\n安裝於曲軸兩側。",
	["An electric radiator. Can run without electricity too. Radiates heat from the input liquid. Works best with water. In short, turns hot water to room temperature water."] =
		"電動散熱器，不接電也能運作。將輸入液體的熱量散出，對水效果最佳——簡言之就是把熱水冷卻成室溫水。",
	["Heats Water using Electricity. Click the number for the respective temperature to set it. 350°C requires HV Energy (needs a transformer, unlocked later on), the others normal."] =
		"使用電力加熱水。點擊對應溫度數字即可設定目標溫度。350°C 需使用高壓電力（需後續解鎖的變壓器），其餘溫度用一般電力即可。",
	["Exhausts the output of the Coal Power Plant. Use filters to reduce pollution"] = "排放燃煤電廠的廢氣。可裝入濾網以降低污染。",
	["Cools down distilled water so it can be used again in the condenser. It does not lose water in the process. Now in a festive mood! 10/10 would recommend - Santa."] =
		"冷卻蒸餾水以便回到冷凝器循環使用，過程中不會損失水量。現在充滿節慶氛圍！滿分推薦 —— 聖誕老人。",
	["Safety hazard 101:"] = "安全隱患入門 101：",
	["Acts as a power overflow and can limit how much power can flow through each connection. Now has extra lights and stuff. 108% Safe, 0 fire hazards included."] =
		"作為電力溢流與限流器，可限制每個接點的通過電量。現在多了節慶燈飾，108% 安全，保證 0 火災風險。",
	["Acts as a power overflow and can limit how much power can flow through each connection."] =
		"作為電力溢流與限流器，可限制每個接點允許通過的電量。",
	["Displays how many liters/s are flowing through it. Can graph temperature and flow too."] =
		"顯示每秒通過的流體公升數（L/s），並可繪製溫度與流量曲線圖。",
	["Displays how many liters/s are flowing through it. Can also show graphs of temperature and flow."] =
		"顯示每秒通過的流體公升數（L/s），並可顯示溫度與流量曲線圖。",
	["Displays how many items/s are flowing through it. Can also graph how flow changes."] =
		"顯示每秒通過的物品數量（個/秒），並可繪製流量變化圖。",
	["footstep power!\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"腳步發電！\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Enriches Uranium-238 & Uranium-235 mix to a higher percentage of Uranium-235."] =
		"將鈾-238 與鈾-235 混合物濃縮為更高比例的鈾-235。",
	["Compresses gasses (such as nitrogen). Compressed gas is high temperature. This is one of the important components in coolant production for the Gas Cryogenic Plant."] =
		"壓縮氣體（如氮氣）。壓縮後的氣體溫度會升高，是替氣體低溫分離廠製造冷卻氣體的重要設備。",
	["A big sphere that can cool down and separate water-free gas into more useful products (notably, methane). Can also refine NGL, Tail gas and liquefy Methane into LNG."] =
		"大型球形設備，可冷卻並分離無水氣體為更有價值的產物（尤其是甲烷），也能精煉天然氣凝液（NGL）、尾氣，以及將甲烷液化為液化天然氣（LNG）。",
	["Gas Turbine Blades. Operates similarly to how a steam turbine's blades operate. High pressure gas hits its blades which in turn makes it spin. This is the way your gas turbine extracts energy from compressed air that has been heated by fuel. More turbines = generally more energy extraction, BUT turbine blades contribute a lot to the total friction cost of the turbine, so too many = bad. A good starting amount is 3-4 blades."] =
		"燃氣渦輪葉片。原理類似蒸汽渦輪葉片：高壓熱氣衝擊葉片帶動旋轉，藉此從加熱後的壓縮空氣中提取能量。葉片越多通常提取能量越多，但同時會大幅增加摩擦損耗，過多反而有害。建議從 3~4 組葉片開始配置。",
	["Gas Turbine Exhaust. This is where all of the air and burn products exit. Darker exhaust tends to mean your turbine is more polluting. If there is visible flames, that may indicate poor efficiency of burn in combustion chambers and may need to be checked out. Though, sometimes, some burn while starting is normal and expected."] =
		"燃氣渦輪排氣口，所有空氣與燃燒產物皆由此排出。排氣顏色越深代表污染越重；若出現明火，通常表示燃燒室燃燒效率不佳需要檢查（但啟動初期偶有噴火屬正常現象）。",
	["This is the main brain of the entire gas turbine. It acts as both the starter and the generator for the entire turbine. Contains a monitor which helps with assembly and running of the turbine."] =
		"整座燃氣渦輪機的核心主控，同時擔任啟動馬達與發電機。內建監控螢幕，可協助組裝與運轉調整。",
	["Optional boiler attachment that goes after turbines and before the exhaust. It can recover any heat that would generally be lost as exhaust otherwise. Coolant should be water (ideally: Distilled Water). Hot distilled water can then be run to power modular turbines after making steam using Heat Exchangers."] =
		"選配的餘熱回收裝置，安裝在渦輪葉片之後、排氣口之前，可回收原本隨廢氣流失的熱能。冷卻水應使用水（理想為蒸餾水），加熱後的蒸餾水可送往熱交換器產生蒸氣以驅動模組化渦輪機。",
	["Gas Turbine Large Compressor. A transition from air inputs to compressors. It counts as one ordinary medium compressor. A large compressor is mandatory for every gas turbine. You may only have one in a gas turbine as well."] =
		"燃氣渦輪大型壓縮機，連接進氣口與中壓壓縮機的過渡段，效能等同於 1 組中型壓縮機。每座燃氣渦輪機必須安裝且僅能安裝 1 座。",
	["Gas Turbine Compressor. Spins very fast and compresses the air input. More compressors = higher compression ratio (higher pressure achieved), but a lot more load for the the turbine to keep the compressors spinning. High pressure is important for good fuel burn (especially if the fuel is a liquid)."] =
		"燃氣渦輪壓縮機，高速旋轉以壓縮進氣。壓縮機越多，壓縮比與壓力越高，但維持轉動所需的負載也越大。高壓對充分燃燒燃料（特別是液體燃料）至關重要。",
	["Used to heat water for use as a coolant in a boiler, resulting in hot steam. The heated steam can then be used to generate power.\n\n<b>Uses a lot of water</b>."] =
		"利用地熱加熱水，供鍋爐作為熱源產生高溫蒸氣來發電。\n\n<b>耗水量非常大</b>。",
	["Navigate your world in style!\n\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"帥氣地穿梭你的工業世界！\n\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Stores a lot of power, and is fancy."] = "儲存大量電力，而且金碧輝煌。",
	["it technically does work\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"嚴格來說它真的能動\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Grinds ores and other materials into their crushed up variants!\n\nWho could have guessed a grinder grinds?"] =
		"將礦石與其他材料研磨成粉碎形態！\n\n誰能想到研磨機真的會研磨呢？",
	["So you need power? Well, I've got something perfect for you!"] = "缺電嗎？我這裡有最完美的解決方案！",
	["Transports enough power for a whole city, or for one nuclear reactor?..\n\nConnects though a HV Transformer"] =
		"輸送足以供應整座城市——或一座核反應爐——的電力？\n\n需透過高壓變壓器連接。",
	["Congratulations on beating Impossible²! This Hand Crank is very janky but fun."] =
		"恭喜通關 Impossible²！這台手搖發電機很怪但很好玩。",
	["Essentially an upgraded Boiler to handle larger amounts of fluid, and like other machines of this type, it can connect to Power Plants for information.\n\nActs the exact same as the Vertical Heat Exchanger."] =
		"本質上是升級版鍋爐，可處理更大量的流體，並能連接電廠傳輸監控資訊。\n\n功能與立式熱交換器完全相同。",
	["Essentially an upgraded Boiler to handle larger amounts of fluid, and like other machines of this type, it can connect to Power Plants for information."] =
		"本質上是升級版鍋爐，可處理更大量的流體，並能連接電廠傳輸監控資訊。",
	["a bo'o wa'er but hot and its a dev item lol"] = "一杯超燙的水，而且是開發者道具哈哈",
	["We don't understand how this magically changes time..."] = "我們也搞不懂它怎麼能神奇地改變時間……",
	["Now faster than sound!\n\n(It all depends on how much power you give this monster)"] =
		"現在比音速還快！\n\n（全看你餵給這頭怪獸多少電力）",
	["Main controller and power of a tree farm. Makes all trees (except Candy Cane Tree) output 50% more logs during winter months (December, January and February)\n\nAll parts need to be in range for them to work.\n\n<b><font color='rgb(255,0,0)'>(Only one is needed per FARM! Multiples in the same range will break each other!)</font></b>\n\n(Parts of the modular farm aren't required to connect nicely)."] =
		"樹木農場主控制器與供電核心。在冬季月份（12、1、2 月）可讓所有樹木（拐杖糖樹除外）的原木產量提升 50%。\n\n所有農場組件皆須位於範圍內才能運作。\n\n<b><font color='rgb(255,0,0)'>（每座農場只需 1 台！同範圍內放置多台會互相衝突！）</font></b>",
	["Main controller and power of a tree farm.\n\nAll parts need to be in range for them to work.\n\n<b><font color='rgb(255,0,0)'>(Only one is needed per FARM! Multiples in the same range will break each other!)</font></b>\n\n(Parts of the modular farm aren't required to connect nicely)."] =
		"樹木農場主控制器與供電核心。\n\n所有農場組件皆須位於範圍內才能運作。\n\n<b><font color='rgb(255,0,0)'>（每座農場只需 1 台！同範圍內放置多台會互相衝突！）</font></b>",
	["Stores more power because it looks more industrial(ist)."] = "因為長得更有工業風，所以能存更多電。",
	["Better Plastic Molding Machine in all ways"] = "全方位更強的塑膠成型機。",
	["Presses Ingots into plates.\n\nCan accommodate more recipes than the standard press."] =
		"將金屬錠壓製成板材。\n\n可支援比標準壓板機更多的配方。",
	["Allows you to play custom music!"] = "可播放自訂音樂！",
	["Is used to produce drill heads for the Mineshaft Drill"] = "用於製造礦井鑽機所需的鑽頭。",
	["Boing"] = "蹦！",
	["Performs Half Adder operations.\n\nIf Bit 1 or Bit 2 is on then 1 is output.\nIf Bit 1 and Bit 2 are on then 2 is output."] =
		"執行半加器運算。\n\n若位元 1 或位元 2 其一為開，輸出 1。\n若位元 1 與位元 2 皆為開，輸出 2。",
	["Allows production of 2x Microchips up to 8x64x, the number doubles for each full step until 64x, after that it goes up by 1x64x for 6 steps each.\n\nCan only be automated by building a setup using logic.\n\nEach step requires the items shown in the recipe.\n\nMachine Oil speeds it up, timing remains somewhat random.\nPower requirement is per action."] =
		"可生產 2x 至 8x64x 微晶片：到達 64x 前每完整步驟倍增，之後每 6 步增加 1x64x。\n\n僅能透過邏輯電路自動化。\n\n每步驟皆需配方所列物品。機油可加速運作（節奏仍具些許隨機性），耗電按每次動作計算。",
	["Outputs a 1 tick pulse when pressed."] = "按下時輸出 1 tick 的脈衝訊號。",
	["Has several different sounds that it can play as an alarm."] = "內建多種警報音效可供播放。",
	["Allows you to output signals with specific timings and durations.\n\n(There are 6 ticks in a second)"] =
		"依指定間隔與持續時間輸出邏輯訊號。\n\n（每秒為 6 ticks）",
	["Does a lil bit of dabbling with the signals"] = "對訊號做一點小微調。",
	["Delays logic signals by a custom amount of ticks.\n\nCan handle multiple signals at once."] =
		"將邏輯訊號延遲指定的 tick 數。\n\n可同時處理多組訊號。",
	["Only lets fluid pass if it recieves a signal."] = "僅在收到邏輯訊號時允許流體通過。",
	["When given a signal the memory will constantly output logic power until the reset has been triggered.\n\nMake sure to power the supply line!"] =
		"收到訊號後持續輸出邏輯電力，直到觸發重設為止。\n\n請確保已接通供電線路！",
	["Turns long signals into one tick pulse."] = "將長訊號轉換為單一 tick 脈衝。",
	["Has the provided chance to output a signal when triggered. Decimal inputs are rounded"] =
		"觸發時依設定機率輸出訊號，小數輸入會四捨五入。",
	["Increases the power inside a signal. (Takes low mamyflux signals and turns them back into higher mamyflux signals)\n\nMake sure to power the supply line!"] =
		"增強邏輯訊號強度（將微弱的 MF 訊號恢復為較高強度）。\n\n請確保已接通供電線路！",
	["Allows you to enable and disable the flow of logic power!"] = "可手動開啟或關閉邏輯電力流通！",
	["The all-in-one solution for converting medium voltages into low voltages without frying anything."] =
		"將中壓安全轉換為低壓的一體化方案，絕不燒毀設備。",
	["Drills out different materials based on depth.\nCan have a variety of different drill heads (Copper, Iron, Steel, Tungsten Carbide).\nAcids help drill heads last longer.\nCan also use dynamite to dig down faster.\nExperimentation is recommended!"] =
		"依挖掘深度開採不同資源。\n可安裝多種鑽頭（銅、鐵、鋼、碳化鎢）。\n注入酸液可延長鑽頭壽命，也可使用炸藥加速下挖。\n建議多多嘗試不同搭配！",
	["When you're making enough steam for a turbine but you're too poor for a power plant."] =
		"當你的蒸氣夠驅動渦輪機，但還蓋不起整座電廠時的好幫手。",
	["Pumps raw gas out of the ground which can be further refined afterwards.\nFeed a liquid booster (Nitrogen, Pressurized Nitrogen, Machine Oil) and/or an item booster (Sand, Aggregate) to increase output.\nSand lowers liquid booster consumption by 50%. Check recipes to see how each combination of boosters compare."] =
		"從地底抽取可進一步精煉的原料氣。\n可輸入液體增產劑（氮氣、加壓氮氣、機油）與／或固體增產劑（沙子、骨料）來提高產量。\n沙子可降低 50% 液體增產劑消耗，詳情請見配方書。",
	["Just an old relic, forgotten in time"] = "只是被時光遺忘的古老遺跡。",
	["\"my pocket hurts\" - every business man in the world"] = "「我的荷包好痛」—— 全世界每一位企業家",
	["Separates raw rocks and some other materials into more usable forms. Notably used for Uranium Processing."] =
		"將原岩與其他材料分離為更有用的形態，特別用於鈾礦加工。",
	["Turns Plastic Pellets (available from Plastic Production Facility) into Plastic Bottles (which can be converted into Water Bottles) or Plastic Casing (which can eventually be converted into Gearboxes)."] =
		"將塑膠粒（由塑膠生產設施製成）成型為塑膠瓶（可製成水瓶）或塑膠外殼（可進一步製成變速箱）。",
	["The final process in manufacturing plastic pellets for use in the Plastic Molding Machine."] =
		"製造塑膠粒的最終工序，成品可供塑膠成型機使用。",
	["Measures the pollution in your world.\n\n<font color='rgb(253, 114, 0)'><b>Pollution can have serious repercussions!</b></font>\n\nUse scrubbers (researched later on) to remove pollution!"] =
		"測量世界中的污染值。\n\n<font color='rgb(253, 114, 0)'><b>污染過高會帶來嚴重後果！</b></font>\n\n請使用後續解鎖的空氣洗滌器來清除污染！",
	["Presents!!!!"] = "禮物！！！！",
	["Turns toys and present boxes into packed presents which could be used to get event currency.\n\n<b>Recipes:</b>\nPlanks + Black Dye -> CraftAssembler = Toy\nCoal -> Grinder = Black Dye\nPaper + Black Dye = Present Box\nOak Logs + Water -> Grinder = Paper"] =
		"將玩具與禮物盒打包成包裝禮物，用以換取活動貨幣。\n\n<b>配方：</b>\n木板 + 黑色染料 → 組裝機 = 玩具\n煤 → 研磨機 = 黑色染料\n紙 + 黑色染料 = 禮物盒\n橡木原木 + 水 → 研磨機 = 紙",
	["we went bankrupt, please buy\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"我們破產了，拜託買吧\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Consumes 0.5 units per second of any solid item. Research efficiency threshold (soft cap) depends entirely on the number of active Research Station 2s, while research speed is determined by the item's research value (found in its recipe book entry). It's recommended to monitor your current research statistics using the Research Tracking Panel."] =
		"每秒消耗 0.5 個任意固體物品。研究效率門檻（軟上限）取決於運作中的研究站 2 數量，研究速度則由物品的研究值決定（見配方書）。建議搭配「研究追蹤面板」即時查看研究數據。",
	["Requires two different items to operate, consuming 0.1 units per second from each input node. Research speed is determined by the item's research value (found in the recipe book), while research efficiency threshold (the soft cap) is based on the item's sell value. Make sure to use the Research Tracking Panel for exact statistics. Experimentation is recommended!"] =
		"需同時輸入兩種不同物品，每個入口每秒消耗 0.1 個。研究速度取決於物品研究值（見配方書），效率門檻（軟上限）取決於物品售價。建議搭配「研究追蹤面板」查看精確數據並多方嘗試！",
	["Helps track metrics related to research progress. Useful at any stage of the game, as it helps see how fast your research progress is going and when it will start to gradually slow down (research efficiency threshold or also known as the research soft cap). Up until you reach the efficiency threshold, you will gain research at a constant speed. Afterwards, you will gain less and less research points."] =
		"追蹤各項研究進度指標，在遊戲各階段皆非常實用：可查看目前研究速度與開始衰減的門檻（研究效率軟上限）。未達門檻前研究速度固定，超過後取得的研究點將逐漸遞減。",
	["Consumes 75kMF/s to operate. Needs to be paired with Satelite Dish Controller to do anything meaningful!\nPowerful piece of scientific radar. Able to scream into and receive from the void we call space. Combine this with some Satelite Dish Controllers to get a bonus on your Research Point production (RP/s)! More info can be seen at the Research Tracking Panel."] =
		"運作耗電 75kMF/s，需搭配「衛星天線控制器」才能發揮作用！\n強大的科研雷達，可向太空發射並接收訊號，與控制器配合能提升研究點產出速度（RP/s）。詳情請見研究追蹤面板。",
	["Displays the binary number that is input and outputs the overflow as binary number."] =
		"顯示輸入的二進位數值，並將溢位部分以二進位輸出。",
	["The most recent advanced invention."] = "最新最先進的偉大發明（告示牌）。",
	["Hop on boys we're going to lapland!!"] = "上車啦各位，我們要去拉普蘭！！",
	["Converts a steam into power and water.\nUses 1/5 of the Steam of Large Turbine but is 25% more efficient\nHigher temperature steam generates greater power.\n\n(It's highly suggested to circulate the water back to the boiler because there is no water loss)."] =
		"將蒸氣轉換為電力與水。\n耗氣量僅為大型渦輪機的 1/5，但效率高出 25%。蒸氣溫度越高發電量越大。\n\n（過程不損耗水量，強烈建議將水循環回鍋爐重複使用。）",
	["The coal power plant but in a snow globe!!! Snows when you interact with it\nSometimes it even starts snowing/raining in your world!"] =
		"雪球裡的燃煤電廠！！！互動時會飄雪，有時甚至會讓你的世界下雪或下雨！",
	["The nuclear reactor but in a snow globe!!! Snows when you interact with it\nIt even clears a little bit of radiation from your world! Don't ask why it's so expensive."] =
		"雪球裡的核反應爐！！！互動時會飄雪，甚至能清除世界裡一點點輻射！別問為什麼這麼貴。",
	["fren :D"] = "好朋友 :D",
	["Heats up during the day. Hard to use to power a boiler but can provide additional heat in some cases."] =
		"白天自動升溫。單獨驅動鍋爐較吃力，但可作為輔助熱源。",
	["A humble spawnpoint."] = "一個樸素的出生點。",
	["An incredible pipe for transporting items."] = "超厲害的物品輸送分流管線。",
	["Make it shine brightly and loudly."] = "讓它明亮又響亮地照耀吧。",
	["Make it shine brightly and semi-loudly."] = "讓它明亮且微微響亮地照耀吧。",
	["Make it shine brightly. Allows you to aim a high power spotlight at any location! Looks very cool at night."] =
		"讓它明亮照耀！可將高功率聚光燈對準任意位置，夜晚效果超酷。",
	["Glows brighter the lower your PPH is (the more in negative), Jason's world is in the heavens now"] =
		"污染值（PPH）越低（負值越多）就越亮，Jason 的世界現在已經在天堂了。",
	["Condenses Low Pressure Steam into Condensate, which can be refined back into Distilled Water. Functions similarly to a boiler, except it cools instead of heating. Can be connected to the powerplant using the data node and data cable.\nHot water can be cooled down in a Cooling Tower. Condensate can be cleaned back into Distilled Water in a Polisher, to be used in the Heat Exchanger again."] =
		"將低壓蒸氣冷凝為冷凝水，後續可再精煉回蒸餾水。運作類似鍋爐但改為冷卻，並可透過數據線連接電廠。\n熱水可送至冷卻塔降溫；冷凝水可經「凝結水精處理機」淨化回蒸餾水，再送回熱交換器循環利用。",
	["A throne well-suited for an industrialist with too much money to their name.\n\nSources say its made of pure <font color='rgb(162, 53, 157)'><b>Purple Gold</b></font>!"] =
		"最適合錢多到花不完的工業家王座。\n\n據說是由純 <font color='rgb(162, 53, 157)'><b>紫金</b></font> 打造！",
	["Allows you to control when to output signal based on the time of day!"] = "可依據遊戲內晝夜時間控制何時輸出邏輯訊號！",
	["Space update came early through our 100% pure mamytemium rocket!\n\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"靠著 100% 純 mamytemium 火箭，太空更新提前到來了！\n\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["Gives sprinklers water.\n\n(Regardless of the tank's volume, <b>one</b> tank is required for every <b>three</b> sprinklers.)"] =
		"為灑水器供水。\n\n（無論儲槽容量大小，每 <b>3 台</b> 灑水器需要配置 <b>1 座</b> 水槽。）",
	["Removes pollution faster than a scrubber but slows down in negative pollution values.\nOnly accepts Water."] =
		"清除污染速度比空氣洗滌器更快，但在負污染值時效率會下降。\n僅接受一般水。",
	["A highly specialized turbine that can reach very high RPM. Used for converting pressurized gasses (such as pressurized nitrogen) that is at room temperature (or lower) into very cold gas. Refunds a portion of the power used to compress gasses."] =
		"可達極高轉速的專用渦輪機，用於將室溫（或更低）的加壓氣體（如加壓氮氣）膨脹為極低溫氣體，並回收部分壓縮耗電。",
	["Uranium! (this is a joke machine)"] = "鈾！（這是一台搞笑機器）",
	["WALL??\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"牆壁？？\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["It's a very COOL wall door. What else do you want to know?"] = "這是一扇超酷的牆門，你還想知道什麼？",
	["With a transparent mesh fence"] = "附帶透明鐵絲網圍欄。",
	["Its a wall in a T form, what else can be said"] = "就是一面 T 字型牆壁，沒什麼好說的。",
	["Its a wall in a + form, what else can be said"] = "就是一面十字型牆壁，沒什麼好說的。",
	["Its a straight wall, these names should be recognizable"] = "就是一面直線牆壁，看名字應該就懂了。",
	["Its a wall in that turns by 90 degrees, what else can be said"] = "就是一面 90 度轉角牆壁，沒什麼好說的。",
	["Treats different types water into distilled water. Useful for filling up loops in power plants (like the Coal Power Plant and Nuclear Power Plant). Due to the slow speed of treating water, distilled water should be recirculated at all times!\n\nHotter steam means more water treated per second with less steam consumption."] =
		"將各種水質淨化為蒸餾水，適合補充燃煤或核能電廠的循環迴路。由於處理速度較慢，蒸餾水務必持續循環利用！\n\n蒸氣溫度越高，每秒處理水量越多且蒸氣消耗越少。",
	["Is the fog coming? You will not know. Or will you know? With this machine you will know everything!\n\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"濃霧要來了嗎？你不會知道——還是會呢？有了這台機器你將無所不知！\n\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["This coin looks familiar...\n<b>Click on it again while it is flying in the air to pull it towards your camera!</b>\nNOTE: All users can interact with the coin and only you will see its positions.\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"這枚硬幣看起來好眼熟……\n<b>在它飛在空中時再次點擊，可將它拉向鏡頭！</b>\n注意：所有玩家都能互動，但只有你會看到它的位置。\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
	["This is very practical!\n<font color='rgb(255, 100, 100)'><b>April fools item!</b></font>"] =
		"這非常實用！（寬版黃金儲物倉）\n<font color='rgb(255, 100, 100)'><b>愚人節限定道具！</b></font>",
}

-- 2.5 進階技術指南（Shop.detailedDescription，23 條完整翻譯）
local DETAILED_DESC_ZH = {
	["Notice:\nUsing cold Liquid Nitrogen for Gas Cryogenic Plant is suboptimal. Cool down nitrogen (as a gas) using compressors, heat exchangers and turbo expanders (read more about those in their pages). It will save you a lot of power!"] =
		"注意：\n直接用液態氮替氣體低溫分離廠降溫效率並不理想。請改用壓縮機、熱交換器與渦輪膨脹機冷卻「氣態氮」（詳見各機器頁面），可省下大量電力！",
	["Also has a heat exchanger mode, which makes the boiler work as a counter-flow heat exchanger, allowing you to exchange temperatures of two fluids."] =
		"另具備熱交換器模式，可使鍋爐作為逆流熱交換器運作，在兩種流體間進行熱交換。",
	["Water boiling:\nHot water input heats up the boiler, allowing the unpressurized side (steam water in) to heat up and boil into steam. 1L of water is 30L of steam. The boiler can produce up to 90L/s of steam."] =
		"燒水產氣：\n熱水入口替鍋爐加熱，使非加壓側（蒸氣進水口）的水升溫沸騰為蒸氣。1L 水可產生 30L 蒸氣，單台鍋爐最高可產出 90L/s 蒸氣。",
	["Heat exchanger mode:\nAllows you to transfer heat from fluid A to fluid B.\nUseful for advanced cryogenics, where you need to take away heat from pressurized gasses, in order to cool them further in a Turbo Expander.\nFor example, using already cold gas (from a previous loop) to cool down room temperature pressurized gas further."] =
		"熱交換器模式：\n將流體 A 的熱量傳遞給流體 B。\n在進階低溫製程中非常實用：可先替加壓氣體預冷，再送進渦輪膨脹機進一步降溫（例如用上一迴路的冷氣體去冷卻室溫加壓氣體）。",
	["Notice:\nFor undisturbed steam production, it is important that no pipe gets clogged. If even one of the four pipes clog, steam production will stop.\nSteam is also produced only when the boiler is above 100°C."] =
		"注意：\n為維持穩定產氣，四條管線皆不可堵塞；只要任一條堵塞，蒸氣生產就會立刻停止。\n此外，鍋爐溫度必須高於 100°C 才會產生蒸氣。",
	["Heating water is notoriously very expensive, as water takes a lot of energy to heat up."] =
		"加熱水極度耗電，因為水的比熱非常高，需要大量能量才能升溫。",
	["Mechanic:\nThe heater tries to reach the set temperature by consuming the required power from the nodes.\nThis means that heating up warmer incoming water requires less power than heating up water at room temperature."] =
		"運作機制：\n電熱水器會從電力接點消耗所需電量以達到設定溫度。\n因此輸入溫度較高的水會比加熱室溫水更省電。",
	["Power draw shown in recipes is an estimate for gas input at 18°C. Higher input temperatures will result in higher power usage."] =
		"配方顯示的耗電量是以 18°C 進氣溫度估算；進氣溫度越高，實際耗電量越大。",
	["Has an in-built cooler (not the most efficient, but it can do the job. Uses 700kMF/s). For optimal use, you need to use external coolant (such as Nitrogen)"] =
		"內建冷卻器（效率普通但可堪用，耗電 700kMF/s）。為達最佳效能，建議使用外部冷卻氣體（如氮氣）。",
	["Build order\n1. Generator;\n2. Exhaust;\n3. [optional] Heat Exchangers;\n4. Turbine Blades;\n5. Combustion Chambers;\n6. Medium Compressors;\n7. Large Compressor;\n8. Air intake 2s;\n9. Air intake 1;"] =
		"組裝順序\n1. 發電機\n2. 排氣口\n3. [選配] 熱交換器\n4. 渦輪葉片\n5. 燃燒室\n6. 中型壓縮機\n7. 大型壓縮機\n8. 進氣口 2\n9. 進氣口 1",
	["Working principle\nCompressors at the start of the turbine compress air, which then gets heated by fuel being burnt in the combustion chambers.\nThis hot high pressure air is then used to spin turbine blades.\nOptionally, it may also use some of its excess heat to warm up water\nA good turbine covers its compressor cost (compressors take a lot of energy to run) AND makes good power at 3600 RPM!"] =
		"運作原理\n前端壓縮機壓縮空氣後，由燃燒室燃燒燃料加熱；高溫高壓氣體推動渦輪葉片旋轉發電，亦可選配熱交換器利用餘熱加熱水。\n優秀的燃氣渦輪機在 3600 RPM 下不僅能負擔壓縮機耗電，還能穩定輸出可觀電力！",
	["Important\nToo many compressors may make your turbine very inefficient or unable to start! Start with 3-5 compressors, before trying more"] =
		"重要\n壓縮機裝太多會導致效率極低甚至無法啟動！建議先從 3~5 組壓縮機開始測試。",
	["Experimentation with designs and setups is highly advised!"] = "強烈建議多方嘗試不同設計與配置！",
	["Rough fuel list\nFuels are divided into four main categories:\n1. Gasses (for example Methane, Hydrogen) - low ideal combustion temperature and pressure\n2. Gasolines (for example Gasoline, Gasoline E10, Leaded Gasoline) - medium ideal combustion temperature and pressure\n3. Diesels (for example Refined Diesel, Diesel) - high ideal combustion temperature and pressure\n4. Oils (for example Crude Oil, Heavy Oil) - super high ideal combustion temperatures and pressure. VERY dirty."] =
		"燃料分類概覽\n燃料分為四大類：\n1. 氣體（如甲烷、氫氣）—— 理想燃燒溫度與壓力較低\n2. 汽油類（如汽油、E10 汽油、含鉛汽油）—— 理想溫度與壓力中等\n3. 柴油類（如精煉柴油、柴油）—— 理想溫度與壓力較高\n4. 重油類（如原油、重油）—— 理想溫度與壓力極高，且污染極重。",
	["Important\nTurbine shuts off after 3400 RPM, if its starter is still running. By this point, your turbine is meant to be self sustaining (covering its compressor and friction cost).\nTurbine likely needs a redesign (different fuels, different component amounts and placement) if it is unable to reach 3600 RPM."] =
		"重要\n若啟動器在轉速超過 3400 RPM 後仍在運轉，渦輪機會自動停機。此時渦輪應已能自行維持轉速（抵銷壓縮機與摩擦損耗）。\n若無法達到 3600 RPM，請重新調整設計（更換燃料、組件數量或排列）。",
	["WARNING\nDumping liquids (like RESIDUE) can cause severe pollution.\nOnly water is non-polluting."] =
		"警告\n傾倒液體（例如殘渣）會造成嚴重污染。\n只有水不會產生污染。",
	["Allows you to control a modular (steam) turbine's generator and sync it to make power. NOTE: powerplants like coal power plant and nuclear power plant have in-built turbine controllers and this is just an extra."] =
		"用於控制模組化蒸汽渦輪機的發電機並執行併網同步發電。注意：燃煤電廠與核電廠已內建控制器，此設備屬於額外獨立控制器。",
	["WARNING:\nHaving several controllers connected to the same turbine may be unpredictable."] =
		"警告：\n將多個控制器同時連接至同一座渦輪機可能會產生無法預期的行為。",
	["Mechanic:\nTurbines are synchronized at around 3600 RPM.\nIn order to sync, you must be spinning at 3590-3610 RPM and your RPM change should be anywhere from 0-5 RPM/s. Then press the button and you will sync.\nOnce synced, increase the generator engagement step by step, while decreasing your steam bypass.\nYou make the most power when your RPM change is close to 0 RPM/s."] =
		"運作機制：\n渦輪機約於 3600 RPM 時進行併網同步。\n同步條件：轉速維持在 3590~3610 RPM，且轉速變化率落在 0~5 RPM/s 之間，按下按鈕即可同步。\n同步後請逐步提高發電機負載並同時調降蒸氣旁通；當轉速變化率接近 0 RPM/s 時發電量最大。",
	["Coolant gasses for cryogenics:\nNitrogen - the easiest to obtain early on. To obtain enough nitrogen, you must run the Cryogenic Plant with its in-built cooler at -45°C, refining Water-Free gas.\nHydrogen - an all-rounder coolant. Can cool down to much lower temperatures, compared to nitrogen, in the turbo expander.\nHelium - pretty good coolant. Can cool down to the lowest temperatures in the turbo expander. However, it is the hardest to obtain by far."] =
		"低溫製程冷卻氣體：\n氮氣 —— 前期最容易取得。可先以低溫分離廠內建冷卻器於 -45°C 精煉無水氣體取得足夠氮氣。\n氫氣 —— 全能型冷卻氣體，在渦輪膨脹機中可降至比氮氣更低的溫度。\n氦氣 —— 極佳冷卻氣體，在渦輪膨脹機中可達最低溫，但取得難度最高。",
	["Cold gas is a requirement for proper cryogenic plant operation and methane refining."] =
		"冷氣體是氣體低溫分離廠正常運作與精煉甲烷的必要條件。",
	["Mechanic:\nPressurized gas spins turbine blades at very high RPM (needs constant good flow for efficient spin). The gas spins the blades by expanding, and in turn cooling down.\nRoom temperature input = cold output\nCold input = very cold output\nYou can achieve cold input by cooling down room temperature pressurized gas with another production loop's cold gas (like nitrogen) in a Boiler set to Heat Exchanger mode."] =
		"運作機制：\n加壓氣體以極高轉速推動渦輪葉片（需穩定充足的氣流以維持效率），氣體膨脹做功並同時降溫。\n室溫進氣 ＝ 低溫出氣；低溫進氣 ＝ 極低溫出氣。\n可將鍋爐切換為熱交換器模式，利用另一迴路的冷氣體（如冷氮氣）先預冷室溫加壓氣體。",
	["Basic guide on cooling gas:\n1. Compress the gas with a Gas Compressor\n2. Cool down the pressurized gas to room temperature (with a Boiler set to heat exchanger mode)\n3. Turbo-expand the pressurized gas in a Turbo Expander"] =
		"氣體冷卻基本步驟：\n1. 使用氣體壓縮機將氣體加壓\n2. 以設為熱交換器模式的鍋爐將加壓氣體冷卻回室溫\n3. 送入渦輪膨脹機進行膨脹降溫",
}

-- 前綴型長說明（處理極長且含活動字樣的說明）
local PREFIX_DESC_RULES = {
	{
		prefix = "Does not conduct research on its own. Must be placed next to the 'fuller' side of a Research Station 3",
		zh = "本身不獨立進行研究，必須緊鄰研究站 3 的較寬側放置以組成複合結構。連接後耗電提高至 5 MMF/s，並大幅提升研究效率軟上限；完成內建邏輯小遊戲（將本週期 4 位元輸出加上前一週期的 4 位元數值，正確輸入至 5 位元入口）可進一步提高軟上限。",
	},
	{
		prefix = "Similar to the Research Station 2, but designed to use fluids (0.5L/s).",
		zh = "類似研究站 2，但改為消耗流體（0.5 L/s）。它提供研究速度（RP/s）倍率加成，作為現有研究站的增幅配件使用（流體研究倍率見配方書）。需搭配衛星天線（可放世界任意處）運作，更多控制器可進一步提升研究速度。",
	},
	{
		prefix = "<b>!!!!2025 Christmas Event Item. No longer functional after the event!!!!</b>",
		zh = "<b>!!!!2025 聖誕活動道具，活動結束後已停止運作!!!!</b>\n每個世界限放 1 台，放置時須朝北。向北極發射裝滿禮物的砲彈以換取 <b>雪花</b>（用於活動商店兌換限定物品）。滿速運作需每秒 1 個指定物品與 1 個禮物盒。",
	},
}

-- ═══════════════════════════════════════════════════════════════
--  3. 建立合併查表（精準鍵 + 自動展開 CamelCase 空格鍵）
-- ═══════════════════════════════════════════════════════════════

local EXACT_MAP = {}

local function registerExact(key, value)
	if type(key) == "string" and key ~= "" and type(value) == "string" and value ~= "" then
		EXACT_MAP[key] = value
		local norm = normalizeLookupKey(key)
		if norm ~= "" then
			EXACT_MAP[norm] = value
		end
	end
end

for k, v in pairs(MACHINE_ZH) do
	registerExact(k, v)
	local spaced = k:gsub("(%l)(%u)", "%1 %2"):gsub("_", " ")
	if spaced ~= k then
		registerExact(spaced, v)
	end
end

for k, v in pairs(ITEM_ZH) do
	registerExact(k, v)
end

for k, v in pairs(UI_EXACT_ZH) do
	registerExact(k, v)
end

for k, v in pairs(SHOP_DESC_ZH) do
	registerExact(k, v)
end

for k, v in pairs(DETAILED_DESC_ZH) do
	registerExact(k, v)
end

-- 查詢物品或機器名稱（供動態樣板內嵌翻譯使用）
local function translateEntityName(name)
	local clean = trim(name)
	return EXACT_MAP[clean] or EXACT_MAP[normalizeLookupKey(clean)] or clean
end

-- ═══════════════════════════════════════════════════════════════
--  4. 動態樣板規則（處理含數值、單位、內嵌物品名的動態文字）
-- ═══════════════════════════════════════════════════════════════

local function translateDynamic(rawText)
	local norm = normalizeLookupKey(rawText)
	if norm == "" then
		return nil
	end

	-- 1) 精準查表優先
	local exact = EXACT_MAP[rawText] or EXACT_MAP[norm]
	if exact then
		return exact
	end

	-- 2) 前綴長文比對
	for _, rule in ipairs(PREFIX_DESC_RULES) do
		if norm:sub(1, #rule.prefix) == rule.prefix then
			return rule.zh
		end
	end

	-- 3) WorldStats 動態統計樣板
	local worldName = norm:match('^"(.+)" World Statistics:$')
	if worldName then
		return "「" .. worldName .. "」世界統計數據："
	end

	local val = norm:match("^(.+) in Balance$")
	if val then
		return "目前餘額：" .. val
	end

	val = norm:match("^(.+) Earned in Total$")
	if val then
		return "累計獲得：" .. val
	end

	val = norm:match("^(.+) Items Sold in Total$")
	if val then
		return "累計出售物品：" .. val
	end

	val = norm:match("^(.+) Machines Placed$")
	if val then
		return "已放置機器：" .. val
	end

	val = norm:match("^(.+) Hours Played$")
	if val then
		return "已遊玩時數：" .. val .. " 小時"
	end

	val = norm:match("^Time Since Last Gain: (.+) ago$")
	if val then
		return "距上次獲得：" .. val .. " 前"
	end

	val = norm:match("^Started tracking: (.+) ago$")
	if val then
		return "開始追蹤於：" .. val .. " 前"
	end

	val = norm:match("^Average: (.+)$")
	if val then
		return "平均：" .. val
	end

	val = norm:match("^Last Gain: (.+)$")
	if val then
		return "上次獲得：" .. val
	end

	val = norm:match("^Average power consumption: (.+)$")
	if val then
		return "平均耗電量：" .. val
	end

	val = norm:match("^Average power production: (.+)$")
	if val then
		return "平均發電量：" .. val
	end

	val = norm:match("^Average power lost: (.+)$")
	if val then
		return "平均電力損耗：" .. val
	end

	val = norm:match("^Total power consumed: (.+)$")
	if val then
		return "累計耗電量：" .. val
	end

	val = norm:match("^Total power produced: (.+)$")
	if val then
		return "累計發電量：" .. val
	end

	val = norm:match("^Total power lost: (.+)$")
	if val then
		return "累計電力損耗：" .. val
	end

	-- 4) 設定頁「Toast Size - XX%」修正（避免被 Roblox 翻成「吐司大小」）
	val = norm:match("^Toast Size %- (.+)$")
	if val then
		return "通知大小 - " .. val
	end

	-- 5) 場內卡車貨站（Truck Depot）SurfaceGui 動態文字
	val = norm:match("^(.+) Units Boxed$")
	if val then
		return "已裝箱：" .. val .. " 件"
	end

	val = norm:match("^Loading: (.+)$")
	if val then
		return "裝載中：" .. translateEntityName(val)
	end

	val = norm:match("^Est%. Value: (.+)$")
	if val then
		return "預估價值：" .. val
	end

	-- 6) 商店贈禮提示
	val = norm:match('^Found: (<font .+</font>)$')
	if val then
		return "已找到玩家：" .. val
	end

	local gpTag, gpRest = norm:match('^Gifting: (<font .+</font>)(.*)$')
	if gpTag then
		return "贈送項目：" .. gpTag .. gpRest
	end

	-- 7) 電力單位保護（防止 Roblox 把 "100/100 MF" 翻成「多重火力」或把 "500 MF/S" 翻成「毫伏/秒」）
	-- 僅當字串只包含數字、符號與 MF / kMF / MMF / GMF / TMF 單位時攔截並保持正確單位
	if norm:match("^[~%+%-]?[%d%.,/]+%s*[kMGT]?MF/[sS]$") then
		return (norm:gsub("/S$", "/s"))
	end
	if norm:match("^[~%+%-]?[%d%.,/]+%s*[kMGT]?MF$") then
		return norm
	end

	local ioDir, ioVal = norm:match("^(Output|Input):%s*(.+)$")
	if ioDir and ioVal then
		local prefix = (ioDir == "Output") and "輸出：" or "輸入："
		return prefix .. (ioVal:gsub("/S$", "/s"))
	end

	return nil
end

-- ═══════════════════════════════════════════════════════════════
--  5. 翻譯引擎（雙層混合 + Weak Table 追蹤 + 安全還原）
-- ═══════════════════════════════════════════════════════════════

local Engine = {
	Enabled = true,
	Connections = {},
	Tracked = setmetatable({}, { __mode = "k" }), -- [Instance] = { origText, origAutoLocalize, applied, prop, conn }
	TrackedList = setmetatable({}, { __mode = "v" }),
}

local function addGlobalConn(conn)
	table.insert(Engine.Connections, conn)
	return conn
end

local function isIgnoredInstance(inst)
	local sg = inst:FindFirstAncestorOfClass("ScreenGui")
	if sg and IGNORED_GUI_NAMES[sg.Name] then
		return true
	end
	return false
end

local function applyToGuiText(inst)
	if not Engine.Enabled then
		return
	end
	if not inst or not inst.Parent or isIgnoredInstance(inst) then
		return
	end

	local prop = inst:IsA("TextBox") and "PlaceholderText" or "Text"
	local current = inst[prop]
	if type(current) ~= "string" then
		return
	end

	local rec = Engine.Tracked[inst]
	if rec and rec.applied == current then
		return
	end

	local translated = translateDynamic(current)
	if translated and translated ~= current then
		if not rec then
			rec = {
				prop = prop,
				origText = current,
				origAutoLocalize = inst.AutoLocalize,
				applied = nil,
			}
			Engine.Tracked[inst] = rec
			table.insert(Engine.TrackedList, inst)
		else
			rec.origText = current
		end

		rec.applied = translated
		if inst.AutoLocalize then
			inst.AutoLocalize = false
		end
		if inst[prop] ~= translated then
			inst[prop] = translated
		end
	elseif rec and rec.applied ~= nil then
		-- 遊戲動態改寫為其他不在字典中的新文字：還原 AutoLocalize 讓 Roblox 內建翻譯接手
		rec.origText = current
		rec.applied = nil
		if inst.AutoLocalize ~= rec.origAutoLocalize then
			inst.AutoLocalize = rec.origAutoLocalize
		end
	end
end

local function applyToPrompt(prompt)
	if not Engine.Enabled or not prompt or not prompt.Parent then
		return
	end
	local rec = Engine.Tracked[prompt]
	local act = prompt.ActionText
	local obj = prompt.ObjectText

	local newAct = (type(act) == "string" and act ~= "") and translateDynamic(act) or nil
	local newObj = (type(obj) == "string" and obj ~= "") and translateDynamic(obj) or nil

	if (newAct and newAct ~= act) or (newObj and newObj ~= obj) then
		if not rec then
			rec = {
				isPrompt = true,
				origAct = act,
				origObj = obj,
				origAutoLocalize = prompt.AutoLocalize,
			}
			Engine.Tracked[prompt] = rec
			table.insert(Engine.TrackedList, prompt)
		end
		if newAct and newAct ~= act then
			rec.appliedAct = newAct
			prompt.ActionText = newAct
		end
		if newObj and newObj ~= obj then
			rec.appliedObj = newObj
			prompt.ObjectText = newObj
		end
		if prompt.AutoLocalize then
			prompt.AutoLocalize = false
		end
	end
end

local HOOKED = setmetatable({}, { __mode = "k" })

local function hookInstance(inst)
	if not inst or HOOKED[inst] then
		return
	end

	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		if isIgnoredInstance(inst) then
			return
		end
		HOOKED[inst] = true
		local prop = inst:IsA("TextBox") and "PlaceholderText" or "Text"
		applyToGuiText(inst)
		local conn = inst:GetPropertyChangedSignal(prop):Connect(function()
			if Engine.Enabled then
				applyToGuiText(inst)
			end
		end)
		table.insert(Engine.Connections, conn)
	elseif inst:IsA("ProximityPrompt") then
		HOOKED[inst] = true
		applyToPrompt(inst)
		local c1 = inst:GetPropertyChangedSignal("ActionText"):Connect(function()
			if Engine.Enabled then
				applyToPrompt(inst)
			end
		end)
		local c2 = inst:GetPropertyChangedSignal("ObjectText"):Connect(function()
			if Engine.Enabled then
				applyToPrompt(inst)
			end
		end)
		table.insert(Engine.Connections, c1)
		table.insert(Engine.Connections, c2)
	end
end

local function scanContainerAsync(root)
	if not root then
		return
	end
	local descendants = root:GetDescendants()
	for i, d in ipairs(descendants) do
		if not Engine.Enabled then
			return
		end
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") or d:IsA("ProximityPrompt") then
			hookInstance(d)
		end
		if i % 250 == 0 then
			task.wait()
		end
	end
end

local function restoreAll()
	for _, inst in ipairs(Engine.TrackedList) do
		if inst and inst.Parent then
			local rec = Engine.Tracked[inst]
			if rec then
				pcall(function()
					if rec.isPrompt then
						if rec.appliedAct and inst.ActionText == rec.appliedAct then
							inst.ActionText = rec.origAct
						end
						if rec.appliedObj and inst.ObjectText == rec.appliedObj then
							inst.ObjectText = rec.origObj
						end
						inst.AutoLocalize = rec.origAutoLocalize
					else
						if rec.applied and inst[rec.prop] == rec.applied then
							inst[rec.prop] = rec.origText
						end
						inst.AutoLocalize = rec.origAutoLocalize
					end
				end)
				rec.applied = nil
				rec.appliedAct = nil
				rec.appliedObj = nil
			end
		end
	end
end

-- ═══════════════════════════════════════════════════════════════
--  6. 公開 API 與初始化
-- ═══════════════════════════════════════════════════════════════

local API = {}

function API.Refresh()
	if not Engine.Enabled then
		return
	end
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if pg then
		task.spawn(scanContainerAsync, pg)
	end
	local plots = workspace:FindFirstChild("Plots")
	if plots then
		task.spawn(scanContainerAsync, plots)
	end
end

function API.SetEnabled(enabled)
	enabled = (enabled == true)
	if Engine.Enabled == enabled then
		return
	end
	Engine.Enabled = enabled
	if enabled then
		API.Refresh()
	else
		restoreAll()
	end
end

function API.Unload()
	Engine.Enabled = false
	for _, conn in ipairs(Engine.Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Engine.Connections)
	restoreAll()
	if ENV[STATE_KEY] == API then
		ENV[STATE_KEY] = nil
	end
end

-- 診斷工具：列出目前 PlayerGui 內尚未被 Roblox 或本腳本翻譯的英文文字
function API.DumpUntranslated()
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return {}
	end
	local seen = {}
	local out = {}
	for _, g in ipairs(pg:GetChildren()) do
		if g:IsA("ScreenGui") and not IGNORED_GUI_NAMES[g.Name] then
			for _, d in ipairs(g:GetDescendants()) do
				if d:IsA("TextLabel") or d:IsA("TextButton") then
					local txt = trim(d.Text or "")
					if txt ~= "" and txt:match("[A-Za-z][A-Za-z]+") and not seen[txt] then
						local ok, loc = pcall(function()
							return d.LocalizedText
						end)
						local shown = (d.AutoLocalize and ok and type(loc) == "string") and loc or txt
						if shown == txt then
							seen[txt] = true
							table.insert(out, string.format("[%s] %s", g.Name, txt))
						end
					end
				end
			end
		end
	end
	table.sort(out)
	for _, line in ipairs(out) do
		print("[遊戲漢化-未翻譯] " .. line)
	end
	print(string.format("[遊戲漢化] 共發現 %d 條未翻譯英文文字", #out))
	return out
end

ENV[STATE_KEY] = API

-- 啟動監聽
local playerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
if playerGui then
	addGlobalConn(playerGui.DescendantAdded:Connect(function(inst)
		if Engine.Enabled then
			hookInstance(inst)
		end
	end))
	task.spawn(scanContainerAsync, playerGui)
end

local plots = workspace:FindFirstChild("Plots")
if plots then
	addGlobalConn(plots.DescendantAdded:Connect(function(inst)
		if Engine.Enabled then
			hookInstance(inst)
		end
	end))
	task.spawn(scanContainerAsync, plots)
else
	addGlobalConn(workspace.ChildAdded:Connect(function(child)
		if child.Name == "Plots" then
			addGlobalConn(child.DescendantAdded:Connect(function(inst)
				if Engine.Enabled then
					hookInstance(inst)
				end
			end))
			task.spawn(scanContainerAsync, child)
		end
	end))
end

print("[Industrialist 遊戲漢化] 已啟用（統一詞彙 + 補齊未翻譯 UI／機器／物品／說明）")
