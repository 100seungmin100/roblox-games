-- 물약 공방 타이쿤 : 클라이언트 UI
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local TextChatService = game:GetService("TextChatService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("PotionShared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local Remotes = ReplicatedStorage:WaitForChild("PotionRemotes")
local ActionFn = Remotes:WaitForChild("Action")

local state = nil
local openPanel = nil

local COLORS = {
	bg = Color3.fromRGB(35, 25, 55),
	panel = Color3.fromRGB(50, 38, 78),
	row = Color3.fromRGB(68, 52, 102),
	accent = Color3.fromRGB(170, 110, 255),
	good = Color3.fromRGB(90, 200, 120),
	off = Color3.fromRGB(95, 90, 110),
	gold = Color3.fromRGB(255, 215, 90),
	text = Color3.fromRGB(255, 255, 255),
	sub = Color3.fromRGB(200, 190, 220),
}

local function new(class, props, children)
	local o = Instance.new(class)
	local parent = props and props.Parent
	if props then
		props.Parent = nil
		for k, v in pairs(props) do
			o[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = o
	end
	o.Parent = parent
	return o
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 10) })
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamBold
	props.TextColor3 = props.TextColor3 or COLORS.text
	props.TextScaled = props.TextScaled ~= false
	return new("TextLabel", props)
end

local function button(props, onClick)
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or COLORS.text
	props.TextScaled = true
	props.AutoButtonColor = true
	props.BackgroundColor3 = props.BackgroundColor3 or COLORS.accent
	local b = new("TextButton", props, { corner(8), new("UITextSizeConstraint", { MaxTextSize = 22 }) })
	if onClick then
		b.MouseButton1Click:Connect(onClick)
	end
	return b
end

local gui = new("ScreenGui", {
	Name = "PotionUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

---------------------------------------------------------------------------
-- 상단 : 코인, 이벤트, 로테이션
---------------------------------------------------------------------------
local top = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(420, 96),
	BackgroundColor3 = COLORS.bg,
	BackgroundTransparency = 0.15,
	Parent = gui,
}, { corner(14) })
local coinLabel = label({
	Size = UDim2.new(1, -20, 0, 40),
	Position = UDim2.fromOffset(10, 4),
	Font = Enum.Font.FredokaOne,
	TextColor3 = COLORS.gold,
	Text = "💰 0",
	Parent = top,
})
local coinScale = new("UIScale", { Parent = coinLabel })
local lastCoins = nil

-- 코인이 늘면 코인 표시가 통통 튀고 "+N" 이 떠오름
local function coinPop(gain)
	coinScale.Scale = 1.25
	TweenService:Create(coinScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local pop = label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, math.random(-60, 60), 0, 40),
		Size = UDim2.fromOffset(200, 30),
		Font = Enum.Font.FredokaOne,
		TextColor3 = COLORS.gold,
		TextStrokeTransparency = 0.3,
		Text = "+" .. Util.formatNumber(gain),
		ZIndex = 5,
		Parent = top,
	})
	local tw = TweenService:Create(
		pop,
		TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = pop.Position + UDim2.fromOffset(0, 70), TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tw:Play()
	tw.Completed:Connect(function()
		pop:Destroy()
	end)
end

local eventLabel = label({
	Size = UDim2.new(1, -20, 0, 22),
	Position = UDim2.fromOffset(10, 46),
	TextColor3 = COLORS.sub,
	Text = "",
	Parent = top,
})
local rotationLabel = label({
	Size = UDim2.new(1, -20, 0, 22),
	Position = UDim2.fromOffset(10, 70),
	TextColor3 = COLORS.sub,
	Text = "",
	Parent = top,
})

---------------------------------------------------------------------------
-- 알림
---------------------------------------------------------------------------
local toastHolder = new("Frame", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -12, 1, -110),
	Size = UDim2.fromOffset(320, 300),
	BackgroundTransparency = 1,
	Parent = gui,
}, { new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 6) }) })

local KIND_COLORS = {
	info = COLORS.panel,
	error = Color3.fromRGB(150, 50, 70),
	coins = Color3.fromRGB(150, 110, 20),
	harvest = Color3.fromRGB(40, 110, 60),
	brew = Color3.fromRGB(90, 60, 150),
	quest = Color3.fromRGB(40, 120, 150),
	crit = Color3.fromRGB(200, 120, 20),
}

local function toast(text, kind)
	if not text or text == "" then
		return
	end
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = KIND_COLORS[kind or "info"] or COLORS.panel,
		Parent = toastHolder,
	}, { corner(8) })
	label({ Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), Text = text, Parent = f })
	task.delay(2.5, function()
		local tw = TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		f:Destroy()
	end)
	local items = {}
	for _, c in ipairs(toastHolder:GetChildren()) do
		if c:IsA("Frame") then
			table.insert(items, c)
		end
	end
	if #items > 6 then
		items[1]:Destroy()
	end
end

local function act(action, arg)
	local ok, msg = ActionFn:InvokeServer(action, arg)
	if msg then
		toast(msg, ok and "info" or "error")
	end
	return ok
end

---------------------------------------------------------------------------
-- 패널 (목록형 창)
---------------------------------------------------------------------------
local panel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.new(0.5, 0, 0.62, 0),
	BackgroundColor3 = COLORS.bg,
	Visible = false,
	Parent = gui,
}, {
	corner(16),
	new("UISizeConstraint", { MinSize = Vector2.new(340, 300), MaxSize = Vector2.new(620, 520) }),
})
local panelTitle = label({
	Size = UDim2.new(1, -70, 0, 40),
	Position = UDim2.fromOffset(16, 8),
	Font = Enum.Font.FredokaOne,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = panel,
})
local panelSub = label({
	Size = UDim2.new(1, -32, 0, 22),
	Position = UDim2.fromOffset(16, 48),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = COLORS.sub,
	Text = "",
	Parent = panel,
})
button({
	Size = UDim2.fromOffset(40, 40),
	Position = UDim2.new(1, -52, 0, 10),
	Text = "X",
	BackgroundColor3 = Color3.fromRGB(180, 60, 80),
	Parent = panel,
}, function()
	openPanel = nil
	panel.Visible = false
end)
local list = new("ScrollingFrame", {
	Position = UDim2.fromOffset(12, 78),
	Size = UDim2.new(1, -24, 1, -90),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Parent = panel,
}, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

local rowOrder = 0
local function clearList()
	for _, c in ipairs(list:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	rowOrder = 0
end

local function header(text)
	rowOrder = rowOrder + 1
	label({
		Size = UDim2.new(1, -10, 0, 26),
		Text = text,
		TextColor3 = COLORS.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = rowOrder,
		Parent = list,
	})
end

-- buttons = { {text, enabled, onClick, color}, ... }
local function row(title, desc, buttons, titleColor)
	rowOrder = rowOrder + 1
	local f = new(
		"Frame",
		{ Size = UDim2.new(1, -10, 0, 64), BackgroundColor3 = COLORS.row, LayoutOrder = rowOrder, Parent = list },
		{ corner(10) }
	)
	local btnCount = buttons and #buttons or 0
	local textWidth = -(16 + btnCount * 118)
	label({
		Size = UDim2.new(1, textWidth, 0, 28),
		Position = UDim2.fromOffset(10, 6),
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = titleColor or COLORS.text,
		Parent = f,
	})
	label({
		Size = UDim2.new(1, textWidth, 0, 22),
		Position = UDim2.fromOffset(10, 36),
		Text = desc or "",
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.sub,
		Parent = f,
	})
	for i, b in ipairs(buttons or {}) do
		local enabled = b[2]
		button({
			Size = UDim2.fromOffset(110, 44),
			Position = UDim2.new(1, -(i * 118), 0.5, -22),
			Text = b[1],
			BackgroundColor3 = enabled and (b[4] or COLORS.good) or COLORS.off,
			Parent = f,
		}, function()
			if enabled and b[3] then
				b[3]()
			end
		end)
	end
end

local Panels = {}

function Panels.Bag()
	panelTitle.Text = "🎒 가방"
	panelSub.Text = "재료는 밭에서 수확하고, 물약은 판매대에서 팔 수 있어요"
	local t = workspace:GetServerTimeNow()
	header("재료")
	local tier = Util.gardenTier(state)
	for _, ing in ipairs(Config.Ingredients) do
		if ing.tier <= tier then
			row(ing.name, "보유: " .. Util.formatNumber(state.ingredients[ing.id] or 0), nil, ing.color)
		else
			row("🔒 " .. ing.name, "정원 확장 " .. (ing.tier - 1) .. "단계에서 해금", nil, COLORS.off)
		end
	end
	header("물약")
	for _, r in ipairs(Config.Recipes) do
		local n = state.potions[r.id] or 0
		if n > 0 or state.discovered[r.id] then
			row(
				r.name .. " x" .. n,
				"1개당 " .. Util.formatNumber(Util.sellPrice(state, r.id, t, state.passes)) .. " 코인",
				nil,
				r.color
			)
		end
	end
	if state.passes.AutoSell then
		row(
			"어디서나 판매",
			"배달 부엉이 패스 효과",
			{ {
				"모두 판매",
				true,
				function()
					act("SellAll")
				end,
				COLORS.gold,
			} }
		)
	end
end

function Panels.Brew()
	panelTitle.Text = "⚗ 물약 제조"
	local free = 0
	for k = 1, Util.cauldronCount(state) do
		if not state.brews[k] then
			free = free + 1
		end
	end
	panelSub.Text = "빈 가마솥 "
		.. free
		.. "/"
		.. Util.cauldronCount(state)
		.. " · 한 번에 최대 "
		.. Util.batchSize(state)
		.. "개"
	local t = workspace:GetServerTimeNow()
	local featured = Util.getRotation(t).featuredRecipe
	for _, r in ipairs(Config.Recipes) do
		local title = r.name
		if r.id == featured then
			title = title .. "  ⭐ 2배"
		end
		if Util.recipeUnlocked(state, r) then
			local n = Util.brewableCount(state, r)
			local desc = Util.needsText(r)
				.. " · "
				.. string.format("%.1f초", Util.brewTime(state, r, state.passes))
				.. " · "
				.. Util.formatNumber(Util.sellPrice(state, r.id, t, state.passes))
				.. "코인"
			local text = n > 0 and ("제조 x" .. n) or "재료 부족"
			row(
				title,
				desc,
				{ {
					text,
					n > 0 and free > 0,
					function()
						act("Brew", r.id)
					end,
				} },
				r.color
			)
		else
			row("🔒 " .. title, "필요: " .. Util.needsText(r) .. " (정원 확장 필요)", nil, COLORS.off)
		end
	end
end

function Panels.Upgrades()
	panelTitle.Text = "🔧 업그레이드"
	panelSub.Text = "보유 코인: " .. Util.formatNumber(state.coins)
	for _, u in ipairs(Config.Upgrades) do
		local lvl = Util.level(state, u.id)
		local cost = Util.upgradeCost(u.id, lvl)
		local title = u.name .. "  Lv." .. lvl .. "/" .. u.maxLevel
		if cost then
			row(title, u.desc, {
				{
					Util.formatNumber(cost),
					state.coins >= cost,
					function()
						act("Upgrade", u.id)
					end,
					COLORS.gold,
				},
			})
		else
			row(title, u.desc, { { "최대", false } })
		end
	end
end

function Panels.Pets()
	local t = workspace:GetServerTimeNow()
	local slots = Util.equipSlots(state.passes)
	panelTitle.Text = "🐾 마법 친구"
	local luck = ""
	if state.luckUntil > os.time() then
		luck = " · 🍀 행운 " .. Util.formatTime(state.luckUntil - os.time())
	end
	panelSub.Text = "판매가 x"
		.. string.format("%.2f", Util.petMultiplier(state))
		.. " · 장착 "
		.. #state.equipped
		.. "/"
		.. slots
		.. " · 보관 "
		.. #state.pets
		.. "/"
		.. Config.MaxPets
		.. luck
	header("알 부화")
	local eggs = {}
	for _, e in ipairs(Config.Eggs) do
		table.insert(eggs, e)
	end
	local rot = Util.getRotation(t)
	table.insert(eggs, Config.EggById[rot.limitedEgg])
	for _, e in ipairs(eggs) do
		local title = e.name .. " (" .. Util.formatNumber(e.cost) .. ")"
		if e.limited then
			title = "⏰ " .. title .. " " .. Util.formatTime(rot.endsIn)
		end
		row(title, Util.eggOddsText(e), {
			{
				"부화",
				state.coins >= e.cost,
				function()
					act("HatchEgg", e.id)
				end,
				COLORS.gold,
			},
		}, e.color)
	end
	header("내 펫")
	if #state.pets > 0 then
		row(
			"자동 장착",
			"가장 강한 펫으로 장착합니다",
			{ {
				"최강 장착",
				true,
				function()
					act("EquipBest")
				end,
			} }
		)
	end
	local equipped = {}
	for _, uid in ipairs(state.equipped) do
		equipped[uid] = true
	end
	local pets = {}
	for _, p in ipairs(state.pets) do
		table.insert(pets, p)
	end
	table.sort(pets, function(a, b)
		local ea, eb = equipped[a.uid] and 1 or 0, equipped[b.uid] and 1 or 0
		if ea ~= eb then
			return ea > eb
		end
		return Config.Pets[a.id].mult > Config.Pets[b.id].mult
	end)
	for _, p in ipairs(pets) do
		local def = Config.Pets[p.id]
		local rar = Config.Rarities[def.rarity]
		local uid = p.uid
		local isEq = equipped[uid]
		row((isEq and "✅ " or "") .. def.name, rar.name .. " · 판매가 x" .. def.mult, {
			{
				isEq and "해제" or "장착",
				isEq or #state.equipped < slots,
				function()
					act(isEq and "UnequipPet" or "EquipPet", uid)
				end,
			},
			{
				"놓아주기",
				not isEq,
				function()
					act("ReleasePet", uid)
				end,
				Color3.fromRGB(170, 70, 80),
			},
		}, rar.color)
	end
end

function Panels.Shop()
	panelTitle.Text = "🛒 상점"
	panelSub.Text = "게임패스는 영구, 아이템은 여러 번 구매할 수 있어요"
	header("게임패스")
	for _, p in ipairs(Config.GamePasses) do
		local owned = state.passes[p.key]
		local text = owned and "보유 중" or (p.id == 0 and "준비 중" or "구매")
		row(p.name, p.desc, {
			{
				text,
				not owned and p.id ~= 0,
				function()
					MarketplaceService:PromptGamePassPurchase(player, p.id)
				end,
				COLORS.gold,
			},
		})
	end
	header("아이템")
	for _, p in ipairs(Config.DevProducts) do
		row(p.name, p.desc, {
			{
				p.id == 0 and "준비 중" or "구매",
				p.id ~= 0,
				function()
					MarketplaceService:PromptProductPurchase(player, p.id)
				end,
				COLORS.gold,
			},
		})
	end
end

function Panels.Quests()
	local t = workspace:GetServerTimeNow()
	local q = state.quests
	local today = Util.dayIndex(t)
	panelTitle.Text = "📜 오늘의 퀘스트"
	panelSub.Text = "새 퀘스트까지 " .. Util.formatTime((today + 1) * 86400 - t)
	if not q or q.day ~= today then
		row("퀘스트를 준비하는 중...", "", nil, COLORS.sub)
		return
	end
	local allClaimed = true
	for _, id in ipairs(q.ids) do
		local def = Config.QuestById[id]
		local done = q.claimed[id]
		local progress = q.progress[id] or 0
		local reward = Util.questReward(state, id)
		allClaimed = allClaimed and done
		local btn
		if done then
			btn = { "받음 ✔", false }
		else
			btn = {
				"+" .. Util.formatNumber(reward),
				progress >= def.goal,
				function()
					act("ClaimQuest", id)
				end,
				COLORS.gold,
			}
		end
		row(
			string.format(def.text, def.goal),
			"진행: " .. math.min(progress, def.goal) .. " / " .. def.goal,
			{ btn },
			done and COLORS.good or COLORS.text
		)
	end
	header("🏆 모두 완료 보너스")
	if q.bonusClaimed then
		row("오늘 보너스를 받았어요", "내일 다시 도전!", { { "받음 ✔", false } }, COLORS.good)
	else
		row("퀘스트 " .. #q.ids .. "개 보상을 모두 받으면", "큰 보너스 코인을 드려요", {
			{
				"+" .. Util.formatNumber(Util.questReward(state, "AllClear")),
				allClaimed,
				function()
					act("ClaimQuest", "AllClear")
				end,
				COLORS.accent,
			},
		})
	end
	local streak = state.loginStreak or 0
	header("🎁 연속 출석 " .. streak .. "일차 (매일 접속하면 보상이 커져요)")
	for day = 1, #Config.LoginRewards do
		local mark = day < streak and "✔ " or (day == streak and "🎁 " or "")
		if streak > #Config.LoginRewards and day == #Config.LoginRewards then
			mark = "🎁 "
		end
		row(
			mark .. day .. "일차" .. (day == #Config.LoginRewards and " 이후 매일" or ""),
			"+" .. Util.formatNumber(Util.loginReward(state, day)) .. " 코인",
			nil,
			day <= streak and COLORS.good or COLORS.sub
		)
	end
end

function Panels.Rebirth()
	local n = state.rebirths or 0
	local cost = Util.rebirthCost(n)
	local nowMult = Util.rebirthMultiplier(state)
	local nextMult = Util.rebirthMultiplier({ rebirths = n + 1 })
	panelTitle.Text = "🔁 환생"
	panelSub.Text = "지금까지 " .. n .. "번 환생 · 판매가 x" .. nowMult
	header("환생하면")
	row("판매가 x" .. nowMult .. " → x" .. nextMult, "모든 물약에 영구 적용됩니다", nil, COLORS.gold)
	row("유지", "펫, 장착, 발견한 물약, 총 수익(랭킹)", nil, COLORS.good)
	row(
		"초기화",
		"코인, 재료, 물약, 업그레이드, 제조 중인 물약",
		nil,
		Color3.fromRGB(255, 130, 130)
	)
	header("필요 코인: " .. Util.formatNumber(cost) .. " (보유 " .. Util.formatNumber(state.coins) .. ")")
	local p = math.clamp(state.coins / cost, 0, 1)
	row(string.format("진행도 %d%%", math.floor(p * 100)), "코인을 모으면 버튼이 켜져요", {
		{
			"환생하기",
			state.coins >= cost,
			function()
				act("Rebirth")
			end,
			COLORS.accent,
		},
	})
end

local function render()
	if not openPanel or not state then
		return
	end
	local pos = list.CanvasPosition
	clearList()
	Panels[openPanel]()
	list.CanvasPosition = pos
end

local function show(name)
	if openPanel == name then
		openPanel = nil
		panel.Visible = false
		return
	end
	openPanel = name
	panel.Visible = true
	list.CanvasPosition = Vector2.new()
	render()
end

---------------------------------------------------------------------------
-- 왼쪽 메뉴
---------------------------------------------------------------------------
local menu = new("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 10, 0.5, 0),
	Size = UDim2.fromOffset(120, 530),
	BackgroundTransparency = 1,
	Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center }) })

local menuItems = {
	{ "🎒 가방", "Bag" },
	{ "⚗ 제조", "Brew" },
	{ "🔧 강화", "Upgrades" },
	{ "🐾 펫", "Pets" },
	{ "📜 퀘스트", "Quests" },
	{ "🔁 환생", "Rebirth" },
	{ "🛒 상점", "Shop" },
}
for _, m in ipairs(menuItems) do
	button({ Size = UDim2.fromOffset(120, 50), Text = m[1], BackgroundColor3 = COLORS.panel, Parent = menu }, function()
		show(m[2])
	end)
end
button(
	{ Size = UDim2.fromOffset(120, 40), Text = "🏠 내 공방", BackgroundColor3 = COLORS.bg, Parent = menu },
	function()
		act("Teleport", "plot")
	end
)
button(
	{ Size = UDim2.fromOffset(120, 40), Text = "🥚 광장", BackgroundColor3 = COLORS.bg, Parent = menu },
	function()
		act("Teleport", "hub")
	end
)

---------------------------------------------------------------------------
-- 하단 : 가마솥 진행 막대
---------------------------------------------------------------------------
local brewBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.fromOffset(4 * 150, 54),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
	}),
})

local brewSlots = {}
for k = 1, 4 do
	local f = new("Frame", {
		Size = UDim2.fromOffset(140, 54),
		BackgroundColor3 = COLORS.bg,
		BackgroundTransparency = 0.15,
		Visible = false,
		Parent = brewBar,
	}, { corner(10) })
	local fill = new("Frame", {
		Size = UDim2.new(0, 0, 0, 8),
		Position = UDim2.new(0, 8, 1, -14),
		BackgroundColor3 = COLORS.accent,
		Parent = f,
	}, { corner(4) })
	local l = label({ Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 6), Text = "", Parent = f })
	brewSlots[k] = { frame = f, fill = fill, label = l }
end

---------------------------------------------------------------------------
-- 부화 연출 / 자랑 배너
---------------------------------------------------------------------------
local hatchFrame = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromOffset(340, 160),
	BackgroundColor3 = COLORS.bg,
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, { corner(18), new("UIStroke", { Thickness = 4, Color = COLORS.gold }) })
local hatchTitle = label({
	Size = UDim2.new(1, -20, 0, 40),
	Position = UDim2.fromOffset(10, 14),
	Text = "부화!",
	ZIndex = 6,
	Parent = hatchFrame,
})
local hatchName = label({
	Size = UDim2.new(1, -20, 0, 56),
	Position = UDim2.fromOffset(10, 56),
	Font = Enum.Font.FredokaOne,
	Text = "",
	ZIndex = 6,
	Parent = hatchFrame,
})
local hatchSub = label({
	Size = UDim2.new(1, -20, 0, 26),
	Position = UDim2.fromOffset(10, 118),
	TextColor3 = COLORS.sub,
	Text = "",
	ZIndex = 6,
	Parent = hatchFrame,
})

Remotes:WaitForChild("Hatch").OnClientEvent:Connect(function(petId)
	local def = Config.Pets[petId]
	if not def then
		return
	end
	local rar = Config.Rarities[def.rarity]
	hatchTitle.Text = "🥚 부화 성공!"
	hatchName.Text = def.name
	hatchName.TextColor3 = rar.color
	hatchSub.Text = rar.name .. " · 판매가 x" .. def.mult
	hatchFrame.UIStroke.Color = rar.color
	hatchFrame.Size = UDim2.fromOffset(60, 30)
	hatchFrame.Visible = true
	TweenService:Create(hatchFrame, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(340, 160) })
		:Play()
	task.delay(2.4, function()
		hatchFrame.Visible = false
	end)
end)

local banner = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 112),
	Size = UDim2.fromOffset(560, 40),
	BackgroundColor3 = Color3.fromRGB(120, 40, 90),
	Font = Enum.Font.FredokaOne,
	TextScaled = true,
	TextColor3 = COLORS.text,
	Visible = false,
	Parent = gui,
}, { corner(10) })

Remotes:WaitForChild("Announce").OnClientEvent:Connect(function(text, rarity)
	local rar = Config.Rarities[rarity]
	banner.Text = "📢 " .. text
	banner.BackgroundColor3 = rar and rar.color:Lerp(Color3.new(0, 0, 0), 0.45) or banner.BackgroundColor3
	banner.Visible = true
	task.delay(5, function()
		if banner.Text == "📢 " .. text then
			banner.Visible = false
		end
	end)
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general then
			general:DisplaySystemMessage("📢 " .. text)
		end
	end)
end)

---------------------------------------------------------------------------
-- 서버 이벤트 연결
---------------------------------------------------------------------------
Remotes:WaitForChild("State").OnClientEvent:Connect(function(s)
	state = s
	coinLabel.Text = "💰 " .. Util.formatNumber(s.coins)
	if lastCoins and s.coins > lastCoins then
		coinPop(s.coins - lastCoins)
	end
	lastCoins = s.coins
	render()
end)

-- 화면 가운데에 크게 튀어나오는 글자 (대박 제조 등)
local function burst(text, color)
	local l = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.32),
		Size = UDim2.fromOffset(520, 70),
		Font = Enum.Font.FredokaOne,
		TextColor3 = color,
		TextStrokeTransparency = 0,
		Text = text,
		ZIndex = 20,
		Parent = gui,
	})
	local sc = new("UIScale", { Scale = 0.3, Parent = l })
	TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(1.2, function()
		local tw = TweenService:Create(
			l,
			TweenInfo.new(0.5),
			{ TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, 0.26) }
		)
		tw:Play()
		tw.Completed:Wait()
		l:Destroy()
	end)
end

Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(text, kind)
	toast(text, kind)
	if kind == "crit" then
		burst(text, COLORS.gold)
	elseif kind == "quest" and string.find(text, "퀘스트 완료", 1, true) then
		burst("📜 퀘스트 완료!", Color3.fromRGB(120, 220, 255))
	end
end)

Remotes:WaitForChild("OpenUI").OnClientEvent:Connect(function(name)
	if openPanel ~= name then
		show(name)
	end
end)

---------------------------------------------------------------------------
-- 매 프레임 : 타이머, 진행 막대
---------------------------------------------------------------------------
local lastSecond = -1
RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	if state then
		for k = 1, 4 do
			local slot = brewSlots[k]
			local b = state.brews[k]
			if k > Util.cauldronCount(state) then
				slot.frame.Visible = false
			else
				slot.frame.Visible = true
				if b then
					local r = Config.RecipeById[b.recipeId]
					local p = math.clamp((t - b.startAt) / (b.finishAt - b.startAt), 0, 1)
					slot.fill.Size = UDim2.new(p, -16 * p, 0, 8)
					slot.fill.BackgroundColor3 = r.color
					slot.label.Text = r.name .. " x" .. b.count
				else
					slot.fill.Size = UDim2.new(0, 0, 0, 8)
					slot.label.Text = "가마솥 " .. k .. ": 비어 있음"
				end
			end
		end
	end
	local sec = math.floor(t)
	if sec ~= lastSecond then
		lastSecond = sec
		local ev = Util.getEvent(t)
		local rot = Util.getRotation(t)
		local evText
		if ev.fullMoon then
			evText = "🌕 보름달! 판매가 x"
				.. Config.FullMoonMultiplier
				.. " ("
				.. Util.formatTime(ev.fullMoonTimer)
				.. ")"
		else
			evText = "🌙 다음 보름달까지 " .. Util.formatTime(ev.fullMoonTimer)
		end
		if ev.weekend then
			evText = evText .. " · 🌾 주말 수확 x" .. Config.WeekendHarvestMultiplier
		end
		eventLabel.Text = evText
		local fr = Config.RecipeById[rot.featuredRecipe]
		local egg = Config.EggById[rot.limitedEgg]
		rotationLabel.Text = "⭐ 오늘의 주문: "
			.. fr.name
			.. " 2배 · ⏰ "
			.. egg.name
			.. " · "
			.. Util.formatTime(rot.endsIn)
		-- 시간에 따라 바뀌는 숫자(가격, 타이머)를 위해 1초마다 패널 갱신
		if openPanel == "Pets" or openPanel == "Brew" or openPanel == "Bag" or openPanel == "Quests" then
			render()
		end
	end
end)

toast("물약 공방에 오신 것을 환영합니다! 밭에서 재료를 수확해 보세요", "info")
