# CLAUDE.md

로블록스 게임 모노레포. Rojo로 동기화. **GitHub Actions는 꺼져 있다** (무료 시간 소진): 점검은 `scripts/check.sh`로 로컬에서, 배포는 `scripts/deploy.sh`로 로컬에서 한다.
**코드를 넓게 읽지 말고 아래 지도에서 담당 파일만 연다.**

## 저장소 지도

| 경로 | 내용 |
| --- | --- |
| `games/<game>/default.project.json` | Rojo 프로젝트 (게임별) |
| `games/<game>/game.toml` | 표시 이름, `universe_id`, `place_id` (배포 대상) |
| `games/<game>/tests/*.spec.luau` | Lune 테스트 |
| `games/<game>/docs/DESIGN.md` | 게임 설계와 모듈 간 계약 |
| `games/_template/` | 새 게임 뼈대 (Services/Controllers 자동 로딩) |
| `packages/common/src/` | 모든 게임 공용 (`ReplicatedStorage.Common`: Format, Weighted) |
| `scripts/test.luau` | Lune 테스트 러너 (가상 `game` 트리, Color3/Vector3/UDim2/Enum 대체물) |
| `scripts/check.sh` | 로컬 점검 (바뀐 게임만 StyLua, Selene, Lune, Rojo) |
| `scripts/build.sh`, `deploy.sh` | Rojo 빌드, Open Cloud 게시 |
| `scripts/new-game.sh` | 새 게임 만들기 |
| `.github/workflows/` | `ci.yml`, `deploy.yml` (수동 실행 전용, 평소엔 쓰지 않음) |

## 물약 공방 타이쿤 (`games/potion-tycoon`) 기능 → 파일

계약(함수 이름, 데이터 형태)은 `games/potion-tycoon/docs/DESIGN.md` 6장. 계약을 바꾸려면 관련 스레드에 먼저 알린다.

| 기능 | 파일 | 담당 스레드 |
| --- | --- | --- |
| 맵, 건물, 밭, 가마솥, 판매대, 허브, 랭킹 보드 배치 | `src/server/GameServer/MapBuilder.lua` | 맵·건물 |
| 재료, 물약, 업그레이드, 펫, 알, 이벤트 수치 | `src/shared/Config.lua` (상품 표 제외) | 경제·수집 |
| 가격, 시간, 로테이션, 배수 공식 | `src/shared/Util.lua` | 경제·수집 |
| 저장 데이터, DataStore, 랭킹 저장 | `src/server/GameServer/DataManager.lua` | 경제·수집 |
| 데이터 불변식 테스트 | `tests/Config.spec.luau` | 경제·수집 |
| 화면 UI 전부 (HUD, 패널, 상점 화면, 알림) | `src/client/PotionClient.client.lua` | UI |
| 게임패스, 개발자 상품 표 | `src/shared/Config.lua` 의 `GamePasses`, `DevProducts` | 수익화 |
| 상품 지급, 패스 확인, 영수증 | `src/server/GameServer/init.server.lua` 의 `grantProduct`, `loadPasses`, `ProcessReceipt` | 수익화 |
| 액션 처리, 게임 루프, 입장/퇴장 | `src/server/GameServer/init.server.lua` (위 함수 제외) | 공동: 바꾸기 전 다른 스레드에 알림 |

`init.server.lua`와 `Config.lua`는 여러 스레드가 같이 쓰므로 **자기 구역(표, 함수)만** 고치고, 다른 구역은 손대지 않는다.

## 새 게임 (`games/_template` 구조)

| 영역 | 파일 |
| --- | --- |
| 맵·건물 | `src/server/Services/Map*.luau`, `src/shared/Data/Map*.luau` |
| 경제·수집 | `src/server/Services/{Economy,Inventory,Data}*.luau`, `src/shared/Data/*`, `src/shared/Logic/*` |
| UI | `src/client/UI/*`, `src/client/Controllers/*` |
| 수익화 | `src/server/Services/Monetization*.luau`, `src/shared/Data/Products.luau`, `src/client/UI/Shop*` |

`Main.server.luau`/`Main.client.luau`는 고치지 않는다. 새 기능은 `Services/`, `Controllers/`에 새 파일을 추가하면 자동 로딩된다 (`Init()` 전부 → `Start()` 전부).

## 규칙

- 수치는 Data/Config에, 계산은 순수 함수(Logic/Util)에. 순수 함수에는 Lune 테스트를 붙이고, 테스트는 특정 숫자 대신 불변식을 검사한다.
- 브랜치: `origin/main`에서 `<game>/<area>/<짧은-설명>` (예: `potion-tycoon/ui/shop-panel`). 공용은 `common/<설명>`.
- PR 하나 = 기능 하나. 파일 10개 이상 바뀌거나 새 데이터 구조가 필요하면 먼저 쪼갠다.
- 포맷은 `stylua games/<게임>`으로 맞춘다. 한 번에 안 맞을 때가 있으니 `--check`가 통과할 때까지 반복한다.

## 점검과 머지 (Actions 꺼짐)

- 커밋 전에 `scripts/check.sh`를 돌린다. origin/main 대비 바뀐 게임만 StyLua, Selene, Lune 테스트, Rojo 빌드를 검사한다.
  `packages/`나 `scripts/`가 바뀌면 전체를 검사한다. 특정 게임만: `scripts/check.sh potion-tycoon`, 전체: `scripts/check.sh --all`.
- 통과하면 PR을 만들고 **바로 직접 머지**한다 (자동 머지와 CI 실패 댓글은 없다):
  `gh api -X PUT repos/100seungmin100/roblox-games/pulls/<번호>/merge -f merge_method=squash`
- PR 설명에 `scripts/check.sh` 결과 한 줄(통과한 검사, 테스트 수)을 적는다.
- 기능 하나에 점검 실패 후 수정은 3번까지. 넘으면 멈추고 막힌 이유를 두세 줄로 보고한다.
- 머지 전에 origin/main을 받아 충돌을 먼저 푼다.

## 배포 (로컬)

`scripts/deploy.sh <게임>` → Rojo 빌드 후 Open Cloud로 `game.toml`의 `place_id`에 게시.
API 키는 저장소 루트 `.env.local`(git 무시됨)에 `ROBLOX_API_KEY=...` 한 줄로 둔다. 키 값은 절대 채팅, 코드, 커밋에 쓰지 않는다.
409(서버 사용 중)는 자동으로 몇 번 재시도한다. 계속 나면 스튜디오에서 그 게임을 닫는다.
배포는 승민님 컴퓨터(키가 있는 곳)에서 돌린다. 클라우드 세션에는 키가 없다.
