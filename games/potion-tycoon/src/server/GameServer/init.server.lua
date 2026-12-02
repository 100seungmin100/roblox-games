-- 물약 공방 타이쿤 : 서버 메인 스크립트
-- 모든 판정(코인, 재료, 제조, 뽑기, 구매)은 서버에서만 처리합니다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("PotionShared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local DataManager = require(script:WaitForChild("DataManager"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))

---------------------------------------------------------------------------
-- 원격 통신
---------------------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "PotionRemotes"
local function makeEvent(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local StateEvent = makeEvent("State")
local NotifyEvent = makeEvent("Notify")
local OpenUIEvent = makeEvent("OpenUI")
local AnnounceEvent = makeEvent("Announce")
local HatchEvent = makeEvent("Hatch")
local ActionFn = Instance.new("RemoteFunction")
ActionFn.Name = "Action"
ActionFn.Parent = remotes
remotes.Parent = ReplicatedStorage

local map = MapBuilder.build()

local sessions = {} -- [player] = session

local function now()
	return workspace:GetServerTimeNow()
end

local function notify(player, text, kind)
	NotifyEvent:FireClient(player, text, kind or "info")
end

local function markDirty(player)
	local s = sessions[player]
	if s then
		s.dirty = true
	end
end

---------------------------------------------------------------------------
-- 공방(플롯) 표시 갱신
---------------------------------------------------------------------------
local function refreshPlot(player)
	local s = sessions[player]
	if not s or not s.plot then
		return
	end
	local plot = s.plot
	local data = s.data
	local tier = Util.gardenTier(data)
	for _, ing in ipairs(Config.Ingredients) do
		local bed = plot.beds[ing.id]
		local unlocked = ing.tier <= tier
		for _, plant in ipairs(bed.plants) do
			plant.Transparency = unlocked and 0 or 0.85
		end
		bed.lockGui.Enabled = not unlocked
		bed.nameGui.Enabled = unlocked
		bed.prompt.Enabled = unlocked
	end
	local count = Util.cauldronCount(data)
	for k, c in ipairs(plot.cauldrons) do
		local active = k <= count
		local brew = s.brews[k]
		c.body.Transparency = active and 0 or 0.8
		c.liquid.Transparency = active and 0 or 1
		c.fire.Transparency = (active and brew) and 0 or 1
		c.prompt.Enabled = active
		c.emitter.Enabled = brew ~= nil
		if brew then
			local recipe = Config.RecipeById[brew.recipeId]
			c.liquid.Color = recipe.color
			c.emitter.Color = ColorSequence.new(recipe.color)
		else
			c.liquid.Color = Color3.fromRGB(80, 60, 120)
		end
		if not active then
			c.label.Text = "🔒 가마솥 추가 필요"
		elseif not brew then
			c.label.Text = "가마솥 (비어 있음)"
		end
	end
end

local function updateCauldronLabels(s)
	if not s.plot then
		return
	end
	local t = now()
	for k, c in ipairs(s.plot.cauldrons) do
		local brew = s.brews[k]
		if brew then
			local recipe = Config.RecipeById[brew.recipeId]
			c.label.Text = recipe.name .. " x" .. brew.count .. "\n" .. Util.formatTime(math.ceil(brew.finishAt - t))
		end
	end
end

local function updateOverhead(player)
	local s = sessions[player]
	local char = player.Character
	if not s or not char then
		return
	end
	local head = char:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("PotionTitle")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "PotionTitle"
		-- 스터드 단위 크기 : 멀어지면 같이 작아져서 먼 곳에서 화면을 가리지 않음
		gui.Size = UDim2.fromScale(6, 1.1)
		gui.StudsOffset = Vector3.new(0, 2.4, 0)
		gui.MaxDistance = 80
		local l = Instance.new("TextLabel")
		l.Name = "Label"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextStrokeTransparency = 0.4
		l.Parent = gui
		gui.Parent = head
	end
	local label = gui.Label
	local prefix = s.passes.VIP and "⭐VIP " or ""
	local rebirths = Util.rebirths(s.data)
	if rebirths > 0 then
		prefix = prefix .. "🔁" .. rebirths .. " "
	end
	label.Text = prefix .. "💰 " .. Util.formatNumber(s.data.totalEarned)
	label.TextColor3 = s.passes.VIP and Color3.fromRGB(255, 215, 80) or Color3.new(1, 1, 1)
end

---------------------------------------------------------------------------
-- 펫 따라다니기
---------------------------------------------------------------------------
local function refreshPets(player)
	local s = sessions[player]
	local old = map.petsFolder:FindFirstChild(player.Name)
	if old then
		old:Destroy()
	end
	if not s then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = player.Name
	folder.Parent = map.petsFolder

	local petById = {}
	for _, p in ipairs(s.data.pets) do
		petById[p.uid] = p
	end
	local offsets =
		{ Vector3.new(-3.5, 1, 3), Vector3.new(3.5, 1, 3), Vector3.new(0, 1.5, 5), Vector3.new(-5.5, 1.5, 5.5) }
	for i, uid in ipairs(s.data.equipped) do
		local pet = petById[uid]
		local def = pet and Config.Pets[pet.id]
		if def then
			local rar = Config.Rarities[def.rarity]
			local body = Instance.new("Part")
			body.Name = def.name
			body.Shape = Enum.PartType.Ball
			body.Size = Vector3.new(2, 2, 2) * (1 + rar.order * 0.12)
			body.Color = def.color
			body.Material = rar.order >= 4 and Enum.Material.Neon or Enum.Material.SmoothPlastic
			body.CanCollide = false
			body.CanQuery = false
			body.Massless = true
			body.CFrame = root.CFrame * CFrame.new(offsets[i] or Vector3.new(0, 1, 4))

			local a0 = Instance.new("Attachment")
			a0.Parent = body
			local a1 = Instance.new("Attachment")
			a1.Name = "PetSlot" .. i
			a1.Position = offsets[i] or Vector3.new(0, 1, 4)
			a1.Parent = root

			local ap = Instance.new("AlignPosition")
			ap.Attachment0 = a0
			ap.Attachment1 = a1
			ap.MaxForce = 1e6
			ap.Responsiveness = 25
			ap.Parent = body
			local ao = Instance.new("AlignOrientation")
			ao.Attachment0 = a0
			ao.Attachment1 = a1
			ao.MaxTorque = 1e6
			ao.Responsiveness = 25
			ao.Parent = body

			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(140, 24)
			gui.StudsOffset = Vector3.new(0, 2, 0)
			gui.MaxDistance = 50
			local l = Instance.new("TextLabel")
			l.Size = UDim2.fromScale(1, 1)
			l.BackgroundTransparency = 1
			l.Font = Enum.Font.GothamBold
			l.TextScaled = true
			l.TextStrokeTransparency = 0.4
			l.TextColor3 = rar.color
			l.Text = def.name
			l.Parent = gui
			gui.Parent = body

			body.Parent = folder
			pcall(function()
				body:SetNetworkOwner(player)
			end)
		end
	end
	-- 이전 슬롯 부착점 정리
	for _, child in ipairs(root:GetChildren()) do
		if child:IsA("Attachment") and string.sub(child.Name, 1, 7) == "PetSlot" then
			local n = tonumber(string.sub(child.Name, 8))
			if n and n > #s.data.equipped then
				child:Destroy()
			end
		end
	end
end

---------------------------------------------------------------------------
-- 상태 전송
---------------------------------------------------------------------------
local function snapshot(s)
	local brews = {}
	for k = 1, Util.cauldronCount(s.data) do
		local b = s.brews[k]
		if b then
			brews[k] = { recipeId = b.recipeId, count = b.count, startAt = b.startAt, finishAt = b.finishAt }
		else
			brews[k] = false
		end
	end
	local d = s.data
	return {
		coins = d.coins,
		totalEarned = d.totalEarned,
		potionsSold = d.potionsSold,
		ingredients = d.ingredients,
		potions = d.potions,
		upgrades = d.upgrades,
		pets = d.pets,
		equipped = d.equipped,
		luckUntil = d.luckUntil,
		discovered = d.discovered,
		rebirths = Util.rebirths(d),
		quests = d.quests,
		loginStreak = d.loginStreak,
		brews = brews,
		passes = s.passes,
		canSave = s.canSave,
	}
end

local function updateLeaderstats(player)
	local s = sessions[player]
	local ls = player:FindFirstChild("leaderstats")
	if s and ls then
		ls["코인"].Value = math.floor(s.data.coins)
		ls["판매량"].Value = math.floor(s.data.potionsSold)
		ls["환생"].Value = Util.rebirths(s.data)
	end
end

---------------------------------------------------------------------------
-- 게임 동작
---------------------------------------------------------------------------
local function addCoins(s, amount)
	s.data.coins = s.data.coins + amount
	s.data.totalEarned = s.data.totalEarned + amount
end

---------------------------------------------------------------------------
-- 일일 퀘스트 / 출석
---------------------------------------------------------------------------
local function ensureQuests(player, s)
	local day = Util.dayIndex(now())
	local q = s.data.quests
	if q.day ~= day then
		s.data.quests = {
			day = day,
			ids = Util.dailyQuests(day, player.UserId),
			progress = {},
			claimed = {},
			bonusClaimed = false,
		}
		markDirty(player)
	end
	return s.data.quests
end

local function questProgress(player, kind, n)
	local s = sessions[player]
	if not s or n <= 0 then
		return
	end
	local q = ensureQuests(player, s)
	for _, id in ipairs(q.ids) do
		local def = Config.QuestById[id]
		if def and def.kind == kind and not q.claimed[id] then
			local before = q.progress[id] or 0
			local after = math.min(def.goal, before + n)
			q.progress[id] = after
			if before < def.goal and after >= def.goal then
				notify(
					player,
					"📜 퀘스트 완료! " .. string.format(def.text, def.goal) .. " · 보상을 받으세요",
					"quest"
				)
			end
		end
	end
	markDirty(player)
end

local function checkLogin(player, s)
	local today = Util.dayIndex(now())
	if s.data.lastLoginDay == today then
		return
	end
	local streak = Util.nextLoginStreak(s.data.lastLoginDay, s.data.loginStreak, today)
	s.data.loginStreak = streak
	s.data.lastLoginDay = today
	local reward = Util.loginReward(s.data, streak)
	addCoins(s, reward)
	markDirty(player)
	updateLeaderstats(player)
	task.delay(3, function()
		notify(
			player,
			"🎁 출석 " .. streak .. "일차 보상! +" .. Util.formatNumber(reward) .. " 코인",
			"quest"
		)
	end)
end

local function sellAll(player, silent)
	local s = sessions[player]
	if not s then
		return false, "데이터를 불러오는 중입니다"
	end
	local t = now()
	local total, count = 0, 0
	for id, n in pairs(s.data.potions) do
		if n > 0 then
			total = total + Util.sellPrice(s.data, id, t, s.passes) * n
			count = count + n
			s.data.potions[id] = 0
		end
	end
	if count == 0 then
		return false, "판매할 물약이 없습니다"
	end
	addCoins(s, total)
	s.data.potionsSold = s.data.potionsSold + count
	questProgress(player, "sell", count)
	markDirty(player)
	updateLeaderstats(player)
	updateOverhead(player)
	if not silent then
		notify(player, "물약 " .. count .. "개 판매! +" .. Util.formatNumber(total) .. " 코인", "coins")
	end
	return true
end

local function harvest(player, ingId, isAuto)
	local s = sessions[player]
	if not s then
		return
	end
	local ing = Config.IngredientById[ingId]
	if not ing or ing.tier > Util.gardenTier(s.data) then
		return
	end
	local amount = Util.harvestAmount(s.data, now())
	s.data.ingredients[ingId] = (s.data.ingredients[ingId] or 0) + amount
	questProgress(player, "harvest", amount)
	markDirty(player)
	if not isAuto then
		notify(player, "+" .. amount .. " " .. ing.name, "harvest")
	end
end

local critRng = Random.new()

local function finishBrew(player, slot)
	local s = sessions[player]
	local brew = s and s.brews[slot]
	if not brew then
		return
	end
	s.brews[slot] = nil
	local recipe = Config.RecipeById[brew.recipeId]
	local count, crit = Util.critBrewCount(s.data, brew.count, critRng:NextNumber())
	brew.count = count
	s.data.potions[brew.recipeId] = (s.data.potions[brew.recipeId] or 0) + count
	if crit and s.plot then
		local c = s.plot.cauldrons[slot]
		if c and c.emitter then
			c.emitter.Color = ColorSequence.new(Color3.fromRGB(255, 215, 80))
			c.emitter:Emit(60)
		end
	end
	local firstTime = not s.data.discovered[brew.recipeId]
	s.data.discovered[brew.recipeId] = true
	questProgress(player, "brew", brew.count)
	markDirty(player)
	refreshPlot(player)
	if s.passes.AutoSell then
		sellAll(player, false)
	else
		local msg = recipe.name .. " " .. brew.count .. "개 완성!"
		if firstTime then
			msg = "✨ 새 물약 발견: " .. msg
		end
		notify(player, msg, "brew")
	end
	if crit then
		notify(player, "💥 대박 제조! " .. recipe.name .. " x" .. Config.CritBrew.multiplier, "crit")
	end
end

local Actions = {}

function Actions.Brew(player, s, recipeId)
	local recipe = Config.RecipeById[recipeId]
	if not recipe then
		return false, "알 수 없는 레시피"
	end
	if not Util.recipeUnlocked(s.data, recipe) then
		return false, "정원을 확장해야 만들 수 있습니다"
	end
	local slot
	for k = 1, Util.cauldronCount(s.data) do
		if not s.brews[k] then
			slot = k
			break
		end
	end
	if not slot then
		return false, "빈 가마솥이 없습니다"
	end
	local count = Util.brewableCount(s.data, recipe)
	if count < 1 then
		return false, "재료가 부족합니다"
	end
	for ingId, need in pairs(recipe.needs) do
		s.data.ingredients[ingId] = s.data.ingredients[ingId] - need * count
	end
	local t = now()
	s.brews[slot] =
		{ recipeId = recipeId, count = count, startAt = t, finishAt = t + Util.brewTime(s.data, recipe, s.passes) }
	refreshPlot(player)
	updateCauldronLabels(s)
	return true, recipe.name .. " " .. count .. "개 제조 시작"
end

function Actions.Upgrade(player, s, upgradeId)
	local u = Config.UpgradeById[upgradeId]
	if not u then
		return false, "알 수 없는 업그레이드"
	end
	local lvl = Util.level(s.data, upgradeId)
	local cost = Util.upgradeCost(upgradeId, lvl)
	if not cost then
		return false, "이미 최대 레벨입니다"
	end
	if s.data.coins < cost then
		return false, "코인이 부족합니다"
	end
	s.data.coins = s.data.coins - cost
	s.data.upgrades[upgradeId] = lvl + 1
	questProgress(player, "upgrade", 1)
	refreshPlot(player)
	updateLeaderstats(player)
	return true, u.name .. " Lv." .. (lvl + 1) .. " 달성!"
end

function Actions.Rebirth(player, s)
	local cost = Util.rebirthCost(Util.rebirths(s.data))
	if s.data.coins < cost then
		return false, "환생하려면 " .. Util.formatNumber(cost) .. " 코인이 필요합니다"
	end
	-- 제조 중인 물약은 사라짐 (환생 화면에서 안내)
	for k in pairs(s.brews) do
		s.brews[k] = nil
	end
	Util.applyRebirth(s.data)
	refreshPlot(player)
	updateCauldronLabels(s)
	updateLeaderstats(player)
	updateOverhead(player)
	local n = s.data.rebirths
	AnnounceEvent:FireAllClients(
		player.DisplayName .. " 님이 " .. n .. "번째 환생! 판매가 x" .. Util.rebirthMultiplier(s.data),
		"Legendary"
	)
	return true,
		"🔁 환생 완료! 이제 모든 물약이 x" .. Util.rebirthMultiplier(s.data) .. " 가격에 팔립니다"
end

function Actions.ClaimQuest(player, s, questId)
	local q = ensureQuests(player, s)
	if questId == "AllClear" then
		if q.bonusClaimed then
			return false, "이미 받은 보너스입니다"
		end
		for _, id in ipairs(q.ids) do
			if not q.claimed[id] then
				return false, "오늘의 퀘스트를 모두 완료해야 합니다"
			end
		end
		q.bonusClaimed = true
	else
		local def = Config.QuestById[questId]
		if not def or not table.find(q.ids, questId) then
			return false, "오늘의 퀘스트가 아닙니다"
		end
		if q.claimed[questId] then
			return false, "이미 받은 보상입니다"
		end
		if (q.progress[questId] or 0) < def.goal then
			return false, "아직 완료하지 않았습니다"
		end
		q.claimed[questId] = true
	end
	local reward = Util.questReward(s.data, questId)
	addCoins(s, reward)
	updateLeaderstats(player)
	updateOverhead(player)
	return true, "📜 퀘스트 보상 +" .. Util.formatNumber(reward) .. " 코인"
end

local function rollPet(egg, lucky)
	local total = 0
	local weights = {}
	for i, p in ipairs(egg.pets) do
		local w = p.weight
		local def = Config.Pets[p.id]
		if lucky and Config.Rarities[def.rarity].order >= 3 then
			w = w * 2
		end
		weights[i] = w
		total = total + w
	end
	local r = math.random() * total
	for i, p in ipairs(egg.pets) do
		r = r - weights[i]
		if r <= 0 then
			return p.id
		end
	end
	return egg.pets[#egg.pets].id
end

function Actions.HatchEgg(player, s, eggId)
	local egg = Config.EggById[eggId]
	if not egg then
		return false, "알 수 없는 알"
	end
	if egg.limited and Util.getRotation(now()).limitedEgg ~= eggId then
		return false, "지금은 판매하지 않는 한정 알입니다"
	end
	if #s.data.pets >= Config.MaxPets then
		return false, "펫 보관함이 가득 찼습니다 (놓아주기로 공간 확보)"
	end
	if s.data.coins < egg.cost then
		return false, "코인이 부족합니다"
	end
	s.data.coins = s.data.coins - egg.cost
	local petId = rollPet(egg, s.data.luckUntil > os.time())
	local uid = HttpService:GenerateGUID(false)
	table.insert(s.data.pets, { uid = uid, id = petId })
	if #s.data.equipped < Util.equipSlots(s.passes) then
		table.insert(s.data.equipped, uid)
		refreshPets(player)
	end
	updateLeaderstats(player)
	local def = Config.Pets[petId]
	local rar = Config.Rarities[def.rarity]
	HatchEvent:FireClient(player, petId)
	questProgress(player, "hatch", 1)
	if rar.order >= Config.AnnounceRarityOrder then
		AnnounceEvent:FireAllClients(
			player.DisplayName .. " 님이 " .. rar.name .. " 펫 [" .. def.name .. "] 을(를) 부화시켰습니다!",
			def.rarity
		)
	end
	return true
end

function Actions.EquipPet(player, s, uid)
	for _, e in ipairs(s.data.equipped) do
		if e == uid then
			return false, "이미 장착 중입니다"
		end
	end
	local found = false
	for _, p in ipairs(s.data.pets) do
		if p.uid == uid then
			found = true
		end
	end
	if not found then
		return false, "펫을 찾을 수 없습니다"
	end
	if #s.data.equipped >= Util.equipSlots(s.passes) then
		return false, "장착 슬롯이 가득 찼습니다"
	end
	table.insert(s.data.equipped, uid)
	refreshPets(player)
	return true
end

function Actions.UnequipPet(player, s, uid)
	for i, e in ipairs(s.data.equipped) do
		if e == uid then
			table.remove(s.data.equipped, i)
			refreshPets(player)
			return true
		end
	end
	return false, "장착하지 않은 펫입니다"
end

function Actions.EquipBest(player, s)
	local list = {}
	for _, p in ipairs(s.data.pets) do
		table.insert(list, p)
	end
	table.sort(list, function(a, b)
		return Config.Pets[a.id].mult > Config.Pets[b.id].mult
	end)
	s.data.equipped = {}
	for i = 1, math.min(#list, Util.equipSlots(s.passes)) do
		table.insert(s.data.equipped, list[i].uid)
	end
	refreshPets(player)
	return true, "가장 강한 펫을 장착했습니다"
end

function Actions.ReleasePet(player, s, uid)
	for i, p in ipairs(s.data.pets) do
		if p.uid == uid then
			Actions.UnequipPet(player, s, uid)
			table.remove(s.data.pets, i)
			return true, Config.Pets[p.id].name .. " 을(를) 놓아주었습니다"
		end
	end
	return false, "펫을 찾을 수 없습니다"
end

function Actions.SellAll(player, s)
	if not s.passes.AutoSell then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or not s.plot or (root.Position - s.plot.sellPart.Position).Magnitude > 20 then
			return false,
				"판매대 근처에서만 팔 수 있습니다 (배달 부엉이 패스: 어디서나 판매)"
		end
	end
	return sellAll(player, false)
end

function Actions.Teleport(player, s, where)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	if where == "hub" then
		root.CFrame = CFrame.new(0, 4, 10)
	elseif s.plot then
		root.CFrame = s.plot.spawnCFrame
	end
	return true
end

ActionFn.OnServerInvoke = function(player, action, arg)
	local s = sessions[player]
	if not s or not s.loaded then
		return false, "데이터를 불러오는 중입니다"
	end
	if type(action) ~= "string" or not Actions[action] then
		return false, "잘못된 요청"
	end
	local t = os.clock()
	if t - s.lastAction < 0.15 then
		return false, nil
	end
	s.lastAction = t
	if arg ~= nil and type(arg) ~= "string" then
		return false, "잘못된 요청"
	end
	local ok, msg = Actions[action](player, s, arg)
	markDirty(player)
	return ok, msg
end

---------------------------------------------------------------------------
-- 플롯 상호작용 (ProximityPrompt)
---------------------------------------------------------------------------
local function ownerOf(plot)
	for player, s in pairs(sessions) do
		if s.plot == plot then
			return player
		end
	end
	return nil
end

for _, plot in ipairs(map.plots) do
	for ingId, bed in pairs(plot.beds) do
		bed.prompt.Triggered:Connect(function(player)
			if ownerOf(plot) ~= player then
				notify(player, "다른 사람의 공방입니다", "error")
				return
			end
			local s = sessions[player]
			local t = os.clock()
			if t - (s.lastHarvest or 0) < 0.3 then
				return
			end
			s.lastHarvest = t
			harvest(player, ingId, false)
		end)
	end
	for _, c in ipairs(plot.cauldrons) do
		c.prompt.Triggered:Connect(function(player)
			if ownerOf(plot) ~= player then
				notify(player, "다른 사람의 공방입니다", "error")
				return
			end
			OpenUIEvent:FireClient(player, "Brew")
		end)
	end
	plot.sellPrompt.Triggered:Connect(function(player)
		if ownerOf(plot) ~= player then
			notify(player, "다른 사람의 공방입니다", "error")
			return
		end
		local ok, msg = sellAll(player, false)
		if not ok and msg then
			notify(player, msg, "error")
		end
	end)
end

for _, stand in pairs(map.hub.eggStands) do
	stand.prompt.Triggered:Connect(function(player)
		OpenUIEvent:FireClient(player, "Pets")
	end)
end

---------------------------------------------------------------------------
-- 수익화
---------------------------------------------------------------------------
local passKeyById = {}
for _, p in ipairs(Config.GamePasses) do
	if p.id ~= 0 then
		passKeyById[p.id] = p.key
	end
end
local productKeyById = {}
for _, p in ipairs(Config.DevProducts) do
	if p.id ~= 0 then
		productKeyById[p.id] = p.key
	end
end

local function loadPasses(player)
	local passes = {}
	for _, p in ipairs(Config.GamePasses) do
		if RunService:IsStudio() and Config.StudioGrantAllPasses then
			passes[p.key] = true
		elseif p.id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, p.id)
			end)
			passes[p.key] = ok and owns or false
		else
			passes[p.key] = false
		end
	end
	return passes
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local key = passKeyById[passId]
	local s = sessions[player]
	if purchased and key and s then
		s.passes[key] = true
		notify(player, "🎉 " .. Config.PassByKey[key].name .. " 구매 완료!", "coins")
		markDirty(player)
		updateOverhead(player)
		if key == "ExtraPetSlot" then
			refreshPets(player)
		end
	end
end)

local function grantProduct(player, s, key)
	if key == "CoinChest" then
		local amount = math.max(1000, math.floor(s.data.totalEarned * 0.05))
		addCoins(s, amount)
		notify(player, "코인 상자! +" .. Util.formatNumber(amount) .. " 코인", "coins")
	elseif key == "LuckPotion" then
		local base = math.max(os.time(), s.data.luckUntil)
		s.data.luckUntil = base + Config.LuckDuration
		notify(player, "🍀 행운의 물약 효과 시작!", "coins")
	elseif key == "InstantBrew" then
		for k = 1, Util.cauldronCount(s.data) do
			if s.brews[k] then
				finishBrew(player, k)
			end
		end
		notify(player, "⏳ 모든 제조가 즉시 완료되었습니다!", "coins")
	else
		return false
	end
	return true
end

MarketplaceService.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local s = player and sessions[player]
	if not s or not s.loaded then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if s.data.receipts[info.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local key = productKeyById[info.ProductId]
	if not key or not grantProduct(player, s, key) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	s.data.receipts[info.PurchaseId] = os.time()
	-- 오래된 영수증 정리 (최근 100개만 보관)
	local list = {}
	for id, t in pairs(s.data.receipts) do
		table.insert(list, { id = id, t = t })
	end
	if #list > 100 then
		table.sort(list, function(a, b)
			return a.t < b.t
		end)
		for i = 1, #list - 100 do
			s.data.receipts[list[i].id] = nil
		end
	end
	markDirty(player)
	updateLeaderstats(player)
	if s.canSave then
		DataManager.save(player, s.data)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

---------------------------------------------------------------------------
-- 입장 / 퇴장
---------------------------------------------------------------------------
local function claimPlot(_player)
	for _, plot in ipairs(map.plots) do
		if not ownerOf(plot) then
			return plot
		end
	end
	return nil
end

local function onCharacter(player, char)
	local s = sessions[player]
	if not s then
		return
	end
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	task.wait(0.2)
	if s.plot and char.Parent then
		root.CFrame = s.plot.spawnCFrame
	end
	updateOverhead(player)
	refreshPets(player)
end

local function onPlayerAdded(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "코인"
	coins.Parent = ls
	local sold = Instance.new("IntValue")
	sold.Name = "판매량"
	sold.Parent = ls
	local reb = Instance.new("IntValue")
	reb.Name = "환생"
	reb.Parent = ls
	ls.Parent = player

	local data, canSave = DataManager.load(player)
	if not player.Parent then
		return
	end
	local s = {
		data = data,
		canSave = canSave,
		loaded = true,
		brews = {},
		passes = loadPasses(player),
		lastAction = 0,
		lastHarvest = 0,
		lastAuto = 0,
		dirty = true,
	}
	s.plot = claimPlot(player)
	sessions[player] = s
	if s.plot then
		s.plot.signLabel.Text = player.DisplayName .. " 님의 물약 공방"
		refreshPlot(player)
	end
	updateLeaderstats(player)
	ensureQuests(player, s)
	checkLogin(player, s)
	if not canSave then
		notify(
			player,
			"⚠ 저장 기능을 사용할 수 없어 이번 플레이는 저장되지 않습니다",
			"error"
		)
	end

	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

local function onPlayerRemoving(player)
	local s = sessions[player]
	if not s then
		return
	end
	-- 제조 중인 물약은 완성 처리 후 저장
	for k, brew in pairs(s.brews) do
		s.data.potions[brew.recipeId] = (s.data.potions[brew.recipeId] or 0) + brew.count
		s.brews[k] = nil
	end
	if s.canSave then
		DataManager.save(player, s.data)
	end
	if s.plot then
		s.plot.signLabel.Text = "빈 공방"
	end
	local pets = map.petsFolder:FindFirstChild(player.Name)
	if pets then
		pets:Destroy()
	end
	local plot = s.plot
	sessions[player] = nil
	if plot then
		for _, c in ipairs(plot.cauldrons) do
			c.emitter.Enabled = false
			c.fire.Transparency = 1
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

game:BindToClose(function()
	local pending = 0
	for player in pairs(sessions) do
		pending = pending + 1
		task.spawn(function()
			onPlayerRemoving(player)
			pending = pending - 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.2)
	end
end)

---------------------------------------------------------------------------
-- 반복 처리 : 제조 완료, 자동 수확, 상태 전송, 로테이션, 저장, 랭킹
---------------------------------------------------------------------------
local lastRotationIndex = -1

local function refreshRotation()
	local rot = Util.getRotation(now())
	if rot.index == lastRotationIndex then
		return
	end
	lastRotationIndex = rot.index
	local egg = Config.EggById[rot.limitedEgg]
	local stand = map.hub.eggStands.LIMITED
	if stand and egg then
		stand.egg.Color = egg.color
		stand.label.Text = "⏰ " .. egg.name .. "\n" .. Util.formatNumber(egg.cost) .. " 코인"
	end
	stand.limitedEggId = egg.id
end

local nameCache = {}
local function refreshLeaderboard()
	local top = DataManager.getTop(10)
	for i, label in ipairs(map.hub.boardLabels) do
		local entry = top[i]
		if entry then
			local name = nameCache[entry.userId]
			if not name then
				local ok, result = pcall(function()
					return Players:GetNameFromUserIdAsync(entry.userId)
				end)
				name = ok and result or "?"
				nameCache[entry.userId] = name
			end
			label.Text = i .. ". " .. name .. "  -  " .. Util.formatNumber(entry.value)
		else
			label.Text = i .. ". -"
		end
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		local t = now()
		local wall = os.time()
		for player, s in pairs(sessions) do
			-- 제조 완료
			for k = 1, Util.cauldronCount(s.data) do
				local b = s.brews[k]
				if b and b.finishAt <= t then
					finishBrew(player, k)
				end
			end
			-- 자동 수확 요정
			local autoLvl = Util.level(s.data, "AutoHarvester")
			if autoLvl > 0 and wall - s.lastAuto >= Config.AutoHarvestIntervals[autoLvl] then
				s.lastAuto = wall
				for _, ing in ipairs(Config.Ingredients) do
					harvest(player, ing.id, true)
				end
			end
			if s.dirty then
				s.dirty = false
				StateEvent:FireClient(player, snapshot(s))
			end
		end
	end
end)

task.spawn(function()
	while true do
		refreshRotation()
		for player, s in pairs(sessions) do
			updateCauldronLabels(s)
			-- 플레이 중에 날짜가 바뀌면 퀘스트와 출석 갱신
			ensureQuests(player, s)
			checkLogin(player, s)
		end
		task.wait(1)
	end
end)

task.spawn(function()
	while true do
		task.wait(120)
		for player, s in pairs(sessions) do
			if s.canSave then
				DataManager.save(player, s.data)
			end
		end
	end
end)

task.spawn(function()
	task.wait(5)
	while true do
		refreshLeaderboard()
		task.wait(90)
	end
end)
