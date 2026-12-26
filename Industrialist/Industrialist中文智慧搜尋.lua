-- Industrialist 中文智慧搜尋系統 (v1.2 適配版)
-- 同時支援：配方書 (Recipes)、背包 (Inventory) 與 研究 (Research)
-- 支援功能：
--   1. 中文搜尋：自動讀取 Roblox 內建譯文 (LocalizedText) + 英文原名 + 常用簡繁互通
--   2. 注音忘切英打容錯：支援標準大千注音鍵盤碼（如 su3cl3 -> 你好、wj/62u/4 -> 銅錠、wu,3 -> 鐵），並同時匹配原始英文
--   3. 精準搜尋：支援 "關鍵字" / 「關鍵字」 / =關鍵字 / !關鍵字
--   4. 廣泛搜尋：支援 銅|鐵 / 銅，鐵 / 銅或鐵 / 銅 鐵 / *萬用字元 / ?模糊字 / UTF-8 拆字子序列匹配
--   5. 關聯式搜尋：基於遊戲實際配方圖 (Buildings.*.Shop.recipes)
--      - >關鍵字 / 用:關鍵字 / 產物:關鍵字  -> 找使用該物品製作的下游產物
--      - <關鍵字 / 做:關鍵字 / 原料:關鍵字  -> 找能合成該物品的上游原料
--      - @關鍵字 / 機器:關鍵字              -> 找該機器可製作/消耗的物品
--      - ~關鍵字 / 關聯:關鍵字              -> 雙向全關聯（自身 + 上下游 + 機器）
--   6. 自動規則匹配：無需強制記語法，依輸入內容自動選擇最佳規則（精準優先 → 包含/注音英打 → 廣泛拆字 → 關聯擴展）

local INDUSTRIALIST_GAME_ID = 3448264866
if game.GameId ~= INDUSTRIALIST_GAME_ID then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
local STATE_KEY = "__IndustrialistSmartChineseSearch"

local env = (type(getgenv) == "function" and getgenv()) or _G
if env[STATE_KEY] and type(env[STATE_KEY].Cleanup) == "function" then
	pcall(env[STATE_KEY].Cleanup)
end

local State = {
	Running = true,
	Connections = {},
	Badges = {},
	SavedRecipeSortOrder = nil,
	SavedResearchSearch = nil,
}
env[STATE_KEY] = State

local function addConn(conn)
	table.insert(State.Connections, conn)
	return conn
end

-- ═══════════════════════════════════════════════
-- 1. 簡繁正規化與 UTF-8 工具
-- ═══════════════════════════════════════════════

local S2T_MAP = {
	["铁"] = "鐵", ["铜"] = "銅", ["铝"] = "鋁", ["钢"] = "鋼", ["锭"] = "錠",
	["线"] = "線", ["钻"] = "鑽", ["炉"] = "爐", ["机"] = "機", ["电"] = "電",
	["储"] = "儲", ["矿"] = "礦", ["气"] = "氣", ["胶"] = "膠", ["砖"] = "磚",
	["铸"] = "鑄", ["压"] = "壓", ["炼"] = "煉", ["阀"] = "閥", ["转"] = "轉",
	["轮"] = "輪", ["涡"] = "渦", ["风"] = "風", ["阳"] = "陽", ["齿"] = "齒",
	["轴"] = "軸", ["壳"] = "殼", ["残"] = "殘", ["浓"] = "濃", ["缩"] = "縮",
	["盐"] = "鹽", ["结"] = "結", ["制"] = "製", ["黄"] = "黃", ["银"] = "銀",
	["铅"] = "鉛", ["锌"] = "鋅", ["硅"] = "矽", ["氢"] = "氫", ["氩"] = "氬",
	["锂"] = "鋰", ["离"] = "離", ["猫"] = "貓", ["价"] = "價", ["块"] = "塊",
	["粘"] = "黏", ["坚"] = "堅", ["硬"] = "硬", ["塑"] = "塑", ["轻"] = "輕",
	["重"] = "重", ["热"] = "熱", ["冷"] = "冷", ["蒸"] = "蒸", ["汽"] = "汽",
	["发"] = "發", ["动"] = "動", ["变"] = "變", ["输"] = "輸", ["送"] = "送",
	["带"] = "帶", ["分"] = "分", ["拣"] = "揀", ["滤"] = "濾", ["净"] = "淨",
	["化"] = "化", ["烧"] = "燒", ["窑"] = "窯", ["厂"] = "廠", ["装"] = "裝",
	["配"] = "配", ["方"] = "方", ["书"] = "書", ["搜"] = "搜", ["寻"] = "尋",
	["产"] = "產", ["关"] = "關", ["联"] = "聯", ["广"] = "廣", ["泛"] = "泛",
	["精"] = "精", ["准"] = "準", ["药"] = "藥", ["浆"] = "漿", ["尘"] = "塵",
	["废"] = "廢", ["弃"] = "棄", ["处"] = "處", ["理"] = "理", ["设"] = "設",
	["备"] = "備", ["传"] = "傳", ["感"] = "感", ["逻"] = "邏", ["辑"] = "輯",
	["门"] = "門", ["灯"] = "燈", ["饰"] = "飾", ["标"] = "標", ["牌"] = "牌",
	["车"] = "車", ["库"] = "庫", ["货"] = "貨", ["站"] = "站", ["桥"] = "橋",
	["长"] = "長", ["弯"] = "彎", ["头"] = "頭", ["节"] = "節", ["锈"] = "鏽",
	["闸"] = "閘", ["控"] = "控", ["器"] = "器", ["旁"] = "旁",
	["换"] = "換", ["穿"] = "穿", ["透"] = "透", ["仓"] = "倉", ["箱"] = "箱",
	["桶"] = "桶", ["泵"] = "泵", ["井"] = "井", ["塔"] = "塔", ["池"] = "池",
}

local function toUtf8Chars(str)
	local chars = {}
	for _, code in utf8.codes(str) do
		table.insert(chars, utf8.char(code))
	end
	return chars
end

local function normalizeText(raw)
	if type(raw) ~= "string" then
		return ""
	end
	local trimmed = raw:gsub("^%s+", ""):gsub("%s+$", "")
	if trimmed == "" then
		return ""
	end
	local lower = string.lower(trimmed)
	local out = {}
	for _, code in utf8.codes(lower) do
		local ch = utf8.char(code)
		table.insert(out, S2T_MAP[ch] or ch)
	end
	return table.concat(out)
end

local function compactText(norm)
	return (norm:gsub("[%s_%-%.,/\\]+", ""))
end

-- 判斷 needle 是否為 haystack 的 UTF-8 字元子序列（例如「鋁粉」匹配「氧化鋁粉末」）
local function isSubsequence(needleCompact, haystackCompact)
	if needleCompact == "" then
		return false
	end
	local nChars = toUtf8Chars(needleCompact)
	local hChars = toUtf8Chars(haystackCompact)
	if #nChars > #hChars then
		return false
	end
	local ni = 1
	for hi = 1, #hChars do
		if hChars[hi] == nChars[ni] then
			ni = ni + 1
			if ni > #nChars then
				return true
			end
		end
	end
	return false
end

-- 將含 * 的萬用字元轉換為 Lua pattern
local function wildcardMatch(patternStr, targetStr)
	local escaped = patternStr:gsub("([%(%)%.%%%+%-%?%[%]%^%$])", "%%%1")
	escaped = escaped:gsub("%*", ".*")
	return targetStr:find("^" .. escaped .. "$") ~= nil or targetStr:find(escaped) ~= nil
end

-- ═══════════════════════════════════════════════
-- 1.5 標準大千注音鍵盤碼對照表（忘切輸入法英打容錯，如 你好 -> su3cl3）
-- 涵蓋遊戲內全部 301 個中文字及常用字，含聲調與自動去聲調雙層比對
-- ═══════════════════════════════════════════════

local CHAR_TO_ZHUYIN: { [string]: string } = {
	-- 常用示例與工業補充字
	["你"] = "su3", ["好"] = "cl3", ["我"] = "ji3", ["是"] = "g4", ["有"] = "u.3",
	["閥"] = "z86", ["閘"] = "586", ["儲"] = "tj3", ["罐"] = "ej04", ["門"] = "ap6",
	["牆"] = "fu;6", ["橋"] = "ful6", ["旁"] = "q;6", ["換"] = "cj04", ["穿"] = "tj0",
	["透"] = "w.4", ["桶"] = "wj/3", ["井"] = "ru/3", ["塔"] = "w83", ["標"] = "1ul",
	["感"] = "e03", ["備"] = "1o4", ["設"] = "gk4", ["廢"] = "zo4", ["棄"] = "fu4",
	["傳"] = "tj06", ["送"] = "nj/4", ["輸"] = "gj", ["帶"] = "294", ["揀"] = "ru03",
	-- 遊戲內 301 個實際中文字（完整覆蓋）
	["丁"] = "2u/", ["三"] = "n0", ["下"] = "vu84", ["不"] = "1j4", ["中"] = "5j/",
	["乙"] = "u3", ["了"] = "xk7", ["二"] = "-4", ["低"] = "2u", ["倉"] = "h;",
	["傾"] = "fu/", ["價"] = "ru84", ["充"] = "tj/", ["光"] = "ej;", ["入"] = "bj4",
	["具"] = "rm4", ["凝"] = "su/6", ["分"] = "zp", ["切"] = "f,", ["制"] = "54",
	["副"] = "zj4", ["割"] = "ek", ["力"] = "xu4", ["加"] = "ru8", ["劣"] = "xu,4",
	["動"] = "2j/4", ["化"] = "cj84", ["半"] = "104", ["卡"] = "d83", ["原"] = "m06",
	["受"] = "g.4", ["可"] = "dk3", ["合"] = "ck6", ["名"] = "au/6", ["咪"] = "au",
	["器"] = "fu4", ["四"] = "n4", ["圈"] = "fm0", ["土"] = "wj3", ["在"] = "y94",
	["地"] = "2u4", ["型"] = "vu/6", ["基"] = "ru", ["堅"] = "ru0", ["場"] = "t;3",
	["塊"] = "dj94", ["塑"] = "nj4", ["墨"] = "ai4", ["壓"] = "u8", ["壤"] = "b;3",
	["外"] = "j94", ["大"] = "284", ["天"] = "wu0", ["太"] = "w94", ["始"] = "g3",
	["子"] = "y3", ["實"] = "g6", ["導"] = "2l3", ["尾"] = "jo3", ["層"] = "h/6",
	["屬"] = "gj3", ["岩"] = "u06", ["工"] = "e/", ["已"] = "u3", ["常"] = "t;6",
	["幟"] = "54", ["庫"] = "dj4", ["廉"] = "xu06", ["張"] = "5;", ["強"] = "fu;6",
	["彎"] = "j0", ["微"] = "jo6", ["態"] = "w94", ["手"] = "g.3", ["拉"] = "x8",
	["持"] = "t6", ["按"] = "04", ["捲"] = "rm03", ["排"] = "q96", ["接"] = "ru,",
	["控"] = "dj/4", ["搖"] = "ul6", ["料"] = "xul4", ["斜"] = "vu,6", ["新"] = "vup",
	["旗"] = "fu6", ["時"] = "g6", ["晶"] = "ru/", ["曲"] = "fm3", ["木"] = "aj4",
	["未"] = "jo4", ["末"] = "ai4", ["板"] = "103", ["柄"] = "1u/3", ["染"] = "b03",
	["柴"] = "t96", ["核"] = "ck6", ["格"] = "ek6", ["桿"] = "e03", ["梅"] = "ao6",
	["械"] = "vu,4", ["棒"] = "1;4", ["椅"] = "u3", ["極"] = "ru6", ["樹"] = "gj4",
	["機"] = "ru", ["橡"] = "vu;4", ["正"] = "5/4", ["殘"] = "h06", ["段"] = "2j04",
	["殼"] = "dk6", ["氟"] = "zj6", ["氣"] = "fu4", ["氦"] = "c94", ["氧"] = "u;3",
	["氨"] = "0", ["氫"] = "fu/", ["氬"] = "u83", ["氮"] = "204", ["氯"] = "xm4",
	["水"] = "gjo3", ["池"] = "t6", ["污"] = "j", ["汽"] = "fu4", ["沃"] = "ji4",
	["沙"] = "g8", ["油"] = "u.6", ["泥"] = "su6", ["泵"] = "1/4", ["流"] = "xu.6",
	["消"] = "vul", ["液"] = "u,4", ["深"] = "gp", ["混"] = "cjp4", ["淺"] = "fu03",
	["渣"] = "58", ["渦"] = "ji", ["準"] = "5jp3", ["溶"] = "bj/6", ["滾"] = "ejp3",
	["濃"] = "sj/6", ["濕"] = "g", ["濾"] = "xm4", ["火"] = "cji3", ["灰"] = "cjo",
	["炭"] = "w04", ["炸"] = "584", ["烷"] = "j06", ["無"] = "j6", ["焦"] = "rul",
	["然"] = "b06", ["煤"] = "ao6", ["熔"] = "bj/6", ["燃"] = "b06", ["燈"] = "2/",
	["爐"] = "xj6", ["片"] = "qu04", ["物"] = "j4", ["特"] = "wk4", ["狀"] = "5j;4",
	["玩"] = "j06", ["玻"] = "1i", ["球"] = "fu.6", ["理"] = "xu3", ["璃"] = "xu6",
	["瓶"] = "qu/6", ["生"] = "g/", ["產"] = "t03", ["甲"] = "ru83", ["留"] = "xu.6",
	["略"] = "xm,4", ["發"] = "z8", ["的"] = "2k7", ["盒"] = "ck6", ["盡"] = "rup4",
	["短"] = "2j03", ["石"] = "g6", ["矽"] = "vu4", ["研"] = "u06", ["硝"] = "vul",
	["硫"] = "xu.6", ["硬"] = "u/4", ["硼"] = "q/6", ["碎"] = "njo4", ["碳"] = "w04",
	["磁"] = "h6", ["磚"] = "5j0", ["磷"] = "xup6", ["磺"] = "cj;6", ["礦"] = "dj;4",
	["禮"] = "xu3", ["稱"] = "t/", ["究"] = "ru.4", ["站"] = "504", ["管"] = "ej03",
	["箱"] = "vu;", ["粉"] = "zp3", ["粒"] = "xu4", ["粗"] = "hj", ["粘"] = "su06",
	["精"] = "ru/", ["糕"] = "el", ["純"] = "tjp6", ["紙"] = "53", ["紫"] = "y3",
	["組"] = "yj3", ["結"] = "ru,6", ["絕"] = "rm,6", ["經"] = "ru/", ["線"] = "vu04",
	["緣"] = "m06", ["縮"] = "nji", ["耗"] = "cl4", ["聚"] = "rm4", ["肥"] = "zo6",
	["胎"] = "w9", ["能"] = "s/6", ["膠"] = "rul", ["色"] = "nk4", ["蒸"] = "5/",
	["藥"] = "ul4", ["處"] = "tj3", ["蛋"] = "204", ["蝕"] = "g6", ["融"] = "bj/6",
	["裂"] = "xu,4", ["裝"] = "5j;", ["製"] = "54", ["話"] = "cj84", ["誌"] = "54",
	["說"] = "gji", ["變"] = "1u04", ["貓"] = "al", ["質"] = "56", ["蹤"] = "yj/",
	["車"] = "tk", ["軸"] = "5.6", ["載"] = "y94", ["輕"] = "fu/", ["輪"] = "xjp6",
	["輯"] = "ru6", ["轉"] = "5j03", ["農"] = "sj/6", ["追"] = "5jo", ["速"] = "nj4",
	["連"] = "xu06", ["過"] = "eji4", ["道"] = "2l4", ["達"] = "286", ["邏"] = "xji6",
	["酯"] = "53", ["酸"] = "nj0", ["醇"] = "tjp6", ["醋"] = "hj4", ["重"] = "5j/4",
	["金"] = "rup", ["釘"] = "2u/", ["鈉"] = "s84", ["鈽"] = "1j4", ["鈾"] = "u.6",
	["鉛"] = "fu0", ["銅"] = "wj/6", ["鋁"] = "xm3", ["鋅"] = "vup", ["鋯"] = "el4",
	["鋰"] = "xu3", ["鋼"] = "e;", ["錠"] = "2u/4", ["鍍"] = "2j4", ["鎢"] = "j",
	["鏽"] = "vu.4", ["鐵"] = "wu,3", ["鑄"] = "5j4", ["鑽"] = "yj04", ["長"] = "t;6",
	["間"] = "ru0", ["陽"] = "u;6", ["離"] = "xu6", ["電"] = "2u04", ["非"] = "zo",
	["面"] = "au04", ["頁"] = "u,4", ["頭"] = "w.6", ["顆"] = "dk", ["風"] = "z/",
	["食"] = "g6", ["飾"] = "g4", ["餾"] = "xu.4", ["馬"] = "a83", ["骯"] = ";",
	["髒"] = "y;", ["體"] = "wu3", ["高"] = "el", ["鹵"] = "xj3", ["鹽"] = "u06",
	["黃"] = "cj;6", ["黏"] = "su06", ["黑"] = "co",
}

local function stripZhuyinTones(keys: string): string
	return (keys:gsub("[3467]", ""))
end

-- 將中文字串轉換為標準大千注音鍵碼（含聲調、無聲調、首碼）
local function buildZhuyinKeys(text: string): (string, string, string)
	local fullParts = {}
	local noToneParts = {}
	local initialParts = {}
	local hasAnyZhuyin = false

	for _, code in utf8.codes(text) do
		local ch = utf8.char(code)
		local mapped = CHAR_TO_ZHUYIN[S2T_MAP[ch] or ch] or CHAR_TO_ZHUYIN[ch]
		if mapped then
			hasAnyZhuyin = true
			table.insert(fullParts, mapped)
			local nt = stripZhuyinTones(mapped)
			table.insert(noToneParts, nt)
			if #nt > 0 then
				table.insert(initialParts, nt:sub(1, 1))
			end
		elseif code >= 32 and code <= 126 then
			-- 保留數字或英文字母（例如 24 卡拉特黃金 -> 24d83...）
			local lowerCh = string.lower(ch)
			if lowerCh ~= " " then
				table.insert(fullParts, lowerCh)
				table.insert(noToneParts, lowerCh)
			end
		end
	end

	if not hasAnyZhuyin then
		return "", "", ""
	end
	return table.concat(fullParts), table.concat(noToneParts), table.concat(initialParts)
end

-- 判斷輸入是否可能為注音英打（ASCII 可見字元，不含中文）
local function isAsciiQuery(str: string): boolean
	if str == "" then
		return false
	end
	return str:match("^[%g%s]+$") ~= nil
end

-- ═══════════════════════════════════════════════
-- 2. 建立遊戲配方關聯圖（Ingredients / Production / Machines）
-- ═══════════════════════════════════════════════

local RecipeGraph = {
	Built = false,
	-- itemDisplayNameLower -> { uses = { [targetItemLower] = true }, sources = { [srcItemLower] = true }, machines = { [machineNameLower] = true } }
	Items = {},
	-- machineNameLower -> { items = { [itemLower] = true }, displayNames = { ... } }
	Machines = {},
}

local function ensureGraphItem(key)
	if not RecipeGraph.Items[key] then
		RecipeGraph.Items[key] = {
			uses = {},
			sources = {},
			machines = {},
		}
	end
	return RecipeGraph.Items[key]
end

local function ensureGraphMachine(key)
	if not RecipeGraph.Machines[key] then
		RecipeGraph.Machines[key] = {
			items = {},
			rawName = key,
		}
	end
	return RecipeGraph.Machines[key]
end

local function getItemKeyFromEntry(itemEntry)
	if type(itemEntry) == "table" and type(itemEntry.DisplayName) == "string" then
		return normalizeText(itemEntry.DisplayName)
	elseif type(itemEntry) == "string" then
		return normalizeText(itemEntry)
	end
	return nil
end

local function buildRecipeGraph()
	if RecipeGraph.Built then
		return
	end
	RecipeGraph.Built = true

	local placementSys = ReplicatedStorage:FindFirstChild("PlacementSystem")
	local buildings = placementSys and placementSys:FindFirstChild("Buildings")
	if not buildings then
		return
	end

	for _, categoryFolder in ipairs(buildings:GetChildren()) do
		for _, machineModel in ipairs(categoryFolder:GetChildren()) do
			local shopModule = machineModel:FindFirstChild("Shop")
			if shopModule and shopModule:IsA("ModuleScript") then
				local ok, shopData = pcall(require, shopModule)
				if ok and type(shopData) == "table" and type(shopData.recipes) == "table" then
					local mKey = normalizeText(machineModel.Name)
					local mNode = ensureGraphMachine(mKey)
					mNode.rawName = machineModel.Name

					for _, recipe in pairs(shopData.recipes) do
						if type(recipe) == "table" then
							local ingKeys = {}
							local prodKeys = {}

							if type(recipe.Ingredients) == "table" then
								for _, ing in pairs(recipe.Ingredients) do
									local k = type(ing) == "table" and getItemKeyFromEntry(ing[1]) or nil
									if k and k ~= "" then
										table.insert(ingKeys, k)
									end
								end
							end

							if type(recipe.Production) == "table" then
								for _, prod in pairs(recipe.Production) do
									local k = type(prod) == "table" and getItemKeyFromEntry(prod[1]) or nil
									if k and k ~= "" then
										table.insert(prodKeys, k)
									end
								end
							end

							for _, ik in ipairs(ingKeys) do
								local iNode = ensureGraphItem(ik)
								iNode.machines[mKey] = true
								mNode.items[ik] = true
								for _, pk in ipairs(prodKeys) do
									if pk ~= ik then
										iNode.uses[pk] = true
									end
								end
							end

							for _, pk in ipairs(prodKeys) do
								local pNode = ensureGraphItem(pk)
								pNode.machines[mKey] = true
								mNode.items[pk] = true
								for _, ik in ipairs(ingKeys) do
									if ik ~= pk then
										pNode.sources[ik] = true
									end
								end
							end
						end
					end
				end
			end
		end
	end
end

-- ═══════════════════════════════════════════════
-- 3. 查詢解析器（自動判斷規則）
-- ═══════════════════════════════════════════════

local function splitTokens(str, sepPattern)
	local tokens = {}
	for part in string.gmatch(str, sepPattern) do
		local cleaned = normalizeText(part)
		if cleaned ~= "" then
			table.insert(tokens, cleaned)
		end
	end
	return tokens
end

local function parseQuery(rawInput)
	local trimmed = (rawInput or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if trimmed == "" then
		return { mode = "empty", raw = "" }
	end

	-- 1. 顯式精準搜尋："..."、「...」、=...、!...
	local quoted = trimmed:match('^"(.+)"$')
		or trimmed:match("^'(.+)'$")
		or trimmed:match("^「(.+)」$")
		or trimmed:match("^『(.+)』$")
	if quoted then
		return { mode = "exact", term = normalizeText(quoted), label = "🎯 精準" }
	end
	local eqPrefix = trimmed:match("^[=!＝！]%s*(.+)$")
		or trimmed:match("^精準[:：]%s*(.+)$")
		or trimmed:match("^精准[:：]%s*(.+)$")
	if eqPrefix then
		return { mode = "exact", term = normalizeText(eqPrefix), label = "🎯 精準" }
	end

	-- 2. 顯式關聯式搜尋：> / < / @ / ~ 及中文前綴
	local usesTerm = trimmed:match("^[>＞]%s*(.+)$")
		or trimmed:match("^用[:：]%s*(.+)$")
		or trimmed:match("^產物[:：]%s*(.+)$")
		or trimmed:match("^产物[:：]%s*(.+)$")
		or trimmed:match("^下游[:：]%s*(.+)$")
	if usesTerm then
		return { mode = "rel_uses", term = normalizeText(usesTerm), label = "🔗 關聯·下游產物" }
	end

	local srcTerm = trimmed:match("^[<＜]%s*(.+)$")
		or trimmed:match("^做[:：]%s*(.+)$")
		or trimmed:match("^原料[:：]%s*(.+)$")
		or trimmed:match("^上游[:：]%s*(.+)$")
	if srcTerm then
		return { mode = "rel_sources", term = normalizeText(srcTerm), label = "🔗 關聯·上游原料" }
	end

	local machTerm = trimmed:match("^[@＠]%s*(.+)$")
		or trimmed:match("^機器[:：]%s*(.+)$")
		or trimmed:match("^机器[:：]%s*(.+)$")
	if machTerm then
		return { mode = "rel_machine", term = normalizeText(machTerm), label = "🔗 關聯·機器" }
	end

	local relAllTerm = trimmed:match("^[~～]%s*(.+)$")
		or trimmed:match("^關聯[:：]%s*(.+)$")
		or trimmed:match("^关联[:：]%s*(.+)$")
	if relAllTerm then
		return { mode = "rel_all", term = normalizeText(relAllTerm), label = "🔗 關聯·雙向" }
	end

	-- 3. 顯式廣泛搜尋：| / , / ， / 或 / * / ? / 廣:
	local broadPrefix = trimmed:match("^[?？]%s*(.+)$")
		or trimmed:match("^廣[:：]%s*(.+)$")
		or trimmed:match("^广[:：]%s*(.+)$")
		or trimmed:match("^廣泛[:：]%s*(.+)$")
		or trimmed:match("^广泛[:：]%s*(.+)$")
	if broadPrefix then
		return {
			mode = "broad",
			term = normalizeText(broadPrefix),
			tokens = splitTokens(broadPrefix, "[^%s|,，/]+"),
			label = "🌐 廣泛",
		}
	end

	-- 注意：保留 ASCII 的 , / ; . - 供大千注音鍵盤碼使用（如 鐵=wu,3、銅=wj/6、黃=cj;6）
	-- 因此廣泛多詞 OR 改以 |、，、或 作為分隔符
	if trimmed:find("|", 1, true) or trimmed:find("，", 1, true) or trimmed:find("或", 1, true) then
		local replaced = trimmed:gsub("，", "|"):gsub("或", "|")
		return {
			mode = "broad_or",
			term = normalizeText(trimmed),
			tokens = splitTokens(replaced, "[^|]+"),
			label = "🌐 廣泛·多詞OR",
		}
	end

	if trimmed:find("%*") then
		return {
			mode = "broad_wildcard",
			term = normalizeText(trimmed),
			label = "🌐 廣泛·萬用字元",
		}
	end

	-- 4. 智慧自動模式：不需任何符號，自動依據輸入特性套用最佳規則
	local norm = normalizeText(trimmed)
	local tokens = splitTokens(norm, "%S+")
	return {
		mode = "auto",
		term = norm,
		compact = compactText(norm),
		tokens = tokens,
		label = "🤖 自動",
	}
end

-- ═══════════════════════════════════════════════
-- 4. 核心比對評分（分數越高越前面，nil 表示不命中）
-- ═══════════════════════════════════════════════

local function getLabelTexts(guiObject)
	local names = {}
	local seen = {}
	local zhuyinFullList = {}
	local zhuyinNoToneList = {}
	local zhuyinInitList = {}
	local seenZ = {}

	local function addCandidate(s)
		if type(s) == "string" and s ~= "" then
			local norm = normalizeText(s)
			if norm ~= "" and not seen[norm] then
				seen[norm] = true
				table.insert(names, norm)
				local zFull, zNoTone, zInit = buildZhuyinKeys(norm)
				if zFull ~= "" and not seenZ[zFull] then
					seenZ[zFull] = true
					table.insert(zhuyinFullList, zFull)
					table.insert(zhuyinNoToneList, zNoTone)
					table.insert(zhuyinInitList, zInit)
				end
			end
		end
	end

	addCandidate(guiObject.Name)
	local itemNameLabel = guiObject:FindFirstChild("ItemName", true)
	if itemNameLabel and itemNameLabel:IsA("TextLabel") then
		addCandidate(itemNameLabel.Text)
		local okLoc, locText = pcall(function()
			return itemNameLabel.LocalizedText
		end)
		if okLoc and type(locText) == "string" then
			addCandidate(locText)
		end
	end

	return {
		names = names,
		zhuyinFull = zhuyinFullList,
		zhuyinNoTone = zhuyinNoToneList,
		zhuyinInit = zhuyinInitList,
	}
end

local function scoreDirectMatch(labelData, term: string, allowSubsequence: boolean): (number?, boolean)
	if type(term) ~= "string" or term == "" then
		return nil, false
	end

	local candidates = labelData.names or labelData
	local termCompact = compactText(term)
	local termLen = string.len(term)
	local termCompactLen = string.len(termCompact)
	local best: number? = nil
	local fromZhuyin = false

	-- 1. 原始英文與中文譯名比對
	for _, cand in ipairs(candidates) do
		local candCompact = compactText(cand)
		if cand == term or candCompact == termCompact then
			return 1000, false -- 精準完全相符
		elseif cand:sub(1, termLen) == term or (termCompactLen > 0 and candCompact:sub(1, termCompactLen) == termCompact) then
			best = math.max(best or 0, 800) -- 前綴相符
		elseif cand:find(term, 1, true) or (termCompact ~= "" and candCompact:find(termCompact, 1, true)) then
			best = math.max(best or 0, 600) -- 子字串包含
		elseif allowSubsequence and isSubsequence(termCompact, candCompact) then
			best = math.max(best or 0, 350) -- 廣泛字元子序列
		end
	end

	-- 2. 注音忘切英打比對（例如 su3cl3 / wj/62u/4 / wu,3），與原始英文同時生效
	if labelData.zhuyinFull and isAsciiQuery(term) then
		local qFull = (term:gsub("%s+", ""))
		local qNoTone = stripZhuyinTones(qFull)
		local qFullLen = string.len(qFull)
		local qNoToneLen = string.len(qNoTone)

		for i = 1, #labelData.zhuyinFull do
			local zFull = labelData.zhuyinFull[i]
			local zNoTone = labelData.zhuyinNoTone[i]
			local zInit = labelData.zhuyinInit[i]
			local zScore: number? = nil

			if zFull == qFull or (qNoToneLen >= 2 and zNoTone == qNoTone) then
				zScore = 950 -- 注音英打精準相符
			elseif qFullLen >= 2 and (zFull:sub(1, qFullLen) == qFull or (qNoToneLen >= 2 and zNoTone:sub(1, qNoToneLen) == qNoTone)) then
				zScore = 750 -- 注音英打前綴相符
			elseif qFullLen >= 2 and (zFull:find(qFull, 1, true) or (qNoToneLen >= 2 and zNoTone:find(qNoTone, 1, true))) then
				zScore = 550 -- 注音英打子字串包含
			elseif allowSubsequence and qNoToneLen >= 2 and (zInit:find(qNoTone, 1, true) or isSubsequence(qNoTone, zNoTone)) then
				zScore = 320 -- 廣泛注音縮寫／子序列
			end

			if zScore and (not best or zScore > best) then
				best = zScore
				fromZhuyin = true
			end
		end
	end

	return best, fromZhuyin
end

-- 取得機器在背包中的中文譯名對照表（供配方書用中文搜機器，如 @電爐）
local function collectMachineNameMap()
	local map = {} -- machineKeyLower -> { candidates... }
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local inventory = playerGui and playerGui:FindFirstChild("Inventory")
	local frame = inventory and inventory:FindFirstChild("Frame")
	local inner = frame and frame:FindFirstChild("Frame")
	local container = inner and inner:FindFirstChild("Container")
	local itemsScroll = container and container:FindFirstChild("Items")

	if itemsScroll then
		for _, tierFrame in ipairs(itemsScroll:GetChildren()) do
			local mainFrame = tierFrame:FindFirstChild("MainFrame")
			if mainFrame then
				for _, btn in ipairs(mainFrame:GetChildren()) do
					if btn:IsA("GuiObject") and not btn:IsA("UIComponent") then
						local mKey = normalizeText(btn.Name)
						map[mKey] = getLabelTexts(btn)
					end
				end
			end
		end
	end

	-- 補齊未出現在背包裡的機器原名
	for mKey, mNode in pairs(RecipeGraph.Machines) do
		if not map[mKey] then
			map[mKey] = {
				names = { mKey, normalizeText(mNode.rawName) },
				zhuyinFull = {},
				zhuyinNoTone = {},
				zhuyinInit = {},
			}
		end
	end

	return map
end

-- ═══════════════════════════════════════════════
-- 5. 輕量級狀態徽章（貼在搜尋框右側，顯示自動匹配規則與筆數）
-- ═══════════════════════════════════════════════

local function createOrUpdateBadge(textBox, tagName, text, color)
	if not textBox or not textBox.Parent then
		return
	end
	local parent = textBox.Parent
	local badge = parent:FindFirstChild(tagName)
	if not badge then
		badge = Instance.new("TextLabel")
		badge.Name = tagName
		badge.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
		badge.BackgroundTransparency = 0.15
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.GothamBold
		badge.TextSize = 11
		badge.AutomaticSize = Enum.AutomaticSize.X
		badge.Size = UDim2.new(0, 0, 0, 20)
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.Position = UDim2.new(1, -28, 0.5, 0)
		badge.ZIndex = (textBox.ZIndex or 1) + 5
		badge.Parent = parent

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = badge

		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 6)
		padding.PaddingRight = UDim.new(0, 6)
		padding.Parent = badge

		table.insert(State.Badges, badge)
	end

	if not text or text == "" then
		badge.Visible = false
	else
		badge.Text = text
		badge.TextColor3 = color or Color3.fromRGB(120, 210, 255)
		badge.Visible = true
	end
end

-- ═══════════════════════════════════════════════
-- 6. 配方書 (Recipes) 搜尋引擎
-- ═══════════════════════════════════════════════

local function evaluateRecipeEntries(entries, parsed, machineNameMap)
	local results = {} -- entry -> score
	local matchedRuleLabel = parsed.label

	-- 輔助：找出名稱命中 term 的所有物品 key
	local function findMatchingItemKeys(term, allowSubseq)
		local keys = {}
		for _, entry in ipairs(entries) do
			if scoreDirectMatch(entry.candidates, term, allowSubseq) then
				keys[entry.key] = true
			end
		end
		return keys
	end

	-- 輔助：找出名稱命中 term 的所有機器 key
	local function findMatchingMachineKeys(term, allowSubseq)
		local mKeys = {}
		for mKey, cands in pairs(machineNameMap) do
			if scoreDirectMatch(cands, term, allowSubseq) then
				mKeys[mKey] = true
			end
		end
		return mKeys
	end

	if parsed.mode == "exact" then
		local termCompact = compactText(parsed.term)
		local qFull = (parsed.term:gsub("%s+", ""))
		local qNoTone = stripZhuyinTones(qFull)
		for _, entry in ipairs(entries) do
			local matched = false
			for _, cand in ipairs(entry.candidates.names) do
				if cand == parsed.term or compactText(cand) == termCompact then
					results[entry] = 1000
					matched = true
					break
				end
			end
			if not matched and isAsciiQuery(parsed.term) then
				for i = 1, #entry.candidates.zhuyinFull do
					if entry.candidates.zhuyinFull[i] == qFull
						or (string.len(qNoTone) >= 2 and entry.candidates.zhuyinNoTone[i] == qNoTone) then
						results[entry] = 950
						break
					end
				end
			end
		end
	elseif parsed.mode == "broad_or" then
		for _, entry in ipairs(entries) do
			local best = nil
			for _, tok in ipairs(parsed.tokens) do
				local s = scoreDirectMatch(entry.candidates, tok, true)
				if s then
					best = math.max(best or 0, s)
				end
			end
			if best then
				results[entry] = best
			end
		end
	elseif parsed.mode == "broad_wildcard" then
		for _, entry in ipairs(entries) do
			local matched = false
			for _, cand in ipairs(entry.candidates.names) do
				if wildcardMatch(parsed.term, cand) then
					results[entry] = 700
					matched = true
					break
				end
			end
			if not matched and isAsciiQuery(parsed.term) then
				for i = 1, #entry.candidates.zhuyinFull do
					if wildcardMatch(parsed.term, entry.candidates.zhuyinFull[i])
						or wildcardMatch(parsed.term, entry.candidates.zhuyinNoTone[i]) then
						results[entry] = 650
						break
					end
				end
			end
		end
	elseif parsed.mode == "broad" then
		for _, entry in ipairs(entries) do
			local totalScore = 0
			local hitAny = false
			for _, tok in ipairs(parsed.tokens) do
				local s = scoreDirectMatch(entry.candidates, tok, true)
				if s then
					totalScore = totalScore + s
					hitAny = true
				end
			end
			if hitAny then
				results[entry] = totalScore
			end
		end
	elseif parsed.mode == "rel_uses" then
		local seedKeys = findMatchingItemKeys(parsed.term, true)
		local relatedKeys = {}
		for sk in pairs(seedKeys) do
			local g = RecipeGraph.Items[sk]
			if g then
				for targetKey in pairs(g.uses) do
					relatedKeys[targetKey] = true
				end
			end
		end
		for _, entry in ipairs(entries) do
			if relatedKeys[entry.key] then
				results[entry] = 700
			end
		end
	elseif parsed.mode == "rel_sources" then
		local seedKeys = findMatchingItemKeys(parsed.term, true)
		local relatedKeys = {}
		for sk in pairs(seedKeys) do
			local g = RecipeGraph.Items[sk]
			if g then
				for srcKey in pairs(g.sources) do
					relatedKeys[srcKey] = true
				end
			end
		end
		for _, entry in ipairs(entries) do
			if relatedKeys[entry.key] then
				results[entry] = 700
			end
		end
	elseif parsed.mode == "rel_machine" then
		local mKeys = findMatchingMachineKeys(parsed.term, true)
		local relatedKeys = {}
		for mk in pairs(mKeys) do
			local mNode = RecipeGraph.Machines[mk]
			if mNode then
				for itemKey in pairs(mNode.items) do
					relatedKeys[itemKey] = true
				end
			end
		end
		for _, entry in ipairs(entries) do
			if relatedKeys[entry.key] then
				results[entry] = 700
			end
		end
	elseif parsed.mode == "rel_all" then
		local seedKeys = findMatchingItemKeys(parsed.term, true)
		local relatedKeys = {}
		for sk in pairs(seedKeys) do
			relatedKeys[sk] = 900
			local g = RecipeGraph.Items[sk]
			if g then
				for k in pairs(g.uses) do
					relatedKeys[k] = math.max(relatedKeys[k] or 0, 600)
				end
				for k in pairs(g.sources) do
					relatedKeys[k] = math.max(relatedKeys[k] or 0, 550)
				end
			end
		end
		for _, entry in ipairs(entries) do
			if relatedKeys[entry.key] then
				results[entry] = relatedKeys[entry.key]
			end
		end
	elseif parsed.mode == "auto" then
		-- 階段 1：直接匹配（精準 / 前綴 / 包含 / 注音英打；多詞時採 AND）
		local exactHits = 0
		local directCount = 0
		local zhuyinHits = 0
		for _, entry in ipairs(entries) do
			if #parsed.tokens <= 1 then
				local s, isZ = scoreDirectMatch(entry.candidates, parsed.term, false)
				if s then
					results[entry] = s
					directCount = directCount + 1
					if isZ then
						zhuyinHits = zhuyinHits + 1
					end
					if s >= 950 then
						exactHits = exactHits + 1
					end
				end
			else
				local sum = 0
				local allHit = true
				local anyZ = false
				for _, tok in ipairs(parsed.tokens) do
					local s, isZ = scoreDirectMatch(entry.candidates, tok, false)
					if not s then
						allHit = false
						break
					end
					if isZ then
						anyZ = true
					end
					sum = sum + s
				end
				if allHit then
					results[entry] = sum
					directCount = directCount + 1
					if anyZ then
						zhuyinHits = zhuyinHits + 1
					end
				end
			end
		end

		if directCount > 0 then
			if zhuyinHits > 0 and zhuyinHits == directCount then
				matchedRuleLabel = "⌨️ 注音英打"
			elseif zhuyinHits > 0 then
				matchedRuleLabel = "⌨️ 英文+注音"
			elseif exactHits > 0 and directCount == exactHits then
				matchedRuleLabel = "🎯 精準"
			elseif exactHits > 0 then
				matchedRuleLabel = "🎯 精準+包含"
			else
				matchedRuleLabel = "🔍 中文包含"
			end
		else
			-- 階段 2：自動放寬為廣泛匹配（拆字子序列 / 多詞 OR）
			local broadCount = 0
			for _, entry in ipairs(entries) do
				local best = scoreDirectMatch(entry.candidates, parsed.term, true)
				if not best and #parsed.tokens > 1 then
					local sum = 0
					for _, tok in ipairs(parsed.tokens) do
						local s = scoreDirectMatch(entry.candidates, tok, true)
						if s then
							sum = sum + s
						end
					end
					if sum > 0 then
						best = sum
					end
				end
				if best then
					results[entry] = best
					broadCount = broadCount + 1
				end
			end

			if broadCount > 0 then
				matchedRuleLabel = "🌐 自動廣泛"
			else
				-- 階段 3：自動降級為機器關聯搜尋（例如玩家在配方書直接打機器名「電爐」「壓機」）
				local mKeys = findMatchingMachineKeys(parsed.term, true)
				local relCount = 0
				for mk in pairs(mKeys) do
					local mNode = RecipeGraph.Machines[mk]
					if mNode then
						for _, entry in ipairs(entries) do
							if mNode.items[entry.key] then
								results[entry] = 500
								relCount = relCount + 1
							end
						end
					end
				end
				if relCount > 0 then
					matchedRuleLabel = "🔗 自動關聯·機器"
				end
			end
		end
	end

	return results, matchedRuleLabel
end

local function bindRecipeSearch()
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local recipesGui = playerGui and playerGui:FindFirstChild("Recipes")
	if not recipesGui then
		return
	end

	local frame = recipesGui:FindFirstChild("Frame")
	local textBoxFrame = frame and frame:FindFirstChild("TextBoxFrame")
	local textBox = textBoxFrame and textBoxFrame:FindFirstChild("TextBox")
	local innerFrame = frame and frame:FindFirstChild("Frame")
	local container = innerFrame and innerFrame:FindFirstChild("Container")
	local itemList = container and container:FindFirstChild("ItemList")
	local listScroll = itemList and itemList:FindFirstChild("List")
	local noResults = itemList and itemList:FindFirstChild("NoResultsFound")
	local gridLayout = listScroll and listScroll:FindFirstChildOfClass("UIGridLayout")

	if not textBox or not listScroll then
		return
	end

	local function applyRecipeSearch()
		if not State.Running then
			return
		end
		buildRecipeGraph()

		local rawQuery = textBox.Text or ""
		local parsed = parseQuery(rawQuery)

		if parsed.mode == "empty" then
			if gridLayout and State.SavedRecipeSortOrder then
				gridLayout.SortOrder = State.SavedRecipeSortOrder
				State.SavedRecipeSortOrder = nil
			end
			for _, child in ipairs(listScroll:GetChildren()) do
				if child:IsA("GuiObject") then
					child.Visible = true
				end
			end
			if noResults and noResults:IsA("GuiObject") then
				noResults.Visible = false
			end
			createOrUpdateBadge(textBox, "__SmartSearchBadge", "")
			return
		end

		local entries = {}
		for _, child in ipairs(listScroll:GetChildren()) do
			if child:IsA("GuiObject") then
				table.insert(entries, {
					gui = child,
					key = normalizeText(child.Name),
					candidates = getLabelTexts(child),
				})
			end
		end

		local machineNameMap = collectMachineNameMap()
		local results, ruleLabel = evaluateRecipeEntries(entries, parsed, machineNameMap)

		if gridLayout then
			if not State.SavedRecipeSortOrder then
				State.SavedRecipeSortOrder = gridLayout.SortOrder
			end
			gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
		end

		local ranked = {}
		for _, entry in ipairs(entries) do
			local score = results[entry]
			if score then
				entry.gui.Visible = true
				table.insert(ranked, { entry = entry, score = score })
			else
				entry.gui.Visible = false
			end
		end

		table.sort(ranked, function(a, b)
			if a.score ~= b.score then
				return a.score > b.score
			end
			return a.entry.key < b.entry.key
		end)

		for idx, item in ipairs(ranked) do
			item.entry.gui.LayoutOrder = idx
		end

		if noResults and noResults:IsA("TextLabel") then
			if #ranked == 0 then
				noResults.Text = string.format("找不到與 \"%s\" 相符的結果", rawQuery)
				noResults.Visible = true
			else
				noResults.Visible = false
			end
		end

		local badgeColor = #ranked > 0 and Color3.fromRGB(110, 225, 160) or Color3.fromRGB(235, 110, 110)
		createOrUpdateBadge(
			textBox,
			"__SmartSearchBadge",
			string.format("%s · %d筆", ruleLabel, #ranked),
			badgeColor
		)
	end

	addConn(textBox:GetPropertyChangedSignal("Text"):Connect(function()
		task.defer(applyRecipeSearch)
	end))
end

-- ═══════════════════════════════════════════════
-- 7. 背包 (Inventory) 搜尋引擎
-- ═══════════════════════════════════════════════

local function bindInventorySearch()
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local inventoryGui = playerGui and playerGui:FindFirstChild("Inventory")
	if not inventoryGui then
		return
	end

	local frame = inventoryGui:FindFirstChild("Frame")
	local textBoxFrame = frame and frame:FindFirstChild("TextBoxFrame")
	local textBox = textBoxFrame and textBoxFrame:FindFirstChild("TextBox")
	local innerFrame = frame and frame:FindFirstChild("Frame")
	local container = innerFrame and innerFrame:FindFirstChild("Container")
	local itemsScroll = container and container:FindFirstChild("Items")
	local noResults = container and container:FindFirstChild("NoResultsText")

	if not textBox or not itemsScroll then
		return
	end

	-- 判斷目前是否為非空白搜尋
	local function applyInventorySearch()
		if not State.Running then
			return
		end
		buildRecipeGraph()

		local rawQuery = textBox.Text or ""
		local parsed = parseQuery(rawQuery)
		if parsed.mode == "empty" then
			createOrUpdateBadge(textBox, "__SmartSearchBadge", "")
			return
		end

		-- 若輸入僅為純 ASCII 英數且不含特殊語法，也同樣經由統一引擎處理（支援簡繁中英混搜）
		local allTiles = {}
		local tierGroups = {}
		for _, tierFrame in ipairs(itemsScroll:GetChildren()) do
			local mainFrame = tierFrame:FindFirstChild("MainFrame")
			if tierFrame:IsA("GuiObject") and mainFrame and mainFrame:IsA("GuiObject") then
				local group = { tierFrame = tierFrame, tiles = {} }
				for _, child in ipairs(mainFrame:GetChildren()) do
					if child:IsA("GuiObject") and not child:IsA("UIComponent") then
						local tile = {
							gui = child,
							key = normalizeText(child.Name),
							candidates = getLabelTexts(child),
						}
						table.insert(group.tiles, tile)
						table.insert(allTiles, tile)
					end
				end
				table.insert(tierGroups, group)
			end
		end

		local results = {}
		local ruleLabel = parsed.label

		-- 輔助：依物品名稱找關聯機器 key
		local function findMachinesByItemTerm(term)
			local matchedMachines = {}
			local recipesGui = playerGui:FindFirstChild("Recipes")
			local listScroll = recipesGui
				and recipesGui:FindFirstChild("Frame")
				and recipesGui.Frame:FindFirstChild("Frame")
				and recipesGui.Frame.Frame:FindFirstChild("Container")
				and recipesGui.Frame.Frame.Container:FindFirstChild("ItemList")
				and recipesGui.Frame.Frame.Container.ItemList:FindFirstChild("List")

			if listScroll then
				for _, itemTile in ipairs(listScroll:GetChildren()) do
					if itemTile:IsA("GuiObject") then
						local cands = getLabelTexts(itemTile)
						if scoreDirectMatch(cands, term, true) then
							local iKey = normalizeText(itemTile.Name)
							local g = RecipeGraph.Items[iKey]
							if g then
								for mk in pairs(g.machines) do
									matchedMachines[mk] = true
								end
							end
						end
					end
				end
			end
			return matchedMachines
		end

		if parsed.mode == "exact" then
			local termCompact = compactText(parsed.term)
			local qFull = (parsed.term:gsub("%s+", ""))
			local qNoTone = stripZhuyinTones(qFull)
			for _, tile in ipairs(allTiles) do
				local matched = false
				for _, cand in ipairs(tile.candidates.names) do
					if cand == parsed.term or compactText(cand) == termCompact then
						results[tile] = 1000
						matched = true
						break
					end
				end
				if not matched and isAsciiQuery(parsed.term) then
					for i = 1, #tile.candidates.zhuyinFull do
						if tile.candidates.zhuyinFull[i] == qFull
							or (string.len(qNoTone) >= 2 and tile.candidates.zhuyinNoTone[i] == qNoTone) then
							results[tile] = 950
							break
						end
					end
				end
			end
		elseif parsed.mode == "broad_or" then
			for _, tile in ipairs(allTiles) do
				local best = nil
				for _, tok in ipairs(parsed.tokens) do
					local s = scoreDirectMatch(tile.candidates, tok, true)
					if s then
						best = math.max(best or 0, s)
					end
				end
				if best then
					results[tile] = best
				end
			end
		elseif parsed.mode == "broad_wildcard" then
			for _, tile in ipairs(allTiles) do
				local matched = false
				for _, cand in ipairs(tile.candidates.names) do
					if wildcardMatch(parsed.term, cand) then
						results[tile] = 700
						matched = true
						break
					end
				end
				if not matched and isAsciiQuery(parsed.term) then
					for i = 1, #tile.candidates.zhuyinFull do
						if wildcardMatch(parsed.term, tile.candidates.zhuyinFull[i])
							or wildcardMatch(parsed.term, tile.candidates.zhuyinNoTone[i]) then
							results[tile] = 650
							break
						end
					end
				end
			end
		elseif parsed.mode == "broad" then
			for _, tile in ipairs(allTiles) do
				local sum = 0
				for _, tok in ipairs(parsed.tokens) do
					local s = scoreDirectMatch(tile.candidates, tok, true)
					if s then
						sum = sum + s
					end
				end
				if sum > 0 then
					results[tile] = sum
				end
			end
		elseif parsed.mode == "rel_all" or parsed.mode == "rel_uses" or parsed.mode == "rel_sources" or parsed.mode == "rel_machine" then
			local mKeys = findMachinesByItemTerm(parsed.term)
			for _, tile in ipairs(allTiles) do
				if mKeys[tile.key] then
					results[tile] = 700
				end
			end
			ruleLabel = "🔗 關聯·對應機器"
		elseif parsed.mode == "auto" then
			local directCount = 0
			local exactHits = 0
			local zhuyinHits = 0
			for _, tile in ipairs(allTiles) do
				if #parsed.tokens <= 1 then
					local s, isZ = scoreDirectMatch(tile.candidates, parsed.term, false)
					if s then
						results[tile] = s
						directCount = directCount + 1
						if isZ then
							zhuyinHits = zhuyinHits + 1
						end
						if s >= 950 then
							exactHits = exactHits + 1
						end
					end
				else
					local sum = 0
					local allHit = true
					local anyZ = false
					for _, tok in ipairs(parsed.tokens) do
						local s, isZ = scoreDirectMatch(tile.candidates, tok, false)
						if not s then
							allHit = false
							break
						end
						if isZ then
							anyZ = true
						end
						sum = sum + s
					end
					if allHit then
						results[tile] = sum
						directCount = directCount + 1
						if anyZ then
							zhuyinHits = zhuyinHits + 1
						end
					end
				end
			end

			if directCount > 0 then
				if zhuyinHits > 0 and zhuyinHits == directCount then
					ruleLabel = "⌨️ 注音英打"
				elseif zhuyinHits > 0 then
					ruleLabel = "⌨️ 英文+注音"
				elseif exactHits > 0 and directCount == exactHits then
					ruleLabel = "🎯 精準"
				elseif exactHits > 0 then
					ruleLabel = "🎯 精準+包含"
				else
					ruleLabel = "🔍 中文包含"
				end
			else
				local broadCount = 0
				for _, tile in ipairs(allTiles) do
					local s = scoreDirectMatch(tile.candidates, parsed.term, true)
					if s then
						results[tile] = s
						broadCount = broadCount + 1
					end
				end
				if broadCount > 0 then
					ruleLabel = "🌐 自動廣泛"
				else
					-- 自動關聯：在背包輸入物品名稱（如「銅錠」），自動找出能生產/加工該物品的機器
					local mKeys = findMachinesByItemTerm(parsed.term)
					local relCount = 0
					for _, tile in ipairs(allTiles) do
						if mKeys[tile.key] then
							results[tile] = 500
							relCount = relCount + 1
						end
					end
					if relCount > 0 then
						ruleLabel = "🔗 自動關聯·機器"
					end
				end
			end
		end

		local totalVisible = 0
		for _, group in ipairs(tierGroups) do
			local tierHits = {}
			for _, tile in ipairs(group.tiles) do
				local score = results[tile]
				if score then
					tile.gui.Visible = true
					table.insert(tierHits, { tile = tile, score = score })
					totalVisible = totalVisible + 1
				else
					tile.gui.Visible = false
				end
			end
			table.sort(tierHits, function(a, b)
				if a.score ~= b.score then
					return a.score > b.score
				end
				return a.tile.key < b.tile.key
			end)
			for idx, item in ipairs(tierHits) do
				item.tile.gui.LayoutOrder = idx
			end
			group.tierFrame.Visible = (#tierHits > 0)
		end

		if noResults and noResults:IsA("GuiObject") then
			noResults.Visible = (totalVisible == 0)
		end

		local badgeColor = totalVisible > 0 and Color3.fromRGB(110, 225, 160) or Color3.fromRGB(235, 110, 110)
		createOrUpdateBadge(
			textBox,
			"__SmartSearchBadge",
			string.format("%s · %d筆", ruleLabel, totalVisible),
			badgeColor
		)
	end

	addConn(textBox:GetPropertyChangedSignal("Text"):Connect(function()
		task.defer(applyInventorySearch)
	end))
end

-- ═══════════════════════════════════════════════
-- 7.5 研究 (Research) 搜尋引擎（無縫整合原生高亮、分頁計數與自動聚焦）
-- ═══════════════════════════════════════════════

local function bindResearchSearch()
	local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local research = playerGui and playerGui:FindFirstChild("Research")
	if not research then
		return
	end

	local frame = research:FindFirstChild("Frame")
	local newResearch = frame and frame:FindFirstChild("NewResearch")
	local rtModule = newResearch and newResearch:FindFirstChild("ResearchTree")
	local inner = frame and frame:FindFirstChild("Frame")
	local container = inner and inner:FindFirstChild("Container")
	local explorer = container and container:FindFirstChild("Explorer")
	local overlays = explorer and explorer:FindFirstChild("Overlays")
	local tbFrame = overlays and overlays:FindFirstChild("TextBoxFrame")
	local textBox = tbFrame and tbFrame:FindFirstChild("TextBox")

	if not (rtModule and rtModule:IsA("ModuleScript") and textBox and textBox:IsA("TextBox")) then
		return
	end

	local okReq, rt = pcall(require, rtModule)
	if not okReq or type(rt) ~= "table" or type(rt.search) ~= "function" or table.isfrozen(rt) then
		return
	end

	-- 避免重複包裝
	if State.SavedResearchSearch and State.SavedResearchSearch.rt == rt then
		return
	end

	local origSearch = rt.search
	State.SavedResearchSearch = {
		rt = rt,
		origSearch = origSearch,
	}

	local function buildNodeCandidates(node, machineNameMap)
		local names = {}
		local seen = {}
		local zhuyinFullList = {}
		local zhuyinNoToneList = {}
		local zhuyinInitList = {}
		local seenZhuyin = {}

		local function addCand(str)
			local norm = normalizeText(str)
			if norm ~= "" and not seen[norm] then
				seen[norm] = true
				table.insert(names, norm)
				local zFull, zNoTone, zInit = buildZhuyinKeys(norm)
				if zFull ~= "" and not seenZhuyin[zFull] then
					seenZhuyin[zFull] = true
					table.insert(zhuyinFullList, zFull)
					table.insert(zhuyinNoToneList, zNoTone)
					table.insert(zhuyinInitList, zInit)
				end
			end
		end

		addCand(node.name)
		if node.button then
			local el = node.button:FindFirstChild("elementName")
			if el and el:IsA("TextLabel") then
				addCand(el.Text)
				local okLoc, loc = pcall(function()
					return el.LocalizedText
				end)
				if okLoc and type(loc) == "string" then
					addCand(loc)
				end
			end
		end

		-- 加入此科技解鎖的所有機器名稱（英文 ID、空格名與背包／漢化中文名）
		if type(node.unlocks) == "table" then
			for _, mName in ipairs(node.unlocks) do
				if type(mName) == "string" then
					addCand(mName)
					local spaced = mName:gsub("(%l)(%u)", "%1 %2"):gsub("_", " ")
					if spaced ~= mName then
						addCand(spaced)
					end
					local mKey = normalizeText(mName)
					local mData = machineNameMap[mKey]
					if mData and mData.names then
						for _, mc in ipairs(mData.names) do
							addCand(mc)
						end
					end
				end
			end
		end

		return {
			names = names,
			zhuyinFull = zhuyinFullList,
			zhuyinNoTone = zhuyinNoToneList,
			zhuyinInit = zhuyinInitList,
		}
	end

	local function findMachinesByItemTermForResearch(term, machineNameMap)
		buildRecipeGraph()
		local matchedMachines = {}
		local matchedItemKeys = {}
		local recipes = playerGui and playerGui:FindFirstChild("Recipes")
		local rContainer = recipes and recipes:FindFirstChild("Frame")
		local rContent = rContainer and rContainer:FindFirstChild("Frame")
		local rCont = rContent and rContent:FindFirstChild("Container")
		local rItems = rCont and rCont:FindFirstChild("Items")
		local rHolder = rItems and rItems:FindFirstChild("ItemsHolder")

		if rHolder then
			for _, card in ipairs(rHolder:GetChildren()) do
				if card:IsA("GuiObject") and not card:IsA("UIComponent") then
					local cands = getLabelTexts(card)
					if scoreDirectMatch(cands, term, true) then
						matchedItemKeys[normalizeText(card.Name)] = true
					end
				end
			end
		end

		for itemKey in pairs(RecipeGraph.Items) do
			if itemKey:find(term, 1, true) then
				matchedItemKeys[itemKey] = true
			end
		end

		for itemKey in pairs(matchedItemKeys) do
			local node = RecipeGraph.Items[itemKey]
			if node then
				for mKey in pairs(node.machines) do
					matchedMachines[mKey] = true
				end
			end
		end

		-- 也比對機器名稱本身
		for mKey, mData in pairs(machineNameMap) do
			if scoreDirectMatch(mData, term, true) then
				matchedMachines[mKey] = true
			end
		end

		return matchedMachines
	end

	local function scoreNodeMatch(entry, parsed)
		if parsed.mode == "exact" then
			local termCompact = compactText(parsed.term)
			local qFull = (parsed.term:gsub("%s+", ""))
			local qNoTone = stripZhuyinTones(qFull)
			for _, cand in ipairs(entry.candidates.names) do
				if cand == parsed.term or compactText(cand) == termCompact then
					return 1000, false
				end
			end
			if isAsciiQuery(parsed.term) then
				for i = 1, #entry.candidates.zhuyinFull do
					if entry.candidates.zhuyinFull[i] == qFull
						or (string.len(qNoTone) >= 2 and entry.candidates.zhuyinNoTone[i] == qNoTone) then
						return 950, true
					end
				end
			end
			return nil, false
		elseif parsed.mode == "broad_or" then
			local best = nil
			local anyZ = false
			for _, tok in ipairs(parsed.tokens) do
				local s, isZ = scoreDirectMatch(entry.candidates, tok, true)
				if s then
					best = math.max(best or 0, s)
					if isZ then
						anyZ = true
					end
				end
			end
			return best, anyZ
		elseif parsed.mode == "broad_wildcard" then
			for _, cand in ipairs(entry.candidates.names) do
				if wildcardMatch(parsed.term, cand) then
					return 700, false
				end
			end
			if isAsciiQuery(parsed.term) then
				for i = 1, #entry.candidates.zhuyinFull do
					if wildcardMatch(parsed.term, entry.candidates.zhuyinFull[i])
						or wildcardMatch(parsed.term, entry.candidates.zhuyinNoTone[i]) then
						return 650, true
					end
				end
			end
			return nil, false
		elseif parsed.mode == "broad" then
			local sum = 0
			local anyZ = false
			for _, tok in ipairs(parsed.tokens) do
				local s, isZ = scoreDirectMatch(entry.candidates, tok, true)
				if s then
					sum = sum + s
					if isZ then
						anyZ = true
					end
				end
			end
			return (sum > 0 and sum or nil), anyZ
		end
		return nil, false
	end

	rt.search = function(queryArg)
		if not State.Running then
			return origSearch(queryArg)
		end

		local rawQuery = textBox.Text or ""
		local parsed = parseQuery(rawQuery)
		if queryArg == nil or not parsed or parsed.mode == "empty" then
			createOrUpdateBadge(textBox, "__SmartSearchBadge", "", nil)
			return origSearch(nil)
		end

		local tree = rt._Tree
		if type(tree) ~= "table" then
			return origSearch(queryArg)
		end

		local machineNameMap = collectMachineNameMap()
		local entries = {}
		local byName = {}
		for _, node in pairs(tree) do
			if type(node) == "table" and node.button ~= nil then
				local entry = {
					node = node,
					candidates = buildNodeCandidates(node, machineNameMap),
				}
				table.insert(entries, entry)
				byName[node.name] = entry
			end
		end

		local hitScores = {} -- node -> score
		local ruleLabel = parsed.label

		if parsed.mode == "exact" or parsed.mode == "broad_or" or parsed.mode == "broad_wildcard" or parsed.mode == "broad" then
			for _, entry in ipairs(entries) do
				local s = scoreNodeMatch(entry, parsed)
				if s then
					hitScores[entry.node] = s
				end
			end
		elseif parsed.mode == "rel_uses" or parsed.mode == "rel_sources" or parsed.mode == "rel_all" then
			-- 科技樹關聯：> 下游科技 / < 前置科技 / ~ 雙向關聯
			local seeds = {}
			for _, entry in ipairs(entries) do
				if scoreDirectMatch(entry.candidates, parsed.term, true) then
					table.insert(seeds, entry.node)
					if parsed.mode == "rel_all" then
						hitScores[entry.node] = 900
					end
				end
			end
			for _, seed in ipairs(seeds) do
				if parsed.mode == "rel_uses" or parsed.mode == "rel_all" then
					for _, childName in ipairs(seed.children or {}) do
						local target = byName[childName]
						if target then
							hitScores[target.node] = math.max(hitScores[target.node] or 0, 700)
						end
					end
				end
				if parsed.mode == "rel_sources" or parsed.mode == "rel_all" then
					for _, depName in ipairs(seed.dependecies or {}) do
						local target = byName[depName]
						if target then
							hitScores[target.node] = math.max(hitScores[target.node] or 0, 700)
						end
					end
				end
			end
			if parsed.mode == "rel_uses" then
				ruleLabel = "🔗 關聯·下游科技"
			elseif parsed.mode == "rel_sources" then
				ruleLabel = "🔗 關聯·前置科技"
			else
				ruleLabel = "🔗 關聯·雙向科技"
			end
		elseif parsed.mode == "rel_machine" then
			local mKeys = findMachinesByItemTermForResearch(parsed.term, machineNameMap)
			for _, entry in ipairs(entries) do
				for _, mName in ipairs(entry.node.unlocks or {}) do
					if mKeys[normalizeText(mName)] then
						hitScores[entry.node] = 750
						break
					end
				end
			end
			ruleLabel = "🔗 關聯·解鎖機器"
		elseif parsed.mode == "auto" then
			local directCount = 0
			local exactHits = 0
			local zhuyinHits = 0

			for _, entry in ipairs(entries) do
				if #parsed.tokens <= 1 then
					local s, isZ = scoreDirectMatch(entry.candidates, parsed.term, false)
					if s then
						hitScores[entry.node] = s
						directCount = directCount + 1
						if isZ then
							zhuyinHits = zhuyinHits + 1
						end
						if s >= 950 then
							exactHits = exactHits + 1
						end
					end
				else
					local sum = 0
					local allHit = true
					local anyZ = false
					for _, tok in ipairs(parsed.tokens) do
						local s, isZ = scoreDirectMatch(entry.candidates, tok, false)
						if not s then
							allHit = false
							break
						end
						if isZ then
							anyZ = true
						end
						sum = sum + s
					end
					if allHit then
						hitScores[entry.node] = sum
						directCount = directCount + 1
						if anyZ then
							zhuyinHits = zhuyinHits + 1
						end
					end
				end
			end

			if directCount > 0 then
				if zhuyinHits > 0 and zhuyinHits == directCount then
					ruleLabel = "⌨️ 注音英打"
				elseif zhuyinHits > 0 then
					ruleLabel = "⌨️ 英文+注音"
				elseif exactHits > 0 and directCount == exactHits then
					ruleLabel = "🎯 精準"
				elseif exactHits > 0 then
					ruleLabel = "🎯 精準+包含"
				else
					ruleLabel = "🔍 中文包含"
				end
			else
				local broadCount = 0
				for _, entry in ipairs(entries) do
					local s = scoreDirectMatch(entry.candidates, parsed.term, true)
					if s then
						hitScores[entry.node] = s
						broadCount = broadCount + 1
					end
				end
				if broadCount > 0 then
					ruleLabel = "🌐 自動廣泛"
				else
					-- 自動關聯：輸入物品名（如「銅錠」「乙烯」），找出解鎖對應機器的科技
					local mKeys = findMachinesByItemTermForResearch(parsed.term, machineNameMap)
					local relCount = 0
					for _, entry in ipairs(entries) do
						for _, mName in ipairs(entry.node.unlocks or {}) do
							if mKeys[normalizeText(mName)] then
								hitScores[entry.node] = 500
								relCount = relCount + 1
								break
							end
						end
					end
					if relCount > 0 then
						ruleLabel = "🔗 自動關聯·科技"
					end
				end
			end
		end

		-- 使用哨兵 token 透過原生 origSearch 同步內部高亮狀態、難度鎖過濾與連線渲染
		local savedHaystacks = {}
		for _, node in pairs(tree) do
			if type(node) == "table" then
				savedHaystacks[node] = node.searchHaystack
				node.searchHaystack = hitScores[node] and "__smart_hit__" or "__smart_miss__"
			end
		end

		local okCall, results = pcall(origSearch, {
			text = "__smart_hit__",
			words = { "__smart_hit__" },
		})

		for node, origH in pairs(savedHaystacks) do
			node.searchHaystack = origH
		end

		if not okCall or type(results) ~= "table" then
			results = {}
		end

		-- 依匹配分數由高到低排序，讓按 Enter 跳轉優先跳到最精準的科技
		table.sort(results, function(a, b)
			local sa = hitScores[a] or 0
			local sb = hitScores[b] or 0
			if sa ~= sb then
				return sa > sb
			end
			return tostring(a.name) < tostring(b.name)
		end)

		local hitCount = #results
		local badgeColor = hitCount > 0 and Color3.fromRGB(110, 225, 160) or Color3.fromRGB(235, 110, 110)
		createOrUpdateBadge(
			textBox,
			"__SmartSearchBadge",
			string.format("%s · %d筆", ruleLabel, hitCount),
			badgeColor
		)

		return results
	end
end

-- ═══════════════════════════════════════════════
-- 8. 清理與啟動
-- ═══════════════════════════════════════════════

State.Cleanup = function()
	State.Running = false
	if State.SavedResearchSearch then
		local saved = State.SavedResearchSearch
		pcall(function()
			if saved.rt and saved.origSearch then
				saved.rt.search = saved.origSearch
			end
		end)
		State.SavedResearchSearch = nil
	end
	for _, conn in ipairs(State.Connections) do
		if typeof(conn) == "RBXScriptConnection" then
			pcall(function()
				conn:Disconnect()
			end)
		end
	end
	table.clear(State.Connections)

	for _, badge in ipairs(State.Badges) do
		if badge and badge.Parent then
			pcall(function()
				badge:Destroy()
			end)
		end
	end
	table.clear(State.Badges)
end

bindRecipeSearch()
bindInventorySearch()
bindResearchSearch()

local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
if playerGui then
	addConn(playerGui.ChildAdded:Connect(function(child)
		if child.Name == "Recipes" then
			task.wait(0.2)
			bindRecipeSearch()
		elseif child.Name == "Inventory" then
			task.wait(0.2)
			bindInventorySearch()
		elseif child.Name == "Research" then
			task.wait(0.2)
			bindResearchSearch()
		end
	end))
end

print("[中文智慧搜尋 v1.2] 已啟用（支援配方書、背包 & 研究：中文 / 注音英打 / 精準 / 廣泛 / 關聯自動匹配）")
