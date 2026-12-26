--[[
	Industrialist 管線與電線自動化（獨立腳本 v2.4）

	自動接管：選管線等級 → 檢查並預覽 → 開始接管。
	  - 掃描所有沒接上的輸出口、輸入口與斷掉的管線端，依配方配對後自動鋪管並接好方向。
	  - 多台機器輸出同一種東西時會併入同一條主管，自動換成三通／四通。
	  - 流向檢測：出口流不到入口的管段會標出紫色箭頭，開始接管時一併反轉；
	    管身朝錯方向的直管會刪除後以正確方向重放。
	  - 每個斷點都會核對，接不上的用紅色標在場上；接完後再複查一次。
	  - 沒有選取物件時處理整個廠區；有選取時只處理選取的物件。
	批量接電：選來源（電線桿／電池／發電機）→ 選目標 → 開始接線。不會放置電線桿。
	  - 有多個節點的物件（電線桿 A/B/C/D…）可以只選其中幾個節點，點節點本身或按面板的節點鈕都行。
	選取按鈕會自動拿出遊戲的刪除工具，借用原生的點選與框選；確認框自動取消，不會刪除物件。

	F8 開關介面；卸載：getgenv().__IndustrialistPipeWireAuto.Unload()
]]

if game.GameId ~= 3448264866 then
	return
end

local ENV = (type(getgenv) == "function" and getgenv()) or _G
local STATE_KEY = "__IndustrialistPipeWireAuto"
if type(ENV[STATE_KEY]) == "table" and type(ENV[STATE_KEY].Unload) == "function" then
	pcall(ENV[STATE_KEY].Unload)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlacementSystem = ReplicatedStorage:WaitForChild("PlacementSystem")
local Buildings = PlacementSystem:WaitForChild("Buildings")

local TOGGLE_KEY = Enum.KeyCode.F8
local GROUND_Y = 2.075       -- 全場建物的 Pivot 高度
local ACTION_DELAY = 0.12    -- 每次遠程之間的間隔（秒）
local SEARCH_MARGIN = 60     -- 尋路範圍比起訖點多出的距離
local TURN_COST = 0.5
local AVOID_COST = 6         -- 擋住其他接口出口的代價
local OUTPUT_RAY_RANGE = 8   -- 遊戲 PipeUtils：輸出口只認 8 格內的 Raycast
local LARGE_TYPE = "Large Pipe"

-- 直管／彎管／三通／四通由模板的 Raycast 零件辨識，這裡只列名稱
local FAMILIES = {
	item = {
		{ "ShortPipe", "PipeTurn", "PipeJunction", "PipeSection" },
		{ "ShortPipe2", "PipeTurn2", "PipeJunction2", "PipeSection2" },
	},
	fluid = {
		{ "ShortFluidPipe", "FluidPipeTurn", "FluidPipeJunction", "FluidPipeSection" },
		{ "ShortFluidPipe2", "FluidPipeTurn2", "FluidPipeJunction2", "FluidPipeSection2" },
	},
	large = { "LargeFluidPipe", "ShortLargeFluidPipe", "LargeFluidPipeTurn", "LargeFluidPipeJunction", "LargeFluidPipeSection" },
}

-- ═══════════════════════════════════════════════════════════════
--  1. 幾何：方向 0=+X 1=+Z 2=-X 3=-Z；出入面 = 面中點座標 + 朝外方向
-- ═══════════════════════════════════════════════════════════════

local DX = { [0] = 1, [1] = 0, [2] = -1, [3] = 0 }
local DZ = { [0] = 0, [1] = 1, [2] = 0, [3] = -1 }

local function opposite(dir)
	return (dir + 2) % 4
end

local function cellKey(x, z)
	return (x + 4096) * 8192 + (z + 4096)
end

local function faceKey(x, z, dir)
	return cellKey(x, z) * 4 + dir
end

local function flatDistance(a, b)
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- 旋轉後零件在 XZ 平面的外框
local function rectOf(cf, size)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return {
		x = cf.X, z = cf.Z,
		hx = (math.abs(r00) * size.X + math.abs(r01) * size.Y + math.abs(r02) * size.Z) / 2,
		hy = (math.abs(r10) * size.X + math.abs(r11) * size.Y + math.abs(r12) * size.Z) / 2,
		hz = (math.abs(r20) * size.X + math.abs(r21) * size.Y + math.abs(r22) * size.Z) / 2,
	}
end

-- Raycast 零件伸出底座的那一側就是接口的出入面
local function facesOf(ray, base)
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

local function eachCell(x, z, hx, hz, visit)
	for cx = math.floor((x - hx + 0.1) / 2) * 2 + 1, x + hx - 0.1, 2 do
		for cz = math.floor((z - hz + 0.1) / 2) * 2 + 1, z + hz - 0.1, 2 do
			visit(cx, cz)
		end
	end
end

-- 讀出底座、接口與每個接口的出入面。transform 把零件座標換到要用的座標系
local function readGeometry(model, transform)
	local bases, rays, nodes = {}, {}, {}
	local main
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") then
			if part.Name == "Base" or part.Name == "Raycast" then
				local rect = rectOf(transform(part.CFrame), part.Size)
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
					large = part:GetAttribute("Type") == LARGE_TYPE,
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
			if node.output and flat(ray, node) > OUTPUT_RAY_RANGE then
				return
			end
			for _, face in ipairs(facesOf(ray, main)) do
				table.insert(node.faces, face)
			end
		end
		-- 每個 Raycast 歸給最近的同尺寸接口；沒分到的接口再拿最近的 Raycast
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
	return { bases = bases, main = main, nodes = nodes }
end

-- ═══════════════════════════════════════════════════════════════
--  2. 世界掃描：物件、接口、連線
-- ═══════════════════════════════════════════════════════════════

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

function World.scan()
	local scan = { models = {}, byInstance = {}, blocked = {} }
	for _, folder in ipairs(World.folders()) do
		for _, object in ipairs(folder:GetChildren()) do
			local name = object:GetAttribute("Name")
			if name and object:IsA("Model") then
				local geometry = readGeometry(object, identity)
				local model = {
					id = object.Name, name = name, instance = object, isPipe = folder.Name == "Pipes",
					nodes = geometry.nodes, main = geometry.main, ports = {},
				}
				for _, node in ipairs(model.nodes) do
					node.model, node.outgoing, node.incoming = model, {}, {}
					model.ports[node.name] = node
				end
				for _, base in ipairs(geometry.bases) do
					eachCell(base.x, base.z, base.hx, base.hz, function(x, z)
						scan.blocked[cellKey(x, z)] = true
					end)
				end
				scan.models[model.id] = model
				scan.byInstance[object] = model
			end
		end
	end
	-- 遊戲用 ArrowBody<目標編號><目標接口> 標示流向；拆除後可能留著舊編號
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
	return scan
end

-- ═══════════════════════════════════════════════════════════════
--  3. 配方：判斷某個接口會流出／需要哪些物品
-- ═══════════════════════════════════════════════════════════════

local Recipes = { byMachine = {} }

function Recipes.load()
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
			local ok, shop = false, nil
			if shopModule then
				ok, shop = pcall(require, shopModule)
			end
			if ok and type(shop) == "table" and type(shop.recipes) == "table" and #shop.recipes > 0 then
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
end

-- 呼叫遊戲模組的執行緒會失去操作 gethui 介面的權限，所以在獨立執行緒讀完再交回來
function Recipes.loadIsolated()
	local done, ok, value = false, false, nil
	task.spawn(function()
		ok, value = pcall(Recipes.load)
		done = true
	end)
	while not done do
		task.wait()
	end
	if not ok then
		error("讀取遊戲配方失敗：" .. tostring(value), 0)
	end
	Recipes.byMachine = value
end

-- 回傳物品集合；nil 代表不限（倉庫、卡車站等沒有配方的建物）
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
			-- 多接口機器的 Tip 會點名物品；沒被點名的物品屬於沒點名的接口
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

-- 沿管線往上游或下游找到真正的機器接口，合併它們的物品
local function traceItems(node, field)
	local seen, queue, items, head = { [node.model] = true }, { node.model }, {}, 1
	while head <= #queue do
		local model = queue[head]
		head += 1
		for _, port in ipairs(model.nodes) do
			for _, other in ipairs(port.pipe and port[field] or {}) do
				if other.model.isPipe then
					if not seen[other.model] then
						seen[other.model] = true
						table.insert(queue, other.model)
					end
				else
					for name in pairs(Recipes.itemsOf(other) or {}) do
						items[name] = true
					end
				end
			end
		end
	end
	return next(items) and items or nil
end

local function flowsInto(fromModel, target)
	local seen, queue, head = { [fromModel] = true }, { fromModel }, 1
	while head <= #queue do
		local model = queue[head]
		head += 1
		if model == target then
			return true
		end
		for _, port in ipairs(model.nodes) do
			for _, other in ipairs(port.pipe and port.outgoing or {}) do
				if other.model.isPipe and not seen[other.model] then
					seen[other.model] = true
					table.insert(queue, other.model)
				end
			end
		end
	end
	return false
end

-- ═══════════════════════════════════════════════════════════════
--  4. 流向檢測：每個出口都要流得到入口，走不到就找出該反轉的連線
-- ═══════════════════════════════════════════════════════════════

local Flow = {}

-- 頂點是管線接口或規劃中的管件；機器接口只記在它接上的頂點，不能穿過機器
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

-- 從 start 出發能到的頂點。mode：forward 順流、backward 逆流、any 不管方向；skip 是當作剪斷的連線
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

-- 剪斷一條連線後，只有出口的那側必須流向有入口的那側；只有入口的那側必須被供料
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
	-- 兩側都有出口和入口時方向不唯一：只處理「全部流進來」或「全部流出去」的管段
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

-- 還沒被連線佔用的出入面
local function freeFaces(node)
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

-- 被缺口切斷的管段只剩出口或只剩入口，剪斷法判斷不出方向；改成朝最靠近其他管網的開口流
function Flow.orientOpen(graph, scan)
	local groups, groupOf = {}, {}
	for _, entry in ipairs(graph.order) do
		if not groupOf[entry] then
			local seen, queue = reach(entry, "any")
			local sources, sinks = countEnds(queue)
			local group = { members = queue, sources = sources, sinks = sinks, open = {} }
			for member in pairs(seen) do
				groupOf[member] = group
				-- 交叉管的兩條通道分不出哪一面屬於哪條，不當作開口
				if member.ref.model and #member.ref.model.nodes == 1 then
					for _, face in ipairs(freeFaces(member.ref)) do
						table.insert(group.open, { entry = member, face = face })
					end
				end
			end
			table.insert(groups, group)
		end
	end
	-- 還沒接管的機器接口也算缺口的一側
	for _, model in pairs(scan.models) do
		for _, node in ipairs(model.isPipe and {} or model.nodes) do
			local source = node.output and #node.outgoing == 0
			if node.pipe and (source or (node.input and #node.incoming == 0)) then
				local entry = { ref = node, edges = {}, sources = source and { node } or {}, sinks = source and {} or { node } }
				local group = { members = { entry }, sources = #entry.sources, sinks = #entry.sinks, open = {} }
				for _, face in ipairs(node.faces) do
					table.insert(group.open, { entry = entry, face = face })
				end
				table.insert(groups, group)
			end
		end
	end

	local function gapTo(group, opening)
		local best, across = math.huge, nil
		for _, other in ipairs(groups) do
			if other ~= group then
				for _, target in ipairs(other.open) do
					local a, b = opening.entry.ref, target.entry.ref
					if a.liquid == b.liquid and a.type == b.type then
						local facing = opening.face.dir == opposite(target.face.dir)
							and (opening.face.x == target.face.x or opening.face.z == target.face.z)
						local gap = math.abs(opening.face.x - target.face.x) + math.abs(opening.face.z - target.face.z)
						-- 開口朝著同一格（缺一節彎管）也算在對面
						local opposing = facing or gap <= 2
						gap += opposing and 0 or 50
						if gap < best then
							best, across = gap, opposing and { entry = target.entry, group = other } or nil
						end
					end
				end
			end
		end
		return best, across
	end

	-- 缺口對面若是沒接任何機器的殘段，方向要順著這一側：inward 表示從開口往內流
	local function alignStub(start, inward)
		local current, previous = start, nil
		while #current.sources == 0 and #current.sinks == 0 do
			local onward, count = nil, 0
			for _, edge in ipairs(current.edges) do
				if edge ~= previous then
					onward, count = edge, count + 1
				end
			end
			if count ~= 1 or onward.fixed then
				return
			end
			local other = onward.from == current and onward.to or onward.from
			if (inward and onward.from or onward.to) ~= current then
				flip(onward)
			end
			current, previous = other, onward
		end
	end

	for _, group in ipairs(groups) do
		local draining = group.sources > 0 and group.sinks == 0
		if (draining or (group.sinks > 0 and group.sources == 0)) and #group.open > 0 then
			local nearest, across = math.huge, nil
			for _, opening in ipairs(group.open) do
				local gap, target = gapTo(group, opening)
				if gap < nearest then
					nearest, across = gap, target
				end
			end
			if across and (draining and across.group.sinks or across.group.sources) > 0 then
				alignStub(across.entry, draining)
			end
			-- 目前的方向已經通到某個開口就不動
			local settled = false
			for _, opening in ipairs(group.open) do
				local _, connected = reach(opening.entry, draining and "backward" or "forward")
				settled = settled or #connected == #group.members
			end
			if not settled then
				local chosen, chosenGap = nil, math.huge
				for _, opening in ipairs(group.open) do
					local gap = (gapTo(group, opening))
					if not chosen or gap < chosenGap then
						chosen, chosenGap = opening.entry, gap
					end
				end
				local seen, queue, head = { [chosen] = true }, { chosen }, 1
				while head <= #queue do
					local current = queue[head]
					head += 1
					for _, edge in ipairs(current.edges) do
						local other = edge.from == current and edge.to or edge.from
						if not seen[other] then
							seen[other] = true
							table.insert(queue, other)
							if (draining and edge.to or edge.from) ~= current then
								flip(edge)
							end
						end
					end
				end
			end
		end
	end
end

local function without(list, value)
	local index = table.find(list, value)
	if index then
		table.remove(list, index)
	end
end

-- 把反轉寫回掃描結果或規劃中的連線，後面的步驟就會照正確流向計算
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
				-- 前後兩次檢測都反轉同一條時會互相抵銷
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

-- loops：同一個出口的其中一條管只流回機器自己。可能是刻意重複加工，所以只提示不拆
-- dead：產物流不到任何入口；dry：入口接了管，上游卻沒有出口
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

-- 選取範圍以整組相連的管網計算：碰到任何一個選取物件，就整組檢查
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
	if #routes == 0 then
		Flow.orientOpen(graph, scan)
	end
	Flow.apply(graph, reversals)
	return graph
end

-- ═══════════════════════════════════════════════════════════════
--  5. 配對：把沒接上的出口與入口分成一組一組的管網
-- ═══════════════════════════════════════════════════════════════

local Planner = {}

-- 用途相同（Tip 一樣）的兩個入口只要一個有供料就夠
local function hasTwin(node, isFed)
	for _, other in ipairs(node.model.nodes) do
		if other ~= node and other.pipe and other.input and other.liquid == node.liquid
			and node.tip ~= "" and other.tip == node.tip and isFed(other) then
			return true
		end
	end
	return false
end

-- required：真的斷著、需要接的端點；其餘是既有管線上空著的出入面，可以併入
function Planner.terminals(scan, selected)
	local sources, sinks = {}, {}
	local function add(list, node, faces, items, required)
		if #faces > 0 then
			table.insert(list, {
				node = node, model = node.model, faces = faces, items = items, required = required,
				liquid = node.liquid, large = node.large, type = node.type,
			})
		end
	end

	for _, model in pairs(scan.models) do
		if not selected or selected[model.instance] then
			local both, linkedIn, linkedOut = { [true] = 0, [false] = 0 }, false, false
			for _, node in ipairs(model.nodes) do
				if node.pipe then
					linkedIn = linkedIn or #node.incoming > 0
					linkedOut = linkedOut or #node.outgoing > 0
					if not node.input and not node.output then
						both[node.large] += 1
					end
				end
			end
			for _, node in ipairs(model.nodes) do
				if not node.pipe then
					continue
				end
				if node.output then
					-- 已有去路的出口不必再接，但旁邊的斷管需要時可以分給它
					add(sources, node, freeFaces(node), Recipes.itemsOf(node), #node.outgoing == 0)
				elseif node.input then
					if #node.incoming == 0 then
						add(sinks, node, node.faces, Recipes.itemsOf(node), not hasTwin(node, function(other)
							return #other.incoming > 0
						end))
					end
				elseif model.isPipe then
					-- 交叉管有兩條獨立通道，無法判斷哪一面屬於哪條，不自動延伸
					if both[node.large] == 1 then
						local faces = freeFaces(node)
						local upstream, downstream = traceItems(node, "incoming"), traceItems(node, "outgoing")
						if linkedIn then
							add(sources, node, faces, upstream, not linkedOut)
						end
						if linkedOut or (selected and not linkedIn) then
							add(sinks, node, faces, downstream, not linkedIn)
						end
					end
				elseif selected and #node.incoming == 0 then
					add(sinks, node, node.faces, nil, true)
				elseif selected and #node.outgoing == 0 then
					add(sources, node, node.faces, nil, true)
				end
			end
		end
	end

	local function byId(a, b)
		return (tonumber(a.model.id) or 0) < (tonumber(b.model.id) or 0)
	end
	table.sort(sources, byId)
	table.sort(sinks, byId)
	return sources, sinks
end

local function compatible(source, sink, anyItem)
	if source.liquid ~= sink.liquid or source.type ~= sink.type or source.model == sink.model then
		return false
	end
	if source.items and sink.items then
		local shared = false
		for name in pairs(source.items) do
			if sink.items[name] then
				shared = true
				break
			end
		end
		if not shared then
			return false
		end
	elseif not source.items and not sink.items and not anyItem then
		return false
	end
	-- 接回自己的上游會變成迴圈
	return not (source.model.isPipe and sink.model.isPipe and flowsInto(sink.model, source.model))
end

local function gapBetween(a, b)
	local best = math.huge
	for _, fa in ipairs(a.faces) do
		for _, fb in ipairs(b.faces) do
			best = math.min(best, math.abs(fa.x - fb.x) + math.abs(fa.z - fb.z))
		end
	end
	return best
end

-- 兩段既有管線在同一直線上面對面、中間淨空：這是被拆掉的缺口，優先於其他配對
local function facesAcrossGap(source, sink, blocked)
	if not (source.model.isPipe and sink.model.isPipe) then
		return false
	end
	local half = source.large and 2 or 1
	for _, a in ipairs(source.faces) do
		for _, b in ipairs(sink.faces) do
			local dx, dz = b.x - a.x, b.z - a.z
			local forward = dx * DX[a.dir] + dz * DZ[a.dir]
			local sideways = math.abs(dx * DZ[a.dir]) + math.abs(dz * DX[a.dir])
			if b.dir == opposite(a.dir) and sideways == 0 and forward >= 0 then
				local clear = true
				if forward > 0 then
					local alongX = a.dir % 2 == 0
					eachCell(a.x + dx / 2, a.z + dz / 2, alongX and forward / 2 or half, alongX and half or forward / 2, function(x, z)
						clear = clear and not blocked[cellKey(x, z)]
					end)
				end
				if clear then
					return true
				end
			end
		end
	end
	return false
end

function Planner.match(sources, sinks, anyItem, blocked)
	local nets, netOf, pairsList = {}, {}, {}
	for _, source in ipairs(sources) do
		for _, sink in ipairs(sinks) do
			if source.required and sink.required and compatible(source, sink, anyItem) then
				table.insert(pairsList, { source, sink, gapBetween(source, sink), facesAcrossGap(source, sink, blocked) })
			end
		end
	end
	table.sort(pairsList, function(a, b)
		if a[4] ~= b[4] then
			return a[4]
		end
		return a[3] < b[3]
	end)
	local function newNet(source, sink)
		local net = { sources = { source }, sinks = { sink } }
		table.insert(nets, net)
		netOf[source], netOf[sink] = net, net
	end
	-- 先一對一，再讓多出來的出口／入口併入最近而且物品相容的管網
	for _, pair in ipairs(pairsList) do
		if not netOf[pair[1]] and not netOf[pair[2]] then
			newNet(pair[1], pair[2])
		end
	end

	local unmatched = {}
	local function join(list, others, asSource)
		for _, terminal in ipairs(list) do
			if terminal.required and not netOf[terminal] then
				local best, bestGap
				for _, other in ipairs(others) do
					local net = netOf[other]
					local fits = net or not other.required
					for _, member in ipairs(net and (asSource and net.sinks or net.sources) or { other }) do
						if asSource then
							fits = fits and compatible(terminal, member, anyItem)
						else
							fits = fits and compatible(member, terminal, anyItem)
						end
					end
					local gap = fits and gapBetween(terminal, other)
					if gap and (not best or gap < bestGap) then
						best, bestGap = other, gap
					end
				end
				if not best then
					table.insert(unmatched, terminal)
				elseif netOf[best] then
					table.insert(asSource and netOf[best].sources or netOf[best].sinks, terminal)
					netOf[terminal] = netOf[best]
				elseif asSource then
					newNet(terminal, best)
				else
					newNet(best, terminal)
				end
			end
		end
	end
	join(sources, sinks, true)
	join(sinks, sources, false)
	return nets, unmatched
end

-- ═══════════════════════════════════════════════════════════════
--  6. 管件模板與尋路
-- ═══════════════════════════════════════════════════════════════

-- 每個模板轉四個方向，各記下開口（位元遮罩）、尺寸與底座中心相對 Pivot 的偏移
function Planner.catalog(names)
	local catalog = { width = 0, lengths = {}, entries = {} }
	for _, name in ipairs(names) do
		local template = Buildings.Pipes:FindFirstChild(name)
		if not template then
			error("找不到管件模板：" .. name, 0)
		end
		local pivot = template:GetPivot()
		local entry = { template = template, name = name, directional = template:GetAttribute("FORWARDPIPE") == true, price = tonumber(template:GetAttribute("Price")) or 0, turns = {} }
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
			-- 直管的正面是 Pivot 的 -Z；伺服器放下時會自動往正面連，轉錯就會接反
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
			-- 開口只有 ±X 的就是直管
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

-- 狀態是「從某個面往外走」；走到與目標面重合、方向相對時就接上了
local function findPath(starts, goals, catalog, blocked, avoid)
	local goalMap = {}
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local gx1, gx2, gz1, gz2 = math.huge, -math.huge, math.huge, -math.huge
	for _, goal in ipairs(goals) do
		local face = goal.face
		goalMap[faceKey(face.x, face.z, opposite(face.dir))] = goal
		gx1, gx2 = math.min(gx1, face.x), math.max(gx2, face.x)
		gz1, gz2 = math.min(gz1, face.z), math.max(gz2, face.z)
	end
	minX, maxX, minZ, maxZ = gx1, gx2, gz1, gz2
	for _, start in ipairs(starts) do
		minX, maxX = math.min(minX, start.face.x), math.max(maxX, start.face.x)
		minZ, maxZ = math.min(minZ, start.face.z), math.max(maxZ, start.face.z)
	end
	minX, maxX, minZ, maxZ = minX - SEARCH_MARGIN, maxX + SEARCH_MARGIN, minZ - SEARCH_MARGIN, maxZ + SEARCH_MARGIN

	local width, longest = catalog.width, 0
	for length in pairs(catalog.lengths) do
		longest = math.max(longest, length)
	end
	local function estimate(x, z)
		return (math.max(gx1 - x, 0, x - gx2) + math.max(gz1 - z, 0, z - gz2)) / math.max(longest, width)
	end

	-- 回傳通過這塊區域的額外代價；不能放就回傳 nil
	local function areaCost(x, z, hx, hz)
		local extra, free = 0, x - hx >= minX and x + hx <= maxX and z - hz >= minZ and z + hz <= maxZ
		if free then
			eachCell(x, z, hx, hz, function(cx, cz)
				local key = cellKey(cx, cz)
				if blocked[key] then
					free = false
				elseif avoid[key] then
					extra = AVOID_COST
				end
			end)
		end
		return free and extra or nil
	end

	local heap, best, closed = {}, {}, {}
	for _, start in ipairs(starts) do
		local face = start.face
		local key = faceKey(face.x, face.z, face.dir)
		if not best[key] then
			best[key] = 0
			heapPush(heap, estimate(face.x, face.z), { key = key, x = face.x, z = face.z, dir = face.dir, cost = 0, start = start })
		end
	end

	while #heap > 0 do
		local state = heapPop(heap)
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
				local cx, cz = state.x + DX[dir] * length / 2, state.z + DZ[dir] * length / 2
				local alongX = dir % 2 == 0
				local sx, sz = alongX and length or width, alongX and width or length
				local extra = areaCost(cx, cz, sx / 2, sz / 2)
				if not extra then
					return
				end
				local x, z = cx + DX[outDir] * length / 2, cz + DZ[outDir] * length / 2
				local key = faceKey(x, z, outDir)
				local cost = state.cost + 1 + extra + (outDir ~= dir and TURN_COST or 0)
				if not closed[key] and (not best[key] or cost < best[key]) then
					best[key] = cost
					heapPush(heap, cost + estimate(x, z), {
						key = key, x = x, z = z, dir = outDir, cost = cost, from = state,
						piece = { x = cx, z = cz, sx = sx, sz = sz, out = outDir, faces = { [opposite(dir)] = true, [outDir] = true } },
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

-- 只有正方形管件能換成三通／四通
local function openFaces(piece)
	local list = {}
	if piece.sx == piece.sz then
		for dir = 0, 3 do
			if not piece.faces[dir] then
				table.insert(list, {
					face = { x = piece.x + DX[dir] * piece.sx / 2, z = piece.z + DZ[dir] * piece.sz / 2, dir = dir },
					piece = piece,
				})
			end
		end
	end
	return list
end

-- 主管先由最遠的出口鋪到入口，其他出口併入主管，剩下的入口從匯流後的管段分出去
function Planner.route(net, catalog, blocked, avoid)
	local pieces, links = {}, {}
	local usedFaces, joined = {}, {}
	local mainSink = net.sinks[1]
	local function terminalFaces(terminal)
		local list = {}
		for _, face in ipairs(terminal.faces) do
			if not usedFaces[faceKey(face.x, face.z, face.dir)] then
				table.insert(list, { face = face, terminal = terminal })
			end
		end
		return list
	end
	local function append(list, more)
		for _, value in ipairs(more) do
			table.insert(list, value)
		end
		return list
	end
	-- 已經接進這組管網的既有管線，剩下的空面也能當匯入點或分流點
	local function joinedPipeFaces(terminals)
		local list = {}
		for _, terminal in ipairs(terminals) do
			if joined[terminal] and terminal.model.isPipe then
				append(list, terminalFaces(terminal))
			end
		end
		return list
	end
	local function commit(path, start, goal, flow)
		local first = start.piece or start.terminal
		local previous = first
		for _, ref in ipairs({ start, goal }) do
			if ref.piece then
				ref.piece.faces[ref.face.dir] = true
			else
				usedFaces[faceKey(ref.face.x, ref.face.z, ref.face.dir)] = true
				joined[ref.terminal] = true
			end
		end
		for _, piece in ipairs(path) do
			piece.flow = flow
			eachCell(piece.x, piece.z, piece.sx / 2, piece.sz / 2, function(x, z)
				blocked[cellKey(x, z)] = true
			end)
			table.insert(pieces, piece)
			table.insert(links, { from = previous, to = piece })
			previous.next = previous.next or piece
			previous = piece
		end
		local target = goal.piece or goal.terminal
		table.insert(links, { from = previous, to = target })
		previous.next = previous.next or target
		return target
	end

	local function addSource(source)
		local goals = {}
		if joined[mainSink] then
			append(goals, joinedPipeFaces(net.sources))
			append(goals, mainSink.model.isPipe and terminalFaces(mainSink) or {})
		else
			goals = terminalFaces(mainSink)
		end
		for _, piece in ipairs(pieces) do
			append(goals, openFaces(piece))
		end
		local path, start, goal = findPath(terminalFaces(source), goals, catalog, blocked, avoid)
		if not path then
			return false
		end
		local target = commit(path, start, goal, 1)
		while target do
			if target.sx then
				target.flow += 1
			end
			target = target.next
		end
		return true
	end

	local function addSink(sink)
		local most = 0
		for _, piece in ipairs(pieces) do
			most = math.max(most, piece.flow)
		end
		local merged = joinedPipeFaces(net.sinks)
		if #net.sources == 1 then
			append(merged, terminalFaces(net.sources[1]))
		end
		local any = append(joinedPipeFaces(net.sources), merged)
		for _, piece in ipairs(pieces) do
			local faces = openFaces(piece)
			append(any, faces)
			if piece.flow == most then
				append(merged, faces)
			end
		end
		local goals = terminalFaces(sink)
		local path, start, goal = findPath(merged, goals, catalog, blocked, avoid)
		if not path then
			path, start, goal = findPath(any, goals, catalog, blocked, avoid)
		end
		if not path then
			return false
		end
		commit(path, start, goal, start.piece and start.piece.flow or 1)
		return true
	end

	for _, list in ipairs({ net.sources, net.sinks }) do
		for _, terminal in ipairs(list) do
			terminal.next = nil
		end
	end
	table.sort(net.sources, function(a, b)
		return gapBetween(a, mainSink) > gapBetween(b, mainSink)
	end)
	for _, source in ipairs(net.sources) do
		addSource(source)
	end
	for index = 2, #net.sinks do
		addSink(net.sinks[index])
	end
	return { net = net, pieces = pieces, links = links, joined = joined, catalog = catalog, addSource = addSource, addSink = addSink }
end

-- 原本的管網走不通時，改併入其他物品相容、而且已經鋪好的管網
local function rescue(terminal, asSource, routes, anyItem)
	local candidates = {}
	for _, route in ipairs(routes) do
		if #route.links > 0 and not route.joined[terminal] then
			local fits, gap = true, math.huge
			for _, member in ipairs(asSource and route.net.sinks or route.net.sources) do
				if asSource then
					fits = fits and compatible(terminal, member, anyItem)
				else
					fits = fits and compatible(member, terminal, anyItem)
				end
				gap = math.min(gap, gapBetween(terminal, member))
			end
			if fits then
				table.insert(candidates, { route = route, gap = gap })
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.gap < b.gap
	end)
	for _, candidate in ipairs(candidates) do
		local route = candidate.route
		if (asSource and route.addSource or route.addSink)(terminal) then
			table.insert(asSource and route.net.sources or route.net.sinks, terminal)
			return true
		end
	end
	return false
end

-- 直管的正面要和流向一致。大型管的正面規則沒有現場資料可以驗證，不自動拆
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
				-- 繞底座中心轉半圈，佔用的格子不變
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

local function isLocked(name)
	local template = Buildings.Pipes:FindFirstChild(name)
	return template ~= nil and template:GetAttribute("ResearchLocked") == true
end

function Planner.build(selected, tier)
	local scan = World.scan()
	-- 先把既有管線的流向修正到掃描結果上，斷點才會被判成正確的出口或入口
	local reversals = {}
	Flow.fix(scan, {}, selected, reversals)
	local sources, sinks = Planner.terminals(scan, selected)
	local allSources, allSinks = sources, sinks
	if selected then
		allSources, allSinks = Planner.terminals(scan, nil)
	end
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

	local anyItem = selected ~= nil
	local nets, unmatched = Planner.match(sources, sinks, anyItem, scan.blocked)
	local plan = { routes = {}, unmatched = unmatched, failed = {}, reversals = reversals, pieceCount = 0, linkCount = 0, price = 0, locked = {} }
	local catalogs, routes = {}, {}
	for _, net in ipairs(nets) do
		local first = net.sources[1]
		local names = first.large and FAMILIES.large or FAMILIES[first.liquid and "fluid" or "item"][tier]
		if not first.large and tier > 1 and isLocked(names[1]) then
			names = FAMILIES[first.liquid and "fluid" or "item"][1]
			plan.downgraded = first.liquid and "流體" or "物品"
		end
		catalogs[names] = catalogs[names] or Planner.catalog(names)
		local catalog = catalogs[names]

		local own, avoid = {}, {}
		for _, list in ipairs({ net.sources, net.sinks }) do
			for _, terminal in ipairs(list) do
				own[terminal.node] = true
			end
		end
		for _, list in ipairs({ allSources, allSinks }) do
			for _, terminal in ipairs(list) do
				if terminal.required and not own[terminal.node] then
					for _, face in ipairs(terminal.faces) do
						avoid[cellKey(face.x + DX[face.dir], face.z + DZ[face.dir])] = true
					end
				end
			end
		end

		table.insert(routes, Planner.route(net, catalog, scan.blocked, avoid))
	end

	-- 逐一核對每個斷點是否真的接進某組管網；沒接到的先嘗試併入別組，再不行就列出來
	local settled, fed = {}, {}
	for _, route in ipairs(routes) do
		for terminal in pairs(route.joined) do
			fed[terminal.node] = true
		end
	end
	local function spare(terminal)
		return terminal.node.input and hasTwin(terminal.node, function(other)
			return fed[other]
		end)
	end
	for index = #unmatched, 1, -1 do
		settled[unmatched[index]] = true
		if spare(unmatched[index]) then
			table.remove(unmatched, index)
		end
	end
	for _, side in ipairs({ { sources, true }, { sinks, false } }) do
		for _, terminal in ipairs(side[1]) do
			for _, route in ipairs(routes) do
				settled[terminal] = settled[terminal] or route.joined[terminal]
			end
			if terminal.required and not settled[terminal] and not spare(terminal) and not rescue(terminal, side[2], routes, anyItem) then
				table.insert(plan.failed, terminal)
			end
		end
	end

	-- 連同規劃中的管再檢查一次，補上缺口後才看得出方向的管段也會修正
	local graph = Flow.fix(scan, routes, selected, reversals)
	plan.flow = Flow.inspect(graph)
	plan.replacements = {}
	for _, replacement in ipairs(wrongFacing(graph)) do
		if replacement.template and not isLocked(replacement.template.Name) then
			table.insert(plan.replacements, replacement)
			plan.price += tonumber(replacement.template:GetAttribute("Price")) or 0
		end
	end
	for _, route in ipairs(routes) do
		for _, piece in ipairs(route.pieces) do
			local entry, turn, shape = pickTemplate(route.catalog, piece)
			if not entry then
				error("沒有符合這個形狀的管件", 0)
			end
			piece.template = entry.template
			piece.cframe = CFrame.new(piece.x - shape.x, GROUND_Y, piece.z - shape.z) * CFrame.Angles(0, turn * math.pi / 2, 0)
			plan.price += entry.price
			if isLocked(entry.name) then
				plan.locked[entry.name] = true
			end
		end
		plan.pieceCount += #route.pieces
		plan.linkCount += #route.links
		if #route.links > 0 then
			table.insert(plan.routes, route)
		end
	end
	return plan
end

-- ═══════════════════════════════════════════════════════════════
--  7. 接電規劃：來源 → 目標
-- ═══════════════════════════════════════════════════════════════

local Wiring = {}

-- 與遊戲 WireUtils.GetWireRange 相同的規則
local function wireRange(part)
	local range = part:GetAttribute("WireRange")
	if range then
		return range
	end
	return (workspace:GetAttribute("Difficulty") or 0) >= 4 and 60 or 40
end

-- 方向：from 不能是輸入口，to 不能是輸出口；距離用 from 的上限
local function canWire(from, to)
	if from.input or to.output or from.type ~= to.type then
		return false, false
	end
	return true, flatDistance(from.position, to.position) <= wireRange(from.part)
end

local function linked(a, b)
	return table.find(a.outgoing, b) ~= nil or table.find(b.outgoing, a) ~= nil
end

-- 無方向的接點（電線桿 ConnectorA/B…）是同一束線，要一起接；有方向的接口各自獨立
-- names 限定只用哪些節點；只有一個電力節點的物件不受影響
local function wireGroups(model, names)
	local groups, bundles, count = {}, {}, 0
	for _, node in ipairs(model.nodes) do
		count += node.pipe and 0 or 1
	end
	for _, node in ipairs(model.nodes) do
		if not node.pipe and (not names or count < 2 or names[node.name]) then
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
	end
	return groups
end

-- 同名節點是同一條線路（A 接 A、B 接 B）；沒有同名節點時，單一節點接到對方每個節點
local function pairGroups(hub, target)
	local same, every = {}, {}
	for _, a in ipairs(hub) do
		for _, b in ipairs(target) do
			table.insert(every, { a, b })
			if a.name == b.name then
				table.insert(same, { a, b })
			end
		end
	end
	if #same > 0 then
		return same
	end
	return (#hub == 1 or #target == 1) and every or {}
end

-- 只有輸出口的物件（風機、發電機、太陽能板）
local function isGenerator(model)
	local outputs, others = 0, 0
	for _, node in ipairs(model.nodes) do
		if not node.pipe then
			if node.output then
				outputs += 1
			else
				others += 1
			end
		end
	end
	return outputs > 0 and others == 0
end

-- 每個目標接到最合適的來源；多台發電機接同一根電線桿時，剩下的發電機也各自接上
-- nodeNames.source／nodeNames.target：指定的節點名稱集合，nil 代表全部節點
function Wiring.plan(hubSet, targetSet, skipPowered, nodeNames)
	local scan = World.scan()
	local plan = { wires = {}, connected = 0, already = 0, tooFar = {}, noPort = {} }
	local usage, wired = {}, {}

	local function hubsOf(set, names)
		local hubs = {}
		for instance in pairs(set) do
			local model = scan.byInstance[instance]
			for _, group in ipairs(model and wireGroups(model, names) or {}) do
				table.insert(hubs, { model = model, group = group })
				usage[group] = #group[1].outgoing + #group[1].incoming
			end
		end
		return hubs
	end

	local function attach(model, hubs, names)
		local choice, sawPort, sawFar, sawLinked = nil, false, false, false
		for _, target in ipairs(wireGroups(model, names)) do
			local node = target[1]
			for _, hub in ipairs(hubs) do
				local wires, legal, near, existing = {}, hub.model ~= model, true, 0
				for _, pair in ipairs(legal and pairGroups(hub.group, target) or {}) do
					local a, b = pair[1], pair[2]
					-- 已接好的節點跳過，只補同一束裡缺的
					if linked(a, b) then
						existing += 1
						continue
					end
					local fits, inRange = canWire(a, b)
					if not (fits and inRange) then
						local reverseFits, reverseRange = canWire(b, a)
						if reverseFits and (reverseRange or not fits) then
							a, b, fits, inRange = b, a, true, reverseRange
						end
					end
					legal, near = legal and fits, near and inRange
					table.insert(wires, { a, b })
				end
				sawLinked = sawLinked or (existing > 0 and #wires == 0)
				if legal and #wires > 0 then
					sawPort = true
					local powered = (node.input and #node.incoming > 0) or (node.output and #node.outgoing > 0)
					if powered and skipPowered then
						sawLinked = true
					elseif not near then
						sawFar = true
					else
						-- 先用空著的接口，再比距離與來源目前的負載
						local score = flatDistance(hub.group[1].position, node.position) + usage[hub.group] * 0.5 + (powered and 1000 or 0)
						if not choice or score < choice.score then
							choice = { wires = wires, score = score, hub = hub }
						end
					end
				end
			end
		end
		if choice and not (sawLinked and skipPowered) then
			for _, wire in ipairs(choice.wires) do
				table.insert(plan.wires, { from = wire[1].part, to = wire[2].part })
			end
			usage[choice.hub.group] += 1
			wired[choice.hub.model] = true
			plan.connected += 1
			return "ok"
		end
		return sawLinked and "linked" or sawFar and "far" or not sawPort and "none" or "ok"
	end

	local pending, generators = {}, {}
	for instance in pairs(targetSet) do
		if scan.byInstance[instance] and not hubSet[instance] then
			table.insert(pending, scan.byInstance[instance])
		end
	end
	for instance in pairs(hubSet) do
		local model = scan.byInstance[instance]
		if model and isGenerator(model) then
			table.insert(generators, model)
		end
	end
	local states = {}
	local hubs = hubsOf(hubSet, nodeNames.source)
	for _, model in ipairs(pending) do
		states[model] = attach(model, hubs, nodeNames.target)
	end
	local receivers = hubsOf(targetSet, nodeNames.target)
	for _, model in ipairs(generators) do
		if not wired[model] then
			states[model] = attach(model, receivers, nodeNames.source)
			-- 目標已經由其他發電機接上，就不算太遠或沒有接口
			for _, target in ipairs(pending) do
				if wired[target] and states[target] == "far" then
					states[target] = "ok"
				end
			end
		end
	end
	for model, state in pairs(states) do
		if state == "linked" then
			plan.already += 1
		elseif state == "far" then
			table.insert(plan.tooFar, model.instance)
		elseif state == "none" then
			table.insert(plan.noPort, model.instance)
		end
	end
	return plan
end

-- ═══════════════════════════════════════════════════════════════
--  8. 執行：放置管件、接管、接電（這一節才會送遠程）
-- ═══════════════════════════════════════════════════════════════

local App = { alive = true, busy = false, cancel = false, tier = 1, skipPowered = true, placed = {}, connections = {} }
local Executor = {}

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

-- PipeBind／WireBind 對已連線的接口會變成拆線，所以每次都先看現況再送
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

-- 已經接成相反方向時先拆再接，等於反轉流向
local function connect(remote, from, to)
	if hasArrow(from, to) then
		return true
	end
	if hasArrow(to, from) then
		local removed, reason = toggleLink(remote, to, from, false)
		if not removed then
			return false, "反轉失敗：" .. reason
		end
		task.wait(ACTION_DELAY)
		-- 伺服器收到反向的要求時可能已經直接轉好
		if hasArrow(from, to) then
			return true
		end
	end
	return toggleLink(remote, from, to, true)
end

local function placePiece(piece)
	local folder = workspace.Plots:FindFirstChild("Pipes")
	local before = {}
	for _, model in ipairs(folder and folder:GetChildren() or {}) do
		before[model] = true
	end
	-- 第 6 個參數要求不要自動連接，但伺服器仍會依直管正面連上，所以放完還要核對方向
	local ok, result = pcall(function()
		return PlacementSystem.PlaceBind:InvokeServer(piece.template, piece.cframe, nil, true, true, false)
	end)
	if not ok or result == false then
		return nil
	end
	return waitFor(3, function()
		folder = folder or workspace.Plots:FindFirstChild("Pipes")
		for _, model in ipairs(folder and folder:GetChildren() or {}) do
			if not before[model] and model:GetAttribute("Name") == piece.template.Name
				and flatDistance(model:GetPivot().Position, piece.cframe.Position) < 0.5 then
				for _, part in ipairs(model:GetChildren()) do
					if part:GetAttribute("IsPipeNode") == true then
						return part
					end
				end
			end
		end
		return nil
	end)
end

-- 伺服器自動連上、但不在規劃裡的連線，會讓新管接到旁邊不相干的管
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
				if not App.cancel and not wanted and hasArrow(from, to) then
					local ok, reason = toggleLink(PlacementSystem.PipeBind, from, to, false)
					if not ok then
						table.insert(problems, string.format("%s → %s 多餘的連線拆不掉：%s", from.Parent.Name, to.Parent.Name, reason))
					end
					task.wait(ACTION_DELAY)
				end
			end
		end
	end
end

-- 一次只處理一節：刪除 → 以正確方向重放 → 接回前後。失敗就停手，最多留下一個缺口
function Executor.replace(plan, report)
	local done, problems = 0, {}
	local function swap(node, part)
		local old, new = node.model.instance, part.Parent
		node.part, node.model.instance = part, new
		local index = table.find(App.placed, old)
		if index then
			App.placed[index] = new
		end
		return old, new
	end
	local swapped = {}
	for _, item in ipairs(plan.replacements) do
		if App.cancel then
			break
		end
		local node = item.node
		local old = node.model.instance
		PlacementSystem.Delete:FireServer(old)
		if not waitFor(3, function() return not old:IsDescendantOf(workspace) end) then
			table.insert(problems, old.Name .. " 刪不掉")
			break
		end
		task.wait(ACTION_DELAY)
		local part = placePiece(item)
		if not part then
			task.wait(0.5)
			part = placePiece(item)
		end
		if not part then
			table.insert(problems, string.format("(%d, %d) 刪除後放不回去", node.model.main.x, node.model.main.z))
			break
		end
		local _, new = swap(node, part)
		swapped[old] = new
		for _, link in ipairs({ { node.incoming, true }, { node.outgoing, false } }) do
			for _, other in ipairs(link[1]) do
				task.wait(ACTION_DELAY)
				local from, to = link[2] and other.part or part, link[2] and part or other.part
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
		report(string.format("重放直管：%d / %d", done, #plan.replacements), done, #plan.replacements)
		task.wait(ACTION_DELAY)
	end
	return done, problems, swapped
end

-- 第一條就失敗代表規則不如預期，立刻停手，不要把整條管都拆開
function Executor.reverse(plan, report)
	local done, problems = 0, {}
	for _, reversal in ipairs(plan.reversals) do
		if App.cancel then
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
		task.wait(ACTION_DELAY)
	end
	return done, problems
end

function Executor.pipes(plan, report)
	local linkedCount, placedCount, problems = 0, 0, {}
	local planned = {}
	if #plan.routes > 0 then
		table.clear(App.placed)
	end
	for _, route in ipairs(plan.routes) do
		local parts = {}
		local function partOf(ref)
			if ref.node then
				return ref.node.part
			end
			if parts[ref] == nil then
				-- 放不下就記成 false，後面的連線不再重試
				parts[ref] = placePiece(ref) or false
				if parts[ref] then
					placedCount += 1
					table.insert(App.placed, parts[ref].Parent)
				else
					table.insert(problems, string.format("(%d, %d) 放不下管件", ref.x, ref.z))
				end
				task.wait(ACTION_DELAY)
			end
			return parts[ref]
		end
		for _, link in ipairs(route.links) do
			if App.cancel then
				return linkedCount, placedCount, problems
			end
			local from, to = partOf(link.from), partOf(link.to)
			-- 一處失敗不影響同一組其他管段，最後的複查會標出缺口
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
			report(string.format("接管中：%d / %d", linkedCount, plan.linkCount), linkedCount, plan.linkCount)
			task.wait(ACTION_DELAY)
		end
	end
	if #plan.routes > 0 then
		dropStrayLinks(planned, App.placed, problems)
	end
	return linkedCount, placedCount, problems
end

function Executor.wires(plan, report)
	local done, problems = 0, {}
	for _, wire in ipairs(plan.wires) do
		if App.cancel then
			break
		end
		local ok, reason = connect(PlacementSystem.WireBind, wire.from, wire.to)
		if ok then
			done += 1
		else
			table.insert(problems, string.format("%s → %s %s", wire.from.Parent.Name, wire.to.Parent.Name, reason))
		end
		report(string.format("接電中：%d / %d", done, #plan.wires), done, #plan.wires)
		task.wait(ACTION_DELAY)
	end
	return done, problems
end

-- ═══════════════════════════════════════════════════════════════
--  9. 預覽與選取
-- ═══════════════════════════════════════════════════════════════

local COLORS = {
	panel = Color3.fromRGB(15, 23, 42), card = Color3.fromRGB(27, 35, 54), row = Color3.fromRGB(51, 65, 85),
	border = Color3.fromRGB(71, 85, 105), text = Color3.fromRGB(248, 250, 252), dim = Color3.fromRGB(176, 188, 206),
	go = Color3.fromRGB(34, 197, 94), onGo = Color3.fromRGB(15, 23, 42), stop = Color3.fromRGB(185, 28, 28),
	active = Color3.fromRGB(37, 99, 235), good = Color3.fromRGB(74, 222, 128), warn = Color3.fromRGB(251, 191, 36),
	pipe = Color3.fromRGB(90, 200, 255), source = Color3.fromRGB(255, 205, 70), target = Color3.fromRGB(110, 225, 145),
	fluid = Color3.fromRGB(70, 170, 255), item = Color3.fromRGB(255, 165, 70), problem = Color3.fromRGB(255, 70, 70),
	reverse = Color3.fromRGB(190, 90, 255),
}

local container
local ghosts
local setStatus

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

local function clearGhosts()
	if ghosts then
		ghosts:Destroy()
		ghosts = nil
	end
end

local function newGhosts()
	clearGhosts()
	ghosts = Instance.new("Folder")
	ghosts.Name = "PipeWireAutoPreview"
	ghosts.Parent = workspace
end

local function ghostBlock(cframe, size, color)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color, part.Transparency = color, 0.4
	part.Size, part.CFrame = size, cframe
	part.Parent = ghosts
	return part
end

-- 接不上的接口：紅色方塊加文字，不只靠顏色分辨
local function markProblem(terminal, text)
	local part = ghostBlock(CFrame.new(terminal.node.position + Vector3.new(0, 3, 0)), Vector3.new(1.6, 4, 1.6), COLORS.problem)
	local board = Instance.new("BillboardGui")
	board.Size, board.StudsOffset, board.AlwaysOnTop = UDim2.fromOffset(120, 24), Vector3.new(0, 3.5, 0), true
	local label = Instance.new("TextLabel")
	label.Size, label.Text, label.TextSize, label.Font = UDim2.fromScale(1, 1), text, 13, Enum.Font.GothamBold
	label.TextColor3, label.BackgroundColor3, label.BackgroundTransparency = COLORS.text, COLORS.stop, 0.1
	label.Parent = board
	board.Parent = part
end

local function showProblems(plan)
	for _, terminal in ipairs(plan.failed) do
		markProblem(terminal, "沒有路可走")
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

-- 兩片斜板組成箭頭，指向修正後的流向
local function flowArrow(a, b)
	local direction = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if direction.Magnitude < 0.1 then
		return
	end
	local tip = Vector3.new((a.X + b.X) / 2, 4.2, (a.Z + b.Z) / 2) + direction.Unit * 0.5
	local facing = CFrame.lookAt(tip, tip + direction)
	for _, side in ipairs({ -1, 1 }) do
		ghostBlock(facing * CFrame.Angles(0, side * math.rad(40), 0) * CFrame.new(0, 0, 0.7), Vector3.new(0.3, 0.3, 1.4), COLORS.reverse)
	end
end

local function showPipeGhosts(plan)
	newGhosts()
	for _, route in ipairs(plan.routes) do
		local color = route.net.sources[1].liquid and COLORS.fluid or COLORS.item
		for _, piece in ipairs(route.pieces) do
			ghostBlock(CFrame.new(piece.x, 3, piece.z), Vector3.new(piece.sx - 0.6, 0.8, piece.sz - 0.6), color)
		end
		for terminal in pairs(route.joined) do
			local isSource = table.find(route.net.sources, terminal) ~= nil
			ghostBlock(CFrame.new(terminal.node.position + Vector3.new(0, 1.5, 0)), Vector3.one, isSource and COLORS.source or COLORS.target)
		end
	end
	for _, reversal in ipairs(plan.reversals) do
		flowArrow(reversal.from.position, reversal.to.position)
	end
	for _, item in ipairs(plan.replacements) do
		local main = item.node.model.main
		ghostBlock(CFrame.new(main.x, 3.6, main.z), Vector3.new(main.hx * 2 - 0.4, 0.3, main.hz * 2 - 0.4), COLORS.reverse)
		flowArrow(item.node.position - item.flow, item.node.position + item.flow)
	end
	showProblems(plan)
end

local function showWireGhosts(plan)
	newGhosts()
	for _, wire in ipairs(plan.wires) do
		local a, b = wire.from.Position, wire.to.Position
		local length = (b - a).Magnitude
		if length > 0.1 then
			ghostBlock(CFrame.lookAt((a + b) / 2, b), Vector3.new(0.25, 0.25, length), COLORS.source)
		end
	end
end

local Selection = {
	sets = { pipe = {}, source = {}, target = {} }, boxes = {},
	nodes = { source = nil, target = nil }, -- 指定的節點名稱集合；nil 代表全部節點
	kind = nil, starting = false, connections = {},
}

local MAX_NODE_LABELS = 60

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

-- 這一側選到的多節點物件，所有可以挑的節點名稱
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

-- 點擊位置對準的節點；畫面上兩個節點疊在一起分不清楚時回傳 nil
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

local function labelNode(part, color, chosen)
	local board = Instance.new("BillboardGui")
	board.Adornee, board.AlwaysOnTop, board.Size = part, true, UDim2.fromOffset(#shortName(part.Name) > 2 and 72 or 22, 18)
	local label = Instance.new("TextLabel")
	label.Size, label.Text, label.TextSize, label.Font = UDim2.fromScale(1, 1), shortName(part.Name), 12, Enum.Font.GothamBold
	label.BackgroundColor3, label.TextColor3 = chosen and color or COLORS.row, chosen and COLORS.panel or COLORS.text
	label.BackgroundTransparency, label.TextTruncate = chosen and 0 or 0.35, Enum.TextTruncate.AtEnd
	label.Parent = board
	board.Parent = container
	table.insert(Selection.boxes, board)
end

function Selection.refresh()
	for _, box in ipairs(Selection.boxes) do
		box:Destroy()
	end
	table.clear(Selection.boxes)
	for kind, set in pairs(Selection.sets) do
		for instance in pairs(set) do
			if instance.Parent then
				local box = Instance.new("SelectionBox")
				box.Adornee, box.Color3, box.LineThickness = instance, COLORS[kind], 0.08
				box.Parent = container
				table.insert(Selection.boxes, box)
			end
		end
	end
	local labels = 0
	for _, kind in ipairs({ "source", "target" }) do
		local _, available = Selection.nodeNames(kind)
		local chosen = Selection.nodes[kind]
		-- 換成別種物件後，已經不存在的節點名稱不能留著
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
					labelNode(part, COLORS[kind], not chosen or chosen[part.Name] == true)
				end
			end
		end
	end
	App.refresh()
end

function Selection.clear(...)
	for _, kind in ipairs({ ... }) do
		table.clear(Selection.sets[kind])
	end
	clearGhosts()
	Selection.refresh()
end

-- 沒有對應接口的物件（地基、牆…）框選到也不收
local function hasPort(model, pipe)
	for _, part in ipairs(model:GetChildren()) do
		if part:GetAttribute("IsPipeNode") == pipe then
			return true
		end
	end
	return false
end

-- 接電時同一個物件只能是來源或目標其中之一
function Selection.apply(models, toggle)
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
	setStatus(text .. "\n可以繼續選，選完按「完成選取」", added + removed > 0 and COLORS.good or COLORS.warn)
end

-- 直接點節點：還沒選的物件先加入，再切換這個節點
function Selection.pickNode(kind, model, name)
	if not Selection.sets[kind][model] then
		Selection.apply({ model }, false)
		-- 先前已經挑過同一個節點時保持選取，不要被切換掉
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
	setStatus(#chosen > 0 and "使用節點：" .. table.concat(chosen, "、") or "使用全部節點", COLORS.good)
end

-- ── 遊戲原生的刪除工具：只借它的點選與框選，確認框一律按「取消」，不碰刪除鈕 ──

local Native = {}

local function childAt(root, ...)
	for _, name in ipairs({ ... }) do
		root = root and root:FindFirstChild(name)
	end
	return root
end

function Native.find()
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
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

-- 遊戲的回呼會讓執行緒失去操作 gethui 的權限，所以另開執行緒
function Native.click(object)
	task.spawn(function()
		firesignal(object.MouseButton1Click)
	end)
end

-- 等開啟動畫跑完再按取消；沒關掉就再試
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

-- 放開滑鼠後框選用的 Part 會被移出場景；用它的範圍重算遊戲選到的同一批建物
function Native.dragged(confirmText)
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

function Selection.stop()
	if not Selection.kind then
		return
	end
	Selection.kind = nil
	for _, connection in ipairs(Selection.connections) do
		connection:Disconnect()
	end
	table.clear(Selection.connections)
	local native = Native.find()
	if native and native.equipped.Value == "Delete" then
		task.spawn(function()
			-- 確認框開著時遊戲不讓收工具
			waitFor(2, function() return not native.confirm.Enabled end)
			if not Selection.kind and native.equipped.Value == "Delete" then
				Native.click(native.button)
			end
		end)
	end
	App.refresh()
end

function Selection.start(kind)
	local native = Native.find()
	if not native then
		setStatus("找不到遊戲的刪除工具，無法選取", COLORS.warn)
		return
	end
	if native.confirm.Enabled then
		setStatus("請先關閉遊戲的刪除確認框", COLORS.warn)
		return
	end
	if Selection.kind then
		-- 換另一組選取時工具已經拿著，只換目的清單
		Selection.kind = kind
		App.refresh()
		setStatus("左鍵點物件，或從空地拖曳框選", COLORS.text)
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
		if not App.alive then
			return
		end
		if not ready then
			setStatus("遊戲目前不允許切換工具，請稍後再試", COLORS.warn)
			return
		end
	end
	Selection.kind = kind

	-- 點選：紅色 Highlight 出現就記下，並立刻重置工具；否則再點同一個物件會真的被拆除
	table.insert(Selection.connections, workspace.Plots.DescendantAdded:Connect(function(object)
		if object:IsA("Highlight") and object.FillColor == Color3.new(1, 0, 0) then
			local model = World.modelOf(object)
			local kind = Selection.kind
			local nodeName = model and kind and kind ~= "pipe" and nodeUnderMouse(model) or nil
			-- 等遊戲這次的點擊處理完再重置，仍在下一次點擊之前
			task.defer(function()
				native.event:Fire("unequip")
				if Selection.kind then
					native.event:Fire("equip")
					if model and nodeName and Selection.kind == kind then
						Selection.pickNode(kind, model, nodeName)
					elseif model then
						Selection.apply({ model }, true)
					end
				end
			end)
		end
	end))
	-- 框選：確認框一打開就讀取範圍，再替使用者按取消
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
	App.refresh()
	setStatus("左鍵點物件，或從空地拖曳框選\n選完按「完成選取」；再點一次同一個物件是取消選取", COLORS.text)
end

-- ═══════════════════════════════════════════════════════════════
--  10. 介面
-- ═══════════════════════════════════════════════════════════════

local WIDTH, PAD, GAP, ROW_HEIGHT = 320, 12, 8, 36

local gui, panel, body, statusLabel, statusBar, progress
local tabs, pages, widgets = {}, {}, {}
local currentPage = "pipe"
local undoArmed = false

local function make(class, props, parent)
	local object = Instance.new(class)
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function setStatus(text, color)
	if statusLabel then
		statusLabel.Text = text
		statusLabel.TextColor3 = color or COLORS.dim
		statusBar.BackgroundColor3 = color or COLORS.border
	end
end

local function setProgress(done, total)
	if progress then
		progress.Parent.Visible = total > 0
		progress.Size = UDim2.fromScale(total > 0 and done / total or 0, 1)
	end
end

local function report(text, done, total)
	setStatus(text, COLORS.text)
	setProgress(done, total)
end

local function list(parent, direction, gap)
	return make("UIListLayout", {
		FillDirection = direction, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

local function order(parent)
	return #parent:GetChildren()
end

local function button(parent, text, width, color, onClick)
	local object = make("TextButton", {
		Text = text, Size = UDim2.new(width, width < 1 and -GAP / 2 or 0, 1, 0), BackgroundColor3 = color,
		TextColor3 = color == COLORS.go and COLORS.onGo or COLORS.text, Font = Enum.Font.GothamMedium, TextSize = 14,
		BorderSizePixel = 0, AutoButtonColor = true, LayoutOrder = order(parent), TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, object)
	table.insert(App.connections, object.Activated:Connect(onClick))
	return object
end

local function row(parent)
	local object = make("Frame", { Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, LayoutOrder = order(parent) }, parent)
	list(object, Enum.FillDirection.Horizontal, GAP)
	return object
end

local function caption(parent, text)
	return make("TextLabel", {
		Text = text, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, TextColor3 = COLORS.dim, LayoutOrder = order(parent),
		Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function setEnabled(object, enabled)
	object.Active, object.AutoButtonColor = enabled, enabled
	object.Interactable = enabled
	object.BackgroundTransparency = enabled and 0 or 0.6
	object.TextTransparency = enabled and 0 or 0.5
end

function App.refresh()
	if not gui then
		return
	end
	for name, page in pairs(pages) do
		page.Visible = name == currentPage
		tabs[name].BackgroundColor3 = name == currentPage and COLORS.active or COLORS.card
	end
	local counts = {}
	for kind, set in pairs(Selection.sets) do
		counts[kind] = setCount(set)
		local pick = widgets[kind]
		local picking = Selection.kind == kind
		pick.Text = picking and string.format("完成選取（%d）", counts[kind])
			or string.format("%s（%d）", kind == "pipe" and "選取範圍" or kind == "source" and "選取來源" or "選取目標", counts[kind])
		pick.BackgroundColor3 = picking and COLORS.active or COLORS.row
		setEnabled(pick, not App.busy)
		setEnabled(widgets[kind .. "Clear"], not App.busy and counts[kind] > 0)
	end
	for _, kind in ipairs({ "source", "target" }) do
		local names, chosen = Selection.nodeNames(kind), Selection.nodes[kind]
		local chips = widgets[kind .. "Nodes"]
		chips.frame.Visible = #names > 0
		for index, chip in ipairs(chips.list) do
			local name = names[index - 1]
			local on = index == 1 and not chosen or (chosen ~= nil and name ~= nil and chosen[name] == true)
			chips.names[index] = name
			chip.Visible = index == 1 or name ~= nil
			chip.Text = index == 1 and "全部節點" or name and shortName(name) or ""
			chip.BackgroundColor3 = on and COLORS.active or COLORS.row
			setEnabled(chip, not App.busy)
		end
	end
	widgets.pipeCaption.Text = counts.pipe == 0 and "2. 範圍：整個廠區（可不選）" or "2. 範圍：只處理選取的物件"
	for tier, object in ipairs(widgets.tiers) do
		object.BackgroundColor3 = App.tier == tier and COLORS.active or COLORS.row
		setEnabled(object, not App.busy)
	end
	setEnabled(widgets.pipePreview, not App.busy)
	setEnabled(widgets.pipeStart, not App.busy)
	widgets.undo.Text = undoArmed and string.format("再按一次，拆除 %d 節", #App.placed) or "拆除上次鋪的管"
	widgets.undo.BackgroundColor3 = undoArmed and COLORS.stop or COLORS.row
	setEnabled(widgets.undo, not App.busy and #App.placed > 0)

	local wiresReady = not App.busy and counts.source > 0 and counts.target > 0
	setEnabled(widgets.wirePreview, wiresReady)
	setEnabled(widgets.wireStart, wiresReady)
	widgets.powered.Text = App.skipPowered and "已接電的機器：略過" or "已接電的機器：照接"
	setEnabled(widgets.powered, not App.busy)
	widgets.stop.Visible = App.busy
end

local function run(job)
	if App.busy then
		return
	end
	Selection.stop()
	App.busy, App.cancel, undoArmed = true, false, false
	App.refresh()
	task.spawn(function()
		local ok, err = pcall(job)
		App.busy = false
		if not App.alive then
			return
		end
		setProgress(0, 0)
		if not ok then
			setStatus("發生錯誤：" .. tostring(err), COLORS.warn)
			warn("[管線電線自動化] " .. tostring(err))
		end
		App.refresh()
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
	if #plan.replacements > 0 then
		table.insert(lines, string.format("管身朝錯方向 %d 節，會刪除後重放", #plan.replacements))
	end
	if #plan.routes > 0 then
		table.insert(lines, string.format("新放 %d 節管、接 %d 條", plan.pieceCount, plan.linkCount))
	end
	if plan.price > 0 then
		table.insert(lines, string.format("費用約 $%d", plan.price))
	end
	if plan.downgraded then
		table.insert(lines, plan.downgraded .. " 2 級管還沒解鎖，這部分改用 1 級")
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
	return Planner.build(setCount(set) > 0 and set or nil, App.tier)
end

local function planColor(plan)
	return openCount(plan) == 0 and not next(plan.locked) and COLORS.good or COLORS.warn
end

local function previewPipes()
	run(function()
		local plan = makePlan()
		showPipeGhosts(plan)
		setStatus(describePlan(plan), planColor(plan))
	end)
end

local function startPipes()
	run(function()
		local plan = makePlan()
		showPipeGhosts(plan)
		if not hasWork(plan) or next(plan.locked) then
			setStatus(describePlan(plan), planColor(plan))
			return
		end
		-- 前一步有問題就不往下做，但仍然複查，讓留下的缺口標出來
		local replaced, problems, swapped = Executor.replace(plan, report)
		local chosen = Selection.sets.pipe
		for old, new in pairs(swapped) do
			if chosen[old] then
				chosen[old], chosen[new] = nil, true
			end
		end
		local reversed, linkedCount, placedCount = 0, 0, 0
		if #problems == 0 and not App.cancel then
			reversed, problems = Executor.reverse(plan, report)
		end
		if #problems == 0 and not App.cancel then
			linkedCount, placedCount, problems = Executor.pipes(plan, report)
		end
		local text = string.format("%s：重放 %d 節，反轉 %d 條，新放 %d 節，接上 %d / %d 條",
			App.cancel and "已停止" or #problems > 0 and "中途有問題" or "完成", replaced, reversed, placedCount, linkedCount, plan.linkCount)
		Selection.refresh()
		clearGhosts()
		-- 用伺服器的實際結果重新掃描，確認沒有漏掉的斷點
		local after = makePlan()
		local open = after.linkCount + #after.reversals + #after.replacements + openCount(after)
		if open > 0 then
			showPipeGhosts(after)
			text ..= string.format("\n複查：還有 %d 處沒接好，已標在場上", open)
		else
			text ..= "\n複查：沒有斷點，流向正確"
			-- 還有問題或中途停止時保留選取，方便直接再按一次
			if #problems == 0 and not App.cancel then
				Selection.clear("pipe")
			end
		end
		setStatus(text .. logProblems(problems), (#problems > 0 or open > 0) and COLORS.warn or COLORS.good)
	end)
end

local function undoPipes()
	local alive = {}
	for _, model in ipairs(App.placed) do
		if model.Parent then
			table.insert(alive, model)
		end
	end
	App.placed = alive
	if #alive == 0 then
		undoArmed = false
		setStatus("沒有可以拆除的管線")
	elseif not undoArmed then
		undoArmed = true
		setStatus(string.format("會拆除上次鋪的 %d 節管，再按一次確認", #alive), COLORS.warn)
	else
		undoArmed = false
		-- 遊戲刪除工具的批次刪除也是送一個模型陣列
		PlacementSystem.Delete:FireServer(alive)
		App.placed = {}
		setStatus(string.format("已送出拆除 %d 節管", #alive))
	end
	App.refresh()
end

local function describeWires(plan)
	local text = ""
	if plan.already > 0 then
		text ..= string.format("\n已接電略過 %d 個", plan.already)
	end
	if #plan.tooFar > 0 then
		text ..= string.format("\n超出電線距離 %d 個", #plan.tooFar)
	end
	if #plan.noPort > 0 then
		text ..= string.format("\n接口不相容 %d 個", #plan.noPort)
	end
	return text
end

local function wiresColor(plan)
	return #plan.wires > 0 and #plan.tooFar + #plan.noPort == 0 and COLORS.good or COLORS.warn
end

local function previewWires()
	run(function()
		local plan = Wiring.plan(Selection.sets.source, Selection.sets.target, App.skipPowered, Selection.nodes)
		showWireGhosts(plan)
		setStatus(string.format("會接 %d 條電線", #plan.wires) .. describeWires(plan), wiresColor(plan))
	end)
end

local function startWires()
	run(function()
		local plan = Wiring.plan(Selection.sets.source, Selection.sets.target, App.skipPowered, Selection.nodes)
		showWireGhosts(plan)
		local done, problems = Executor.wires(plan, report)
		clearGhosts()
		local text = string.format("%s：接上 %d / %d 條電線", App.cancel and "已停止" or "完成", done, #plan.wires)
		if #problems == 0 and not App.cancel then
			-- 只留下太遠的，換一個來源或目標就能接著接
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
		setStatus(text .. describeWires(plan) .. logProblems(problems), #problems > 0 and COLORS.warn or wiresColor(plan))
	end)
end

local function pickRow(parent, kind)
	local line = row(parent)
	widgets[kind] = button(line, "", 0.7, COLORS.row, function()
		if Selection.kind == kind then
			Selection.stop()
			setStatus("已結束選取")
		else
			Selection.start(kind)
		end
	end)
	widgets[kind .. "Clear"] = button(line, "清除", 0.3, COLORS.row, function()
		Selection.clear(kind)
	end)
end

-- 節點列：第一顆是「全部節點」，其餘依選到的物件顯示，超出寬度可以左右捲動
local function nodeRow(parent, kind)
	local frame = make("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = order(parent),
		ScrollBarThickness = 3, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(), Visible = false,
	}, parent)
	list(frame, Enum.FillDirection.Horizontal, 6)
	local chips = { frame = frame, list = {}, names = {} }
	for index = 1, 17 do
		local chip = button(frame, "", 1, COLORS.row, function()
			Selection.toggleNode(kind, chips.names[index])
		end)
		chip.Size, chip.AutomaticSize = UDim2.new(0, 36, 1, -4), Enum.AutomaticSize.X
		chip.TextTruncate = Enum.TextTruncate.None
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, chip)
		chips.list[index] = chip
	end
	widgets[kind .. "Nodes"] = chips
end

local function buildPage(name)
	local page = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order(body),
	}, body)
	list(page, Enum.FillDirection.Vertical, GAP)
	pages[name] = page
	return page
end

local function buildPipePage()
	local page = buildPage("pipe")
	caption(page, "1. 管線等級")
	local tierRow = row(page)
	widgets.tiers = {}
	for tier, text in ipairs({ "1 級（流量 1）", "2 級（流量 20）" }) do
		widgets.tiers[tier] = button(tierRow, text, 0.5, COLORS.row, function()
			App.tier = tier
			clearGhosts()
			App.refresh()
		end)
	end
	widgets.pipeCaption = caption(page, "")
	pickRow(page, "pipe")
	caption(page, "3. 檢查後開始")
	local actions = row(page)
	widgets.pipePreview = button(actions, "檢查並預覽", 0.5, COLORS.row, previewPipes)
	widgets.pipeStart = button(actions, "開始接管", 0.5, COLORS.go, startPipes)
	widgets.undo = button(row(page), "", 1, COLORS.row, undoPipes)
end

local function buildWirePage()
	local page = buildPage("wire")
	caption(page, "1. 來源：電線桿、電池、發電設備")
	pickRow(page, "source")
	nodeRow(page, "source")
	caption(page, "2. 目標：要接電的物件")
	pickRow(page, "target")
	nodeRow(page, "target")
	caption(page, "3. 檢查後開始")
	widgets.powered = button(row(page), "", 1, COLORS.row, function()
		App.skipPowered = not App.skipPowered
		clearGhosts()
		App.refresh()
	end)
	local actions = row(page)
	widgets.wirePreview = button(actions, "檢查並預覽", 0.5, COLORS.row, previewWires)
	widgets.wireStart = button(actions, "開始接線", 0.5, COLORS.go, startWires)
end

local function buildStatus()
	local card = make("Frame", {
		Size = UDim2.new(1, 0, 0, 108), BackgroundColor3 = COLORS.card, BorderSizePixel = 0, LayoutOrder = 100, ClipsDescendants = true,
	}, body)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, card)
	statusBar = make("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = COLORS.border, BorderSizePixel = 0 }, card)
	statusLabel = make("TextLabel", {
		Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -20, 1, -20), BackgroundTransparency = 1, Text = "",
		TextColor3 = COLORS.dim, Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, LineHeight = 1.15,
		TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, card)
	local track = make("Frame", {
		Position = UDim2.new(0, 12, 1, -10), Size = UDim2.new(1, -24, 0, 4), BackgroundColor3 = COLORS.row, BorderSizePixel = 0, Visible = false,
	}, card)
	progress = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.go, BorderSizePixel = 0 }, track)
	widgets.stop = button(make("Frame", {
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT), BackgroundTransparency = 1, LayoutOrder = 101,
	}, body), "停止", 1, COLORS.stop, function()
		App.cancel = true
		setStatus("停止中，等這一步完成…", COLORS.warn)
	end)
end

local function buildUI()
	gui = make("ScreenGui", { Name = "IndustrialistPipeWireAuto", ResetOnSpawn = false, DisplayOrder = 910, IgnoreGuiInset = true })
	container = make("Folder", { Name = "Selection" }, gui)
	panel = make("Frame", {
		Position = UDim2.new(1, -WIDTH - 20, 0, 90), Size = UDim2.fromOffset(WIDTH, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = COLORS.panel, BorderSizePixel = 0, Active = true,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	make("UIStroke", { Color = COLORS.border }, panel)
	local scale = make("UIScale", {}, panel)

	local bar = make("TextLabel", {
		Text = "管線與電線自動化", Position = UDim2.fromOffset(PAD, 0), Size = UDim2.new(1, -PAD * 2 - 80, 0, 44),
		BackgroundTransparency = 1, TextColor3 = COLORS.text, Font = Enum.Font.GothamBold, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, Active = true,
	}, panel)
	local hide = make("Frame", { Position = UDim2.new(1, -PAD - 76, 0, 7), Size = UDim2.fromOffset(76, 30), BackgroundTransparency = 1 }, panel)
	button(hide, "隱藏 F8", 1, COLORS.card, function()
		App.toggle()
	end).TextSize = 13

	body = make("Frame", {
		Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	}, panel)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, PAD), PaddingRight = UDim.new(0, PAD), PaddingBottom = UDim.new(0, PAD),
	}, body)
	list(body, Enum.FillDirection.Vertical, GAP)

	local tabRow = row(body)
	for _, tab in ipairs({ { "pipe", "接管" }, { "wire", "接電" } }) do
		tabs[tab[1]] = button(tabRow, tab[2], 0.5, COLORS.card, function()
			if currentPage ~= tab[1] then
				currentPage = tab[1]
				Selection.stop()
				App.refresh()
			end
		end)
	end
	buildPipePage()
	buildWirePage()
	buildStatus()

	-- 小螢幕縮小面板，並讓標題列永遠留在畫面內
	local function fit(position)
		local screen = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp((screen.Y - 100) / 540, 0.65, 1)
		if position then
			panel.Position = UDim2.fromOffset(
				math.clamp(position.X, 0, math.max(0, screen.X - WIDTH * scale.Scale)),
				math.clamp(position.Y, 0, math.max(0, screen.Y - 44))
			)
		end
	end
	fit()
	table.insert(App.connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		fit(panel.AbsolutePosition - gui.AbsolutePosition)
	end))

	local grab
	table.insert(App.connections, bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			grab = UserInputService:GetMouseLocation() - (panel.AbsolutePosition - gui.AbsolutePosition)
		end
	end))
	table.insert(App.connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			grab = nil
		end
	end))
	table.insert(App.connections, UserInputService.InputChanged:Connect(function(input)
		if grab and input.UserInputType == Enum.UserInputType.MouseMovement then
			fit(UserInputService:GetMouseLocation() - grab)
		end
	end))

	local mounted = pcall(function()
		gui.Parent = type(gethui) == "function" and gethui() or CoreGui
	end)
	if not mounted or not gui.Parent then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
end

function App.toggle()
	panel.Visible = not panel.Visible
	if not panel.Visible then
		Selection.stop()
	end
end

local function bindInput()
	table.insert(App.connections, UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == TOGGLE_KEY then
			App.toggle()
		end
	end))
end

function App.Unload()
	if not App.alive then
		return
	end
	App.alive, App.cancel = false, true
	Selection.stop()
	for _, connection in ipairs(App.connections) do
		connection:Disconnect()
	end
	table.clear(App.connections)
	clearGhosts()
	if gui then
		gui:Destroy()
		gui = nil
	end
	statusLabel, progress = nil, nil
	if ENV[STATE_KEY] == App then
		ENV[STATE_KEY] = nil
	end
end

ENV[STATE_KEY] = App
Recipes.loadIsolated()
-- 讀取期間腳本可能被重新執行，舊的這一份就不要再建介面
if App.alive then
	buildUI()
	bindInput()
	App.refresh()
	setStatus("選好等級後按「檢查並預覽」，場上會畫出要鋪的管和要修正的流向")
end
