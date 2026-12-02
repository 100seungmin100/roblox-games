# 물약 공방 타이쿤 설계 문서 (v0.1)

스팀의 제작·판매 시뮬레이션 장르를 참고한 **오리지널** 로블록스 타이쿤입니다.
특정 게임의 이름, 아트, 캐릭터는 쓰지 않으며, 테마는 로블록스 규정에 안전한 "마법 물약 공방"입니다.

## 1. 핵심 루프

```
밭에서 재료 수확 → 가마솥에서 물약 제조(시간 소요) → 판매대에서 판매(코인)
        ↑                                                   ↓
  업그레이드(수확량, 가마솥, 자동 수확, 정원 확장)  ←  코인  →  알 부화(펫 = 판매가 배수)
```

- 30초 안에 첫 판매, 5분 안에 첫 업그레이드와 두 번째 재료가 열리도록 수치를 잡았습니다.
- 수익 배수 = 기본가 × 가게 홍보 × 펫 배수 × VIP × 보름달 × 오늘의 주문.

## 2. 콘텐츠 (전부 `src/shared/Config.lua`)

| 항목 | 내용 |
|---|---|
| 재료 4종 | 달빛 허브, 통통 버섯, 푸른 수정, 별꽃 (정원 확장 단계별 해금) |
| 물약 5종 | 치유(10) → 활력(45) → 투명(200) → 별빛 영약(1,000) → 무지개 비약(4,000) |
| 업그레이드 7종 | 정원 확장, 수확량, 가마솥 크기(배치), 자동 수확 요정, 가마솥 추가(최대 4), 불꽃 강화, 가게 홍보 |
| 펫 17종 / 5등급 | 일반 ~ 신화, 장착 3칸(+1 패스), 배수는 (mult-1) 합산 |
| 알 | 나무 알(500), 수정 알(12,000), 한정 알 3종(40,000, 1시간마다 교체) |

## 3. 시간 한정 요소 (희소성)

| 요소 | 주기 | 효과 |
|---|---|---|
| 오늘의 주문 | 1시간 | 지정 물약 판매가 2배 |
| 한정 알 | 1시간 | 달빛/태양/서리 알 중 하나만 구매 가능 |
| 보름달 | 매시 정각부터 10분 | 판매가 1.5배 |
| 주말 수확제 | 토·일 (UTC) | 수확량 2배 |

모든 서버가 `workspace:GetServerTimeNow()` 기준으로 같은 로테이션을 봅니다 (`Util.getRotation`, `Util.getEvent`).

## 4. 자랑 요소

- 머리 위 총 수익 표시, VIP 별 표시
- 전설 이상 펫 부화 시 서버 전체 배너 + 채팅 알림
- 광장의 전체 랭킹 보드 (OrderedDataStore, 총 수익 기준)
- 펫이 플레이어를 따라다님 (등급이 높을수록 크고 빛남)

## 5. 수익화 (핵심 플레이는 막지 않음)

| 종류 | 이름 | 효과 |
|---|---|---|
| 패스 | 번개 가마솥 | 제조 시간 50% |
| 패스 | 배달 부엉이 | 자동 판매 + 어디서나 판매 |
| 패스 | 펫 슬롯 +1 | 장착 4칸 |
| 패스 | VIP 공방 | 판매가 +25%, VIP 표시 |
| 상품(반복) | 코인 상자 | 총 수익의 5% (최소 1,000) |
| 상품(반복) | 행운의 물약 | 15분 영웅 이상 확률 2배 |
| 상품(반복) | 시간 가속 모래시계 | 제조 즉시 완료 |

ID는 `Config.GamePasses` / `Config.DevProducts` 의 `id` 에 넣습니다. 0이면 상점에 "준비 중"으로 보입니다.
영수증은 플레이어 데이터에 저장해 중복 지급을 막습니다.

## 6. 코드 구조와 병렬 작업 분담

```
src/
  shared/Config.lua          ← 경제·수집 데이터 담당 (수치, 레시피, 펫, 알, 상품)
  shared/Util.lua            ← 경제 담당 (가격, 시간, 로테이션 계산. 서버/클라 공용)
  server/GameServer/
    init.server.lua          ← 게임 로직 (액션, 루프, 입장/퇴장, 영수증)
    DataManager.lua          ← 저장 담당 (DataStore, 랭킹)
    MapBuilder.lua           ← 맵·건물 담당 (코드로 맵 생성)
  client/PotionClient.client.lua ← UI 담당
```

각 담당이 지켜야 할 **계약(인터페이스)**:

### 맵·건물 (`MapBuilder.lua`)
`MapBuilder.build()` 가 아래 형태를 돌려주면 나머지 코드는 그대로 동작합니다. 모델을 직접 만든 에셋으로 바꿔도 이 필드만 유지하면 됩니다.
```
plots[i] = { spawnCFrame, signLabel(TextLabel), sellPart, sellPrompt,
             beds[ingId] = { part, plants{Part}, lockGui, nameGui, prompt },
             cauldrons[1..4] = { body, liquid, fire, emitter, label, prompt } }
hub = { eggStands[eggId | "LIMITED"] = { egg, label, prompt }, boardLabels[1..10] }
petsFolder
```

### 경제·수집 데이터 (`Config.lua`, `Util.lua`)
- 새 재료/물약/펫/알은 Config 표에 한 줄 추가로 끝나야 합니다 (UI, 저장은 자동 반영).
- 가격·시간 공식은 반드시 `Util` 에만 둡니다 (서버와 UI가 같은 숫자를 보여주도록).

### UI (`PotionClient.client.lua`)
- 서버 → 클라: `State`(전체 상태 스냅샷), `Notify(text, kind)`, `OpenUI(panelName)`, `Announce(text, rarity)`, `Hatch(petId)`
- 클라 → 서버: `Action:InvokeServer(name, arg)` → `ok, message`
  - `Brew(recipeId)`, `Upgrade(upgradeId)`, `HatchEgg(eggId)`, `EquipPet(uid)`, `UnequipPet(uid)`, `EquipBest()`, `ReleasePet(uid)`, `SellAll()`, `Teleport("plot"|"hub")`
- UI는 판정을 하지 않고 표시만 합니다.

### 수익화 (`Config.lua` 상품 표 + `init.server.lua` 의 `grantProduct`, `loadPasses`)
- 새 상품은 Config 에 추가하고 `grantProduct` 에 분기 하나를 더합니다.

## 7. 저장 데이터

```
{ version, coins, totalEarned, potionsSold, ingredients{}, potions{}, upgrades{},
  pets[{uid,id}], equipped[uid], luckUntil, receipts{purchaseId=time}, discovered{} }
```
새 필드는 `DataManager.defaultData()` 에 추가하면 기존 저장본에 자동으로 채워집니다.
불러오기에 실패하면 덮어쓰기 방지를 위해 그 세션은 저장하지 않습니다.

## 8. 다음 단계 후보

1. 실제 에셋(가마솥, 밭, 펫 모델)으로 교체
2. 환생(리버스) 시스템 : 코인 초기화 대신 영구 배수
3. 일일 퀘스트 / 로그인 보상
4. 친구 공방 방문 보너스, 거래
5. 모바일 UI 크기 조정
