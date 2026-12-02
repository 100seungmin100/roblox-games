# 병렬 작업 규칙

여러 작업(사람이든 Claude 스레드든)이 동시에 같은 게임을 고칠 때 충돌을 줄이기 위한 규칙입니다.

## 1. 영역별 폴더

각 작업은 자기 영역 폴더 안의 파일만 만들고 고칩니다. 다른 영역이 필요하면 그 영역의 공개 함수만 호출하고, 바꿔야 하면 해당 영역 작업에 요청합니다.

| 영역 | 서버 | 클라이언트 | 공유 |
| --- | --- | --- | --- |
| 맵 / 건물 | `src/server/Services/Map*` | | `src/shared/Data/Map*` |
| 경제 / 수집 데이터 | `src/server/Services/{Economy,Inventory,Data}*` | | `src/shared/Data/*`, `src/shared/Logic/*` |
| UI | | `src/client/UI/*`, `src/client/Controllers/*` | |
| 수익화 | `src/server/Services/Monetization*` | `src/client/UI/Shop*` | `src/shared/Data/Products*` |
| 공용 (모든 게임) | | | `packages/common/*` |

새 기능은 새 파일로 추가합니다. `Main.server.luau` / `Main.client.luau`는 `Services/`, `Controllers/` 폴더의 모듈을 자동으로 불러오므로 진입점 파일을 고칠 필요가 없습니다 (`Init()` 전부 실행 후 `Start()` 전부 실행).

> `games/potion-tycoon`은 이 구조 전에 만들어진 첫 버전이라 `src/server/GameServer/`에 서버 코드가 모여 있습니다. 모듈 간 약속은 `games/potion-tycoon/docs/DESIGN.md`를 따르고, 기능을 늘릴 때 위 영역 구조로 조금씩 옮깁니다.

## 2. 브랜치와 PR

- 브랜치 이름: `<게임>/<영역>/<짧은-설명>` 예) `potion-tycoon/ui/shop-panel`, `common/format-time`
- PR 하나에는 한 영역, 한 기능만 담습니다.
- CI 네 가지(Lint, Format, Test, Build)가 모두 초록이어야 머지합니다. PR에 `automerge` 라벨을 붙이면 통과 즉시 자동 머지됩니다 (워크플로 파일을 바꾼 PR 제외).
- CI가 실패하면 PR에 실패 요약 댓글이 달립니다.
- `main` 최신을 자주 rebase/merge 합니다.

## 3. 데이터와 로직 분리

- 숫자(가격, 확률, 쿨타임)는 `src/shared/Data`에. 밸런스 조정은 로직을 건드리지 않습니다.
- 계산은 `src/shared/Logic`의 순수 함수로. Roblox API를 쓰지 않으면 Lune 테스트가 가능합니다.
- 테스트는 특정 숫자 대신 불변식(예: "업그레이드 비용은 레벨마다 증가")을 검사해서 밸런스 조정이 테스트를 깨지 않게 합니다.

## 4. 공용 패키지

두 게임 이상에서 쓸 코드만 `packages/common`으로 옮깁니다. 공용 코드를 바꾸면 모든 게임이 다시 배포되니 테스트를 꼭 같이 추가하세요.
