# SECTOR 02 플레이 테스트

## 격납고 작전 출격

**격납고 → 작전 출격 → SEC-02 붕괴 고가도로 → 출격 개시**로 들어간다. 일반 진행에서는 SEC-01 철수 후 열린다. 이 진입점의 1심도 맵은 [수제 고가도로 리소스](../../resources/missions/sec02_viaduct.tres)를 사용한다. 심층 진입은 기존 절차 생성과 연결된다.

- 첫 도약은 컨테이너와 계단형 발판에서 시작한다. 발판 끝에서 공중 부스터로 끊어진 고가도로를 건넌다.
- 상층은 지상 적을 우회할 수 있고, 높은 사격 진지 사이의 틈을 부스터로 넘는다. 마지막 고가 갑판에는 캐논이 있다.
- 하층은 컨테이너 뒤에서 사선을 끊고 벌워크를 우회하거나 격파한 뒤, 블레이드를 현장 장착하거나 적재한다. 중간 계단에서는 상층으로 갈아탈 수 있다.
- 합류 뒤 정비 통로의 표시된 차단기를 베거나 쏘면 격벽이 열린다. 정비 구획에서 수리한 뒤 발키리를 격파하고 동쪽 철수 단말기를 사용한다.

[격납고 완주 테스트](../../tests/sector_02_hangar.gd)는 실제 출격 버튼, 이동·부스터 입력, 고지 사격 예고, 하층 엄폐와 E 장착 또는 Q 적재, 격벽 충돌 전환, 발키리 4개 패턴, 보고서와 프로필 재로드를 확인한다. 입력 자동화 기준으로 상층은 1분 17.60초, 하층 E 장착은 1분 03.75초, 하층 Q 적재는 1분 18.78초에 철수했다.

```sh
.local/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script tests/sector_02_hangar.gd -- upper
.local/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script tests/sector_02_hangar.gd -- lower
.local/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script tests/sector_02_hangar.gd -- lower stow
```

## 클래식 VIA-02 붕괴 고가도로

## 진입 방법

격납고 작전 출격 화면 아래의 **VIA-02**에서 클래식 설계도 모드로 들어간다. 기계룡을 포함한 테스트 출격은 Godot에서 [sector_02_test.tscn](../../tests/scenes/sector_02_test.tscn)을 열고 **F6**을 누른 뒤 ROOK 또는 기계룡을 선택한다. 테스트 씬은 사용자 프로필과 별도의 임시 프로필을 사용한다.

```sh
.local/Godot.app/Contents/MacOS/Godot --path . tests/scenes/sector_02_test.tscn
```

**A/D** 이동, **Space** 점프, **Shift** 부스터, **J** 공격, **L** 방어, **E** 현장 장착, **Q** 회수, **F** 수리·철수.

## 출격 구성

- 컨테이너와 38~40 px 높이 차의 발판을 기본 점프로 오른다. 주황색 끝의 끊어진 192 px 고가도로는 점프 후 부스터로 건넌다. 양 끝과 착지 표식을 한 화면에서 볼 수 있다. 일반 점프만 사용한 대조 실행은 틈으로 추락한 뒤 마지막 안전 발판으로 복귀했다. [도약 직전](upper/02-boost-lip.png) · [공중 부스터](upper/02b-air-boost.png)
- 상층은 센트리의 긴 사선을 건너는 직행 경로다. 하층은 컨테이너로 사선을 끊을 수 있고 벌워크와 리벳의 캐논·블레이드 드롭을 만난다. 중간 계단식 교차로에서 두 높이 사이를 오갈 수 있다. 주 경로는 같은 정비 터널로 합류한다. [상층](upper/04-upper-gun-deck.png) · [하층](lower/04-lower-cover.png) · [교차로](lower/05b-crossover.png)
- 터널과 환승 구역의 격벽은 각각 108초와 130초 동안 동기화한다. 낮은 천장의 지상 교전과 환승 구역의 발판·공중형 적 교전을 거치며, 지정한 지원 수리대는 출격 중 한 번 사용할 수 있다. 동기화가 끝났을 때 남아 있는 적을 격파하면 문이 열린다. [정비 터널](lower/06a-tunnel-relay.png) · [환승 구역](lower/06a-transfer-relay.png)
- 동쪽 철수구 앞의 워든은 기존 세 공격과 장갑 개방 패턴을 사용한다. 바닥 충격파와 돌진을 피하고 열린 장갑을 공격한 뒤, 동쪽 단말기에서 F를 눌러야 출격이 완료된다. [워든 예고](lower/07-warden-warning.png) · [반격 구간](upper/08-warden-counter.png) · [철수 단말기](lower/09-extraction.png)

## 실행 결과

macOS의 Godot 4.7.2 렌더러에서 정상 입력 액션을 주입해 시작점부터 철수까지 각각 완주했다. 시간은 게임의 출격 기록이며, 캡처는 게임 내부 해상도인 640×360이다.

| 경로 | 기체 | 분기 합류 | 철수 완료 | 결과 |
| --- | --- | ---: | ---: | --- |
| 상층 | ROOK | 29.6초 | 5분 03.72초 | 35기 격파, Q로 캐논 설계도 회수 및 해금 |
| 하층 | 기계룡 v001 | 39.6초 | 5분 13.78초 | 38기 격파, Q 캐논 회수, E 블레이드 장착·다음 교전 피해 확인 |

두 경로 모두 워든의 예고와 반격 구간 3종, 충격파와 돌진 회피, 장갑 개방 중 공격, F 철수 및 저장 파일 재로드를 확인했다. 하층의 E 장착은 현장에 적용됐고 Q로 적재한 캐논만 철수 후 영구 해금됐다. 기본 게임의 시작·저장, 기존 필드, Foundry 전체 출격, 기계룡 자세 테스트도 통과했다.

[인게임 모음](route-frames.png) · [상층 결과 화면](upper/10-debrief.png) · [하층 결과 화면](lower/10-debrief.png)

초행 플레이어의 체감 시간, 물리 게임패드, Windows·Steam Deck 실기와 독립 실행 내보내기는 이번 검증 범위에 포함하지 않았다.

## 재실행

```sh
.local/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script tests/sector_02.gd -- upper
.local/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script tests/sector_02.gd -- lower
```

화면을 저장하려면 기존 출력 폴더를 `SCRAP_CAPTURE_DIR`로 지정하고 `--headless` 대신 `--disable-vsync`를 사용한다. 지형·드롭·증원 배치는 [viaduct.tres](../../resources/missions/viaduct.tres), 완주 입력 드라이버는 [sector_02.gd](../../tests/sector_02.gd)에 있다.
