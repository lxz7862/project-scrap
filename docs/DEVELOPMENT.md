# PROJECT SCRAP 개발 문서

## 기획과 구현

플레이어는 ROOK-01 회수 메카를 타고 폐공장 FDY-01에 출격한다. 외곽, 고가도로, 공장 내부, 붕괴 시설, 워든 격납고 순으로 진행한다. 공장 내부의 경비대와 워든만 진로를 잠근다. 리벳은 좁은 곳에서 접근하고, 센트리는 고지에서 조준하며, 벌워크는 개방된 구간을 지킨다. 공중형 카이트는 접근하면서 고도를 바꾸고 발사 방향을 예고한다. 워든은 충격파, 연속 포격, 지상 돌진을 사용하며 패턴 종료 후 장갑이 열린다.

출격할 때 격납고 무장을 복원하며, 귀환 시 다음 출격을 위해 기체를 수리한다. 현장에서는 무장 변경과 설계도 적재가 가능하다. 보스 격파 뒤 동쪽 단말기에서 철수해야 적재한 설계도가 풀린다. 파괴되거나 작전을 포기하면 이번 출격의 적재품이 사라진다. 로컬 프로필은 임시 파일에 먼저 기록한 뒤 교체한다.

기체는 좌우 가속, 점프 입력 버퍼와 코요테 타임, 짧은 점프, 부스터 회피, 한 차례의 공중 대시, 방향성 방어, 피격 경직, 착지 먼지와 타격 시 히트스톱을 지원한다. 어깨, 팔, 무기의 회전과 추진 효과를 상황별로 분리한다. 전투 효과는 짧게 표시하고 보스 예고는 지면 영역과 포격 방향을 보여준다.

## 프로젝트 구조

| 경로 | 역할 |
| --- | --- |
| `scenes/main.tscn`, `scripts/game.gd` | 진입 씬, 메뉴·미션 전환, 전투 결과 처리 |
| `scripts/combat`, `scripts/ai` | 기체 조작, 공통 모듈형 애니메이션, 적과 보스 |
| `scripts/equipment`, `resources/equipment` | 파츠, 기체 프레임, 무장 Resource |
| `scripts/levels`, `resources/missions` | 맵, 배경, 웨이브, 투사체, 회수와 철수 |
| `scripts/ui`, `scripts/save` | 메뉴·HUD, 한국어·영어, 오디오 버스, 저장 |
| `tools/asset_generators`, `tools/audio_generators` | 재현 가능한 시각·오디오 리소스 제작 |
| `tests` | PNG 규격, 저장·메뉴 통합, 실제 입력 자동 출격 |

## 리소스 규격

내부 화면은 640×360 픽셀이다. 정수 배율, Nearest 필터, 16×16 픽셀 지형 타일을 사용한다. ROOK-01은 대기 자세 기준 약 69px 높이의 4.6등신 실루엣이다. 기존 다리 파츠의 27px 규격에서 34px의 허벅지·정강이 연결 구조를 사용하고, 발끝 위치에 맞춰 무릎을 구부린다. 워든은 ROOK보다 약 2.1배 크게 표시된다. 전투 카메라는 1배율로 작동하며 수평 선행과 수직 추적을 정수 좌표에 적용한다. 고가도로에서는 상층에 올라가도 하층을 볼 수 있도록 카메라 범위를 제한한다.

| ROOK 파츠 | PNG 크기 | 회전 피벗 픽셀 좌표 |
| --- | --- | --- |
| 머리 | 22×16 | (11, 8) |
| 코어 | 34×29 | (16, 14) |
| 팔 | 20×24 | (8, 4) |
| 골반 | 24×13 | (12, 6) |
| 허벅지 | 18×21 | (7, 2) |
| 정강이와 발 | 23×22 | (8, 3) |
| 부스터 | 23×30 | (13, 15) |
| 어깨 | 25×14 | (12, 8) |
| 무기 | 34×16 | (5, 8) |

`ScrapRig`는 골반, 무릎, 어깨, 무기 그립을 연결한다. 대기, 보행, 점프·낙하, 착지, 대시, 사격, 베기, 방어, 피격, 파괴, 교체 자세에 공통으로 적용한다. `tools/asset_generators/rig_preview.tscn`을 F6으로 실행하면 방향키로 자세·기체·무장을 바꿔 볼 수 있다.

## 필드와 충돌

| 구역 | 지형과 교전 |
| --- | --- |
| 01 산업 시설 외곽 | 낮은 컨테이너, 외부 크레인과 개방 지면에서 이동·사격을 익힌다. |
| 02 폐허가 된 고가도로 | 고지 센트리와 단계형 고가 상층이 있고, 하층 정비 통로로 우회할 수 있다. |
| 03 공장 내부 | 낮은 천장 아래 경비대를 격파하면 격벽이 열린다. |
| 04 무너진 시설 | 끊어진 데크 두 곳, 중간 안전 발판과 공중형 카이트가 있다. 추락하면 장갑을 잃고 마지막으로 확보한 발판에서 다시 시작한다. |
| 05 워든 격납고 | 장애물이 없는 넓은 바닥과 보스 중심 카메라가 세 패턴의 회피 공간을 확보한다. |

`foundry.tres`에서 지형 이름과 사각형, 적의 배치와 진로 잠금 여부를 설정한다. `ScrapField`는 원경 도시·하늘, 공장 중경, 구역별 철골 근경, 충돌 지형을 그린다. 발판 상단의 밝은 테두리가 착지선을 표시한다. 그레이팅은 아래에서 통과할 수 있으며 캐논과 라이플 탄환이 지나간다. 두꺼운 천장·바닥·컨테이너는 탄환을 막는다. 적과 플레이어의 피해 영역은 스프라이트의 몸통 크기에 맞추었고, 고지에서 적을 격파하면 아래쪽 유효한 발판에 장비가 남는다.

별도 출격 `VIA-02`는 같은 이동, 적 AI, 장비 드롭과 결과 화면을 사용한다. `viaduct.tres`에서 상하층 경로, 격벽 동기화 중 증원 시각과 전용 수리점을 설정한다. 데모에서 회수한 설계도는 일반 격납고에 반영되며 폐공장 기록은 별도로 집계한다. [SECTOR 02 실행 및 양 경로 검증](sector-02/PLAYTEST.md)

음원은 22,050Hz, 16비트 PCM WAV 원본이다. 효과음은 모노이며 격납고·일반전·보스 음악은 스테레오로 전체 악구가 반복된다. 기본 이미지와 사운드는 이 프로젝트용으로 생성했다. 전투 이펙트 9종은 MIT 라이선스의 PixelFx를 기반으로 색상과 프레임을 재조정해 굽는다. 번들 글꼴 Noto Sans KR의 OFL과 Godot 배포 고지는 각각 `assets/ui/OFL.txt`, `docs/licenses/`에 있다. [Noto Sans KR 원본](https://github.com/google/fonts/tree/main/ofl/notosanskr) · [Godot 4.7.2 배포본](https://godotengine.org/download/archive/4.7.2-stable/)

### 생성 및 검증

```sh
python3 -m venv .local/art
.local/art/bin/pip install -r tools/requirements-art.txt
.local/art/bin/python tools/asset_generators/art.py
python3 tools/audio_generators/synthesize.py
python3 tests/check_art.py
godot --headless --path . --editor --import
godot --headless --path . --script tests/run.gd
godot --headless --path . --fixed-fps 60 --script tests/field.gd
godot --headless --path . --fixed-fps 60 --script tests/sortie.gd
```

`art.py`는 원본 PNG를 덮어쓰므로 수동 수정본은 다른 이름으로 저장한다. `recolor.py 원본.png 팔레트.json 출력.png`는 투명도를 보존하며 지정한 RGB 값만 치환한다. 팔레트 JSON은 `{"#c9864f":"#646997"}`처럼 작성한다. 무장 수치와 텍스처는 해당 `.tres`에서 바꾸며, 새 무장의 표시와 조회는 `catalog.gd` 및 번역표에서 등록한다.

`tools/build.sh [all|windows|linux|macos]`는 Godot 내보내기 템플릿과 함께 독립 실행 빌드를 생성한다. PATH 밖의 Godot은 `GODOT_BIN` 환경변수로 선택한다.

### PixelFx 전투 이펙트

`assets/effects/pixelfx/`에 발사광 2종, 베기 2종, 타격, 캐논 폭발, 기체 파괴, 방어, 회수 스프라이트 시트를 둔다. 게임은 각 시트의 피벗과 지속 시간으로 프레임을 재생하고 방향을 반전한다. 큰 폭발과 연기는 기체 뒤에 놓고 적 탄환과 공격 예고는 이펙트보다 앞에서 그린다. 장비를 장착하거나 적재할 때 회수 섬광이 재생된다.

점프 발판의 대기등(`pad_ready`)과 발동 제트(`jump_burst`), 상승 기류 구간(`updraft_flow`)은 별도 시트를 사용한다. 전용 발사광, 탄체, 명중 효과는 `ScrapBattle.WEAPON_VFX`에서 무장 ID로 지정한다. `visual_clip`은 탄체 표시만 제어하고, 충돌과 피해는 기존 탄환 데이터를 사용한다. 플레이어 무장과 이동 기믹에 쓰는 프로젝트 전용 원본은 `tools/asset_generators/industrial_pixelfx.mjs`에 있다.

섹터 전용 분사·방전·레이저·장갑 냉각·공격 예고 원본은 `tools/asset_generators/sector_pixelfx.mjs`에 있다. 환경 위험 구역은 `sector_hazards.gd`의 피해 영역과 활성 시간을 사용해 표시한다. 갠트리 경고는 이동 예정 범위를, 발동 중에는 현재 빔 위치를 표시한다. 드레드노트의 방전 흔적은 실제 피해가 사라질 때 함께 꺼진다. 적 탄체는 `fire_hostile`에서 발사광과 연결하고, 보스 공격 예고는 조준 방향이나 패턴별 피해 범위를 표시한다. 변경 후에는 Godot의 640×360 화면에서 경고와 발동 프레임을 확인한다.

다음 명령으로 시트와 Godot 메타데이터를 함께 재생성할 수 있다. 첫 명령은 PixelFx 작업 사본이 없을 때만 실행한다. Node 18 이상이 필요하다.

```sh
git clone https://github.com/patch-gg/pixelfx.git .local/pixelfx
git -C .local/pixelfx checkout --detach 5294518ce7c72e48b6100a744596e0acf57f2826
node tools/asset_generators/bake_pixelfx.mjs
python3 tests/check_art.py
```

원본 프리셋 이름과 프레임 규격은 `assets/effects/pixelfx/sheets.json`에 기록한다. MIT 고지는 `assets/effects/pixelfx/LICENSE.txt`와 빌드의 `licenses/`에 포함한다. [PixelFx 원본](https://github.com/patch-gg/pixelfx/tree/5294518ce7c72e48b6100a744596e0acf57f2826)

## 남은 작업과 검증 범위

- 0.2.0 자동 출격은 선택 교전을 일부 우회해 적 9기를 격파하고 1분 6초에 철수했다. 이 검사는 다섯 지구, 공중 대시, 워든의 세 공격과 반격 구간, 두 설계도, 귀환 후 장착을 확인한다. 첫 플레이의 체감 시간과 전투 난이도는 별도 플레이 테스트가 필요하다.
- 격납고의 교체 슬롯은 무장이다. 나머지 파츠는 별도 Resource와 스프라이트로 구성했으며, 플레이어의 파츠 해금 및 장착 메뉴는 다음 개발 범위다.
- macOS에서 렌더링과 독립 실행 빌드를 확인했다. Windows와 Steam Deck 실기기 조작 및 지속 성능, macOS 배포용 서명과 공증은 별도 검증이 필요하다.
- 현재 자동 검증에서 재현되는 차단 버그는 없다. 중간 저장은 없으며, 출격 시작부터 한 번에 진행한다.

다음 목표는 첫 플레이 데이터를 바탕으로 구역별 적 배치와 수리량을 조정하고, 경량·중량 다리와 공중 부스터를 추가해 기체 구성에 따른 조작 차이를 검증하는 것이다.
