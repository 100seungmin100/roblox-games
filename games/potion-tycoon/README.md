# 물약 공방 타이쿤 (Potion Workshop Tycoon)

재료를 수확해 물약을 만들고 팔아 공방을 키우는 로블록스 타이쿤입니다. 설계는 [docs/DESIGN.md](docs/DESIGN.md)를 보세요.

## 바로 해보기 (가장 쉬운 방법)
1. 저장소 루트에서 `scripts/build.sh potion-tycoon` 으로 `build/potion-tycoon.rbxl` 을 만들고 로블록스 스튜디오에서 엽니다 (파일 → 열기). `main` 에 머지될 때마다 CI가 만든 파일은 Actions 실행 결과의 아티팩트에서도 받을 수 있습니다.
2. 상단 **Play** 를 누르면 맵이 자동으로 생성되고 바로 플레이할 수 있습니다.
3. 저장을 테스트하려면: 게임을 한 번 게시한 뒤 **게임 설정 → 보안 → "API 서비스에 대한 스튜디오 액세스 사용"** 을 켭니다.

## Rojo로 개발하기
```
rojo serve games/potion-tycoon/default.project.json   # 스튜디오 Rojo 플러그인으로 연결
scripts/build.sh potion-tycoon                         # build/potion-tycoon.rbxl
lune run scripts/test potion                           # 테스트
```

## 출시 전 체크
- `Config.StudioGrantAllPasses = false` 로 변경 (스튜디오 테스트 편의용 설정)
- 크리에이터 대시보드에서 게임패스/개발자 상품을 만들고 `Config.lua` 의 `id` 에 입력
