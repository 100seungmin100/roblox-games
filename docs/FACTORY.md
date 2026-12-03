# 게임 공장 (FACTORY) 설계

스팀에서 잘 되는 게임의 **장르와 핵심 루프만** 가져와 로블록스 게임으로 조금씩 다르게 대량 생산하고, 지표가 좋은 게임만 계속 키우는 파이프라인 설계입니다.
이 문서는 설계만 담습니다. 구현은 7장의 스레드 단위로 나눠 진행합니다.

## 0. 원칙

- **사람 손은 묶음으로.** 사용자가 해야 하는 일은 8장 한 목록에 모으고, 10개 단위로 한 번에 처리합니다.
- **게임 하나 = 스펙 파일 하나.** 게임 사이의 차이는 스펙(수치, 테마, 변형 옵션)에만 있고, 코드는 장르 템플릿을 공유합니다.
- **검사는 바뀐 게임만.** 저장소가 공개라 GitHub Actions는 무료지만, 게임이 많아져도 PR 하나가 짧게 끝나도록 바뀐 게임만 검사합니다 (6장).
- **공개 저장소에 비밀을 두지 않습니다.** API 키는 GitHub 시크릿과 사용자 컴퓨터 `.env`에만, 수익·지표 숫자는 저장소 밖에만 둡니다.
- **복제 금지.** 원작의 이름, 캐릭터, 아트, 맵, 음악, UI 배치는 가져오지 않습니다. 장르와 메커니즘만 씁니다.
- **수치는 처음엔 추정값.** 아래 기준값은 출발점이고, 첫 10개 게임의 데이터로 다시 맞춥니다.

## 1. 게임 고르기

### 1.1 출처와 추출

1. 스팀 최고 판매/최다 동접 차트와 SteamDB 태그 통계에서 최근 1년 안에 뜬 게임을 고릅니다.
2. 게임마다 **장르 템플릿 하나 + 핵심 루프 한 문장 + 변형 축 2~3개**만 적습니다. 게임 이름은 `docs/ideas.toml`의 참고 메모에만 남고, 코드·스펙·게임 안 텍스트에는 들어가지 않습니다.
3. 로블록스에 맞게 바꿉니다: 세션 10~20분, 모바일 터치, 여러 명이 한 서버, 접속 끊김에도 진행이 남는 구조.

### 1.2 장르 → 템플릿 대응 (초기 후보)

| 스팀에서 뜬 장르 | 핵심 루프 | 템플릿 | 로블록스 적합도 |
| --- | --- | --- | --- |
| 가게 운영 시뮬 (마트·카드샵·주유소류) | 물건 들여오기 → 진열 → 손님 판매 → 가게 확장 | `tycoon` | 높음 (물약 공방과 같은 뼈대) |
| 청소·수리 시뮬 | 도구로 영역 처리 → 보상 → 도구 업그레이드 | `simulator` | 높음 |
| 채집·클리커 성장 | 반복 행동 → 재화 → 배수 업그레이드 → 환생 | `simulator` | 높음 |
| 호드 서바이버 (뱀서류) | 이동만 조작 → 자동 공격 → 레벨업 선택지 3개 | `roguelite` | 중간 (모바일 조작 단순해서 유리) |
| 협동 탈출·수집 (회수 공포류) | 팀이 위험 지역에서 물건 회수 → 할당량 → 다음 날 | `survival` | 중간 (공포 수위 주의) |
| 웨이브 방어·기지 건설 | 낮에 짓고 밤에 막기 | `survival` | 중간 |
| 협동 등반·장애물 | 서로 돕는 이동 퍼즐 | (나중에 `obby`) | 높음, 2차 템플릿 |

### 1.3 제외 목록 (로블록스 규정)

- 도박·카지노: 포커/슬롯 테마 덱빌더, 실제 화폐 같은 베팅. 랜덤 상품(알, 뽑기)은 **로벅스로 직접 사지 않게** 하고, 확률을 게임 안에 표시합니다.
- 마약·술·담배 제조·판매 테마 (예: 약물 제조 시뮬) → 물약, 음식, 꽃 같은 테마로만 바꿔도 핵심 루프가 같으면 제외합니다.
- 과도한 고어, 실존 브랜드·인물, 정치 테마.
- 게임마다 공개 전에 성숙도 설문(Maturity & Compliance)을 채워야 합니다 (8장).

### 1.4 독창성 점검표 (스펙 생성 때 자동 확인)

- 이름·설명에 원작 이름이나 캐릭터 이름이 없다 (금지어 목록 `docs/ideas.toml`의 `banned_words`).
- 테마(세계관)가 원작과 다르다.
- 변형 축이 최소 2개 켜져 있다.
- 다른 우리 게임과 `template + theme`이 겹치지 않는다.

## 2. 스펙 형식과 생성기

### 2.1 스펙 파일 `games/<id>/game.toml`

기존 `game.toml`을 확장합니다. 배포 정보(`[deploy]`)와 게임 설계(`[spec]`)를 한 파일에 둡니다.

```toml
display_name = "Mushroom Bakery Tycoon"
deploy_key = "MUSHROOM_BAKERY"      # 기존 호환

[deploy]
universe_id = 0                      # 0 = 아직 슬롯 미할당 (4장). ID는 공개 값이라 시크릿이 아님
place_id = 0

[spec]
template = "tycoon"                  # tycoon | simulator | survival | roguelite
template_version = 1
idea = "shop-sim"                    # docs/ideas.toml 의 키
theme = "mushroom-forest"            # 색 팔레트, 재질, 소품 세트
seed = 48213                         # 맵 배치, 이름 조합 등 랜덤 요소

[spec.names]                         # 화면에 보이는 단어
currency = "Spores"
producer = "Oven"
product = "Bread"

[spec.tuning]                        # 템플릿이 받는 숫자 (없으면 템플릿 기본값)
start_cash = 50
price_growth = 1.15
rebirth_at = 1e6

[spec.variants]                      # 템플릿이 제공하는 변형 스위치
weather_events = true
coop_orders = true
pets = false

[spec.monetization]                  # Products.luau 생성용
passes = ["vip", "double_cash", "auto_collect"]
products = ["cash_small", "cash_large", "skip_wait"]
```

### 2.2 생성기 `scripts/new.luau`

프로젝트 규칙의 "생성기(scripts/new.*)"입니다. Lune 스크립트라 윈도우와 Claude 환경에서 똑같이 돕니다.

```
lune run scripts/new game <id> --template tycoon --idea shop-sim --theme mushroom-forest
lune run scripts/new game <id> --from games/<id>/game.toml   # 스펙을 먼저 쓴 경우
```

하는 일:
1. `games/_template` 복사 (기존 `new-game.sh` 역할 흡수, 이후 `new-game.sh`는 이것을 호출만 함).
2. `default.project.json`에 장르 템플릿 패키지 연결 (3장).
3. `[spec]`을 읽어 `src/shared/Data/Spec.luau`(이름, 수치, 변형 스위치)와 `src/shared/Data/Products.luau`를 **생성**합니다. 생성 파일 맨 위에 "생성됨, 직접 고치지 말 것"을 적습니다.
4. 독창성 점검표(1.4)를 검사합니다.
5. 마지막에 **"남은 일"** 목록을 출력합니다. 예: 상품 아이콘 이미지, 테마 소품 3개, 게임 설명문, 슬롯 할당.

같은 명령에 `pet`, `item`, `pass` 하위 명령을 두어 Data 표에 한 줄을 추가하는 일도 맡습니다.

### 2.3 스펙을 누가 쓰나

Claude가 `docs/ideas.toml`의 아이디어와 변형 축을 조합해 스펙을 씁니다. 같은 아이디어로 테마만 바꾼 스펙을 여러 개 만드는 것이 기본 전략이고, 지표가 좋은 아이디어는 다음 묶음에서 비중을 늘립니다 (5.3).

## 3. 장르 템플릿 패키지

### 3.1 위치와 구조

장르 코드는 공용 유틸(`packages/common`)과 분리해 장르별 패키지로 둡니다. 한 장르를 고쳐도 다른 장르 게임은 다시 배포되지 않게 하기 위해서입니다.

```
packages/
  common/                 # Format, Weighted 등 (기존)
  genre-tycoon/
    default.project.json
    src/
      Logic/              # 순수 함수: 가격 곡선, 생산 속도, 환생 배수 (Lune 테스트 대상)
      Services/           # 서버: 생산, 판매, 확장, 환생, 저장
      Controllers/        # 클라이언트: HUD, 상점, 알림
      Defaults.luau       # 스펙이 비운 값의 기본값
    tests/
  genre-simulator/
  genre-survival/
  genre-roguelite/
```

- 게임의 `default.project.json`은 `ReplicatedStorage.Genre`에 해당 패키지를 붙입니다. 게임 폴더에는 `Data/Spec.luau`, `Data/Products.luau`, 테마 소품, 그리고 꼭 필요한 덮어쓰기 파일만 남습니다.
- 템플릿은 `Spec`만 읽습니다. 게임 이름, 단어, 색은 모두 `Spec`에서 옵니다.
- `template_version`이 올라가면 해당 장르 게임 전부를 다시 빌드합니다. 깨지는 변경은 버전 번호를 올리고 예전 버전을 한동안 유지합니다.

### 3.2 장르별 최소 범위 (1차)

| 템플릿 | 1차에 넣을 것 | 변형 스위치 예 |
| --- | --- | --- |
| `tycoon` | 생산기, 판매대, 구역 확장, 업그레이드, 환생, 리더보드 | 날씨 이벤트, 협동 주문, 펫, 낮/밤 가격 |
| `simulator` | 도구 휘두르기, 영역 자원, 가방 용량, 판매, 지역 잠금, 환생 | 펫 알, 콤보, 시간 제한 이벤트 |
| `survival` | 라운드 로비, 낮/밤, 적 웨이브, 회수/방어 목표, 팀 보상 | 할당량 모드, 기지 건설, 어둠 시야 |
| `roguelite` | 자동 공격, 레벨업 3지선다, 웨이브, 런 종료 보상, 영구 업그레이드 | 캐릭터 여러 개, 보스, 협동 런 |

### 3.3 물약 공방에서 뽑아내기

`tycoon` 템플릿은 `games/potion-tycoon`의 Util(가격·시간·배수 공식)과 환생 로직을 일반화해서 시작합니다. 물약 공방 자체는 당분간 그대로 두고, 템플릿이 안정되면 옮길지 따로 정합니다.

### 3.4 아트

- 기본은 Roblox 기본 파트 + 재질 + 테마 팔레트로 만든 로우폴리 소품입니다. 툴박스 무료 모델은 저작권·악성 스크립트 위험 때문에 쓰지 않습니다.
- 아이콘, 썸네일 이미지는 생성 이미지를 쓰고, Open Cloud Assets API로 올리는 방안을 4장 도구에 나중에 붙입니다 (확인 필요 항목).

## 4. 게시 자동화

### 4.1 Open Cloud로 되는 것과 안 되는 것 (2026-12 조사)

| 작업 | API 키로 가능? | 근거 |
| --- | --- | --- |
| 새 익스피리언스(universe) 만들기 | **불가** | Universes API 발표에 생성 기능 없음. 포럼 요청만 있고 답 없음 |
| 새 플레이스 만들기 | **불가** | 위와 같음 |
| 플레이스 파일 게시 | 가능 | Place Publishing API, `universe-places` 쓰기 (현재 `deploy.sh`) |
| 이름, 설명, 서버 크기, 지원 기기 | 가능 | Universes API, `universe:write`, `universe.place:write` |
| 게임패스 만들기·수정 (가격, 아이콘) | 가능 (베타) | `game-pass:write`, 초당 5회 |
| 개발자 상품 만들기·수정 | 가능 (베타) | `developer-product:write`, 초당 3회 |
| 지표 조회 (방문, 리텐션, 수익) | 가능 (베타) | Analytics Query API, `universe.analytics:read` |
| 공개/비공개 전환, 장르, 아이콘·썸네일, 성숙도 설문 | 문서에서 못 찾음 → **사람 작업으로 계획** | 찾으면 자동화로 옮김 |

참고: [Universes API 발표](https://devforum.roblox.com/t/open-cloud-universes-api/2865540), [게임패스](https://create.roblox.com/docs/cloud/reference/features/game-passes), [개발자 상품](https://create.roblox.com/docs/cloud/reference/features/developer-products), [Analytics](https://create.roblox.com/docs/cloud/guides/analytics).

### 4.2 슬롯 풀

익스피리언스를 API로 못 만들기 때문에, 사용자가 **빈 익스피리언스를 10개씩 미리 만들어 두고** 생성기가 하나씩 꺼내 씁니다.

- `slots.toml` (저장소 루트): `{ universe_id, place_id, used_by = "" }` 목록. ID는 공개 값이라 커밋해도 됩니다.
- 사용자는 플레이스 ID만 붙여 넣으면 됩니다. 유니버스 ID는 도구가 공개 API(`/universes/v1/places/{placeId}/universe`)로 찾습니다.
- 생성기가 새 게임을 만들 때 빈 슬롯을 하나 할당해 `game.toml [deploy]`에 적습니다. 남은 슬롯이 3개 아래면 "남은 일"에 슬롯 보충을 띄웁니다.
- 슬롯마다 API 키의 접근 권한 목록에 그 익스피리언스를 추가해야 합니다 (8장, 묶음 작업).
- 그룹 소유를 권장합니다: 모든 게임을 로블록스 그룹 하나에 두면 수익과 권한 관리가 한곳에 모입니다.

### 4.3 게시 도구 `scripts/cloud.luau`

```
lune run scripts/cloud publish <id>        # 빌드 파일 게시 (deploy.sh 대체)
lune run scripts/cloud meta <id>           # 이름, 설명을 game.toml 기준으로 맞춤
lune run scripts/cloud products <id>       # Products.luau 와 실제 게임패스·상품 동기화, 생성된 ID를 Products.luau 에 기록
lune run scripts/cloud metrics [<id>]      # 5장
```

- API 키는 사용자 컴퓨터의 저장소 루트 `.env` (`ROBLOX_API_KEY=...`)에서만 읽습니다. `.gitignore`에 추가하고, 채팅이나 코드에 쓰지 않습니다.
- **Claude 클라우드 환경에서는 `apis.roblox.com`에 접속할 수 없습니다** (프록시가 403으로 막음, 확인함). 그래서 Open Cloud 호출은 전부 사용자 컴퓨터에서 돕니다.

### 4.4 Creator Hub 남은 작업

공개 전환, 성숙도 설문, 아이콘·썸네일, 장르 설정은 게임마다 5분 정도의 사람 작업으로 남깁니다. Claude는 게임마다 **설문 답과 설명문, 이미지 파일을 미리 준비**해 둡니다. 사용자가 Claude 데스크톱 앱 내장 브라우저에서 로블록스에 한 번 로그인해 두면, 이 단계도 Claude가 대신 클릭하는 방안을 나중에 시험합니다 (7장 F9).

## 5. 지표와 키울 게임 고르기

### 5.1 수집

- `lune run scripts/cloud metrics`가 모든 게시된 게임의 지난 날 지표를 Analytics Query API로 가져와 `metrics/<id>.csv`에 한 줄씩 덧붙이고, `metrics/SCOREBOARD.md`를 다시 씁니다. `metrics/` 폴더는 `.gitignore`에 넣어 공개 저장소에 올리지 않습니다.
- 수집 지표: `UniqueUsersWithPlaySessions`, `Visits`, `DailyActiveUsers`, `ForwardD1Retention`, `ForwardD7Retention`, `AverageSessionLengthMinutes`, `AveragePlayTimeMinutesPerDAU`, `DailyRevenue`, `PayingUsersCVR`, `AverageRevenuePerUser`.
- 하루 한 번, 사용자 컴퓨터의 윈도우 작업 스케줄러가 돌립니다 (분당 30회 조회 제한 안쪽).
- `Projected`, `NotStatisticallySignificant` 상태의 값은 판정에 쓰지 않습니다. 활동이 없는 날은 0으로 채웁니다.
- 분석 API가 베타라 막히면, 템플릿이 게임 안에서 세션 시작·종료·구매를 DataStore 일별 카운터에 남기는 예비 수집으로 바꿉니다.

### 5.2 판정 (게임 공개 후 14일, 숫자는 초기값)

표본이 작으면 판정하지 않습니다: 누적 고유 플레이어 **300명 미만이면 "표본 부족"**.

| 판정 | 조건 | 다음 행동 |
| --- | --- | --- |
| **키운다** | D1 ≥ 20% 이고 평균 세션 ≥ 10분, 또는 1인당 수익(ARPU) ≥ 1 R$ | 개발 스레드를 열어 콘텐츠·수익화 확장, 같은 아이디어 변형 2개 추가 생산 |
| **지켜본다** | D1 12~20% | 수치(tuning)만 바꾼 스펙 버전으로 다시 게시, 7일 더 측정 |
| **접는다** | D1 < 12%, 또는 표본 부족이 30일 계속 | 업데이트 중단. 슬롯은 비공개로 돌려 다음 게임에 재사용 |

`SCOREBOARD.md`는 게임별 판정과 아이디어·템플릿별 평균을 보여 주고, 다음 생산 묶음의 비중(어느 아이디어를 몇 개 더 만들지)을 정합니다.

### 5.3 트래픽 문제

새 게임은 추천 노출이 거의 없어 표본 300명을 못 채울 수 있습니다. 게임당 소액 광고(Sponsored/검색 광고)로 표본을 사는 방안이 있는데, 로벅스 비용이 들어서 사용자가 정할 일입니다 (8장 마지막 항목).

### 5.4 규모 제한

비슷한 게임을 너무 빠르게 많이 올리면 로블록스의 스팸·저품질 기준에 걸릴 수 있습니다. 처음에는 **주 2~3개**로 시작하고, 게임마다 테마·변형 축이 실제로 다르게 보이도록 합니다 (1.4).

## 6. 검사와 배포 (GitHub Actions, 바뀐 게임만)

저장소를 공개로 바꿔 GitHub Actions 표준 러너는 무료입니다. 그래도 게임이 수십 개가 되면 실행이 길어지므로 다음처럼 줄입니다.

| 단계 | 어디서 | 내용 |
| --- | --- | --- |
| 계획 잡 | Actions | `origin/main` 대비 바뀐 경로로 검사할 게임 목록을 만듦. `games/<id>/`가 바뀌면 그 게임만, `packages/genre-<t>/`가 바뀌면 `template = "<t>"`인 게임만, `packages/common`·`scripts`가 바뀌면 전부 |
| 검사 잡 | Actions | 잡 하나에서 selene → stylua --check → lune 테스트 → rojo build 를 목록의 게임에만 실행 (잡을 4개로 나누면 도구 설치를 4번 함). 문서만 바뀐 PR은 건너뜀 |
| 머지 | Actions | 기존 automerge 그대로 |
| 배포 | Actions | 기존 `deploy.yml`의 "바뀐 게임만" 방식 유지. 유니버스·플레이스 ID는 `game.toml [deploy]`에서 읽고(공개 값), API 키만 시크릿 `ROBLOX_API_KEY` |
| 지표 | 사용자 컴퓨터 | 수익 숫자가 공개 저장소에 남지 않도록 하루 한 번 컴퓨터에서 실행, 결과는 프로젝트 공유 폴더에 저장 |

- `main` 푸시 때 CI 재실행은 하지 않습니다 (PR에서 이미 검사함). 배포만 돕니다.
- 공개 저장소이므로 포크에서 온 PR에는 시크릿이 전달되지 않고, 자동 머지 대상도 아닙니다.
- Claude 클라우드 환경은 `apis.roblox.com`에 못 붙으므로, 사람이 즉석에서 게시할 때는 사용자 컴퓨터에서 `scripts/cloud.luau`를 돌립니다.

## 7. 단계별 계획 (스레드당 기능 1~3개)

| 순서 | 스레드 | 기능 | 끝나면 되는 것 |
| --- | --- | --- | --- |
| F0 | CI: 바뀐 게임만 검사 | 계획 잡 + 단일 검사 잡, `main` 푸시 CI 제거, 문서 PR 건너뛰기 | 게임 수와 무관하게 PR당 1~2분 |
| F1 | 공장: 스펙과 생성기 | `game.toml [spec]` 형식, `scripts/new.luau game` (Spec.luau·Products.luau 생성, 남은 일 출력), 테스트 | 스펙 하나로 빌드되는 빈 게임 |
| F2 | 공장: tycoon 템플릿 | `packages/genre-tycoon` (물약 공방 공식 일반화), 생성기 연결, Logic 테스트 | 스펙만 바꿔 타이쿤 2종 빌드 |
| F3 | 공장: Open Cloud 도구 | `scripts/cloud.luau` publish·meta·products, `.env` 읽기 | 사용자 컴퓨터에서 명령 하나로 게시 |
| F4 | 공장: 슬롯 풀 | `slots.toml`, 생성기 자동 할당, 유니버스 ID 조회 | 사용자가 만든 빈 슬롯 10개 등록 |
| F5 | 공장: 지표 | `scripts/cloud metrics`, `SCOREBOARD.md`, 판정 규칙(순수 함수 + 테스트) | 매일 점수표 |
| F6 | 공장: 아이디어 목록 | `docs/ideas.toml` (장르·루프·변형 축·금지어), 독창성 검사 | Claude가 스펙을 묶음으로 작성 |
| F7 | 첫 생산 묶음 | tycoon 스펙 3개 생성·게시 | 첫 측정 시작 |
| F8 | 장르: simulator | `packages/genre-simulator` | |
| F9 | 공장: Creator Hub 보조 (선택) | 내장 브라우저로 공개 전환·설문 입력 시험 | 사람 작업 축소 |
| F10~ | 장르: survival, roguelite | 각각 한 스레드 | |
| 상시 | "키운다" 판정 게임 | 게임별 개발 스레드 (기존 맵·경제·UI·수익화 분담) | |

F1→F2→F3은 순서대로, F5와 F6은 F3 이후 나란히 진행할 수 있습니다.

## 8. 사용자가 할 일 (한 번에 모음)

**처음 한 번**
1. 로블록스 계정 이메일 인증 (가능하면 ID 인증), 게임을 둘 그룹 만들기 (권장).
2. Creator Dashboard에서 Open Cloud API 키 만들기. 권한: `universe-places` 쓰기, `universe:write`, `universe.place:write`, `game-pass` 읽기/쓰기, `developer-product` 읽기/쓰기, `universe.analytics:read`. IP 제한은 집 IP 또는 비워 둠.
3. 키를 저장소 루트 `.env` 파일에 `ROBLOX_API_KEY=...`로 저장 (채팅에 붙이지 않기).
4. 컴퓨터에 도구 설치 (`scripts/install-tools`를 Claude가 원격 제어로 실행, 승인만). 지표 수집과 즉석 게시용입니다.
5. GitHub 시크릿 `ROBLOX_API_KEY`가 위 권한을 가진 새 키인지 확인 (기존 키에 권한만 추가해도 됨).
6. Claude 데스크톱 앱 내장 브라우저에서 로블록스 로그인 (F9 시험용, 선택).

**슬롯 10개마다 (약 20분)**
7. Studio에서 빈 Baseplate를 "새 익스피리언스로 게시"를 10번 반복하고, 플레이스 ID 10개를 Claude에게 알려 주기.
8. API 키 접근 권한에 그 10개 익스피리언스 추가.

**게임마다 공개할 때 (약 5분, Claude가 답·이미지 준비)**
9. Creator Hub에서 성숙도 설문 입력, 아이콘·썸네일 업로드, 공개로 전환.

**결정할 것**
10. 게임당 광고비를 쓸지와 한도 (5.3).
11. 첫 생산 속도 (기본: 주 2~3개).
