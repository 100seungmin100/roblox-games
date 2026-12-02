-- 맵을 코드로 자동 생성 : 중앙 광장 + 플레이어 공방 6개
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("PotionShared"):WaitForChild("Config"))

local MapBuilder = {}

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local function billboard(adornee, text, size, offsetY, color)
	local gui = Instance.new("BillboardGui")
	gui.Size = size or UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, offsetY or 4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
	gui.Adornee = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = gui
	gui.Parent = adornee
	return gui, label
end

local function prompt(parentPart, actionText, objectText, distance)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText or ""
	pp.HoldDuration = 0
	pp.MaxActivationDistance = distance or 12
	pp.RequiresLineOfSight = false
	pp.Parent = parentPart
	return pp
end

local function buildPlot(index, folder)
	local col = (index - 1) % 3
	local row = math.floor((index - 1) / 3)
	local x = (col - 1) * 130
	local z = (row == 0) and -140 or 140
	-- 공방의 앞(-Z 방향)이 중앙 광장을 바라보도록 회전
	local cf = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, 0))
	local function at(lx, ly, lz)
		return cf * CFrame.new(lx, ly, lz)
	end

	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model.Parent = folder

	local plot = { index = index, model = model, beds = {}, cauldrons = {} }

	part({
		Name = "Floor",
		Size = Vector3.new(100, 1, 100),
		CFrame = at(0, 0.5, 0),
		Material = Enum.Material.WoodPlanks,
		Color = Color3.fromRGB(196, 160, 120),
		Parent = model,
	})
	-- 광장으로 가는 길
	part({
		Name = "Path",
		Size = Vector3.new(12, 0.6, 46),
		CFrame = at(0, 0.3, -72),
		Material = Enum.Material.Cobblestone,
		Color = Color3.fromRGB(150, 150, 150),
		Parent = model,
	})

	-- 낮은 울타리 (앞쪽은 입구)
	local fenceColor = Color3.fromRGB(120, 85, 60)
	part({
		Size = Vector3.new(100, 2, 1),
		CFrame = at(0, 2, 49.5),
		Color = fenceColor,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	part({
		Size = Vector3.new(1, 2, 100),
		CFrame = at(-49.5, 2, 0),
		Color = fenceColor,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	part({
		Size = Vector3.new(1, 2, 100),
		CFrame = at(49.5, 2, 0),
		Color = fenceColor,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	part({
		Size = Vector3.new(42, 2, 1),
		CFrame = at(-29, 2, -49.5),
		Color = fenceColor,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	part({
		Size = Vector3.new(42, 2, 1),
		CFrame = at(29, 2, -49.5),
		Color = fenceColor,
		Material = Enum.Material.Wood,
		Parent = model,
	})

	-- 간판
	part({ Size = Vector3.new(1, 10, 1), CFrame = at(-9, 5, -52), Color = fenceColor, Parent = model })
	part({ Size = Vector3.new(1, 10, 1), CFrame = at(9, 5, -52), Color = fenceColor, Parent = model })
	local sign = part({
		Name = "Sign",
		Size = Vector3.new(20, 5, 1),
		CFrame = at(0, 9, -52),
		Color = Color3.fromRGB(90, 60, 110),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(400, 100)
	sg.Parent = sign
	local signLabel = Instance.new("TextLabel")
	signLabel.Size = UDim2.fromScale(1, 1)
	signLabel.BackgroundTransparency = 1
	signLabel.Font = Enum.Font.FredokaOne
	signLabel.TextScaled = true
	signLabel.TextColor3 = Color3.fromRGB(255, 235, 180)
	signLabel.Text = "빈 공방"
	signLabel.Parent = sg
	plot.signLabel = signLabel

	plot.spawnCFrame = at(0, 4, -30)

	-- 재료 밭
	for k, ing in ipairs(Config.Ingredients) do
		local bed = part({
			Name = "Bed_" .. ing.id,
			Size = Vector3.new(16, 1.2, 14),
			CFrame = at(-30, 1.6, -30 + (k - 1) * 20),
			Material = Enum.Material.Ground,
			Color = Color3.fromRGB(105, 75, 50),
			Parent = model,
		})
		local plants = {}
		local rng = Random.new(index * 100 + k)
		for _ = 1, 7 do
			local px = rng:NextNumber(-6, 6)
			local pz = rng:NextNumber(-5, 5)
			local plant = part({
				Name = "Plant",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.8, 1.8, 1.8),
				CFrame = bed.CFrame * CFrame.new(px, 1.4, pz),
				Color = ing.color,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = model,
			})
			table.insert(plants, plant)
		end
		local lockGui, lockLabel =
			billboard(bed, "🔒 " .. ing.name .. "\n정원 확장 필요", UDim2.fromScale(12, 3.5), 4)
		local nameGui = billboard(bed, ing.name, UDim2.fromOffset(160, 30), 3.5, ing.color)
		local pp = prompt(bed, "수확", ing.name)
		plot.beds[ing.id] =
			{ part = bed, plants = plants, lockGui = lockGui, lockLabel = lockLabel, nameGui = nameGui, prompt = pp }
	end

	-- 가마솥 4개 (해금된 만큼만 보임)
	local cauldronSpots = { { 12, -10 }, { 32, -10 }, { 12, 14 }, { 32, 14 } }
	for k, spot in ipairs(cauldronSpots) do
		local body = part({
			Name = "Cauldron" .. k,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(5, 8, 8),
			CFrame = at(spot[1], 3.5, spot[2]) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(50, 50, 60),
			Parent = model,
		})
		local liquid = part({
			Name = "Liquid",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, 7, 7),
			CFrame = at(spot[1], 6.1, spot[2]) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(80, 60, 120),
			CanCollide = false,
			Parent = model,
		})
		local fire = part({
			Name = "Fire",
			Size = Vector3.new(6, 0.4, 6),
			CFrame = at(spot[1], 1.2, spot[2]),
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 120, 30),
			CanCollide = false,
			Parent = model,
		})
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 12
		emitter.Lifetime = NumberRange.new(0.8, 1.4)
		emitter.Speed = NumberRange.new(3, 6)
		emitter.SpreadAngle = Vector2.new(15, 15)
		emitter.Size = NumberSequence.new(0.6, 0)
		emitter.EmissionDirection = Enum.NormalId.Right -- 실린더가 세워져 있어 Right 가 위쪽
		emitter.Enabled = false
		emitter.Parent = liquid
		-- 크기를 스터드 단위로 지정해 멀리서 봐도 옆 가마솥 이름표와 겹치지 않게 함
		local _, label = billboard(body, "가마솥", UDim2.fromScale(9, 2.2), 6)
		local pp = prompt(body, "제조", "가마솥")
		plot.cauldrons[k] = { body = body, liquid = liquid, fire = fire, emitter = emitter, label = label, prompt = pp }
	end

	-- 판매대
	local counter = part({
		Name = "SellCounter",
		Size = Vector3.new(14, 4, 5),
		CFrame = at(32, 3, -40),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(160, 110, 70),
		Parent = model,
	})
	part({
		Size = Vector3.new(14, 0.4, 5.4),
		CFrame = at(32, 5.2, -40),
		Color = Color3.fromRGB(240, 220, 180),
		Parent = model,
	})
	billboard(counter, "💰 물약 판매대", UDim2.fromOffset(220, 50), 5, Color3.fromRGB(255, 230, 120))
	plot.sellPart = counter
	plot.sellPrompt = prompt(counter, "모두 판매", "판매대")

	return plot
end

local function buildHub(folder)
	local hub = { eggStands = {} }
	part({
		Name = "Plaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 80, 80),
		CFrame = CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Cobblestone,
		Color = Color3.fromRGB(170, 165, 180),
		Parent = folder,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 1.5, 22)
	spawn.Material = Enum.Material.Neon
	spawn.Color = Color3.fromRGB(180, 140, 255)
	spawn.Transparency = 0.3
	spawn.Parent = folder

	-- 알 상점
	local stands = {
		{ eggId = "BasicEgg", x = -24 },
		{ eggId = "CrystalEgg", x = 0 },
		{ eggId = "LIMITED", x = 24 },
	}
	for _, s in ipairs(stands) do
		local pedestal = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3, 7, 7),
			CFrame = CFrame.new(s.x, 2.5, -14) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Marble,
			Color = Color3.fromRGB(240, 240, 250),
			Parent = folder,
		})
		local egg = part({
			Name = "Egg",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(4, 4, 4),
			CFrame = CFrame.new(s.x, 6.5, -14),
			Material = Enum.Material.SmoothPlastic,
			Parent = folder,
		})
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1.3, 1)
		mesh.Parent = egg
		local _, label = billboard(egg, "", UDim2.fromOffset(240, 70), 5)
		local pp = prompt(pedestal, "알 상점 열기", "", 14)
		local def = Config.EggById[s.eggId]
		if def then
			egg.Color = def.color
			label.Text = def.name .. "\n" .. def.cost .. " 코인"
		end
		hub.eggStands[s.eggId] = { egg = egg, label = label, prompt = pp }
	end

	-- 전체 랭킹 보드
	local board = part({
		Name = "Leaderboard",
		Size = Vector3.new(26, 18, 1),
		CFrame = CFrame.lookAt(Vector3.new(0, 11, 36), Vector3.new(0, 11, 0)),
		Color = Color3.fromRGB(40, 30, 60),
		Material = Enum.Material.SmoothPlastic,
		Parent = folder,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(520, 360)
	sg.Parent = board
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 50)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 215, 90)
	title.Text = "🏆 최고의 물약 장인 (총 수익)"
	title.Parent = sg
	hub.boardLabels = {}
	for i = 1, 10 do
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -20, 0, 29)
		l.Position = UDim2.fromOffset(10, 50 + (i - 1) * 30)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Text = i .. ". -"
		l.Parent = sg
		hub.boardLabels[i] = l
	end

	return hub
end

function MapBuilder.build()
	Lighting.ClockTime = 15
	Lighting.Brightness = 2

	-- 편집 모드에서 미리 보기용으로 만들어 둔 맵이 있으면 지우고 새로 만듦
	-- (실행 중에는 코드가 만든 맵의 부품을 참조해야 하기 때문)
	local preview = workspace:FindFirstChild("PotionMap")
	if preview then
		preview:Destroy()
	end
	local oldPets = workspace:FindFirstChild("Pets")
	if oldPets then
		oldPets:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "PotionMap"
	folder.Parent = workspace

	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = Vector3.new(700, 2, 700)
	ground.CFrame = CFrame.new(0, -1, 0)
	ground.Material = Enum.Material.Grass
	ground.Color = Color3.fromRGB(100, 170, 90)
	ground.Parent = folder

	local hub = buildHub(folder)
	local plots = {}
	for i = 1, Config.MaxPlots do
		plots[i] = buildPlot(i, folder)
	end

	local petsFolder = Instance.new("Folder")
	petsFolder.Name = "Pets"
	petsFolder.Parent = workspace

	return { plots = plots, hub = hub, petsFolder = petsFolder }
end

return MapBuilder
