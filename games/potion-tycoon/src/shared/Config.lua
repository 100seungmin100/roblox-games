-- 물약 공방 타이쿤 : 게임 밸런스와 콘텐츠 설정
-- 숫자만 바꿔도 게임 밸런스를 조정할 수 있도록 모든 수치를 이 파일에 모았습니다.

local Config = {}

Config.DataStoreName = "PotionWorkshop_v1"
Config.MaxPlots = 6
Config.MaxPets = 50
Config.BaseEquipSlots = 3

-- 로블록스 스튜디오에서 테스트할 때 모든 게임패스를 가진 것으로 처리 (출시 전 false 권장)
Config.StudioGrantAllPasses = true

-- 한정 상품 로테이션 주기 (초) : 추천 물약 2배, 한정 알이 이 주기마다 바뀜
Config.RotationSeconds = 3600
-- 매 시간 처음 N초 동안 "보름달" 이벤트 (판매가 배수)
Config.FullMoonSeconds = 600
Config.FullMoonMultiplier = 1.5
Config.FeaturedMultiplier = 2
-- 주말(토, 일 UTC) 수확량 배수
Config.WeekendHarvestMultiplier = 2

---------------------------------------------------------------------------
-- 재료 : tier 는 정원 확장 단계 (1 = 처음부터 사용 가능)
---------------------------------------------------------------------------
Config.Ingredients = {
	{ id = "Herb", name = "달빛 허브", tier = 1, color = Color3.fromRGB(110, 220, 120) },
	{ id = "Mushroom", name = "통통 버섯", tier = 2, color = Color3.fromRGB(230, 120, 90) },
	{ id = "Crystal", name = "푸른 수정", tier = 3, color = Color3.fromRGB(100, 180, 255) },
	{ id = "Starflower", name = "별꽃", tier = 4, color = Color3.fromRGB(255, 225, 90) },
}

---------------------------------------------------------------------------
-- 물약 레시피 : value = 기본 판매가, time = 제조 시간(초)
---------------------------------------------------------------------------
Config.Recipes = {
	{
		id = "Healing",
		name = "치유 물약",
		value = 10,
		time = 4,
		color = Color3.fromRGB(255, 90, 110),
		needs = { Herb = 3 },
	},
	{
		id = "Vigor",
		name = "활력 물약",
		value = 45,
		time = 6,
		color = Color3.fromRGB(255, 170, 60),
		needs = { Herb = 2, Mushroom = 2 },
	},
	{
		id = "Invisible",
		name = "투명 물약",
		value = 200,
		time = 9,
		color = Color3.fromRGB(180, 220, 255),
		needs = { Mushroom = 2, Crystal = 2 },
	},
	{
		id = "Starlight",
		name = "별빛 영약",
		value = 1000,
		time = 14,
		color = Color3.fromRGB(255, 240, 140),
		needs = { Herb = 3, Crystal = 2, Starflower = 2 },
	},
	{
		id = "Rainbow",
		name = "무지개 비약",
		value = 4000,
		time = 20,
		color = Color3.fromRGB(220, 120, 255),
		needs = { Mushroom = 3, Crystal = 3, Starflower = 3 },
	},
}

---------------------------------------------------------------------------
-- 업그레이드 : costs 목록이 있으면 그대로 사용, 없으면 baseCost * growth^레벨
---------------------------------------------------------------------------
Config.Upgrades = {
	{
		id = "GardenTier",
		name = "정원 확장",
		desc = "새로운 재료 밭이 열립니다",
		maxLevel = 3,
		costs = { 300, 4000, 40000 },
	},
	{
		id = "HarvestAmount",
		name = "수확량 증가",
		desc = "한 번 수확할 때 재료 +1",
		maxLevel = 25,
		baseCost = 40,
		growth = 1.55,
	},
	{
		id = "BatchSize",
		name = "가마솥 크기",
		desc = "한 번에 만드는 물약 +1개",
		maxLevel = 15,
		baseCost = 150,
		growth = 1.7,
	},
	{
		id = "AutoHarvester",
		name = "자동 수확 요정",
		desc = "요정이 열린 밭을 자동으로 수확합니다",
		maxLevel = 5,
		costs = { 800, 5000, 20000, 80000, 300000 },
	},
	{
		id = "Cauldrons",
		name = "가마솥 추가",
		desc = "동시에 제조할 수 있는 가마솥 +1",
		maxLevel = 3,
		costs = { 1500, 20000, 200000 },
	},
	{
		id = "BrewSpeed",
		name = "불꽃 강화",
		desc = "제조 시간 -6%",
		maxLevel = 10,
		baseCost = 200,
		growth = 1.65,
	},
	{
		id = "SellBonus",
		name = "가게 홍보",
		desc = "판매 가격 +10%",
		maxLevel = 20,
		baseCost = 500,
		growth = 1.6,
	},
	{
		id = "LuckyLadle",
		name = "행운의 국자",
		desc = "대박 제조 확률 +3%",
		maxLevel = 10,
		baseCost = 1000,
		growth = 1.75,
	},
}

-- 자동 수확 요정 레벨별 수확 간격 (초)
Config.AutoHarvestIntervals = { 8, 6, 4, 3, 2 }

-- 대박 제조 : 제조가 끝날 때 확률로 물약이 multiplier 배
Config.CritBrew = {
	baseChance = 0.08,
	perLevel = 0.03, -- 행운의 국자 레벨당
	maxChance = 0.5,
	multiplier = 2,
}

---------------------------------------------------------------------------
-- 환생 : 코인, 재료, 물약, 업그레이드를 초기화하는 대신 판매가 영구 배수
-- 펫, 발견한 물약, 총 수익(랭킹)은 그대로 유지
---------------------------------------------------------------------------
Config.Rebirth = {
	baseCost = 150000, -- 첫 환생에 필요한 코인
	growth = 3, -- 환생할 때마다 비용 배수
	bonusPerRebirth = 0.5, -- 환생 1회당 판매가 +50%
	startCoins = 100, -- 환생 직후 받는 코인 (첫 업그레이드를 바로 살 수 있게)
}

---------------------------------------------------------------------------
-- 일일 퀘스트와 출석 보상 (하루 = UTC 0시 기준, 한국 시간 오전 9시)
-- reward 는 "보상 단위" 배수. 보상 단위 = 지금 만들 수 있는 가장 비싼 물약 값 (Util.rewardUnit)
---------------------------------------------------------------------------
Config.DailyQuestCount = 3
Config.QuestRewardMin = 50 -- 보상 단위 최소값 (게임 초반)
Config.Quests = {
	{ id = "Harvest", kind = "harvest", goal = 80, text = "재료 %d개 수확하기", reward = 6 },
	{ id = "Brew", kind = "brew", goal = 25, text = "물약 %d개 만들기", reward = 8 },
	{ id = "Sell", kind = "sell", goal = 30, text = "물약 %d개 판매하기", reward = 8 },
	{ id = "Upgrade", kind = "upgrade", goal = 3, text = "업그레이드 %d번 하기", reward = 6 },
	{ id = "Hatch", kind = "hatch", goal = 2, text = "알 %d개 부화시키기", reward = 6 },
}
-- 오늘의 퀘스트를 모두 받으면 추가 보너스
Config.QuestAllClearReward = 12
-- 연속 출석 N일차 보상 (7일 이후는 마지막 값 반복)
Config.LoginRewards = { 3, 4, 5, 6, 8, 10, 15 }

---------------------------------------------------------------------------
-- 환생 : 코인, 재료, 물약, 업그레이드를 초기화하는 대신 판매가 영구 배수
-- 펫, 발견한 물약, 총 수익(랭킹)은 그대로 유지
---------------------------------------------------------------------------
Config.Rebirth = {
	baseCost = 150000, -- 첫 환생에 필요한 코인
	growth = 3, -- 환생할 때마다 비용 배수
	bonusPerRebirth = 0.5, -- 환생 1회당 판매가 +50%
	startCoins = 100, -- 환생 직후 받는 코인 (첫 업그레이드를 바로 살 수 있게)
}

---------------------------------------------------------------------------
-- 펫(마법 친구) : mult = 판매가 배수. 장착한 펫의 (mult - 1) 을 모두 더해 적용
---------------------------------------------------------------------------
Config.Rarities = {
	Common = { name = "일반", order = 1, color = Color3.fromRGB(200, 200, 200) },
	Rare = { name = "희귀", order = 2, color = Color3.fromRGB(90, 170, 255) },
	Epic = { name = "영웅", order = 3, color = Color3.fromRGB(190, 100, 255) },
	Legendary = { name = "전설", order = 4, color = Color3.fromRGB(255, 190, 40) },
	Mythic = { name = "신화", order = 5, color = Color3.fromRGB(255, 70, 120) },
}

Config.Pets = {
	Slime = { name = "젤리 슬라임", rarity = "Common", mult = 1.1, color = Color3.fromRGB(120, 230, 140) },
	Bat = { name = "꼬마 박쥐", rarity = "Rare", mult = 1.25, color = Color3.fromRGB(90, 70, 120) },
	Owl = { name = "책벌레 부엉이", rarity = "Epic", mult = 1.5, color = Color3.fromRGB(170, 130, 90) },
	Ember = { name = "불씨 도마뱀", rarity = "Legendary", mult = 2.2, color = Color3.fromRGB(255, 120, 40) },

	CrystalFox = { name = "수정 여우", rarity = "Rare", mult = 1.5, color = Color3.fromRGB(150, 210, 255) },
	Golem = { name = "이끼 골렘", rarity = "Epic", mult = 1.9, color = Color3.fromRGB(100, 140, 90) },
	Wyvern = { name = "하늘 와이번", rarity = "Legendary", mult = 3, color = Color3.fromRGB(80, 200, 220) },
	Unicorn = { name = "무지개 유니콘", rarity = "Mythic", mult = 5, color = Color3.fromRGB(255, 180, 240) },

	MoonRabbit = { name = "달토끼", rarity = "Epic", mult = 2.5, color = Color3.fromRGB(235, 235, 255) },
	MoonCat = { name = "초승달 고양이", rarity = "Legendary", mult = 4, color = Color3.fromRGB(120, 120, 200) },
	MoonQueen = { name = "달의 여왕 나방", rarity = "Mythic", mult = 8, color = Color3.fromRGB(200, 200, 255) },

	SunChick = { name = "햇살 병아리", rarity = "Epic", mult = 2.5, color = Color3.fromRGB(255, 230, 100) },
	SunLion = { name = "황금 사자", rarity = "Legendary", mult = 4, color = Color3.fromRGB(255, 180, 60) },
	SunDragon = { name = "태양 용", rarity = "Mythic", mult = 8, color = Color3.fromRGB(255, 100, 40) },

	FrostPenguin = { name = "서리 펭귄", rarity = "Epic", mult = 2.5, color = Color3.fromRGB(180, 230, 255) },
	FrostFox = { name = "눈꽃 여우", rarity = "Legendary", mult = 4, color = Color3.fromRGB(230, 250, 255) },
	FrostSpirit = { name = "겨울 정령", rarity = "Mythic", mult = 8, color = Color3.fromRGB(140, 200, 255) },
}

-- weight = 뽑기 가중치
Config.Eggs = {
	{
		id = "BasicEgg",
		name = "나무 알",
		cost = 500,
		color = Color3.fromRGB(200, 160, 110),
		pets = {
			{ id = "Slime", weight = 60 },
			{ id = "Bat", weight = 28 },
			{ id = "Owl", weight = 10 },
			{ id = "Ember", weight = 2 },
		},
	},
	{
		id = "CrystalEgg",
		name = "수정 알",
		cost = 12000,
		color = Color3.fromRGB(120, 200, 255),
		pets = {
			{ id = "CrystalFox", weight = 55 },
			{ id = "Golem", weight = 32 },
			{ id = "Wyvern", weight = 11 },
			{ id = "Unicorn", weight = 2 },
		},
	},
}

-- 한정 알 : 로테이션마다 하나만 살 수 있음
Config.LimitedEggs = {
	{
		id = "MoonEgg",
		name = "달빛 한정 알",
		cost = 40000,
		limited = true,
		color = Color3.fromRGB(200, 200, 255),
		pets = { { id = "MoonRabbit", weight = 70 }, { id = "MoonCat", weight = 27 }, { id = "MoonQueen", weight = 3 } },
	},
	{
		id = "SunEgg",
		name = "태양 한정 알",
		cost = 40000,
		limited = true,
		color = Color3.fromRGB(255, 200, 80),
		pets = { { id = "SunChick", weight = 70 }, { id = "SunLion", weight = 27 }, { id = "SunDragon", weight = 3 } },
	},
	{
		id = "FrostEgg",
		name = "서리 한정 알",
		cost = 40000,
		limited = true,
		color = Color3.fromRGB(170, 230, 255),
		pets = {
			{ id = "FrostPenguin", weight = 70 },
			{ id = "FrostFox", weight = 27 },
			{ id = "FrostSpirit", weight = 3 },
		},
	},
}

-- 이 등급 이상을 뽑으면 서버 전체에 자랑 메시지
Config.AnnounceRarityOrder = 4

---------------------------------------------------------------------------
-- 수익화 : 크리에이터 대시보드에서 만든 ID를 넣으세요. 0 이면 상점에 "준비 중"으로 표시
---------------------------------------------------------------------------
Config.GamePasses = {
	{ key = "FastBrew", name = "번개 가마솥", desc = "제조 시간이 절반으로 줄어듭니다", id = 0 },
	{
		key = "AutoSell",
		name = "배달 부엉이",
		desc = "완성된 물약을 자동 판매, 어디서나 판매 가능",
		id = 0,
	},
	{ key = "ExtraPetSlot", name = "펫 슬롯 +1", desc = "펫을 하나 더 장착할 수 있습니다", id = 0 },
	{ key = "VIP", name = "VIP 공방", desc = "판매 가격 +25%, 머리 위 VIP 표시", id = 0 },
}

Config.DevProducts = {
	{ key = "CoinChest", name = "코인 상자", desc = "지금까지 번 돈의 5% (최소 1,000 코인)", id = 0 },
	{ key = "LuckPotion", name = "행운의 물약", desc = "15분 동안 희귀 펫 확률 2배", id = 0 },
	{
		key = "InstantBrew",
		name = "시간 가속 모래시계",
		desc = "제조 중인 물약이 즉시 완성됩니다",
		id = 0,
	},
}

Config.LuckDuration = 15 * 60
Config.VIPSellMultiplier = 1.25

---------------------------------------------------------------------------
-- 조회용 테이블 (수정하지 마세요)
---------------------------------------------------------------------------
Config.IngredientById = {}
for _, ing in ipairs(Config.Ingredients) do
	Config.IngredientById[ing.id] = ing
end
Config.RecipeById = {}
for _, r in ipairs(Config.Recipes) do
	Config.RecipeById[r.id] = r
end
Config.UpgradeById = {}
for _, u in ipairs(Config.Upgrades) do
	Config.UpgradeById[u.id] = u
end
Config.EggById = {}
for _, e in ipairs(Config.Eggs) do
	Config.EggById[e.id] = e
end
for _, e in ipairs(Config.LimitedEggs) do
	Config.EggById[e.id] = e
end
Config.QuestById = {}
for _, q in ipairs(Config.Quests) do
	Config.QuestById[q.id] = q
end
Config.PassByKey = {}
for _, p in ipairs(Config.GamePasses) do
	Config.PassByKey[p.key] = p
end
Config.ProductByKey = {}
for _, p in ipairs(Config.DevProducts) do
	Config.ProductByKey[p.key] = p
end

return Config
