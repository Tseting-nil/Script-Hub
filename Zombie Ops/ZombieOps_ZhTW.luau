--!nocheck
-- ══════════════════════════════════════════════════════════════════════
--  Zombie Ops (Z日行動) 大廳繁體中文浮動翻譯視窗（獨立 Userscript · gethui）
--  特色：完全不修改任何遊戲 GUI（嚴格唯讀 PlayerGui），
--        偵測大廳選取四框（Bracket）與卡片點擊事件，自動在 gethui() 彈出
--        對應角色／槍械／植入物／植入物箱的完整繁體中文翻譯視窗。
--  操作：可拖曳標題列移動位置；按 × 隱藏，重新選取項目會再次彈出；
--        呼叫 getgenv()._ZOZhTW.Unload() 可完整卸載。
-- ══════════════════════════════════════════════════════════════════════

if typeof(gethui) ~= "function" then return end
local okHui, hui = pcall(gethui)
if not okHui or not hui then return end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunSvc = game:GetService("RunService")
local LP = Players.LocalPlayer
if not LP then return end

local env = (type(getgenv) == "function") and getgenv()
if type(env._ZOZhTW) == "table" and type(env._ZOZhTW.Unload) == "function" then
	pcall(env._ZOZhTW.Unload)
end

-- ── 唯讀載入遊戲設定表（用於補充槍械數值等資訊，找不到時自動略過）──
local WeaponsCfg = nil
pcall(function() WeaponsCfg = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Weapons")) end)

-- ── 1. 角色資料（全 34 名）──
local OPERATORS: { [string]: { zh: string, role: string, desc: string } } = {
	ASSAULT = {
		zh = "突擊兵", role = "前線步槍手",
		desc = "永遠第一個破門。防彈背心搭配夜視儀，輕量化裝備確保高速機動。",
	},
	GUNNER = {
		zh = "重機槍手", role = "重火力支援",
		desc = "屍潮來襲時死守防線。擁有全隊最重裝甲、防毒面具與自動機槍塔。",
	},
	MEDIC = {
		zh = "醫護兵", role = "戰地醫護",
		desc = "讓整個小隊屹立不倒。可部署醫療站持續治療周圍所有隊友。",
	},
	RECON = {
		zh = "偵察兵", role = "偵察與精準射手",
		desc = "小隊的前哨之眼。在屍潮必經之路佈設鐵絲網拖延敵人。",
	},
	BREACHER = {
		zh = "破門手", role = "近戰突入",
		desc = "殺開血路。全黑戰術裝、呼吸器，以及能黏附在任何物體上的 C4 炸藥。",
	},
	SHADOW = {
		zh = "暗影", role = "夜間滲透者",
		desc = "從戰靴到頭套一身漆黑。配戴四目夜視儀並在側翼佈置闊劍地雷。",
	},
	SWAT = {
		zh = "特警", role = "戰術突擊",
		desc = "深藍防彈甲、面罩與全罩防彈面盾。震撼彈能讓整群屍潮定在原地。",
	},
	SNIPER = {
		zh = "狙擊手", role = "遠程狙擊手",
		desc = "千里之外無聲獵殺。消音栓動狙擊槍搭配近戰衝鋒手槍，身披偽裝斗篷。",
	},
	COMMANDER = {
		zh = "指揮官", role = "小隊指揮官",
		desc = "掌控整場戰局。激勵小隊、空投免換彈彈藥箱，並呼叫戰機轟炸屍潮。",
	},
	IRONSKIN = {
		zh = "鐵膚", role = "前線硬漢",
		desc = "異變讓他皮膚硬如磐石。能硬扛足以擊倒他人的重擊，並佈下一排捕獸夾死鎖屍潮。",
	},
	PATHFINDER = {
		zh = "探路者", role = "空降先鋒",
		desc = "第一個跳傘標定著陸點。信號彈誘敵、煙霧彈脫身，並呼叫傘兵空降支援。",
	},
	SCAVENGER = {
		zh = "拾荒者", role = "資源回收專家",
		desc = "靠戰場殘骸維生。釘刺炸彈癱瘓敵群、從屍體回收彈藥與生命，並築起廢鐵高牆阻敵。",
	},
	SOVEREIGN = {
		zh = "主宰者", role = "蟲巢統帥",
		desc = "蟲巢意識寄生於脊椎，如今亡者皆聽其號令。策反屍潮自相殘殺、召喚亡靈軍團並以孢子削弱敵人。",
	},
	INFERNO = {
		zh = "煉獄", role = "烈焰特勤",
		desc = "從火海之城走出後從未冷卻。以烈焰噴射、燃燒彈與凝固汽油彈將屍潮化為焦土。",
	},
	BLIGHT = {
		zh = "瘟疫", role = "酸液特勤",
		desc = "在隔離實驗室遭酸液浸透，血管流淌著劇毒。投擲酸液瓶、扇形噴酸並融化周圍一切。",
	},
	STALKER = {
		zh = "潛行獵手", role = "變異獵人",
		desc = "專獵掠食者的獵人。用氣味彈標記屍潮、鎖定最強目標為獵物並高速追殺。",
	},
	SERAPH = {
		zh = "熾天使", role = "狙擊醫護",
		desc = "挺過實驗療法生還的遠距醫護。彈跳治療彈、遠程救援鏢與治療子彈讓全隊穩若泰山。",
	},
	RIGGER = {
		zh = "機械師", role = "戰鬥工程師",
		desc = "打造殺戮機器的工匠。自動迫擊砲、迷你機槍陣，以及讓所有砲塔射速翻倍的超頻能力。",
	},
	AEGIS = {
		zh = "神盾", role = "硬光守護者",
		desc = "守護全隊死戰到底。硬光護盾破裂震退敵群、勇氣脈衝強化隊友，關鍵時刻確保無人倒下。",
	},
	TEMPEST = {
		zh = "風暴", role = "雷暴特勤",
		desc = "歷經雷擊脫胎換骨，背負雷暴前行。子彈附帶雷電、連鎖閃電貫穿敵群並召喚雷雨轟頂。",
	},
	DYNAMO = {
		zh = "發電機", role = "瘋狂科學家",
		desc = "讓機械代勞殺戮的狂人。架設特斯拉線圈連鎖電擊、超載狂暴，並降下死光鎖定最大目標。",
	},
	BLASTCAP = {
		zh = "爆破手", role = "戰鬥爆破專家",
		desc = "炸穿一切子彈打不穿的障礙。手持預熱炸藥、沿途連環爆破，一擊夷平屍潮。",
	},
	BEHEMOTH = {
		zh = "巨獸", role = "反應爐坦克",
		desc = "渴望挨打的行走反應爐。承受與造成傷害皆會累積壓力，嘲諷聚怪硬扛後一次引爆震飛全場。",
	},
	SLAMFIRE = {
		zh = "連發狂徒", role = "近戰狂徒",
		desc = "生於貼臉肉搏。鉤索突入敵陣、衝刺踢擊順手裝彈，關鍵時刻掏出雙持截短散彈狂轟；近距離霰彈傷害更高。",
	},
	SIREN = {
		zh = "海妖", role = "音波特勤",
		desc = "在隔離病房尖叫三天後獲得致命音律。以音爆撕裂屍潮、尖嘯驅散並令其如玻璃般粉碎。",
	},
	PARADOX = {
		zh = "悖論", role = "奧術射手",
		desc = "將符文刻入子彈的射手。連結屍潮共享傷害、法術連環引爆，一箭貫穿焚盡整條直線。",
	},
	BEACON = {
		zh = "信標", role = "探照燈士兵",
		desc = "手握亡者畏懼的強光。探照燈減速灼燒、強光致盲定身，並能召喚專屬微型太陽。",
	},
	GRAFT = {
		zh = "嫁接者", role = "近戰猛獸",
		desc = "疫情中斷臂後嫁接了變異體手臂。撕裂敵群、將殭屍拉進霰彈射程並生成孢子地雷。",
	},
	BULWARK = {
		zh = "壁壘", role = "鎮暴盾坦",
		desc = "橫亙於小隊與屍潮之間的銅牆鐵壁。立起防爆盾牆、盾擊開路，關鍵時刻固守防線。",
	},
	FROSTBITE = {
		zh = "霜噬", role = "冰霜特勤",
		desc = "從冰封之城掘出並帶回極寒。徹底凍結屍潮、寒霜封路並召喚暴風雪席捲全場。",
	},
	LODESTONE = {
		zh = "磁石", role = "磁力操控",
		desc = "廢鐵場坍塌後喚醒了鋼鐵磁力。將屍潮拉近或甩飛，並以金屬碎片風暴絞殺敵群。",
	},
	ECLIPSE = {
		zh = "日蝕", role = "重力操控",
		desc = "從黑曜金光坍縮的反應爐中走出。扭曲重力將屍潮抬升、碾壓並徹底吞噬。",
	},
	RONIN = {
		zh = "浪人", role = "劍術大師",
		desc = "高速近戰高手。扇形苦無牽制、隨刀韻狂射，關鍵時刻拔出水晶武士刀斬碎周圍一切。",
	},
	VERDANT = {
		zh = "翠綠", role = "戰地植物學家",
		desc = "讓小隊重煥生機。花苞護盾治療、荊棘叢定身敵群，並種下神木治療且拉起倒地隊友。",
	},
}

-- ── 2. 槍械資料（全 74 把，以 DisplayName 大寫索引）──
local CLASS_ZH = {
	Rifle = "步槍", SMG = "衝鋒槍", Shotgun = "霰彈槍",
	Sniper = "狙擊槍", LMG = "輕機槍", Pistol = "手槍",
}
local MODE_ZH = {
	Auto = "全自動", Semi = "半自動", Burst = "點放", Pump = "泵動", Bolt = "栓動",
}

local WEAPONS: { [string]: { zh: string, cfgKey: string?, powerName: string?, powerDesc: string? } } = {
	["CERBERUS"] = {
		zh = "地獄三頭犬", cfgKey = "Cerberus", powerName = "三頭獵犬",
		powerDesc = "每次命中同時噬咬最近 2 隻殭屍各 32 傷害（落單則咬同一隻）。每第 10 次命中召喚幽靈獵犬貫穿 5 隻殭屍，各造成 504 傷害。",
	},
	["OVERHEART"] = {
		zh = "過熱核心", cfgKey = "Overheart", powerName = "過熱爆發",
		powerDesc = "射速從 300 加速至 1,100 RPM，免換彈。滿熱時觸發過熱：衝擊波震飛附近殭屍，接著 5 秒內子彈造成 2.5 倍傷害並附帶 120 熔岩濺射。",
	},
	["NORTHWIND"] = {
		zh = "北風", cfgKey = "Northwind", powerName = "極度冰凍",
		powerDesc = "命中會使殭屍陷入寒冷；累積 8 次命中或低血量時將其徹底冰凍。冰凍殭屍死亡時會碎裂：對 10 格內造成 150 傷害並附帶寒冷效果。每 8 次命中可對 Boss 造成 1,200 碎裂傷害、對「勢不可擋」精英造成 750 傷害。",
	},
	["SECRET SANTA"] = {
		zh = "神秘聖誕老人", cfgKey = "SecretSanta", powerName = "驚喜禮物",
		powerDesc = "拋射禮物，在 14 格內爆裂造成最高 600 傷害，並隨機附帶一種驚喜：冰霜（冰凍，死亡時碎裂）、火焰（每秒燃燒 5% 生命）、電擊（閃電造成 10% 生命傷害並彈射另 4 隻）或大爆炸（20 格內最高 1,000）。六分之一機率為黃金禮物，再拋出 5 個禮物。百分比生命傷害對 Boss 與精英無效。",
	},
	["GARLAND"] = {
		zh = "聖誕花環", cfgKey = "Garland", powerName = "全部點亮",
		powerDesc = "命中會用聖誕燈串綁住殭屍，並跳接到附近另一隻。每第 8 次命中點亮燈串：被命中的殭屍受到 1,500 傷害，燈串上所有殭屍各受 450 傷害。",
	},
	["HO HO HOWITZER"] = {
		zh = "呵呵榴彈砲", cfgKey = "Howitzer", powerName = "煤炭塊",
		powerDesc = "子彈貫穿一直線上的所有殭屍。被它擊殺的殭屍會爆炸，對 10 格內造成 300 傷害。",
	},
	["SUGARPLUM"] = {
		zh = "糖梅", cfgKey = "Sugarplum", powerName = "糖分衝刺",
		powerDesc = "每次擊殺增加 2 層，每第 8 次命中 Boss 增加 1 層。層數提升射速與跑速，10 層時最高 +50% 與 +20%；滿 10 層時擊殺會爆出糖果，對 8 格內造成 180 傷害。最後一次疊層 6 秒後消退。",
	},
	["SLEIGHRIDE"] = {
		zh = "雪橇飛馳", cfgKey = "Sleighride", powerName = "特別快遞",
		powerDesc = "每發子彈有 30% 機率召喚聖誕老人的雪橇，沿射線投下 6 個禮物：每個對 14 格內造成 600 傷害。",
	},
	["DOMINION"] = {
		zh = "支配者", cfgKey = "Dominion", powerName = "亡者再起",
		powerDesc = "擊殺的殭屍會復活為你作戰 15 秒，威力超過 5 倍。同時最多 4 隻（不含 Boss）。",
	},
	["HELIX"] = {
		zh = "雙螺旋", cfgKey = "Helix", powerName = "雙重螺旋",
		powerDesc = "雙發子彈多穿透 1 隻殭屍。每次命中使其易傷 +5%（最高 50%，持續 4 秒）。每第 6 次命中於周圍旋轉兩圈利刃：每圈 230 傷害，波及 12 格內最多 35 隻。",
	},
	["MAGNETAR"] = {
		zh = "磁星", cfgKey = "Magnetar", powerName = "磁軌釘刺",
		powerDesc = "磁軌釘穿透 2 隻殭屍，各定身 0.5 秒並將其擊退。",
	},
	["ARGENT"] = {
		zh = "銀輝", cfgKey = "Argent", powerName = "銀彈跳射",
		powerDesc = "每彈夾 12 發銀彈，各穿透 2 隻並在首個目標爆裂，彈射至另 2 隻造成 70% 傷害。打空彈夾觸發連環跳彈（間距 30 格內，依命中發數計算至少 6 次），每次 750 傷害（對 Boss 625）。",
	},
	["STINGER"] = {
		zh = "毒刺", cfgKey = "Stinger", powerName = "蟲巢劇毒",
		powerDesc = "命中使殭屍減速 50% 且 3 秒內易傷 +40%。擊殺時在 8 格內爆裂造成最高 90 傷害。",
	},
	["BOTH BARRELS"] = { zh = "雙管齊發", cfgKey = "BothBarrels" },
	["PYREMAW"] = {
		zh = "烈焰巨口", cfgKey = "Pyremaw", powerName = "地獄火子彈",
		powerDesc = "子彈多穿透 1 隻殭屍並點燃目標，每秒造成 530 灼燒傷害，持續 3 秒。",
	},
	["MAGNITUDE"] = {
		zh = "震級", cfgKey = "Magnitude", powerName = "震地衝擊",
		powerDesc = "單發威力最強但拉栓較慢。每槍震退 8 格內殭屍；爆頭觸發 14 格衝擊波，造成最高 2,550 傷害並擊倒 2 秒。",
	},
	["SOLSTICE"] = {
		zh = "至日", cfgKey = "Solstice", powerName = "冰火熱震",
		powerDesc = "子彈交替附加餘燼（120/秒灼燒）與寒霜（減速 40%）。同時燃燒與冰凍的殭屍觸發熱震（每秒最多一次）：840 傷害並波及 6 格內最高 60 傷害。",
	},
	["BANSHEE"] = {
		zh = "女妖", cfgKey = "Banshee", powerName = "女妖尖嘯",
		powerDesc = "每第 8 發發出尖嘯：前方 22 格錐形範圍造成 240 傷害、擊退並暈眩 1 秒。",
	},
	["STARFALL"] = {
		zh = "星墜", cfgKey = "Starfall", powerName = "星墜",
		powerDesc = "每第 8 次命中累積 1 顆星（最多 5 顆）。放開扳機後星辰砸向最強殭屍：每顆 10 格範圍 1,000 傷害，外加期間累計傷害的 55%。",
	},
	["REVENANT"] = {
		zh = "亡靈", cfgKey = "Revenant", powerName = "幽靈回響",
		powerDesc = "每次開火 0.5 秒後，幽靈槍管會從你原本站立處以全額傷害再次齊射並穿透殭屍。",
	},
	["PATIENT ZERO"] = {
		zh = "零號病人", cfgKey = "PatientZero", powerName = "瘟疫爆發",
		powerDesc = "命中感染目標 4 秒（每秒 120 傷害）。感染者死亡時傳染給最近 3 隻，且可再擴散一次。",
	},
	["BLACKSTAR"] = {
		zh = "黑星", cfgKey = "Blackstar", powerName = "奇點黑洞",
		powerDesc = "每第 15 次命中開啟黑洞吸引殭屍 2 秒，隨後爆炸造成最高 200 傷害。",
	},
	["THORNBLOOM"] = {
		zh = "荊棘綻放", cfgKey = "Thornbloom", powerName = "荊棘爆裂",
		powerDesc = "彈丸化作荊棘附著後引爆：每根荊棘對周圍造成 76 傷害，荊棘越多爆炸越強。",
	},
	["RED GIANT"] = {
		zh = "紅巨星", cfgKey = "RedGiant", powerName = "超新星",
		powerDesc = "每發皆為超新星：吸引周圍殭屍後引爆，造成最高 2,000 傷害。",
	},
	["AFTERSHOCK"] = {
		zh = "餘震", cfgKey = "Aftershock", powerName = "地裂震波",
		powerDesc = "獨頭彈向前震裂地面 20 格：沿線造成 480 傷害並擊倒 1.5 秒。",
	},
	["MANTICORE"] = {
		zh = "蠍尾獅", cfgKey = "Manticore", powerName = "毒刺爆破",
		powerDesc = "命中插下毒刺，疊滿 8 根引爆造成 864 傷害並向 16 格內飛濺造成 168 傷害，同時治療你 30 格內隊友 10 點生命。插刺期間死亡會觸發小型爆炸。",
	},
	["CHRONOS"] = {
		zh = "時空之神", cfgKey = "Chronos", powerName = "時間靜止",
		powerDesc = "命中生成 2 秒時停力場（每第 3 槍為 18 格大範圍）：凍結殭屍並使其易傷 +50%（每 3 秒一次）。結束後子彈倒轉，對目標造成 2,300 傷害、路徑上目標 320 傷害。",
	},
	["HEARTSEEKER"] = {
		zh = "尋心者", cfgKey = "Heartseeker", powerName = "尋心追蹤",
		powerDesc = "子彈自動彎曲追蹤準星最近殭屍的頭部。每第 8 次命中引爆其心臟：對目標造成 1,630 傷害，周圍殭屍 310 傷害。",
	},
	["PRISM"] = {
		zh = "稜鏡", cfgKey = "Prism", powerName = "五彩折射",
		powerDesc = "子彈輪流附帶火、電、酸、冰、虛空五種屬性。每第 6 發爆炸造成 870 傷害（12 格內最高 74）並同時分裂出五種元素。",
	},
	["VITRIOL"] = {
		zh = "腐蝕毒液", cfgKey = "Vitriol", powerName = "強酸腐蝕",
		powerDesc = "命中使目標覆蓋酸液 4 秒：易傷 +12%，且每次命中追加每秒融化 1% 最大生命（上限 10%，最低 67/秒，對 Boss 最高 2,345/秒）。",
	},
	["LEECH"] = {
		zh = "吸血蛭", cfgKey = "Leech", powerName = "生命汲取",
		powerDesc = "命中連結目標於 1 秒內額外吸取 400 傷害（死亡則轉移至最近敵人），並依傷害 10% 治療自身（每次命中上限 15）。",
	},
	["VOLTAIC"] = {
		zh = "伏特電弧", cfgKey = "Voltaic", powerName = "連鎖閃電",
		powerDesc = "命中電弧彈射至附近 3 隻殭屍各造成 110% 傷害；若周圍無敵人則再次雷擊原目標。",
	},
	["MAULER"] = {
		zh = "重錘", cfgKey = "Mauler", powerName = "高爆彈頭",
		powerDesc = "子彈命中爆炸：9 格範圍內造成最高 150 傷害。",
	},
	["CRYOSPINE"] = {
		zh = "寒冰脊刺", cfgKey = "Cryospine", powerName = "極冰穿刺",
		powerDesc = "子彈穿透並冰凍減速 55%（持續 4 秒）。每槍以冰刺貫穿首位命中者與旁側目標造成 1,000 傷害；擊殺碎裂寒化周圍敵人。",
	},
	["BILEBURST"] = {
		zh = "酸液爆裂", cfgKey = "Bileburst", powerName = "膽汁酸爆",
		powerDesc = "酸液彈丸：灼燒期間使殭屍易傷 +25%，擊殺後留下酸液池。",
	},
	["GRINDER"] = {
		zh = "電鋸絞肉機", cfgKey = "Grinder", powerName = "圓鋸彈片",
		powerDesc = "圓鋸彈會彈射至下隻殭屍造成超過 2 倍傷害（或回彈原目標造成一半傷害）。開火時槍口電鋸會以每秒 330 傷害切割 6 格內敵人。",
	},
	["SUNDERLANCE"] = {
		zh = "裂界長槍", cfgKey = "Sunderlance", powerName = "裂界光束",
		powerDesc = "每發皆為貫穿直線所有殭屍的光束，造成 2,600 傷害並留下灼燒 3 秒的裂隙。",
	},
	["SATURN"] = {
		zh = "土星環", cfgKey = "Saturn", powerName = "行星軌道環",
		powerDesc = "命中的彈丸會環繞你旋轉 4 秒，切割 39 格內所有殭屍：滿環 24 顆時每秒造成 763 傷害。",
	},
	["PANACEA"] = {
		zh = "萬靈藥", cfgKey = "Panacea", powerName = "治癒脈衝彈",
		powerDesc = "免換彈：6 發充能，每 1.5 秒回復 1 發。落點或經過隊友時綻放治療脈衝，8 格內友軍每秒回復 8 血（持續 5 秒，無法治療自己）。",
	},
	["FINALE"] = {
		zh = "終章", cfgKey = "Finale", powerName = "盛大終章",
		powerDesc = "免換彈榴彈發射器：4 發充能，每 2 秒回復 1 發。每發於落點 28 格內爆裂造成最高 1,800 傷害，並彈出 5 顆子母彈，稍後各於 12 格內造成最高 600 傷害。",
	},
	-- 常見實槍（補齊查詢與數值顯示）
	["THOMPSON"] = { zh = "湯姆遜衝鋒槍", cfgKey = "Thompson" },
	["MCX SD"] = { zh = "MCX 消音步槍", cfgKey = "MCX" },
	["FIVE-SEVEN"] = { zh = "FN 57 手槍", cfgKey = "FiveSeven" },
	["M14 EBR"] = { zh = "M14 EBR 精準步槍", cfgKey = "M14EBR" },
	["PP-19 BIZON"] = { zh = "PP-19 野牛衝鋒槍", cfgKey = "Bizon" },
	["MODEL 29"] = { zh = "Model 29 左輪", cfgKey = "Model29" },
	["M870"] = { zh = "M870 泵動霰彈槍", cfgKey = "M870" },
	["FAMAS F1"] = { zh = "FAMAS F1 步槍", cfgKey = "FAMAS" },
	["SKORPION"] = { zh = "蠍式衝鋒槍", cfgKey = "Skorpion" },
	["M16A2"] = { zh = "M16A2 步槍", cfgKey = "M16" },
	["L96 SD"] = { zh = "L96 消音狙擊槍", cfgKey = "L96" },
	["ACR"] = { zh = "ACR 突擊步槍", cfgKey = "ACR" },
	["M4A1"] = { zh = "M4A1 卡賓槍", cfgKey = "M4A1" },
	["TAVOR X95"] = { zh = "Tavor X95 步槍", cfgKey = "X95" },
	["P90"] = { zh = "P90 衝鋒槍", cfgKey = "P90" },
	["MP5"] = { zh = "MP5 衝鋒槍", cfgKey = "MP5" },
	["STRIKER-12"] = { zh = "打擊者-12 霰彈槍", cfgKey = "Striker12" },
	["KSG"] = { zh = "KSG 霰彈槍", cfgKey = "KSG" },
	["FN FAL"] = { zh = "FN FAL 戰鬥步槍", cfgKey = "FAL" },
	["SR-25"] = { zh = "SR-25 精準步槍", cfgKey = "SR25" },
	["UMP45"] = { zh = "UMP45 衝鋒槍", cfgKey = "UMP45" },
	["M82A1"] = { zh = "M82A1 反器材狙擊槍", cfgKey = "M82" },
	["HI-POWER"] = { zh = "勃朗寧大威力手槍", cfgKey = "HiPower" },
	["AK-74N"] = { zh = "AK-74N 突擊步槍", cfgKey = "AK74N" },
	["SCAR-H"] = { zh = "SCAR-H 戰鬥步槍", cfgKey = "SCARH" },
	["VECTOR"] = { zh = "維克托衝鋒槍", cfgKey = "Vector" },
	["SAWED-OFF"] = { zh = "截短散彈槍", cfgKey = "SawedOff" },
	["AUG A3"] = { zh = "AUG A3 步槍", cfgKey = "AUG" },
	["RPK"] = { zh = "RPK 輕機槍", cfgKey = "RPK" },
	["MATEBA 6"] = { zh = "馬特巴 6 左輪", cfgKey = "Mateba" },
	["G18"] = { zh = "G18 全自動手槍", cfgKey = "G18" },
	["AKIMBO M1911"] = { zh = "雙持 M1911", cfgKey = "M1911" },
	["SPAS-12"] = { zh = "SPAS-12 霰彈槍", cfgKey = "SPAS12" },
	["M60"] = { zh = "M60 通用機槍", cfgKey = "M60" },
	["AS VAL"] = { zh = "AS VAL 消音步槍", cfgKey = "ASVAL" },
	["SAIGA-12"] = { zh = "賽加-12 霰彈槍", cfgKey = "Saiga12" },
	["MP7A1"] = { zh = "MP7A1 衝鋒槍", cfgKey = "MP7" },
	["BENELLI M4"] = { zh = "伯奈利 M4 霰彈槍", cfgKey = "BenelliM4" },
	["MOSIN-NAGANT"] = { zh = "莫辛納甘狙擊槍", cfgKey = "Mosin" },
	["MAC-10"] = { zh = "MAC-10 衝鋒槍", cfgKey = "MAC10" },
	["NEGEV"] = { zh = "內蓋夫輕機槍", cfgKey = "Negev" },
	["SIG MPX"] = { zh = "SIG MPX 衝鋒槍", cfgKey = "MPX" },
	["DESERT EAGLE"] = { zh = "沙漠之鷹", cfgKey = "Deagle" },
	["PKM"] = { zh = "PKM 通用機槍", cfgKey = "PKM" },
	["M1 GARAND"] = { zh = "M1 加蘭德步槍", cfgKey = "Garand" },
	["MG3"] = { zh = "MG3 通用機槍", cfgKey = "MG3" },
	["M249"] = { zh = "M249 班用機槍", cfgKey = "M249" },
	["UZI"] = { zh = "烏茲衝鋒槍", cfgKey = "Uzi" },
	["AA-12"] = { zh = "AA-12 全自動霰彈槍", cfgKey = "AA12" },
	["G36C"] = { zh = "G36C 突擊步槍", cfgKey = "G36C" },
	["M200 INTERVENTION"] = { zh = "M200 干預狙擊槍", cfgKey = "M200" },
	["SVD"] = { zh = "SVD 德拉古諾夫狙擊槍", cfgKey = "SVD" },
}

-- ── 3. 植入物特效（全 19 種）與植入物箱（3 種）──
-- pat：卡片主詞條格式（取自遊戲 Implants.Specials[].Short），fx：代入該件實際數值的效果句
local IMPLANTS: { [string]: { zh: string, tier: string, desc: string, pat: string, fx: string, range: string } } = {
	["TUNGSTEN CORE"] = { zh = "鎢芯穿甲", tier = "史詩", desc = "每發子彈有 15%~25% 機率多穿透 1 隻殭屍。",
		pat = "^(%d+)%% PIERCE$", fx = "每發子彈有 %s%% 機率多貫穿一隻殭屍。", range = "15%~25%" },
	["LEECH NODE"] = { zh = "吸血節點", tier = "史詩", desc = "擊殺有 10%~15% 機率回復 5 點生命。",
		pat = "^(%d+)%% HEAL$", fx = "擊殺有 %s%% 機率回復 5 生命。", range = "10%~15%" },
	["SCAVENGER_IMP"] = { zh = "彈藥回收", tier = "史詩", desc = "擊殺有 6%~9% 機率回復 1/4 彈匣子彈。",
		pat = "^(%d+)%% AMMO BACK$", fx = "擊殺有 %s%% 機率補回四分之一個彈匣。", range = "6%~9%" },
	["EXECUTIONER"] = { zh = "劊子手", tier = "史詩", desc = "對低於 1/3 血量的殭屍傷害 +12%~18%。",
		pat = "^%+(%d+)%% EXECUTE$", fx = "對生命低於三分之一的殭屍傷害 +%s%%。", range = "12%~18%" },
	["RED MIST"] = { zh = "血霧狂怒", tier = "史詩", desc = "自身低於半血時傷害 +18%~24%。",
		pat = "^%+(%d+)%% LOW HEALTH$", fx = "自身生命低於一半時傷害 +%s%%。", range = "18%~24%" },
	["FAILSAFE"] = { zh = "保命保險", tier = "史詩", desc = "跌破半血時於 3 秒內回復 40% 生命（每 45~60 秒觸發一次）。",
		pat = "^HEAL EVERY (%d+)S$", fx = "生命跌破一半時，3 秒內回復 40%% 生命（每 %s 秒一次）。", range = "45~60 秒，越低越好" },
	["GIANT KILLER"] = { zh = "巨人殺手", tier = "傳奇", desc = "對大型殭屍與 Boss 傷害 +12%~16%。",
		pat = "^%+(%d+)%% VS BIG$", fx = "對大型殭屍與 Boss 傷害 +%s%%。", range = "12%~16%" },
	["VOLATILE GLAND"] = { zh = "爆裂腺體", tier = "傳奇", desc = "擊殺有 9%~12% 機率爆炸，傷害周圍殭屍。",
		pat = "^(%d+)%% BLOW UP$", fx = "擊殺有 %s%% 機率爆炸，傷害周圍殭屍。", range = "9%~12%" },
	["PERMAFROST"] = { zh = "永凍寒霜", tier = "傳奇", desc = "命中時有 5%~8% 機率冰凍殭屍 2 秒（大型與 Boss 僅減速）。",
		pat = "^(%d+)%% FREEZE$", fx = "命中有 %s%% 機率冰凍殭屍 2 秒（大型與 Boss 只會減速）。", range = "5%~8%" },
	["ARC NODE"] = { zh = "電弧節點", tier = "傳奇", desc = "擊殺彈道會電弧彈射至最多 3 隻鄰近殭屍，造成 25%~35% 傷害。",
		pat = "^(%d+)%% ARC$", fx = "擊殺的子彈會電弧彈射至最多 3 隻殭屍，造成其傷害的 %s%%。", range = "25%~35%" },
	["HUNTER'S MARK"] = { zh = "獵人印記", tier = "傳奇", desc = "爆頭會標記殭屍 5 秒，全隊對其傷害 +10%~15%。",
		pat = "^%+(%d+)%% MARK$", fx = "爆頭會標記殭屍 5 秒，全隊對其傷害 +%s%%。", range = "10%~15%" },
	["TEMPO"] = { zh = "節奏加速", tier = "傳奇", desc = "擊殺有 8%~12% 機率縮短 Q 技能冷卻 3 秒（每次冷卻最多縮短 25%，不可疊加）。",
		pat = "^(%d+)%% Q %-3S$", fx = "擊殺有 %s%% 機率讓 Q 冷卻減少 3 秒（每次冷卻最多縮短 25%%，不可疊加）。", range = "8%~12%" },
	["DEAD MAN'S SWITCH"] = { zh = "亡者開關", tier = "傳奇", desc = "倒地時自爆並以衝擊波救起 35~50 格內所有倒地隊友（不含自己，每 6 分鐘一次）。",
		pat = "^(%d+) STUDS$", fx = "倒地時自爆，衝擊波救起 %s 格內其他所有倒地隊友（不含自己，每 6 分鐘一次）。", range = "35~50 格" },
	["REAPER"] = { zh = "死神收割", tier = "神話", desc = "子彈直接處決低於 10%~15% 血量的殭屍（不含 Boss，不可疊加）。",
		pat = "^REAP UNDER (%d+)%%$", fx = "子彈直接處決生命低於 %s%% 的殭屍（Boss 除外，不可疊加）。", range = "10%~15%" },
	["VOID HEART"] = { zh = "虛空之心", tier = "神話", desc = "每 10~14 次擊殺開啟黑洞，吸聚並碾壓周圍殭屍（最快每 5 秒一次）。",
		pat = "^HOLE EVERY (%d+) KILLS$", fx = "每 %s 次擊殺開啟黑洞，吸入並碾壓周圍殭屍（最快每 5 秒一次）。", range = "10~14 次，越低越好" },
	["PHOENIX"] = { zh = "不死鳳凰", tier = "神話", desc = "致命傷害時於巨大烈焰爆發中復活並回復 40%~60% 生命，之後 10 秒傷害與射速 +50%（每 6 分鐘一次）。",
		pat = "^(%d+)%% REBORN$", fx = "受到致命一擊時，於巨大烈焰爆發中以 %s%% 生命復活，之後 10 秒傷害與射速 +50%%（每 6 分鐘一次）。", range = "40%~60%" },
	["AFTERIMAGE"] = { zh = "幽靈殘影", tier = "神話", desc = "25%~35% 命中會觸發殘影補槍：幽靈子彈以同等傷害命中最近的另一隻殭屍。",
		pat = "^(%d+)%% GHOST HIT$", fx = "%s%% 的命中會再打一次：幽靈子彈以同等傷害命中最近的另一隻殭屍。", range = "25%~35%" },
	["FRENZY"] = { zh = "狂熱", tier = "神話", desc = "每 30 次擊殺進入狂熱：6 秒內傷害與射速 +20%~30%。",
		pat = "^%+(%d+)%% FRENZY$", fx = "每 30 次擊殺進入狂熱：6 秒內傷害與射速 +%s%%。", range = "20%~30%" },
	["FRACTURE"] = { zh = "碎裂", tier = "神話", desc = "每第 5 次命中使殭屍碎裂，造成 200%~250% 傷害（不可疊加）。",
		pat = "^(%d+)%% CRACK$", fx = "每第 5 次命中使殭屍碎裂，造成 %s%% 傷害（不可疊加）。", range = "200%~250%" },
}

local IMPLANT_CASES: { [string]: { zh: string, tier: string, desc: string } } = {
	["IMPLANT CASE"] = {
		zh = "植入物箱", tier = "史詩 / 傳奇",
		desc = "陣亡小隊遺留的戰地手術箱。必得史詩植入物，8% 機率開出傳奇。\n取得：夢魘撤離／突襲 10%、夢魘征服未解放地圖勝利 35%，或商店 15,000 購買。",
	},
	["ELITE IMPLANT CASE"] = {
		zh = "菁英植入物箱", tier = "傳奇 / 神話",
		desc = "密封黑站箱。必得傳奇植入物，5% 機率神話（50 箱保底）。\n取得：滅絕撤離／突襲 10%、征服未解放地圖勝利（滅絕 45%、夢魘 10%），或商店 30,000 購買。",
	},
	["MYTHIC IMPLANT CASE"] = {
		zh = "神話植入物箱", tier = "神話",
		desc = "從未離開實驗室的原型箱。每次開啟必得神話植入物。\n取得：滅絕征服未解放地圖勝利 2%，或商店以 Robux 購買。",
	},
}

local CASE_TIER: { [string]: number } = { ["IMPLANT CASE"] = 3, ["ELITE IMPLANT CASE"] = 4, ["MYTHIC IMPLANT CASE"] = 5 }

-- 植入物動態詞條句型（從卡片內的文字自動翻譯附加顯示）
local STAT_PATTERNS: { { pat: string, rep: string } } = {
	{ pat = "^%+(%d+)%% GUN DAMAGE$", rep = "+%1%% 槍械傷害" },
	{ pat = "^%+(%d+)%% DAMAGE$", rep = "+%1%% 傷害" },
	{ pat = "^%+(%d+)%% FIRE RATE$", rep = "+%1%% 射速" },
	{ pat = "^%+(%d+) MAX HEALTH$", rep = "+%1 最大生命" },
	{ pat = "^%+(%d+) HEALTH$", rep = "+%1 生命" },
	{ pat = "^(%d+)%% FASTER RELOADS$", rep = "換彈速度 +%1%%" },
	{ pat = "^(%d+)%% RELOAD$", rep = "換彈 +%1%%" },
	{ pat = "^%+(%d+)%% HEADSHOT DAMAGE$", rep = "+%1%% 爆頭傷害" },
	{ pat = "^%+(%d+)%% HEADSHOT$", rep = "+%1%% 爆頭" },
	{ pat = "^%-(%d+)%% DAMAGE TAKEN$", rep = "受傷減免 %1%%" },
	{ pat = "^(%d+)%% ARMOR$", rep = "護甲 %1%%" },
	{ pat = "^%+(%d+)%% MAG SIZE$", rep = "+%1%% 彈匣容量" },
	{ pat = "^%+(%d+)%% MAG$", rep = "+%1%% 彈匣" },
	{ pat = "^Q BACK (%d+)%% SOONER$", rep = "Q 技能冷卻 -%1%%" },
	{ pat = "^Q (%d+)%% SOONER$", rep = "Q 冷卻 -%1%%" },
	{ pat = "^E CHARGES (%d+)%% FASTER$", rep = "E 大招充能 +%1%%" },
	{ pat = "^E (%d+)%% FASTER$", rep = "E 充能 +%1%%" },
	{ pat = "^GADGETS (%d+)%% FASTER$", rep = "裝備冷卻 -%1%%" },
	{ pat = "^%+(%d+)%% MOVE SPEED$", rep = "+%1%% 移動速度" },
	{ pat = "^%+(%d+)%% SPEED$", rep = "+%1%% 移速" },
	{ pat = "^(%d+)%% HEAL$", rep = "特效：%1%% 吸血" },
	{ pat = "^(%d+) STUDS$", rep = "特效：%1 格自爆救援" },
	{ pat = "^(%d+)%% PIERCE$", rep = "特效：%1%% 額外穿透" },
	{ pat = "^(%d+)%% BLOW UP$", rep = "特效：%1%% 屍爆" },
	{ pat = "^(%d+)%% GHOST HIT$", rep = "特效：%1%% 殘影補槍" },
	{ pat = "^(%d+)%% FREEZE$", rep = "特效：%1%% 冰凍" },
	{ pat = "^%+(%d+)%% MARK$", rep = "特效：+%1%% 標記易傷" },
	{ pat = "^HEAL EVERY (%d+)S$", rep = "特效：每 %1 秒保命回血" },
	{ pat = "^%+(%d+)%% EXECUTE$", rep = "特效：+%1%% 斬殺增傷" },
	{ pat = "^HOLE EVERY (%d+) KILLS$", rep = "特效：每 %1 殺黑洞" },
	{ pat = "^%+(%d+)%% FRENZY$", rep = "特效：+%1%% 狂熱" },
	{ pat = "^(%d+)%% CRACK$", rep = "特效：%1%% 碎裂" },
	{ pat = "^REAP UNDER (%d+)%%$", rep = "特效：處決 %1%% 以下" },
	{ pat = "^(%d+)%% AMMO BACK$", rep = "特效：%1%% 擊殺回彈" },
	{ pat = "^(%d+)%% ARC$", rep = "特效：%1%% 電弧彈射" },
	{ pat = "^%+(%d+)%% LOW HEALTH$", rep = "特效：+%1%% 低血增傷" },
	{ pat = "^(%d+)%% REBORN$", rep = "特效：%1%% 血量復活" },
	{ pat = "^%+(%d+)%% VS BIG$", rep = "特效：+%1%% 對大怪/Boss" },
	{ pat = "^(%d+)%% Q %-3S$", rep = "特效：%1%% 減 Q 冷卻 3 秒" },
}

-- 副詞條：遊戲 Implants.Stats 的鍵 → 中文句（%s 代入數值）
local SUBSTAT_ZH: { [string]: string } = {
	Ability = "Q 技能冷卻快 %s%%",
	Armor = "受到傷害 -%s%%",
	Damage = "槍械傷害 +%s%%",
	FireRate = "射速 +%s%%",
	Gadget = "道具充能快 %s%%",
	Head = "爆頭傷害 +%s%%",
	Health = "最大生命 +%s",
	Mag = "彈匣容量 +%s%%",
	Reload = "換彈速度快 %s%%",
	Speed = "移動速度 +%s%%",
	Ultimate = "E 終極技充能快 %s%%",
}
local TIER_ZH = { "普通", "稀有", "史詩", "傳奇", "神話" }

local ImplantsCfg = nil
pcall(function() ImplantsCfg = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Implants")) end)

-- 把遊戲的 "+%d%% MAG" 格式轉成 Lua 樣式 "^%+(%d+)%% MAG$"
local function shortToPattern(short: string): string
	local escaped = short:gsub("%%d", "\1"):gsub("%%%%", "%%"):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
	return "^" .. escaped:gsub("\1", "(%%d+)") .. "$"
end

local SUBSTAT_PATTERNS: { { key: string, pat: string } } = {}
if type(ImplantsCfg) == "table" and type(ImplantsCfg.Stats) == "table" then
	for key, s in pairs(ImplantsCfg.Stats) do
		if type(s) == "table" and type(s.Short) == "string" and SUBSTAT_ZH[key] then
			SUBSTAT_PATTERNS[#SUBSTAT_PATTERNS + 1] = { key = key, pat = shortToPattern(s.Short) }
		end
	end
end

-- 階級顏色直接讀遊戲的 Implants.Colors（= Ui.StarColors），讀不到才用備用值
local TIER_COLORS: { Color3 } = {
	Color3.fromRGB(196, 200, 206), Color3.fromRGB(70, 150, 255), Color3.fromRGB(176, 96, 255),
	Color3.fromRGB(255, 140, 26), Color3.fromRGB(255, 54, 112),
}
for i = 1, #TIER_ZH do
	local c = type(ImplantsCfg) == "table" and type(ImplantsCfg.Colors) == "table" and ImplantsCfg.Colors[i]
	if typeof(c) == "Color3" then TIER_COLORS[i] = c end
end

-- 內文上色標記：文字會先跳脫 < >，所以用控制字元包住，fmtLine 最後才換成 RichText
local function paint(hex: string, text: string): string
	return "\2" .. hex .. "\3" .. text .. "\4"
end
local function tierPaint(tier: number, text: string): string
	local c = TIER_COLORS[tier]
	return c and paint("#" .. c:ToHex(), text) or text
end
local DIM_HEX = "#A8A08E"

-- 特效定義：遊戲顯示名稱 → { key, Tier, Range, Least }
local SPECIAL_BY_NAME: { [string]: any } = {}
if type(ImplantsCfg) == "table" and type(ImplantsCfg.Specials) == "table" then
	for key, d in pairs(ImplantsCfg.Specials) do
		if type(d) == "table" and type(d.Name) == "string" and type(d.Range) == "table" then
			SPECIAL_BY_NAME[d.Name] = { key = key, tier = tonumber(d.Tier) or 1, lo = d.Range[1], hi = d.Range[2], least = d.Least == true }
		end
	end
end

local function substatRanges(key: string): any
	local s = type(ImplantsCfg) == "table" and type(ImplantsCfg.Stats) == "table" and ImplantsCfg.Stats[key]
	return type(s) == "table" and type(s.Range) == "table" and s.Range or nil
end

local function parseSubstat(seg: string): (string?, number?)
	for _, sp in ipairs(SUBSTAT_PATTERNS) do
		local v = tonumber(seg:match(sp.pat))
		if v then return sp.key, v end
	end
	return nil, nil
end

-- 相鄰兩級的區間共用邊界值，光看數字分不出階級：從自己的植入物資料（Implants 屬性）找同一件，取真正的階級
local ownedRaw: string? = nil
local ownedItems: { any } = {}
local function ownedLineTiers(specialKey: string, subs: { any }): { [string]: number }
	local raw = LP:GetAttribute("Implants")
	if raw ~= ownedRaw then
		ownedRaw = raw
		ownedItems = {}
		local ok, d = pcall(function() return game:GetService("HttpService"):JSONDecode(raw or "") end)
		if ok and type(d) == "table" and type(d.Items) == "table" then ownedItems = d.Items end
	end
	for _, it in ipairs(ownedItems) do
		if type(it) == "table" and it.Special == specialKey and type(it.Lines) == "table" and #it.Lines == #subs then
			local tiers: { [string]: number } = {}
			local same = true
			for _, sub in ipairs(subs) do
				local hit = nil
				for _, line in ipairs(it.Lines) do
					if type(line) == "table" and line[1] == sub.key and line[2] == sub.v then hit = tonumber(line[3]) end
				end
				if not hit then same = false; break end
				tiers[sub.key] = hit
			end
			if same then return tiers end
		end
	end
	return {}
end

-- 單條副詞條：本級上色 + 離全階最高差多少；第二行列出這件植入物可能骰到的各階區間（itemTier 不明時列史詩以上）
local function substatLine(key: string, v: number, knownTier: number?, itemTier: number?): string
	local text = string.format(SUBSTAT_ZH[key], tostring(v))
	local ranges = substatRanges(key)
	if not ranges then return "• " .. text end
	local hits = {}
	for t = 1, #TIER_ZH do
		local r = ranges[t]
		if type(r) == "table" and v >= r[1] and v <= r[2] then hits[#hits + 1] = t end
	end
	local tier = knownTier or hits[1]
	local name = knownTier and TIER_ZH[knownTier] or nil
	if not name then
		local names = {}
		for _, t in ipairs(hits) do names[#names + 1] = TIER_ZH[t] end
		name = #names > 0 and table.concat(names, "／") or nil
	end
	local unit = SUBSTAT_ZH[key]:find("%%%%") and "%" or ""
	local odds = type(ImplantsCfg.LineOdds) == "table" and itemTier and ImplantsCfg.LineOdds[itemTier] or nil
	local parts, top = {}, nil
	for t = 1, #TIER_ZH do
		local r = ranges[t]
		local possible = if odds then (tonumber(odds[t]) or 0) > 0 else t >= 3
		if type(r) == "table" and possible then
			parts[#parts + 1] = tierPaint(t, string.format("%s %d~%d%s", TIER_ZH[t], r[1], r[2], unit))
			top = r[2]
		end
	end
	local head = tier and tierPaint(tier, text .. (name and "（" .. name .. "）" or "")) or text
	if top then
		head ..= v >= top and paint(DIM_HEX, "  已是最高") or paint(DIM_HEX, string.format("  最高 %d%s", top, unit))
	end
	return "• " .. head .. (#parts > 0 and "\n　 " .. table.concat(parts, paint(DIM_HEX, " · ")) or "")
end

-- ── 3b. 技能 / 道具 / 被動翻譯（以遊戲內部鍵索引，name 為遊戲顯示名稱）──
-- slot：G = 道具、Q = 技能、E = 終極技、P = 被動
local SKILLS: { [string]: { name: string, zh: string, slot: string, desc: string } } = {
	-- [Q] 技能
	Adrenaline = { name = "ADRENALINE", zh = "腎上腺素", slot = "Q", desc = "回復 25 生命。8 秒內移動與射擊加快，換彈速度提升為兩倍。" },
	BeltFed = { name = "BELT FED", zh = "彈鏈供彈", slot = "Q", desc = "10 秒內免換彈，射速提升 20%。" },
	CombatStims = { name = "COMBAT STIMS", zh = "戰鬥興奮劑", slot = "Q", desc = "附近隊友 8 秒內持續回血，移速提升 20%。" },
	SonarPulse = { name = "SONAR PULSE", zh = "聲納脈衝", slot = "Q", desc = "110 格內的殭屍 10 秒內可穿牆顯示，且承受傷害提升 30%。" },
	Shockwave = { name = "SHOCKWAVE", zh = "震波", slot = "Q", desc = "近距離爆震，將正前方所有殭屍震退並暈眩。" },
	Vanish = { name = "VANISH", zh = "消失", slot = "Q", desc = "殭屍 6 秒內失去你的蹤跡，移速提升 25%。" },
	ShrugOff = { name = "SHRUG OFF", zh = "硬扛", slot = "Q", desc = "震退並暈眩 14 格內的殭屍，回復 30 生命。6 秒內承受傷害減半，且不會被推動、減速或冰凍。" },
	Salvage = { name = "SALVAGE", zh = "戰場回收", slot = "Q", desc = "10 秒內，40 格內被擊殺的殭屍會掉落回收物：拾取者補滿彈匣並回復 15 生命。" },
	SmokeLine = { name = "SMOKE LINE", zh = "煙幕線", slot = "Q", desc = "扇形擲出四顆煙霧彈。煙霧中的殭屍失去你的蹤跡並減速 10 秒。" },
	FuseLine = { name = "FUSE LINE", zh = "引信連爆", slot = "Q", desc = "在前方 30 格內佈下五枚炸藥，1 秒後連鎖引爆：每枚對 11 格範圍造成 220 傷害。" },
	TearGas = { name = "TEAR GAS", zh = "催淚瓦斯", slot = "Q", desc = "釋放毒氣雲 10 秒，使殭屍緩慢爬行並持續受傷。" },
	Ricochet = { name = "RICOCHET", zh = "跳彈", slot = "Q", desc = "10 秒內每次擊殺，子彈會彈向 22 格內的下一隻殭屍，最多 3 次。" },
	Rally = { name = "RALLY", zh = "集結", slot = "Q", desc = "附近所有人回復 30 生命，10 秒內傷害提升 25%、移速提升 15%。" },
	Rend = { name = "REND", zh = "撕裂", slot = "Q", desc = "向前方 22 格巨力橫掃：140 傷害、推開並短暫暈眩。" },
	RescueDart = { name = "RESCUE DART", zh = "救援鏢", slot = "Q", desc = "向準星中的隊友射出飛鏢（最遠 180 格）：救起倒地者，否則回復 50 生命並提升 20% 移速 4 秒。準星中無人時自己回復 30。" },
	Prey = { name = "PREY", zh = "獵物", slot = "Q", desc = "標記準星附近最強的 5 隻殭屍（優先 Boss、頂級、精英）。10 秒內牠們承受你的傷害加倍，並可穿牆顯示。" },
	FlareBurst = { name = "FLARE BURST", zh = "強光爆發", slot = "Q", desc = "前方 50 格內的殭屍受到 60 傷害並暈眩 2 秒。" },
	Overclock = { name = "OVERCLOCK", zh = "超頻", slot = "Q", desc = "8 秒內，50 格內的砲塔射速加倍（迫擊砲塔加快 50%），並返還一次道具次數。" },
	ShieldBash = { name = "SHIELD BASH", zh = "盾擊", slot = "Q", desc = "舉盾衝鋒 30 格：90 傷害，撞開並暈眩 2 秒。" },
	Overcharge = { name = "OVERCHARGE", zh = "過載", slot = "Q", desc = "12 秒內子彈傷害提升 25%，並以電弧連鎖最多 5 隻鄰近殭屍，造成命中傷害的 60%。可與雷擊效果疊加。" },
	Flashover = { name = "FLASHOVER", zh = "閃燃", slot = "Q", desc = "向前方 90 格噴出火幕：300 傷害（對 Boss 1,200）並擊退，之後燃燒 8 秒、每秒 200。" },
	FlashFreeze = { name = "FLASH FREEZE", zh = "急凍", slot = "Q", desc = "前方 80 格寒霜之牆：170 傷害、冰凍 3.5 秒，之後持續減速。" },
	Spit = { name = "SPIT", zh = "酸液噴吐", slot = "Q", desc = "扇形吐出五團酸液：每團 200 傷害，並留下會傷害殭屍的酸池。" },
	Wail = { name = "WAIL", zh = "哀嚎", slot = "Q", desc = "40 格內的殭屍受到 110 傷害，逃竄 4 秒並被標記 10 秒：可穿牆顯示、承受傷害提升 40%。" },
	Dominate = { name = "DOMINATE", zh = "支配", slot = "Q", desc = "準星處（最遠 80 格）13 格圓內最多 6 隻殭屍為你作戰 15 秒，傷害 6 倍，之後死亡。對 Boss 無效。" },
	Repulse = { name = "REPULSE", zh = "斥力", slot = "Q", desc = "震退並暈眩 60 格內的殭屍：750 傷害（對 Boss 3,750）。" },
	Lift = { name = "LIFT", zh = "浮空", slot = "Q", desc = "將前方最多 26 隻殭屍抬升 3.5 秒（期間承受傷害提升 45%），之後重摔造成 200 傷害並暈眩。" },
	Lifebloom = { name = "LIFEBLOOM", zh = "生命綻放", slot = "Q", desc = "對準星中的隊友或自己施放花苞。其 28 格內所有人獲得 50 點樹皮護盾（滅絕難度 110），8 秒內回復 60 生命。期間若有人將倒地，花苞爆開讓他以 40 生命撐住。" },
	Valor = { name = "VALOR", zh = "英勇", slot = "Q", desc = "60 格內的隊友與士兵回復 30 生命，並解除擊倒與寒霜。8 秒內傷害提升 25%、射速提升 20%，免疫擊倒、減速與冰凍。其他隊友的 Q 提早 5 秒冷卻完畢。" },
	Spellshot = { name = "SPELLSHOT", zh = "法術射擊", slot = "Q", desc = "下一發子彈造成 3 倍傷害、必定算爆頭，並在 40 格內爆出同等傷害（邊緣 75%）。開火前移速略降。" },
	BladeRhythm = { name = "BLADE RHYTHM", zh = "刀韻", slot = "Q", desc = "8 秒內射速提升 50%、換彈速度加倍、移速提升 20%、傷害提升 20%。" },
	Surge = { name = "SURGE", zh = "電湧", slot = "Q", desc = "每座電弧線圈對 16 格內殭屍造成 250 傷害並暈眩 1.5 秒。8 秒內線圈射速加倍、你的射速提升 20%。返還一座線圈。" },
	Provoke = { name = "PROVOKE", zh = "挑釁", slot = "Q", desc = "90 格內的殭屍 6 秒內只鎖定你，並以脈衝顯示範圍。承受傷害降低 90%、不會被擊倒，射擊累積壓力的速度加倍。" },
	MuleKick = { name = "MULE KICK", zh = "騾踢", slot = "Q", desc = "3 次充能。朝移動方向快速衝刺：路徑上的殭屍受到 200 傷害並被擊倒 1 秒；你獲得 25 點護盾 4 秒、霰彈槍自動裝填，3 秒內下一發霰彈傷害加倍。" },

	-- [E] 終極技
	GrenadeBarrage = { name = "GRENADE BARRAGE", zh = "榴彈齊射", slot = "E", desc = "向前方地面扇形發射六顆破片手榴彈。" },
	Juggernaut = { name = "JUGGERNAUT", zh = "重裝戰神", slot = "E", desc = "15 秒內承受傷害降低 70%、傷害提升 25%，但移動變慢。" },
	Lazarus = { name = "LAZARUS", zh = "拉撒路", slot = "E", desc = "復活附近所有倒地隊友並將小隊回滿血，3 秒內無敵。" },
	OverwatchDrone = { name = "OVERWATCH DRONE", zh = "監視無人機", slot = "E", desc = "武裝無人機在你上空盤旋 25 秒，射擊小隊附近的殭屍。" },
	DragonsBreath = { name = "DRAGON'S BREATH", zh = "龍息", slot = "E", desc = "15 秒內命中會點燃殭屍，射速略為提升。" },
	Decoy = { name = "DECOY", zh = "誘餌", slot = "E", desc = "在準星處投射全息影像，吸引 80 格內所有殭屍 10 秒，之後爆炸。" },
	Unbreakable = { name = "UNBREAKABLE", zh = "不屈", slot = "E", desc = "10 秒內生命不會低於 1、擊殺回復 12 生命、承受傷害降低 25%，且殭屍改為鎖定你而非隊友。" },
	JunkWall = { name = "JUNK WALL", zh = "廢鐵牆", slot = "E", desc = "築起 14 格寬的廢鐵牆。殭屍必須拆掉它才能通過，牆上尖刺會傷害牠們。" },
	DropZone = { name = "DROP ZONE", zh = "空降區", slot = "E", desc = "兩名傘兵降落在準星處（最遠 120 格），與那裡的殭屍（含 Boss）作戰 30 秒。" },
	CaveIn = { name = "CAVE-IN", zh = "崩塌", slot = "E", desc = "以自身為中心的巨型爆炸：30 格內殭屍受到最多 420 傷害、被震飛並暈眩 3 秒。" },
	FlashBarrage = { name = "FLASH BARRAGE", zh = "閃光彈齊射", slot = "E", desc = "大範圍扇形擲出五顆閃光彈，被波及的殭屍暈眩 6 秒。" },
	Deadeye = { name = "DEADEYE", zh = "神射手", slot = "E", desc = "標記視野內最多 8 隻殭屍，然後逐一爆頭，各造成 600 傷害。" },
	Airstrike = { name = "AIRSTRIKE", zh = "空襲", slot = "E", desc = "標記準星位置，3 秒後戰機進行地毯式轟炸。" },
	Reel = { name = "REEL", zh = "收網", slot = "E", desc = "從 40 格寬扇形（以及近身周圍）拉回最多 30 隻殭屍：150 傷害、暈眩 2.5 秒，之後 4 秒承受傷害提升 50%。Boss 只受到傷害。" },
	Transfusion = { name = "TRANSFUSION", zh = "輸血", slot = "E", desc = "12 秒內子彈傷害提升 10%，且造成傷害的 30% 會治療 60 格內所有隊友與盟友。" },
	TheHunt = { name = "THE HUNT", zh = "獵殺時刻", slot = "E", desc = "10 秒內奔跑速度提升 30%，並標記 90 格內所有殭屍（穿牆顯示、承受傷害提升 25%）。擊殺被標記者會補滿彈匣並重置「獵物」。" },
	Daybreak = { name = "DAYBREAK", zh = "破曉", slot = "E", desc = "在頭頂召喚一顆小太陽 8 秒：50 格內殭屍移速減半並燃燒。太陽落下時造成 120 傷害並暈眩。" },
	Killbox = { name = "KILLBOX", zh = "殺戮區", slot = "E", desc = "在周圍放下三座迷你砲塔，射擊視線內所有目標 26 秒。" },
	HoldTheLine = { name = "PAYBACK", zh = "以牙還牙", slot = "E", desc = "將 45 格內所有殭屍拉向自己。8 秒內承受傷害降低 99% 且不會被推動。之後爆炸造成 250 + 3 倍吸收傷害，震飛並暈眩 30 格內殭屍。" },
	Thunderstorm = { name = "THUNDERSTORM", zh = "雷暴", slot = "E", desc = "在周圍召喚雷暴 12 秒，閃電劈中下方殭屍造成 260 傷害並使其暈眩、感電。" },
	Napalm = { name = "NAPALM", zh = "凝固汽油彈", slot = "E", desc = "標記準星位置，戰機投下一排凝固汽油彈：10 次爆炸各 900 傷害（對 Boss 3,000），之後地面燃燒 12 秒。" },
	Blizzard = { name = "BLIZZARD", zh = "暴風雪", slot = "E", desc = "周圍颳起暴風雪 14 秒：其中殭屍移速減半、每秒受到 30 傷害。冰刺命中造成 240 傷害並冰凍。" },
	Meltdown = { name = "MELTDOWN", zh = "熔毀", slot = "E", desc = "12 秒內 46 格內殭屍每秒受到 100 傷害（對 Boss 500），且承受傷害提升 50%。死在其中的殭屍會留下酸池。" },
	Resonance = { name = "RESONANCE", zh = "共振", slot = "E", desc = "15 秒內，小隊對你 48 格內殭屍的每次命中，都會以 80% 傷害同時命中該殭屍 14 格內的所有殭屍。" },
	Legion = { name = "LEGION", zh = "亡靈軍團", slot = "E", desc = "召喚 10 隻殭屍（耐久 3 倍、傷害 5 倍）攻擊你附近的殭屍（含 Boss），持續 25 秒。" },
	IronMaelstrom = { name = "IRON MAELSTROM", zh = "鋼鐵漩渦", slot = "E", desc = "12 秒內刀刃絞殺 56 格內殭屍，每秒 200 傷害（對 Boss 800），且牠們承受小隊傷害提升 60%（Boss 50%）。18 格內殭屍會被甩出。你承受傷害降低 20% 且不會被推動。" },
	EventHorizon = { name = "EVENT HORIZON", zh = "事件視界", slot = "E", desc = "在周圍展開 42 格穹頂 10 秒：其中殭屍移速降為 10%、每秒受到 110 傷害，之後坍縮造成 650 傷害。" },
	Heartwood = { name = "HEARTWOOD", zh = "神木", slot = "E", desc = "召喚魔法樹 18 秒。30 格內所有人每秒回復 15 生命，且不會被擊倒、減速或冰凍；倒地者 3 秒後自動起身。樹根使 20 格內殭屍減速。" },
	Sanctuary = { name = "SANCTUARY", zh = "聖域", slot = "E", desc = "80 格內的隊友與士兵被救起、回滿血並獲得 150 點護盾（滅絕難度 330）。10 秒內不會倒地或被擊倒，承受傷害降低 30%。30 格內殭屍受到 400 傷害、被震飛並暈眩 2 秒。" },
	OblivionBolt = { name = "OBLIVION BOLT", zh = "湮滅之矢", slot = "E", desc = "蓄力約 1 秒，射出寬 32 格、長 300 格的光束：16,000 傷害，對 Boss 同樣有效。" },
	CrimsonEdge = { name = "CRIMSON EDGE", zh = "緋紅之刃", slot = "E", desc = "拔出武士刀 16 秒。每次點擊斬擊 54 格造成 600 傷害；每第三擊為迴旋斬，造成 900。承受傷害減半，每斬中一隻殭屍回復 6 生命，每次擊殺延長 0.6 秒。收刀後才開始充能。" },
	DeathRay = { name = "DEATH RAY", zh = "死光", slot = "E", desc = "架設死光 15 秒，自動瞄準視線內最強的殭屍（Boss 優先），光束上的一切每秒受到 600 傷害。" },
	ChainReaction = { name = "CHAIN REACTION", zh = "連鎖反應", slot = "E", desc = "12 秒內 60 格內殭屍只鎖定你；承受傷害降低 70%、不會被擊倒，前 3 秒回復 120 生命。打中你的殭屍會爆炸，對周圍造成 350 傷害；每秒 60 格內最近的殭屍也會爆炸，其擊殺再連鎖爆炸。結束時剩餘壓力會以「宣洩爆破」釋放。" },
	BothBarrels = { name = "BOTH BARRELS", zh = "雙管齊發", slot = "E", desc = "雙持截短散彈槍 14 秒，左右手輪流如手槍般快速開火、免換彈。12 格內擊殺回復 5 生命並延長 0.5 秒。" },

	-- [E] Mastery 40 終極技（15 個）
	Supercell = { name = "SUPERCELL", zh = "超級雷暴", slot = "E", desc = "在周圍召喚雷暴 12 秒，閃電劈中下方殭屍造成 260 傷害並使其暈眩、感電，每道閃電還會再跳躍至多 3 隻殭屍造成一半傷害。" },
	Crossfire = { name = "CROSSFIRE", zh = "交叉火力", slot = "E", desc = "標記準星位置。第一架戰機投下一排凝固汽油彈，接著第二架戰機鎖定 100 格內最強的殭屍轟炸：20 次爆炸各 900 傷害（對 Boss 3,000），之後地面燃燒 12 秒。" },
	AbsoluteZero = { name = "ABSOLUTE ZERO", zh = "絕對零度", slot = "E", desc = "周圍颳起暴風雪 14 秒：其中殭屍移速減半、每秒受到 30 傷害，冰刺造成 240 傷害並冰凍，你自身移速提升 20%。結束時範圍內所有目標受到 800 傷害並徹底冰凍 4 秒。" },
	Plague = { name = "PLAGUE", zh = "大瘟疫", slot = "E", desc = "12 秒內 46 格內殭屍每秒受到 100 傷害（對 Boss 500），承受傷害提升 50%，且酸液會從每隻殭屍擴散至 12 格內其他殭屍（內外皆然）。死在其中的殭屍會留下酸池。" },
	Crescendo = { name = "CRESCENDO", zh = "漸強音浪", slot = "E", desc = "15 秒內，小隊對你 48 格內殭屍的每次命中，都會以 80% 傷害同時命中該殭屍 14 格內的所有殭屍，且每 1.5 秒會朝最近的殭屍發射一次「音爆」。" },
	GrandLegion = { name = "GRAND LEGION", zh = "盛大軍團", slot = "E", desc = "召喚 15 隻殭屍與 1 隻頂級巨獸（耐久 3 倍、傷害 5 倍）攻擊你附近的殭屍（含 Boss），持續 25 秒。" },
	IronHurricane = { name = "IRON HURRICANE", zh = "鋼鐵颶風", slot = "E", desc = "12 秒內刀刃絞殺 56 格內殭屍每秒 200 傷害（對 Boss 800），小隊對牠們傷害提升 60%（Boss 50%），同時每秒向最遠 120 格射出 3 把飛刃（各 400 傷害）。18 格內殭屍會被甩出，你承受傷害降低 20% 且不會被推動。" },
	TotalEclipse = { name = "TOTAL ECLIPSE", zh = "全蝕", slot = "E", desc = "在周圍展開跟隨你移動的 42 格穹頂 10 秒：其中殭屍移速降為 10%、每秒受到 110 傷害，之後坍縮造成 1,300 傷害。" },
	Elderwood = { name = "ELDERWOOD", zh = "上古神木", slot = "E", desc = "召喚魔法樹 18 秒。30 格內所有人每秒回復 15 生命，且不會被擊倒、減速或冰凍；倒地者 3 秒後自動起身。樹根使 20 格內殭屍減速，且每秒在 30 格內 3 隻殭屍腳下爆出樹根：300 傷害、定身 2 秒。" },
	OblivionBeam = { name = "OBLIVION BEAM", zh = "湮滅光束", slot = "E", desc = "蓄力約 1 秒，隨準星掃射寬 32 格、長 300 格的光束 3 秒：每秒 10 次各 800 傷害，持續照射最高可達 24,000 傷害，對 Boss 同樣有效。" },
	PhantomEdge = { name = "PHANTOM EDGE", zh = "幻影之刃", slot = "E", desc = "拔出武士刀 16 秒。每次點擊向前斬擊 54 格、向後 27 格造成 600 傷害；每第三擊為迴旋斬造成 900。停手半秒殭屍便失去你的蹤跡（直到靠近 6 格或打中你）。承受傷害減半、每斬中 1 隻回 6 血、每殺延長 0.6 秒。收刀後開始充能。" },
	TwinDeathRay = { name = "TWIN DEATH RAY", zh = "雙重死光", slot = "E", desc = "架設雙光束死光 15 秒，各自瞄準不同殭屍（優先最強目標與 Boss）：主光束每秒 600 傷害、細光束每秒 300 傷害。" },
	Fortress = { name = "FORTRESS", zh = "堅固堡壘", slot = "E", desc = "80 格內的隊友與士兵被救起、回滿血並獲得 150 護盾（滅絕 330），10 秒內不會倒地或被擊倒且減傷 30%。30 格內殭屍受 400 傷害並震飛暈眩 2 秒，同時展開 30 格硬光穹頂 10 秒：碰觸受 200 傷害並被彈開（Boss 可強行穿過）。" },
	CriticalMass = { name = "CRITICAL MASS", zh = "臨界質量", slot = "E", desc = "12 秒內 60 格內殭屍只鎖定你；減傷 70%、不會被擊倒，前 3 秒回 120 血。打中你的殭屍爆炸造成 350，每秒 60 格內最近殭屍也會爆炸並連鎖引爆其擊殺目標。結束時必定以滿壓「宣洩爆破」收尾。" },
	Megaton = { name = "MEGATON", zh = "百萬噸級", slot = "E", desc = "（星界）變成巨漢大小並揮舞巨錘 12 秒：前兩擊對前方 30 格內各造成 1,200 傷害，接著重砸對 40 格內造成 4,000 並震飛。60 格內殭屍只鎖定你；減傷 70%、不會被擊倒，前 3 秒回 120 血。被它擊殺的殭屍會爆炸造成 350 並連鎖。結束時以滿壓「宣洩爆破」收尾。" },
	Boomsticks = { name = "BOOMSTICKS", zh = "雙管轟炸", slot = "E", desc = "雙持截短散彈槍 14 秒，左右手輪流如手槍般快速開火、免換彈，且每發皆會爆炸。你承受傷害降低 40% 且不會被擊倒；12 格內擊殺回 5 生命並延長 0.5 秒。" },

	-- Mastery 20 技能升級（Q／被動）
	Valor20 = { name = "VALOR_M20", zh = "英勇（熟練 20）", slot = "Q", desc = "60 格內的隊友與士兵回復 30 生命，並解除擊倒與寒霜。8 秒內傷害提升 25%、射速提升 20%、移動速度提升 20%，且免疫擊倒、減速與冰凍。其他隊友的 Q 提早 5 秒冷卻完畢。" },
	Overcharge20 = { name = "OVERCHARGE_M20", zh = "過載（熟練 20）", slot = "Q", desc = "12 秒內子彈傷害提升 25%，並以電弧連鎖最多 5 隻鄰近殭屍造成命中傷害的 60%；每次擊殺還會降下一道閃電，對 12 格內造成 200 傷害。" },
	Repulse20 = { name = "REPULSE_M20", zh = "斥力（熟練 20）", slot = "Q", desc = "震退並暈眩 60 格內的殭屍：750 傷害（對 Boss 3,750）。接著廢鐵刀刃在你周圍旋轉 5 秒，對 18 格內每秒造成 150 傷害。" },
	Provoke20 = { name = "PROVOKE_M20", zh = "挑釁（熟練 20）", slot = "Q", desc = "90 格內殭屍 6 秒內只鎖定你，並將 45 格內最近的 20 隻殭屍拉向你。你減傷 80%、不會被擊倒，射擊累積壓力速度加倍。冷卻縮減最多降至 8 秒。" },
	Dominate20 = { name = "DOMINATE_M20", zh = "支配（熟練 20）", slot = "Q", desc = "準星處（最遠 80 格）13 格圓內最多 6 隻殭屍為你作戰 15 秒，傷害 6 倍，之後死亡並爆炸（14 格內 300 傷害）。對 Boss 無效。" },
	MuleKick20 = { name = "MULE KICK_M20", zh = "騾踢（熟練 20）", slot = "Q", desc = "3 次充能。朝移動方向快速衝刺（路徑 200 傷害並擊倒 1 秒），落地活塞重踏震擊 12 格內造成 300 傷害並擊倒。獲得 25 護盾 4 秒、霰彈裝填，3 秒內下一發霰彈傷害加倍。" },
	BladeRhythm20 = { name = "BLADE RHYTHM_M20", zh = "刀韻（熟練 20）", slot = "Q", desc = "8 秒內射速 +50%、換彈加倍、移速 +20%、傷害 +20%，且每 2 秒向最近殭屍射出一組「苦無扇」：每把 200 傷害，附帶減速與 +25% 易傷。" },
	Spellshot20 = { name = "SPELLSHOT_M20", zh = "法術射擊（熟練 20）", slot = "Q", desc = "下一發子彈造成 3 倍傷害、必定爆頭並在 40 格內爆出同等傷害（邊緣 75%），之後法術還會跳向 60 格內最強的殭屍以一半威力再次爆發。開火前移速略降。" },
	Spit20 = { name = "SPIT_M20", zh = "酸液噴吐（熟練 20）", slot = "Q", desc = "連續吐出兩道各五團的扇形酸液：每團 200 傷害，留下持續傷害殭屍的酸池。" },
	Lifebloom20 = { name = "LIFEBLOOM_M20", zh = "生命綻放（熟練 20）", slot = "Q", desc = "對準星中的隊友或自己施放花苞。其 28 格內所有人與你（無論距離）獲得 50 樹皮護盾（滅絕 110）並於 8 秒內回 60 血；護盾破裂會爆出荊棘（25 格內 250 傷害、定身 2 秒），若期間將倒地則爆開保住 40 血。" },
	Lift20 = { name = "LIFT_M20", zh = "浮空（熟練 20）", slot = "Q", desc = "將四周最多 35 隻殭屍抬升 3.5 秒（期間承受傷害提升 45%），之後重摔造成 200 傷害並暈眩。" },
	FlashFreeze20 = { name = "FLASH FREEZE_M20", zh = "急凍（熟練 20）", slot = "Q", desc = "前方扇形展開三道 80 格寒霜之牆：170 傷害、冰凍 3.5 秒，之後持續減速。" },
	Surge20 = { name = "SURGE_M20", zh = "電湧（熟練 20）", slot = "Q", desc = "每座電弧線圈對 16 格內造成 250 傷害並暈眩 1.5 秒。8 秒內線圈射速加倍、你的射速 +20%，且護手每 0.8 秒電擊最多 5 隻殭屍各 190 傷害。返還一座線圈。" },
	Wildfire = { name = "WILDFIRE", zh = "野火蔓延", slot = "P", desc = "你的火焰會擴散：被你的火焰燒死的殭屍，會點燃 12 格內所有殭屍，每秒造成 200 傷害，持續 4 秒。" },
	SonicBoom20 = { name = "SONIC BOOM_M20", zh = "音爆迴旋（熟練 20）", slot = "P", desc = "你的「音爆」衝擊波到達終點後會滾回你身邊，對沿途所有目標造成第二次命中。" },

	-- 被動
	PointBlank = { name = "POINT BLANK", zh = "抵近射擊", slot = "P", desc = "霰彈槍在 20 格內傷害提升 25%。" },
	Reactor = { name = "REACTOR", zh = "反應爐", slot = "P", desc = "175 生命，全角色最高。每次受到或造成命中都會累積「宣洩爆破」的壓力。" },

	-- [G] 道具
	Frag = { name = "FRAG GRENADE", zh = "破片手榴彈", slot = "G", desc = "落地後隨即爆炸的破片手榴彈。" },
	Turret = { name = "SENTRY TURRET", zh = "哨戒砲塔", slot = "G", desc = "三腳架機槍，持續射擊最近的殭屍直到彈鏈打光。" },
	MedStation = { name = "MED STATION", zh = "醫療站", slot = "G", desc = "治療站在旁邊的隊友的醫療站。" },
	BarbedWire = { name = "BARBED WIRE", zh = "鐵絲網", slot = "G", desc = "讓殭屍緩慢爬行並持續受傷的蛇腹鐵絲網。" },
	C4 = { name = "C4 CHARGE", zh = "C4 炸藥", slot = "G", desc = "黏在命中的物體上，再按一次即可引爆。" },
	Claymore = { name = "CLAYMORE", zh = "闊劍地雷", slot = "G", desc = "放下後稍待即啟動，殭屍走進正前方範圍就會引爆。" },
	TrapLine = { name = "TRAP LINE", zh = "捕獸夾陣", slot = "G", desc = "一排六個捕獸夾，每個夾住殭屍 2.5 秒，每個夾子可咬 3 次。" },
	NailBomb = { name = "NAIL BOMB", zh = "釘刺炸彈", slot = "G", desc = "20 格內最多 170 傷害，被命中的殭屍移速減半 4 秒。" },
	SignalFlare = { name = "SIGNAL FLARE", zh = "信號彈", slot = "G", desc = "燃燒 8 秒的信號彈，60 格內殭屍會離開小隊奔向它。" },
	Dynamite = { name = "DYNAMITE", zh = "炸藥棒", slot = "G", desc = "拿出時即點燃：按住可預熱 3.5 秒引信再投擲。19 格內最多 360 傷害，暈眩範圍內一切。" },
	Stun = { name = "STUN GRENADE", zh = "震撼彈", slot = "G", desc = "讓爆炸範圍內殭屍暈眩數秒的閃光彈。" },
	AmmoCrate = { name = "AMMO CRATE", zh = "彈藥箱", slot = "G", desc = "靠近的隊友射擊免換彈，並補回道具次數。" },
	SporeMine = { name = "SPORE MINE", zh = "孢子地雷", slot = "G", desc = "殭屍靠近時爆開的黏性地雷：110 傷害，孢子使殭屍減速並承受傷害提升 30%，持續 8 秒。最多同時 3 個。" },
	Lifeline = { name = "LIFELINE", zh = "生命線", slot = "G", desc = "在最多 5 名隊友與盟友間彈跳的治療彈：立即回復 35，3 秒內再回復 18。準星中沒有受傷者時治療自己。" },
	ScentBomb = { name = "SCENT BOMB", zh = "氣味彈", slot = "G", desc = "30 格內殭屍被標記 10 秒：可穿牆顯示、承受傷害提升 25%。" },
	Floodlight = { name = "FLOODLIGHT", zh = "探照燈", slot = "G", desc = "朝視線方向架設探照燈，50 格光束內的殭屍減速並燃燒。" },
	MortarSentry = { name = "MORTAR SENTRY", zh = "迫擊砲塔", slot = "G", desc = "每 1.9 秒砲擊屍潮最密集處：15 格內 165 傷害。" },
	ShieldWall = { name = "SHIELD WALL", zh = "盾牆", slot = "G", desc = "10 格寬的防暴屏障。殭屍必須突破它，小隊可越過它射擊。" },
	ChainLightning = { name = "CHAIN LIGHTNING", zh = "連鎖閃電", slot = "G", desc = "在最多 9 隻殭屍間跳躍的閃電：130 傷害、暈眩，並使其 6 秒內承受傷害提升 35%。" },
	Firebomb = { name = "FIREBOMB", zh = "燃燒彈", slot = "G", desc = "爆開成火池，燒灼其中殭屍 10 秒。" },
	CryoGrenade = { name = "CRYO GRENADE", zh = "冰凍手榴彈", slot = "G", desc = "冰凍爆炸範圍內殭屍 3 秒，並留下減速寒霜。" },
	AcidFlask = { name = "ACID FLASK", zh = "酸液瓶", slot = "G", desc = "酸池持續 10 秒：其中殭屍被腐蝕，承受所有傷害提升 40%。" },
	SonicBoom = { name = "SONIC BOOM", zh = "音爆", slot = "G", desc = "向前推進 110 格直到撞牆的衝擊波：路徑 13 格內最多 200 傷害，甩開並暈眩。" },
	SporePod = { name = "SPORE POD", zh = "孢子囊", slot = "G", desc = "雲霧中的殭屍遺忘目標、四處遊蕩 6 秒，雲霧再停留 7 秒。" },
	ScrapMine = { name = "SCRAP MINE", zh = "廢鐵磁雷", slot = "G", desc = "黏性磁力地雷，吸引 40 格內殭屍後爆炸，24 格內 650 傷害。" },
	GravityWell = { name = "GRAVITY WELL", zh = "重力井", slot = "G", desc = "把 40 格內殭屍吸成碾壓團 4 秒（每秒 90），之後爆裂造成 320。" },
	Thicket = { name = "THICKET", zh = "荊棘叢", slot = "G", desc = "種子在落點周圍 26.5 格長出藤蔓 8 秒。其中殭屍被定身 2 秒後減速一半；我方在其中每秒回復 15。" },
	HaloDrone = { name = "HALO DRONE", zh = "光環無人機", slot = "G", desc = "派無人機飛向準星中的隊友（最遠 150 格）或最近的倒地隊友，可救起倒地者。雙方獲得 12 秒護盾，抵擋 100 傷害（滅絕難度 220）。護盾破裂時對 18 格內殭屍造成 220 傷害、震飛並暈眩 1.5 秒。" },
	Hexlink = { name = "HEXLINK", zh = "咒印連結", slot = "G", desc = "24 格咒印場持續 10 秒，連結最多 18 隻殭屍。你對其中一隻的傷害會以 65% 傳給其他連結者。Boss 會傳出傷害，但不承受回傳。" },
	HexDart = { name = "HEX DART", zh = "咒印飛鏢", slot = "G", desc = "（星界）飛鏢命中後，連結周圍 40 格內最多 25 隻殭屍 10 秒。你對其中一隻的傷害會以 60% 傳給其他連結者，不論距離多遠。Boss 會傳出傷害，但不承受回傳。" },
	ShadowClones = { name = "SHADOW CLONES", zh = "影分身", slot = "G", desc = "（星界）兩個高速影分身持武士刀獵殺殭屍 10 秒，每秒斬擊兩次：對 16 格內造成 200 傷害，6 秒內減速 40% 並承受傷害提升 25%。分身在場時再次使用可延長 10 秒；拔出武士刀的終極技期間也會出現。" },
	KunaiFan = { name = "KUNAI FAN", zh = "苦無扇", slot = "G", desc = "12 把苦無扇形射出至 55 格：320 傷害，6 秒內減速 40% 並承受傷害提升 25%（Boss 減速 15%）。" },
	ArcCoil = { name = "ARC COIL", zh = "電弧線圈", slot = "G", desc = "特斯拉線圈每 0.8 秒電擊最多 7 隻殭屍：每隻 190 傷害，並使其 3 秒內承受傷害提升 25%。最多同時 2 座。" },
	TeslaCage = { name = "TESLA CAGE", zh = "特斯拉牢籠", slot = "G", desc = "（星界）特斯拉線圈每 0.8 秒電擊最多 7 隻殭屍：每隻 190 傷害，3 秒內承受傷害提升 25%。最多同時 3 座；三座彼此在 70 格內會形成電場：進入的殭屍暈眩 1 秒，之後移速減半且承受傷害提升 40%。三座並存時每次電擊為 127。" },
	Blowout = { name = "BLOWOUT", zh = "宣洩爆破", slot = "G", desc = "以爆炸釋放壓力（受到與造成的攻擊都會累積，挑釁時射擊累積加倍）。空壓：24 格內 500 傷害；滿壓：40 格內 3,750。暈眩最多 2.5 秒並震飛殭屍。之後 4 秒傷害提升 15%，滿壓時最高 50%。" },
	Grapnel = { name = "GRAPNEL", zh = "鉤爪", slot = "G", desc = "鉤住 100 格內的殭屍或牆面並高速拉近。落地爆炸對 18 格內造成 450 傷害並擊倒 3 秒；之後 5 秒內每發霰彈都會在 12 格內爆炸造成 350 傷害，承受傷害降低 40%，且不會被擊倒或冰凍。" },
	Firehook = { name = "FIREHOOK", zh = "烈焰鉤爪", slot = "G", desc = "（星界）鉤住 100 格內的殭屍或牆面並高速拉近。落地爆炸造成 450 傷害並擊倒 3 秒；之後 8 秒內承受傷害降低 40%、不會被擊倒，且每發霰彈都會爆炸造成 350，並使殭屍燃燒 4 秒：每發每秒 1% 生命（最高 5%，Boss 僅 0.1%）。" },
}

local SKILL_BY_NAME: { [string]: string } = {}
for key, s in pairs(SKILLS) do
	if not s.name:find("_M20$", 1) then
		SKILL_BY_NAME[s.name] = key
	end
end

local SLOT_INFO: { [string]: { tag: string, label: string, color: Color3 } } = {
	G = { tag = "道具 G", label = "道具 [G]", color = Color3.fromRGB(120, 200, 95) },
	Q = { tag = "技能 Q", label = "技能 [Q]", color = Color3.fromRGB(70, 200, 185) },
	E = { tag = "終極 E", label = "終極技 [E]", color = Color3.fromRGB(245, 170, 55) },
	P = { tag = "被動", label = "被動（常駐）", color = Color3.fromRGB(190, 120, 240) },
}

-- ── 3c. 健身房技能樹（ZY_Gym 六角節點，56 個）；text 的 %s 代入該等級數值 ──
local TREE: { [string]: { name: string, zh: string, text: string } } = {
	Adrenaline = { name = "ADRENALINE", zh = "腎上腺素", text = "生命低於一半時傷害 +%s" },
	Amplifier = { name = "AMPLIFIER", zh = "增幅器", text = "技能與道具傷害 +%s" },
	BlastGuard = { name = "BLAST GUARD", zh = "防爆護甲", text = "受到爆炸、酸液與特殊攻擊的傷害降低 %s" },
	Bloodrush = { name = "BLOODRUSH", zh = "嗜血", text = "每次擊殺使 Q 冷卻減少 %s 秒，最多為每次冷卻的 30%%" },
	Bounty = { name = "BOUNTY", zh = "賞金", text = "擊殺獲得的金幣 +%s" },
	BreachingBlade = { name = "BREACHING BLADE", zh = "破門之刃", text = "每 10 秒，下一次刀擊會爆炸造成 %s 傷害，並震退周圍所有殭屍" },
	Conditioning = { name = "CONDITIONING", zh = "體能訓練", text = "傷害 +%s" },
	Deadeye = { name = "DEADEYE", zh = "神射手", text = "爆頭傷害 +%s" },
	DeepMags = { name = "DEEP MAGS", zh = "擴充彈匣", text = "彈匣容量 +%s" },
	DoubleDraft = { name = "DOUBLE DRAFT", zh = "雙重抽選", text = "升級補給箱有 %s 機率再給你一次抽選" },
	EscapeArtist = { name = "ESCAPE ARTIST", zh = "脫逃大師", text = "生命低於四分之一時，4 秒內奔跑速度提升 %s（每 30 秒一次）" },
	Executioner = { name = "EXECUTIONER", zh = "處刑者", text = "對生命低於三分之一的殭屍傷害 +%s" },
	FieldMedic = { name = "FIELD MEDIC", zh = "戰地醫護", text = "你救起的隊友生命 +%s" },
	Firepower = { name = "FIREPOWER", zh = "火力", text = "槍械傷害 +%s" },
	FirstAid = { name = "FIRST AID", zh = "急救", text = "生命低於四分之一時，4 秒內回復 %s 生命（每 30 秒一次）" },
	FirstStrike = { name = "FIRST STRIKE", zh = "先發制人", text = "對滿血殭屍傷害 +%s" },
	FleetFoot = { name = "FLEET FOOT", zh = "健步如飛", text = "移動速度 +%s" },
	Focus = { name = "FOCUS", zh = "專注", text = "Q 技能冷卻快 %s" },
	FragRounds = { name = "FRAG ROUNDS", zh = "破片彈", text = "每命中第 5 發子彈會爆炸，對周圍造成 %s 傷害" },
	Gadgeteer = { name = "GADGETEER", zh = "道具專家", text = "道具充能快 %s" },
	GiantSlayer = { name = "GIANT SLAYER", zh = "巨人殺手", text = "對大型殭屍與 Boss 傷害 +%s" },
	Guardian = { name = "GUARDIAN", zh = "守護者", text = "你救起的隊友保護時間延長 %s 秒，期間不受任何傷害" },
	GymRat = { name = "GYM RAT", zh = "健身狂", text = "每次舉重獲得的力量 +%s" },
	HairTrigger = { name = "HAIR TRIGGER", zh = "靈敏扳機", text = "射速 +%s" },
	HardShell = { name = "HARD SHELL", zh = "硬殼", text = "受到殭屍爪擊的傷害降低 %s" },
	IronSkin = { name = "IRON SKIN", zh = "鐵皮", text = "受到的傷害降低 %s" },
	LastBreath = { name = "LAST BREATH", zh = "最後一口氣", text = "倒地後失血死亡前的時間 +%s 秒" },
	Lifeline = { name = "LIFELINE", zh = "生命線", text = "被救起時生命 +%s" },
	Lucky = { name = "LUCKY", zh = "幸運", text = "撤離時拿到更稀有箱子的機率 +%s（不適用於神話箱）" },
	MetalJacket = { name = "FULL METAL JACKET", zh = "全金屬被甲彈", text = "每發子彈有 %s 機率多貫穿一隻殭屍" },
	Momentum = { name = "MOMENTUM", zh = "衝勁", text = "每次擊殺後 3 秒內移速 +%s" },
	MuscleMemory = { name = "MUSCLE MEMORY", zh = "肌肉記憶", text = "力量等級提供的傷害加成提高 10%%，最多再多 %s" },
	Overdrive = { name = "OVERDRIVE", zh = "超速驅動", text = "E 終極技充能快 %s" },
	Painkillers = { name = "PAINKILLERS", zh = "止痛藥", text = "生命低於一半時受到的傷害降低 %s" },
	Payday = { name = "PAYDAY", zh = "發薪日", text = "任務報酬 +%s" },
	PowerClicks = { name = "POWER CLICKS", zh = "強力點擊", text = "健身房每次點擊讓舉重加快 %s" },
	QuickHands = { name = "QUICK HANDS", zh = "快手", text = "換彈速度快 %s" },
	Rally = { name = "RALLY", zh = "集結", text = "救起隊友時全隊回復 %s 生命，並在 6 秒內移速提升 25%%" },
	Rampage = { name = "RAMPAGE", zh = "狂暴", text = "每次擊殺傷害 +%s，持續 5 秒，最多疊加 10 次" },
	Recovery = { name = "RECOVERY", zh = "恢復", text = "生命回復速度快 %s" },
	Reflex = { name = "REFLEX", zh = "反射", text = "使用 Q 後有 %s 機率立刻冷卻完畢" },
	Reroll = { name = "REROLL", zh = "重抽", text = "升級抽選的每張卡有 %s 機率附帶一次重抽" },
	Scavenger = { name = "SCAVENGER", zh = "拾荒者", text = "擊殺有 %s 機率補回四分之一個彈匣（大彈匣以 40 發計）" },
	Scholar = { name = "SCHOLAR", zh = "學者", text = "經驗值 +%s" },
	SecondWind = { name = "SECOND WIND", zh = "重整旗鼓", text = "生命提早 %s 秒開始回復" },
	Siphon = { name = "SIPHON", zh = "虹吸", text = "擊殺有 %s 機率回復 5 生命" },
	StaticField = { name = "STATIC FIELD", zh = "靜電場", text = "受到攻擊後 5 秒內，你 16 格內最多 8 隻殭屍每秒受到 %s 傷害" },
	SteadyHands = { name = "STEADY HANDS", zh = "穩定雙手", text = "後座力降低 %s" },
	Fearless = { name = "FEARLESS", zh = "無畏", text = "使用 E 終極技後 6 秒內受到的傷害降低 %s" },
	StrongHeart = { name = "STRONG HEART", zh = "強心", text = "隊友救起你的速度快 %s" },
	SureAim = { name = "SURE AIM", zh = "穩準瞄準", text = "開鏡速度快 %s" },
	TitanFrame = { name = "TITAN FRAME", zh = "泰坦體魄", text = "最大生命 +%s" },
	Toughness = { name = "TOUGHNESS", zh = "堅韌", text = "最大生命 +%s" },
	TreasureHunter = { name = "TREASURE HUNTER", zh = "尋寶者", text = "每次升級抽選出現傳說卡的機率 +%s" },
	Vampire = { name = "VAMPIRE", zh = "吸血鬼", text = "生命低於一半時擊殺多回復 %s 生命" },
	Volatile = { name = "VOLATILE", zh = "易爆", text = "擊殺有 %s 機率爆炸，傷害周圍的殭屍" },
}
local TREE_BY_NAME: { [string]: string } = {}
for key, t in pairs(TREE) do
	TREE_BY_NAME[t.name] = key
end
local BRANCH_ZH = {
	WEAPONS = "武器", TACTICS = "戰術", UTILITY = "輔助",
	REWARDS = "獎勵", SURVIVAL = "生存", CHARACTER = "角色",
}

-- ── 3d. 巔峰系統（Paragon，技能樹點滿 500 點後解鎖，共 6 項）──
local PARAGON: { [string]: { name: string, zh: string, desc: string } } = {
	Health   = { name = "MAX HEALTH",   zh = "最大生命",   desc = "提升最大生命值（最高 +15%）。每階增加幅度略微遞減。" },
	Cooldown = { name = "Q COOLDOWN",   zh = "Q 技能冷卻", desc = "縮短 Q 技能冷卻時間（最高加快 12%）。每階增加幅度略微遞減。" },
	Charge   = { name = "E CHARGE",     zh = "E 終極技充能", desc = "加快 E 終極技充能速度（最高加快 15%）。每階增加幅度略微遞減。" },
	Reload   = { name = "RELOAD SPEED", zh = "換彈速度",   desc = "加快武器換彈速度（最高加快 15%）。每階增加幅度略微遞減。" },
	Speed    = { name = "MOVE SPEED",   zh = "移動速度",   desc = "提升角色移動速度（最高 +6%）。每階增加幅度略微遞減。" },
	Guard    = { name = "DAMAGE TAKEN", zh = "承受傷害減免", desc = "降低受到的所有傷害（最高 -10%）。每階增加幅度略微遞減。" },
}
local PARAGON_BY_NAME: { [string]: string } = {}
for key, p in pairs(PARAGON) do
	PARAGON_BY_NAME[p.name] = key
end

local OperatorCfg, AbilitiesCfg, GadgetsCfg, StrengthCfg = nil, nil, nil, nil
pcall(function()
	StrengthCfg = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Strength"))
end)
pcall(function()
	local cfg = RS:WaitForChild("Shared"):WaitForChild("Config")
	OperatorCfg = require(cfg:WaitForChild("Operator"))
	AbilitiesCfg = require(cfg:WaitForChild("Abilities"))
	GadgetsCfg = require(cfg:WaitForChild("Gadgets"))
end)

-- 角色的 [G][Q][E][被動] 技能鍵，直接讀遊戲設定（版本更新後自動跟上）
local function operatorKit(opKey: string): { { slot: string, key: string } }
	local out = {}
	local classes = type(OperatorCfg) == "table" and OperatorCfg.Classes
	if type(classes) ~= "table" then return out end
	local cls
	for name, c in pairs(classes) do
		if type(name) == "string" and name:upper() == opKey then
			cls = c
			break
		end
	end
	if type(cls) ~= "table" then return out end
	if type(cls.Gadget) == "string" then out[#out + 1] = { slot = "G", key = cls.Gadget } end
	local abil = type(cls.Abilities) == "table" and cls.Abilities or {}
	if type(abil[1]) == "string" then out[#out + 1] = { slot = "Q", key = abil[1] } end
	if type(abil[2]) == "string" then out[#out + 1] = { slot = "E", key = abil[2] } end
	if type(cls.Passive) == "string" then out[#out + 1] = { slot = "P", key = cls.Passive } end
	return out
end

local function operatorStars(opKey: string): number?
	local classes = type(OperatorCfg) == "table" and OperatorCfg.Classes
	if type(classes) ~= "table" then return nil end
	for name, c in pairs(classes) do
		if type(name) == "string" and name:upper() == opKey then
			return type(c) == "table" and tonumber(c.Stars) or nil
		end
	end
	return nil
end

-- 技能數值列（冷卻／持續／次數／充能），找不到設定時回傳 nil
local function skillStats(key: string, slot: string): string?
	local cfg = slot == "G" and GadgetsCfg or AbilitiesCfg
	local d = type(cfg) == "table" and cfg[key]
	if type(d) ~= "table" then return nil end
	local parts = {}
	if slot == "G" then
		if tonumber(d.Charges) then parts[#parts + 1] = string.format("次數 %d", d.Charges) end
		if tonumber(d.Recharge) then parts[#parts + 1] = string.format("充能 %g 秒", d.Recharge) end
	else
		if tonumber(d.Cooldown) then parts[#parts + 1] = string.format("冷卻 %g 秒", d.Cooldown) end
		if tonumber(d.Duration) then parts[#parts + 1] = string.format("持續 %g 秒", d.Duration) end
	end
	if tonumber(d.Radius) then parts[#parts + 1] = string.format("範圍 %g 格", d.Radius) end
	if #parts == 0 then return nil end
	return table.concat(parts, "  |  ")
end

local function normalize(s: string): string
	local t = s:gsub("\194\160", " ")
	t = t:gsub("%s+", " ")
	t = t:gsub("^%s+", ""):gsub("%s+$", "")
	return t
end

-- ── 4. 建立 gethui() 浮動翻譯視窗（絕不動任何 PlayerGui）──
local oldGui = hui:FindFirstChild("ZO_ZhTW_Popup")
if oldGui then pcall(function() oldGui:Destroy() end) end

local THEME = {
	bg = Color3.fromRGB(30, 33, 37),
	bgDeep = Color3.fromRGB(20, 22, 25),
	gold = Color3.fromRGB(214, 190, 140),
	goldHi = Color3.fromRGB(236, 219, 172),
	goldLo = Color3.fromRGB(178, 152, 104),
	section = Color3.fromRGB(122, 106, 78),
	cream = Color3.fromRGB(246, 238, 218),
	text = Color3.fromRGB(228, 230, 234),
	muted = Color3.fromRGB(150, 156, 166),
	ink = Color3.fromRGB(40, 33, 22),
}
local GOLD_HEX = "#D6BE8C"
local MUTED_HEX = "#A8A08E"
local FONT_BOLD = Enum.Font.GothamBold
local FONT_BODY = Enum.Font.GothamMedium
local CARD_W = 440
local PAD = 24

local conns: { RBXScriptConnection } = {}

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(className)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

local function roundCorner(parent: Instance, r: number)
	make("UICorner", { CornerRadius = UDim.new(0, r) }, parent)
end

local function goldStroke(parent: Instance, thick: number, transp: number?, color: Color3?)
	make("UIStroke", {
		Color = color or THEME.gold,
		Thickness = thick,
		Transparency = transp or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function label(props: { [string]: any }, parent: Instance): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.BorderSizePixel = 0
	props.AutoLocalize = false
	return make("TextLabel", props, parent)
end

local function esc(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- 四芒星光點：兩條兩端漸隱的細線 + 中心菱形；mask 用卡片底色蓋住底下的金框線
local function sparkle(parent: Instance, pos: UDim2, len: number, color: Color3, mask: number?)
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(len, len),
		BackgroundTransparency = 1, ZIndex = 8,
	}, parent)
	if mask then
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(mask, mask), Rotation = 45,
			BackgroundColor3 = THEME.bg, BorderSizePixel = 0, ZIndex = 8,
		}, holder)
	end
	local taper = NumberSequence.new({ kp(0, 0.9), kp(0.5, 0), kp(1, 0.9) })
	for _, vertical in ipairs({ true, false }) do
		local ln = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = vertical and UDim2.new(0, 3, 1, 0) or UDim2.new(1, 0, 0, 3),
			BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 9,
		}, holder)
		make("UIGradient", { Transparency = taper, Rotation = vertical and 90 or 0 }, ln)
	end
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(6, 6), Rotation = 45,
		BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 9,
	}, holder)
end

local gui = make("ScreenGui", {
	Name = "ZO_ZhTW_Popup",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 60,
}, hui)

local card = make("Frame", {
	Name = "Card",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -28, 0.2, 0),
	Size = UDim2.fromOffset(CARD_W, 160),
	BackgroundColor3 = THEME.bg,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
roundCorner(card, 16)
goldStroke(card, 2)
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 196)),
}, card)

-- 依螢幕解析度縮放（1366×768 為 1.0，大螢幕放大、小螢幕縮小）
local uiScale = make("UIScale", {}, card)
local function fitScale()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	uiScale.Scale = math.clamp(math.min(vp.X / 1366, vp.Y / 768), 0.75, 1.25)
end
fitScale()
if workspace.CurrentCamera then
	conns[#conns + 1] = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScale)
end

-- 內層細金框
local inner = make("Frame", {
	Name = "Inner",
	Position = UDim2.fromOffset(7, 7),
	Size = UDim2.new(1, -14, 1, -14),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, card)
roundCorner(inner, 11)
goldStroke(inner, 1, 0.5)

-- 頂部標籤凸緣 + 右上 / 下方中央四芒星
make("Frame", {
	Position = UDim2.fromOffset(PAD + 2, -1),
	Size = UDim2.fromOffset(72, 3),
	BackgroundColor3 = THEME.goldHi,
	BorderSizePixel = 0,
	ZIndex = 7,
}, card)
make("Frame", {
	Position = UDim2.fromOffset(PAD + 74, 0),
	Size = UDim2.fromOffset(110, 1),
	BackgroundColor3 = THEME.gold,
	BorderSizePixel = 0,
	ZIndex = 7,
}, card)
sparkle(card, UDim2.new(1, -6, 0, 6), 26, THEME.cream, 14)
sparkle(card, UDim2.new(0.5, 0, 1, 0), 26, THEME.gold, 14)

local content = make("Frame", {
	Name = "Content",
	Position = UDim2.fromOffset(PAD, 0),
	Size = UDim2.new(0, CARD_W - PAD * 2, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	ZIndex = 3,
}, card)
make("UIPadding", { PaddingTop = UDim.new(0, 20), PaddingBottom = UDim.new(0, 30) }, content)
make("UIListLayout", {
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 10),
}, content)

-- 標題列（可拖曳）
local header = make("Frame", {
	Name = "Header",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	LayoutOrder = 1,
	ZIndex = 3,
}, content)

local tagPill = make("Frame", {
	Size = UDim2.fromOffset(100, 32),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
	ZIndex = 4,
}, header)
roundCorner(tagPill, 7)
goldStroke(tagPill, 1, 0.15, THEME.goldHi)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(THEME.goldHi, THEME.goldLo) }, tagPill)

local tagDot = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 11, 0.5, 0),
	Size = UDim2.fromOffset(10, 10),
	BackgroundColor3 = Color3.fromRGB(220, 125, 40),
	BorderSizePixel = 0,
	ZIndex = 5,
}, tagPill)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, tagDot)
goldStroke(tagDot, 1, 0.4, THEME.ink)

local tagLbl = label({
	Position = UDim2.fromOffset(26, 0),
	Size = UDim2.new(1, -30, 1, 0),
	Text = "角色",
	TextColor3 = THEME.ink,
	Font = FONT_BOLD,
	TextSize = 16,
	ZIndex = 5,
}, tagPill)

local titleLbl = label({
	Position = UDim2.fromOffset(112, 0),
	Size = UDim2.new(1, -112 - 38, 0, 32),
	AutomaticSize = Enum.AutomaticSize.Y,
	Text = "",
	TextColor3 = THEME.cream,
	Font = FONT_BOLD,
	TextSize = 21,
	RichText = true,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 4,
}, header)

local closeBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 4, 0, 0),
	Size = UDim2.fromOffset(32, 32),
	BackgroundTransparency = 1,
	Text = "×",
	TextColor3 = THEME.muted,
	Font = FONT_BOLD,
	TextSize = 26,
	AutoLocalize = false,
	ZIndex = 5,
}, header)
conns[#conns + 1] = closeBtn.MouseEnter:Connect(function() closeBtn.TextColor3 = THEME.goldHi end)
conns[#conns + 1] = closeBtn.MouseLeave:Connect(function() closeBtn.TextColor3 = THEME.muted end)

local divider = make("Frame", {
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = THEME.gold,
	BorderSizePixel = 0,
	LayoutOrder = 2,
	ZIndex = 3,
}, content)
make("UIGradient", { Transparency = NumberSequence.new({ kp(0, 0), kp(0.45, 0.35), kp(1, 1) }) }, divider)

-- 內文放在捲動區：超出畫面高度時出現捲軸（右側多 10px 放捲軸，內文寬度不變）
local bodyScroll = make("ScrollingFrame", {
	Name = "Body",
	Size = UDim2.new(1, 10, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.fromOffset(0, 0),
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = THEME.gold,
	Active = true,
	LayoutOrder = 3,
	ZIndex = 3,
}, content)
make("UIPadding", {
	PaddingLeft = UDim.new(0, 1), PaddingRight = UDim.new(0, 11),
	PaddingTop = UDim.new(0, 1), PaddingBottom = UDim.new(0, 2),
}, bodyScroll)
local bodyLayout = make("UIListLayout", {
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 10),
}, bodyScroll)

-- 卡片高度跟著內容走，但不超過螢幕（UIScale 會放大 Absolute 尺寸，要除回去）
local function syncHeight()
	local s = uiScale.Scale
	local screen = card.Parent
	if s <= 0 or not screen then return end
	local vp = screen.AbsoluteSize.Y
	-- 內文以外的固定高度：上下內距 20+30、標題列、分隔線 1、兩段間距 10
	local fixed = 20 + 30 + header.AbsoluteSize.Y / s + 1 + 10 * 2
	local wanted = bodyLayout.AbsoluteContentSize.Y / s + 3
	local view = math.ceil(math.min(wanted, math.max(120, (vp - 16) / s - fixed)))
	bodyScroll.CanvasSize = UDim2.fromOffset(0, math.ceil(wanted))
	bodyScroll.Size = UDim2.new(1, 10, 0, view)
	local height = math.ceil(fixed + view)
	card.Size = UDim2.fromOffset(CARD_W, height)
	-- 底部超出畫面時整張往上移
	if card.Visible and card.AbsolutePosition.Y - screen.AbsolutePosition.Y + height * s > vp then
		card.Position = UDim2.new(card.Position.X.Scale, card.Position.X.Offset, 0, math.max(0, vp - height * s - 8))
	end
end
conns[#conns + 1] = bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncHeight)
conns[#conns + 1] = header:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHeight)
conns[#conns + 1] = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHeight)

-- ── 內文排版：【標題】與「xx：」單行轉段落標題列、含 | 的數值列轉成標籤，其餘為內文 ──
local bodyItems: { Instance } = {}
local bodyOrder = 10

local function nextOrder(): number
	bodyOrder += 1
	return bodyOrder
end

local function addSection(text: string)
	local bar = make("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = THEME.section,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(),
		ZIndex = 3,
	}, bodyScroll)
	make("UIGradient", { Transparency = NumberSequence.new({ kp(0, 0.3), kp(0.55, 0.75), kp(1, 1) }) }, bar)
	local line = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = THEME.gold,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, bar)
	make("UIGradient", { Transparency = NumberSequence.new({ kp(0, 0), kp(0.7, 0.5), kp(1, 1) }) }, line)
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 15, 0.5, 0),
		Size = UDim2.fromOffset(8, 8),
		Rotation = 45,
		BackgroundColor3 = THEME.goldHi,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, bar)
	label({
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -34, 1, 0),
		Text = text,
		TextColor3 = THEME.cream,
		Font = FONT_BOLD,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 4,
	}, bar)
	bodyItems[#bodyItems + 1] = bar
end

local function addChips(line: string)
	local row = make("Frame", {
		Name = "Chips",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
		ZIndex = 3,
	}, bodyScroll)
	local layout = make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, row)
	pcall(function() layout.Wraps = true end)
	local i = 0
	for part in line:gmatch("[^|]+") do
		local t = part:gsub("^%s+", ""):gsub("%s+$", "")
		if t ~= "" then
			i += 1
			local k, v = t:match("^(%S+)%s+(.+)$")
			local chip = make("Frame", {
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, 0),
				BackgroundColor3 = THEME.bgDeep,
				BorderSizePixel = 0,
				LayoutOrder = i,
				ZIndex = 4,
			}, row)
			roundCorner(chip, 7)
			goldStroke(chip, 1, 0.55)
			make("UIPadding", {
				PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
				PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
			}, chip)
			label({
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.fromOffset(0, 0),
				RichText = true,
				Text = (k and v)
					and string.format('<font color="%s" size="15">%s</font>  <b>%s</b>', MUTED_HEX, esc(k), esc(v))
					or esc(t),
				TextColor3 = THEME.cream,
				Font = FONT_BOLD,
				TextSize = 18,
				ZIndex = 5,
			}, chip)
		end
	end
	bodyItems[#bodyItems + 1] = row
end

local function markup(e: string): string
	return (e:gsub("\2(#%x+)\3(.-)\4", '<font color="%1">%2</font>'))
end

local function fmtLine(t: string): string
	local e = markup(esc(t))
	local prefix = ""
	local rest = e:match("^•%s*(.*)$")
	if rest then
		prefix = string.format('<font color="%s">•</font>  ', GOLD_HEX)
		e = rest
	end
	-- 角色卡技能列：「[Q] 集結：說明」→ 金色粗體的槽位與技能名
	local slotTag, skName, skDesc = e:match("^%[(.-)%]%s*(.-)：(.*)$")
	if slotTag and skName ~= "" then
		return prefix .. string.format('<font color="%s"><b>[%s] %s</b></font>\n%s', GOLD_HEX, slotTag, skName, skDesc)
	end
	local k, v = e:match("^(.-)：(.*)$")
	if k and k ~= "" and (utf8.len(k) or 99) <= 4 then
		return prefix .. string.format('<font color="%s"><b>%s</b></font>  %s', GOLD_HEX, k, v)
	end
	return prefix .. e
end

local function addParagraph(lines: { string })
	if #lines == 0 then return end
	bodyItems[#bodyItems + 1] = label({
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		RichText = true,
		TextWrapped = true,
		Text = table.concat(lines, "\n"),
		TextColor3 = THEME.text,
		Font = FONT_BODY,
		TextSize = 18,
		LineHeight = 1.15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = nextOrder(),
		ZIndex = 3,
	}, bodyScroll)
end

local function renderBody(body: string)
	for _, it in ipairs(bodyItems) do
		pcall(function() it:Destroy() end)
	end
	table.clear(bodyItems)
	bodyOrder = 10

	local buf: { string } = {}
	local function flush()
		addParagraph(buf)
		buf = {}
	end
	for raw in (body .. "\n"):gmatch("(.-)\n") do
		local t = raw:gsub("^%s+", ""):gsub("%s+$", "")
		local sec = t:match("^【(.+)】$")
		local head = t:match("^(.+)：$")
		if t == "" then
			flush()
		elseif sec then
			flush()
			addSection(sec)
		elseif head and (utf8.len(head) or 99) <= 10 then
			flush()
			addSection(head)
		elseif t:find("|", 1, true) then
			flush()
			addChips(t)
		else
			buf[#buf + 1] = fmtLine(t)
		end
	end
	flush()
end

-- 拖曳標題列
local dragging, dragStart, startPos = false, nil, nil
conns[#conns + 1] = header.InputBegan:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = inp.Position
		startPos = card.Position
	end
end)
conns[#conns + 1] = UIS.InputChanged:Connect(function(inp)
	if dragging and dragStart and startPos and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
		local delta = inp.Position - dragStart
		card.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)
conns[#conns + 1] = UIS.InputEnded:Connect(function(inp)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

local manualHiddenKey: string? = nil
local currentKey: string? = nil
local currentBody: string? = nil
conns[#conns + 1] = closeBtn.MouseButton1Click:Connect(function()
	manualHiddenKey = currentKey
	card.Visible = false
end)

local TITLE_COLOR = titleLbl.TextColor3
-- tier：1~5，標題與圓點改用遊戲的階級顏色（不給就維持原本配色）
local function showCard(key: string, tag: string, tagColor: Color3, title: string, body: string, tier: number?)
	if manualHiddenKey == key then return end
	if currentKey == key and card.Visible and currentBody == body then return end
	if currentKey ~= key then bodyScroll.CanvasPosition = Vector2.zero end
	currentKey = key
	currentBody = body
	manualHiddenKey = nil
	tagLbl.Text = tag
	local tierColor = tier and TIER_COLORS[tier] or nil
	tagDot.BackgroundColor3 = tierColor or tagColor
	titleLbl.TextColor3 = tierColor or TITLE_COLOR
	local zh, en = title:match("^(.-)%s+%((.+)%)$")
	if zh and en then
		titleLbl.Text = esc(zh) .. string.format('  <font size="15" color="%s">%s</font>', MUTED_HEX, esc(en))
	else
		titleLbl.Text = esc(title)
	end
	renderBody(body)
	card.Visible = true
	task.defer(syncHeight)
end

-- ── 5. 依選取卡片文字解析對應的角色 / 槍械 / 植入物 / 箱子 ──
local function collectCardTexts(obj: Instance): { string }
	local out = {}
	for _, d in ipairs(obj:GetDescendants()) do
		if d:IsA("TextLabel") and d.Visible and type(d.Text) == "string" and d.Text ~= "" then
			out[#out + 1] = normalize(d.Text)
		end
	end
	return out
end

-- 卡片詞條是一個 RichText 標籤「<font>12% Q -3S · </font>Q 8% SOONER · +11% HEADSHOT」：去標籤後以 · 切段
local function statSegments(texts: { string }): { string }
	local segs = {}
	for _, raw in ipairs(texts) do
		local plain = raw:gsub("<[^>]->", ""):upper()
		for part in (plain .. "\194\183"):gmatch("(.-)\194\183") do
			local t = normalize(part)
			if t ~= "" then segs[#segs + 1] = t end
		end
	end
	return segs
end

local function translateStatLines(segs: { string }): { string }
	local lines = {}
	for _, u in ipairs(segs) do
		local key, v = parseSubstat(u)
		if key and v then
			lines[#lines + 1] = substatLine(key, v, nil, nil)
		else
			for _, rule in ipairs(STAT_PATTERNS) do
				local rep, n = u:gsub(rule.pat, rule.rep)
				if n > 0 then
					lines[#lines + 1] = "• " .. rep
					break
				end
			end
		end
	end
	return lines
end

local function renderFromCard(cardObj: Instance, guiName: string): boolean
	local texts = collectCardTexts(cardObj)
	if #texts == 0 then return false end

	local segs = statSegments(texts)
	local statLines = translateStatLines(segs)
	local hasImplantHint = (#statLines > 0) or (guiName:find("Implant") ~= nil)

	for _, raw in ipairs(texts) do
		local u = raw:upper()

		-- 植入物箱
		local caseInfo = IMPLANT_CASES[u]
		if caseInfo then
			showCard("case:" .. u, "植入物箱", Color3.fromRGB(165, 90, 235),
				caseInfo.zh .. "  (" .. raw .. ")",
				"稀有度：" .. caseInfo.tier .. "\n\n" .. caseInfo.desc, CASE_TIER[u])
			return true
		end

		-- 植入物特效（SCAVENGER 同時是角色名與植入物名，有詞條時優先判為植入物）
		local impKey = (u == "SCAVENGER" and hasImplantHint) and "SCAVENGER_IMP" or u
		local imp = IMPLANTS[impKey]
		if imp then
			-- 主詞條（這一件的特效數值）代入效果句；其餘段落才是副詞條
			local fxValue: string? = nil
			local subs = {}
			for _, seg in ipairs(segs) do
				local v = not fxValue and seg:match(imp.pat)
				if v then
					fxValue = v
				else
					local key, n = parseSubstat(seg)
					if key and n then subs[#subs + 1] = { key = key, v = n } end
				end
			end
			local def = SPECIAL_BY_NAME[u]
			local tier = def and def.tier or table.find(TIER_ZH, imp.tier)
			local body = "階級：" .. (tier and tierPaint(tier, TIER_ZH[tier]) or imp.tier)
			if fxValue then
				local n = tonumber(fxValue) or 0
				body ..= "\n效果：" .. string.format(imp.fx, tier and tierPaint(tier, fxValue) or fxValue)
				if def then
					local best = def.least and def.lo or def.hi
					local unit = imp.range:find("%", 1, true) and "%" or ""
					local atBest = if def.least then n <= best else n >= best
					body ..= string.format("\n範圍：%d~%d%s%s%s", def.lo, def.hi, unit, def.least and "，越低越好" or "",
						paint(DIM_HEX, atBest and "  已是最好" or string.format("  最好 %d%s", best, unit)))
				else
					body ..= "\n範圍：" .. imp.range
				end
			else
				body ..= "\n效果：" .. imp.desc
			end
			local sig = {}
			if #subs > 0 then
				local known = def and ownedLineTiers(def.key, subs) or {}
				local subLines = {}
				for i, sub in ipairs(subs) do
					subLines[i] = substatLine(sub.key, sub.v, known[sub.key], tier)
					sig[i] = sub.key .. sub.v
				end
				body ..= "\n\n副詞條：\n" .. table.concat(subLines, "\n")
			end
			showCard("imp:" .. impKey .. ":" .. (fxValue or "") .. ":" .. table.concat(sig, "|"), "植入物",
				Color3.fromRGB(180, 95, 255), imp.zh .. "  (" .. raw .. ")", body, tier)
			return true
		end

		-- 槍械
		local wep = WEAPONS[u]
		if wep then
			local parts = {}
			local wepTier: number? = nil
			local wData = (WeaponsCfg and wep.cfgKey) and WeaponsCfg[wep.cfgKey] or nil
			if type(wData) == "table" then
				local cls = CLASS_ZH[wData.Class] or tostring(wData.Class or "")
				local mode = MODE_ZH[wData.Mode] or tostring(wData.Mode or "")
				wepTier = tonumber(wData.Stars)
				local stars = wepTier and tierPaint(wepTier, tostring(wepTier) .. "★") or ""
				parts[#parts + 1] = string.format("類型：%s · %s  %s", cls, mode, stars)
				local dmg = tonumber(wData.Damage)
				local pel = tonumber(wData.Pellets)
				local rpm = tonumber(wData.RPM)
				local mag = tonumber(wData.MagSize)
				local statRow = {}
				if dmg then
					if pel and pel > 1 then
						statRow[#statRow + 1] = string.format("傷害 %d×%d", dmg, pel)
					else
						statRow[#statRow + 1] = string.format("傷害 %d", dmg)
					end
				end
				if rpm then statRow[#statRow + 1] = string.format("射速 %d", rpm) end
				if mag then statRow[#statRow + 1] = string.format("彈匣 %d", mag) end
				if #statRow > 0 then parts[#parts + 1] = table.concat(statRow, "  |  ") end
			end
			if wep.powerName and wep.powerDesc then
				parts[#parts + 1] = "\n【" .. wep.powerName .. "】\n" .. wep.powerDesc
			end
			showCard("wep:" .. u, "槍械", Color3.fromRGB(220, 125, 40),
				wep.zh .. "  (" .. raw .. ")", table.concat(parts, "\n"), wepTier)
			return true
		end

		-- 角色 / 職業
		local op = OPERATORS[u]
		if op then
			local body = "定位：" .. op.role .. "\n\n" .. op.desc
			local kit = operatorKit(u)
			if #kit > 0 then
				body ..= "\n\n技能配置："
				for _, k in ipairs(kit) do
					local sk = SKILLS[k.key]
					local slotName = k.slot == "P" and "被動" or k.slot
					if sk then
						body ..= string.format("\n\n[%s] %s：%s", slotName, sk.zh, sk.desc)
					else
						body ..= string.format("\n\n[%s] %s：（尚未翻譯）", slotName, k.key)
					end
				end
			end
			showCard("op:" .. u, "角色", Color3.fromRGB(55, 145, 225),
				op.zh .. "  (" .. raw .. ")", body, operatorStars(u))
			return true
		end
	end

	-- 若卡片僅含植入物詞條（無特效名稱）也顯示翻譯
	if #statLines > 0 then
		showCard("stats:" .. table.concat(statLines, "|"), "植入物", Color3.fromRGB(180, 95, 255),
			"植入物詞條翻譯", table.concat(statLines, "\n"))
		return true
	end

	return false
end

-- 技能詳細標題格式：「RALLY  ·  ULTIMATE」「REACTOR  ·  PASSIVE, ALWAYS ON」
local function skillFromTitle(text: string): string?
	local plain = normalize(text:gsub("<[^>]->", ""))
	local head = plain:match("^(.-)%s*\194\183") or plain
	return SKILL_BY_NAME[normalize(head):upper()]
end

local function showSkill(key: string)
	local sk = SKILLS[key]
	if not sk then return end
	local info = SLOT_INFO[sk.slot] or SLOT_INFO.Q
	local body = "類型：" .. info.label
	local stats = skillStats(key, sk.slot)
	if stats then body ..= "\n" .. stats end
	body ..= "\n\n" .. sk.desc
	showCard("skill:" .. key, info.tag, info.color, sk.zh .. "  (" .. sk.name .. ")", body)
end

-- 技能樹某等級的數值字串（Per × 等級；Percent 格式換成百分比），讀不到設定回傳 nil
local function treeValue(key: string, rank: number): string?
	local skills = type(StrengthCfg) == "table" and StrengthCfg.Skills
	local d = type(skills) == "table" and skills[key]
	local per = type(d) == "table" and tonumber(d.Per)
	if not per then return nil end
	local v = per * rank
	if d.Format == "Percent" then
		return string.format("%g%%", math.floor(v * 1000 + 0.5) / 10)
	end
	return string.format("%g", math.floor(v * 100 + 0.5) / 100)
end

local function translateTreeNeed(raw: string): string
	local n = raw:match("^COSTS (%d+) POINTS? A RANK$")
	if n then return "每級花費 " .. n .. " 點" end
	return raw
end

-- info：{ key, rank, max, branch, need, now, next }（now/next 為遊戲英文原文，翻不出數值時備用）
local function showTree(info)
	local t = TREE[info.key]
	if not t then return end
	local branch = info.branch == "THE MIDDLE" and "中心" or (BRANCH_ZH[(info.branch or ""):gsub(" BRANCH$", "")] or info.branch or "")
	local lines = { "分支：" .. branch }
	local chips = { string.format("等級 %d / %d", info.rank, info.max) }
	if info.need and info.need ~= "" then chips[#chips + 1] = translateTreeNeed(info.need) end
	lines[#lines + 1] = table.concat(chips, "  |  ")
	lines[#lines + 1] = ""
	if info.rank <= 0 then
		lines[#lines + 1] = "目前：尚未學習"
	else
		local v = treeValue(info.key, info.rank)
		lines[#lines + 1] = "目前：" .. (v and string.format(t.text, v) or info.now or "")
	end
	if info.rank >= info.max then
		lines[#lines + 1] = "下一級：已滿級"
	else
		local v = treeValue(info.key, info.rank + 1)
		lines[#lines + 1] = "下一級：" .. (v and string.format(t.text, v) or info.next or "")
	end
	if info.max > 0 then
		local v = treeValue(info.key, info.max)
		if v then lines[#lines + 1] = "滿級：" .. string.format(t.text, v) end
	end
	showCard("tree:" .. info.key .. ":" .. info.rank .. ":" .. (info.need or ""), "技能樹",
		Color3.fromRGB(255, 196, 60), t.zh .. "  (" .. t.name .. ")", table.concat(lines, "\n"))
end

-- ── 6. 唯讀監聽 PlayerGui（點擊事件 + 四框 Bracket 選取偵測）──
local pg = LP:WaitForChild("PlayerGui", 10)
if not pg then return end

local WATCH_GUIS = { ZY_Menu = true, ZY_Store = true, ZY_Inspect = true }
local unloaded = false
local watchedBtns = setmetatable({}, { __mode = "k" })

local function isTrulyVisible(obj: Instance, rootGui: ScreenGui): boolean
	if not rootGui.Enabled then return false end
	local cur: Instance? = obj
	while cur and cur ~= rootGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		cur = cur.Parent
	end
	return cur == rootGui
end

local function bracketHighlighted(cardObj: GuiObject): boolean
	local b = cardObj:FindFirstChild("Bracket")
	if not (b and b:IsA("Frame") and b.Visible and b.BackgroundTransparency < 0.85) then
		return false
	end
	local col = b.BackgroundColor3
	-- 橘／金色選取四框（截圖中的選取高亮色）
	if col.R > 0.80 and col.G > 0.35 and col.B < 0.40 then
		return true
	end
	-- 或同層兄弟卡片的 Bracket 隱藏、唯獨此卡顯示（ZY_Store 樣式）
	local parent = cardObj.Parent
	if parent then
		local hiddenSib = 0
		for _, sib in ipairs(parent:GetChildren()) do
			if sib ~= cardObj and sib:IsA("GuiObject") then
				local sb = sib:FindFirstChild("Bracket")
				if sb and sb:IsA("Frame") and not sb.Visible then
					hiddenSib += 1
					if hiddenSib >= 1 then return true end
				end
			end
		end
	end
	return false
end

-- ── 星界升級面板（ZY_AstralPath）──
-- 只讀設定表的資料欄位，不呼叫遊戲函式（呼叫遊戲 closure 會讓執行緒失去建立 gethui UI 的權限）
local AstralCfg = nil
pcall(function() AstralCfg = require(RS:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Astral")) end)

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function skillZh(name: string): string
	local key = SKILL_BY_NAME[name]
	return key and SKILLS[key].zh or name
end

local function challengeZh(c: any): string
	local text = tostring(c.Text or "")
	if c.Kind == "Kills" then
		local name = text:match("with (.+)$")
		if name then return string.format("用「%s」擊殺 %s 隻殭屍", skillZh(name), commas(c.Goal)) end
	elseif c.Kind == "Feat" then
		local name = text:match("with one (.-) on EXTINCTION")
		if name then
			return string.format("滅絕難度下，單次「%s」擊殺 %s 隻殭屍，達成 %s 次", skillZh(name), commas(c.Each), commas(c.Goal))
		end
	elseif c.Kind == "Missions" then
		return "完成滅絕難度的所有任務"
	elseif c.Kind == "Wave" then
		return string.format("在 THE GAUNTLET 撐到第 %s 波", commas(c.Goal))
	end
	return text
end

-- 三張升級卡：直接讀面板上的種類與技能名稱，依左到右排序
local function astralCards(panelGui: ScreenGui): { string }
	local found = {}
	for _, frame in ipairs(panelGui:GetDescendants()) do
		if not (frame:IsA("Frame") and isTrulyVisible(frame, panelGui)) then continue end
		local kind: string? = nil
		local names = {}
		for _, lbl in ipairs(frame:GetChildren()) do
			if lbl:IsA("TextLabel") and lbl.Visible then
				local t = normalize(lbl.Text):upper()
				if t:find(" UPGRADE$") or t:find("^NEW ") then
					kind = t
				else
					names[#names + 1] = t
				end
			end
		end
		if kind then found[#found + 1] = { x = frame.AbsolutePosition.X, kind = kind, names = names } end
	end
	table.sort(found, function(a, b) return a.x < b.x end)

	local lines = {}
	for _, card_ in ipairs(found) do
		local kind = card_.kind
		local upgrade = kind:find(" UPGRADE$") ~= nil
		local head
		if upgrade then
			local slot = kind:match("^(%S+)")
			head = "熟練 20 · " .. (slot == "PASSIVE" and "被動" or slot) .. " 升級"
		elseif kind:find("LOOK") then
			local newWhat = kind:find("NEW G") and "新道具 [G]＋" or kind:find("ULTIMATE") and "新終極技＋" or ""
			head = "星界 · " .. newWhat .. "新外觀"
		elseif kind == "NEW ULTIMATE" then
			head = "熟練 40 · 新終極技"
		else
			head = "星界 · " .. kind
		end
		lines[#lines + 1] = "【" .. head .. "】"
		for _, name in ipairs(card_.names) do
			local key = SKILL_BY_NAME[name]
			if key then
				if upgrade and SKILLS[key .. "20"] then key = key .. "20" end
				local sk = SKILLS[key]
				lines[#lines + 1] = string.format("[%s] %s：%s", sk.slot == "P" and "被動" or sk.slot, sk.zh, sk.desc)
				break
			end
		end
		lines[#lines + 1] = ""
	end
	return lines
end

local MissionsCfg, MasteryCfg = nil, nil
pcall(function() MissionsCfg = require(RS.Shared.Config:WaitForChild("Missions")) end)
pcall(function() MasteryCfg = require(RS.Shared.Config:WaitForChild("Mastery")) end)

local function jsonAttr(name: string): any
	local ok, decoded = pcall(function()
		return game:GetService("HttpService"):JSONDecode(LP:GetAttribute(name) or "{}")
	end)
	return ok and type(decoded) == "table" and decoded or {}
end

local MISSION_KIND_ZH: { [string]: string } = {
	["DAILY BOSS"] = "每日首領",
	["WAVE DEFENSE"] = "波次防守",
	["DEMOLITION"] = "爆破",
	["ESCAPE"] = "撤離逃脫",
}

-- 「全部任務」的清單：篩選條件與遊戲 Astral.missions() 相同（這裡自己算，不呼叫遊戲函式）
local function requiredMissions(): { { id: string, name: string } }
	local list = {}
	if type(MissionsCfg) ~= "table" then return list end
	for id, m in pairs(MissionsCfg) do
		if type(m) == "table" and not (m.Off or m.Raid or m.Trials or m.Climb or m.Conquest or m.Tutorial) then
			local name = tostring(m.Name or id)
			local kind = tostring(m.Kind or "")
			if kind ~= "" then name = string.format("%s（%s）", name, MISSION_KIND_ZH[kind] or kind) end
			list[#list + 1] = { id = id, name = name }
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

local function missionLines(beaten: any): { string }
	local missing, cleared = {}, {}
	for _, m in ipairs(requiredMissions()) do
		local bucket = beaten[m.id] and cleared or missing
		bucket[#bucket + 1] = m.name
	end
	local lines = {}
	if #missing > 0 then lines[#lines + 1] = "　　還缺：" .. table.concat(missing, "、") end
	if #cleared > 0 then lines[#lines + 1] = "　　已通關：" .. table.concat(cleared, "、") end
	return lines
end

-- 熟練等級：由累積經驗換算（公式同遊戲 Mastery.total，星數決定經驗倍率）
local function masteryLevel(opKey: string, xp: number): number?
	local m = MasteryCfg
	if type(m) ~= "table" or not (m.Base and m.Step and m.Max) then return nil end
	local share = type(m.Share) == "table" and m.Share[operatorStars(opKey) or 0] or 1
	local level = 1
	while level < m.Max and math.round((m.Base * level + m.Step * level * (level - 1) / 2) * share) <= xp do
		level += 1
	end
	return level
end

-- 所有可星界升級角色的進度總表：一眼看出各自還差什麼
local function astralOverview(): { string }
	local path = type(AstralCfg) == "table" and AstralCfg.Path
	if type(path) ~= "table" then return {} end
	local names = {}
	for name in pairs(path.Own) do names[#names + 1] = name end
	table.sort(names)

	local masteries = jsonAttr("Masteries")
	local lines = { "", "【全部星界角色進度】" }
	for _, name in ipairs(names) do
		local op = OPERATORS[name:upper()]
		local state = jsonAttr("AstralPath" .. name)
		local done = type(state.d) == "table" and state.d or {}
		local rows = table.clone(path.Own[name])
		for _, c in ipairs(path.Shared) do rows[#rows + 1] = c end

		local finished, current = 0, nil
		for _, c in ipairs(rows) do
			if done[c.Key] then
				finished += 1
			elseif not current then
				current = c
			end
		end

		local level = masteryLevel(name:upper(), tonumber(masteries[name]) or 0)
		local status
		if not current then
			status = "全部完成"
		elseif level and level < path.Mastery then
			status = string.format("熟練 %d / %d，還不能開始", level, path.Mastery)
		elseif current.Kind == "Missions" then
			local beaten = type(state.b) == "table" and state.b or {}
			local missing = {}
			for _, m in ipairs(requiredMissions()) do
				if not beaten[m.id] then missing[#missing + 1] = m.name end
			end
			status = string.format("%d/%d，缺任務：%s", finished, #rows, table.concat(missing, "、"))
		else
			status = string.format("%d/%d，進行中：%s", finished, #rows, challengeZh(current))
		end
		lines[#lines + 1] = string.format("• %s：%s", op and op.zh or name, status)
	end
	return lines
end

local function astralChallenges(opKey: string): { string }
	local path = type(AstralCfg) == "table" and AstralCfg.Path
	if type(path) ~= "table" then return {} end
	local own, className = nil, nil
	for name, list in pairs(path.Own) do
		if name:upper() == opKey then own, className = list, name end
	end
	if not own then return {} end

	local state = jsonAttr("AstralPath" .. className)
	local progress = type(state.p) == "table" and state.p or {}
	local done = type(state.d) == "table" and state.d or {}

	local rows = table.clone(own)
	for _, c in ipairs(path.Shared) do rows[#rows + 1] = c end

	local finished, lines, currentShown = 0, {}, false
	for i, c in ipairs(rows) do
		local mark
		if done[c.Key] then
			finished += 1
			mark = "已完成"
		elseif not currentShown then
			currentShown = true
			mark = "進行中"
			if c.Goal then mark ..= string.format(" %s / %s", commas(tonumber(progress[c.Key]) or 0), commas(c.Goal)) end
		else
			mark = "未解鎖"
		end
		lines[#lines + 1] = string.format("• %d. %s（%s）", i, challengeZh(c), mark)
		if c.Kind == "Missions" and not done[c.Key] then
			for _, l in ipairs(missionLines(type(state.b) == "table" and state.b or {})) do
				lines[#lines + 1] = l
			end
		end
	end
	table.insert(lines, 1, string.format("【以 %s 完成全部挑戰  %d / %d】", OPERATORS[opKey].zh, finished, #rows))
	return lines
end

-- 回傳面板是否開啟中
local function scanAstral(): boolean
	local panelGui = pg:FindFirstChild("ZY_AstralPath")
	if not (panelGui and panelGui:IsA("ScreenGui") and panelGui.Enabled) then return false end

	local opKey: string? = nil
	for _, d in ipairs(panelGui:GetDescendants()) do
		if d:IsA("TextLabel") then
			local word = d.Text:match("^MAKE (%u+) ")
			if word and OPERATORS[word] then
				opKey = word
				break
			end
			if OPERATORS[d.Text] then opKey = d.Text end
		end
	end
	if not opKey then return true end

	local lines = {}
	if type(AstralCfg) == "table" and tonumber(AstralCfg.Damage) and tonumber(AstralCfg.Health) then
		lines[#lines + 1] = string.format("傷害 +%d%%  |  生命 +%d%%",
			math.round(AstralCfg.Damage * 100), math.round(AstralCfg.Health * 100))
		local need = type(AstralCfg.Path) == "table" and AstralCfg.Path.Mastery
		if need then lines[#lines + 1] = string.format("條件：角色熟練度 %d 後開始挑戰", need) end
	end
	for _, l in ipairs(astralCards(panelGui)) do lines[#lines + 1] = l end
	for _, l in ipairs(astralChallenges(opKey)) do lines[#lines + 1] = l end
	for _, l in ipairs(astralOverview()) do lines[#lines + 1] = l end

	showCard("astral:" .. opKey, "星界", Color3.fromRGB(49, 220, 203),
		OPERATORS[opKey].zh .. " 星界升級  (" .. opKey .. " ASTRAL)", table.concat(lines, "\n"), operatorStars(opKey))
	return true
end

-- 技能卡顯示中時，鎖住目前高亮的那張卡，不讓掃描立刻切回角色卡；換選其他卡才解鎖
local skillPinned = false
local pinnedScanObj: Instance? = nil
local lastScanObj: Instance? = nil

local function hookButton(btn: Instance, guiName: string)
	if unloaded or watchedBtns[btn] or not btn:IsA("GuiButton") then return end
	watchedBtns[btn] = true
	conns[#conns + 1] = btn.Activated:Connect(function()
		if unloaded then return end
		local ok, shown = pcall(renderFromCard, btn, guiName)
		if ok and shown then skillPinned = false end
	end)
end

-- 技能格（含 PASSIVE 標籤的按鈕）所在面板；面板的直屬 TextLabel 中有技能詳細標題
local kitPanels: { [Instance]: { Instance } } = setmetatable({}, { __mode = "k" })
local kitPanelsAt: { [Instance]: number } = setmetatable({}, { __mode = "k" })
local lastDetail: { [Instance]: string } = setmetatable({}, { __mode = "k" })

local function getKitPanels(g: Instance, now: number): { Instance }
	local list = kitPanels[g]
	if list and now - (kitPanelsAt[g] or 0) < 3 then return list end
	list = {}
	local seen = {}
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text == "PASSIVE" then
			local btn = d.Parent
			local panel = btn and btn:IsA("GuiButton") and btn.Parent
			if panel and not seen[panel] then
				seen[panel] = true
				list[#list + 1] = panel
			end
		end
	end
	kitPanels[g] = list
	kitPanelsAt[g] = now
	return list
end

-- 健身房技能樹說明面板：含「RANK x / y」標籤的 Frame；回傳 (面板可見, 是否新顯示)
local treePanel: Instance? = nil
local treePanelAt = 0
local lastTreeSig = ""

local function findTreePanel(gym: Instance, now: number): Instance?
	if treePanel and treePanel.Parent and treePanel:IsDescendantOf(gym) then return treePanel end
	if now - treePanelAt < 2 then return nil end
	treePanelAt = now
	treePanel = nil
	for _, d in ipairs(gym:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text:match("^RANK %d+ / %d+$") then
			treePanel = d.Parent
			break
		end
	end
	return treePanel
end

local function scanTree(now: number): (boolean, boolean)
	local gym = pg:FindFirstChild("ZY_Gym")
	if not (gym and gym:IsA("ScreenGui") and gym.Enabled) then return false, false end
	local panel = findTreePanel(gym, now)
	if not (panel and isTrulyVisible(panel, gym)) then return false, false end

	local info = { rank = 0, max = 0 }
	for _, lbl in ipairs(panel:GetChildren()) do
		if lbl:IsA("TextLabel") and lbl.Visible then
			local tx = normalize(lbl.Text)
			local r, m = tx:match("^RANK (%d+) / (%d+)$")
			if r then
				info.rank, info.max = tonumber(r), tonumber(m)
			elseif TREE_BY_NAME[tx] then
				info.key = TREE_BY_NAME[tx]
			elseif PARAGON_BY_NAME[tx] then
				info.paragonKey = PARAGON_BY_NAME[tx]
			elseif tx:find(" BRANCH$") or tx == "THE MIDDLE" then
				info.branch = tx
			elseif tx:find("^NOW: ") then
				info.now = tx:sub(6)
			elseif tx:find("^NEXT: ") then
				info.next = tx:sub(7)
			elseif tx ~= "NOT LEARNED YET" and tx ~= "MAXED OUT" and tx ~= "" then
				info.need = tx
			end
		end
	end
	if info.paragonKey then
		local p = PARAGON[info.paragonKey]
		local sig = "paragon:" .. info.paragonKey .. "|" .. info.rank .. "|" .. (info.now or "")
		if sig == lastTreeSig then return true, false end
		lastTreeSig = sig
		local lines = {
			"系統：巔峰（Paragon）",
			string.format("階級 %d", info.rank),
			"",
			p.desc,
		}
		if info.now and info.now ~= "" then lines[#lines + 1] = "目前：" .. info.now end
		if info.next and info.next ~= "" then lines[#lines + 1] = "下一級：" .. info.next end
		showCard(sig, "巔峰", Color3.fromRGB(186, 112, 255), p.zh .. "  (" .. p.name .. ")", table.concat(lines, "\n"))
		skillPinned = true
		pinnedScanObj = lastScanObj
		return true, true
	end
	if not info.key then return true, false end
	local sig = info.key .. "|" .. info.rank .. "|" .. (info.need or "")
	if sig == lastTreeSig then return true, false end
	lastTreeSig = sig
	showTree(info)
	skillPinned = true
	pinnedScanObj = lastScanObj
	return true, true
end

-- 詳細標題有變化且是技能時顯示技能卡；回傳是否顯示
local function scanKitDetail(g: Instance, now: number): boolean
	for _, panel in ipairs(getKitPanels(g, now)) do
		if panel.Parent and isTrulyVisible(panel, g) then
			local panelText = ""
			for _, lbl in ipairs(panel:GetChildren()) do
				if lbl:IsA("TextLabel") and lbl.Visible and not lbl.Text:find("\194\183", 1, true) then
					panelText ..= " " .. lbl.Text
				end
			end
			for _, lbl in ipairs(panel:GetChildren()) do
				if lbl:IsA("TextLabel") and lbl.Visible and lbl.Text:find("\194\183", 1, true) then
					local text = lbl.Text
					local sig = text .. "|" .. panelText
					if lastDetail[lbl] ~= sig then
						lastDetail[lbl] = sig
						local key = skillFromTitle(text)
						if key then
							-- 若該技能有 Mastery 20 升級版且面板描述吻合，改顯示升級版
							local m20 = key .. "20"
							if SKILLS[m20] and type(AbilitiesCfg) == "table" and type(AbilitiesCfg[m20]) == "table" then
								local d20 = AbilitiesCfg[m20].Desc
								if type(d20) == "string" and #d20 >= 24 and panelText:find(d20:sub(1, 24), 1, true) then
									key = m20
								elseif key == "SonicBoom" and panelText:find("rolls back", 1, true) then
									key = m20
								end
							end
							showSkill(key)
							skillPinned = true
							pinnedScanObj = lastScanObj
							return true
						end
					end
				end
			end
		end
	end
	return false
end

-- 每個選單 GUI 內含 Bracket 的卡片清單（依 GetDescendants 順序，Bracket 增減時才重建）
local bracketCache = setmetatable({}, { __mode = "k" })

local function getBracketCards(g: Instance): { GuiObject }
	local list = bracketCache[g]
	if list then return list end
	list = {}
	local seen = {}
	for _, d in ipairs(g:GetDescendants()) do
		local p = d.Parent
		if d.Name == "Bracket" and p and p:IsA("GuiObject") and not seen[p] then
			seen[p] = true
			list[#list + 1] = p
		end
	end
	bracketCache[g] = list
	return list
end

local function watchGui(g: Instance)
	local guiName = g.Name
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("GuiButton") then hookButton(d, guiName) end
	end
	conns[#conns + 1] = g.DescendantAdded:Connect(function(d)
		if d:IsA("GuiButton") then hookButton(d, guiName) end
		if d.Name == "Bracket" then bracketCache[g] = nil end
	end)
	conns[#conns + 1] = g.DescendantRemoving:Connect(function(d)
		if d.Name == "Bracket" then bracketCache[g] = nil end
	end)
end

for guiName in pairs(WATCH_GUIS) do
	local g = pg:FindFirstChild(guiName)
	if g then watchGui(g) end
end
conns[#conns + 1] = pg.ChildAdded:Connect(function(ch)
	if WATCH_GUIS[ch.Name] then watchGui(ch) end
end)

-- 定期掃描開啟中的選單：偵測四框高亮選取項；選單全部關閉時自動隱藏彈窗
local nextScan = 0
local astralOpen = false
conns[#conns + 1] = RunSvc.Heartbeat:Connect(function()
	if unloaded then return end
	local now = os.clock()
	if now < nextScan then return end
	nextScan = now + 0.2

	-- 星界面板蓋在商店上層，開啟時優先顯示；關閉後收起，讓下面的掃描重新決定內容
	if scanAstral() then
		astralOpen = true
		return
	elseif astralOpen then
		astralOpen = false
		card.Visible = false
		currentKey = nil
		manualHiddenKey = nil
		skillPinned = false
		pinnedScanObj = nil
	end

	local treeOpen, treeShown = scanTree(now)
	if treeShown then return end

	local anyMenuOpen = treeOpen
	for guiName in pairs(WATCH_GUIS) do
		local g = pg:FindFirstChild(guiName)
		if g and g:IsA("ScreenGui") and g.Enabled then
			for _, top in ipairs(g:GetChildren()) do
				if top:IsA("GuiObject") and top.Visible then
					anyMenuOpen = true
					break
				end
			end
		end
		if anyMenuOpen then break end
	end

	if not anyMenuOpen then
		if card.Visible then card.Visible = false end
		currentKey = nil
		manualHiddenKey = nil
		skillPinned = false
		pinnedScanObj = nil
		lastTreeSig = ""
		return
	end

	for guiName in pairs(WATCH_GUIS) do
		local g = pg:FindFirstChild(guiName)
		if g and g:IsA("ScreenGui") and g.Enabled and scanKitDetail(g, now) then return end
	end

	for guiName in pairs(WATCH_GUIS) do
		local g = pg:FindFirstChild(guiName)
		if g and g:IsA("ScreenGui") and g.Enabled then
			for _, d in ipairs(getBracketCards(g)) do
				if d.Parent and isTrulyVisible(d, g) and bracketHighlighted(d) then
					if skillPinned then
						if pinnedScanObj == nil then pinnedScanObj = d end
						if d == pinnedScanObj then return end
					end
					if renderFromCard(d, guiName) then
						skillPinned = false
						lastScanObj = d
						return
					end
				end
			end
		end
	end
end)

env._ZOZhTW = {
	Gui = gui,
	Unload = function()
		if unloaded then return end
		unloaded = true
		for _, c in ipairs(conns) do
			pcall(function() c:Disconnect() end)
		end
		table.clear(conns)
		pcall(function() gui:Destroy() end)
		env._ZOZhTW = nil
	end,
}
