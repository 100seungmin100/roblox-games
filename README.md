# roblox-games

여러 개의 로블록스 게임을 한 저장소에서 만드는 모노레포입니다. 코드는 [Rojo](https://rojo.space)로 동기화합니다. GitHub Actions 무료 시간을 다 써서 점검(`scripts/check.sh`)과 배포(`scripts/deploy.sh`)는 컴퓨터에서 직접 돌립니다.

## 구조

```
games/
  _template/          새 게임의 뼈대 (scripts/new-game.sh 가 복사)
  potion-tycoon/      물약 공방 타이쿤
    default.project.json   Rojo 프로젝트
    game.toml              표시 이름, universe_id, place_id
    src/{server,client,shared}
    tests/*.spec.luau      Lune 으로 돌리는 테스트
packages/
  common/             모든 게임이 쓰는 공용 모듈 (ReplicatedStorage.Common)
scripts/
  install-tools.sh    rokit.toml 에 고정된 도구 설치 (CI용)
  build.sh            rojo build -> build/<game>.rbxl
  check.sh            로컬 점검 (바뀐 게임만 StyLua, Selene, Lune, Rojo)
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

## 점검 (`scripts/check.sh`)

```sh
scripts/check.sh                # origin/main 대비 바뀐 게임만
scripts/check.sh potion-tycoon  # 특정 게임
scripts/check.sh --all          # 전부
```

StyLua 포맷, Selene 린트, Lune 테스트, Rojo 빌드를 차례로 돌리고 실패한 것만 모아 보여 줍니다. `packages/`나 `scripts/`가 바뀌면 모든 게임을 검사합니다.

테스트는 Roblox 밖(Lune)에서 돌기 때문에 순수 로직만 검사합니다. 러너가 `default.project.json`을 읽어 가상 `game` 트리를 만들어 주므로, 테스트에서도 게임 코드와 똑같이 `require(game.ReplicatedStorage.Shared.Logic.Wallet)` 처럼 불러옵니다. `Color3`, `Vector3`, `UDim2`, `Enum` 같은 값 타입은 간단한 대체물이 있어서 설정(Data) 모듈도 불러올 수 있습니다.

`.github/workflows/`의 CI와 배포는 수동 실행 전용으로 남겨 두었습니다 (Actions 탭 → Run workflow). 시간이 다시 생기면 트리거를 되돌리면 됩니다.

## 배포 (`scripts/deploy.sh`)

```sh
scripts/deploy.sh potion-tycoon
```

Rojo로 빌드한 뒤 Roblox Open Cloud Place Publishing API로 `games/<게임>/game.toml`의 `place_id`에 게시합니다.

1. 저장소 루트에 `.env.local` 파일을 만들고 `ROBLOX_API_KEY=키값` 한 줄을 넣습니다 (git에 올라가지 않습니다).
2. 키 권한: [API Keys](https://create.roblox.com/dashboard/credentials) → universe-places → 해당 게임 → **write**.
3. 409(서버 사용 중)는 자동 재시도합니다. 계속 나면 스튜디오에서 그 게임을 닫으세요.

Windows에서는 Git Bash에서 실행합니다. `rojo`가 필요합니다 (`rokit install`).

## 새 게임 추가

```sh
scripts/new-game.sh my-new-game "My New Game"
```
