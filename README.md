# roblox-games

여러 개의 로블록스 게임을 한 저장소에서 만드는 모노레포입니다. 코드는 [Rojo](https://rojo.space)로 동기화하고, PR마다 CI가 돌며, `main`에 머지되면 테스트 플레이스로 자동 배포됩니다.

## 구조

```
games/
  _template/          새 게임의 뼈대 (scripts/new-game.sh 가 복사)
  potion-tycoon/      물약 공방 타이쿤
    default.project.json   Rojo 프로젝트
    game.toml              표시 이름, 배포 시크릿 접두사(deploy_key)
    src/{server,client,shared}
    tests/*.spec.luau      Lune 으로 돌리는 테스트
packages/
  common/             모든 게임이 쓰는 공용 모듈 (ReplicatedStorage.Common)
scripts/
  install-tools.sh    rokit.toml 에 고정된 도구 설치 (CI용)
  build.sh            rojo build -> build/<game>.rbxl
  test.luau           Lune 테스트 러너
  deploy.sh           Open Cloud 로 플레이스 게시
  new-game.sh         _template 에서 새 게임 만들기
docs/WORKFLOW.md      여러 작업을 병렬로 진행하는 규칙
CLAUDE.md             기능별 파일 지도, 스레드 담당, 머지 규칙
```

## 로컬 개발

```sh
rokit install                          # rojo, selene, stylua, lune 설치 (rokit.toml)
rojo serve games/potion-tycoon/default.project.json   # 스튜디오 Rojo 플러그인으로 연결
lune run scripts/test                  # 테스트 (필터: lune run scripts/test Wallet)
selene . && stylua --check .           # 린트, 포맷 검사 (고치려면 stylua .)
scripts/build.sh potion-tycoon         # build/potion-tycoon.rbxl 생성
```

## CI (`.github/workflows/ci.yml`)

PR마다 바뀐 폴더만 검사합니다. `scripts/ci-plan.sh`가 `games/<id>`, `packages/<p>` 중 바뀐 것을 고르고 (`packages/common`, `scripts`, 도구 설정, 워크플로가 바뀌면 전부, 문서만 바뀌면 건너뜀), **Check** 잡 하나가 그 폴더에 Selene → StyLua → Lune → Rojo를 돌립니다. 로컬에서는 `bash scripts/check.sh games/<id>`. `main` 푸시에서는 다시 검사하지 않고 배포만 합니다.

테스트는 Roblox 밖(Lune)에서 돌기 때문에 순수 로직만 검사합니다. 러너가 `default.project.json`을 읽어 가상 `game` 트리를 만들어 주므로, 테스트에서도 게임 코드와 똑같이 `require(game.ReplicatedStorage.Shared.Logic.Wallet)` 처럼 불러옵니다. `Color3`, `Vector3`, `UDim2`, `Enum` 같은 값 타입은 간단한 대체물이 있어서 설정(Data) 모듈도 불러올 수 있습니다. `Instance.new`, 서비스 이벤트 등은 없으니 테스트할 로직은 `src/shared/Logic`처럼 순수 모듈로 분리하세요.

## 배포 (`.github/workflows/deploy.yml`)

`main`에 머지되면 바뀐 게임만 빌드해서 Roblox Open Cloud Place Publishing API로 테스트 플레이스에 게시합니다. `packages/`나 `scripts/`가 바뀌면 모든 게임을 다시 배포합니다. Actions 탭에서 수동 실행(게임 지정 가능)도 됩니다.

저장소 **Settings → Secrets and variables → Actions**에 아래 시크릿을 넣어 주세요. 채팅이나 코드에 키를 적지 마세요.

| 시크릿 | 내용 |
| --- | --- |
| `ROBLOX_API_KEY` | Open Cloud API 키. 권한: `universe-places` 쓰기(write), 대상 유니버스 지정 |
| `<KEY>_UNIVERSE_ID` | 게임의 유니버스(Experience) ID |
| `<KEY>_PLACE_ID` | 게시할 테스트 플레이스 ID |

`<KEY>`는 `games/<게임>/game.toml`의 `deploy_key`입니다. 물약 공방 타이쿤은 `POTION_TYCOON_UNIVERSE_ID`, `POTION_TYCOON_PLACE_ID`입니다. 시크릿이 없는 게임은 빌드만 하고 경고와 함께 건너뜁니다.

API 키 만들기: [크리에이터 대시보드 → Open Cloud → API Keys](https://create.roblox.com/dashboard/credentials) → Create API Key → Access Permissions에서 **universe-places** 추가 → 해당 Experience 선택 → **Write** 체크 → (선택) Accepted IP에 `0.0.0.0/0` 추가 (GitHub Actions IP가 고정되지 않음).

## 새 게임 추가

```sh
scripts/new-game.sh my-new-game "My New Game"
```
